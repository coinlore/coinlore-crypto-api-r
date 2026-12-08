test_that("ticker builds the URL and converts decimals", {
  api <- mock_api(reply(body = '{"data":[{"id":"90","symbol":"BTC","rank":1,"price_usd":"48277.551052632","max_supply":null,
    "percent_change_1h":"-0.12","prices":{"EUR":"44000.1"}}],"meta":{"synced_at":"2026-12-08T10:00:00Z"}}'))
  quotes <- cl_ticker(c(90, 80), currencies = c("EUR", "GBP"))

  expect_equal(api$requests[[1]]$url, "https://api.coinlore.net/api/v2/ticker/?id=90,80&currencies=EUR,GBP")
  expect_s3_class(quotes, "data.frame")
  expect_identical(quotes$symbol, "BTC")
  expect_identical(quotes$rank, 1L)
  expect_equal(quotes$price_usd, 48277.551052632)
  expect_equal(quotes$percent_change_1h, -0.12)
  expect_true(is.na(quotes$max_supply))
  expect_equal(quotes$prices[[1]]$EUR, 44000.1)
  expect_identical(cl_meta(quotes)$synced_at, "2026-12-08T10:00:00Z")
})

test_that("every function calls its route with its parameters", {
  cases <- list(
    list(function() cl_price(c("btc", "eth"), vs = c("usd", "eur"), include = "market_cap"), "price", list(ids = "btc,eth", include = "market_cap", vs = "usd,eur")),
    list(function() cl_search("bitcoin", include_market = TRUE), "search", list(include = "market", q = "bitcoin")),
    list(function() cl_assets(), "assets", list()),
    list(function() cl_tickers(start = 100, limit = 50, currency = "EUR"), "tickers", list(currency = "EUR", limit = "50", start = "100")),
    list(function() cl_tickers(), "tickers", list(limit = "100", start = "0")),
    list(function() cl_coin_info(90), "coin/info", list(id = "90")),
    list(function() cl_ohlcv(90, limit = 30), "coin/ohlcv", list(coin = "90", limit = "30")),
    list(function() cl_ohlcv("90"), "coin/ohlcv", list(coin = "90")),
    list(function() cl_history(90, "30m", 10), "coin/history", list(id = "90", interval = "30m", limit = "10")),
    list(function() cl_sparklines(c("bitcoin", 80), "30d"), "sparklines", list(ids = "bitcoin,80", period = "30d")),
    list(function() cl_markets(90), "coin/markets", list(id = "90")),
    list(function() cl_technicals(90), "coin/technicals", list(id = "90")),
    list(function() cl_forecast(90), "coin/forecast", list(id = "90")),
    list(function() cl_liquidity(90), "coin/liquidity", list(id = "90")),
    list(function() cl_performance(90), "performance", list(id = "90")),
    list(function() cl_social_stats(90), "coin/social_stats", list(id = "90")),
    list(function() cl_compare(c(90, "ethereum"), days = 30), "compare", list(days = "30", ids = "90,ethereum")),
    list(function() cl_currencies(), "currencies", list()),
    list(function() cl_convert("bitcoin", "EUR", amount = 0.50), "convert", list(amount = "0.5", from = "bitcoin", to = "EUR")),
    list(function() cl_sectors(), "sectors", list()),
    list(function() cl_sector("defi", start = 100, limit = 50), "sector", list(id = "defi", limit = "50", start = "100")),
    list(function() cl_exchanges(), "exchanges", list()),
    list(function() cl_exchange(5), "exchange", list(id = "5")),
    list(function() cl_global(), "global", list()),
    list(function() cl_fear_and_greed(), "fear-and-greed", list()),
    list(function() cl_movers("7d"), "movers", list(sort = "7d")),
    list(function() cl_screener(max_rsi = 30, rating = "bullish"), "screener", list(limit = "20", max_rsi = "30", rating = "bullish", start = "0"))
  )
  for (case in cases) {
    api <- mock_api(reply(body = '{"data":[]}'))
    case[[1]]()
    expect_length(api$requests, 1)
    expect_identical(path_of(api$requests[[1]]), paste0("/api/v2/", case[[2]], "/"))
    expect_identical(query_of(api$requests[[1]]), case[[3]], label = case[[2]])
  }
})

