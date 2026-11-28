//// Renders the page to HTML at build time, so the catalogue is readable
//// before the script loads, and by crawlers and browsers without scripts.

import longevity_list/app.{Start}
import longevity_list/view
import lustre/element

pub fn html() -> String {
  app.initial(Start(query: "", stored_shortlist: ""))
  |> view.view
  |> element.to_string
}
