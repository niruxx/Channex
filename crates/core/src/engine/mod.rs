//! The running parts of the app, with no UI in them. Module map:
//!
//! - [`runtime`]: the background runtime for network work
//! - [`state`]: settings, bookmarks and board lists, with change events
//! - [`download_manager`]: download jobs
//! - [`images`]: thumbnails and icons, cached on disk
//! - [`stream`]: seekable media over HTTP range requests
//! - [`window_state`]: window size, layout and the last board

pub mod download_manager;
pub mod images;
pub mod runtime;
pub mod state;
pub mod stream;
pub mod window_state;
