# coinlore 1.0.0

* First release, for the CoinLore API v2.
* Functions for every v2 route, including forecasts, liquidity, technicals, screener, compare, sectors and fear and greed.
* Lists of records are returned as data frames, with prices as numbers (or exact text with `options(coinlore.decimals = "character")`) and `time` columns as `POSIXct`.
* Error conditions per API error code, retries for temporary failures, and `all = TRUE` to fetch every page of paginated routes.
