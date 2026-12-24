test_that("dig_collection returns one row per copy", {
  local_fixtures()
  out <- dig_collection("example", per_page = 3)
  expect_equal(out$release_id, c(1001L, 1001L, 1002L))
  expect_equal(out$instance_id, c(101L, 102L, 103L))
  expect_equal(names(out)[1:4], c("release_id", "instance_id", "folder_id", "folder"))
  expect_equal(out$folder, c("Uncategorized", "Uncategorized", "Compilations"))
  expect_equal(out$artist[1], "Juniper Static")
  expect_equal(out$format[1], "Vinyl")
  expect_equal(out$label[3], "Fernhollow Records")
  expect_equal(out$genres[[1]], c("Electronic", "Pop"))
  expect_equal(out$styles[[3]], character())
  expect_equal(out$rating, c(4L, NA, 5L))
  expect_equal(out$master_id, c(2001L, 2001L, NA))
  expect_true(is.na(out$year[3]))
  expect_s3_class(out$date_added, "POSIXct")
  expect_false("notes" %in% names(out))
})

test_that("dig_collection sends folder, sort and page settings", {
  local_dig_state()
  seen <- mock_collection()
  dig_collection(" some.user ", folder = 3, sort = "year", order = "desc", page = 2, per_page = 10)
  expect_equal(
    seen$paths,
    paste0("/users/some.user/collection/", c("folders/3/releases", "folders", "fields"))
  )
  expect_equal(seen$queries[[1]][c("sort", "sort_order", "page", "per_page")],
               list(sort = "year", sort_order = "desc", page = "2", per_page = "10"))
})

test_that("dig_collection reads the media and sleeve conditions", {
  local_fixtures()
  out <- dig_collection("example", per_page = 3)
  expect_equal(names(out)[10:12], c("format", "media_condition", "sleeve_condition"))
  expect_equal(as.character(out$media_condition), c("Near Mint (NM or M-)", "Very Good (VG)", NA))
  expect_equal(as.character(out$sleeve_condition), c("Very Good Plus (VG+)", "Generic", NA))
  expect_equal(levels(out$media_condition), conditions)
  expect_equal(levels(out$sleeve_condition), c(conditions, "Generic", "No Cover"))
  expect_false(any(c("notes", "shelf") %in% names(out)))
})

test_that("condition fields are matched by name, not by ID", {
  local_dig_state()
  mock_collection(
    releases = list(releases = list(list(id = 1, notes = list(
      list(field_id = 1, value = "Mint (M)"),
      list(field_id = 9, value = "Very Good Plus (VG+)"),
      list(field_id = 5, value = "Sealed")
    )))),
    fields = discogs_response(list(fields = list(
      list(name = "Media", id = 1, type = "textarea"),
      list(name = " sleeve  condition ", id = 5, type = "dropdown"),
      list(name = "Media", id = 9, type = "dropdown")
    )))
  )
  out <- dig_collection("example")
  expect_equal(as.character(out$media_condition), "Very Good Plus (VG+)")
  expect_equal(as.character(out$sleeve_condition), "Sealed")
  expect_equal(levels(out$sleeve_condition), c(conditions, "Generic", "No Cover", "Sealed"))
})

test_that("conditions are NA when fields are missing, private or broken", {
  local_dig_state()
  bodies <- list(
    list(fields = list(list(name = "Notes", id = 3, type = "textarea"))),
    list(fields = "broken"),
    list()
  )
  for (fields in bodies) {
    mock_collection(
      releases = list(releases = list(list(id = 1, notes = list(list(field_id = 1, value = "Mint (M)"))))),
      fields = discogs_response(fields)
    )
    out <- dig_collection("example")
    expect_true(is.na(out$media_condition))
    expect_true(is.na(out$sleeve_condition))
  }
})

test_that("the fields are only requested when a copy has notes", {
  local_dig_state()
  seen <- mock_collection(releases = list(releases = list(list(id = 1), list(id = 2, notes = list()))))
  out <- dig_collection("example")
  expect_equal(seen$n, 1L)
  expect_equal(nrow(out), 2)
  expect_true(all(is.na(out$media_condition)))
  expect_s3_class(out$media_condition, "factor")
})

test_that("condition values are trimmed and duplicate or untyped fields are read", {
  local_dig_state()
  mock_collection(
    releases = list(releases = list(
      list(id = 1, notes = list(list(field_id = 1, value = "  Mint  (M) "), list(field_id = 2, value = "No Cover"))),
      list(id = 2, notes = list(list(field_id = 7, value = " "), list(field_id = 1, value = "Good (G)")))
    )),
    fields = discogs_response(list(fields = list(
      list(name = "Media", id = 7, type = "dropdown"),
      list(name = "Media", id = 1, type = "dropdown"),
      list(name = "Sleeve", id = 2)
    )))
  )
  out <- dig_collection("example")
  expect_equal(as.character(out$media_condition), c("Mint (M)", "Good (G)"))
  expect_equal(as.character(out$sleeve_condition), c("No Cover", NA))
  expect_equal(levels(out$media_condition), conditions)
})

test_that("an error from the fields request keeps the collection", {
  local_dig_state()
  mock_collection(fields = discogs_response(list(message = "Forbidden."), status = 403L))
  expect_message(out <- dig_collection("example"), "conditions are NA")
  expect_equal(nrow(out), 3)
  expect_true(all(is.na(out$media_condition)))
})

test_that("dig_collection returns NULL when the fields cannot be reached", {
  local_dig_state(backoff = FALSE)
  mock_collection(fields = discogs_response(list(message = "Server error."), status = 500L))
  expect_message(out <- dig_collection("example"), "not available")
  expect_null(out)
})

