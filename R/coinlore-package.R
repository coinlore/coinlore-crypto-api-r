#' coinlore: Free Cryptocurrency Market Data from the 'CoinLore' API
#'
#' Functions for every route of the free CoinLore cryptocurrency API v2. No API
#' key is needed.
#'
#' Lists of records, such as quotes or candles, are returned as data frames;
#' single records as lists. The response metadata, such as `synced_at` and
#' pagination, is attached to every result: read it with [cl_meta()].
#'
#' Prices, volumes, supplies and percentage changes arrive from the API as
#' decimal strings and are converted to numbers (doubles, about 15 significant
#' digits). Set `options(coinlore.decimals = "character")` to keep them as the
#' API's exact text. Columns named `time` are converted to `POSIXct` in UTC.
#'
#' @section Options:
#' * `coinlore.base_url`: the API host, default `"https://api.coinlore.net"`.
#'   Change it only to route requests through your own proxy or mirror.
#' * `coinlore.timeout`: seconds each attempt may take, default 10.
#' * `coinlore.max_retries`: extra attempts after a network error or an HTTP
#'   429, 502, 503 or 504 response, default 2. 0 disables retries.
#' * `coinlore.retry_backoff`: the first retry wait in seconds, default 0.5,
#'   doubled for each later attempt up to 8 seconds, with jitter. A
#'   `Retry-After` header takes precedence, up to 30 seconds.
#' * `coinlore.user_agent`: text added to the User-Agent header, such as your
#'   app's name.
#' * `coinlore.api_key`: an optional key, sent as `X-API-Key`. The public API
#'   needs none.
#' * `coinlore.decimals`: `"numeric"` (default) or `"character"`.
#'
#' @section Errors:
#' Failures signal conditions you can catch by class with [tryCatch()]:
#' `coinlore_invalid_parameter` (HTTP 400), `coinlore_not_found` (404),
#' `coinlore_rate_limit` (429), `coinlore_data_unavailable` (503),
#' `coinlore_server_error` (other 5xx), all of class `coinlore_api_error` with
#' fields `status`, `code` and `body`; `coinlore_connection_error` with field
#' `timeout`; and `coinlore_error`, the class of every one of them.
#'
#' @keywords internal
"_PACKAGE"