test_that("price is one row per coin with a column per currency", {
  mock_api(reply(body = '{"data":{"btc":{"id":"90","symbol":"BTC","name":"Bitcoin","nameid":"bitcoin",
    "prices":{"USD":"50000.5","EUR":"46000"},"market_cap":{"USD":"990000000000"},"percent_change_24h":"1.5"}},
    "meta":{"vs":["USD","EUR"],"not_found":["nope"]}}'))
  prices <- cl_price(c("btc", "nope"), vs = c("usd", "eur"), include = c("market_cap", "change_24h"))
  expect_identical(names(prices), c("query", "id", "symbol", "name", "nameid", "price_usd", "price_eur", "market_cap_usd", "percent_change_24h"))
  expect_equal(prices$price_usd, 50000.5)
  expect_equal(prices$market_cap_usd, 990000000000)
  expect_identical(cl_meta(prices)$not_found, "nope")
})

test_that("decimals can stay exact text", {
  mock_api(reply(body = '{"data":[{"id":"1","price_usd":"0.000000000012345678901234567"}]}'))
  withr_options <- options(coinlore.decimals = "character")
  on.exit(options(withr_options), add = TRUE)
  expect_identical(cl_ticker(1)$price_usd, "0.000000000012345678901234567")
})

test_that("time columns become POSIXct and sparklines are long", {
  mock_api(
    reply(body = '{"data":[{"time":"2026-12-07T00:00:00Z","close":"47527.1"},{"time":"2026-12-06T00:00:00Z","close":"46490.7"}]}'),
    reply(body = '{"period":"24h","interval_seconds":1800,"start_at":1796641200,"currency":"usd",
      "data":{"bitcoin":{"id":"90","prices":[1.5,null,2]}}}')
  )
  candles <- cl_ohlcv(90)
  expect_s3_class(candles$time, "POSIXct")
  expect_identical(format(candles$time[1], tz = "UTC"), "2026-12-07")
  series <- cl_sparklines("bitcoin", "24h")
  expect_identical(nrow(series), 3L)
  expect_equal(series$price, c(1.5, NA, 2))
  expect_equal(as.numeric(diff(series$time), units = "secs"), c(1800, 1800))
  expect_identical(cl_meta(series)$interval_seconds, 1800L)
})

test_that("technicals and performance are read in either shape", {
  mock_api(
    reply(body = '{"id":"90","rating":"sell","indicators":{"rsi_14":41.5,"macd":null}}'),
    reply(body = '{"data":{"id":"90","returns":{"7d":1.25,"1y":null}}}')
  )
  technicals <- cl_technicals(90)
  expect_identical(technicals$rating, "sell")
  expect_equal(technicals$indicators$rsi_14, 41.5)
  expect_null(technicals$indicators$macd)
  expect_equal(cl_performance(90)$returns[["7d"]], 1.25)
})

test_that("nested arrays become data frames and vectors", {
  mock_api(reply(body = '{"data":{"id":"5","name":"Binance","pairs":[{"base":"BTC","price":"47795.5"},{"base":"ETH","price":"1455"}],
    "tags":["a","b"]}}'))
  exchange <- cl_exchange(5)
  expect_s3_class(exchange$pairs, "data.frame")
  expect_equal(exchange$pairs$price, c(47795.5, 1455))
  expect_identical(exchange$tags, c("a", "b"))
})

