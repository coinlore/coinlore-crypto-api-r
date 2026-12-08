# Free Crypto API for R – CoinLore SDK

[![CRAN status](https://www.r-pkg.org/badges/version/coinlore)](https://cran.r-project.org/package=coinlore)
[![R-CMD-check](https://github.com/coinlore/coinlore-crypto-api-r/actions/workflows/R-CMD-check.yml/badge.svg)](https://github.com/coinlore/coinlore-crypto-api-r/actions/workflows/R-CMD-check.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/coinlore/coinlore-crypto-api-r/blob/main/LICENSE.md)
[![API v2](https://img.shields.io/badge/API-v2-orange.svg)](https://www.coinlore.com/cryptocurrency-data-api)
[![API key: not required](https://img.shields.io/badge/API%20key-not%20required-brightgreen.svg)](https://www.coinlore.com/cryptocurrency-data-api)

**Free Crypto API for R. 15,000+ cryptocurrencies. 26 endpoints. No API key or registration required for public API access.**

The official R package for the free [CoinLore Cryptocurrency API](https://www.coinlore.com/cryptocurrency-data-api) (v2). Access live cryptocurrency prices, historical market data, market capitalization, trading volume and advanced crypto analytics for 15,000+ cryptocurrencies, as data frames ready for analysis and plotting.

[API documentation](https://www.coinlore.com/cryptocurrency-data-api) · [MCP server for AI assistants](https://www.coinlore.com/crypto-mcp-server) · [CoinLore website](https://www.coinlore.com) · [Changelog](https://github.com/coinlore/coinlore-crypto-api-r/blob/main/NEWS.md) · [Report an issue](https://github.com/coinlore/coinlore-crypto-api-r/issues)

## Installation

```r
install.packages("coinlore")
```

Requires R 4.1 or later. Tested on R 4.1 and the current release, on Linux, macOS and Windows.

## Quick start

```r
library(coinlore)

# Get Bitcoin and Ethereum prices
cl_price(c("bitcoin", "ethereum"))
#>      query id symbol     name   nameid price_usd
#> 1  bitcoin 90    BTC  Bitcoin  bitcoin 47769.660
#> 2 ethereum 80    ETH Ethereum ethereum  1456.429

# Get historical Bitcoin prices: the last 30 daily candles
candles <- cl_ohlcv(90, limit = 30)
plot(candles$time, candles$close, type = "l")

# Get technical analysis
cl_technicals(90)$rating
#> [1] "sell"
```

No API key or configuration required.

Lists of records, such as quotes, candles or markets, come back as data frames; single records as lists. Each result carries the API's metadata (sync times, pagination and sources), read with `cl_meta()`. Coins can be named by slug or symbol in `cl_price()`, `cl_search()`, `cl_compare()` and `cl_convert()`. Other functions take CoinLore's coin ID (Bitcoin is `90`, Ethereum `80`), which `cl_price()` and `cl_search()` return.

Prices, market caps, volumes, supplies and percentage changes arrive from the API as decimal strings and are converted to numbers. `time` columns are `POSIXct` in UTC, ready for plotting.

## Features

- **Live cryptocurrency prices**: Bitcoin, Ethereum, Solana and thousands of altcoins, in USD, BTC and 10+ fiat currencies.
- **Historical market data**: daily OHLCV candles, price history and sparklines.
- **Technical analysis**: RSI, indicators and daily technical ratings.
- **Price predictions**: short-term and long-term model-based forecasts.
- **Exchange data**: trading pairs, volumes, liquidity ratings and market information.
- **Crypto market analytics**: market dominance, the Fear & Greed Index, sectors, performance comparisons and cryptocurrency screening.
- **Data frames**: results ready for dplyr, ggplot2 and base R, with numeric prices and `POSIXct` times.
- **Lightweight**: only two dependencies, `curl` and `jsonlite`.
- **Decimal precision**: `options(coinlore.decimals = "character")` keeps prices as the API's exact text.
- **Reliable requests**: automatic retries, error classes you can catch, and `all = TRUE` to fetch every page.

## Endpoint coverage

| Category | Features |
| --- | --- |
| Cryptocurrency prices | Live quotes, market caps, trading volumes, prices in 10+ fiat currencies, conversion |
| Historical data | Daily OHLCV candles, intraday prices for the last 24 hours, sparklines |
| Technical analysis | RSI, MACD, moving averages and daily technical ratings |
| Price predictions | Short-term and long-term forecasts |
| Market analytics | Fear & Greed Index, market dominance, top gainers and losers |
| Research tools | Screener, coin comparisons, performance and volatility |
| Exchange data | Trading pairs, liquidity ratings, exchange information |
| Asset discovery | Search by name, symbol or contract address, sectors, asset directory |

## Use cases

- Cryptocurrency research, statistics and econometrics
- Shiny dashboards and R Markdown or Quarto reports
- Backtesting and quantitative analysis
- Teaching data analysis with real market data
- Cryptocurrency price alerts and market monitoring
- Portfolio tracking and valuation
- AI agents and cryptocurrency research applications
- Cryptocurrency screeners and market research tools

## AI assistants (MCP)

Working with an AI assistant or agent instead of code? The free [CoinLore MCP server](https://www.coinlore.com/crypto-mcp-server) connects Claude, Cursor, VS Code and other Model Context Protocol clients to the same market data, with 27 read-only tools and no API key. Add this server URL to your client:

```
https://mcp.coinlore.com/mcp
```

See the [MCP server documentation](https://www.coinlore.com/crypto-mcp-server) for setup in each client.

## Examples

```r
# Prices by slug, symbol or ID, in several currencies
cl_price(c("bitcoin", "eth", 90), vs = c("usd", "eur"), include = "change_24h")

# Full quotes: price, market cap, volume, supply and 1h/24h/7d changes
cl_ticker(c(90, 80))

# Find a coin by name or token contract address
cl_search("solana")
cl_search("0xdac17f958d2ee523a2206206994597c13d831ec7")

# Every coin's quote, 100 per request
all_coins <- cl_tickers(all = TRUE)

# Daily candles, newest first, and the last 24 hours of prices
cl_ohlcv(90, limit = 30)
cl_history(90, interval = "30m")

# Price series for several coins, in long format for ggplot2
series <- cl_sparklines(c("bitcoin", "ethereum"), period = "30d")

# Coin details, markets, technicals, forecast and liquidity
cl_coin_info(90)
cl_markets(90)
cl_technicals(90)   # daily rating: strong_buy ... strong_sell
cl_forecast(90)     # model projections, not guaranteed prices
cl_liquidity(90)    # rating and data quality

# Compare coins and convert amounts
cl_compare(c(90, "ethereum"), days = 90)
cl_convert("bitcoin", "EUR", amount = 0.25)

# Market overview
cl_global()
cl_fear_and_greed()
cl_movers("24h")

# Oversold large caps with a bullish rating
cl_screener(max_rsi = 30, min_market_cap = 1e9, rating = "bullish", all = TRUE)
```

With ggplot2:

```r
library(ggplot2)
ggplot(cl_sparklines(c("bitcoin", "ethereum"), "7d"), aes(time, price)) +
  geom_line() +
  facet_wrap(~query, scales = "free_y")
```

## Functions

| Function | Route |
| --- | --- |
| `cl_price(ids, vs, include)` | `/api/v2/price/` |
| `cl_search(query, include_market)` | `/api/v2/search/` |
| `cl_assets()` | `/api/v2/assets/` |
| `cl_ticker(ids, currency, currencies)` | `/api/v2/ticker/` |
| `cl_tickers(start, limit, currency, currencies, all)` | `/api/v2/tickers/` |
| `cl_coin_info(coin_id)` | `/api/v2/coin/info/` |
| `cl_ohlcv(coin_id, limit)` | `/api/v2/coin/ohlcv/` |
| `cl_history(coin_id, interval, limit)` | `/api/v2/coin/history/` |
| `cl_sparklines(ids, period)` | `/api/v2/sparklines/` |
| `cl_markets(coin_id)` | `/api/v2/coin/markets/` |
| `cl_technicals(coin_id)` | `/api/v2/coin/technicals/` |
| `cl_forecast(coin_id)` | `/api/v2/coin/forecast/` |
| `cl_liquidity(coin_id)` | `/api/v2/coin/liquidity/` |
| `cl_performance(coin_id)` | `/api/v2/performance/` |
| `cl_social_stats(coin_id)` | `/api/v2/coin/social_stats/` |
| `cl_compare(ids, days)` | `/api/v2/compare/` |
| `cl_currencies()` | `/api/v2/currencies/` |
| `cl_convert(from, to, amount)` | `/api/v2/convert/` |
| `cl_sectors()` | `/api/v2/sectors/` |
| `cl_sector(sector_id, start, limit, all)` | `/api/v2/sector/` |
| `cl_exchanges()` | `/api/v2/exchanges/` |
| `cl_exchange(exchange_id)` | `/api/v2/exchange/` |
| `cl_global()` | `/api/v2/global/` |
| `cl_fear_and_greed()` | `/api/v2/fear-and-greed/` |
| `cl_movers(sort)` | `/api/v2/movers/` |
| `cl_screener(...)` | `/api/v2/screener/` |

`cl_get(path, params)` calls any v2 route, including ones added after this release. `cl_get_csv(path, params)` returns CSV text from routes that support it (`price`, `tickers`, `coin/ohlcv`, `coin/history`):

```r
cl_get("coin/info", list(id = 90))
read.csv(text = cl_get_csv("coin/ohlcv", list(coin = 90, limit = 365)))
```

## Errors

Failures signal conditions you can catch by class:

```r
tryCatch(
  cl_forecast(12345),
  coinlore_not_found = function(e) message("No forecast: ", e$code),   # coin_not_found or forecast_not_available
  coinlore_error = function(e) message("Request failed: ", conditionMessage(e))
)
```

| Class | When |
| --- | --- |
| `coinlore_invalid_parameter` | HTTP 400, a missing or invalid parameter |
| `coinlore_not_found` | HTTP 404: unknown coin, exchange or sector, or no data such as `technicals_not_available` |
| `coinlore_rate_limit` | HTTP 429 |
| `coinlore_data_unavailable` | HTTP 503, data temporarily unavailable |
| `coinlore_server_error` | HTTP 5xx |
| `coinlore_api_error` | Any of the above; has `status`, `code` and `body` |
| `coinlore_connection_error` | The API could not be reached or did not answer in time; `timeout` tells which |
| `coinlore_error` | Every error from this package |

Network errors and HTTP 429, 502, 503 and 504 responses are retried twice with backoff, following `Retry-After` when sent. Other errors are signalled at once.

## Data freshness and fair use

Prices are refreshed every few minutes, not tick by tick, and responses can be cached briefly on the way to you. Quote results include `cl_meta(x)$synced_at`, the time of the price snapshot they come from. Daily data such as OHLCV candles, technical ratings and forecasts update once a day.

The public API has no monthly request quotas. Fair-use and rate limits may apply: keep to around one request per second, cache results you reuse, and avoid polling the same route more often than the data changes. Requests that hit a rate limit signal `coinlore_rate_limit` after the automatic retries.

## Options

Settings are R options, so you can set them in your `.Rprofile` or for a block of code:

```r
options(
  coinlore.base_url = "https://api.coinlore.net",   # the default
  coinlore.timeout = 10,                            # seconds per attempt
  coinlore.max_retries = 2,                         # 0 disables retries
  coinlore.user_agent = "my-app/1.0",
  coinlore.decimals = "numeric"                     # or "character" for exact text
)
```

Requests go to the official API host, `https://api.coinlore.net`. Change `coinlore.base_url` only to route requests through your own proxy or mirror. See `?coinlore` for every option.

## Development

```bash
Rscript -e 'devtools::test()'                       # unit tests
COINLORE_LIVE=1 Rscript -e 'devtools::test()'       # also calls the real API
R CMD build . && R CMD check --as-cran coinlore_*.tar.gz
```

## License

MIT
