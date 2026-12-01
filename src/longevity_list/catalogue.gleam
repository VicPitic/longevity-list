//// The shape of the catalogue: what a product is, which categories and
//// shelves exist, and how each one is named on the page.

import gleam/list
import gleam/string

pub type Product {
  Product(
    id: String,
    /// The category shown in the product details.
    category: Category,
    /// Other categories whose filter should also show this product.
    also_in: List(Category),
    brand: String,
    title: String,
    price: Price,
    billing: Billing,
    upkeep: Upkeep,
    tag: String,
    summary: String,
    note: String,
    link: String,
    /// Background reading kept with the data. The page doesn't show it.
    reference: String,
    shelf: Shelf,
    evidence: Evidence,
    experts: List(Attribution),
    photo: Photo,
  )
}

pub type Category {
  Sleep
  Water
  DeskAndFocus
  SaunaAndRecovery
  IndoorAir
  KitchenAndFood
  Training
  Nutrition
  OralCare
  HealthTracking
  PreventiveCare
  Software
}

pub type Price {
  /// The brand quotes a price on request.
  QuoteOnly
  Free
  /// An estimated price in US dollars.
  Usd(Float)
}

pub type Billing {
  OneOff
  Yearly
}

pub type Upkeep {
  NoUpkeep
  /// A membership renews, or a part such as a filter needs replacing.
  RenewalOrReplacement
}

/// The priority sections of the full catalogue, most useful first.
pub type Shelf {
  StarterPicks
  WearablesAndApps
  ClearNeed
  SpecificSetups
}

pub type Evidence {
  Evidence(outcome: String, reasoning: String, sources: List(Link))
}

pub type Link {
  Link(label: String, url: String)
}

pub type Attribution {
  Attribution(
    kind: Endorsement,
    name: String,
    url: String,
    note: String,
    scope: Scope,
  )
}

pub type Endorsement {
  Suggested
  Used
  Mentioned
  /// The expert describes the general approach, not this product.
  Approach
}

pub type Scope {
  ThisProduct
  /// The source names the brand but not this exact model.
  WholeBrand
}

pub type Photo {
  Photo(width: Int, height: Int)
}

/// Categories in the order their filter tags appear.
pub const categories = [
  Sleep,
  Water,
  DeskAndFocus,
  SaunaAndRecovery,
  IndoorAir,
  KitchenAndFood,
  Training,
  Nutrition,
  OralCare,
  HealthTracking,
  PreventiveCare,
  Software,
]

pub const shelves = [StarterPicks, WearablesAndApps, ClearNeed, SpecificSetups]

pub fn category_label(category: Category) -> String {
  case category {
    Sleep -> "Sleep"
    Water -> "Water"
    DeskAndFocus -> "Desk & focus"
    SaunaAndRecovery -> "Sauna & recovery"
    IndoorAir -> "Indoor air"
    KitchenAndFood -> "Kitchen & food"
    Training -> "Training"
    Nutrition -> "Nutrition"
    OralCare -> "Oral care"
    HealthTracking -> "Health tracking"
    PreventiveCare -> "Preventive care"
    Software -> "Software"
  }
}

/// Finds a category by the label used in links to the site. Older links
/// called the kitchen category "Kitchen & clothing".
pub fn category_from_label(label: String) -> Result(Category, Nil) {
  case label {
    "Kitchen & clothing" -> Ok(KitchenAndFood)
    _ ->
      list.find(categories, fn(category) { category_label(category) == label })
  }
}

pub fn category_icon(category: Category) -> String {
  case category {
    Sleep -> "moon"
    Water -> "water"
    DeskAndFocus | Software -> "desk"
    SaunaAndRecovery -> "heat"
    IndoorAir -> "air"
    KitchenAndFood -> "home"
    Training -> "training"
    Nutrition -> "nutrition"
    OralCare -> "oral"
    HealthTracking | PreventiveCare -> "health"
  }
}

/// The product that leads a category when it is browsed by relevance.
pub fn featured_in(category: Category) -> Result(String, Nil) {
  case category {
    Sleep -> Ok("orion")
    _ -> Error(Nil)
  }
}

pub fn shelf_title(shelf: Shelf) -> String {
  case shelf {
    StarterPicks -> "Starter picks"
    WearablesAndApps -> "Wearables and apps"
    ClearNeed -> "Buy when the need is clear"
    SpecificSetups -> "For specific setups"
  }
}

pub fn shelf_icon(shelf: Shelf) -> String {
  case shelf {
    StarterPicks -> "mark"
    WearablesAndApps -> "catalogue"
    ClearNeed -> "health"
    SpecificSetups -> "desk"
  }
}

/// The shelf's position, as older markup and checks know it.
pub fn shelf_tier(shelf: Shelf) -> Int {
  case shelf {
    StarterPicks -> 1
    WearablesAndApps -> 2
    ClearNeed -> 3
    SpecificSetups -> 4
  }
}

/// Every category a product is listed under, its own first.
pub fn listed_in(product: Product) -> List(Category) {
  [product.category, ..product.also_in]
}

pub fn find(products: List(Product), id: String) -> Result(Product, Nil) {
  list.find(products, fn(product) { product.id == id })
}

/// The name on a product card. The brand leads unless the title already
/// carries it.
pub fn display_name(product: Product) -> String {
  let title_has_brand =
    string.starts_with(
      string.lowercase(product.title),
      string.lowercase(product.brand),
    )
  case
    title_has_brand || product.brand == "IKEA" || product.category == Software
  {
    True -> product.title
    False -> product.brand <> " " <> product.title
  }
}

pub fn attribution_label(attribution: Attribution) -> String {
  let lead = case attribution.kind {
    Suggested -> "Suggested by "
    Used -> "Used by "
    Mentioned -> "Mentioned by "
    Approach -> "Approach from "
  }
  lead <> attribution.name
}

/// Academic or medical credentials of the experts whose general guidance is
/// shown on a card.
pub fn credential(name: String) -> Result(String, Nil) {
  case name {
    "Andrew Huberman" | "Matthew Walker" | "Rhonda Patrick" -> Ok("PhD")
    "Stuart Phillips" | "Valter Longo" -> Ok("PhD")
    "Eric Topol" | "Peter Attia" -> Ok("MD")
    _ -> Error(Nil)
  }
}

/// The portrait file for an expert, when the site has one.
pub fn portrait(name: String) -> Result(String, Nil) {
  case name {
    "Andrew Huberman" -> Ok("portraits/andrew.webp")
    "Bryan Johnson" -> Ok("portraits/bryan.webp")
    "David Goggins" -> Ok("portraits/david.webp")
    "Peter Attia" -> Ok("portraits/attia.webp")
    "Matthew Walker" -> Ok("portraits/walker.webp")
    "Alexandru (@pondorasti)" -> Ok("portraits/pondorasti.webp")
    _ -> Error(Nil)
  }
}

pub fn photo_path(product: Product) -> String {
  "images/" <> product.id <> ".png"
}
