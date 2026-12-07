test_that("monolingual articles return no translations and ignore auxiliary docx", {
  article <- withr::local_tempdir()
  files <- c(
    "art201.docx", "art201.yaml", "art201_orig.docx",
    "art201_app1.docx", "~$art201_ES.docx", "other_ES.docx"
  )
  for (f in files) writeLines("x", file.path(article, f))

  res <- .guri_list_translations(article, "art201")
  expect_identical(res, character(0))
})

test_that("supported uppercase ISO 639-1 translation docx files are detected", {
  article <- withr::local_tempdir()
  files <- c(
    "art201.docx", "art201_ES.docx", "art201_PT.docx",
    "art201_orig.docx", "art201.yaml"
  )
  for (f in files) writeLines("x", file.path(article, f))

  expect_identical(.guri_list_translations(article, "art201"), c("ES", "PT"))
})

test_that("unsupported uppercase two-letter language code aborts with clear message", {
  article <- withr::local_tempdir()
  for (f in c("art201.docx", "art201_RU.docx", "art201.yaml")) {
    writeLines("x", file.path(article, f))
  }

  expect_error(
    .guri_list_translations(article, "art201"),
    "Unsupported translation language code.*RU"
  )
})

test_that("embed-translations embeds 1 or 2 translations, prefixes IDs, and enforces citation symmetry", {
  skip_on_cran()
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  skip_if_not(nzchar(pandoc_dir), "Indicar GURI_TEST_PANDOC para probar embed-translations.")

  bin <- file.path(pandoc_dir, if (.Platform$OS.type == "windows") "pandoc.exe" else "pandoc")
  filter <- pkg_file("filters", "embed-translations.lua", mustWork = TRUE)
  dir <- withr::local_tempdir()
  withr::local_dir(dir)

  writeLines(c(
    "---",
    "references:",
    "- id: ref1",
    "  title: Work 1",
    "---",
    "",
    "# Introduccion",
    "",
    "Texto en espanol [@ref1] con [enlace](#introduccion)."
  ), "art304_ES.md")

  writeLines(c(
    "---",
    "references:",
    "- id: ref1",
    "  title: Work 1",
    "---",
    "",
    "# Introducao",
    "",
    "Texto em portugues [@ref1] com [link](#introducao)."
  ), "art304_PT.md")

  writeLines(c(
    "---",
    "lang: en",
    "title: Main Title",
    "metadata_lang:",
    "  - lang: es",
    "    title: Titulo ES",
    "  - lang: pt",
    "    title: Titulo PT",
    "references:",
    "  - id: ref1",
    "    author:",
    "      - family: Harvey",
    "    issued: 2018",
    "    title: Work 1",
    "---",
    "",
    "# Introduction",
    "",
    "Main text [@ref1]."
  ), "art304.md")

  run_embed <- function(meta_flags) {
    args <- c("-f", "markdown", "-t", "markdown", "-s", "--wrap=none",
              meta_flags, "--lua-filter", shQuote(filter), "art304.md")
    out <- suppressWarnings(system2(bin, args, stdout = TRUE, stderr = TRUE))
    list(output = out, status = attr(out, "status"))
  }

  # Monolingual passthrough (no translations)
  mono <- run_embed(character())
  expect_null(mono$status)
  expect_false(any(grepl("^\\s+body:", mono$output)))

  # Trilingual (EN + ES + PT): both bodies embedded with prefixed IDs and links
  tri <- run_embed(c(
    "--metadata=translations:art304_ES.md",
    "--metadata=translations:art304_PT.md"
  ))
  expect_null(tri$status)
  tri_txt <- paste(tri$output, collapse = "\n")
  expect_match(tri_txt, "#es-introduccion", fixed = TRUE)
  expect_match(tri_txt, "#pt-introducao", fixed = TRUE)
  expect_match(tri_txt, "[enlace](#es-introduccion)", fixed = TRUE)
  expect_match(tri_txt, "[link](#pt-introducao)", fixed = TRUE)
  expect_false(grepl("translations:", tri_txt, fixed = TRUE))

  # Missing citation in main (only in translation) -> abort with author, year and title
  writeLines(c(
    "---", "references:",
    "- id: ref1",
    "- id: ref_extra",
    "  author:",
    "    - family: Harvey",
    "  issued: 2018",
    "  title: Extra Work",
    "---",
    "", "Texto [@ref1; @ref_extra]."
  ), "extra_ES.md")
  err_trans <- run_embed("--metadata=translations:extra_ES.md")
  expect_gt(err_trans$status, 0L)
  expect_true(any(grepl("Only in translation \\(es\\):", err_trans$output)))
  expect_true(any(grepl("ref_extra \\(Harvey, 2018: Extra Work\\)", err_trans$output)))

  # Missing citation in translation (only in main) -> abort with author, year and title
  writeLines(c("---", "---", "", "Texto sin citas."), "missing_ES.md")
  err_main <- run_embed("--metadata=translations:missing_ES.md")
  expect_gt(err_main$status, 0L)
  expect_true(any(grepl("Only in main article:", err_main$output)))
  expect_true(any(grepl("ref1 \\(Harvey, 2018: Work 1\\)", err_main$output)))

  # Missing metadata_lang entry -> abort
  file.copy("art304_ES.md", "art304_FR.md")
  err_meta <- run_embed("--metadata=translations:art304_FR.md")
  expect_gt(err_meta$status, 0L)
  expect_true(any(grepl("Missing 'metadata_lang' entry.*'fr'", err_meta$output)))
})

