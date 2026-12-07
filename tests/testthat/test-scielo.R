test_that("SciELO requiere journal.scielo antes de generar artículos", {
  journal <- withr::local_tempdir()
  issue <- fs::dir_create(fs::path(journal, "num1"))
  for (code in list(NULL, "")) {
    metadata <- list(journal = list(title = "Example"))
    metadata$journal$scielo <- code
    yaml::write_yaml(metadata, fs::path(journal, "_journal.yaml"))
    expect_error(guri_batch_scielo(NULL, issue), "journal.scielo in _journal.yaml", fixed = TRUE)
  }
})

test_that("SciELO agrupa solo las primeras filas de cabecera", {
  header <- "<tr><th></th><th></th></tr>"
  second_header <- "<tr><th>A</th><th>B</th></tr>"
  data <- "<tr><td>1</td><td>2</td></tr>"
  mixed <- "<tr><th></th><td></td></tr>"
  cases <- list(
    list(rows = c(header, data, data), head = 1L, warn = FALSE),
    list(rows = c(header, second_header, data, data), head = 2L, warn = FALSE),
    list(rows = c(data, data), head = 0L, warn = FALSE),
    list(rows = c(header, data, second_header, data), head = 1L, warn = TRUE),
    list(rows = c(mixed, data, data), head = 0L, warn = TRUE)
  )

  for (case in cases) {
    table <- xml2::read_xml(paste0("<table>", paste0(case$rows, collapse = ""), "</table>"))
    original <- vapply(xml2::xml_find_all(table, "./tr"), as.character, character(1))
    alert <- cli::cli_fmt(.guri_scielo_group_table(table))

    expect_length(xml2::xml_find_all(table, "./thead/tr"), case$head)
    expect_length(xml2::xml_find_all(table, "./tbody/tr"), length(case$rows) - case$head)
    rows <- xml2::xml_find_all(table, "./thead/tr | ./tbody/tr")
    expect_identical(vapply(rows, as.character, character(1)), original)
    expect_identical(any(grepl("Review header cells", alert, fixed = TRUE)), case$warn)
  }
})

test_that("SciELO conserva tablas agrupadas y avisa si falta el cuerpo", {
  grouped <- c(
    "<table><thead><tr><th>H</th></tr></thead><tbody><tr><td>A</td></tr></tbody></table>",
    "<table><tbody><tr><td>A</td></tr></tbody></table>"
  )
  for (markup in grouped) {
    table <- xml2::read_xml(markup)
    original <- as.character(table)
    .guri_scielo_group_table(table)
    expect_identical(as.character(table), original)
  }

  table <- xml2::read_xml("<table><tr><th>H</th></tr></table>")
  original <- as.character(table)
  alert <- cli::cli_fmt(.guri_scielo_group_table(table))
  expect_true(any(grepl("SciELO requires body rows", alert, fixed = TRUE)))
  expect_identical(as.character(table), original)
})

