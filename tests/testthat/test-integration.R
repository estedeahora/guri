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
  expect_length(grep("_scielo\\.xml$", result$comparison$file), 3L)

  scielo <- xml2::read_xml(file.path(result$path, "actual", "vol10num1",
                                   "art101_lorem-ipsum", "art101_scielo.xml"))
  meta <- xml2::xml_find_first(scielo, "./front/article-meta")
  expect_identical(xml2::xml_text(xml2::xml_find_all(meta, 'pub-date[@date-type="pub"]/*')),
                   c("18", "2", "2024"))
  expect_identical(xml2::xml_text(xml2::xml_find_all(meta, 'pub-date[@date-type="collection"]/*')),
                   c("Primavera", "2023"))
  expect_identical(xml2::xml_text(xml2::xml_find_first(meta, "elocation-id")), "e101")
  expect_setequal(xml2::xml_attr(xml2::xml_find_all(meta, "history/date"), "date-type"),
                  c("received", "accepted"))
  expect_length(xml2::xml_find_all(scielo, ".//table/tr"), 0L)
  expect_gt(length(xml2::xml_find_all(scielo, ".//table/tbody/tr")), 0L)
  figures <- xml2::xml_find_all(scielo, ".//fig/graphic")
  expect_identical(xml2::xml_attr(figures, "href"),
                   paste0("0001-2000-5423-10-1-e101-", c("FIG_01.png", "FIG_02.jpg")))
  expect_length(xml2::xml_find_all(scielo, ".//ref[not(element-citation)]"), 0L)

  html <- list.files(file.path(result$path, "actual"), recursive = TRUE,
                     full.names = TRUE, pattern = "\\.html$")
  expect_length(html, 4L)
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

test_that("los resúmenes y agradecimientos en línea se convierten en párrafos", {
  skip_on_cran()
  skip_if_not(tolower(Sys.getenv("GURI_RUN_GOLDEN")) == "true",
              "Activar con GURI_RUN_GOLDEN=true para ejecutar la conversión.")

  root <- normalizePath(testthat::test_path("..", ".."), winslash = "/")
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  if (nzchar(pandoc_dir)) withr::local_envvar(RSTUDIO_PANDOC = normalizePath(pandoc_dir))
  previous_pandoc <- rmarkdown::find_pandoc()
  withr::defer(rmarkdown::find_pandoc(dir = previous_pandoc$dir, cache = FALSE))
  guri_select_pandoc()

  input <- golden_inputs(root)
  article <- "vol10num1/art101_lorem-ipsum"
  files <- input$files[!startsWith(input$files, "vol10num1/art") |
    startsWith(input$files, paste0(article, "/"))]
  runs <- fs::dir_create(file.path(root, "tests", "golden", "runs"))
  run <- withr::local_tempdir("jats-paragraphs-", tmpdir = runs)
  journal <- file.path(run, "example")
  golden_copy(input$path, journal, files)
  path <- file.path(journal, article)
  yaml_path <- file.path(path, "art101.yaml")
  metadata <- yaml::read_yaml(yaml_path)
  metadata$metadata$abstract <- 'Resumen con *énfasis*, "comillas" y A & B.'
  metadata$metadata_lang[[1]]$abstract <- "Abstract with *emphasis*."
  metadata$metadata_lang[[2]]$abstract <- "Primer párrafo.\n\nSegundo párrafo.\n"
  metadata$statements$ack <- "Agradezco a *Ana*."
  yaml::write_yaml(metadata, yaml_path)

  result <- withr::with_dir(run, guri::guri_outputs("art101", "vol10num1",
    "example", pdf = FALSE, verbose = FALSE))
  expect_true(all(result))
  guri_scielo(path, "art101", "0001-2000-5423-10-1")

  html <- xml2::read_html(file.path(path, "_output", "art101.html"))
  summary <- xml2::xml_find_first(html, ".//div[@class='abstract']/p")
  expect_identical(xml2::xml_text(xml2::xml_find_first(summary, "./em")), "énfasis")
  description <- xml2::xml_find_all(html, paste0(
    "//meta[@name='citation_abstract' or @name='DC.description' or ",
    "@property='og:description' or @name='twitter:description']"))
  expect_length(description, 4L)

  files <- file.path(path, c("_output/art101.xml", "_temp/art101_scielo.xml"))
  for (file in files) {
    doc <- xml2::read_xml(file)
    meta <- xml2::xml_find_first(doc, "./front/article-meta")
    expect_identical(xml2::xml_text(xml2::xml_find_first(meta, "abstract/p/italic")), "énfasis")
    expect_identical(xml2::xml_text(xml2::xml_find_first(meta, "trans-abstract[1]/p/italic")),
                     "emphasis")
    expect_identical(xml2::xml_text(xml2::xml_find_all(meta, "trans-abstract[2]/p")),
                     c("Primer párrafo.", "Segundo párrafo."))
    expect_identical(xml2::xml_text(xml2::xml_find_first(doc, "./back/ack/p/italic")), "Ana")
  }
})

