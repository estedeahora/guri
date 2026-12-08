test_that("continuous-publication deriva date desde history epub, conserva date existente y aborta si falta", {
  skip_on_cran()
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  skip_if_not(nzchar(pandoc_dir), "Indicar GURI_TEST_PANDOC para probar continuous-publication.lua.")

  bin <- file.path(pandoc_dir, if (.Platform$OS.type == "windows") "pandoc.exe" else "pandoc")
  filter <- pkg_file("filters", "continuous-publication.lua", mustWork = TRUE)

  run_filter <- function(yaml_lines) {
    input <- c("---", yaml_lines, "---", "", "Body.")
    output <- suppressWarnings(system2(
      bin,
      c("-f", "markdown", "-t", "markdown", "-s", "--lua-filter", shQuote(filter)),
      input = input, stdout = TRUE, stderr = TRUE
    ))
    list(output = output, status = attr(output, "status"))
  }

  # 1. Existing date in _issue.yaml is preserved
  with_date <- run_filter(c(
    "date:",
    "  type: pub",
    "  month: 6",
    "  year: 2026"
  ))
  expect_null(with_date$status)
  expect_true(any(grepl("year: 2026", with_date$output, fixed = TRUE)))
  expect_true(any(grepl("month: 6", with_date$output, fixed = TRUE)))

  # 2. Missing date derives year/month/day from history type: epub
  from_epub <- run_filter(c(
    "history:",
    "- type: received",
    "  day: 10",
    "  month: 1",
    "  year: 2026",
    "- type: epub",
    "  day: 15",
    "  month: 4",
    "  year: 2026"
  ))
  expect_null(from_epub$status)
  expect_true(any(grepl("date:", from_epub$output, fixed = TRUE)))
  expect_true(any(grepl("year: 2026", from_epub$output, fixed = TRUE)))
  expect_true(any(grepl("month: 4", from_epub$output, fixed = TRUE)))
  expect_true(any(grepl("day: 15", from_epub$output, fixed = TRUE)))

  # 3. Date block without year also falls back to history type: epub
  empty_date <- run_filter(c(
    "date:",
    "  type: pub",
    "history:",
    "- type: epub",
    "  day: 20",
    "  month: 8",
    "  year: 2026"
  ))
  expect_null(empty_date$status)
  expect_true(any(grepl("year: 2026", empty_date$output, fixed = TRUE)))
  expect_true(any(grepl("month: 8", empty_date$output, fixed = TRUE)))
  expect_true(any(grepl("day: 20", empty_date$output, fixed = TRUE)))

  # 4. Missing both date and epub aborts with clear error
  missing_both <- run_filter(c(
    "history:",
    "- type: received",
    "  day: 10",
    "  month: 1",
    "  year: 2026"
  ))
  expect_gt(missing_both$status, 0L)
  expect_true(any(grepl('You must provide a "date" field', missing_both$output, fixed = TRUE)))
})
