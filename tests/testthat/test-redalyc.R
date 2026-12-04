test_that("Redalyc requiere journal.redalyc antes de generar artículos", {
  journal <- withr::local_tempdir()
  issue <- fs::dir_create(fs::path(journal, "num1"))
  for (code in list(NULL, "")) {
    metadata <- list(journal = list(title = "Example"))
    metadata$journal$redalyc <- code
    yaml::write_yaml(metadata, fs::path(journal, "_journal.yaml"))
    expect_error(guri_batch_redalyc(NULL, issue), "journal.redalyc in _journal.yaml", fixed = TRUE)
  }
})

test_that("Redalyc agrega las citas por ID y conserva las existentes", {
  article <- withr::local_tempdir("redalyc-")
  output <- fs::dir_create(fs::path(article, "_output"))
  source <- fs::path(output, "art101.xml")
  original <- c("<article><back><ref-list>",
    '<ref id="r1"><element-citation><pub-id pub-id-type="doi">10.1234/test</pub-id></element-citation></ref>',
    '<ref id="r2"><element-citation><source>Segunda</source></element-citation></ref>',
    '<ref id="r3"><mixed-citation>Existente</mixed-citation></ref>',
    "</ref-list></back></article>")
  writeLines(original, source)
  pandoc_xml <- fs::path(article, "pandoc.xml")
  writeLines(c("<article><back><ref-list>",
    '<ref id="r2"><mixed-citation>Segunda cita</mixed-citation></ref>',
    '<ref id="r1"><mixed-citation>Primera cita</mixed-citation></ref>',
    '<ref id="r3"><mixed-citation>Otra cita</mixed-citation></ref>',
    "</ref-list></back></article>"), pandoc_xml)

  result <- xml2::read_xml(source)
  .guri_redalyc_citation(result, pandoc_xml, "art101")
  refs <- xml2::xml_find_all(result, ".//ref-list/ref")
  expect_identical(xml2::xml_attr(refs, "id"), c("r1", "r2", "r3"))
  expect_identical(xml2::xml_text(xml2::xml_find_all(refs, "./mixed-citation")),
                   c("Primera cita", "Segunda cita", "Existente"))
  expect_identical(xml2::xml_text(xml2::xml_find_first(refs[[1]], ".//pub-id")), "10.1234/test")
  expect_identical(readLines(source), original)
})


test_that("el lote Redalyc empaqueta el XML y las figuras con el PDF al lado", {
  journal <- withr::local_tempdir("redalyc-")
  issue <- fs::dir_create(fs::path(journal, "num1"))
  writeLines(c("journal:", "  redalyc: '5596'"), fs::path(journal, "_journal.yaml"))
  writeLines("issue: 1", fs::path(issue, "_issue.yaml"))
  article <- fs::path(issue, "art101")
  fs::dir_create(fs::path(article, "_temp"))
  output <- fs::dir_create(fs::path(article, "_output"))
  floats <- fs::dir_create(fs::path(article, "float"))
  source <- fs::path(output, "art101.xml")
  original <- c('<article xmlns:xlink="http://www.w3.org/1999/xlink"><body><fig>',
    '<graphic xlink:href="FIG_01.png"/>',
    "</fig></body></article>")
  writeLines(original, source)
  writeLines("PDF de prueba", fs::path(output, "art101.pdf"))
  writeLines("figura", fs::path(floats, "FIG_01.png"))
  writeLines("borrador", fs::path(floats, "ex_FIG_01.png"))

  local_mocked_bindings(pandoc_convert = function(input, output, ...) {
    fs::file_copy(input, output)
  }, .package = "rmarkdown")
  fail_zip <- FALSE
  local_mocked_bindings(zip = function(zipfile, files) {
    expect_true(all(fs::file_exists(files)))
    if("5596000001101.xml" %in% files){
      expect_setequal(files, c("5596000001101.xml", "5596000001101-FIG_01.png"))
      xml <- xml2::read_xml("5596000001101.xml")
      figures <- xml2::xml_find_all(xml, ".//body//fig//graphic")
      expect_identical(xml2::xml_attr(figures, "href"), "5596000001101-FIG_01.png")
    }else{
      expect_setequal(as.character(files), c("5596000001101/5596000001101.zip", "5596000001101/5596000001101_org.pdf"))
    }
    writeLines(if(fail_zip) "ZIP incompleto" else "ZIP de prueba", zipfile)
    if(fail_zip && !"5596000001101.xml" %in% files) stop("Fallo del compresor")
    0L
  })

  articles <- guri_list_articles(issue)
  original_wd <- fs::path_wd()
  expect_true(guri_batch_redalyc(articles, issue))
  expect_identical(fs::path_wd(), original_wd)
  expect_identical(readLines(source), original)
  batch <- fs::dir_ls(fs::path(issue, "redalyc-batch"))
  expect_length(batch, 1L)
  expect_identical(fs::path_file(batch), "redalyc-num1_lote1.zip")

  fail_zip <- TRUE
  expect_error(guri_batch_redalyc(articles, issue), "Fallo del compresor")
  expect_identical(readLines(batch), "ZIP de prueba")
  expect_identical(fs::path_wd(), original_wd)
  expect_identical(fs::dir_ls(fs::path_dir(batch)), batch)

  fail_zip <- FALSE
  expect_true(guri_batch_redalyc(articles, issue))
  expect_setequal(fs::path_file(fs::dir_ls(fs::path_dir(batch))),
                  c("redalyc-num1_lote1.zip", "redalyc-num1_lote2.zip"))
})
