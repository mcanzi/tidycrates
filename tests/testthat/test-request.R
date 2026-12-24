send_requests <- function(n) {
  for (i in seq_len(n)) dig_get("releases/1")
}

send_burst <- function(clock, second) {
  clock$time <- 50
  send_requests(30)
  clock$time <- second
  send_requests(34)
}

mock_offline <- function(env = parent.frame()) {
  record_requests(\(req) rlang::abort("Could not resolve host", class = "httr2_failure"), env)
}

mock_body <- function(body, type = "application/json", env = parent.frame()) {
  record_requests(\(req) httr2::response(200L, headers = list(`Content-Type` = type), body = charToRaw(body)), env)
}

mock_slow <- function(clock, env = parent.frame()) {
  sent <- rlang::env(times = numeric())
  httr2::local_mocked_responses(
    function(req) {
      sent$times <- c(sent$times, clock$time)
      clock$time <- clock$time + 0.4
      discogs_response(list(id = 1L))
    },
    env = env
  )
  sent
}

test_that("requests carry the user agent, query, token and timeout", {
  local_dig_state()
  req <- dig_request("database/search", list(q = "Kaos", type = NULL), token = "abc")
  expect_equal(req$options$timeout_ms, 60000)
  expect_equal(req$url, "https://api.discogs.com/database/search?q=Kaos")
  headers <- httr2::req_get_headers(req, "reveal")
  expect_equal(headers$Authorization, "Discogs token=abc")
  expect_equal(req$options$useragent, user_agent())
})

test_that("requests are sent at once while Discogs' tally has room", {
  clock <- local_dig_state()
  mock_ok()
  send_requests(59)
  expect_equal(clock$time, 0)
  expect_message(dig_get("releases/1"), "Waiting 62 seconds for the 'Discogs' rate limit.", fixed = TRUE)
  expect_equal(clock$time, 60 + 60 / 59, tolerance = 1e-8)
})

test_that("requests of the previous minute fade out over the next one", {
  clock <- local_dig_state()
  mock_ok()
  send_burst(clock, 70)
  expect_equal(clock$time, 70)
  expect_message(dig_get("releases/1"), "Waiting 2 seconds", fixed = TRUE)
  expect_equal(clock$time, 72)
})

test_that("waits under a second give no message", {
  clock <- local_dig_state()
  mock_ok()
  send_burst(clock, 71.5)
  expect_no_message(dig_get("releases/1"))
  expect_equal(clock$pauses, 0.5, tolerance = 1e-8)
})

test_that("the cap is two under the limit, which Discogs' header can change", {
  local_dig_state()
  expect_equal(request_cap(), 58)
  httr2::local_mocked_responses(list(
    discogs_response(list(id = 1L), used = 0L, limit = 40L),
    discogs_response(list(id = 2L), used = 1L, limit = 2L)
  ))
  dig_get("releases/1")
  expect_equal(request_cap(), 38)
  dig_get("releases/2")
  expect_equal(request_cap(), 38)
})

test_that("a higher count from Discogs is added to the tally", {
  local_dig_state()
  first <- TRUE
  httr2::local_mocked_responses(function(req) {
    used <- if (first) 50L
    first <<- FALSE
    discogs_response(list(id = 1L), used = used)
  })
  dig_get("releases/1")
  expect_length(logged_requests(), 51)
  for (i in 1:8) expect_no_message(dig_get("releases/1"))
  expect_message(dig_get("releases/1"), "Waiting 62 seconds", fixed = TRUE)
})

test_that("a lower count from Discogs leaves the tally as it is", {
  local_dig_state()
  httr2::local_mocked_responses(function(req) discogs_response(list(id = 1L), used = 0L))
  send_requests(5)
  expect_length(logged_requests(), 5)
})

test_that("the same count from Discogs adds nothing, also when rounded up", {
  clock <- local_dig_state()
  sent <- 0L
  httr2::local_mocked_responses(function(req) {
    sent <<- sent + 1L
    discogs_response(list(id = 1L), used = sent - 1L)
  })
  send_requests(30)
  expect_length(logged_requests(), 30)
  clock$time <- 75
  httr2::local_mocked_responses(list(discogs_response(list(id = 1L), used = 23L)))
  dig_get("releases/1")
  expect_length(logged_requests(), 31)
})

test_that("an HTTP 429 waits until Discogs' tally has room", {
  clock <- local_dig_state()
  responses <- list(
    discogs_response(list(message = "Too many requests."), status = 429L, used = 60L, limit = 60L),
    discogs_response(list(id = 1L))
  )
  httr2::local_mocked_responses(responses)
  msgs <- testthat::capture_messages(out <- dig_get("releases/1"))
  expect_equal(out, list(id = 1L))
  expect_length(msgs, 2)
  expect_match(msgs[1], "Retrying in 10 seconds after HTTP 429.", fixed = TRUE)
  expect_match(msgs[2], "Waiting 53 seconds for the 'Discogs' rate limit.", fixed = TRUE)
  expect_equal(clock$time, 60 + 60 * 3 / 61, tolerance = 1e-8)
})