test_that("el ZIP SciELO usa los archivos esperados y se puede reintentar", {
  journal <- withr::local_tempdir("scielo-")
  issue <- fs::dir_create(fs::path(journal, "num1"))
  yaml::write_yaml(list(journal = list(eissn = "0001-2000", scielo = "example")),
                   fs::path(journal, "_journal.yaml"))
  writeLines("issue: 1", fs::path(issue, "_issue.yaml"))
  path <- fs::path(issue, "art101")
  fs::dir_create(fs::path(path, c("_temp", "_output", "float")))
  writeLines("PDF de prueba", fs::path(path, "_output", "art101.pdf"))
  writeLines("Figura de prueba", fs::path(path, "float", "FIG_01.png"))
  writeLines("Borrador", fs::path(path, "float", "ex_FIG_01.jpg"))
  zip_path <- fs::path(issue, "scielo-batch", "0001-2000-example-1_lote1.zip")
  batch_dir <- fs::path_dir(zip_path)
  historical <- fs::dir_create(fs::path(batch_dir, "n1", "0001-2000-example-1"))
  historical_file <- fs::path(historical, "0001-2000-example-1-e101.pdf")
  writeLines("PDF histórico", historical_file)
  original_wd <- fs::path_wd()

  exit_status <- 9L
  create_zip <- TRUE
  local_mocked_bindings(zip = function(zipfile, files) {
    expect_equal(fs::path_dir(zipfile), batch_dir)
    expect_true(all(startsWith(as.character(fs::path_norm(files)), "n1/0001-2000-example-1/")))
    expect_true(fs::path_has_parent(fs::path_real("."), fs::path_real(tempdir())))
    expect_setequal(as.character(fs::path_file(files)),
                    paste0("0001-2000-example-1-e101", c(".xml", ".pdf", "-FIG_01.png")))
    expect_true(all(fs::file_exists(files)))
    if (create_zip) writeLines("Salida del compresor simulado", zipfile)
    exit_status
  })

  local_mocked_bindings(guri_scielo = function(art_path, art_id, prefix) {
    writeLines("<article/>", fs::path(art_path, "_temp", paste0(art_id, "_scielo.xml")))
  })
  build <- function() guri_batch_scielo(guri_list_articles(issue), issue)

  expect_error(build(), "zip exit status\\s+9")
  expect_false(fs::file_exists(zip_path))
  expect_identical(fs::path_wd(), original_wd)

  exit_status <- 0L
  create_zip <- FALSE
  expect_error(build(), "zip exit status\\s+0")
  expect_false(fs::file_exists(zip_path))
  expect_identical(fs::path_wd(), original_wd)

  create_zip <- TRUE
  build()
  expect_true(fs::file_exists(zip_path))
  expect_identical(fs::path_wd(), original_wd)
  expect_identical(readLines(historical_file), "PDF histórico")

  first_zip <- zip_path
  zip_path <- fs::path(batch_dir, "0001-2000-example-1_lote2.zip")
  build()
  expect_true(fs::file_exists(first_zip))
  expect_true(fs::file_exists(zip_path))
  expect_identical(fs::path_wd(), original_wd)
})

test_that("SciELO nombra la carpeta por volumen y número", {
  journal <- withr::local_tempdir("scielo-")
  issue <- fs::dir_create(fs::path(journal, "numero"))
  yaml::write_yaml(list(journal = list(eissn = "0001-2000", scielo = "example")),
                   fs::path(journal, "_journal.yaml"))
  cases <- list(
    n25 = list(meta = list(issue = 25), suffix = "25"),
    v8 = list(meta = list(volume = 8), suffix = "8"),
    v8n25 = list(meta = list(issue = 25, volume = 8), suffix = "8-25")
  )
  fs::dir_create(fs::path(issue, "art101"))
  articles <- guri_list_articles(issue)
  local_mocked_bindings(
    guri_scielo = function(art_path, art_id, prefix) {
      expect_identical(prefix, paste0("0001-2000-example-", expected_suffix))
    },
    .batch_move_files = function(...) "art101.xml",
    .batch_zip = function(zipfile, files, directory) {
      expect_equal(files, fs::path(expected_dir, paste0("0001-2000-example-", expected_suffix),
                                   "art101.xml"))
    }
  )

  issue_yaml <- fs::path(issue, "_issue.yaml")
  for (expected_dir in names(cases)) {
    case <- cases[[expected_dir]]
    expected_suffix <- case$suffix
    yaml::write_yaml(case$meta, issue_yaml)
    guri_batch_scielo(articles, issue)
  }
  yaml::write_yaml(list(date = list(year = 2026)), issue_yaml)
  expect_error(guri_batch_scielo(articles, issue), "requires a volume or issue")
})

