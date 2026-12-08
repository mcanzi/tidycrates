test_that("one page is returned by default", {
  local_dig_state()
  httr2::local_mocked_responses(page_response)
  out <- dig_get_pages("artists/1/releases", "releases", page = 2)
  expect_equal(purrr::map_int(out, "id"), c(20L, 21L))
})

test_that("all = TRUE fetches every page with 100 items each", {
  local_dig_state()
  seen <- record_requests(page_response)
  out <- dig_get_pages("artists/1/releases", "releases", page = 2, all = TRUE)
  expect_equal(purrr::map_chr(seen$queries, "page"), c("1", "2", "3"))
  expect_equal(unique(purrr::map_chr(seen$queries, "per_page")), "100")
  expect_equal(purrr::map_int(out, "id"), c(10L, 11L, 20L, 21L, 30L, 31L))
})

test_that("a failed page returns NULL", {
  local_dig_state()
  httr2::local_mocked_responses(function(req) {
    if (grepl("page=2", req$url)) {
      return(discogs_response(list(), status = 500L))
    }
    page_response(req)
  })
  expect_message(out <- dig_get_pages("artists/1/releases", "releases", all = TRUE))
  expect_null(out)
})

test_that("long fetches give the expected time", {
  clock <- local_dig_state()
  httr2::local_mocked_responses(\(req) page_response(req, pages = 80L))
  msgs <- testthat::capture_messages(out <- dig_get_pages("artists/1/releases", "releases", all = TRUE))
  expect_match(msgs[1], "80 pages takes at least 1 minute")
  expect_length(msgs, 1)
  expect_length(out, 160)
  expect_equal(clock$time, 60 + 60 * 21 / 59, tolerance = 1e-8)
})

test_that("pages without items or pagination are handled", {
  local_dig_state()
  httr2::local_mocked_responses(list(discogs_response(list(releases = "broken"))))
  expect_equal(dig_get_pages("artists/1/releases", "releases", all = TRUE), list())
})

test_that("max_pages stops before fetching the other pages", {
  local_dig_state()
  seen <- record_requests(\(req) page_response(req, pages = 101L))
  expect_error(dig_get_pages("database/search", "releases", all = TRUE, max_pages = 100), "101 pages")
  expect_equal(seen$n, 1L)
  expect_length(dig_get_pages("database/search", "releases", page = 2, max_pages = 100), 2)
})
