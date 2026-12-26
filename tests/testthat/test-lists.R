test_that("dig_artist_releases returns releases and masters", {
  local_fixtures()
  out <- dig_artist_releases(3001, per_page = 3)
  expect_equal(nrow(out), 3)
  expect_equal(out$type, c("release", "master", "master"))
  expect_equal(out$have[1], 43L)
  expect_equal(out$want[1], 160L)
  expect_false("thumb" %in% names(out))
})

test_that("dig_artist_releases sends sort and page settings", {
  local_dig_state()
  seen <- mock_fixture("artist-3001-releases")
  dig_artist_releases(1, sort = "title", order = "desc", page = 2, per_page = 10)
  expect_equal(seen$queries[[1]][c("sort", "sort_order", "page", "per_page")],
               list(sort = "title", sort_order = "desc", page = "2", per_page = "10"))
})

test_that("dig_label_releases returns releases with NA for year 0", {
  local_fixtures()
  out <- dig_label_releases(4001)
  expect_equal(out$release_id, c(1001L, 1002L, 1003L))
  expect_true(is.na(out$year[2]))
})

test_that("dig_master_versions sends only the filters given", {
  local_dig_state()
  seen <- mock_fixture("master-2001-versions")
  out <- dig_master_versions(1000, country = "Germany")
  expect_equal(seen$queries[[1]]$country, "Germany")
  expect_null(seen$queries[[1]]$format)
  expect_equal(out$major_formats[1], "Vinyl")
  expect_equal(out$have, rep(5L, 3))
  expect_equal(out$want, rep(10L, 3))
})

test_that("versions without a release date have NA", {
  local_dig_state()
  httr2::local_mocked_responses(list(
    discogs_response(list(versions = list(list(id = 1L, released = "0"), list(id = 2L, released = "1994-07-00"))))
  ))
  expect_equal(dig_master_versions(1)$released, c(NA, "1994-07-00"))
})

test_that("list functions check their arguments", {
  expect_error(dig_artist_releases(c(1, 2)), "single ID")
  expect_error(dig_artist_releases(1, sort = "label"), "must be one of")
  expect_error(dig_label_releases(1, per_page = 101), "1 to 100")
  expect_error(dig_label_releases(1, page = 0), "positive whole number")
  expect_error(dig_label_releases(1, page = Inf), "positive whole number")
  expect_error(dig_label_releases(1, all = NA), "TRUE")
})

test_that("filters must be single values that are not empty", {
  wrong <- list(
    list(format = c("CD", "Vinyl")), list(country = NA), list(format = ""), list(format = "  "),
    list(released = Inf), list(released = NaN)
  )
  for (filter in wrong) {
    expect_error(do.call(dig_master_versions, c(list(1000), filter)), "single value")
  }
})
