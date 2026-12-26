#' Set the 'Discogs' token
#'
#' Sets the personal access token used for requests in this session. Since
#' 1 December 2026, 'Discogs' answers only requests that carry a token, so
#' every function that sends requests needs one. A token can be generated
#' at <https://www.discogs.com/settings/developers>. With the token of
#' their owner, [dig_collection()] and [dig_wantlist()] can also read
#' private collections and wantlists.
#'
#' If `dig_auth()` is never called, the `DISCOGS_TOKEN` environment
#' variable is used. Storing the token in `.Renviron` keeps it out of your
#' scripts and out of tracebacks, which show calls as they were typed.
#'
#' @param token A personal access token. By default the value of the
#'   `DISCOGS_TOKEN` environment variable. An empty string removes the
#'   token, so requests stop with an error until a token is set again.
#'   Spaces at either end are removed, and a token with spaces or line
#'   breaks inside is rejected.
#'
#' @return `TRUE` if a token is set and `FALSE` otherwise, invisibly.
#'
#' @examplesIf interactive()
#' dig_auth()
#'
#' @export
dig_auth <- function(token = Sys.getenv("DISCOGS_TOKEN")) {
  check_string(token)
  token <- clean_token(token)
  dig_env$token <- token
  dig_env$identity <- NULL
  set <- nzchar(token)
  cli::cli_inform(if (set) "Requests will be made with a token." else "No token is set, so requests will stop with an error.")
  invisible(set)
}

auth_token <- function(call = rlang::caller_env()) {
  token <- clean_token(dig_env$token %||% Sys.getenv("DISCOGS_TOKEN"), call = call)
  if (!nzchar(token)) {
    cli::cli_abort(
      c(
        "Requests to 'Discogs' need a personal access token.",
        i = "Set one with {.fn dig_auth}, which reads the {.envvar DISCOGS_TOKEN} environment variable by default."
      ),
      call = call
    )
  }
  token
}

clean_token <- function(token, call = rlang::caller_env()) {
  token <- stringr::str_trim(token)
  if (stringr::str_detect(token, "[[:space:][:cntrl:]]")) {
    cli::cli_abort(
      c(
        "The token must not contain spaces or line breaks.",
        i = "Check the value given to {.fn dig_auth} or the {.envvar DISCOGS_TOKEN} environment variable."
      ),
      call = call
    )
  }
  token
}

#' Set the user agent
#'
#' 'Discogs' asks every application to identify itself with a user agent.
#' Requests are sent as `tidycrates/<version>
#' (+https://github.com/mcanzi/tidycrates)` by default. A name set here is
#' placed in front, so requests from your script or application can be told
#' apart.
#'
#' @param agent The name and version of your application, for example
#'   `"MyCollectionStats/1.0"`. `NULL` returns the current user agent
#'   without changing it, and an empty string restores the default.
#'
#' @return The user agent, invisibly if `agent` is given.
#'
#' @examples
#' dig_user_agent()
#'
#' @export
dig_user_agent <- function(agent = NULL) {
  if (is.null(agent)) {
    return(user_agent())
  }
  check_string(agent)
  dig_env$agent <- stringr::str_squish(agent)
  invisible(user_agent())
}

user_agent <- function() {
  base <- paste0(
    "tidycrates/", utils::packageVersion("tidycrates"),
    " (+https://github.com/mcanzi/tidycrates)"
  )
  agent <- dig_env$agent %||% ""
  if (nzchar(agent)) paste(agent, base) else base
}
