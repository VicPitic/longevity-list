//// Prices, counted in cents so that sums stay exact.

import gleam/float
import gleam/int
import gleam/list
import gleam/string
import longevity_list/catalogue.{
  type Price, type Product, Free, QuoteOnly, Usd, Yearly,
}

/// The price in cents. A quote-only product has no amount.
pub fn cents(price: Price) -> Result(Int, Nil) {
  case price {
    QuoteOnly -> Error(Nil)
    Free -> Ok(0)
    Usd(dollars) -> Ok(float.round(dollars *. 100.0))
  }
}

/// Formats cents as US dollars: `$5`, `$99.99`, `$2,395`.
pub fn format(amount: Int) -> String {
  let sign = case amount < 0 {
    True -> "-"
    False -> ""
  }
  let amount = int.absolute_value(amount)
  let fraction = case amount % 100 {
    0 -> ""
    part -> "." <> string.pad_start(int.to_string(part), to: 2, with: "0")
  }
  sign <> "$" <> group_thousands(amount / 100) <> fraction
}

fn group_thousands(whole: Int) -> String {
  int.to_string(whole)
  |> string.to_graphemes
  |> list.reverse
  |> list.sized_chunk(3)
  |> list.map(fn(group) { string.concat(list.reverse(group)) })
  |> list.reverse
  |> string.join(",")
}

/// The short price on a card or in the shortlist.
pub fn label(product: Product) -> String {
  case cents(product.price) {
    Error(Nil) -> "Get quote"
    Ok(0) -> "Free"
    Ok(amount) ->
      case product.billing {
        Yearly -> format(amount) <> "/yr"
        _ -> format(amount)
      }
  }
}

/// The fuller price in the product details.
pub fn description(product: Product) -> String {
  case cents(product.price) {
    Error(Nil) -> "Get a quote from the brand"
    Ok(0) -> "Free"
    Ok(amount) ->
      case product.billing {
        Yearly -> "About " <> format(amount) <> " USD per year"
        _ -> "About " <> format(amount) <> " USD"
      }
  }
}

/// Cents as a plain decimal number of dollars, such as `538.99`.
pub fn decimal(amount: Int) -> String {
  int.to_string(amount / 100)
  <> "."
  <> string.pad_start(int.to_string(amount % 100), to: 2, with: "0")
}