test_that("cross-references resolves labels from lang-dic when meta.floats is absent (md_lang)", {
  skip_on_cran()
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  skip_if_not(nzchar(pandoc_dir), "Indicar GURI_TEST_PANDOC para probar cross-references.")

  bin <- file.path(pandoc_dir, if (.Platform$OS.type == "windows") "pandoc.exe" else "pandoc")
  filters_dir <- pkg_file("filters", mustWork = TRUE)
  filter <- fs::path(filters_dir, "cross-references.lua")

  input <- c("Ver <!TAB_01> y <!FIG_02>.")
  out <- suppressWarnings(system2(
    bin,
    c("-f", "markdown", "-t", "markdown",
      "--metadata=lang:es",
      paste0("--metadata=config_path:", filters_dir),
      "--lua-filter", shQuote(filter)),
    input = input, stdout = TRUE, stderr = TRUE
  ))
  expect_null(attr(out, "status"))
  txt <- paste(out, collapse = "\n")
  expect_match(txt, "[Tabla 1](#TAB_01)", fixed = TRUE)
  expect_match(txt, "[Figura 2](#FIG_02)", fixed = TRUE)
})

test_that("template.jats_publishing renders valid <sub-article> blocks for multiple translations", {
  skip_on_cran()
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  skip_if_not(nzchar(pandoc_dir), "Indicar GURI_TEST_PANDOC para probar JATS multilingüe.")

  bin <- file.path(pandoc_dir, if (.Platform$OS.type == "windows") "pandoc.exe" else "pandoc")
  template <- pkg_file("template", "template.jats_publishing", mustWork = TRUE)
  dir <- withr::local_tempdir()
  withr::local_dir(dir)

  writeLines(c(
    "---",
    "lang: en",
    "title: Main Title",
    "date:",
    "  year: 2026",
    "metadata_lang:",
    "  - lang: es",
    "    title: Titulo ES",
    "    abstract_title: Resumen",
    "    abstract: |",
    "      Resumen en espanol.",
    "    keyword_title: Palabras claves",
    "    keyword: [uno, dos]",
    "    body: |",
    "      # Introduccion {#es-intro}",
    "",
    "      Texto en espanol [@ref1].",
    "  - lang: pt",
    "    title: Titulo PT",
    "    body: |",
    "      # Introducao {#pt-intro}",
    "",
    "      Texto em portugues [@ref1].",
    "references:",
    "  - id: ref1",
    "    author:",
    "      - family: Harvey",
    "    issued: 2018",
    "    title: Work 1",
    "---",
    "",
    "# Introduction {#intro}",
    "",
    "Main text [@ref1]."
  ), "art304.md")

  out <- suppressWarnings(system2(
    bin,
    c("-f", "markdown", "-t", "jats_publishing+element_citations",
      "-s", "--wrap=none", "--citeproc", "--ascii=true",
      "--template", shQuote(template), "art304.md", "-o", "art304.xml"),
    stdout = TRUE, stderr = TRUE
  ))
  expect_null(attr(out, "status"))

  doc <- xml2::read_xml("art304.xml", options = "NONET")
  subs <- xml2::xml_find_all(doc, "./sub-article")
  expect_equal(length(subs), 2L)
  expect_equal(xml2::xml_attr(subs, "article-type"), c("translation", "translation"))
  expect_equal(xml2::xml_attr(subs, "lang"), c("es", "pt"))
  expect_equal(xml2::xml_attr(subs, "id"), c("s-es", "s-pt"))

  xsd <- Sys.getenv("GURI_TEST_JATS_XSD")
  if (nzchar(xsd)) {
    schema <- xml2::read_xml(xsd)
    expect_true(xml2::xml_validate(doc, schema))
  }
})

