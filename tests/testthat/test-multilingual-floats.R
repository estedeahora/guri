test_that("include-float-marks resolves _LL files with single concise fallback warning and requires base in main", {
  skip_on_cran()
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  skip_if_not(nzchar(pandoc_dir), "Indicar GURI_TEST_PANDOC para probar floats multilingües.")

  bin <- file.path(pandoc_dir, if (.Platform$OS.type == "windows") "pandoc.exe" else "pandoc")
  filters_dir <- pkg_file("filters", mustWork = TRUE)
  filter_marks <- fs::path(filters_dir, "include-float-marks.lua")

  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  fs::dir_create("float")
  writeBin(as.raw(c(0x89, 0x50, 0x4e, 0x47)), "float/FIG_01.png")
  writeBin(as.raw(c(0xff, 0xd8, 0xff, 0xe0)), "float/FIG_02.jpg")
  writeBin(as.raw(c(0x89, 0x50, 0x4e, 0x47)), "float/FIG_02_ES.png")
  writeLines("\\begin{table}\n\\end{table}", "float/TAB_01.tex")
  writeLines("<table><tr><td>EN</td></tr></table>", "float/TAB_01.html")
  writeLines("\\begin{table}\n\\end{table}", "float/TAB_01_ES.tex")
  writeLines("<table><tr><td>ES</td></tr></table>", "float/TAB_01_ES.html")
  writeLines("\\begin{table}\n\\end{table}", "float/TAB_02.tex")
  writeLines("<table><tr><td>Shared</td></tr></table>", "float/TAB_02.html")

  md_body <- c(
    "~!include=FIG_01 ~!title=Fig 1 ~!source=Src 1 ~!note=Note 1",
    "",
    "~!include=FIG_02 ~!title=Fig 2 ~!source=Src 2 ~!note=Note 2",
    "",
    "~!include=TAB_01 ~!title=Tab 1 ~!source=Src 3 ~!note=Note 3",
    "",
    "~!include=TAB_02 ~!title=Tab 2 ~!source=Src 4 ~!note=Note 4"
  )

  # 1. Translation (md_lang): resolves FIG_02_ES.png, falls back to FIG_01.png & TAB_02 with 1 warning
  writeLines(c("---", "lang: es", "---", "", md_body), "trans_ES.md")
  out_tr <- suppressWarnings(system2(
    bin,
    c("-f", "markdown", "-t", "markdown", "-s", "--wrap=none",
      "--lua-filter", shQuote(filter_marks), "trans_ES.md", "-o", "trans_ES_out.md"),
    stdout = TRUE, stderr = TRUE
  ))
  expect_null(attr(out_tr, "status"))
  tr_txt <- paste(readLines("trans_ES_out.md", encoding = "UTF-8", warn = FALSE), collapse = "\n")
  expect_match(tr_txt, 'path="./float/FIG_01.png"', fixed = TRUE)
  expect_match(tr_txt, 'path="./float/FIG_02_ES.png"', fixed = TRUE)

  warn_lines <- grep("WARNING: \\[ES\\] Using base float file\\(s\\)", out_tr, value = TRUE)
  expect_length(warn_lines, 1L)
  expect_match(warn_lines, "FIG_01, TAB_02", fixed = TRUE)
  expect_false(grepl("FIG_02|TAB_01", warn_lines))

  # 2. Main version (md, meta.floats present): always uses base files, no warning
  writeLines(c(
    "---", "lang: en", "floats:", "  figure-title: Figure", "  table-title: Table",
    "  source-title: Source", "  note-title: Note", "---", "", md_body
  ), "main.md")
  out_main <- suppressWarnings(system2(
    bin,
    c("-f", "markdown", "-t", "markdown", "-s", "--wrap=none",
      "--lua-filter", shQuote(filter_marks), "main.md", "-o", "main_out.md"),
    stdout = TRUE, stderr = TRUE
  ))
  expect_null(attr(out_main, "status"))
  main_txt <- paste(readLines("main_out.md", encoding = "UTF-8", warn = FALSE), collapse = "\n")
  expect_match(main_txt, 'path="./float/FIG_01.png"', fixed = TRUE)
  expect_match(main_txt, 'path="./float/FIG_02.jpg"', fixed = TRUE)
  expect_length(grep("WARNING:", out_main), 0L)

  # 3. Missing base figure in main must fail even if _ES exists
  fs::file_delete("float/FIG_02.jpg")
  out_err <- suppressWarnings(system2(
    bin,
    c("-f", "markdown", "-t", "markdown", "-s", "--wrap=none",
      "--lua-filter", shQuote(filter_marks), "main.md", "-o", "main_err.md"),
    stdout = TRUE, stderr = TRUE
  ))
  expect_false(is.null(attr(out_err, "status")))
  expect_match(paste(out_err, collapse = "\n"), "Missing base figure file.*FIG_02")

  # 4. Missing base table in main must fail even if _ES exists
  writeBin(as.raw(c(0xff, 0xd8, 0xff, 0xe0)), "float/FIG_02.jpg")
  fs::file_delete("float/TAB_01.tex")
  out_tab_err <- suppressWarnings(system2(
    bin,
    c("-f", "markdown", "-t", "markdown", "-s", "--wrap=none",
      "--lua-filter", shQuote(filter_marks), "main.md", "-o", "main_tab_err.md"),
    stdout = TRUE, stderr = TRUE
  ))
  expect_false(is.null(attr(out_tab_err, "status")))
  expect_match(paste(out_tab_err, collapse = "\n"), "Missing base table file.*TAB_01")
})

