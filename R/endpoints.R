# One function per API v2 route.

# Fetches a route and returns its parsed, numified JSON.
cl_json <- function(path, params = list()) {
  body <- cl_request(path, params)
  parsed <- tryCatch(
    jsonlite::fromJSON(body, simplifyVector = FALSE, bigint_as_char = TRUE),
    error = function(e) {
      stop(cl_condition(character(), paste0("The API returned invalid JSON for ", path, ": ", conditionMessage(e))))
    }
  )
  cl_numify(parsed)
}

cl_data <- function(path, params = list(), rows = FALSE) {
  json <- cl_json(path, params)
  data <- if (rows) cl_rows(json$data) else cl_simplify(json$data)
  cl_with_meta(data, json$meta)
}

# Fetches one page, or every page from `start` when all = TRUE, following meta.next_start.
cl_paged <- function(path, params, all) {
  json <- cl_json(path, params)
  records <- json$data
  meta <- json$meta
  start <- params$start
  while (isTRUE(all)) {
    next_start <- meta$next_start
    # Stop at the end, and guard against a page that would not move forward.
    if (!is.numeric(next_start) || next_start <= start) break
    start <- next_start
    params$start <- start
    page <- cl_json(path, params)
    records <- c(records, page$data)
    meta <- page$meta
  }
  cl_with_meta(cl_rows(records), meta)
}

# /coin/technicals/ and /performance/ return their fields at the top level, unlike every
# other v2 route. Accept both shapes.
cl_unwrapped <- function(path, params) {
  json <- cl_json(path, params)
  if (is.list(json) && "data" %in% names(json)) {
    return(cl_with_meta(cl_simplify(json$data), json$meta))
  }
  cl_with_meta(cl_simplify(json), NULL)
}

#' Coin prices
#'
#' Prices for up to 100 coins by ID, slug or symbol, in one or more currencies.
#'
#' @param ids Coin IDs, slugs or symbols, such as `c("bitcoin", "eth", 90)`.
#' @param vs Up to 10 currency codes, default USD. `"btc"` is supported.
#' @param include Any of `"market_cap"`, `"volume_24h"` and `"change_24h"`.
#' @return A data frame with one row per coin found: `query` (the identifier as
#'   given), `id`, `symbol`, `name`, `nameid`, then `price_<code>` for each
#'   currency, and `market_cap_<code>`, `volume_24h_<code>` and
#'   `percent_change_24h` when requested. Identifiers that matched no coin are
#'   listed in `cl_meta(x)$not_found`.
#' @export
#' @examples
#' \donttest{
#' cl_price(c("bitcoin", "ethereum"), vs = c("usd", "eur"))
#' }
cl_price <- function(ids, vs = NULL, include = NULL) {
  json <- cl_json("price", list(ids = ids, vs = vs, include = include))
  records <- lapply(names(json$data), function(query) {
    entry <- json$data[[query]]
    row <- list(query = query, id = entry$id, symbol = entry$symbol, name = entry$name, nameid = entry$nameid)
    for (map in c("prices", "market_cap", "volume_24h")) {
      prefix <- if (map == "prices") "price" else map
      for (code in names(entry[[map]])) {
        row[[paste0(prefix, "_", tolower(code))]] <- entry[[map]][[code]]
      }
    }
    row$percent_change_24h <- entry$percent_change_24h
    row
  })
  cl_with_meta(cl_rows(records), json$meta)
}

#' Search coins
#'
#' Coins matching a name, symbol, slug or token contract address, best match
#' first (up to 20).
#'
#' @param query The text to search for.
#' @param include_market `TRUE` to add `price_usd` and `percent_change_24h`.
#' @return A data frame of coins.
#' @export
#' @examples
#' \donttest{
#' cl_search("solana")
#' }
cl_search <- function(query, include_market = FALSE) {
  cl_data("search", list(q = query, include = if (isTRUE(include_market)) "market"), rows = TRUE)
}

#' Asset directory
#'
#' @return A data frame of every coin: `id`, `symbol`, `name`, `nameid` and `rank`.
#' @export
#' @examples
#' \donttest{
#' head(cl_assets())
#' }
cl_assets <- function() cl_data("assets", rows = TRUE)

#' Quotes for coins
#'
#' Price, market cap, volume, supply and 1-hour, 24-hour and 7-day changes for
#' up to 100 coins, in request order.
#'
#' @param ids CoinLore coin IDs, such as `c(90, 80)` for Bitcoin and Ethereum.
#' @param currency Add `price`, `market_cap` and `volume_24h` in this currency,
#'   such as `"EUR"`.
#' @param currencies Add `prices` for up to 10 currencies. Use `currency` or
#'   `currencies`, not both.
#' @return A data frame of quotes.
#' @export
#' @examples
#' \donttest{
#' cl_ticker(c(90, 80))
#' }
cl_ticker <- function(ids, currency = NULL, currencies = NULL) {
  cl_data("ticker", list(id = ids, currency = currency, currencies = currencies), rows = TRUE)
}

