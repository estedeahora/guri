test_that("la edición de ejemplo coincide con el estándar de oro", {
  skip_on_cran()
  skip_if_not(tolower(Sys.getenv("GURI_RUN_GOLDEN")) == "true",
              "Activar con GURI_RUN_GOLDEN=true para ejecutar la edición completa.")

  root <- testthat::test_path("..", "..")
  result <- golden_run(root = root, load_source = FALSE)
  expect_equal(result$status, 0L, info = paste("Informe:", file.path(result$path, "report.md")))
})