test_that("Redalyc genera las citas y empaqueta las figuras de un articulo de example", {
  skip_on_cran()
  skip_if_not(tolower(Sys.getenv("GURI_RUN_GOLDEN")) == "true",
              "Activar con GURI_RUN_GOLDEN=true para ejecutar la conversion.")
  root <- fs::path_abs(testthat::test_path("..", ".."))
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  if(nzchar(pandoc_dir)) withr::local_envvar(RSTUDIO_PANDOC = pandoc_dir)
  input <- golden_inputs(root)
  article <- "vol10num1/art101_lorem-ipsum"
  files <- input$files[!startsWith(input$files, "vol10num1/art") |
    startsWith(input$files, paste0(article, "/"))]
  runs <- fs::dir_create(fs::path(root, "tests", "golden", "runs"))
  run <- withr::local_tempdir("redalyc-example-", tmpdir = runs)
  journal <- fs::path(run, "example")
  golden_copy(input$path, journal, files)
  config <- fs::path(journal, "_journal.yaml")
  metadata <- yaml::read_yaml(config, readLines.warn = FALSE)
  metadata$journal$redalyc <- "5596"
  yaml::write_yaml(metadata, config)

  withr::with_dir(run, {
    expect_true(all(guri::guri_outputs("art101", "vol10num1", "example",
                                       pdf = FALSE, verbose = FALSE)))
    output <- fs::path(journal, article, "_output")
    fs::file_create(fs::path(output, "art101.pdf"))
    original <- fs::path(output, "art101.xml")
    before <- tools::md5sum(original)
    expect_true(guri::guri_batch("art101", "vol10num1", "example", batch = "redalyc"))
    expect_identical(tools::md5sum(original), before)
  })

  batch <- fs::path(journal, "vol10num1", "redalyc-batch", "redalyc-vol10num1_lote1.zip")
  unpack <- fs::dir_create(fs::path(run, "batch"))
  utils::unzip(batch, exdir = unpack)
  archive <- fs::path(unpack, "5596010001101", "5596010001101.zip")
  expect_true(fs::file_exists(fs::path(unpack, "5596010001101", "5596010001101_org.pdf")))
  expect_setequal(utils::unzip(archive, list = TRUE)$Name,
                   c("5596010001101.xml", "5596010001101-FIG_01.png", "5596010001101-FIG_02.jpg"))
  utils::unzip(archive, exdir = unpack)
  xml <- xml2::read_xml(fs::path(unpack, "5596010001101.xml"))
  expect_length(xml2::xml_find_all(xml, ".//ref[element-citation and mixed-citation]"), 1L)
  expect_true(all(fs::file_exists(fs::path(unpack,
    xml2::xml_attr(xml2::xml_find_all(xml, ".//graphic"), "href")))))
})