test_that("select-language strips translation bodies on main and swaps metadata/body/references on translations", {
  skip_on_cran()
  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  skip_if_not(nzchar(pandoc_dir), "Indicar GURI_TEST_PANDOC para probar select-language.")

  bin <- file.path(pandoc_dir, if (.Platform$OS.type == "windows") "pandoc.exe" else "pandoc")
  filters_dir <- pkg_file("filters", mustWork = TRUE)
  filter <- fs::path(filters_dir, "select-language.lua")
  dir <- withr::local_tempdir()
  withr::local_dir(dir)

  writeLines(c(
    "---",
    "lang: en",
    "lang_journal: true",
    "journal:",
    "  lang: es-ES",
    paste0("config_path: ", filters_dir),
    "title: Main Title",
    "subtitle: Main Sub",
    "abstract-title: Abstract",
    "abstract: |",
    "  Main abstract.",
    "keyword-title: Keywords",
    "keyword: [one]",
    "references-title: References",
    "metadata_lang:",
    "  - lang: es",
    "    title: Titulo ES",
    "    subtitle: Sub ES",
    "    abstract_title: Resumen",
    "    abstract: |",
    "      Resumen ES.",
    "    keyword_title: Palabras claves",
    "    keyword: [uno]",
    "    body: |",
    "      Texto ES con nota[^1].",
    "  - lang: pt",
    "    title: Titulo PT",
    "    abstract_title: Resumo",
    "    keyword_title: Palavras chave",
    "    body: |",
    "      Texto PT.",
    "---",
    "",
    "Main body with note[^2].",
    "",
    "::: {#Credit .Paratext}",
    "Credit text.",
    ":::",
    "",
    "# References",
    "",
    "::: {#refs}",
    ":::",
    "",
    "[^1]: Nota ES.",
    "",
    "[^2]: Main note."
  ), "art304.md")

  run_select <- function(extra = character()) {
    args <- c("-f", "markdown", "-t", "markdown", "-s", "--wrap=none",
              extra, "--lua-filter", shQuote(filter), "art304.md")
    out <- suppressWarnings(system2(bin, args, stdout = TRUE, stderr = TRUE))
    list(output = out, status = attr(out, "status"))
  }

  # Main version: strips translation body and renumbers main note to [^1]
  main <- run_select()
  expect_null(main$status)
  main_txt <- paste(main$output, collapse = "\n")
  expect_false(grepl("Texto ES", main_txt, fixed = TRUE))
  expect_match(main_txt, "Main body with note[^1].", fixed = TRUE)
  expect_match(main_txt, "[^1]: Main note.", fixed = TRUE)

  # ES translation (matches journal es-ES): swaps metadata, drops lang_journal, translates References header
  es <- run_select("--metadata=render_lang:es")
  expect_null(es$status)
  es_txt <- paste(es$output, collapse = "\n")
  expect_match(es_txt, "lang: es", fixed = TRUE)
  expect_match(es_txt, "title: Titulo ES", fixed = TRUE)
  expect_match(es_txt, "Texto ES con nota[^1].", fixed = TRUE)
  expect_match(es_txt, "[^1]: Nota ES.", fixed = TRUE)
  expect_match(es_txt, "# Referencias bibliográficas", fixed = TRUE)
  expect_match(es_txt, "Credit text.", fixed = TRUE)
  expect_false(grepl("lang_journal:", es_txt, fixed = TRUE))

  # PT translation (differs from journal es-ES): keeps lang_journal: true and Portuguese References header
  pt <- run_select("--metadata=render_lang:pt")
  expect_null(pt$status)
  pt_txt <- paste(pt$output, collapse = "\n")
  expect_match(pt_txt, "lang: pt", fixed = TRUE)
  expect_match(pt_txt, "lang_journal: true", fixed = TRUE)
  expect_match(pt_txt, "# Referências", fixed = TRUE)
})

