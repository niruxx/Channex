//! Channex's UI-independent core.
//!
//! - [`data`]: imageboard models, HTTP, site adapters, comment parsing,
//!   persisted settings and bookmarks. Pure logic and parsing.
//! - [`engine`]: the running parts built on it: app state with change
//!   events, the download manager, media streaming and the image cache.
//! - [`view`]: the rows and labels the UI shows, built from the models.
//!
//! Nothing here knows about Qt, so all of it is tested on its own (see
//! `tests/`); the UI crate only exposes it to QML.

pub mod data;
pub mod engine;
pub mod view;
