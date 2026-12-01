test_that("la comparación distingue cambios, faltantes y archivos nuevos", {
  ref <- withr::local_tempdir()
  out <- withr::local_tempdir()
  writeLines("texto", file.path(ref, "igual.md"))
  writeLines("texto", file.path(out, "igual.md"))
  writeLines("antes", file.path(ref, "cambio.tex"))
  writeLines("después", file.path(out, "cambio.tex"))
  writeLines("<article/>", file.path(ref, "falta.xml"))
  writeLines("<html/>", file.path(out, "nuevo.html"))
  result <- golden_compare(ref, out)
  expect_identical(stats::setNames(result$status, result$file),
    c("cambio.tex" = "cambió", "falta.xml" = "faltante",
      "igual.md" = "igual", "nuevo.html" = "nuevo"))
})

test_that("la normalización de Markdown sólo elimina ruido conocido", {
  path <- withr::local_tempdir()
  a <- file.path(path, "a.md")
  b <- file.path(path, "b.md")
  prefix <- "``` {#FIG_01 .FIG "
  first <- paste0(prefix, 'title="Una \\"cita\\"" note="nota" source="autor"}')
  second <- paste0(prefix, 'source="autor" title="Una \\"cita\\"" note="nota"}')
  writeBin(charToRaw(paste0('---\r\nconfig_path: "C:/uno/filters"\r\n---\r\n', first, "\r\n")), a)
  writeBin(charToRaw(paste0('---\nconfig_path: "/otro/filters"\n---\n', second, "\n")), b)
  expect_identical(golden_normalize(a), golden_normalize(b))
  writeLines(sub('source="autor"', 'source="otro autor"', second, fixed = TRUE), b)
  expect_false(identical(golden_normalize(a), golden_normalize(b)))
  for (pair in list(c("pandoc 3.4", "pandoc 3.5"),
                    c("![x](float/A.png)", "![x](float/B.png)"),
                    c("una palabra", "unapalabra"),
                    c("::: {.FIG .otra}", "::: {.otra .FIG}"),
                    c("<p>una <italic>palabra</italic></p>",
                      "<p>una<italic>palabra</italic></p>"))) {
    writeLines(pair[1], a)
    writeLines(pair[2], b)
    expect_false(identical(golden_normalize(a), golden_normalize(b)))
  }
})

test_that("sólo se toleran versiones en los campos del generador", {
  ref <- withr::local_tempdir()
  out <- withr::local_tempdir()
  products <- list(
    "art101.md" = c("---", "GURI_VERSION: 1.0.0", "---",
                    "Marcus Tullius Cicero [-@27676]."),
    "art101.html" = c(
      '<meta name="generator" content="pandoc 3.4 & ~!guri_ 1.0.0" />',
      '<p>This documents were generated using <a href="https://github.com/estedeahora/guri">~!guri_</a> 1.0.0 (<a href="https://pandoc.org/">pandoc</a> 3.4).<br/>',
      'Este documento gue generado utilizando <a href="https://github.com/estedeahora/guri">~!guri_</a> 1.0.0 (<a href="https://pandoc.org/">pandoc</a> 3.4).</p>',
      '<p>El artículo estudia la versión 1.0.0.</p>'),
    "art101.tex" = r"(pdfcreator={LaTeX via pandoc 3.4 \& \textasciitilde!guri\_ 1.0.0}})",
    "art101.xml" = c('<custom-meta xlink:href="https://github.com/estedeahora/guri">',
                     '<meta-name>Conversion Vendor</meta-name>',
                     '<meta-value>guri 1.0.0</meta-value>', '</custom-meta>',
                     '<p>El artículo estudia guri 1.0.0.</p>')
  )
  for (file in names(products)) {
    original <- products[[file]]
    updated <- gsub("1.0.0", "1.0.0.9000", original, fixed = TRUE)
    updated <- gsub("3.4", "3.5", updated, fixed = TRUE)
    if (tools::file_ext(file) %in% c("html", "xml"))
      updated[length(updated)] <- original[length(original)]
    writeLines(original, file.path(ref, file))
    writeLines(updated, file.path(out, file))
  }
  expect_true(all(golden_compare(ref, out)$status == "igual"))

  md <- file.path(out, "art101.md")
  changed <- readLines(md)
  changed[4] <- paste0(changed[4], " Añadido [@otra-cita].")
  writeLines(changed, md)
  html <- file.path(out, "art101.html")
  changed <- readLines(html)
  changed[4] <- sub("1.0.0", "1.1.0", changed[4], fixed = TRUE)
  writeLines(changed, html)
  xml <- file.path(out, "art101.xml")
  changed <- readLines(xml)
  changed[2] <- "<meta-name>Otra propiedad</meta-name>"
  writeLines(changed, xml)
  comparison <- golden_compare(ref, out)
  expect_setequal(comparison$file[comparison$status == "cambió"],
                  c("art101.md", "art101.html", "art101.xml"))
})

