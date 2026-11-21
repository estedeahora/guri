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


test_that("Crossref conserva la afiliación del segundo autor si el primero no declara una", {
  skip_on_cran()
  skip_if_not(tolower(Sys.getenv("GURI_RUN_GOLDEN")) == "true",
              "Activar con GURI_RUN_GOLDEN=true para ejecutar la conversión.")

  root <- normalizePath(testthat::test_path("..", ".."), winslash = "/")
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  if (nzchar(pandoc_dir)) withr::local_envvar(RSTUDIO_PANDOC = normalizePath(pandoc_dir))
  runs <- fs::dir_create(file.path(root, "tests", "golden", "runs"))
  input <- golden_inputs(root)
  article <- "vol10num1/art301_free-kick"
  files <- input$files[!startsWith(input$files, "vol10num1/art") |
    startsWith(input$files, paste0(article, "/"))]

  for (affiliation in list(NULL, list())) {
    run <- withr::local_tempdir("crossref-affiliation-", tmpdir = runs)
    journal <- file.path(run, "example")
    golden_copy(input$path, journal, files)
    if (file.exists(file.path(root, ".guri"))) golden_copy(root, run, ".guri")
    article_path <- file.path(journal, article)
    metadata_path <- file.path(article_path, "art301.yaml")
    metadata <- yaml::read_yaml(metadata_path)
    metadata$author[[1]]$affiliation <- affiliation
    yaml::write_yaml(metadata, metadata_path)

    result <- withr::with_dir(run, guri::guri_outputs("art301", issue = "vol10num1",
      journal = "example", pdf = FALSE, verbose = FALSE))
    expect_true(all(result))

    xml <- xml2::read_xml(file.path(article_path, "_temp", "art301_crossref.xml"))
    authors <- xml2::xml_find_all(xml2::xml_ns_strip(xml), ".//contributors/person_name")
    expect_identical(xml2::xml_attr(authors, "sequence"), c("first", "additional"))
    expect_length(xml2::xml_find_all(authors[[1]], "affiliations"), 0L)
    institutions <- xml2::xml_find_all(authors[[2]], "affiliations/institution/institution_name")
    expect_identical(xml2::xml_text(institutions), metadata$affiliation[[1]]$organization)

    jats <- xml2::read_xml(file.path(article_path, "_output", "art301.xml"))
    jats_authors <- xml2::xml_find_all(jats, ".//contrib[@contrib-type='author']")
    expect_length(xml2::xml_find_all(jats_authors[[1]], "xref[@ref-type='aff']"), 0L)
    expect_identical(
      xml2::xml_attr(xml2::xml_find_all(jats_authors[[2]], "xref[@ref-type='aff']"), "rid"),
      "aff-aff1"
    )

    html <- xml2::read_html(file.path(article_path, "_output", "art301.html"))
    superscripts <- xml2::xml_find_all(html, ".//p[@class='author']/sup")
    expect_false("true" %in% xml2::xml_text(superscripts))
    tex <- readLines(file.path(article_path, "_temp", "art301.tex"), encoding = "UTF-8")
    expect_false(any(grepl("\\textsuperscript{true}", tex, fixed = TRUE)))
  }
})