test_that("numbers are sent without exponents", {
  api <- mock_api(reply(body = '{"data":[]}'))
  cl_screener(min_volume = 1e21, min_rsi = 0.0000001, max_rsi = 30.5)
  query <- query_of(api$requests[[1]])
  expect_identical(query$min_volume, "1000000000000000000000")
  expect_identical(query$min_rsi, "0.0000001")
  expect_identical(query$max_rsi, "30.5")
  expect_null(cl_plain(NaN))
})

test_that("headers and options are sent", {
  api <- mock_api(reply())
  old <- options(coinlore.user_agent = "my-bot/2", coinlore.api_key = "secret", coinlore.timeout = 3,
                 coinlore.base_url = "http://localhost:8080/")
  on.exit(options(old), add = TRUE)
  cl_global()
  request <- api$requests[[1]]
  expect_identical(request$headers[["User-Agent"]], paste0("coinlore-crypto-api-r/", utils::packageVersion("coinlore"), " my-bot/2"))
  expect_identical(request$headers[["X-API-Key"]], "secret")
  expect_identical(request$timeout, 3)
  expect_identical(request$url, "http://localhost:8080/api/v2/global/")
})

test_that("URLs are encoded and empty values left out", {
  expect_identical(cl_url("/search/", list(q = "a b&c", x = NULL, y = NA, z = "")), "https://api.coinlore.net/api/v2/search/?q=a%20b%26c")
  expect_identical(cl_url("coin/info", list(id = 90)), "https://api.coinlore.net/api/v2/coin/info/?id=90")
})

test_that("CSV and raw calls", {
  api <- mock_api(reply(body = "time,open\r\n"), reply(body = '{"data":{"id":"90","big":123456789012345678901234567890}}'))
  expect_identical(cl_get_csv("coin/ohlcv", list(coin = 90, limit = 2)), "time,open\r\n")
  expect_identical(query_of(api$requests[[1]]), list(coin = "90", format = "csv", limit = "2"))
  expect_equal(cl_get("coin/info", list(id = 90))$data$big, 1.2345678901234568e29)
})

test_that("errors have classes, status and code", {
  cases <- list(
    list(400, "invalid_parameter", "coinlore_invalid_parameter"),
    list(404, "coin_not_found", "coinlore_not_found"),
    list(404, "forecast_not_available", "coinlore_not_found"),
    list(405, "method_not_allowed", "coinlore_api_error"),
    list(500, "internal_error", "coinlore_server_error")
  )
  for (case in cases) {
    mock_api(error_reply(case[[1]], case[[2]]))
    error <- tryCatch(cl_coin_info(1), coinlore_error = function(e) e)
    expect_s3_class(error, c(case[[3]], "coinlore_api_error", "coinlore_error"))
    expect_identical(error$status, case[[1]])
    expect_identical(error$code, case[[2]])
    expect_identical(conditionMessage(error), paste0(case[[1]], " ", case[[2]], ": Nope."))
  }
})

test_that("a non-JSON error body still gives the status", {
  mock_api(reply(502, "<html>Bad Gateway</html>"))
  error <- tryCatch(cl_global(), coinlore_server_error = function(e) e)
  expect_null(error$code)
  expect_identical(conditionMessage(error), "502: HTTP 502")
})

test_that("invalid JSON on success is an error", {
  mock_api(reply(body = "not json"))
  expect_error(cl_global(), "invalid JSON for global", class = "coinlore_error")
})

test_that("temporary failures are retried", {
  api <- mock_api(error_reply(503, "data_unavailable"), reply(502, ""), reply(body = '{"data":{"coins_count":5}}'))
  expect_identical(cl_global()$coins_count, 5L)
  expect_length(api$requests, 3)
  expect_length(api$sleeps, 2)
})

test_that("retries give up after max_retries", {
  api <- mock_api(error_reply(503, "data_unavailable"))
  expect_error(cl_global(), class = "coinlore_data_unavailable")
  expect_length(api$requests, 3)
  old <- options(coinlore.max_retries = 0)
  on.exit(options(old), add = TRUE)
  api <- mock_api(error_reply(429, "rate_limited"))
  expect_error(cl_global(), class = "coinlore_rate_limit")
  expect_length(api$requests, 1)
})

