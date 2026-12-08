# Turning parsed JSON into numbers, data frames and times.

# Fields the API sends as decimal strings.
cl_decimal_fields <- c(
  "price_usd", "price_btc", "percent_change_1h", "percent_change_24h", "percent_change_7d",
  "market_cap_usd", "volume_24h_usd", "circulating_supply", "total_supply", "max_supply",
  "price", "market_cap", "volume_24h", "rate_per_usd", "ath", "ath_usd", "first_price",
  "open", "high", "low", "close", "volume", "volume_usd", "amount", "converted_amount", "rate",
  "total_mcap", "total_volume", "btc_d", "eth_d", "mcap_change", "volume_change",
  "avg_change_percent", "volume_ath", "mcap_ath", "volume_change_24h", "tomorrow", "7d"
)

# Objects whose values are decimal strings keyed by currency code or year.
cl_decimal_maps <- c("prices", "market_cap", "volume_24h", "long_term")

cl_as_number <- function(x) suppressWarnings(as.numeric(x))

# Converts decimal strings to numbers, unless options(coinlore.decimals = "character").
cl_numify <- function(x) {
  if (!identical(cl_opt("decimals", "numeric"), "numeric") || !is.list(x)) {
    return(x)
  }
  walk <- function(node) {
    if (!is.list(node)) {
      return(node)
    }
    keys <- names(node)
    for (i in seq_along(node)) {
      key <- if (is.null(keys)) "" else keys[[i]]
      child <- node[[i]]
      if (is.null(child)) next
      if (key %in% cl_decimal_maps && is.list(child) && !is.null(names(child)) &&
          all(vapply(child, function(v) is.null(v) || (is.atomic(v) && length(v) == 1), logical(1)))) {
        node[[i]] <- lapply(child, function(v) if (is.character(v)) cl_as_number(v) else v)
      } else if (key %in% cl_decimal_fields && is.character(child) && length(child) == 1) {
        node[[i]] <- cl_as_number(child)
      } else if (is.list(child)) {
        node[i] <- list(walk(child))
      }
    }
    node
  }
  walk(x)
}

cl_is_scalar <- function(v) is.null(v) || (is.atomic(v) && length(v) == 1)
cl_is_record <- function(v) is.list(v) && !is.null(names(v))

# Turns JSON arrays into vectors and data frames, recursively. Objects stay lists.
cl_simplify <- function(x) {
  if (!is.list(x)) {
    return(x)
  }
  if (is.null(names(x))) {
    if (length(x) == 0) {
      return(x)
    }
    if (all(vapply(x, cl_is_scalar, logical(1)))) {
      x[vapply(x, is.null, logical(1))] <- list(NA)
      return(unlist(x, use.names = FALSE))
    }
    if (all(vapply(x, cl_is_record, logical(1)))) {
      return(cl_rows(x))
    }
    return(lapply(x, cl_simplify))
  }
  x[] <- lapply(x, cl_simplify)
  x
}

cl_parse_time <- function(x) {
  if (!is.character(x)) {
    return(x)
  }
  parsed <- as.POSIXct(x, format = "%Y-%m-%dT%H:%M:%OSZ", tz = "UTC")
  if (any(is.na(parsed) & !is.na(x))) x else parsed
}

# Turns a list of records into a data frame. Nested values become list-columns.
cl_rows <- function(records) {
  if (length(records) == 0) {
    return(data.frame())
  }
  columns <- unique(unlist(lapply(records, names), use.names = FALSE))
  frame <- data.frame(row.names = seq_along(records))
  for (column in columns) {
    values <- lapply(records, function(record) record[[column]])
    if (all(vapply(values, cl_is_scalar, logical(1)))) {
      values[vapply(values, is.null, logical(1))] <- list(NA)
      vector <- unlist(values, use.names = FALSE)
      if (column == "time") vector <- cl_parse_time(vector)
      frame[[column]] <- vector
    } else {
      frame[[column]] <- I(lapply(values, cl_simplify))
    }
  }
  rownames(frame) <- NULL
  frame
}

cl_with_meta <- function(x, meta) {
  if (is.null(x)) x <- list()
  attr(x, "meta") <- cl_simplify(meta)
  x
}

#' Metadata of a result
#'
#' Every function attaches the API's `meta` object to its result, such as
#' `synced_at`, the time of the price snapshot, and pagination fields.
#'
#' @param x A result of a `cl_*()` function.
#' @return A list, or `NULL` when the route has no metadata.
#' @export
#' @examples
#' \donttest{
#' quotes <- cl_ticker(90)
#' cl_meta(quotes)$synced_at
#' }
cl_meta <- function(x) attr(x, "meta")
