
test_that("copies with several values count once for each", {
  out <- dig_tally(shelf(), "genre")
  expect_equal(names(out), c("genre", "n", "share"))
  expect_equal(out$genre, c("Electronic", "Pop", "Jazz"))
  expect_equal(out$n, c(3L, 2L, 1L))
  expect_equal(out$share, c(0.6, 0.4, 0.2))
  expect_equal(dig_tally(shelf(), "format")$n, c(3L, 2L, 1L))
})

test_that("values outside the top n are counted as Other", {
  out <- dig_tally(shelf(), "format", n = 1)
  expect_equal(out$format, c("Vinyl", "Other"))
  expect_equal(out$n, c(3L, 3L))
  out <- dig_tally(shelf(), "label", n = 1)
  expect_equal(out$label, c("Fernhollow", "All other"))
  expect_equal(out$n, c(2L, 2L))
  out <- dig_tally(shelf(), "label", n = 2)
  expect_equal(out$label, c("Fernhollow", "Mossbank", "All other"))
  expect_equal(nrow(dig_tally(shelf(), "label", n = Inf)), 4)
})

test_that("missing and empty values are left out", {
  expect_equal(dig_tally(shelf(), "artist")$artist, c("A", "B", "C"))
  expect_false("" %in% dig_tally(shelf(), "label")$label)
  expect_equal(nrow(dig_tally(shelf(), "style")), 1)
})

test_that("years and decades are in order", {
  out <- dig_tally(shelf(), "year")
  expect_equal(out$year, c(1987L, 1995L, 1999L))
  expect_equal(out$n, c(2L, 1L, 1L))
  out <- dig_tally(shelf(), "decade", n = 1)
  expect_equal(out$decade, c(1980L, 1990L))
  expect_equal(out$n, c(2L, 2L))
})

test_that("added gives copies per month and a running total", {
  out <- dig_tally(shelf(), "added")
  expect_equal(out$added, as.Date(c("2024-01-01", "2024-03-01", "2025-02-01")))
  expect_equal(out$n, c(2L, 2L, 1L))
  expect_equal(out$total, c(2L, 4L, 5L))
})

test_that("unique counts each release once", {
  out <- dig_tally(shelf(), "genre", unique = TRUE)
  expect_equal(out$n, c(2L, 1L, 1L))
  expect_equal(out$share, c(0.5, 0.25, 0.25))
  masters <- tibble::tibble(master_id = c(1L, 1L, 2L), year = 1990L)
  expect_equal(dig_tally(masters, "year", unique = TRUE)$n, 2L)
})

test_that("empty collections give empty tallies", {
  empty <- shelf()[0, ]
  expect_equal(nrow(dig_tally(empty, "genre")), 0)
  expect_equal(nrow(dig_tally(empty, "added")), 0)
  expect_s3_class(dig_tally(empty, "added")$added, "Date")
})

test_that("tally arguments are checked", {
  expect_null(dig_tally(NULL))
  expect_error(dig_tally(shelf(), "colour"), "must be one of")
  expect_error(dig_tally(shelf(), n = 0), "positive whole number")
  expect_error(dig_tally(shelf(), n = 1.5), "positive whole number")
  expect_error(dig_tally(shelf(), unique = NA), "TRUE")
  expect_error(dig_tally(1:3), "must be a tibble")
  expect_error(dig_tally(shelf()[c("release_id", "year")], "genre"), "no genres column")
  expect_error(dig_tally(shelf()["genres"], unique = TRUE), "no ID column")
  expect_error(dig_tally(shelf(), "role"), "cannot be tallied by \"role\"")
})

test_that("label releases are tallied by the first part of the format", {
  local_fixtures()
  releases <- dig_label_releases(4001)
  out <- dig_tally(releases, "format")
  expect_equal(out$format, c("12\"", "7\"", "CD"))
  expect_equal(out$n, c(1L, 1L, 1L))
  out <- dig_tally(releases, "decade")
  expect_equal(out$decade, 1990L)
  expect_equal(out$n, 2L)
  expect_error(dig_tally(releases, "genre"), "no genres column")
  boxes <- tibble::tibble(release_id = 1:3, format = c("10x12\", Comp", "12\"", "2xCD"))
  expect_equal(dig_tally(boxes, "format")$format, c("12\"", "CD"))
})

test_that("artist releases are tallied with their masters", {
  local_fixtures()
  releases <- dig_artist_releases(3001, per_page = 3)
  expect_equal(dig_tally(releases, "role")$n, 3L)
  expect_equal(dig_tally(releases, "format")$format, "10\"")
  expect_equal(dig_tally(releases, "label")$label, "Fernhollow Records")
  expect_equal(dig_tally(releases, "year", unique = TRUE)$n, c(1L, 2L))
  expect_equal(dig_tally(releases, "role")$share, 1)
})