test_that("folder names are not requested for other users", {
  local_dig_state()
  dig_env$identity <- list(key = rlang::hash("abc"), username = "someone")
  seen <- mock_collection()
  out <- dig_collection("example")
  expect_equal(out$folder, rep(NA_character_, 3))
  expect_false(any(stringr::str_ends(seen$paths, "/folders")))
  dig_env$identity$username <- "Example"
  dig_collection("example")
  expect_true(any(stringr::str_ends(seen$paths, "/folders")))
})

test_that("unknown folders and an error from the folders request give NA", {
  local_dig_state()
  mock_collection(
    folders = discogs_response(list(folders = list(list(id = 0, name = "All"), list(id = 2, name = "Compilations"))))
  )
  out <- dig_collection("example")
  expect_equal(out$folder, c(NA, NA, "Compilations"))
  mock_collection(folders = discogs_response(list(message = "Forbidden."), status = 403L))
  expect_message(out <- dig_collection("example"), "folder names are NA")
  expect_equal(nrow(out), 3)
  expect_equal(out$folder, rep(NA_character_, 3))
})

test_that("dig_collection returns NULL when the folders cannot be reached", {
  local_dig_state(backoff = FALSE)
  mock_collection(folders = discogs_response(list(), status = 503L))
  expect_message(out <- dig_collection("example"))
  expect_null(out)
})

test_that("dig_wantlist returns releases without the notes of the user", {
  local_fixtures()
  out <- dig_wantlist("example")
  expect_equal(out$release_id, c(1003L, 1002L))
  expect_false("notes" %in% names(out))
  expect_equal(out$rating, c(NA, 3L))
  expect_equal(out$styles[[1]], c("Downtempo", "Electro"))
  expect_equal(names(out)[ncol(out)], "date_added")
})

test_that("collections, folders, wantlists and the token owner are not cached", {
  seen <- local_fixtures()
  local_cache()
  for (i in 1:2) {
    dig_collection()
    dig_collection_folders()
    dig_wantlist()
    dig_env$identity <- NULL
  }
  expect_equal(seen$n, 12L)
})

test_that("private collections stop with the API message", {
  local_dig_state()
  httr2::local_mocked_responses(function(req) {
    discogs_response(
      list(message = "You are not allowed to view this resource. Please authenticate as the owner to view this content."),
      status = 403L
    )
  })
  expect_error(dig_collection("someone"), "authenticate as the owner", class = "tidycrates_http_error")
})

test_that("user functions check their arguments", {
  for (username in list("", c("a", "b"), NA_character_, 1)) {
    expect_error(dig_collection(username), "single username")
  }
  for (username in c("..", " . ", "a\nb", "a/b", "example/collection/value?")) {
    expect_error(dig_wantlist(username), "`username` is not a valid username")
  }
  expect_error(dig_collection("a", folder = -1), "from 0")
  expect_error(dig_collection("a", folder = 1.5), "from 0")
  expect_error(dig_wantlist("a", sort = "released"), "must be one of")
  expect_error(dig_wantlist("a", per_page = 101), "1 to 100")
})

test_that("folder numbers and usernames are written for the address", {
  local_dig_state()
  seen <- mock_collection()
  dig_collection("example", folder = 1e5)
  expect_equal(seen$paths[1], "/users/example/collection/folders/100000/releases")
  expect_equal(user_path("a b?c#d", "/wants"), "users/a%20b%3Fc%23d/wants")
})

test_that("dig_collection_folders lists the folders", {
  local_fixtures()
  out <- dig_collection_folders("example")
  expect_named(out, c("folder_id", "name", "count"))
  expect_equal(out$folder_id, 0:2)
  expect_equal(out$name, c("All", "Uncategorized", "Compilations"))
  expect_equal(out$count, c(3L, 2L, 1L))
})

test_that("dig_collection_folders returns NULL when the API cannot be reached", {
  local_dig_state(backoff = FALSE)
  mock_down()
  expect_message(out <- dig_collection_folders("example"))
  expect_null(out)
})

test_that("without a username the owner of the token is used, found once", {
  local_dig_state()
  seen <- record_requests(function(req) {
    if (req_path(req) == "/oauth/identity") {
      return(raw_response("identity-example"))
    }
    discogs_response(fixture("wantlist-example"))
  })
  dig_wantlist()
  dig_wantlist()
  expect_equal(seen$paths, c("/oauth/identity", "/users/example/wants", "/users/example/wants"))
  dig_cache_clear()
  dig_wantlist()
  expect_equal(sum(seen$paths == "/oauth/identity"), 2L)
  suppressMessages(dig_auth("def"))
  dig_wantlist()
  expect_equal(sum(seen$paths == "/oauth/identity"), 3L)
})

test_that("a missing identity is reported", {
  local_dig_state()
  httr2::local_mocked_responses(list(discogs_response(list(id = 1))))
  expect_error(dig_collection(), "did not return the username")
})

test_that("an unreachable identity returns NULL", {
  local_dig_state(backoff = FALSE)
  mock_down()
  expect_message(out <- dig_collection())
  expect_null(out)
})

test_that("instance IDs beyond the integer range are kept", {
  local_dig_state()
  mock_collection(releases = list(releases = list(
    list(id = 1L, instance_id = 101L), list(id = 2L, instance_id = 2147483648), list(id = 3L, instance_id = 9876543210)
  )))
  out <- dig_collection("example")
  expect_identical(out$instance_id, c(101, 2147483648, 9876543210))
})
