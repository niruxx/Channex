//! Values and rows on their way to QML, all by way of JSON.

use cxx_qt_lib::{QString, QVariant};
use serde::Serialize;
use serde_json::Value;

use crate::ffi::ffi;

/// Any serializable value as a QML one.
pub fn to_qml(value: &impl Serialize) -> QVariant {
    ffi::variant_from_json(&QString::from(json(value)))
}

/// A QML value as JSON.
pub fn from_qml(value: &QVariant) -> Value {
    serde_json::from_str(&ffi::json_from_variant(value).to_string()).unwrap_or_default()
}

pub fn json(value: &impl Serialize) -> String {
    serde_json::to_string(value).expect("rows are plain data")
}

/// A list model owned by one of our objects, which hands it to QML.
pub struct Rows(*mut ffi::RowModel);

impl Default for Rows {
    fn default() -> Self {
        Self(ffi::new_row_model())
    }
}

impl Drop for Rows {
    fn drop(&mut self) {
        // SAFETY: made by `new_row_model`, and only deleted here.
        unsafe { ffi::delete_row_model(self.0) };
    }
}

impl Rows {
    pub fn pointer(&self) -> *mut ffi::RowModel {
        self.0
    }

    /// See `RowModel::sync`. Only call on the UI thread.
    pub fn sync(&self, json: &str, reset: bool) {
        // SAFETY: valid until dropped, and used only on the UI thread.
        if let Some(model) = unsafe { self.0.as_mut() } {
            let model = unsafe { std::pin::Pin::new_unchecked(model) };
            ffi::sync_rows(model, &QString::from(json), reset);
        }
    }
}
