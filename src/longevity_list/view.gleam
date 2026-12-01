//// The page, drawn from the model. Styles and the icon sprite live in
//// `web/index.html`; class names here match that stylesheet.

import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import longevity_list/app.{
  type Dialog, type Model, type Msg, DetailDialog, DialogClosed, ShortlistDialog,
  UserClearedFilters, UserDismissedDialog, UserOpenedDetail, UserOpenedShortlist,
  UserPickedCategory, UserPickedSort, UserToggledSaved, UserTypedSearch,
}
import longevity_list/browse.{
  type Arrangement, type Showing, ByShelf, Everything, OneCategory, Only,
  PriceHighToLow, PriceLowToHigh, Recommended, Ungrouped,
}
import longevity_list/catalogue.{
  type Attribution, type Product, Approach, Software, Suggested, Used,
  WholeBrand,
}
import longevity_list/money
import longevity_list/products
import longevity_list/shortlist
import lustre/attribute.{type Attribute, attribute, class}
import lustre/element.{type Element, text}
import lustre/element/html
import lustre/element/keyed
import lustre/element/svg
import lustre/event

const repository = "https://github.com/VicPitic/longevity-list"

/// How many product photos load straight away instead of lazily.
const eager_photos = 5

pub fn view(model: Model) -> Element(Msg) {
  element.fragment([
    masthead(model),
    html.main([class("shell")], [intro(model), catalogue_section(model)]),
    footer(),
    detail_dialog(model),
    shortlist_dialog(model),
    html.span(
      [class("sr-only"), attribute.id("save-status"), attribute.role("status")],
      [text(model.announcement)],
    ),
  ])
}

// MASTHEAD AND INTRO ----------------------------------------------------------

fn masthead(model: Model) -> Element(Msg) {
  html.header([class("masthead"), attribute.id("top")], [
    html.div([class("shell")], [
      html.span([class("wordmark")], [
        html.span([class("mark")], [icon("mark")]),
        text("Longevity List"),
      ]),
      html.div([class("masthead-actions")], [
        html.button(
          [
            attribute.type_("button"),
            class("shortcut"),
            attribute.id("open-shortlist"),
            on_click_with_pointer(UserOpenedShortlist),
          ],
          [
            icon("bag"),
            text("Shortlist "),
            html.span([class("count"), attribute.id("saved-count")], [
              text(int.to_string(list.length(model.saved))),
            ]),
          ],
        ),
        html.a(
          [
            class("github-mark"),
            attribute.href(repository),
            attribute.aria_label("View source on GitHub"),
            attribute.title("View source on GitHub"),
          ],
          [github_logo()],
        ),
      ]),
    ]),
  ])
}

fn intro(model: Model) -> Element(Msg) {
  html.section([class("intro"), attribute.aria_labelledby("page-title")], [
    html.div([], [
      html.h1([attribute.id("page-title")], [text("The longevity shortlist")]),
      html.p([attribute.id("intro-description")], [
        text(
          "Practical picks for better sleep, stronger training, and everyday health.",
        ),
      ]),
    ]),
    html.label([class("search-wrap")], [
      html.span([class("sr-only")], [text("Search products")]),
      icon("search"),
      html.input([
        attribute.type_("search"),
        attribute.id("search"),
        attribute.name("product-search"),
        attribute.placeholder("Search products…"),
        attribute.autocomplete("off"),
        attribute.value(model.filter.query),
        event.on_input(UserTypedSearch),
      ]),
    ]),
  ])
}

// CATALOGUE -------------------------------------------------------------------

fn catalogue_section(model: Model) -> Element(Msg) {
  let visible = browse.matching(products.all, model.filter)
  let count = list.length(visible)
  let noun = case count {
    1 -> " product"
    _ -> " products"
  }

  html.section(
    [
      class("catalogue"),
      attribute.id("catalogue"),
      attribute.aria_label("Browse products"),
    ],
    [
      html.div(
        [
          class("category-tags"),
          attribute.id("category-filter"),
          attribute.role("group"),
          attribute.aria_label("Product categories"),
        ],
        [
          category_tag(model, Everything),
          ..list.map(catalogue.categories, fn(category) {
            category_tag(model, Only(category))
          })
        ],
      ),
      html.div([class("result-line")], [
        html.span([], [
          html.span([attribute.id("results"), attribute.role("status")], [
            text(int.to_string(count) <> noun),
          ]),
          text(" · Est. prices in USD"),
        ]),
        sort_control(model),
      ]),
      html.div(
        [class("shelves"), attribute.id("products")],
        shelves(model, browse.arrange(model.filter, visible)),
      ),
      html.div(
        [class("empty"), attribute.id("empty"), attribute.hidden(count > 0)],
        [
          html.strong([], [text("No matching products")]),
          html.p([], [
            text("Try a broader search or choose another category."),
          ]),
          html.button(
            [
              attribute.type_("button"),
              attribute.id("reset"),
              class("secondary"),
              event.on_click(UserClearedFilters),
            ],
            [text("Clear Filters")],
          ),
        ],
      ),
      html.noscript([], [
        text("Enable JavaScript to filter the catalogue and save products."),
      ]),
    ],
  )
}

