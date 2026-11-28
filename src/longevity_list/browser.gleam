//// Typed bindings to the browser: the page address, storage, dialogs and
//// focus. The JavaScript side is `browser_ffi.mjs`.

/// The query part of the page address, with its leading `?`.
@external(javascript, "./browser_ffi.mjs", "locationSearch")
pub fn location_search() -> String

/// Replaces the query of the page address without adding a history entry.
@external(javascript, "./browser_ffi.mjs", "replaceQuery")
pub fn replace_query(query: String) -> Nil

/// Calls back with the new query when the visitor moves through history.
@external(javascript, "./browser_ffi.mjs", "onHistoryChange")
pub fn on_history_change(callback: fn(String) -> Nil) -> Nil

/// Reads a stored value. Gives an empty string when there is none or when
/// storage is unavailable.
@external(javascript, "./browser_ffi.mjs", "readStore")
pub fn read_store(key: String) -> String

@external(javascript, "./browser_ffi.mjs", "writeStore")
pub fn write_store(key: String, value: String) -> Nil

/// Opens the dialog with this id as a modal. `entrance` is `"rise"` or
/// `"slide"` and plays only when `animate` is true and the visitor hasn't
/// asked for reduced motion.
@external(javascript, "./browser_ffi.mjs", "showModal")
pub fn show_modal(id: String, entrance: String, animate: Bool) -> Nil

@external(javascript, "./browser_ffi.mjs", "closeDialog")
pub fn close_dialog(id: String) -> Nil

@external(javascript, "./browser_ffi.mjs", "focus")
pub fn focus(selector: String) -> Nil

/// Focuses the element at `index` among those matching `selector`, or the
/// last one before it. With no match, focuses `fallback`.
@external(javascript, "./browser_ffi.mjs", "focusNth")
pub fn focus_nth(selector: String, index: Int, fallback: String) -> Nil

@external(javascript, "./browser_ffi.mjs", "scrollToStart")
pub fn scroll_to_start(selector: String) -> Nil

@external(javascript, "./browser_ffi.mjs", "removeChildren")
pub fn remove_children(selector: String) -> Nil