test_that("Discogs' count never goes over the cap in long batches started at any second", {
  for (start in c(0, 17, 42)) {
    clock <- local_dig_state()
    sent <- mock_slow(clock)
    clock$time <- start
    suppressMessages(send_requests(300))
    counts <- purrr::map_dbl(sent$times, \(at) discogs_count(sent$times, at))
    expect_lte(max(counts), 58 + 1e-9)
    expect_lt(max(sent$times) - start, 320)
  }
})

test_that("a small batch right after another waits only as long as needed", {
  clock <- local_dig_state()
  mock_slow(clock)
  clock$time <- 30
  send_requests(46)
  expect_equal(clock$time, 30 + 46 * 0.4, tolerance = 1e-8)
  suppressMessages(send_requests(46))
  expect_lt(clock$time - 30, 101)
})

test_that("the log keeps the current and the previous minute only", {
  clock <- local_dig_state()
  mock_ok()
  dig_get("releases/1")
  clock$time <- 65
  dig_get("releases/1")
  expect_length(logged_requests(), 2)
  clock$time <- 125
  expect_length(logged_requests(), 1)
})

test_that("a rate limit that is still exceeded gives a message and returns NULL", {
  local_dig_state(backoff = FALSE)
  httr2::local_mocked_responses(function(req) discogs_response(list(message = "Too many requests."), status = 429L))
  expect_message(out <- dig_get("releases/1"), "rate limit")
  expect_null(out)
})

test_that("dig_get returns the parsed body", {
  local_dig_state()
  httr2::local_mocked_responses(list(discogs_response(list(id = 1L, title = "Kaos"))))
  expect_equal(dig_get("releases/1"), list(id = 1L, title = "Kaos"))
})

test_that("client errors stop with the message from Discogs", {
  local_dig_state()
  httr2::local_mocked_responses(list(
    discogs_response(list(message = "That release does not exist."), status = 404L)
  ))
  f <- function() dig_get("releases/0")
  err <- expect_error(f(), class = "tidycrates_http_error")
  expect_equal(err$status, 404L)
  expect_match(conditionMessage(err), "That release does not exist.")
  expect_equal(deparse(err$call), "f()")
})

test_that("server errors give a message and return NULL", {
  local_dig_state()
  httr2::local_mocked_responses(list(discogs_response(list(), status = 500L)))
  expect_message(out <- dig_get("releases/1"), "not available")
  expect_null(out)
})

test_that("connection failures give a message and return NULL", {
  local_dig_state()
  mock_offline()
  expect_message(out <- dig_get("releases/1"), "internet connection")
  expect_null(out)
})

test_that("requests are retried with a capped backoff", {
  clock <- local_dig_state()
  seen <- record_requests(\(req) discogs_response(list(), status = 503L))
  msgs <- testthat::capture_messages(dig_get("releases/1"))
  expect_match(msgs[1:3], "Retrying in (10|20|40) seconds after HTTP 503.")
  expect_match(msgs[4], "not available")
  expect_equal(seen$n, 4L)
  expect_equal(clock$pauses, c(10, 20, 40))
  expect_equal(retry_backoff(1), 10)
  expect_equal(sum(purrr::map_dbl(1:3, retry_backoff)), 70)
  expect_equal(retry_backoff(10), 60)
})

test_that("retries wait as long as Retry-After asks and count towards the window", {
  clock <- local_dig_state()
  responses <- list(
    httr2::response(429L, headers = list(`Retry-After` = "7")),
    discogs_response(list(id = 1L))
  )
  httr2::local_mocked_responses(responses)
  expect_message(out <- dig_get("releases/1"), "Retrying in 7 seconds after HTTP 429.", fixed = TRUE)
  expect_equal(out, list(id = 1L))
  expect_equal(clock$pauses, 7)
  expect_length(logged_requests(), 2)
})

test_that("client errors other than 429 are not retried", {
  local_dig_state()
  seen <- record_requests(\(req) discogs_response(list(message = "Not found."), status = 404L))
  expect_error(dig_get("releases/1"), class = "tidycrates_http_error")
  expect_equal(seen$n, 1L)
})

test_that("failed connections count towards the window", {
  local_dig_state()
  mock_offline()
  expect_message(dig_get("releases/1"))
  expect_length(logged_requests(), 1)
})

test_that("responses that are not JSON give a message and return NULL", {
  local_dig_state()
  httr2::local_mocked_responses(function(req) {
    httr2::response(200, headers = list(`Content-Type` = "text/html"), body = charToRaw("<html></html>"))
  })
  expect_message(out <- dig_get("releases/1"), "could not be read")
  expect_null(out)
})