fn category_tag(model: Model, showing: Showing) -> Element(Msg) {
  let #(label, symbol) = case showing {
    Everything -> #("All", "catalogue")
    Only(category) -> #(
      catalogue.category_label(category),
      catalogue.category_icon(category),
    )
  }
  html.button(
    [
      attribute.type_("button"),
      class("category-tag"),
      attribute.data("category", label),
      attribute.aria_pressed(truth(model.filter.showing == showing)),
      event.on_click(UserPickedCategory(showing)),
    ],
    [icon(symbol), text(label)],
  )
}

fn sort_control(model: Model) -> Element(Msg) {
  let default_label = case model.filter.showing {
    Everything -> "By priority"
    Only(_) -> "By relevance"
  }
  let option = fn(sort, label) {
    html.option(
      [
        attribute.value(browse.sort_value(sort)),
        attribute.selected(model.filter.sort == sort),
      ],
      label,
    )
  }
  html.label([class("sort-wrap")], [
    html.span([class("sr-only")], [text("Sort products")]),
    html.select(
      [
        attribute.id("sort"),
        attribute.name("sort"),
        event.on_change(UserPickedSort),
      ],
      [
        option(Recommended, default_label),
        option(PriceLowToHigh, "Price: low to high"),
        option(PriceHighToLow, "Price: high to low"),
      ],
    ),
    icon("down"),
  ])
}

fn shelves(model: Model, arrangement: Arrangement) -> List(Element(Msg)) {
  let eager =
    browse.in_reading_order(arrangement)
    |> list.take(eager_photos)
    |> list.map(fn(product) { product.id })
  let grid = fn(items: List(Product), heading) {
    keyed.div(
      [class("grid")],
      list.map(items, fn(product) {
        #(
          product.id,
          card(model, product, heading, list.contains(eager, product.id)),
        )
      }),
    )
  }

  case arrangement {
    ByShelf(sections) ->
      list.map(sections, fn(section) {
        let #(shelf, items) = section
        html.section(
          [
            class("shelf"),
            attribute.data("tier", int.to_string(catalogue.shelf_tier(shelf))),
          ],
          [
            html.h2([class("shelf-title")], [
              icon(catalogue.shelf_icon(shelf)),
              text(catalogue.shelf_title(shelf)),
            ]),
            grid(items, html.h3),
          ],
        )
      })
    OneCategory(_, []) | Ungrouped([]) -> []
    OneCategory(category, items) -> [
      html.section([class("shelf")], [
        html.h2([class("shelf-title")], [
          icon(catalogue.category_icon(category)),
          text(catalogue.category_label(category)),
        ]),
        grid(items, html.h3),
      ]),
    ]
    // Without section headings, each card title is a second-level heading.
    Ungrouped(items) -> [grid(items, html.h2)]
  }
}

fn card(
  model: Model,
  product: Product,
  heading: fn(List(Attribute(Msg)), List(Element(Msg))) -> Element(Msg),
  eager: Bool,
) -> Element(Msg) {
  let name = catalogue.display_name(product)
  let badges = portrait_badges(product)
  let badges_id = "portraits-" <> product.id
  let #(described_by, portraits) = case badges {
    [] -> #([], element.none())
    _ -> #(
      [attribute.aria_describedby(badges_id)],
      html.span([class("card-portraits"), attribute.id(badges_id)], badges),
    )
  }

  html.article([class("card"), attribute.data("product", product.id)], [
    html.div([class("card-visual")], [photo(product, eager)]),
    html.div([class("card-copy")], [
      html.div([class("card-line")], [
        heading([class("card-title")], [
          html.button(
            [
              class("card-open"),
              attribute.type_("button"),
              attribute.data("detail", product.id),
              attribute.aria_label("Details for " <> name),
              on_click_with_pointer(UserOpenedDetail(product.id, _)),
              ..described_by
            ],
            [text(name), portraits],
          ),
        ]),
        html.span([class("money")], [text(money.label(product))]),
      ]),
    ]),
    html.button(
      [
        class("save"),
        attribute.type_("button"),
        attribute.data("save", product.id),
        attribute.aria_pressed(
          truth(shortlist.contains(model.saved, product.id)),
        ),
        attribute.aria_label("Save " <> product.title),
        event.on_click(UserToggledSaved(product.id)),
      ],
      [icon("heart")],
    ),
  ])
}