test_that("multilingual floats render translated paths, labels, and IDs in JATS, HTML, and LaTeX", {
  skip_on_cran()
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  skip_if_not(nzchar(pandoc_dir), "Indicar GURI_TEST_PANDOC para probar floats en formatos.")

  bin <- file.path(pandoc_dir, if (.Platform$OS.type == "windows") "pandoc.exe" else "pandoc")
  filters_dir <- pkg_file("filters", mustWork = TRUE)
  template_jats <- pkg_file("template", "template.jats_publishing", mustWork = TRUE)

  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  fs::dir_create("float")
  writeLines(c(
    "\\begin{table}", "\\begin{tabular}{lc}", "Col EN & 1 \\\\", "\\end{tabular}", "\\end{table}"
  ), "float/TAB_01.tex")
  writeLines("<table><thead><tr><th>Col EN</th></tr></thead><tbody><tr><td>1</td></tr></tbody></table>",
             "float/TAB_01.html")
  writeLines(c(
    "\\begin{table}", "\\begin{tabular}{lc}", "Col ES & 1 \\\\", "\\end{tabular}", "\\end{table}"
  ), "float/TAB_01_ES.tex")
  writeLines("<table><thead><tr><th>Col ES</th></tr></thead><tbody><tr><td>1</td></tr></tbody></table>",
             "float/TAB_01_ES.html")

  writeLines(c(
    "---",
    "lang: es",
    "references:",
    "  - id: ref1",
    "    author: [{family: Garcia, given: Ana}]",
    "    issued: 2020",
    "    title: Work 1",
    "---",
    "",
    "# Resultados",
    "",
    "Ver [Figura 1](#FIG_01), [Figura 2](#FIG_02) y [Tabla 1](#TAB_01) [@ref1].",
    "",
    '``` {#FIG_01 .FIG title="Fig ES 1" source="Fuente 1" note="Nota 1" fignum="1" path="./float/FIG_01.png"}',
    "```",
    "",
    '``` {#FIG_02 .FIG title="Fig ES 2" source="Fuente 2" note="Nota 2" fignum="2" path="./float/FIG_02_ES.png"}',
    "```",
    "",
    '``` {#TAB_01 .TAB title="Tabla ES 1" source="Fuente T1" note="Nota T1" tabnum="1"}',
    "```"
  ), "art_ES.md")

  writeLines(c(
    "---",
    "lang: en",
    paste0("config_path: ", filters_dir),
    "title: Main Title",
    "article:",
    "  type: research-article",
    "  doi: 10.1234/test.01",
    "journal:",
    "  title: Test Journal",
    "  lang: es-ES",
    "  eissn: 1234-5678",
    "  publisher-name: Test Pub",
    "date:",
    "  year: 2026",
    "floats:",
    "  figure-title: Figure",
    "  table-title: Table",
    "  source-title: Source",
    "  note-title: Note",
    "references-title: References",
    "metadata_lang:",
    "  - lang: es",
    "    title: Titulo ES",
    "references:",
    "  - id: ref1",
    "    author: [{family: Garcia, given: Ana}]",
    "    issued: 2020",
    "    title: Work 1",
    "---",
    "",
    "# Results",
    "",
    "See [Figure 1](#FIG_01), [Figure 2](#FIG_02), and [Table 1](#TAB_01) [@ref1].",
    "",
    '``` {#FIG_01 .FIG title="Fig EN 1" source="Src 1" note="Note 1" fignum="1" path="./float/FIG_01.png"}',
    "```",
    "",
    '``` {#FIG_02 .FIG title="Fig EN 2" source="Src 2" note="Note 2" fignum="2" path="./float/FIG_02.jpg"}',
    "```",
    "",
    '``` {#TAB_01 .TAB title="Tab EN 1" source="Src T1" note="Note T1" tabnum="1"}',
    "```",
    "",
    "# References",
    "",
    "::: {#refs}",
    ":::"
  ), "art_main.md")

  # Embed translations
  out_emb <- suppressWarnings(system2(
    bin,
    c("-f", "markdown", "-t", "markdown", "-s", "--wrap=none",
      "--metadata=translations:art_ES.md",
      "--lua-filter", shQuote(fs::path(filters_dir, "embed-translations.lua")),
      "art_main.md", "-o", "art_unified.md"),
    stdout = TRUE, stderr = TRUE
  ))
  expect_null(attr(out_emb, "status"))

  # JATS: main uses EN labels + FIG_02.jpg + TAB_01; sub-article uses ES labels + FIG_02_ES.png + TAB_01_ES
  out_jats <- suppressWarnings(system2(
    bin,
    c("-f", "markdown", "-t", "jats_publishing+element_citations", "-s", "--wrap=none",
      "--citeproc", "--ascii=true",
      "--template", shQuote(template_jats),
      "--lua-filter", shQuote(fs::path(filters_dir, "include-float-in-format.lua")),
      "art_unified.md", "-o", "art.xml"),
    stdout = TRUE, stderr = TRUE
  ))
  expect_null(attr(out_jats, "status"))
  doc <- xml2::read_xml("art.xml", options = "NONET")
  expect_equal(xml2::xml_attr(xml2::xml_find_all(doc, "./body//graphic"), "href"),
               c("FIG_01.png", "FIG_02.jpg"))
  sub_node <- xml2::xml_find_first(doc, "./sub-article[@id='s-es']")
  expect_equal(xml2::xml_attr(xml2::xml_find_all(sub_node, ".//graphic"), "href"),
               c("FIG_01.png", "FIG_02_ES.png"))
  expect_equal(xml2::xml_attr(xml2::xml_find_all(sub_node, ".//fig | .//table-wrap"), "id"),
               c("es-FIG_01", "es-FIG_02", "es-TAB_01"))
  expect_equal(xml2::xml_text(xml2::xml_find_all(sub_node, ".//fig/label | .//table-wrap/label")),
               c("Figura 1.", "Figura 2.", "Tabla 1."))
  expect_match(xml2::xml_text(xml2::xml_find_first(sub_node, ".//fig[@id='es-FIG_01']/attrib")), "^Fuente:")
  expect_match(xml2::xml_text(xml2::xml_find_first(sub_node, ".//table-wrap[@id='es-TAB_01']//th")), "Col ES")

  xsd <- Sys.getenv("GURI_TEST_JATS_XSD")
  if (nzchar(xsd)) {
    expect_true(xml2::xml_validate(doc, xml2::read_xml(xsd)))
  }

  # Translated HTML (ES): FIG_02_ES.png, Col ES, Figura/Tabla labels
  out_html <- suppressWarnings(system2(
    bin,
    c("-f", "markdown", "-t", "html", "-s", "--citeproc",
      "--metadata=render_lang:es",
      "--lua-filter", shQuote(fs::path(filters_dir, "select-language.lua")),
      "--lua-filter", shQuote(fs::path(filters_dir, "include-float-in-format.lua")),
      "art_unified.md", "-o", "art_ES.html"),
    stdout = TRUE, stderr = TRUE
  ))
  expect_null(attr(out_html, "status"))
  html_txt <- paste(readLines("art_ES.html", encoding = "UTF-8", warn = FALSE), collapse = "\n")
  expect_match(html_txt, 'src="FIG_01.png"', fixed = TRUE)
  expect_match(html_txt, 'src="FIG_02_ES.png"', fixed = TRUE)
  expect_match(html_txt, '<figure id="es-TAB_01">', fixed = TRUE)
  expect_match(html_txt, "Col ES", fixed = TRUE)
  expect_match(html_txt, "Figura 2.", fixed = TRUE)
  expect_match(html_txt, "Tabla 1.", fixed = TRUE)

  # Translated LaTeX (ES): ./float/FIG_02_ES, \label{es-FIG_02}, Col ES, \label{es-TAB_01}
  out_tex <- suppressWarnings(system2(
    bin,
    c("-f", "markdown", "-t", "latex", "--citeproc",
      "--metadata=render_lang:es",
      "--lua-filter", shQuote(fs::path(filters_dir, "select-language.lua")),
      "--lua-filter", shQuote(fs::path(filters_dir, "include-float-in-format.lua")),
      "art_unified.md", "-o", "art_ES.tex"),
    stdout = TRUE, stderr = TRUE
  ))
  expect_null(attr(out_tex, "status"))
  tex_txt <- paste(readLines("art_ES.tex", encoding = "UTF-8", warn = FALSE), collapse = "\n")
  expect_match(tex_txt, "{./float/FIG_01}", fixed = TRUE)
  expect_match(tex_txt, "{./float/FIG_02_ES}", fixed = TRUE)
  expect_match(tex_txt, "\\label{es-FIG_02}", fixed = TRUE)
  expect_match(tex_txt, "\\label{es-TAB_01}", fixed = TRUE)
  expect_match(tex_txt, "Col ES", fixed = TRUE)
})

