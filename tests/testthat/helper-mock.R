reply <- function(status = 200, body = '{"data":{}}', headers = list()) {
  list(status = status, headers = headers, body = body)
}

error_reply <- function(status, code) {
  reply(status, sprintf('{"error":{"code":"%s","message":"Nope."}}', code))
}

# Replaces the HTTP call with a queue of replies (or functions that return or throw),
# and records each request. The last reply repeats once the queue is used up.
mock_api <- function(..., env = parent.frame()) {
  replies <- list(...)
  state <- new.env()
  state$requests <- list()
  state$sleeps <- numeric()
  testthat::local_mocked_bindings(
    .cl_fetch = function(url, headers, timeout) {
      state$requests[[length(state$requests) + 1]] <- list(url = url, headers = headers, timeout = timeout)
      index <- min(length(state$requests), length(replies))
      next_reply <- replies[[index]]
      if (is.function(next_reply)) next_reply() else next_reply
    },
    .cl_sleep = function(seconds) state$sleeps <- c(state$sleeps, seconds),
    .env = env
  )
  state
}

query_of <- function(request) {
  parts <- strsplit(sub("^[^?]*\\??", "", request$url), "&", fixed = TRUE)[[1]]
  parts <- parts[nzchar(parts)]
  if (length(parts) == 0) {
    return(list())
  }
  values <- vapply(parts, function(p) utils::URLdecode(sub("^[^=]*=", "", p)), character(1), USE.NAMES = FALSE)
  names(values) <- sub("=.*$", "", parts)
  as.list(values[order(names(values))])
}

path_of <- function(request) sub("^https?://[^/]+", "", sub("\\?.*$", "", request$url))