/// One small portrait per expert: first those who suggested or use the
/// product, then credentialed experts whose general guidance it follows.
fn portrait_badges(product: Product) -> List(Element(Msg)) {
  let direct =
    list.filter(product.experts, fn(expert) {
      expert.kind == Suggested || expert.kind == Used
    })
  let guidance =
    list.filter(product.experts, fn(expert) {
      expert.kind == Approach && catalogue.credential(expert.name) != Error(Nil)
    })
  list.append(direct, guidance)
  |> unique_by_name
  |> list.map(portrait_badge)
}

fn unique_by_name(experts: List(Attribution)) -> List(Attribution) {
  list.fold(experts, [], fn(kept, expert) {
    case list.any(kept, fn(other: Attribution) { other.name == expert.name }) {
      True -> kept
      False -> [expert, ..kept]
    }
  })
  |> list.reverse
}

fn portrait_badge(expert: Attribution) -> Element(Msg) {
  let label = case expert.kind, catalogue.credential(expert.name) {
    Approach, Ok(credential) ->
      "Guidance from "
      <> expert.name
      <> ", "
      <> credential
      <> " (general approach)"
    _, _ ->
      case expert.scope {
        WholeBrand -> catalogue.attribution_label(expert) <> " (brand)"
        _ -> catalogue.attribution_label(expert)
      }
  }
  let style = case expert.kind {
    Approach -> "card-portrait approach"
    _ -> "card-portrait"
  }
  let face = case catalogue.portrait(expert.name) {
    Ok(path) ->
      html.img([
        attribute.src(path),
        attribute.width(23),
        attribute.height(23),
        attribute.alt(""),
      ])
    Error(Nil) -> icon("person")
  }
  html.span(
    [
      class(style),
      attribute.role("img"),
      attribute.aria_label(label),
      attribute.title(label),
    ],
    [face],
  )
}

fn photo(product: Product, eager: Bool) -> Element(Msg) {
  html.img([
    attribute.src(catalogue.photo_path(product)),
    attribute.width(product.photo.width),
    attribute.height(product.photo.height),
    attribute.loading(case eager {
      True -> "eager"
      False -> "lazy"
    }),
    attribute.alt(""),
  ])
}

// PRODUCT DETAILS -------------------------------------------------------------

fn detail_dialog(model: Model) -> Element(Msg) {
  html.dialog(
    [
      attribute.id(app.dialog_id(DetailDialog)),
      class("detail"),
      attribute.aria_labelledby("detail-title"),
      ..dialog_events(DetailDialog)
    ],
    case model.detail {
      None -> []
      Some(product) -> [detail(model, product)]
    },
  )
}

fn detail(model: Model, product: Product) -> Element(Msg) {
  let save_label = case shortlist.contains(model.saved, product.id) {
    True -> "Remove From Shortlist"
    False -> "Save to Shortlist"
  }
  let visit_label = case product.category {
    Software -> "View App"
    _ -> "View Product"
  }

  html.div([class("detail-layout")], [
    html.div([class("detail-visual")], [photo(product, True)]),
    close_button(DetailDialog, "Close product details", autofocus: True),
    html.div([class("detail-copy")], [
      html.span([class("meta")], [
        text(
          product.brand <> " · " <> catalogue.category_label(product.category),
        ),
      ]),
      html.h2([attribute.id("detail-title")], [text(product.title)]),
      html.p([class("money")], [text(money.description(product))]),
      html.p([class("why")], [text(product.summary <> " " <> product.note)]),
      html.div([class("actions")], [
        html.a([class("primary"), attribute.href(product.link), ..new_tab()], [
          text(visit_label),
        ]),
        html.button(
          [
            attribute.type_("button"),
            class("secondary"),
            attribute.data("save", product.id),
            event.on_click(UserToggledSaved(product.id)),
          ],
          [text(save_label)],
        ),
      ]),
      evidence(product),
      expert_sources(product),
    ]),
  ])
}