test_that("Retry-After is followed and capped, otherwise backoff with jitter", {
  api <- mock_api(reply(429, "{}", list(`retry-after` = "120")), reply())
  cl_global()
  expect_identical(api$sleeps, 30)
  expect_identical(cl_retry_delay(0, "3", 0.5), 3)
  for (attempt in 0:7) {
    base <- min(8, 0.5 * 2^attempt)
    delay <- cl_retry_delay(attempt, "Wed, 21 Oct 2026 07:28:00 GMT", 0.5)
    expect_true(delay >= base / 2 && delay <= base)
  }
})

test_that("client errors are not retried", {
  api <- mock_api(error_reply(404, "coin_not_found"))
  expect_error(cl_ticker(999999), class = "coinlore_not_found")
  expect_length(api$requests, 1)
})

test_that("network errors are retried, certificate errors are not", {
  api <- mock_api(function() stop("Could not resolve host"), reply())
  cl_global()
  expect_length(api$requests, 2)

  api <- mock_api(function() stop("SSL certificate problem: unable to get local issuer certificate"))
  error <- tryCatch(cl_global(), coinlore_connection_error = function(e) e)
  expect_false(error$timeout)
  expect_length(api$requests, 1)

  api <- mock_api(function() stop("Timeout was reached: Operation timed out after 100 milliseconds"))
  error <- tryCatch(cl_global(), coinlore_connection_error = function(e) e)
  expect_true(error$timeout)
  expect_match(conditionMessage(error), "no response within 10 s")
  expect_length(api$requests, 3)
})

test_that("a closed port gives a connection error", {
  skip_on_cran()
  old <- options(coinlore.base_url = "http://127.0.0.1:9", coinlore.max_retries = 0, coinlore.timeout = 5)
  on.exit(options(old), add = TRUE)
  expect_error(cl_global(), class = "coinlore_connection_error")
})

test_that("all = TRUE follows next_start", {
  api <- mock_api(
    reply(body = '{"data":[{"id":"1"},{"id":"2"}],"meta":{"next_start":2}}'),
    reply(body = '{"data":[{"id":"3","price":"5"}],"meta":{"next_start":null}}')
  )
  quotes <- cl_tickers(limit = 2, all = TRUE)
  expect_identical(quotes$id, c("1", "2", "3"))
  expect_equal(quotes$price, c(NA, NA, 5))
  expect_identical(query_of(api$requests[[2]]), list(limit = "2", start = "2"))
})

test_that("paging stops when next_start does not advance, and on errors", {
  api <- mock_api(reply(body = '{"data":[{"id":"1","rsi_14":25.5}],"meta":{"next_start":0}}'))
  rows <- cl_screener(max_rsi = 30, all = TRUE)
  expect_equal(rows$rsi_14, 25.5)
  expect_length(api$requests, 1)
  expect_identical(query_of(api$requests[[1]])$limit, "100")

  mock_api(reply(body = '{"data":[{"id":"1"}],"meta":{"next_start":1}}'), error_reply(404, "sector_not_found"))
  expect_error(cl_sector("defi", all = TRUE), class = "coinlore_not_found")
})

test_that("empty lists are empty data frames", {
  mock_api(reply(body = '{"data":[]}'), reply(body = '{"data":{"winners":[],"losers":[]}}'))
  expect_identical(nrow(cl_markets(1)), 0L)
  expect_s3_class(cl_movers()$losers, "data.frame")
})

test_that("the version is the same in DESCRIPTION and NEWS.md", {
  news <- system.file("NEWS.md", package = "coinlore")
  skip_if(!nzchar(news), "NEWS.md is not installed")
  first <- grep("^# coinlore ", readLines(news), value = TRUE)[1]
  expect_identical(sub("^# coinlore ", "", first), as.character(utils::packageVersion("coinlore")))
})
