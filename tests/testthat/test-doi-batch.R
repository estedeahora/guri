test_that("el lote lee los DOI por artículo y rechaza duplicados por capitalización", {
  issue <- withr::local_tempdir()
  articles <- data.frame(id = c("art101", "art102"),
                         path = fs::path(issue, c("art101", "art102")))
  temp <- fs::dir_create(fs::path(articles$path, "_temp"))
  inputs <- fs::path(temp, paste0(articles$id, "_crossref"), ext = "xml")

  write_article <- function(index, doi) {
    writeLines(c(
      '<doi_batch xmlns="http://www.crossref.org/schema/5.3.0">',
      "<head><doi_batch_id>guri_1</doi_batch_id><timestamp>1</timestamp></head>",
      "<body><journal>",
      "<journal_metadata><full_title>Example</full_title><abbrev_title>Guri Example</abbrev_title></journal_metadata>",
      "<journal_issue><doi_data><doi>10.1234/issue</doi></doi_data></journal_issue>",
      "<journal_article><titles><title>Example</title></titles>",
      paste0("<doi_data><doi>", doi, "</doi></doi_data></journal_article>"),
      "</journal></body></doi_batch>"
    ), inputs[index])
  }
  write_article(1L, "10.1234/Article1")
  write_article(2L, "10.1234/Article2")

  result <- guri_doi_batch(articles, issue)
  xml <- xml2::xml_ns_strip(xml2::read_xml(result))
  dois <- xml2::xml_text(xml2::xml_find_all(xml, ".//journal_article/doi_data/doi"))
  expect_identical(dois, c("10.1234/Article1", "10.1234/Article2"))
  timestamp <- xml2::xml_text(xml2::xml_find_first(xml, "./head/timestamp"))
  expect_identical(xml2::xml_text(xml2::xml_find_first(xml, "./head/doi_batch_id")),
                   paste0("Guri_Example_", timestamp))
  expect_identical(fs::path_file(result), paste0("doi_batch_", timestamp, ".xml"))
  info <- readLines(fs::path_ext_set(result, "txt"), warn = FALSE)
  expect_false(any(grepl("10.1234/issue", info, fixed = TRUE)))

  for (doi in c("10.1234/Article1", "10.1234/ARTICLE1")) {
    write_article(2L, doi)
    duplicate_issue <- withr::local_tempdir()
    expect_error(guri_doi_batch(articles, duplicate_issue), "duplicated DOIs")
    expect_length(fs::dir_ls(fs::path(duplicate_issue, "doi_register")), 0L)
  }
})