test_that("a byte order mark is removed without a warning", {
  local_dig_state()
  body <- c(as.raw(c(0xef, 0xbb, 0xbf)), charToRaw("{\"id\": 1}"))
  httr2::local_mocked_responses(function(req) {
    httr2::response(200, headers = list(`Content-Type` = "application/json"), body = body)
  })
  expect_no_warning(out <- dig_get("releases/1"))
  expect_equal(out, list(id = 1L))
})

test_that("server messages with braces or other types are shown as text", {
  local_dig_state()
  httr2::local_mocked_responses(list(
    discogs_response(list(message = "Bad {id} here"), status = 404L),
    discogs_response(list(message = list(a = 1)), status = 404L)
  ))
  err <- expect_error(dig_get("releases/1"), class = "tidycrates_http_error")
  expect_match(conditionMessage(err), "Bad {id} here", fixed = TRUE)
  expect_match(conditionMessage(err), "/releases/1", fixed = TRUE)
  err <- expect_error(dig_get("releases/1"), class = "tidycrates_http_error")
  expect_match(conditionMessage(err), "HTTP 404 Not Found.")
})

test_that("the offline message leaves out the internal cause", {
  local_dig_state()
  mock_offline()
  msg <- expect_message(dig_get("releases/1"), "internet connection")
  expect_no_match(conditionMessage(msg), "resolve host")
})

test_that("a body of null is read as an empty record", {
  local_dig_state()
  httr2::local_mocked_responses(list(
    httr2::response(200L, headers = list(`Content-Type` = "application/json"), body = charToRaw("null"))
  ))
  out <- dig_release(1)
  expect_equal(nrow(out), 1)
  expect_true(is.na(out$release_id))
})

test_that("errors for one of several IDs are not wrapped in an index", {
  local_dig_state()
  httr2::local_mocked_responses(function(req) {
    if (stringr::str_ends(req$url, "/2")) {
      return(discogs_response(list(message = "Release not found."), status = 404L))
    }
    discogs_response(fixture("release-1001"))
  })
  err <- expect_error(dig_release(c(1, 2)), class = "tidycrates_http_error")
  expect_false(inherits(err, "purrr_error_indexed"))
  expect_match(conditionMessage(err), "/releases/2")
  expect_equal(deparse(err$call), "dig_release(c(1, 2))")
})

test_that("without a connection every function sends one request, gives one message and returns NULL invisibly", {
  local_dig_state()
  seen <- mock_offline()
  for (call in request_calls) {
    expect_length(testthat::capture_messages(out <- withVisible(rlang::eval_bare(call))), 1)
    expect_equal(out, list(value = NULL, visible = FALSE))
  }
  expect_equal(seen$n, length(request_calls))
})

test_that("a batch stops at the first request that fails", {
  local_dig_state()
  seen <- record_requests(\(req) discogs_response(list(id = 1L), status = if (req_path(req) == "/releases/2") 500L else 200L))
  expect_message(out <- dig_release(1:5), "not available")
  expect_null(out)
  expect_equal(seen$paths, c("/releases/1", "/releases/2"))
})

test_that("JSON with the media type of Discogs is read", {
  local_dig_state()
  mock_body("{\"id\": 1}", type = "application/vnd.discogs.v2.discogs+json")
  expect_equal(dig_get("releases/1"), list(id = 1L))
})

test_that("a body that is the path of a file is not opened", {
  local_dig_state()
  path <- withr::local_tempfile(lines = "{\"id\": 99}")
  mock_body(path)
  expect_message(out <- dig_get("releases/1"), "could not be read")
  expect_null(out)
})

test_that("empty and truncated bodies give a message and return NULL", {
  local_dig_state()
  for (body in c("", "{\"id\": 1, \"title\": \"Lan")) {
    mock_body(body)
    expect_message(out <- dig_get("releases/1"), "could not be read")
    expect_null(out)
  }
})

test_that("the token is in no result, condition, request or cache entry", {
  token <- "a-secret-token"
  leaks <- function(x) length(grepRaw(token, serialize(x, NULL), fixed = TRUE)) > 0
  expect_true(leaks(list(token)))
  local_dig_state(token = token, backoff = FALSE)
  local_cache()
  for (status in c(200L, 401L, 404L, 429L, 500L)) {
    httr2::local_mocked_responses(\(req) discogs_response(list(id = 1L, message = "No."), status = status))
    conditions <- list()
    out <- withCallingHandlers(
      tryCatch(dig_release(1:2), error = identity),
      message = \(m) {
        conditions <<- c(conditions, list(m))
        rlang::cnd_muffle(m)
      }
    )
    expect_false(leaks(list(out, conditions)))
  }
  expect_false(leaks(dig_request("releases/1", list(), token)))
  expect_length(environment(dig_env$cached_fetch)[["_cache"]]$keys(), 2)
  expect_false(leaks(dig_env$cached_fetch))
})