test_that("guri_outputs and SciELO/Redalyc batches handle bilingual floats end to end", {
  skip_on_cran()
  skip_if_not(identical(Sys.getenv("GURI_RUN_GOLDEN"), "true"),
              "Activar con GURI_RUN_GOLDEN=true para ejecutar la prueba integral de floats multilingües.")

  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  if (nzchar(pandoc_dir)) {
    withr::local_envvar(RSTUDIO_PANDOC = normalizePath(pandoc_dir, winslash = "/"))
  }
  pandoc_bin <- file.path(
    if (nzchar(pandoc_dir)) pandoc_dir else rmarkdown::find_pandoc()$dir,
    if (.Platform$OS.type == "windows") "pandoc.exe" else "pandoc"
  )

  work <- withr::local_tempdir()
  ex_src <- pkg_file("example", mustWork = TRUE)
  journal_dir <- fs::path(work, "example")
  fs::dir_copy(ex_src, journal_dir)
  writeLines(c("repository: TRUE", "journals: example"), fs::path(work, ".guri"))

  j_yml <- yaml::read_yaml(fs::path(journal_dir, "_journal.yaml"), readLines.warn = FALSE)
  j_yml$journal$redalyc <- "999"
  yaml::write_yaml(j_yml, fs::path(journal_dir, "_journal.yaml"))

  art_dir <- fs::path(journal_dir, "vol10num1", "art401_floats")
  fs::dir_create(fs::path(art_dir, "float"))
  art101_float <- fs::path(ex_src, "vol10num1", "art101_lorem-ipsum", "float")
  fs::file_copy(fs::path(art101_float, "FIG_01.png"), fs::path(art_dir, "float", "FIG_01.png"))
  fs::file_copy(fs::path(art101_float, "FIG_02.jpg"), fs::path(art_dir, "float", "FIG_02.jpg"))
  fs::file_copy(fs::path(art101_float, "FIG_01.png"), fs::path(art_dir, "float", "FIG_02_EN.png"))
  writeLines(c("\\begin{table}", "\\begin{tabular}{lc}", "ES & 1 \\\\", "\\end{tabular}", "\\end{table}"),
             fs::path(art_dir, "float", "TAB_01.tex"))
  writeLines("<table><thead><tr><th>ES</th></tr></thead><tbody><tr><td>1</td></tr></tbody></table>",
             fs::path(art_dir, "float", "TAB_01.html"))
  writeLines(c("\\begin{table}", "\\begin{tabular}{lc}", "EN & 1 \\\\", "\\end{tabular}", "\\end{table}"),
             fs::path(art_dir, "float", "TAB_01_EN.tex"))
  writeLines("<table><thead><tr><th>EN</th></tr></thead><tbody><tr><td>1</td></tr></tbody></table>",
             fs::path(art_dir, "float", "TAB_01_EN.html"))

  writeLines(c(
    "---", 'title: "Flotantes"', "---", "", "# Intro", "",
    "Ver <!FIG_01>, <!FIG_02> y <!TAB_01>.", "",
    "~!include=FIG_01 ~!title=Fig 1 ES ~!source=Fuente 1 ~!note=Nota 1", "",
    "~!include=FIG_02 ~!title=Fig 2 ES ~!source=Fuente 2 ~!note=Nota 2", "",
    "~!include=TAB_01 ~!title=Tab 1 ES ~!source=Fuente T ~!note=Nota T"
  ), fs::path(work, "es.md"))
  writeLines(c(
    "---", 'title: "Floats"', "---", "", "# Intro", "",
    "See <!FIG_01>, <!FIG_02>, and <!TAB_01>.", "",
    "~!include=FIG_01 ~!title=Fig 1 EN ~!source=Source 1 ~!note=Note 1", "",
    "~!include=FIG_02 ~!title=Fig 2 EN ~!source=Source 2 ~!note=Note 2", "",
    "~!include=TAB_01 ~!title=Tab 1 EN ~!source=Source T ~!note=Note T"
  ), fs::path(work, "en.md"))

  expect_equal(system2(pandoc_bin, c("-s", fs::path(work, "es.md"), "-f", "markdown", "-t", "docx",
                                     "-o", fs::path(art_dir, "art401.docx"))), 0L)
  expect_equal(system2(pandoc_bin, c("-s", fs::path(work, "en.md"), "-f", "markdown", "-t", "docx",
                                     "-o", fs::path(art_dir, "art401_EN.docx"))), 0L)

  yml <- yaml::read_yaml(fs::path(ex_src, "vol10num1", "art301_free-kick", "art301.yaml"))
  yml$article$`elocation-id` <- "a401"
  yml$article$ojs_id <- 901L
  yml$metadata$title <- "Flotantes"
  yml$metadata$subtitle <- NULL
  yml$metadata_lang[[1]]$title <- "Floats"
  yml$metadata_lang[[1]]$subtitle <- NULL
  yaml::write_yaml(yml, fs::path(art_dir, "art401.yaml"))
  fs::file_copy(fs::path(ex_src, "vol10num1", "art301_free-kick", "art301_credit.xlsx"),
                fs::path(art_dir, "art401_credit.xlsx"))

  withr::local_dir(work)
  res <- suppressMessages(
    guri_outputs(art_id = "art401", issue = "vol10num1", journal = "example",
                 verbose = FALSE, clean_files = TRUE, pdf = FALSE)
  )
  expect_true(isTRUE(unname(res["art401_floats"])))

  # Stub PDF so batch packaging (SciELO + Redalyc) can be verified without LaTeX run
  writeBin(charToRaw("%PDF-1.4\n"), fs::path(art_dir, "_output", "art401.pdf"))
  suppressMessages(
    guri_batch(art_id = "art401", issue = "vol10num1", journal = "example",
               batch = c("scielo", "redalyc"))
  )

  scielo_zip <- fs::dir_ls(fs::path(journal_dir, "vol10num1", "scielo-batch"), glob = "*.zip")[1]
  scielo_files <- fs::path_file(utils::unzip(scielo_zip, list = TRUE)$Name)
  expect_true(all(paste0("0001-2000-5423-10-1-e401-", c("FIG_01.png", "FIG_02.jpg", "FIG_02_EN.png")) %in% scielo_files))

  redalyc_zip <- fs::dir_ls(fs::path(journal_dir, "vol10num1", "redalyc-batch"), glob = "*.zip")[1]
  uz <- withr::local_tempdir()
  utils::unzip(redalyc_zip, exdir = uz)
  inner_zip <- fs::dir_ls(uz, recurse = TRUE, glob = "*.zip")[1]
  redalyc_files <- fs::path_file(utils::unzip(inner_zip, list = TRUE)$Name)
  expect_true(all(paste0("999010001401-", c("FIG_01.png", "FIG_02.jpg", "FIG_02_EN.png")) %in% redalyc_files))
})

