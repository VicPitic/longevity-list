//// Browsing the catalogue: the category, search and sort a visitor has
//// chosen, which products that leaves, and how the choice is kept in the
//// page address.

import gleam/int
import gleam/list
import gleam/order.{type Order}
import gleam/result
import gleam/string
import gleam/uri
import longevity_list/catalogue.{type Category, type Product, type Shelf}
import longevity_list/money

pub type Filter {
  Filter(showing: Showing, query: String, sort: Sort)
}

pub type Showing {
  Everything
  Only(Category)
}

pub type Sort {
  Recommended
  PriceLowToHigh
  PriceHighToLow
}

/// How the matching products are laid out on the page.
pub type Arrangement {
  /// The full catalogue by priority, one section per shelf.
  ByShelf(List(#(Shelf, List(Product))))
  /// One category under its own heading.
  OneCategory(Category, List(Product))
  /// The full catalogue sorted by price, without sections.
  Ungrouped(List(Product))
}

pub const unfiltered = Filter(showing: Everything, query: "", sort: Recommended)

/// The products that match the filter, in the order they should appear.
pub fn matching(products: List(Product), filter: Filter) -> List(Product) {
  let terms =
    string.lowercase(filter.query)
    |> string.split(" ")
    |> list.filter(fn(term) { term != "" })

  let visible =
    list.filter(products, fn(product) {
      let in_category = case filter.showing {
        Everything -> True
        Only(category) -> list.contains(catalogue.listed_in(product), category)
      }
      let text = searchable_text(product)
      in_category && list.all(terms, string.contains(text, _))
    })

  case filter.sort, filter.showing {
    PriceLowToHigh, _ -> list.sort(visible, cheapest_first)
    PriceHighToLow, _ -> list.sort(visible, dearest_first)
    Recommended, Only(category) ->
      list.sort(visible, fn(a, b) {
        int.compare(relevance(a, category), relevance(b, category))
      })
    Recommended, Everything -> visible
  }
}

pub fn arrange(filter: Filter, visible: List(Product)) -> Arrangement {
  case filter.showing, filter.sort {
    Only(category), _ -> OneCategory(category, visible)
    Everything, Recommended ->
      catalogue.shelves
      |> list.map(fn(shelf) {
        #(shelf, list.filter(visible, fn(product) { product.shelf == shelf }))
      })
      |> list.filter(fn(section) { section.1 != [] })
      |> ByShelf
    Everything, _ -> Ungrouped(visible)
  }
}

/// The products of an arrangement in reading order.
pub fn in_reading_order(arrangement: Arrangement) -> List(Product) {
  case arrangement {
    ByShelf(sections) -> list.flat_map(sections, fn(section) { section.1 })
    OneCategory(_, products) | Ungrouped(products) -> products
  }
}

fn searchable_text(product: Product) -> String {
  [
    [product.title, product.brand],
    list.map(catalogue.listed_in(product), catalogue.category_label),
    [product.summary, product.note, product.tag],
    list.map(product.experts, fn(expert) { expert.name }),
  ]
  |> list.flatten
  |> string.join(" ")
  |> string.lowercase
}

/// The featured product leads, then products filed under the category, then
/// products that are only also listed there.
fn relevance(product: Product, category: Category) -> Int {
  let featured = catalogue.featured_in(category) == Ok(product.id)
  case featured, product.category == category {
    True, _ -> 0
    False, True -> 1
    False, False -> 2
  }
}

fn cheapest_first(a: Product, b: Product) -> Order {
  by_price(a, b, int.compare)
}

fn dearest_first(a: Product, b: Product) -> Order {
  by_price(a, b, fn(x, y) { int.compare(y, x) })
}

/// Quote-only products go last whichever way prices are sorted.
fn by_price(a: Product, b: Product, compare: fn(Int, Int) -> Order) -> Order {
  case money.cents(a.price), money.cents(b.price) {
    Ok(x), Ok(y) -> compare(x, y)
    Error(Nil), Error(Nil) -> order.Eq
    Error(Nil), Ok(_) -> order.Gt
    Ok(_), Error(Nil) -> order.Lt
  }
}

pub fn sort_value(sort: Sort) -> String {
  case sort {
    Recommended -> "recommended"
    PriceLowToHigh -> "low"
    PriceHighToLow -> "high"
  }
}

pub fn sort_from_value(value: String) -> Sort {
  case value {
    "low" -> PriceLowToHigh
    "high" -> PriceHighToLow
    _ -> Recommended
  }
}

/// Reads a filter from the query part of the page address, such as
/// `category=Sleep&q=mask&sort=low`. Anything unrecognised is ignored.
pub fn from_query(query: String) -> Filter {
  let pairs = query_pairs(query)
  let showing =
    list.key_find(pairs, "category")
    |> result.try(catalogue.category_from_label)
    |> result.map(Only)
    |> result.unwrap(Everything)
  Filter(
    showing:,
    query: list.key_find(pairs, "q") |> result.unwrap(""),
    sort: list.key_find(pairs, "sort")
      |> result.map(sort_from_value)
      |> result.unwrap(Recommended),
  )
}

/// Writes the filter into a query, keeping any unrelated parameters that
/// were already there. Defaults are left out so the plain address means the
/// full catalogue.
pub fn to_query(current: String, filter: Filter) -> String {
  let ours = ["category", "q", "sort", "collection"]
  let kept =
    list.filter(query_pairs(current), fn(pair) { !list.contains(ours, pair.0) })
  let category = case filter.showing {
    Everything -> ""
    Only(category) -> catalogue.category_label(category)
  }
  let sort = case filter.sort {
    Recommended -> ""
    sort -> sort_value(sort)
  }
  [#("category", category), #("q", string.trim(filter.query)), #("sort", sort)]
  |> list.filter(fn(pair) { pair.1 != "" })
  |> list.append(kept, _)
  |> uri.query_to_string
}

fn query_pairs(query: String) -> List(#(String, String)) {
  let query = case query {
    "?" <> rest -> rest
    _ -> query
  }
  uri.parse_query(query) |> result.unwrap([])
}
