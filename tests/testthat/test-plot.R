skip_if_not_installed("ggplot2")

geoms <- function(plot) {
  unname(purrr::map_chr(plot$layers, \(l) class(l$geom)[1]))
}

test_that("rankings are drawn as labelled lollipops", {
  plot <- dig_plot(shelf(), "genre")
  labs <- ggplot2::get_labs(plot)
  expect_s3_class(plot, "ggplot")
  expect_equal(geoms(plot), c("GeomSegment", "GeomPoint", "GeomText"))
  expect_equal(levels(plot$data$value), c("Jazz", "Pop", "Electronic"))
  expect_equal(plot$data$tip[1], "3 (60%)")
  expect_equal(labs$title, "Copies by genre")
  expect_equal(labs$caption, "Data provided by Discogs.")
  for (by in c("decade", "year", "added")) {
    expect_equal(ggplot2::get_labs(dig_plot(shelf(), by))$caption, "Data provided by Discogs.")
  }
  expect_equal(labs$subtitle, "5 copies. A copy can have more than one genre.")
  expect_match(ggplot2::get_alt_text(plot), "Electronic is the most common, with 3 copies (60%)", fixed = TRUE)
  lumped <- dig_plot(shelf(), "format", n = 1)
  expect_equal(lumped$layers[[2]]$aes_params$fill, c("#2a78d6", "#898781"))
  expect_match(ggplot2::get_labs(lumped)$subtitle, "the 1 most common of 3 formats shown")
})

test_that("roles are written as words", {
  credits <- tibble::tibble(type = "release", id = 1:3, role = c("TrackAppearance", "Main", "Main"))
  plot <- dig_plot(credits, "role")
  expect_equal(levels(plot$data$value), c("Track appearance", "Main"))
  expect_equal(ggplot2::get_labs(plot)$title, "Releases by role")
})

test_that("decades are columns with empty decades kept", {
  plot <- dig_plot(shelf(), "decade")
  expect_equal(ggplot2::get_labs(plot)$subtitle, "5 copies, 1 with an unknown year left out.")
  gap <- tibble::tibble(release_id = 1:3, year = c(1965L, 1987L, 1988L))
  expect_match(ggplot2::get_alt_text(dig_plot(gap, "decade")), "The most are from the 1980s, with 2.", fixed = TRUE)
  built <- ggplot2::ggplot_build(dig_plot(gap, "decade"))
  expect_equal(built$layout$panel_params[[1]]$x$get_labels(), c("1960s", "1970s", "1980s"))
  expect_equal(built$data[[1]]$y, c(1, 0, 2))
  expect_equal(ggplot2::get_labs(dig_plot(shelf(), "decade", unique = TRUE))$title, "Releases by decade")
})

test_that("years mark the busiest year", {
  plot <- dig_plot(shelf(), "year")
  expect_equal(ggplot2::layer_data(plot, 2)$label, "1987: 2")
  expect_match(ggplot2::get_alt_text(plot), "from 1987 to 1999. The most are from 1987, with 2.", fixed = TRUE)
  expect_equal(ggplot2::get_labs(dig_plot(shelf()[-2], "year"))$title, "Releases by year")
})

test_that("growth is a line with the total at the end", {
  plot <- dig_plot(shelf(), "added")
  expect_equal(geoms(plot), c("GeomArea", "GeomLine", "GeomPoint", "GeomText"))
  expect_equal(ggplot2::get_labs(plot)$title, "Copies over time")
  expect_equal(ggplot2::get_labs(plot)$subtitle, "5 copies added since January 2024.")
  expect_match(ggplot2::get_alt_text(plot), "reaching 5")
})

test_that("dig_plot handles empty and missing input", {
  empty <- purrr::map(c("genre", "added"), \(by) ggplot2::get_labs(dig_plot(shelf()[0, ], by)))
  expect_equal(purrr::map_chr(empty, "subtitle"), rep("Nothing to plot.", 2))
  expect_equal(purrr::map_chr(empty, "title"), c("Copies by genre", "Copies over time"))
  expect_equal(purrr::map_chr(empty, "caption"), rep("Data provided by Discogs.", 2))
  expect_null(dig_plot(NULL))
  expect_error(dig_plot(shelf(), "colour"), "must be one of")
  expect_error(dig_plot(shelf(), "country"), "no country column")
})

test_that("labels that would merge are kept apart", {
  spaced <- tibble::tibble(release_id = 1:3, artist = c("Foo  Bar", "Foo Bar", "Baz"))
  expect_equal(levels(dig_plot(spaced, "artist")$data$value), c("Foo Bar", "Foo  Bar", "Baz"))
  long <- tibble::tibble(release_id = 1:2, artist = c(strrep("Name ", 8), "B"))
  expect_match(levels(dig_plot(long, "artist")$data$value)[1], "\n", fixed = TRUE)
  roles <- tibble::tibble(type = "release", id = 1:2, role = c("TrackAppearance", "Track appearance"))
  expect_setequal(levels(dig_plot(roles, "role")$data$value), c("TrackAppearance", "Track appearance"))
})

test_that("growth starts from zero, even for one month", {
  one <- shelf()[1, ]
  plot <- dig_plot(one, "added")
  expect_equal(plot$data$total, c(0L, 1L))
  expect_equal(plot$data$added, as.Date(c("2023-12-01", "2024-01-01")))
  expect_no_message(ggplot2::ggplot_build(plot))
  expect_equal(ggplot2::get_labs(plot)$subtitle, "1 copy added since January 2024.")
})

test_that("plots of search results with artists or labels count results", {
  local_fixtures()
  out <- dig_search("Juniper Static")
  labs <- ggplot2::get_labs(dig_plot(out, "genre"))
  expect_equal(labs$title, "Results by genre")
  expect_equal(labs$subtitle, "3 results. A result can have more than one genre.")
  releases <- ggplot2::get_labs(dig_plot(out[out$type == "release", ], "genre"))
  expect_equal(releases$title, "Releases by genre")
})

test_that("the running total stays level in months without additions", {
  plot <- dig_plot(shelf(), "added")
  expect_equal(plot$data$added, seq(as.Date("2023-12-01"), as.Date("2025-02-01"), by = "month"))
  expect_equal(plot$data$total, c(0L, 2L, 2L, rep(4L, 11), 5L))
})

test_that("months are named in English in every locale", {
  before <- Sys.getlocale("LC_TIME")
  withr::defer(Sys.setlocale("LC_TIME", before))
  skip_if(suppressWarnings(Sys.setlocale("LC_TIME", "de_DE.UTF-8")) == "", "no German locale")
  expect_equal(ggplot2::get_labs(dig_plot(shelf(), "added"))$subtitle, "5 copies added since January 2024.")
})
