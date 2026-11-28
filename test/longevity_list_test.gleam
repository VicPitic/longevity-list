import gleam/list
import gleeunit
import gleeunit/should
import longevity_list/browse
import longevity_list/catalogue.{Sleep}
import longevity_list/products

pub fn main() {
  gleeunit.main()
}

pub fn full_catalogue_test() {
  browse.matching(products.all, browse.unfiltered)
  |> list.length
  |> should.equal(48)
}

pub fn sleep_featured_product_test() {
  let filter = browse.Filter(browse.Only(Sleep), "", browse.Recommended)
  let assert [first, ..] = browse.matching(products.all, filter)
  first.id |> should.equal("orion")
}

pub fn search_matches_secondary_category_test() {
  let filter = browse.Filter(browse.Only(Sleep), "cbt-i", browse.Recommended)
  let assert [product] = browse.matching(products.all, filter)
  product.id |> should.equal("cbti-coach")
}
