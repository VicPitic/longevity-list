//// The page's state and everything that can change it.

import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import longevity_list/browse.{type Filter, type Showing, Everything, Filter}
import longevity_list/browser
import longevity_list/catalogue.{type Product}
import longevity_list/products
import longevity_list/shortlist
import lustre/effect.{type Effect}

pub type Model {
  Model(
    filter: Filter,
    /// Ids of the saved products, oldest first.
    saved: List(String),
    /// The product in the details dialog. It stays after the dialog closes
    /// so the dialog doesn't empty while it disappears.
    detail: Option(Product),
    shortlist_open: Bool,
    /// The latest save or removal, announced to screen readers.
    announcement: String,
  )
}

/// What the page knows from the browser when it starts.
pub type Start {
  Start(query: String, stored_shortlist: String)
}

pub type Dialog {
  DetailDialog
  ShortlistDialog
}

pub type Msg {
  UserPickedCategory(Showing)
  UserTypedSearch(String)
  UserPickedSort(String)
  UserClearedFilters
  UserToggledSaved(id: String)
  UserOpenedDetail(id: String, with_pointer: Bool)
  UserOpenedShortlist(with_pointer: Bool)
  UserDismissedDialog(Dialog)
  DialogClosed(Dialog)
  BrowserChangedHistory(query: String)
}

pub fn dialog_id(dialog: Dialog) -> String {
  case dialog {
    DetailDialog -> "detail"
    ShortlistDialog -> "shortlist"
  }
}

/// The starting state, without any browser effects. The build uses this to
/// prerender the page.
pub fn initial(start: Start) -> Model {
  Model(
    filter: browse.from_query(start.query),
    saved: shortlist.decode(start.stored_shortlist, products.all),
    detail: None,
    shortlist_open: False,
    announcement: "",
  )
}

pub fn init(start: Start) -> #(Model, Effect(Msg)) {
  let watch_history =
    effect.from(fn(dispatch) {
      browser.on_history_change(fn(query) {
        dispatch(BrowserChangedHistory(query))
      })
    })
  #(initial(start), watch_history)
}

pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    UserPickedCategory(showing) ->
      filtered(model, Filter(..model.filter, showing:))

    UserTypedSearch(query) -> filtered(model, Filter(..model.filter, query:))

    UserPickedSort(value) ->
      filtered(
        model,
        Filter(..model.filter, sort: browse.sort_from_value(value)),
      )

    UserClearedFilters -> {
      let #(model, sync) =
        filtered(model, Filter(..model.filter, showing: Everything, query: ""))
      let refocus =
        after_render(fn() {
          browser.scroll_to_start("#category-filter")
          browser.focus("#search")
        })
      #(model, effect.batch([sync, refocus]))
    }

    UserToggledSaved(id) -> toggle_saved(model, id)

    UserOpenedDetail(id, with_pointer) ->
      case catalogue.find(products.all, id) {
        Error(Nil) -> #(model, effect.none())
        Ok(product) -> #(
          Model(..model, detail: Some(product)),
          after_render(fn() {
            browser.show_modal(dialog_id(DetailDialog), "rise", with_pointer)
          }),
        )
      }

    UserOpenedShortlist(with_pointer) -> #(
      Model(..model, shortlist_open: True),
      after_render(fn() {
        browser.show_modal(dialog_id(ShortlistDialog), "slide", with_pointer)
      }),
    )

    UserDismissedDialog(dialog) -> #(
      model,
      effect.from(fn(_) { browser.close_dialog(dialog_id(dialog)) }),
    )

    DialogClosed(ShortlistDialog) -> #(
      Model(..model, shortlist_open: False),
      effect.none(),
    )

    DialogClosed(DetailDialog) -> #(model, effect.none())

    BrowserChangedHistory(query) -> #(
      Model(..model, filter: browse.from_query(query)),
      effect.none(),
    )
  }
}

/// Applies a new filter and mirrors it in the page address, so the view can
/// be reloaded or shared.
fn filtered(model: Model, filter: Filter) -> #(Model, Effect(Msg)) {
  let sync =
    effect.from(fn(_) {
      browser.replace_query(browse.to_query(browser.location_search(), filter))
    })
  #(Model(..model, filter:), sync)
}

fn toggle_saved(model: Model, id: String) -> #(Model, Effect(Msg)) {
  case catalogue.find(products.all, id) {
    Error(Nil) -> #(model, effect.none())
    Ok(product) -> {
      let was_saved = shortlist.contains(model.saved, id)
      let saved = shortlist.toggle(model.saved, id)
      let verb = case was_saved {
        True -> "Removed "
        False -> "Saved "
      }
      let store =
        effect.from(fn(_) {
          browser.write_store(shortlist.storage_key, shortlist.encode(saved))
        })
      // Removing a row in the open shortlist takes the focused button with
      // it. Focus moves to the row that takes its place, or to the close
      // button once the list is empty.
      let refocus = case model.shortlist_open {
        False -> effect.none()
        True -> {
          let row = position(model.saved, id) |> result.unwrap(0)
          after_render(fn() {
            browser.focus_nth(
              "#saved-items [data-save]",
              row,
              "#shortlist [data-close]",
            )
          })
        }
      }
      #(
        Model(..model, saved:, announcement: verb <> product.title),
        effect.batch([store, refocus]),
      )
    }
  }
}

fn position(items: List(String), wanted: String) -> Result(Int, Nil) {
  list.index_map(items, fn(item, index) { #(item, index) })
  |> list.key_find(wanted)
}

/// Runs once the view reflects the new state, before the browser paints.
fn after_render(run: fn() -> Nil) -> Effect(Msg) {
  effect.before_paint(fn(_, _) { run() })
}
