//// The visitor's shortlist: the saved product ids, what they add up to, and
//// how the list is stored between visits.

import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import longevity_list/catalogue.{type Product, RenewalOrReplacement}
import longevity_list/money

/// The browser storage key. It predates the site's current name and stays
/// the same so existing shortlists carry over.
pub const storage_key = "everyday-goods-shortlist-v1"

/// The budget the subtotal is measured against, in cents.
pub const budget = 200_000

pub type Summary {
  Summary(
    /// The estimated subtotal in cents, leaving out quote-only products.
    total: Int,
    has_quotes: Bool,
    has_upkeep: Bool,
  )
}

pub fn contains(saved: List(String), id: String) -> Bool {
  list.contains(saved, id)
}

/// Saves the product, or removes it if it was already saved. New products
/// go to the end of the list.
pub fn toggle(saved: List(String), id: String) -> List(String) {
  case list.contains(saved, id) {
    True -> list.filter(saved, fn(other) { other != id })
    False -> list.append(saved, [id])
  }
}

/// The saved products in the order they were saved.
pub fn products(saved: List(String), all: List(Product)) -> List(Product) {
  list.filter_map(saved, catalogue.find(all, _))
}

pub fn summarise(selected: List(Product)) -> Summary {
  let amounts = list.map(selected, fn(product) { money.cents(product.price) })
  Summary(
    total: list.fold(amounts, 0, fn(sum, amount) {
      case amount {
        Ok(cents) -> sum + cents
        Error(Nil) -> sum
      }
    }),
    has_quotes: list.contains(amounts, Error(Nil)),
    has_upkeep: list.any(selected, fn(product) {
      product.upkeep == RenewalOrReplacement
    }),
  )
}

/// The sentence under the subtotal.
pub fn budget_message(summary: Summary) -> String {
  let difference = summary.total - budget
  let standing = case difference > 0 {
    True -> money.format(difference) <> " over budget"
    False ->
      money.format(int.negate(difference))
      <> " left in your "
      <> money.format(budget)
      <> " budget"
  }
  let quotes = case summary.has_quotes {
    True -> ". Excludes items requiring a quote."
    False -> "."
  }
  let upkeep = case summary.has_upkeep {
    True -> " See product details for renewal or replacement costs."
    False -> ""
  }
  standing <> quotes <> upkeep
}

/// Reads a stored shortlist: a JSON array of product ids. Ids the catalogue
/// no longer has are dropped, and anything unreadable gives an empty list.
pub fn decode(stored: String, all: List(Product)) -> List(String) {
  let entry: decode.Decoder(Option(String)) =
    decode.one_of(decode.map(decode.string, Some), [decode.success(None)])
  case json.parse(stored, decode.list(entry)) {
    Error(_) -> []
    Ok(entries) ->
      option.values(entries)
      |> list.filter(fn(id) { catalogue.find(all, id) != Error(Nil) })
      |> list.unique
  }
}

pub fn encode(saved: List(String)) -> String {
  json.array(saved, json.string) |> json.to_string
}
