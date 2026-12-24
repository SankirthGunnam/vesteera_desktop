//! Functions exposed to Dart through flutter_rust_bridge.

pub mod drafting;
pub mod pattern;

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}