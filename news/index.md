# Changelog

## tidycrates 0.4.1

- [`dig_collection()`](https://mcanzi.de/tidycrates/reference/dig_collection.md)
  returns `instance_id` as a double. ‘Discogs’ now gives new copies IDs
  above 2147483647, the largest integer of R, and these were `NA`.
- [`saveRDS()`](https://rdrr.io/r/base/readRDS.html) of a function of
  tidycrates or of the last request of httr2 no longer writes the token
  to the file. This happened only if the package was installed with its
  source references, as with `R CMD INSTALL --with-keep.source`.
- `all = TRUE` also fetches pages that are added while a list is being
  fetched. They were left out without a message. A warning says when the
  number of items changed in the meantime, because items may then be
  missing or repeated.
- When the API cannot be reached, functions that send several requests
  stop at the first one that fails. They sent all the others too, each
  with its own message, before returning `NULL`.
- [`dig_plot()`](https://mcanzi.de/tidycrates/reference/dig_plot.md)
  with `by = "added"` keeps the running total level in months without
  additions. The line used to rise through them.
- [`dig_plot()`](https://mcanzi.de/tidycrates/reference/dig_plot.md)
  writes a share of 0.5% as “\<1%” instead of “0%” and names months in
  English in every locale. Plots without data have the caption “Data
  provided by Discogs.” too.
- Errors about IDs and usernames name the argument. For text they showed
  its value or type, such as `<chr>`, in place of the name.
- Usernames with a slash are rejected, because they led to another
  address of the API.
- Responses with the media type of ‘Discogs’,
  `application/vnd.discogs.v2.discogs+json`, are read. A response is
  always read as JSON text, even if it is the path of a file or a URL.
- Page numbers above 2147483647 are sent as they are instead of as `NA`.
- [`dig_collection()`](https://mcanzi.de/tidycrates/reference/dig_collection.md)
  turns 20,000 downloaded copies into a tibble in about 6 seconds
  instead of 14.
- The help of
  [`dig_rate_limit()`](https://mcanzi.de/tidycrates/reference/dig_rate_limit.md)
  says what happens when the clock of the computer is off.
- New hex logo: a photo of coloured panels behind white steel beams.

## tidycrates 0.4.0

- Since 1 December 2026, ‘Discogs’ answers requests without a personal
  access token with HTTP 401. Every function that sends requests now
  needs a token, set with
  [`dig_auth()`](https://mcanzi.de/tidycrates/reference/dig_auth.md) or
  in `DISCOGS_TOKEN`, and stops with an error before sending a request
  when none is set. The token is checked once for every request, instead
  of in
  [`dig_search()`](https://mcanzi.de/tidycrates/reference/dig_search.md),
  [`dig_price_suggestions()`](https://mcanzi.de/tidycrates/reference/dig_price_suggestions.md)
  and
  [`dig_collection_value()`](https://mcanzi.de/tidycrates/reference/dig_collection_value.md)
  only.
- An HTTP 401 error says to check the token.
- Requests without a token are no longer counted apart, at 25 a minute.
  [`dig_rate_limit()`](https://mcanzi.de/tidycrates/reference/dig_rate_limit.md)
  no longer has the `authenticated` column.
- The package help gives the address of the API as code instead of a
  link, because it answers link checks with HTTP 401.
- The help of
  [`dig_label_releases()`](https://mcanzi.de/tidycrates/reference/dig_label_releases.md)
  lists its columns.
- The checks of text arguments, the plot themes and the readers of the
  database functions share their code. Their outputs are unchanged.

## tidycrates 0.3.0

- [`dig_collection()`](https://mcanzi.de/tidycrates/reference/dig_collection.md)
  returns the folder name of each copy in a `folder` column. The folders
  are read with one more request, which is skipped without a token and
  when the token owner is known to be someone else. In these cases, and
  when that request fails, the names are `NA` and the collection is
  still returned.
- tidycrates counts its requests as ‘Discogs’ does, from the current
  clock minute and a shrinking share of the previous one, and no longer
  uses the throttle of httr2. Requests are sent at once while the count
  has room, up to 59 a minute with a token and 24 without, and later
  ones wait only until it has room again. A higher count reported by
  ‘Discogs’, for example because other applications use the same token,
  is added to it. In 0.2.0, requests were spaced out evenly, so every
  small batch waited about a second for each request.
- A message says how long each wait or retry takes. When several items
  are fetched, the progress bar counts the wait down instead, and its
  ETA includes the waits still to come.
- [`dig_tally()`](https://mcanzi.de/tidycrates/reference/dig_tally.md)
  and [`dig_plot()`](https://mcanzi.de/tidycrates/reference/dig_plot.md)
  stop with a plain error when a column has the wrong type, such as
  years stored as text. They tally factors, numbers and list columns of
  labels or formats as text.
- A byte order mark at the start of a response is removed without a
  warning.
- A wrong filter in
  [`dig_search()`](https://mcanzi.de/tidycrates/reference/dig_search.md),
  and `unique = TRUE` in
  [`dig_tally()`](https://mcanzi.de/tidycrates/reference/dig_tally.md)
  for data without an ID column, stop with a plain error, without the
  purrr or dplyr context around it.
- The option `tidycrates.cache` must be `TRUE` or `FALSE`. Other values,
  such as `"yes"`, used to turn the cache off without saying so.
- The readers, the rate limit messages and the plots share their code.
  Their outputs are unchanged.
- The pkgdown site takes its theme from the stylesheet of mcanzi.de,
  `https://mcanzi.de/css/pkgdown.css`, instead of keeping its own. Its
  web app manifest gives the package name and finds its icons. The
  README installs the package from R-universe.

## tidycrates 0.2.0

- [`dig_search()`](https://mcanzi.de/tidycrates/reference/dig_search.md)
  searches the ‘Discogs’ database by a query, by filters or by both, and
  returns one row per release, master release, artist or label. It needs
  a token.
  [`dig_tally()`](https://mcanzi.de/tidycrates/reference/dig_tally.md)
  and [`dig_plot()`](https://mcanzi.de/tidycrates/reference/dig_plot.md)
  can count the results by genre, style, format, label, country, year or
  decade, and
  [`dig_plot()`](https://mcanzi.de/tidycrates/reference/dig_plot.md)
  counts “results” instead of “releases” when they include artists or
  labels.
- [`dig_collection()`](https://mcanzi.de/tidycrates/reference/dig_collection.md)
  returns the media and sleeve condition of each copy as factors from
  best to worst, with the same grades as
  [`dig_price_suggestions()`](https://mcanzi.de/tidycrates/reference/dig_price_suggestions.md).
  The collection fields are read with one more request, and only when a
  copy has a value in one of them. If that request fails, the conditions
  are `NA` and the collection is kept.
- An HTTP error for one of several IDs now stops with the message from
  ‘Discogs’, without a purrr error about the index around it.
- A response body of `null` gives a row of `NA` instead of returning
  `NULL` without a message.
- [`dig_collection_value()`](https://mcanzi.de/tidycrates/reference/dig_collection_value.md)
  keeps the sign of negative values.
- [`dig_collection_folders()`](https://mcanzi.de/tidycrates/reference/dig_collection_folders.md)
  lists the folders of a collection with their IDs, which
  [`dig_collection()`](https://mcanzi.de/tidycrates/reference/dig_collection.md)
  takes as `folder`.
- [`dig_companies()`](https://mcanzi.de/tidycrates/reference/unnest_release.md)
  unnests the labels and other companies of releases.
- [`dig_cache_clear()`](https://mcanzi.de/tidycrates/reference/dig_cache_clear.md)
  empties the cache.
- [`dig_collection()`](https://mcanzi.de/tidycrates/reference/dig_collection.md),
  [`dig_wantlist()`](https://mcanzi.de/tidycrates/reference/dig_wantlist.md),
  [`dig_collection_folders()`](https://mcanzi.de/tidycrates/reference/dig_collection_folders.md)
  and
  [`dig_collection_value()`](https://mcanzi.de/tidycrates/reference/dig_collection_value.md)
  use the owner of the token when no username is given.
- Requests are spaced out evenly. Before, the first 25 requests were
  sent at once, so a batch of more than 25 could exceed the rate limit
  of ‘Discogs’.
- A rate limit that is still exceeded after several tries gives a
  message and returns `NULL`, as when the API cannot be reached.
- `dig_search(all = TRUE)` stops before fetching more than 100 pages.
- [`dig_wantlist()`](https://mcanzi.de/tidycrates/reference/dig_wantlist.md)
  leaves out the notes of the user, as
  [`dig_collection()`](https://mcanzi.de/tidycrates/reference/dig_collection.md)
  does.
- Tokens with spaces or line breaks inside, and usernames made only of
  dots, are rejected.
- jsonlite is now imported. It was needed to read every response but was
  only suggested. httr2 1.2.2 and, for plots, ggplot2 3.5.2 are now
  required.
- The made-up data of the tests and README agree with each other.

## tidycrates 0.1.0

First release.

- A request layer with token authentication, a custom user agent,
  throttling to the ‘Discogs’ rate limit, retries after HTTP 429,
  pagination and optional caching.
- [`dig_release()`](https://mcanzi.de/tidycrates/reference/dig_release.md),
  [`dig_master()`](https://mcanzi.de/tidycrates/reference/dig_master.md),
  [`dig_artist()`](https://mcanzi.de/tidycrates/reference/dig_artist.md)
  and
  [`dig_label()`](https://mcanzi.de/tidycrates/reference/dig_label.md)
  read the ‘Discogs’ database. Images and prices are left out.
- [`dig_tracklist()`](https://mcanzi.de/tidycrates/reference/unnest_release.md),
  [`dig_credits()`](https://mcanzi.de/tidycrates/reference/unnest_release.md),
  [`dig_formats()`](https://mcanzi.de/tidycrates/reference/unnest_release.md)
  and
  [`dig_identifiers()`](https://mcanzi.de/tidycrates/reference/unnest_release.md)
  unnest release data into one row per item.
- [`dig_artist_releases()`](https://mcanzi.de/tidycrates/reference/dig_artist_releases.md),
  [`dig_label_releases()`](https://mcanzi.de/tidycrates/reference/dig_label_releases.md)
  and
  [`dig_master_versions()`](https://mcanzi.de/tidycrates/reference/dig_master_versions.md)
  list releases, with all pages on request.
- [`dig_collection()`](https://mcanzi.de/tidycrates/reference/dig_collection.md)
  and
  [`dig_wantlist()`](https://mcanzi.de/tidycrates/reference/dig_wantlist.md)
  list the collection and wantlist of a user. Private ones can be read
  with the token of their owner, and neither is cached.
- [`dig_price_stats()`](https://mcanzi.de/tidycrates/reference/dig_price_stats.md),
  [`dig_price_suggestions()`](https://mcanzi.de/tidycrates/reference/dig_price_suggestions.md)
  and
  [`dig_collection_value()`](https://mcanzi.de/tidycrates/reference/dig_collection_value.md)
  read marketplace data. They are never cached, and the last two need a
  token.
- [`dig_tally()`](https://mcanzi.de/tidycrates/reference/dig_tally.md)
  counts a collection, a wantlist or the output of the database and list
  functions by genre, style, format, label, artist, role, country, year,
  decade or month added.
  [`dig_plot()`](https://mcanzi.de/tidycrates/reference/dig_plot.md)
  plots the counts with ggplot2 as labelled lollipops, columns or a
  growth line, with titles, subtitles and alt text.
- Cached responses are kept for at most six hours, as the API Terms of
  Use require.
- Plots carry the caption “Data provided by Discogs.”, which the API
  Terms of Use require. The help pages and README explain which fields
  are CC0 and that collections, wantlists, usernames and marketplace
  data are Restricted Data.
- The tests and README examples use made-up data instead of data from
  ‘Discogs’. `data-raw/fixtures.R` creates it.
- IDs can also be given as codes copied from ‘Discogs’, such as
  `"[a514141]"` or `"a514141"`. A code of the wrong type, such as a
  master release code given to
  [`dig_release()`](https://mcanzi.de/tidycrates/reference/dig_release.md),
  gives an error that names the right function.
- Unknown release dates, which ‘Discogs’ gives as `"0"`, are `NA`.
- README and pkgdown site in the theme of mcanzi.de.