test_that("include-float-marks tolerates spaces after '=' and trims float metadata safely", {
  skip_on_cran()
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  skip_if_not(nzchar(pandoc_dir), "Indicar GURI_TEST_PANDOC para probar marcas de floats.")

  bin <- file.path(pandoc_dir, if (.Platform$OS.type == "windows") "pandoc.exe" else "pandoc")
  filter_marks <- fs::path(pkg_file("filters", mustWork = TRUE), "include-float-marks.lua")

  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  fs::dir_create("float")
  writeBin(as.raw(c(0x89, 0x50, 0x4e, 0x47)), "float/FIG_01.png")
  writeBin(as.raw(c(0x89, 0x50, 0x4e, 0x47)), "float/FIG_02.png")
  writeLines("\\begin{table}\n\\end{table}", "float/TAB_01.tex")
  writeLines("<table><tr><td>A</td></tr></table>", "float/TAB_01.html")

  writeLines(c(
    "---", "lang: es", "floats:", "  figure-title: Figura", "  table-title: Tabla",
    "  source-title: Fuente", "  note-title: Nota", "---", "",
    "~!include= FIG_01 ~!title=  Título con espacios  ~!source=  Ver https://a.com/?x=1 y ~!guri_  ~!note=  Nota con a=b  ", "",
    "  ~!include= TAB_01  ~!title=  Tabla sin fuente  ~!note=  Solo nota  ", "",
    "~!include=FIG_02 ~!title=Sin espacios ~!source=  ~!note= ", "",
    "Texto normal que menciona ~!include=FIG_01 ~!title=No es bloque.", "",
    "~!include =FIG_01 ~!title=Espacio antes de igual no es válido", "",
    "~!include=FIG_010 ~!title=Tres dígitos no debe truncarse"
  ), "spaces.md")

  out <- suppressWarnings(system2(
    bin,
    c("-f", "markdown", "-t", "markdown", "-s", "--wrap=none",
      "--lua-filter", shQuote(filter_marks), "spaces.md", "-o", "spaces_out.md"),
    stdout = TRUE, stderr = TRUE
  ))
  expect_null(attr(out, "status"))

  res <- paste(readLines("spaces_out.md", encoding = "UTF-8", warn = FALSE), collapse = "\n")
  expect_match(res, '#FIG_01 .FIG', fixed = TRUE)
  expect_match(res, 'title="Título con espacios"', fixed = TRUE)
  expect_match(res, 'source="Ver https://a.com/?x=1 y ~!guri_"', fixed = TRUE)
  expect_match(res, 'note="Nota con a=b"', fixed = TRUE)
  expect_match(res, '#TAB_01 .TAB', fixed = TRUE)
  expect_match(res, 'title="Tabla sin fuente"', fixed = TRUE)
  expect_match(res, 'source=""', fixed = TRUE)
  expect_match(res, 'note="Solo nota"', fixed = TRUE)
  expect_match(res, '#FIG_02 .FIG', fixed = TRUE)
  expect_match(res, 'title="Sin espacios"', fixed = TRUE)
  expect_match(res, "n_figs: 2", fixed = TRUE)
  expect_match(res, "n_tabs: 1", fixed = TRUE)
  # Non-float paragraph, space before '=', and malformed 3-digit ID remain untouched
  expect_match(res, "Texto normal que menciona", fixed = TRUE)
  expect_match(res, "Espacio antes de igual no es válido", fixed = TRUE)
  expect_match(res, "Tres dígitos no debe truncarse", fixed = TRUE)
})