test_that("SciELO separa notas al pie por sub-article y renumera desde 1", {
  doc <- xml2::read_xml(paste0(
    '<article xml:lang="es">',
    '<body><p>Principal<xref ref-type="fn" rid="fn2">2</xref></p></body>',
    '<back><fn-group>',
    '<fn id="fn1" fn-type="other"><label>1</label><p>Note EN</p></fn>',
    '<fn id="fn2" fn-type="other"><label>2</label><p>Nota ES</p></fn>',
    '</fn-group></back>',
    '<sub-article article-type="translation" id="s-en" xml:lang="en">',
    '<body><p>Translated<xref ref-type="fn" rid="fn1">1</xref></p></body>',
    '</sub-article>',
    '</article>'
  ))

  .guri_scielo_split_footnotes(doc)

  main_fns <- xml2::xml_find_all(doc, "./back/fn-group/fn")
  expect_length(main_fns, 1L)
  expect_identical(xml2::xml_attr(main_fns, "id"), "fn1")
  expect_identical(xml2::xml_text(xml2::xml_find_first(main_fns[[1]], "./label")), "1")
  expect_identical(xml2::xml_text(xml2::xml_find_first(main_fns[[1]], "./p")), "Nota ES")

  main_xref <- xml2::xml_find_first(doc, "./body//xref[@ref-type='fn']")
  expect_identical(xml2::xml_attr(main_xref, "rid"), "fn1")
  expect_identical(xml2::xml_text(main_xref), "1")

  sub_fns <- xml2::xml_find_all(doc, "./sub-article[@id='s-en']/back/fn-group/fn")
  expect_length(sub_fns, 1L)
  expect_identical(xml2::xml_attr(sub_fns, "id"), "en-fn1")
  expect_identical(xml2::xml_text(xml2::xml_find_first(sub_fns[[1]], "./label")), "1")
  expect_identical(xml2::xml_text(xml2::xml_find_first(sub_fns[[1]], "./p")), "Note EN")

  sub_xref <- xml2::xml_find_first(doc, "./sub-article[@id='s-en']/body//xref[@ref-type='fn']")
  expect_identical(xml2::xml_attr(sub_xref, "rid"), "en-fn1")
  expect_identical(xml2::xml_text(sub_xref), "1")

  # Si solo el sub-article tiene notas, elimina el fn-group principal vacío
  doc_only_sub <- xml2::read_xml(paste0(
    '<article xml:lang="es">',
    '<body><p>Sin notas</p></body>',
    '<back><fn-group><fn id="fn1" fn-type="other"><label>1</label><p>Note EN</p></fn></fn-group></back>',
    '<sub-article article-type="translation" id="s-en" xml:lang="en">',
    '<body><p>Con nota<xref ref-type="fn" rid="fn1">1</xref></p></body>',
    '</sub-article></article>'
  ))
  .guri_scielo_split_footnotes(doc_only_sub)
  expect_length(xml2::xml_find_all(doc_only_sub, "./back/fn-group"), 0L)
  expect_length(xml2::xml_find_all(doc_only_sub, "./sub-article/back/fn-group/fn"), 1L)
})

test_that("SciELO empaqueta los PDF traducidos con sufijo de idioma en minúsculas", {
  journal <- withr::local_tempdir("scielo-multi-")
  issue <- fs::dir_create(fs::path(journal, "num1"))
  yaml::write_yaml(list(journal = list(eissn = "0001-2000", scielo = "example")),
                   fs::path(journal, "_journal.yaml"))
  writeLines("issue: 1", fs::path(issue, "_issue.yaml"))
  path <- fs::path(issue, "art101")
  fs::dir_create(fs::path(path, c("_temp", "_output", "float")))
  writeLines("PDF ES", fs::path(path, "_output", "art101.pdf"))
  writeLines("PDF EN", fs::path(path, "_output", "art101_EN.pdf"))
  writeLines("PDF PT", fs::path(path, "_output", "art101_PT.pdf"))

  captured <- NULL
  local_mocked_bindings(
    guri_scielo = function(art_path, art_id, prefix) {
      writeLines("<article/>", fs::path(art_path, "_temp", paste0(art_id, "_scielo.xml")))
    },
    .batch_zip = function(zipfile, files, directory) {
      captured <<- as.character(fs::path_file(files))
    }
  )
  guri_batch_scielo(guri_list_articles(issue), issue)
  expect_setequal(
    captured,
    paste0("0001-2000-example-1-e101", c(".xml", ".pdf", "-en.pdf", "-pt.pdf"))
  )
})
