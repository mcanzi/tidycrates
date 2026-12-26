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

test_that("a failed page returns NULL and stops the other pages", {
  local_dig_state()
  seen <- record_requests(function(req) {
    if (grepl("page=2", req$url)) {
      return(discogs_response(list(), status = 500L))
    }
    page_response(req, pages = 5L)
  })
  expect_message(out <- dig_get_pages("artists/1/releases", "releases", all = TRUE))
  expect_null(out)
  expect_equal(seen$n, 2L)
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
  expect_error(dig_search("x", all = TRUE), "101 pages")
  expect_length(dig_get_pages("database/search", "releases", page = 2, max_pages = 100), 2)
  httr2::local_mocked_responses(page_response)
  expect_length(dig_get_pages("database/search", "releases", all = TRUE, max_pages = 3), 6)
})

mock_changing_list <- function(pages, items, env = parent.frame()) {
  record_requests(
    function(req) {
      page <- req_page(req)
      discogs_response(list(
        pagination = list(page = page, pages = pages[page], items = items[page]),
        releases = if (page <= pages[page]) list(list(id = page)) else list()
      ))
    },
    env
  )
}

test_that("pages that are added during a fetch are fetched too", {
  local_dig_state()
  seen <- mock_changing_list(pages = c(2L, 3L, 3L), items = c(200L, 201L, 201L))
  expect_warning(out <- dig_label_releases(1, all = TRUE), "changed while it was fetched")
  expect_equal(out$release_id, 1:3)
  expect_equal(seen$n, 3L)
})

test_that("items that are removed during a fetch give a warning", {
  local_dig_state()
  mock_changing_list(pages = c(3L, 2L, 2L), items = c(201L, 200L, 200L))
  expect_warning(out <- dig_label_releases(1, all = TRUE), "changed while it was fetched")
  expect_equal(out$release_id, 1:2)
})

test_that("a list that does not change gives no warning", {
  local_dig_state()
  mock_changing_list(pages = c(2L, 2L), items = c(150L, 150L))
  expect_no_warning(out <- dig_label_releases(1, all = TRUE))
  expect_equal(out$release_id, 1:2)
})

test_that("large page numbers are sent as they are", {
  local_dig_state()
  seen <- mock_fixture("label-4001-releases")
  expect_no_warning(dig_label_releases(1, page = 3e9))
  expect_equal(seen$queries[[1]]$page, "3000000000")
})
