//! Downloading thread files.
//!
//! A *job* is a batch of files saved into one folder (usually a
//! thread's). At most 4 files download at once across all jobs; each is
//! streamed to `<name>.part` and renamed when complete, so a cancelled or
//! failed download never leaves a truncated file under the real name.
//! Names are made unique up front (`image (1).png`), against both the
//! folder and the rest of the batch.
//!
//! The job list lasts for the session.

use std::collections::HashSet;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};

use tokio::io::AsyncWriteExt;
use tokio::sync::Semaphore;
use tokio_util::sync::CancellationToken;

use super::runtime;
use crate::data::downloads::{sanitize_file_name, unique_name};
use crate::data::http::HttpClient;

const MAX_PARALLEL: usize = 4;

#[derive(Debug, Clone, PartialEq)]
pub enum FileStatus {
    Pending,
    Done,
    Failed(String),
    Cancelled,
}

#[derive(Debug, Clone)]
pub struct FileTask {
    pub url: String,
    /// Final (unique, sanitized) file name in the job's folder.
    pub name: String,
    pub status: FileStatus,
}

#[derive(Debug, Clone)]
pub struct Job {
    pub id: u64,
    pub label: String,
    pub dir: PathBuf,
    pub files: Vec<FileTask>,
    cancel: CancellationToken,
}

impl Job {
    fn count(&self, matches: impl Fn(&FileStatus) -> bool) -> usize {
        self.files.iter().filter(|f| matches(&f.status)).count()
    }
    pub fn total(&self) -> usize {
        self.files.len()
    }
    pub fn done(&self) -> usize {
        self.count(|s| *s == FileStatus::Done)
    }
    pub fn failed(&self) -> usize {
        self.count(|s| matches!(s, FileStatus::Failed(_)))
    }
    pub fn cancelled(&self) -> usize {
        self.count(|s| *s == FileStatus::Cancelled)
    }
    pub fn finished(&self) -> bool {
        self.count(|s| *s == FileStatus::Pending) == 0
    }
    /// Fraction of files that are no longer pending.
    pub fn progress(&self) -> f64 {
        if self.files.is_empty() {
            1.0
        } else {
            self.count(|s| *s != FileStatus::Pending) as f64 / self.total() as f64
        }
    }
}

/// What the manager reports, from any thread.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DownloadEvent {
    /// A job was added, updated or removed.
    Changed,
    /// Every file in this job is done, failed or cancelled.
    Finished(u64),
}

type Listener = Box<dyn Fn(DownloadEvent) + Send + Sync>;

struct Inner {
    client: HttpClient,
    jobs: Mutex<(Vec<Job>, u64)>,
    slots: Semaphore,
    listener: Listener,
}

/// Cheap to clone (shares one job list).
#[derive(Clone)]
pub struct DownloadManager {
    inner: Arc<Inner>,
}

impl DownloadManager {
    pub fn new(
        client: HttpClient,
        listener: impl Fn(DownloadEvent) + Send + Sync + 'static,
    ) -> Self {
        Self {
            inner: Arc::new(Inner {
                client,
                jobs: Mutex::default(),
                slots: Semaphore::new(MAX_PARALLEL),
                listener: Box::new(listener),
            }),
        }
    }

    pub fn jobs(&self) -> Vec<Job> {
        self.inner.jobs.lock().unwrap().0.clone()
    }

    pub fn job(&self, id: u64) -> Option<Job> {
        let jobs = self.inner.jobs.lock().unwrap();
        jobs.0.iter().find(|j| j.id == id).cloned()
    }

    pub fn active_count(&self) -> usize {
        let jobs = self.inner.jobs.lock().unwrap();
        jobs.0.iter().filter(|j| !j.finished()).count()
    }

    fn notify(&self, event: DownloadEvent) {
        (self.inner.listener)(event);
    }

    /// Starts downloading `files` (URL, original name) into `dir`.
    /// Returns the job id.
    pub fn start_job(&self, label: &str, dir: PathBuf, files: Vec<(String, String)>) -> u64 {
        let count = files.len();
        let id = {
            let mut jobs = self.inner.jobs.lock().unwrap();
            // Names promised to other running jobs in the same folder
            // aren't on disk yet, but are just as taken.
            let mut taken: HashSet<String> = jobs
                .0
                .iter()
                .filter(|j| j.dir == dir && !j.finished())
                .flat_map(|j| j.files.iter().map(|f| f.name.to_lowercase()))
                .collect();
            let tasks = files
                .into_iter()
                .map(|(url, original)| {
                    let safe = sanitize_file_name(&original);
                    let name = unique_name(&safe, &taken, |candidate| dir.join(candidate).exists());
                    taken.insert(name.to_lowercase());
                    FileTask {
                        url,
                        name,
                        status: FileStatus::Pending,
                    }
                })
                .collect();
            jobs.1 += 1;
            let id = jobs.1;
            jobs.0.push(Job {
                id,
                label: label.to_owned(),
                dir,
                files: tasks,
                cancel: CancellationToken::new(),
            });
            id
        };
        self.notify(DownloadEvent::Changed);
        for index in 0..count {
            self.spawn_file(id, index);
        }
        id
    }

