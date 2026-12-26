# Set the 'Discogs' token

Sets the personal access token used for requests in this session. Since
1 December 2026, 'Discogs' answers only requests that carry a token, so
every function that sends requests needs one. A token can be generated
at <https://www.discogs.com/settings/developers>. With the token of
their owner,
[`dig_collection()`](https://mcanzi.de/tidycrates/reference/dig_collection.md)
and
[`dig_wantlist()`](https://mcanzi.de/tidycrates/reference/dig_wantlist.md)
can also read private collections and wantlists.

## Usage

``` r
dig_auth(token = Sys.getenv("DISCOGS_TOKEN"))
```

## Arguments

- token:

  A personal access token. By default the value of the `DISCOGS_TOKEN`
  environment variable. An empty string removes the token, so requests
  stop with an error until a token is set again. Spaces at either end
  are removed, and a token with spaces or line breaks inside is
  rejected.

## Value

`TRUE` if a token is set and `FALSE` otherwise, invisibly.

## Details

If `dig_auth()` is never called, the `DISCOGS_TOKEN` environment
variable is used. Storing the token in `.Renviron` keeps it out of your
scripts and out of tracebacks, which show calls as they were typed.

## Examples

``` r
if (FALSE) { # interactive()
dig_auth()
}
```
