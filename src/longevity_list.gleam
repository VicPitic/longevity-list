//// Longevity List: a catalogue of practical products for sleep, training and
//// everyday health. This is the browser entry point.

import longevity_list/app.{Start}
import longevity_list/browse.{Recommended}
import longevity_list/browser
import longevity_list/shortlist
import longevity_list/view
import lustre

const root = "#app"

pub fn main() -> Nil {
  let start =
    Start(
      query: browser.location_search(),
      stored_shortlist: browser.read_store(shortlist.storage_key),
    )

  // Lustre adopts the prerendered page and replays the value of each form
  // control as if the visitor had just entered it. The prerendered sort
  // control always says "by priority", which would override a sort order
  // asked for in the address. In that case the page is drawn from scratch.
  case browse.from_query(start.query).sort {
    Recommended -> Nil
    _ -> browser.remove_children(root)
  }

  let catalogue = lustre.application(app.init, app.update, view.view)
  let assert Ok(_) = lustre.start(catalogue, root, start)
  Nil
}