#' Quotes for all coins
#'
#' Quotes for all coins, by rank, one page at a time or all at once.
#'
#' @inheritParams cl_ticker
#' @param start Offset of the first coin, by rank.
#' @param limit Page size, 1 to 100.
#' @param all `TRUE` to fetch every page from `start`, following
#'   `meta$next_start`. That is one request per `limit` coins.
#' @return A data frame of quotes. `cl_meta(x)$next_start` is the next page's
#'   start, or `NULL` at the end.
#' @export
#' @examples
#' \donttest{
#' top <- cl_tickers(limit = 10)
#' top[, c("rank", "symbol", "price_usd")]
#' }
cl_tickers <- function(start = 0, limit = 100, currency = NULL, currencies = NULL, all = FALSE) {
  cl_paged("tickers", list(start = start, limit = limit, currency = currency, currencies = currencies), all)
}

#' Coin details
#'
#' Links, supply, price milestones, sectors and contracts.
#'
#' @param coin_id A CoinLore coin ID, such as `90` for Bitcoin.
#' @return A list.
#' @export
#' @examples
#' \donttest{
#' cl_coin_info(90)$website
#' }
cl_coin_info <- function(coin_id) cl_data("coin/info", list(id = coin_id))

#' Daily candles
#'
#' Daily USD open, high, low, close and volume, newest first.
#'
#' @inheritParams cl_coin_info
#' @param limit 1 to 365. Default 365.
#' @return A data frame with `time` (`POSIXct`, UTC), `open`, `high`, `low`,
#'   `close` and `volume`.
#' @export
#' @examples
#' \donttest{
#' candles <- cl_ohlcv(90, limit = 30)
#' plot(candles$time, candles$close, type = "l")
#' }
cl_ohlcv <- function(coin_id, limit = NULL) cl_data("coin/ohlcv", list(coin = coin_id, limit = limit), rows = TRUE)

#' Price history for the last 24 hours
#'
#' @inheritParams cl_coin_info
#' @param interval `"1h"` (default, up to 24 points) or `"30m"` (up to 48).
#' @param limit The most recent points to return.
#' @return A data frame with `time` (`POSIXct`, UTC) and `price` in USD,
#'   oldest first.
#' @export
#' @examples
#' \donttest{
#' cl_history(90, interval = "30m")
#' }
cl_history <- function(coin_id, interval = NULL, limit = NULL) {
  cl_data("coin/history", list(id = coin_id, interval = interval, limit = limit), rows = TRUE)
}

#' Sparklines
#'
#' Chart-ready USD price series for up to 20 coins.
#'
#' @param ids Coin IDs, slugs or symbols.
#' @param period `"24h"`, `"7d"` (default), `"30d"`, `"90d"` or `"1y"`.
#' @return A data frame in long format: `query` (the identifier as given),
#'   `id`, `time` (`POSIXct`, UTC) and `price`. Gaps are `NA`. `cl_meta(x)`
#'   has `period`, `interval_seconds`, `start_at` and `currency`.
#' @export
#' @examples
#' \donttest{
#' cl_sparklines(c("bitcoin", "ethereum"), period = "24h")
#' }
cl_sparklines <- function(ids, period = NULL) {
  json <- cl_json("sparklines", list(ids = ids, period = period))
  step <- json$interval_seconds
  frames <- lapply(names(json$data), function(query) {
    series <- json$data[[query]]
    prices <- vapply(series$prices, function(p) if (is.null(p)) NA_real_ else as.numeric(p), numeric(1))
    data.frame(
      query = rep(query, length(prices)),
      id = rep(if (is.null(series$id)) NA_character_ else series$id, length(prices)),
      time = as.POSIXct(json$start_at + (seq_along(prices) - 1) * step, origin = "1970-01-01", tz = "UTC"),
      price = prices
    )
  })
  frame <- if (length(frames) == 0) data.frame() else do.call(rbind, frames)
  cl_with_meta(frame, json[c("period", "interval_seconds", "start_at", "currency")])
}

#' Markets for a coin
#'
#' @inheritParams cl_coin_info
#' @return A data frame of up to 50 trading pairs, highest USD volume first.
#' @export
#' @examples
#' \donttest{
#' head(cl_markets(90))
#' }
cl_markets <- function(coin_id) cl_data("coin/markets", list(id = coin_id), rows = TRUE)