    /// Re-queues a finished job's failed and cancelled files.
    pub fn retry(&self, id: u64) {
        let retry: Vec<usize> = {
            let mut jobs = self.inner.jobs.lock().unwrap();
            let Some(job) = jobs.0.iter_mut().find(|j| j.id == id && j.finished()) else {
                return;
            };
            job.cancel = CancellationToken::new();
            job.files
                .iter_mut()
                .enumerate()
                .filter(|(_, f)| f.status != FileStatus::Done)
                .map(|(i, f)| {
                    f.status = FileStatus::Pending;
                    i
                })
                .collect()
        };
        self.notify(DownloadEvent::Changed);
        for index in retry {
            self.spawn_file(id, index);
        }
    }

    /// Stops a job. Files already saved are kept; the rest are marked
    /// cancelled and can be retried.
    pub fn cancel(&self, id: u64) {
        if let Some(job) = self.job(id) {
            job.cancel.cancel();
        }
    }

    /// Removes a finished job from the list (its files stay on disk).
    pub fn remove_job(&self, id: u64) {
        let mut jobs = self.inner.jobs.lock().unwrap();
        jobs.0.retain(|j| j.id != id || !j.finished());
        drop(jobs);
        self.notify(DownloadEvent::Changed);
    }

    /// Removes every finished job from the list (files stay on disk).
    pub fn clear_finished(&self) {
        let mut jobs = self.inner.jobs.lock().unwrap();
        jobs.0.retain(|j| !j.finished());
        drop(jobs);
        self.notify(DownloadEvent::Changed);
    }

    fn spawn_file(&self, job_id: u64, index: usize) {
        let Some(job) = self.job(job_id) else { return };
        let Some(file) = job.files.get(index) else {
            return;
        };
        let (url, path, cancel) = (file.url.clone(), job.dir.join(&file.name), job.cancel);
        let this = self.clone();
        runtime::spawn(async move {
            let download = async {
                let _slot = this.inner.slots.acquire().await;
                stream_to_file(&this.inner.client, &url, &path).await
            };
            let status = tokio::select! {
                biased;
                () = cancel.cancelled() => {
                    let _ = tokio::fs::remove_file(part_path(&path)).await;
                    FileStatus::Cancelled
                }
                result = download => match result {
                    Ok(()) => FileStatus::Done,
                    Err(err) => FileStatus::Failed(err),
                },
            };
            let finished = {
                let mut jobs = this.inner.jobs.lock().unwrap();
                let Some(job) = jobs.0.iter_mut().find(|j| j.id == job_id) else {
                    return;
                };
                if let Some(file) = job.files.get_mut(index) {
                    file.status = status;
                }
                job.finished()
            };
            this.notify(DownloadEvent::Changed);
            if finished {
                this.notify(DownloadEvent::Finished(job_id));
            }
        });
    }
}

fn part_path(path: &Path) -> PathBuf {
    let name = path.file_name().unwrap_or_default().to_string_lossy();
    path.with_file_name(format!("{name}.part"))
}

/// Streams `url` to `path` via `<path>.part`.
async fn stream_to_file(client: &HttpClient, url: &str, path: &Path) -> Result<(), String> {
    if let Some(dir) = path.parent() {
        tokio::fs::create_dir_all(dir)
            .await
            .map_err(|e| format!("Couldn't create the folder: {e}"))?;
    }
    let part = part_path(path);
    let write_error = |e: std::io::Error| format!("Couldn't write the file: {e}");

    let result = async {
        let mut response = client
            .reqwest()
            .get(url)
            .send()
            .await
            .and_then(|r| r.error_for_status())
            .map_err(|e| match e.status() {
                Some(status) => format!("The server answered {}", status.as_u16()),
                None => "Couldn't connect".to_owned(),
            })?;
        let mut file = tokio::fs::File::create(&part).await.map_err(write_error)?;
        while let Some(chunk) = response
            .chunk()
            .await
            .map_err(|_| "The download was interrupted".to_owned())?
        {
            file.write_all(&chunk).await.map_err(write_error)?;
        }
        file.flush().await.map_err(write_error)?;
        tokio::fs::rename(&part, path).await.map_err(write_error)
    }
    .await;

    if result.is_err() {
        let _ = tokio::fs::remove_file(&part).await;
    }
    result
}
