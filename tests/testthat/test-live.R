# Calls the real API. Run with: COINLORE_LIVE=1 Rscript -e 'devtools::test()'
skip_live <- function() {
  skip_on_cran()
  skip_if(Sys.getenv("COINLORE_LIVE") != "1", "Set COINLORE_LIVE=1 to call the real API.")
}

test_that("live: quotes", {
  skip_live()
  quote <- cl_ticker(90)
  expect_identical(quote$symbol, "BTC")
  expect_gt(quote$price_usd, 0)
  page <- cl_tickers(limit = 2)
  expect_identical(nrow(page), 2L)
  expect_identical(cl_meta(page)$next_start, 2L)
  prices <- cl_price("btc", vs = c("usd", "eur"), include = "market_cap")
  expect_gt(prices$price_eur, 0)
  expect_gt(prices$market_cap_usd, 0)
})

test_that("live: every route", {
  skip_live()
  expect_gt(nrow(cl_search("bitcoin", include_market = TRUE)), 0)
  expect_gt(nrow(cl_assets()), 1000)
  expect_identical(cl_coin_info(90)$symbol, "BTC")
  expect_s3_class(cl_ohlcv(90, limit = 2)$time, "POSIXct")
  expect_identical(nrow(cl_history(90, limit = 2)), 2L)
  expect_gt(nrow(cl_sparklines("bitcoin", "24h")), 10)
  expect_gt(nrow(cl_markets(90)), 0)
  expect_type(cl_technicals(90)$rating, "character")
  expect_gt(cl_forecast(90)$short_term$tomorrow, 0)
  expect_type(cl_liquidity(90)$liquidity$rating, "character")
  expect_true(length(cl_performance(90)$returns) > 0)
  expect_type(cl_social_stats(90), "list")
  expect_s3_class(cl_compare(c(90, 80), days = 30)$coins, "data.frame")
  expect_true("EUR" %in% cl_currencies()$code)
  expect_gt(cl_convert("bitcoin", "EUR", amount = 0.5)$converted_amount, 0)
  expect_gt(cl_global()$coins_count, 0)
  expect_true(cl_fear_and_greed()$value >= 0)
  expect_gt(nrow(cl_movers()$winners), 0)
  expect_gt(nrow(cl_screener(min_market_cap = 1e9, limit = 5)), 0)
})

test_that("live: sectors, exchanges and CSV", {
  skip_live()
  sector <- cl_sectors()$id[1]
  expect_false(is.null(cl_meta(cl_sector(sector, limit = 2))$sector))
  exchange <- cl_exchanges()$id[1]
  expect_type(cl_exchange(exchange), "list")
  csv <- read.csv(text = cl_get_csv("coin/ohlcv", list(coin = 90, limit = 2)))
  expect_identical(nrow(csv), 2L)
})

test_that("live: errors", {
  skip_live()
  expect_error(cl_coin_info(999999999), class = "coinlore_not_found")
  expect_error(cl_ticker("abc"), class = "coinlore_invalid_parameter")
})