test_that("una referencia pendiente no se aprueba ni se reemplaza", {
  ref <- withr::local_tempdir()
  actual <- withr::local_tempdir()
  run <- withr::local_tempdir()
  writeLines("texto", file.path(ref, "a.md"))
  writeLines("texto", file.path(actual, "a.md"))
  before <- tools::md5sum(file.path(ref, "a.md"))
  result <- golden_report(ref, actual, run, approved = FALSE)
  expect_identical(result$status, "igual")
  expect_match(paste(readLines(file.path(run, "report.md")), collapse = "\n"),
               "PENDIENTE DE APROBACIÓN")
  expect_identical(tools::md5sum(file.path(ref, "a.md")), before)
})

test_that("no se puede aceptar una ejecución incompleta", {
  root <- withr::local_tempdir()
  run <- file.path(root, "tests", "golden", "runs", "incompleta")
  dir.create(run, recursive = TRUE)
  yaml::write_yaml(list(complete = FALSE), file.path(run, "run.yaml"))
  expect_error(golden_accept("incompleta", "QA", "revisión", root), "incompleta")
  expect_error(golden_accept("../otro", "QA", "revisión", root), "inválido")
})

test_that("la aceptación exige productos y entradas vigentes, y registra la decisión", {
  root <- withr::local_tempdir()
  fixture <- c("DESCRIPTION", "R/model.R", "inst/recurso.txt",
    "tests/testthat/helper-golden.R", "tests/golden/run.R",
    "inst/files-pkg/example/_journal.yaml", "inst/files-pkg/example/vol10num1/_issue.yaml",
    "inst/files-pkg/example/vol10num1/art101_caso/art101.docx",
    "tests/golden/reference/anterior.md",
    "tests/golden/runs/caso/actual/nuevo.md")
  for (file in fixture) {
    dir.create(dirname(file.path(root, file)), recursive = TRUE, showWarnings = FALSE)
    writeLines(file, file.path(root, file))
  }
  base <- file.path(root, "tests/golden")
  actual <- file.path(base, "runs/caso/actual")
  crossref <- "sin_cambios_crossref.xml"
  reference_xml <- file.path(base, "reference", crossref)
  writeLines(c("<doi_batch><head>", "<timestamp>123</timestamp>", "</head></doi_batch>"), reference_xml)
  writeLines(c("<doi_batch><head>", "<timestamp>456</timestamp>", "</head></doi_batch>"),
             file.path(actual, crossref))
  reference_hash <- tools::md5sum(reference_xml)
  input <- golden_inputs(root)
  manifest <- list(complete = TRUE, r = R.version.string,
    pandoc = "3.5", package = "1.0.0", inputs = golden_hashes(input$path, input$files),
    code = golden_code(root), outputs = golden_hashes(actual, golden_files(actual)))
  yaml::write_yaml(manifest, file.path(base, "runs/caso/run.yaml"))
  writeLines("alterado", file.path(actual, "nuevo.md"))
  expect_error(golden_accept("caso", "QA", "revisado", root), "productos")
  writeLines("tests/golden/runs/caso/actual/nuevo.md", file.path(actual, "nuevo.md"))
  writeLines("entrada cambiada", file.path(root, input_path <- paste0("inst/files-pkg/example/", input$files[1])))
  expect_error(golden_accept("caso", "QA", "revisado", root), "entradas")
  writeLines(input_path, file.path(root, input_path))
  golden_accept("caso", "QA", "revisado", root)
  accepted <- yaml::read_yaml(file.path(base, "reference.yaml"))
  expect_true(accepted$approved)
  expect_identical(accepted$reviewer, "QA")
  expect_setequal(golden_files(file.path(base, "reference")), c("nuevo.md", crossref))
  expect_identical(tools::md5sum(reference_xml), reference_hash)
  expect_identical(readLines(file.path(base, "reference/nuevo.md")),
                   readLines(file.path(actual, "nuevo.md")))
})

