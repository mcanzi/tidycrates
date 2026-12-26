local_dig_state <- function(token = "abc", backoff = TRUE, env = parent.frame()) {
  reset <- function(values) {
    rm(list = ls(dig_env), envir = dig_env)
    list2env(values, dig_env)
  }
  withr::defer(reset(as.list(dig_env)), envir = env)
  reset(list(token = token))
  withr::local_options(tidycrates.cache = FALSE, .local_envir = env)
  clock <- rlang::env(time = 0, pauses = numeric())
  local_mocked_bindings(
    now = \() clock$time,
    pause = \(seconds) {
      clock$pauses <- c(clock$pauses, seconds)
      clock$time <- clock$time + max(seconds, 0)
    },
    .env = env
  )
  if (!backoff) {
    local_mocked_bindings(retry_backoff = \(attempt) 0, .env = env)
  }
  invisible(clock)
}

local_cache <- function(env = parent.frame()) {
  skip_if_not_installed("memoise")
  skip_if_not_installed("cachem")
  withr::local_options(tidycrates.cache = TRUE, .local_envir = env)
}

request_calls <- rlang::exprs(
  dig_release(1), dig_release(1:3), dig_master(1), dig_artist(1), dig_label(1), dig_tracklist(1),
  dig_artist_releases(1), dig_label_releases(1, all = TRUE), dig_master_versions(1), dig_search("x"),
  dig_collection("example"), dig_collection(), dig_collection_folders("example"), dig_collection_folders(),
  dig_wantlist("example"), dig_wantlist(), dig_collection_value("example"), dig_collection_value(),
  dig_price_stats(1), dig_price_suggestions(1), dig_rate_limit()
)

record_requests <- function(response, env = parent.frame()) {
  seen <- rlang::env(n = 0L, paths = character(), queries = list())
  httr2::local_mocked_responses(
    function(req) {
      url <- httr2::url_parse(req$url)
      seen$n <- seen$n + 1L
      seen$paths <- c(seen$paths, url$path)
      seen$queries <- c(seen$queries, list(url$query))
      response(req)
    },
    env = env
  )
  seen
}

mock_ok <- function(env = parent.frame()) {
  record_requests(\(req) discogs_response(list(id = 1L)), env)
}

mock_down <- function(env = parent.frame()) {
  record_requests(\(req) discogs_response(list(), status = 503L), env)
}

mock_fixture <- function(name, env = parent.frame()) {
  record_requests(\(req) raw_response(name), env)
}

mock_collection <- function(releases = fixture("collection-example"), fields = NULL, folders = NULL,
                            env = parent.frame()) {
  record_requests(
    function(req) {
      if (stringr::str_ends(req_path(req), "/fields") && !is.null(fields)) {
        return(fields)
      }
      if (stringr::str_ends(req_path(req), "/folders") && !is.null(folders)) {
        return(folders)
      }
      discogs_response(releases)
    },
    env
  )
}

rate_headers <- function(used, limit) {
  if (is.null(used)) {
    return(list())
  }
  list(
    `X-Discogs-Ratelimit` = limit,
    `X-Discogs-Ratelimit-Used` = used,
    `X-Discogs-Ratelimit-Remaining` = limit - used
  )
}

discogs_response <- function(body, status = 200L, used = NULL, limit = 60L) {
  httr2::response_json(status_code = status, headers = rate_headers(used, limit), body = body)
}

page_response <- function(req, pages = 3L) {
  page <- req_page(req)
  discogs_response(list(
    pagination = list(page = page, pages = pages),
    releases = list(list(id = page * 10L), list(id = page * 10L + 1L))
  ))
}

raw_response <- function(name, used = NULL, limit = 60L) {
  path <- test_path("fixtures", paste0(name, ".json"))
  httr2::response(
    status_code = 200L,
    headers = c(list(`Content-Type` = "application/json"), rate_headers(used, limit)),
    body = readBin(path, "raw", file.size(path))
  )
}

discogs_count <- function(times, at) {
  start <- 60 * floor(at / 60)
  sum(times >= start - 60 & times < start) * (1 - (at - start) / 60) + sum(times >= start & times < at)
}

fixture <- function(name) {
  jsonlite::read_json(test_path("fixtures", paste0(name, ".json")))
}

local_fixtures <- function(env = parent.frame()) {
  local_dig_state(env = env)
  routes <- c(
    "releases/1001$" = "release-1001",
    "masters/2001$" = "master-2001",
    "artists/3001$" = "artist-3001",
    "labels/4001$" = "label-4001",
    "artists/3001/releases$" = "artist-3001-releases",
    "labels/4001/releases$" = "label-4001-releases",
    "masters/2001/versions$" = "master-2001-versions",
    "users/example/collection/folders/0/releases$" = "collection-example",
    "users/example/collection/fields$" = "collection-fields-example",
    "users/example/wants$" = "wantlist-example",
    "marketplace/stats/1001$" = "price-stats-1001",
    "marketplace/stats/1002$" = "price-stats-1002",
    "marketplace/stats/1003$" = "price-stats-1003",
    "marketplace/price_suggestions/1001$" = "price-suggestions-1001",
    "marketplace/price_suggestions/1002$" = "price-suggestions-1002",
    "users/example/collection/value$" = "collection-value-example",
    "users/example/collection/folders$" = "collection-folders-example",
    "oauth/identity$" = "identity-example",
    "database/search$" = "search-juniper"
  )
  record_requests(
    function(req) {
      hit <- names(routes)[stringr::str_detect(req_path(req), names(routes))]
      if (length(hit) == 0) {
        return(discogs_response(list(message = "Not found."), status = 404L))
      }
      raw_response(routes[[hit[1]]])
    },
    env
  )
}

req_path <- function(req) {
  httr2::url_parse(req$url)$path
}

req_page <- function(req) {
  as.integer(httr2::url_parse(req$url)$query$page)
}

shelf <- function() {
  tibble::tibble(
    release_id = c(1L, 1L, 2L, 3L, 4L),
    instance_id = 11:15,
    artist = c("A", "A", "B", "C", NA),
    year = c(1987L, 1987L, 1995L, 1999L, NA),
    label = c("Fernhollow", "Fernhollow", "Mossbank; Tidewater", "Other", ""),
    format = c("Vinyl", "Vinyl", "CD", "Vinyl; CD", "File"),
    genres = list(c("Pop", "Electronic"), c("Pop", "Electronic"), "Electronic", character(), "Jazz"),
    styles = list("Euro-Disco", "Euro-Disco", character(), character(), character()),
    date_added = as.POSIXct(
      c("2024-01-05 10:00", "2024-01-30 23:59", "2024-03-01 00:00", "2024-03-15 12:00", "2025-02-01 08:00"),
      tz = "UTC"
    )
  )
}