test_that("master versions use major formats and release dates", {
  local_fixtures()
  versions <- dig_master_versions(2001)
  out <- dig_tally(versions, "format")
  expect_equal(out$format, c("CD", "Cassette", "Vinyl"))
  expect_equal(out$n, c(1L, 1L, 1L))
  expect_equal(dig_tally(versions, "country")$country, c("Poland", "UK", "UK & France"))
  expect_equal(dig_tally(versions, "year")$year, c(1994L, 1997L))
  expect_equal(dig_tally(versions, "decade")$n, 3L)
})

test_that("releases are tallied by country and month added", {
  local_fixtures()
  release <- dig_release(1001)
  expect_equal(dig_tally(release, "country")$country, "UK")
  expect_equal(dig_tally(release, "format")$format, "Vinyl")
  expect_equal(dig_tally(release, "added")$added, as.Date("2004-04-01"))
})
test_that("numbers and shares are formatted for reading", {
  expect_equal(count_of(1L, "copies"), "1 copy")
  expect_equal(count_of(2000L, "releases"), "2,000 releases")
  expect_equal(big_number(c(5L, 12345L)), c("5", "12,345"))
  expect_equal(percent(c(0.001, 1 / 200, 0.006, 0.5, 0)), c("<1%", "<1%", "1%", "50%", "0%"))
})

test_that("a missing column names the usable values and how to get it", {
  local_fixtures()
  collection <- dig_collection("example")
  error <- rlang::catch_cnd(dig_tally(collection, "country"))
  message <- cli::ansi_strip(conditionMessage(error))
  expect_match(message, "no country column")
  expect_match(message, "can be tallied by \"genre\", \"style\", \"format\", \"label\", \"artist\", \"decade\", \"year\", or \"added\"", fixed = TRUE)
  expect_match(message, "dig_release(x$release_id)", fixed = TRUE)
  copies <- dig_release(collection$release_id[1:2])
  expect_equal(dig_tally(copies, "country")$n, 2L)
})

test_that("the release hint is only given where it helps", {
  credits <- tibble::tibble(type = "release", id = 1:2, role = c("Main", "Remix"))
  message <- cli::ansi_strip(conditionMessage(rlang::catch_cnd(dig_tally(credits, "genre"))))
  expect_match(message, "can be tallied by \"role\"", fixed = TRUE)
  expect_no_match(message, "dig_release")
  expect_no_match(
    cli::ansi_strip(conditionMessage(rlang::catch_cnd(dig_tally(shelf(), "role")))),
    "dig_release"
  )
  nothing <- tibble::tibble(release_id = 1:2)
  expect_match(
    cli::ansi_strip(conditionMessage(rlang::catch_cnd(dig_tally(nothing, "genre")))),
    "no column that can be tallied"
  )
})

test_that("columns of the wrong type stop with a plain error", {
  x <- shelf()
  expect_error(dig_tally(dplyr::mutate(x, year = as.character(year)), "decade"), "years as numbers")
  expect_error(dig_tally(dplyr::mutate(x, year = as.character(year)), "year"), "years as numbers")
  expect_error(dig_tally(dplyr::mutate(x, date_added = format(date_added)), "added"), "must hold dates")
  expect_error(dig_tally(dplyr::mutate(x, genres = purrr::map(genres, \(g) list(g))), "genre"), "must hold text")
})

test_that("factors, numbers and lists are tallied as text", {
  x <- shelf()
  as_list <- dig_tally(dplyr::mutate(x, genres = purrr::map(genres, as.factor)), "genre")
  expect_equal(as_list, dig_tally(x, "genre"))
  numbers <- tibble::tibble(release_id = 1:3, genres = list(1, 2, c(1, 3)))
  expect_equal(dig_tally(numbers, "genre")$genre, c("1", "2", "3"))
  labels <- tibble::tibble(release_id = 1:2, label = list(c("A", "B"), "A"))
  expect_equal(dig_tally(labels, "label")$n, c(2L, 1L))
  countries <- tibble::tibble(release_id = 1:3, country = factor(c("UK", "UK", "Poland")))
  expect_equal(dig_tally(countries, "country")$country, c("UK", "Poland"))
})

test_that("all-NA columns give empty tallies", {
  x <- dplyr::mutate(shelf(), year = NA, date_added = NA, genres = NA)
  expect_equal(nrow(dig_tally(x, "decade")), 0)
  expect_equal(nrow(dig_tally(x, "added")), 0)
  expect_equal(nrow(dig_tally(x, "genre")), 0)
})

test_that("unique = TRUE without an ID column gives a plain error", {
  err <- expect_error(dig_tally(tibble::tibble(year = 1990), "year", unique = TRUE), "has no ID column")
  expect_no_match(conditionMessage(err), "In argument")
})

test_that("columns named like the arguments and variables do not change a tally", {
  clash <- shelf()
  for (name in c("x", "by", "n", "unique", "key", "call", "values", "long", "copy", "value", "column", "top", "id")) {
    clash[[name]] <- 100L * seq_len(nrow(clash))
  }
  for (by in c("genre", "style", "format", "label", "artist", "decade", "year", "added")) {
    for (unique in c(TRUE, FALSE)) {
      expect_equal(dig_tally(clash, by, n = 1, unique = unique), dig_tally(shelf(), by, n = 1, unique = unique))
    }
  }
})