test_that("la prueba usa sus entradas y excluye productos aunque exista otra revista en raíz", {
  root <- withr::local_tempdir()
  fixture <- c("inst/files-pkg/example/_journal.yaml",
    "inst/files-pkg/example/vol10num1/_issue.yaml",
    "inst/files-pkg/example/vol10num1/art101_caso/art101.docx",
    "inst/files-pkg/example/vol10num1/art101_caso/art101.yaml",
    "inst/files-pkg/example/vol10num1/art101_caso/float/TAB_01.html",
    "inst/files-pkg/example/vol10num1/art101_caso/float/TAB_01.tex",
    "inst/files-pkg/example/vol10num1/art101_caso/_temp/art101.md",
    "inst/files-pkg/example/vol10num1/art101_caso/_output/art101.xml",
    "example/vol10num1/art999_otro/art999.docx")
  for (file in fixture) {
    dir.create(dirname(file.path(root, file)), recursive = TRUE, showWarnings = FALSE)
    writeLines(file, file.path(root, file))
  }
  input <- golden_inputs(root)
  expect_identical(input$articles, "art101_caso")
  expect_setequal(input$files, c("_journal.yaml", "vol10num1/_issue.yaml",
    "vol10num1/art101_caso/art101.docx", "vol10num1/art101_caso/art101.yaml",
    "vol10num1/art101_caso/float/TAB_01.html",
    "vol10num1/art101_caso/float/TAB_01.tex"))
  expect_true(all(file.exists(file.path(input$path, input$files))))
})

test_that("Crossref tolera las marcas generadas y detecta cambios editoriales", {
  ref <- withr::local_tempdir()
  out <- withr::local_tempdir()
  name <- "art101_crossref.xml"
  original <- c("<doi_batch><head>", "<doi_batch_id>revista_123</doi_batch_id>",
                "<timestamp>123</timestamp>", "</head><body>", "<doi>10.1234/123</doi>",
                "<timestamp>123</timestamp>", "</body></doi_batch>")
  newer <- original
  newer[c(2, 3, 6)] <- sub("123", "456", newer[c(2, 3, 6)], fixed = TRUE)
  writeLines(original, file.path(ref, name))
  writeLines(newer, file.path(out, name))
  expect_identical(golden_compare(ref, out)$status, "igual")

  newer[5] <- "<doi>10.1234/456</doi>"
  writeLines(newer, file.path(out, name))
  expect_identical(golden_compare(ref, out)$status, "cambió")
})

test_that("el AST ignora el orden de atributos y detecta cambios de estructura", {
  ref <- withr::local_tempdir()
  out <- withr::local_tempdir()
  name <- "art101_AST.native"
  base <- 'Div ( "FIG_01" , [ "FIG" ] , [ ( "note" , "" ), ( "source" , "autor" ) ] )'
  reordered <- c('Div ( "FIG_01"', ' , [ "FIG" ]',
                 ' , [ ( "source" , "autor" ), ( "note" , "" ) ] )')
  writeLines(c(base, "[ Para [ Str \"Texto\" ] ]"), file.path(ref, name))
  writeLines(c(reordered, "[ Para [ Str \"Texto\" ] ]"), file.path(out, name))
  expect_identical(golden_compare(ref, out)$status, "igual")

  writeLines(c(reordered, "[ BlockQuote [ Para [ Str \"Texto\" ] ] ]"), file.path(out, name))
  expect_identical(golden_compare(ref, out)$status, "cambió")
  writeLines(c(sub("autor", "otra fuente", reordered, fixed = TRUE),
               "[ Para [ Str \"Texto\" ] ]"), file.path(out, name))
  expect_identical(golden_compare(ref, out)$status, "cambió")
})


test_that("las huellas se verifican por ruta, aunque se enumeren en otro orden", {
  hashes <- list("art101_AST.native" = "hash1", "art101_app1.md" = "hash2")
  expect_true(golden_same_hashes(hashes, rev(hashes)))
  expect_false(golden_same_hashes(hashes, hashes[-1]))
  expect_false(golden_same_hashes(hashes, list("art101_AST.native" = "otro",
                                             "art101_app1.md" = "hash2")))
})