test_that("guri_clean_files organizes multilingual outputs and temps while preserving inputs", {
  article <- withr::local_tempdir()
  inputs <- c("art201.docx", "art201_ES.docx", "art201_orig.docx", "art201.yaml")
  temp <- c("art201.md", "art201_ES.md", "art201.tex", "art201_ES.tex",
            "art201_crossref.xml", "art201_biblio.json", "art201_AST.native")
  outputs <- c("art201.html", "art201_ES.html", "art201.pdf", "art201_ES.pdf", "art201.xml")
  logs <- c("log-md.log", "log-md_lang_ES.log", "log-html_ES.log")
  for (f in c(inputs, temp, outputs, logs)) writeLines("x", file.path(article, f))

  guri_clean_files(article, "art201", verbose = TRUE)
  expect_true(all(file.exists(file.path(article, inputs))))
  expect_setequal(list.files(file.path(article, "_temp")), temp)
  expect_setequal(list.files(file.path(article, "_output")), outputs)
  expect_setequal(list.files(file.path(article, "_log")), logs)
})

test_that("guri_outputs generates bilingual example in both language directions and reports errors", {
  skip_on_cran()
  skip_if_not(identical(Sys.getenv("GURI_RUN_GOLDEN"), "true"),
              "Activar con GURI_RUN_GOLDEN=true para ejecutar la prueba integral multilingüe.")

  pandoc_dir <- Sys.getenv("GURI_TEST_PANDOC")
  if (nzchar(pandoc_dir)) {
    withr::local_envvar(RSTUDIO_PANDOC = normalizePath(pandoc_dir, winslash = "/"))
  }

  work <- withr::local_tempdir()
  journal_dir <- fs::path(work, "example")
  fs::dir_copy(pkg_file("example", mustWork = TRUE), journal_dir)
  writeLines(c("repository: TRUE", "journals: example"), fs::path(work, ".guri"))
  withr::local_dir(work)

  # 1. Default bilingual example: main = ES, translation = EN (AC01, AC02, AC03, AC05)
  res <- suppressMessages(
    guri_outputs(art_id = "art301", issue = "vol10num1", journal = "example",
                 verbose = FALSE, clean_files = TRUE, pdf = FALSE)
  )
  expect_true(isTRUE(unname(res["art301_free-kick"])))

  art_dir <- fs::path(journal_dir, "vol10num1", "art301_free-kick")
  expect_setequal(
    fs::path_file(fs::dir_ls(fs::path(art_dir, "_output"))),
    c("art301.html", "art301_EN.html", "art301.xml")
  )
  md_es <- paste(readLines(fs::path(art_dir, "_temp", "art301.md"), encoding = "UTF-8", warn = FALSE), collapse = "\n")
  md_en <- paste(readLines(fs::path(art_dir, "_temp", "art301_EN.md"), encoding = "UTF-8", warn = FALSE), collapse = "\n")
  expect_match(md_es, "p\\. 42", perl = TRUE)
  expect_match(md_en, "page 42", fixed = TRUE)

  html_es <- paste(readLines(fs::path(art_dir, "_output", "art301.html"), encoding = "UTF-8", warn = FALSE), collapse = "\n")
  html_en <- paste(readLines(fs::path(art_dir, "_output", "art301_EN.html"), encoding = "UTF-8", warn = FALSE), collapse = "\n")
  expect_match(html_es, 'lang="es', fixed = TRUE)
  expect_match(html_es, "<title>Ejecución de Tiros Libres en Fútbol</title>", fixed = TRUE)
  expect_match(html_es, "Referencias bibliográficas", fixed = TRUE)
  expect_match(html_es, "ref-90001", fixed = TRUE)
  expect_match(html_es, "Nota ilustrativa incluida en la versión en español", fixed = TRUE)
  expect_false(grepl("Illustrative footnote", html_es, fixed = TRUE))

  expect_match(html_en, 'lang="en"', fixed = TRUE)
  expect_match(html_en, "<title>Free Kicks in Football</title>", fixed = TRUE)
  expect_match(html_en, ">References<", fixed = TRUE)
  expect_match(html_en, "ref-90001", fixed = TRUE)
  expect_match(html_en, "Illustrative footnote included in the English translation", fixed = TRUE)
  expect_false(grepl("Nota ilustrativa", html_en, fixed = TRUE))

  xml_doc <- xml2::read_xml(fs::path(art_dir, "_output", "art301.xml"), options = "NONET")
  expect_match(xml2::xml_attr(xml_doc, "lang"), "^es")
  sub_node <- xml2::xml_find_first(xml_doc, "./sub-article")
  expect_equal(xml2::xml_attr(sub_node, "lang"), "en")
  expect_equal(xml2::xml_attr(sub_node, "id"), "s-en")
  expect_gte(length(xml2::xml_find_all(sub_node, ".//xref[@ref-type='bibr']")), 2L)
  expect_gte(length(xml2::xml_find_all(sub_node, ".//xref[@ref-type='fn']")), 1L)
  xsd <- Sys.getenv("GURI_TEST_JATS_XSD")
  if (nzchar(xsd)) {
    expect_true(xml2::xml_validate(xml_doc, xml2::read_xml(xsd)))
  }

  scielo_file <- guri_scielo(art_dir, "art301", prefix = "0001-2000-5423-10-1")
  scielo <- xml2::read_xml(scielo_file, options = "NONET")
  translation <- xml2::xml_find_first(scielo, "./sub-article")
  expect_equal(xml2::xml_attr(translation, "lang"), "en")
  expect_match(xml2::xml_text(xml2::xml_find_first(translation, "./front-stub//article-title")),
               "Free Kicks in Football", fixed = TRUE)
  expect_gt(nchar(xml2::xml_text(xml2::xml_find_first(translation, "./body"))), 0L)
  expect_length(xml2::xml_find_all(scielo, "./front//trans-title[@xml:lang='en'] |
                                   ./front//trans-abstract[@xml:lang='en'] |
                                   ./front//kwd-group[@xml:lang='en']"), 0L)
  expect_length(xml2::xml_find_all(translation, "./front-stub/kwd-group/kwd"), 3L)
  expect_identical(xml2::xml_attr(xml2::xml_find_first(translation, "./front-stub/kwd-group"), "lang"), "en")
  expect_identical(xml2::xml_attr(xml2::xml_find_all(scielo, "./back/fn-group/fn"), "id"), "fn1")
  expect_identical(xml2::xml_attr(xml2::xml_find_all(translation, "./back/fn-group/fn"), "id"), "en-fn1")
  expect_identical(xml2::xml_attr(xml2::xml_find_first(scielo, "./body//xref[@ref-type='fn']"), "rid"), "fn1")
  expect_identical(xml2::xml_attr(xml2::xml_find_first(translation, "./body//xref[@ref-type='fn']"), "rid"), "en-fn1")
  refs <- xml2::xml_attr(xml2::xml_find_all(translation, ".//xref[@ref-type='bibr']"), "rid")
  ids <- xml2::xml_attr(xml2::xml_find_all(scielo, "./back//ref"), "id")
  expect_gt(length(refs), 0L)
  expect_true(all(refs %in% ids))

  # 2. Reversed languages: main = EN, translation = ES (AC01)
  rev_dir <- fs::path(journal_dir, "vol10num1", "art303_reversed")
  fs::dir_create(rev_dir)
  fs::file_copy(fs::path(art_dir, "art301_EN.docx"), fs::path(rev_dir, "art303.docx"))
  fs::file_copy(fs::path(art_dir, "art301.docx"), fs::path(rev_dir, "art303_ES.docx"))
  fs::file_copy(fs::path(art_dir, "art301_credit.xlsx"), fs::path(rev_dir, "art303_credit.xlsx"))
  yml <- yaml::read_yaml(fs::path(art_dir, "art301.yaml"))
  yml$article$`elocation-id` <- "a303"
  yml$article$ojs_id <- 727L
  orig_meta <- yml$metadata
  yml$metadata <- yml$metadata_lang[[1]][c("title", "subtitle", "abstract", "keyword")]
  yml$metadata_lang <- list(c(list(lang = "es"), orig_meta))
  yml$customized <- list(`artic-lang` = "en")
  yaml::write_yaml(yml, fs::path(rev_dir, "art303.yaml"))

  res_rev <- suppressMessages(
    guri_outputs(art_id = "art303", issue = "vol10num1", journal = "example",
                 verbose = FALSE, clean_files = TRUE, pdf = FALSE)
  )
  expect_true(isTRUE(unname(res_rev["art303_reversed"])))
  expect_setequal(
    fs::path_file(fs::dir_ls(fs::path(rev_dir, "_output"))),
    c("art303.html", "art303_ES.html", "art303.xml")
  )
  rev_xml <- xml2::read_xml(fs::path(rev_dir, "_output", "art303.xml"), options = "NONET")
  expect_equal(xml2::xml_attr(rev_xml, "lang"), "en")
  expect_equal(xml2::xml_attr(xml2::xml_find_first(rev_xml, "./sub-article"), "lang"), "es")

  # 3. Error reporting in guri_outputs: unsupported code & missing metadata_lang (AC04)
  bad_code <- fs::path(journal_dir, "vol10num1", "art304_bad-code")
  fs::dir_create(bad_code)
  fs::file_copy(fs::path(art_dir, "art301.docx"), fs::path(bad_code, "art304.docx"))
  fs::file_copy(fs::path(art_dir, "art301_EN.docx"), fs::path(bad_code, "art304_RU.docx"))
  fs::file_copy(fs::path(art_dir, "art301.yaml"), fs::path(bad_code, "art304.yaml"))

  bad_meta <- fs::path(journal_dir, "vol10num1", "art305_missing-meta")
  fs::dir_create(bad_meta)
  fs::file_copy(fs::path(art_dir, "art301.docx"), fs::path(bad_meta, "art305.docx"))
  fs::file_copy(fs::path(art_dir, "art301_EN.docx"), fs::path(bad_meta, "art305_PT.docx"))
  fs::file_copy(fs::path(art_dir, "art301.yaml"), fs::path(bad_meta, "art305.yaml"))

  res_err <- suppressMessages(
    guri_outputs(art_id = c("art304", "art305"), issue = "vol10num1", journal = "example",
                 verbose = FALSE, clean_files = TRUE, pdf = FALSE)
  )
  expect_false(isTRUE(unname(res_err["art304_bad-code"])))
  expect_false(isTRUE(unname(res_err["art305_missing-meta"])))
})
