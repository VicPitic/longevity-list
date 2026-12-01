import gleam/list
import gleeunit
import longevity_list/browse.{
  Everything, Filter, Only, PriceHighToLow, PriceLowToHigh, Recommended,
}
import longevity_list/catalogue.{KitchenAndFood, QuoteOnly, Sleep}
import longevity_list/money
import longevity_list/products
import longevity_list/shortlist

pub fn main() -> Nil {
  gleeunit.main()
}

fn ids(filter) -> List(String) {
  browse.matching(products.all, filter) |> list.map(fn(product) { product.id })
}

pub fn catalogue_has_57_unique_products_test() {
  let all = list.map(products.all, fn(product) { product.id })
  assert list.length(all) == 57
  assert list.unique(all) == all
}

pub fn every_product_cites_evidence_test() {
  assert list.all(products.all, fn(product) { product.evidence.sources != [] })
}

pub fn sleep_leads_with_orion_then_its_own_products_test() {
  let sleep = ids(Filter(showing: Only(Sleep), query: "", sort: Recommended))
  assert list.length(sleep) == 16
  assert list.take(sleep, 5)
    == ["orion", "mask", "gritin-mask", "macks", "3m-earplugs"]
}

pub fn search_matches_every_word_in_any_field_test() {
  let found = ids(Filter(..browse.unfiltered, query: "  IKEA   pan "))
  assert found == ["pan"]
  assert ids(Filter(..browse.unfiltered, query: "goggins")) == ["polar"]
}

pub fn quote_only_products_sort_last_both_ways_test() {
  let last_price = fn(sort) {
    let assert Ok(product) =
      browse.matching(products.all, Filter(..browse.unfiltered, sort:))
      |> list.last
    product.price
  }
  assert last_price(PriceLowToHigh) == QuoteOnly
  assert last_price(PriceHighToLow) == QuoteOnly
}

pub fn filter_reads_old_and_new_links_test() {
  assert browse.from_query("?category=Kitchen+%26+clothing&sort=high&q=ikea")
    == Filter(
      showing: Only(KitchenAndFood),
      query: "ikea",
      sort: PriceHighToLow,
    )
  assert browse.from_query("?category=Sauna%20%26%20recovery").showing
    == Only(catalogue.SaunaAndRecovery)
  assert browse.from_query("?category=Nope&sort=sideways") == browse.unfiltered
}

pub fn filter_round_trips_and_keeps_other_parameters_test() {
  let filter =
    Filter(
      showing: Only(KitchenAndFood),
      query: " ikea pan ",
      sort: PriceLowToHigh,
    )
  let query = browse.to_query("?utm_source=x&collection=old&sort=high", filter)
  assert browse.from_query(query) == Filter(..filter, query: "ikea pan")
  assert browse.to_query(query, browse.unfiltered) == "utm_source=x"
  assert browse.to_query("", Filter(..browse.unfiltered, showing: Everything))
    == ""
}

pub fn money_formats_like_the_old_site_test() {
  assert money.format(500) == "$5"
  assert money.format(9999) == "$99.99"
  assert money.format(239_500) == "$2,395"
  assert money.format(166_201) == "$1,662.01"
}

pub fn shortlist_reads_stored_ids_and_drops_unknown_ones_test() {
  let stored = "[\"orion\",\"retired\",7,\"oura\",\"orion\"]"
  assert shortlist.decode(stored, products.all) == ["orion", "oura"]
  assert shortlist.decode("not json", products.all) == []
  assert shortlist.decode("", products.all) == []
  assert shortlist.encode(["orion", "oura"]) == "[\"orion\",\"oura\"]"
}

pub fn shortlist_totals_and_budget_message_test() {
  let summary =
    shortlist.products(["mask", "whoop", "cabin", "fitbit-air"], products.all)
    |> shortlist.summarise
  assert summary.total == 33_799
  assert shortlist.budget_message(summary)
    == "$1,662.01 left in your $2,000 budget. Excludes items requiring a quote. See product details for renewal or replacement costs."
  assert shortlist.budget_message(
      shortlist.summarise(shortlist.products(["orion"], products.all)),
    )
    == "$395 over budget."
}
