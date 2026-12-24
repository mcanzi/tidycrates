test_that("cached responses are not requested again", {
  local_dig_state()
  local_cache()
  seen <- mock_ok()
  dig_get("releases/1")
  dig_get("releases/1")
  dig_get("releases/1", cache = FALSE)
  expect_equal(seen$n, 2L)
})

test_that("errors are not cached", {
  local_dig_state()
  local_cache()
  responses <- list(discogs_response(list(), status = 500L), discogs_response(list(id = 1L)))
  httr2::local_mocked_responses(responses)
  expect_message(dig_get("releases/2"))
  expect_equal(dig_get("releases/2"), list(id = 1L))
})

test_that("the cache age is checked and capped at six hours", {
  local_dig_state()
  withr::local_options(tidycrates.cache_age = 1e6)
  expect_equal(cache_age(), 21600)
  withr::local_options(tidycrates.cache_age = -1)
  expect_error(cache_age(), "positive number")
  withr::local_options(tidycrates.cache_age = "1h")
  expect_error(cache_age(), "positive number")
})

test_that("changing the cache age starts a new cache", {
  local_dig_state()
  local_cache()
  withr::local_options(tidycrates.cache_age = 100)
  seen <- mock_ok()
  dig_get("releases/1")
  withr::local_options(tidycrates.cache_age = 200)
  dig_get("releases/1")
  expect_equal(seen$n, 2L)
})

test_that("dig_cache_clear empties the cache", {
  local_dig_state()
  local_cache()
  seen <- mock_ok()
  dig_get("releases/1")
  dig_cache_clear()
  dig_get("releases/1")
  expect_equal(seen$n, 2L)
})

test_that("the cache option must be TRUE or FALSE", {
  local_fixtures()
  for (value in list("yes", NA)) {
    withr::local_options(tidycrates.cache = value)
    expect_error(dig_release(1001), "tidycrates.cache.*must be `TRUE` or `FALSE`")
  }
})

test_that("each token has its own cached responses", {
  local_dig_state()
  local_cache()
  seen <- mock_ok()
  dig_get("releases/1")
  dig_env$token <- "def"
  dig_get("releases/1")
  expect_equal(seen$n, 2L)
  dig_env$token <- "abc"
  dig_get("releases/1")
  expect_equal(seen$n, 2L)
  dig_get("releases/1", list(curr_abbr = "EUR"))
  expect_equal(seen$n, 3L)
})

test_that("a page number is cached once, whatever its type", {
  local_dig_state()
  local_cache()
  seen <- record_requests(page_response)
  dig_label_releases(1, page = 2, per_page = 10)
  dig_label_releases(1, page = 2L, per_page = 10L)
  expect_equal(seen$n, 1L)
})
