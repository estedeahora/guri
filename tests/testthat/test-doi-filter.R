test_that("el filtro DOI conserva, normaliza o rechaza según el valor", {
  skip_on_cran()
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  skip_if_not(nzchar(pandoc_dir), "Indicar GURI_TEST_PANDOC para probar el filtro DOI.")

  bin <- file.path(pandoc_dir, if (.Platform$OS.type == "windows") "pandoc.exe" else "pandoc")
  filter <- pkg_file("filters", "valid-doi.lua", mustWork = TRUE)

  run_filter <- function(doi) {
    input <- c("---", "references:", "- id: qa-doi", paste0("  DOI: ", doi), "---")
    output <- suppressWarnings(system2(bin, c("-f", "markdown", "-t", "markdown", "-s",
                                             "--lua-filter", shQuote(filter)),
                                       input = input, stdout = TRUE, stderr = TRUE))
    list(output = output, status = attr(output, "status"))
  }

  valid <- run_filter("10.1234/qa")
  expect_null(valid$status)
  expect_true(any(grepl("DOI: 10.1234/qa", valid$output, fixed = TRUE)))
  expect_false(any(grepl("Normalized DOI", valid$output, fixed = TRUE)))

  for (prefix in c("https://doi.org/", "http://www.doi.org/", "doi.org/", "www.doi.org/")) {
    normalized <- run_filter(paste0(prefix, "10.1234/qa"))
    expect_null(normalized$status)
    expect_true(any(grepl("DOI: 10.1234/qa", normalized$output, fixed = TRUE)))
    expect_true(any(grepl("Normalized DOI", normalized$output, fixed = TRUE)))
  }

  invalid <- run_filter("https://example.org/10.1234/qa")
  expect_gt(invalid$status, 0L)
  expect_true(any(grepl("Invalid DOI: https://example.org/10.1234/qa", invalid$output, fixed = TRUE)))
})
