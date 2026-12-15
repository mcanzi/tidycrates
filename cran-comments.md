## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new submission.
* The words "tibbles", "Tracklists", "unnested" and "wantlist", flagged as
  possibly misspelled in DESCRIPTION, are spelled correctly. Tibbles are
  the data frames of the tibble package, a tracklist is the list of tracks
  of a release, "unnested" means spread from nested lists into one row per
  item, and a wantlist is the list of releases that a 'Discogs' user wants.
* No references describe the methods of the package: it is an interface
  to the 'Discogs' API, which the Description links to.

## Internet access

The package reads the 'Discogs' API, which since 1 December 2026 answers
only requests that carry a personal access token. Examples need a token
and the internet, so they run only in interactive sessions. The tests use
recorded, made-up responses, so checks send no requests. When the API
cannot be reached, functions give a message and return `NULL`.

## URLs

The links to www.discogs.com and support.discogs.com may return HTTP 403
to automated checks, because the site blocks requests that do not come
from a browser. The links work in a browser.

## Test environments

* local macOS install (R 4.6.2)
* GitHub Actions: ubuntu-latest (R release, R devel, R oldrel-1, R 4.1),
  macos-latest (R release), windows-latest (R release)
