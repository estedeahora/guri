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
  local_mocked_bindings(pandoc_convert = function(input, output, ...) {
    expect_equal(input, source)
    writeLines(c("<article><back><ref-list>",
      '<ref id="r2"><mixed-citation>Segunda cita</mixed-citation></ref>',
      '<ref id="r1"><mixed-citation>Primera cita</mixed-citation></ref>',
      '<ref id="r3"><mixed-citation>Otra cita</mixed-citation></ref>',
      "</ref-list></back></article>"), output)
  }, .package = "rmarkdown")

  result <- .add_mixed_citation(article, "art101")
  refs <- xml2::xml_find_all(result, ".//ref-list/ref")
  expect_identical(xml2::xml_attr(refs, "id"), c("r1", "r2", "r3"))
  expect_identical(xml2::xml_text(xml2::xml_find_all(refs, "./mixed-citation")),
                   c("Primera cita", "Segunda cita", "Existente"))
  expect_identical(xml2::xml_text(xml2::xml_find_first(refs[[1]], ".//pub-id")), "10.1234/test")
  expect_identical(readLines(source), original)
})


test_that("el lote Redalyc empaqueta el XML y las figuras con el PDF al lado", {
  issue <- withr::local_tempdir("redalyc-")
  article <- fs::path(issue, "art101")
  output <- fs::dir_create(fs::path(article, "_output"))
  floats <- fs::dir_create(fs::path(article, "float"))
  source <- fs::path(output, "art101.xml")
  original <- c('<article xmlns:xlink="http://www.w3.org/1999/xlink"><body><p>',
    '<inline-graphic xlink:href="FIG_01.png"/>',
    '<inline-graphic xlink:href="https://example.net/other.jpg"/>',
    "</p></body></article>")
  writeLines(original, source)
  writeLines("PDF de prueba", fs::path(output, "art101.pdf"))
  writeLines("figura", fs::path(floats, "FIG_01.png"))
  writeLines("borrador", fs::path(floats, "ex_FIG_01.png"))

  local_mocked_bindings(zip = function(zipfile, files) {
    expect_true(all(fs::file_exists(files)))
    if(fs::path_file(zipfile) == "art101.zip"){
      expect_setequal(files, c("art101.xml", "art101-FIG_01.png"))
      xml <- xml2::read_xml("art101.xml")
      figures <- xml2::xml_find_all(xml, ".//inline-graphic")
      expect_identical(xml2::xml_attr(figures, "href"),
                       c("art101-FIG_01.png", "https://example.net/other.jpg"))
    }else{
      expect_setequal(as.character(files), c("art101/art101.zip", "art101/art101_org.pdf"))
    }
    writeLines("ZIP de prueba", zipfile)
    0L
  })

  articles <- data.frame(id = "art101", path = article)
  original_wd <- fs::path_wd()
  expect_true(guri_batch_redalyc(articles, issue))
  expect_identical(fs::path_wd(), original_wd)
  expect_identical(readLines(source), original)
  batch <- fs::dir_ls(fs::path(issue, "redalyc-batch"))
  expect_length(batch, 1L)
  expect_identical(fs::path_file(batch), paste0("redalyc-", fs::path_file(issue), ".zip"))

  writeLines(sub("FIG_01.png", "FIG_01.jpg", original, fixed = TRUE), source)
  expect_error(guri_batch_redalyc(articles, issue), "missing graphics: FIG_01.jpg", fixed = TRUE)
  expect_identical(readLines(batch), "ZIP de prueba")
})