fn evidence(product: Product) -> Element(Msg) {
  html.section(
    [class("evidence-note"), attribute.aria_label("Evidence and fit")],
    [
      html.h3([class("meta")], [text("Evidence and Fit")]),
      html.p([], [
        html.strong([], [text(product.evidence.outcome <> ".")]),
        text(" " <> product.evidence.reasoning),
      ]),
      html.ul(
        [],
        list.map(product.evidence.sources, fn(source) {
          html.li([], [
            html.a([attribute.href(source.url), ..new_tab()], [
              text(source.label),
            ]),
          ])
        }),
      ),
    ],
  )
}

fn expert_sources(product: Product) -> Element(Msg) {
  case product.experts {
    [] -> element.none()
    experts ->
      html.section(
        [class("brain-sources"), attribute.aria_label("Expert sources")],
        [
          html.h3([class("meta")], [text("Expert Sources")]),
          html.ul(
            [],
            list.map(experts, fn(expert) {
              html.li([], [
                html.a([attribute.href(expert.url), ..new_tab()], [
                  text(catalogue.attribution_label(expert)),
                ]),
                text(". " <> expert.note),
              ])
            }),
          ),
        ],
      )
  }
}

// SHORTLIST -------------------------------------------------------------------

fn shortlist_dialog(model: Model) -> Element(Msg) {
  let selected = shortlist.products(model.saved, products.all)
  let summary = shortlist.summarise(selected)
  let spent = int.min(summary.total, shortlist.budget)

  html.dialog(
    [
      attribute.id(app.dialog_id(ShortlistDialog)),
      class("shortlist"),
      attribute.aria_labelledby("shortlist-title"),
      ..dialog_events(ShortlistDialog)
    ],
    [
      html.div([class("shortlist-layout")], [
        html.header([], [
          html.h2([attribute.id("shortlist-title")], [text("Your Shortlist")]),
          close_button(ShortlistDialog, "Close shortlist", autofocus: False),
        ]),
        html.div([class("saved-body"), attribute.id("saved-items")], [
          case selected {
            [] ->
              html.p([class("saved-empty")], [
                text("Save products with the heart to compare prices here."),
              ])
            _ ->
              keyed.ul(
                [class("saved-list")],
                list.map(selected, fn(product) {
                  #(product.id, saved_item(product))
                }),
              )
          },
        ]),
        html.div([class("budget")], [
          html.div([class("total")], [
            html.strong([], [text("Estimated subtotal")]),
            html.strong([attribute.id("subtotal"), class("money")], [
              text(money.format(summary.total)),
            ]),
          ]),
          html.progress(
            [
              attribute.max(int.to_string(shortlist.budget / 100)),
              attribute.value(money.decimal(spent)),
              attribute.aria_label(
                "Estimated spending against "
                <> money.format(shortlist.budget)
                <> " budget",
              ),
            ],
            [],
          ),
          html.p([attribute.id("budget-message"), attribute.role("status")], [
            text(shortlist.budget_message(summary)),
          ]),
        ]),
      ]),
    ],
  )
}

fn saved_item(product: Product) -> Element(Msg) {
  html.li([class("saved-item")], [
    photo(product, False),
    html.div([], [
      html.p([], [
        html.a([attribute.href(product.link), ..new_tab()], [
          text(product.title),
        ]),
      ]),
      html.p([class("saved-price")], [text(money.label(product))]),
    ]),
    html.button(
      [
        class("close"),
        attribute.type_("button"),
        attribute.data("save", product.id),
        attribute.aria_label("Remove " <> product.title),
        event.on_click(UserToggledSaved(product.id)),
      ],
      [icon("close")],
    ),
  ])
}

// FOOTER ----------------------------------------------------------------------

fn footer() -> Element(Msg) {
  let by_sa = #(
    "https://creativecommons.org/licenses/by-sa/4.0/",
    "CC BY-SA 4.0",
  )
  let by = #("https://creativecommons.org/licenses/by/4.0/", "CC BY 4.0")
  let credit = fn(file, credit, licence) {
    html.li([], [
      html.a(
        [attribute.href("https://commons.wikimedia.org/wiki/File:" <> file)],
        [
          text(credit),
        ],
      ),
      text(" · "),
      case licence {
        Ok(#(url, name)) -> html.a([attribute.href(url)], [text(name)])
        Error(name) -> text(name)
      },
      text(" (cropped)"),
    ])
  }

  html.footer([], [
    html.div([class("shell")], [
      html.span([class("wordmark")], [text("Longevity List")]),
      html.p([], [
        text("Product prices, availability, and shipping vary by country."),
      ]),
      html.details([class("photo-credits")], [
        html.summary([], [text("Portrait credits")]),
        html.ul([], [
          credit(
            "Andrew_D._Huberman,_Ph.D..jpg",
            "Andrew Huberman by Jamesbrianbounds",
            Ok(by_sa),
          ),
          credit(
            "Bryan_Johnson_2026.jpg",
            "Bryan Johnson by M Robertson",
            Ok(by),
          ),
          credit(
            "Supersoldier_David_Goggins.png",
            "David Goggins via Wikimedia Commons",
            Error("CC0"),
          ),
          credit(
            "Peter_Attia_in_2025.jpg",
            "Peter Attia by Jop van Velthuis",
            Ok(by_sa),
          ),
          credit(
            "Matt_Scientist_Headshot.jpg",
            "Matthew Walker by Remdreamer",
            Ok(by_sa),
          ),
          html.li([], [
            html.a([attribute.href("https://x.com/pondorasti")], [
              text("Alexandru’s profile photo on X"),
            ]),
          ]),
        ]),
      ]),
    ]),
  ])
}