#' Technical analysis
#'
#' The daily technical rating (`strong_buy`, `buy`, `neutral`, `sell` or
#' `strong_sell`), signal counts and indicators such as `rsi_14`, `macd`,
#' `sma_50` and `adx_14`.
#'
#' @inheritParams cl_coin_info
#' @return A list. Signals `coinlore_not_found` with code
#'   `technicals_not_available` when the coin has no current data.
#' @export
#' @examples
#' \donttest{
#' cl_technicals(90)$rating
#' }
cl_technicals <- function(coin_id) cl_unwrapped("coin/technicals", list(id = coin_id))

#' Price forecast
#'
#' CoinLore's model projections: tomorrow, 7 days and coming years. They are
#' model output, not guaranteed prices.
#'
#' @inheritParams cl_coin_info
#' @return A list with `short_term` and `long_term`. Signals
#'   `coinlore_not_found` with code `forecast_not_available` when the coin has
#'   none.
#' @export
#' @examples
#' \donttest{
#' cl_forecast(90)$short_term$tomorrow
#' }
cl_forecast <- function(coin_id) cl_data("coin/forecast", list(id = coin_id))

#' Liquidity rating
#'
#' @inheritParams cl_coin_info
#' @return A list with the rating (`high`, `medium`, `low`, `very_low` or
#'   `none`), active exchange and pair counts, and data quality.
#' @export
#' @examples
#' \donttest{
#' cl_liquidity(90)$liquidity$rating
#' }
cl_liquidity <- function(coin_id) cl_data("coin/liquidity", list(id = coin_id))

#' Performance
#'
#' @inheritParams cl_coin_info
#' @return A list with 7-day, 30-day, 90-day, 1-year and year-to-date
#'   `returns`, `ath_drawdown_pct` and `volatility_30d_annualized_pct`, in
#'   percent.
#' @export
#' @examples
#' \donttest{
#' cl_performance(90)$returns
#' }
cl_performance <- function(coin_id) cl_unwrapped("performance", list(id = coin_id))

#' Social statistics
#'
#' @inheritParams cl_coin_info
#' @return A list of Reddit and Twitter statistics.
#' @export
#' @examples
#' \donttest{
#' cl_social_stats(90)
#' }
cl_social_stats <- function(coin_id) cl_data("coin/social_stats", list(id = coin_id))

#' Compare coins
#'
#' Returns, volatility, drawdown, correlation and a normalized chart for 2 to
#' 5 coins.
#'
#' @param ids 2 to 5 coin IDs or slugs.
#' @param days 7 to 365. Default 90.
#' @return A list with data frames `coins`, `correlation` and `normalized`.
#' @export
#' @examples
#' \donttest{
#' cl_compare(c(90, 80), days = 30)$coins
#' }
cl_compare <- function(ids, days = NULL) cl_data("compare", list(ids = ids, days = days))

#' Currencies
#'
#' @return A data frame of supported currency `code`s and their `rate_per_usd`.
#' @export
#' @examples
#' \donttest{
#' cl_currencies()
#' }
cl_currencies <- function() cl_data("currencies", rows = TRUE)

#' Convert an amount
#'
#' Converts an amount of a coin to another coin or a fiat currency.
#'
#' @param from A coin ID or slug.
#' @param to A coin ID, slug or currency code.
#' @param amount The amount. Default 1.
#' @return A list with `from`, `to`, `amount`, `converted_amount` and `rate`.
#' @export
#' @examples
#' \donttest{
#' cl_convert("bitcoin", "EUR", amount = 0.5)$converted_amount
#' }
cl_convert <- function(from, to, amount = NULL) cl_data("convert", list(from = from, to = to, amount = amount))

#' Sectors
#'
#' @return A data frame of every sector with its member count, market cap,
#'   volume and change.
#' @export
#' @examples
#' \donttest{
#' cl_sectors()
#' }
cl_sectors <- function() cl_data("sectors", rows = TRUE)

#' Coins in a sector
#'
#' @param sector_id A sector ID from [cl_sectors()].
#' @inheritParams cl_tickers
#' @return A data frame of member quotes, by market cap. `cl_meta(x)$sector`
#'   describes the sector.
#' @export
#' @examples
#' \donttest{
#' cl_sector("decentralized-exchange", limit = 10)
#' }
cl_sector <- function(sector_id, start = 0, limit = 100, all = FALSE) {
  cl_paged("sector", list(id = sector_id, start = start, limit = limit), all)
}

