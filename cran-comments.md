## Submission

This is a new submission.

## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new submission.

## Internet use

The package is a client for the public CoinLore cryptocurrency API
(https://api.coinlore.net). Examples are wrapped in \donttest{} because they call
the API. Tests that call the API are skipped on CRAN; the other tests replace the
HTTP call with a local mock and need no internet access.
