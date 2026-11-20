test_that("la edición de ejemplo coincide con el estándar de oro", {
  skip_on_cran()
  skip_if_not(tolower(Sys.getenv("GURI_RUN_GOLDEN")) == "true",
              "Activar con GURI_RUN_GOLDEN=true para ejecutar la edición completa.")

  root <- testthat::test_path("..", "..")
  pdf <- tolower(Sys.getenv("GURI_TEST_PDF")) == "true"
  result <- golden_run(root = root, load_source = FALSE, pdf = pdf)
  expect_equal(result$status, 0L, info = paste("Informe:", file.path(result$path, "report.md")))

  if (!pdf) {
    log <- readLines(file.path(result$path, "generation.log"), encoding = "UTF-8")
    expect_true(any(grepl("Skipping PDF compilation (pdf = FALSE).", log, fixed = TRUE)))
  }

  expect_length(grep("_crossref\\.xml$", result$comparison$file), 3L)
  expect_length(grep("_AST\\.native$", result$comparison$file), 3L)

  html <- list.files(file.path(result$path, "actual"), recursive = TRUE,
                     full.names = TRUE, pattern = "\\.html$")
  expect_length(html, 3L)
  for (file in html) {
    generator <- xml2::xml_find_first(xml2::read_html(file), "//meta[@name='generator']")
    expect_true(startsWith(xml2::xml_attr(generator, "content"), paste("pandoc", pandoc_req, "")))
  }
})