#' Exchanges
#'
#' @return A data frame of the exchange directory.
#' @export
#' @examples
#' \donttest{
#' head(cl_exchanges())
#' }
cl_exchanges <- function() cl_data("exchanges", rows = TRUE)

#' Exchange details
#'
#' @param exchange_id An exchange ID from [cl_exchanges()].
#' @return A list, with up to 100 trading pairs in the data frame `pairs`.
#' @export
#' @examples
#' \donttest{
#' cl_exchange(5)$pairs
#' }
cl_exchange <- function(exchange_id) cl_data("exchange", list(id = exchange_id))

#' Global market
#'
#' @return A list: total market cap and volume, Bitcoin and Ethereum dominance,
#'   and 24-hour changes.
#' @export
#' @examples
#' \donttest{
#' cl_global()$btc_d
#' }
cl_global <- function() cl_data("global")

#' Fear and Greed Index
#'
#' The Crypto Fear and Greed Index, 0 (extreme fear) to 100 (extreme greed),
#' from alternative.me.
#'
#' @return A list with `value`, `classification` and `observed_at`.
#' @export
#' @examples
#' \donttest{
#' cl_fear_and_greed()$value
#' }
cl_fear_and_greed <- function() cl_data("fear-and-greed")

#' Top gainers and losers
#'
#' @param sort `"1h"`, `"24h"` (default) or `"7d"`.
#' @return A list of two data frames, `winners` and `losers`, up to 20 each.
#' @export
#' @examples
#' \donttest{
#' cl_movers("7d")$winners
#' }
cl_movers <- function(sort = NULL) {
  movers <- cl_data("movers", list(sort = sort))
  for (side in c("winners", "losers")) {
    if (!is.data.frame(movers[[side]])) movers[[side]] <- cl_rows(list())
  }
  movers
}

#' Coin screener
#'
#' Coins matching every given filter. Bounds are inclusive; `NULL` leaves a
#' filter out.
#'
#' @param min_rsi,max_rsi Bounds of the daily RSI(14).
#' @param min_volume Minimum 24-hour volume in USD.
#' @param min_market_cap Minimum market cap in USD.
#' @param category A sector ID from [cl_sectors()].
#' @param rating `"bullish"`, `"bearish"`, or an exact daily rating such as
#'   `"neutral"`.
#' @param sort `"market_cap"` (default), `"volume"`, `"volume_change"` or `"rsi"`.
#' @param order `"desc"` (default) or `"asc"`.
#' @param start Offset of the first result.
#' @param limit Page size. Default 20, or 100 with `all = TRUE`.
#' @param all `TRUE` to fetch every page, following `meta$next_start`.
#' @return A data frame of quotes with `rsi_14`, `rating` and
#'   `volume_change_24h`.
#' @export
#' @examples
#' \donttest{
#' cl_screener(max_rsi = 30, min_market_cap = 1e9, rating = "bullish")
#' }
cl_screener <- function(min_rsi = NULL, max_rsi = NULL, min_volume = NULL, min_market_cap = NULL,
                        category = NULL, rating = NULL, sort = NULL, order = NULL,
                        start = 0, limit = NULL, all = FALSE) {
  if (is.null(limit)) limit <- if (isTRUE(all)) 100 else 20
  cl_paged("screener", list(
    min_rsi = min_rsi, max_rsi = max_rsi, min_volume = min_volume, min_market_cap = min_market_cap,
    category = category, rating = rating, sort = sort, order = order, start = start, limit = limit
  ), all)
}

#' Call any route
#'
#' Calls any v2 route, including ones added after this release.
#'
#' @inheritParams cl_url
#' @param simplify `TRUE` (default) to turn arrays into vectors and data
#'   frames; `FALSE` to return the parsed JSON as nested lists.
#' @return The whole response, usually a list with `data` and `meta`.
#' @export
#' @examples
#' \donttest{
#' cl_get("coin/info", list(id = 90))$data$name
#' }
cl_get <- function(path, params = list(), simplify = TRUE) {
  json <- cl_json(path, params)
  if (isTRUE(simplify)) cl_simplify(json) else json
}

#' Call a route as CSV
#'
#' Supported by `price`, `tickers`, `coin/ohlcv` and `coin/history`.
#'
#' @inheritParams cl_url
#' @return The CSV text. Read it with `read.csv(text = ...)`.
#' @export
#' @examples
#' \donttest{
#' csv <- cl_get_csv("coin/ohlcv", list(coin = 90, limit = 30))
#' read.csv(text = csv)
#' }
cl_get_csv <- function(path, params = list()) {
  params$format <- "csv"
  cl_request(path, params)
}