// SHARED PIECES ---------------------------------------------------------------

/// An icon from the sprite in `web/index.html`.
fn icon(name: String) -> Element(Msg) {
  svg.svg([class("icon"), attribute.aria_hidden(True)], [
    svg.use_([attribute.href("#i-" <> name)]),
  ])
}

fn github_logo() -> Element(Msg) {
  svg.svg([attribute("viewBox", "0 0 24 24"), attribute.aria_hidden(True)], [
    svg.path([
      attribute(
        "d",
        "M10.226 17.284c-2.965-.36-5.054-2.493-5.054-5.256 0-1.123.404-2.336 1.078-3.144-.292-.741-.247-2.314.09-2.965.898-.112 2.111.36 2.83 1.01.853-.269 1.752-.404 2.853-.404 1.1 0 1.999.135 2.807.382.696-.629 1.932-1.1 2.83-.988.315.606.36 2.179.067 2.942.72.854 1.101 2 1.101 3.167 0 2.763-2.089 4.852-5.098 5.234.763.494 1.28 1.572 1.28 2.807v2.336c0 .674.561 1.056 1.235.786 4.066-1.55 7.255-5.615 7.255-10.646C23.5 6.188 18.334 1 11.978 1 5.62 1 .5 6.188.5 12.545c0 4.986 3.167 9.12 7.435 10.669.606.225 1.19-.18 1.19-.786V20.63a2.9 2.9 0 0 1-1.078.224c-1.483 0-2.359-.808-2.987-2.313-.247-.607-.517-.966-1.034-1.033-.27-.023-.359-.135-.359-.27 0-.27.45-.471.898-.471.652 0 1.213.404 1.797 1.235.45.651.921.943 1.483.943.561 0 .92-.202 1.437-.719.382-.381.674-.718.944-.943",
      ),
    ]),
  ])
}

fn close_button(
  dialog: Dialog,
  label: String,
  autofocus autofocus: Bool,
) -> Element(Msg) {
  html.button(
    [
      attribute.type_("button"),
      class("close"),
      attribute.data("close", ""),
      attribute.autofocus(autofocus),
      attribute.aria_label(label),
      event.on_click(UserDismissedDialog(dialog)),
    ],
    [icon("close")],
  )
}

/// A click on the dialog element itself lands on its backdrop, because the
/// dialog's content fills it edge to edge. That click dismisses the dialog.
/// The `close` event also covers the Escape key.
fn dialog_events(dialog: Dialog) -> List(Attribute(Msg)) {
  let backdrop_click = {
    use tag <- decode.subfield(["target", "tagName"], decode.string)
    case tag {
      "DIALOG" -> decode.success(UserDismissedDialog(dialog))
      _ ->
        decode.failure(UserDismissedDialog(dialog), "a click on the backdrop")
    }
  }
  [
    event.on("click", backdrop_click),
    event.on("close", decode.success(DialogClosed(dialog))),
  ]
}

/// A click handler that also reports whether a pointer made the click.
/// Keyboard and assistive-technology activation report a click count of
/// zero, and those openings skip the entrance animation.
fn on_click_with_pointer(to_msg: fn(Bool) -> Msg) -> Attribute(Msg) {
  event.on("click", {
    use clicks <- decode.field("detail", decode.int)
    decode.success(to_msg(clicks > 0))
  })
}

fn new_tab() -> List(Attribute(Msg)) {
  [attribute.target("_blank"), attribute.rel("noopener noreferrer")]
}

fn truth(value: Bool) -> String {
  case value {
    True -> "true"
    False -> "false"
  }
}
