# Settings, HTTP requests, retries and errors.

cl_default_base_url <- "https://api.coinlore.net"

cl_opt <- function(name, default) {
  value <- getOption(paste0("coinlore.", name))
  if (is.null(value)) default else value
}

cl_version <- function() as.character(utils::packageVersion("coinlore"))

cl_user_agent <- function() {
  agent <- paste0("coinlore-crypto-api-r/", cl_version())
  extra <- cl_opt("user_agent", "")
  if (nzchar(extra)) paste(agent, extra) else agent
}

# A plain number: the API does not accept exponents such as 1e-07.
cl_plain <- function(x) {
  if (is.null(x)) {
    return(NULL)
  }
  if (is.numeric(x)) {
    x <- x[is.finite(x)]
    if (length(x) == 0) {
      return(NULL)
    }
    out <- vapply(x, function(v) {
      if (v == round(v) && abs(v) < 1e15) {
        return(format(v, scientific = FALSE, trim = TRUE, nsmall = 0))
      }
      text <- formatC(v, format = "f", digits = 15)
      text <- sub("0+$", "", text)
      sub("\\.$", "", text)
    }, character(1))
    return(unname(out))
  }
  as.character(x)
}

# Query value: vectors are joined with commas; NULL, NA and "" are left out.
cl_value <- function(x) {
  if (is.logical(x) && length(x) == 1 && !is.na(x)) {
    return(if (x) "true" else "false")
  }
  x <- cl_plain(x)
  x <- x[!is.na(x) & nzchar(x)]
  if (length(x) == 0) NULL else paste(x, collapse = ",")
}

# Percent-encodes a query component, keeping commas readable as list separators.
cl_encode <- function(x) {
  gsub("%2C", ",", utils::URLencode(enc2utf8(x), reserved = TRUE), fixed = TRUE)
}

#' Build the URL of an API route
#'
#' @param path A route relative to `/api/v2/`, such as `"coin/info"`.
#' @param params A named list of query parameters. `NULL` values are left out
#'   and vectors are joined with commas.
#' @return The full URL, as a string.
#' @export
#' @examples
#' cl_url("coin/info", list(id = 90))
cl_url <- function(path, params = list()) {
  base <- sub("/+$", "", cl_opt("base_url", cl_default_base_url))
  url <- paste0(base, "/api/v2/", gsub("^/+|/+$", "", path), "/")
  query <- character()
  for (name in names(params)) {
    value <- cl_value(params[[name]])
    if (!is.null(value)) {
      query <- c(query, paste0(cl_encode(name), "=", cl_encode(value)))
    }
  }
  if (length(query) > 0) {
    url <- paste0(url, "?", paste(query, collapse = "&"))
  }
  url
}

# The HTTP call, replaced in tests.
.cl_fetch <- function(url, headers, timeout) {
  handle <- curl::new_handle()
  curl::handle_setheaders(handle, .list = headers)
  curl::handle_setopt(
    handle,
    timeout_ms = round(timeout * 1000),
    connecttimeout_ms = round(timeout * 1000),
    followlocation = TRUE,
    accept_encoding = ""
  )
  response <- curl::curl_fetch_memory(url, handle = handle)
  body <- rawToChar(response$content)
  Encoding(body) <- "UTF-8"
  list(
    status = response$status_code,
    headers = curl::parse_headers_list(response$headers),
    body = body
  )
}

# Waiting between retries, replaced in tests.
.cl_sleep <- function(seconds) Sys.sleep(seconds)

cl_retry_delay <- function(attempt, retry_after, backoff) {
  if (!is.null(retry_after)) {
    seconds <- suppressWarnings(as.numeric(trimws(retry_after)))
    if (length(seconds) == 1 && is.finite(seconds)) {
      return(min(30, max(0, seconds)))
    }
    # An HTTP date or junk: fall back to backoff.
  }
  base <- min(8, backoff * 2^min(attempt, 16))
  base * (0.5 + stats::runif(1) / 2)
}

cl_is_timeout <- function(error) {
  inherits(error, "curl_error_operation_timedout") ||
    grepl("timeout was reached|timed out", conditionMessage(error), ignore.case = TRUE)
}

cl_is_certificate_error <- function(error) {
  any(grepl("peer_failed_verification|ssl_cacert|ssl_certproblem", class(error))) ||
    grepl("certificate", conditionMessage(error), ignore.case = TRUE)
}

cl_condition <- function(classes, message, ...) {
  structure(
    class = c(classes, "coinlore_error", "error", "condition"),
    list(message = message, call = NULL, ...)
  )
}

cl_api_error <- function(status, body) {
  code <- NULL
  message <- paste("HTTP", status)
  parsed <- tryCatch(jsonlite::fromJSON(body, simplifyVector = FALSE), error = function(e) NULL)
  error <- if (is.list(parsed)) parsed[["error"]] else NULL
  if (is.list(error)) {
    if (is.character(error$code) && length(error$code) == 1) code <- error$code
    if (is.character(error$message) && length(error$message) == 1) message <- error$message
  }
  classes <- if (status == 400) {
    "coinlore_invalid_parameter"
  } else if (status == 404) {
    "coinlore_not_found"
  } else if (status == 429) {
    "coinlore_rate_limit"
  } else if (status == 503) {
    c("coinlore_data_unavailable", "coinlore_server_error")
  } else if (status >= 500) {
    "coinlore_server_error"
  } else {
    character()
  }
  text <- if (is.null(code)) paste0(status, ": ", message) else paste0(status, " ", code, ": ", message)
  cl_condition(c(classes, "coinlore_api_error"), text, status = status, code = code, body = body)
}

# Fetches a route and returns its body text, retrying temporary failures.
cl_request <- function(path, params = list()) {
  url <- cl_url(path, params)
  timeout <- cl_opt("timeout", 10)
  max_retries <- max(0, as.integer(cl_opt("max_retries", 2)))
  backoff <- cl_opt("retry_backoff", 0.5)
  headers <- list(Accept = "application/json, text/csv", `User-Agent` = cl_user_agent())
  api_key <- cl_opt("api_key", "")
  if (nzchar(api_key)) headers[["X-API-Key"]] <- api_key

  attempt <- 0
  repeat {
    response <- tryCatch(.cl_fetch(url, headers, timeout), error = function(e) e)
    if (inherits(response, "error")) {
      timed_out <- cl_is_timeout(response)
      if (attempt < max_retries && !cl_is_certificate_error(response)) {
        .cl_sleep(cl_retry_delay(attempt, NULL, backoff))
        attempt <- attempt + 1
        next
      }
      reason <- if (timed_out) paste("no response within", timeout, "s") else conditionMessage(response)
      stop(cl_condition(
        "coinlore_connection_error",
        paste0("Could not reach ", url, ": ", reason),
        timeout = timed_out,
        parent = response
      ))
    }
    status <- response$status
    if (status >= 200 && status < 300) {
      return(response$body)
    }
    if (status %in% c(429, 502, 503, 504) && attempt < max_retries) {
      retry_after <- response$headers[["retry-after"]]
      .cl_sleep(cl_retry_delay(attempt, retry_after, backoff))
      attempt <- attempt + 1
      next
    }
    stop(cl_api_error(status, response$body))
  }
}
