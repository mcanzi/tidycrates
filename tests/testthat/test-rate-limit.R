test_that("dig_rate_limit reports the headers of the response", {
  local_dig_state()
  httr2::local_mocked_responses(list(
    discogs_response(list(hello = "Welcome"), used = 3L, limit = 60L)
  ))
  expect_equal(dig_rate_limit(), tibble::tibble(limit = 60L, used = 3L, remaining = 57L))
})

test_that("dig_rate_limit returns NULL when the API cannot be reached", {
  local_dig_state()
  httr2::local_mocked_responses(list(discogs_response(list(), status = 502L)))
  expect_message(out <- dig_rate_limit())
  expect_null(out)
})

test_that("dig_rate_limit does not return old values", {
  local_dig_state()
  dig_env$rate_limit <- tibble::tibble(limit = 60L, used = 1L, remaining = 59L)
  httr2::local_mocked_responses(list(httr2::response_json(body = list(hello = "Welcome"))))
  expect_null(dig_rate_limit())
})

test_that("missing rate limit headers give NA", {
  local_dig_state()
  httr2::local_mocked_responses(list(
    httr2::response_json(headers = list(`X-Discogs-Ratelimit` = "60"), body = list())
  ))
  out <- dig_rate_limit()
  expect_equal(out$limit, 60L)
  expect_true(is.na(out$used))
})
