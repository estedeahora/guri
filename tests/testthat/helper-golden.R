# Herramientas de pruebas; no forman parte de la API del paquete.
golden_files <- function(path) {
  sort(list.files(path, pattern = "(\\.(md|tex|html|xml)|_AST\\.native)$",
                  recursive = TRUE, all.files = TRUE))
}

golden_hashes <- function(path, files) {
  stats::setNames(as.list(unname(tools::md5sum(file.path(path, files)))), files)
}

golden_same_hashes <- function(expected, actual) {
  # A manifest maps paths to hashes; locale-dependent path order is irrelevant.
  identical(expected[sort(names(expected), method = "radix")],
            actual[sort(names(actual), method = "radix")])
}

golden_copy <- function(from, to, files) {
  for (file in files) {
    target <- file.path(to, file)
    dir.create(dirname(target), recursive = TRUE, showWarnings = FALSE)
    if (!file.copy(file.path(from, file), target, overwrite = TRUE))
      stop("No se pudo copiar: ", file)
  }
}

golden_normalize_versions <- function(text, format) {
  version <- "[0-9]+(?:[.-][0-9]+)+"
  if (format == "html") {
    generator <- paste0(r"((?m)^( *<meta name="generator" content="pandoc ))",
                        version, r"(( & ~!guri_ ))", version, r"((?=" /> *$))")
    text <- gsub(generator, r"(\1<VERSION>\2<VERSION>)", text, perl = TRUE)
    credits <- paste0(
      r"((?m)^( *(?:<p>This documents were generated using|Este documento gue generado utilizando) \Q<a href="https://github.com/estedeahora/guri">~!guri_</a> \E))",
      version, r"((\Q (<a href="https://pandoc.org/">pandoc</a> \E))", version,
      r"((?=\)(?:\.<br/>|\.</p>) *$))")
    return(gsub(credits, r"(\1<VERSION>\2<VERSION>)", text, perl = TRUE))
  }
  if (format == "tex") {
    generator <- paste0(r"((?m)^( *pdfcreator=\{LaTeX via pandoc ))",
                        version, r"((\Q \& \textasciitilde!guri\_ \E))",
                        version, r"((?=\}\} *$))")
    return(gsub(generator, r"(\1<VERSION>\2<VERSION>)", text, perl = TRUE))
  }
  if (format == "xml") {
    generator <- paste0(
      r"((?m)^( *<custom-meta xlink:href="https://github.com/estedeahora/guri">\n *<meta-name>Conversion Vendor</meta-name>\n *<meta-value>guri ))",
      version, r"((?=</meta-value>\n *</custom-meta> *$))")
    return(gsub(generator, r"(\1<VERSION>)", text, perl = TRUE))
  }
  text
}

golden_normalize_native <- function(text) {
  quoted <- r"("(?:[^"\\]|\\.)*")"
  pair <- paste0("\\(\\s*", quoted, "\\s*,\\s*", quoted, "\\s*\\)")
  # Pandoc can reorder key-value pairs and wrap them differently in figure and table attributes.
  attrs <- paste0(r"(\(\s*"(FIG|TAB)_[^"]+"\s*,\s*\[\s*"\1"\s*\]\s*,\s*\[\s*)",
                  pair, "(?:\\s*,\\s*", pair, ")*\\s*\\]\\s*\\)")
  positions <- gregexpr(attrs, text, perl = TRUE)
  blocks <- regmatches(text, positions)[[1L]]
  regmatches(text, positions) <- list(vapply(blocks, function(block) {
    strings <- regmatches(block, gregexpr(quoted, block, perl = TRUE))[[1L]]
    keys <- strings[seq.int(3L, length(strings), by = 2L)]
    if (anyDuplicated(keys)) return(block)
    values <- strings[seq.int(4L, length(strings), by = 2L)]
    sorted <- order(keys, method = "radix")
    pairs <- paste0("( ", keys[sorted], " , ", values[sorted], " )")
    paste0("( ", strings[1L], " , [ ", strings[2L], " ] , [ ",
           paste(pairs, collapse = "\n      , "), " ] )")
  }, character(1)))
  text
}

golden_normalize <- function(file) {
  text <- readChar(file, nchars = file.info(file)$size, useBytes = TRUE)
  Encoding(text) <- "UTF-8"
  text <- sub("^\ufeff", "", text)
  text <- gsub("\r\n", "\n", text, fixed = TRUE)
  format <- tools::file_ext(file)
  if (format == "native") return(golden_normalize_native(text))
  if (endsWith(file, "_crossref.xml")) {
    text <- gsub(r"((?m)^(<timestamp>)[0-9]+(</timestamp>)$)", "\\1GENERATED_TIME\\2", text, perl = TRUE)
    return(sub(r"((?m)^(<doi_batch_id>[^<]*_)[0-9]+(</doi_batch_id>)$)",
               "\\1GENERATED_TIME\\2", text, perl = TRUE))
  }
  if (format != "md") return(golden_normalize_versions(text, format))
  final_newline <- endsWith(text, "\n")
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
  # Sólo el metadato técnico generado por guri, nunca rutas del contenido.
  if (length(lines) > 1L && lines[1] == "---") {
    end <- which(lines[-1] %in% c("---", "..."))[1] + 1L
    if (!is.na(end)) {
      header <- seq_len(end)
      lines[header] <- sub(r"(^(GURI_VERSION: +)[0-9]+(?:[.-][0-9]+)+( *)$)",
                           r"(\1<VERSION>\2)", lines[header], perl = TRUE)
      lines[header] <- sub("^config_path: .*[/\\\\]filters[\"']?$",
                           'config_path: "<GURI_FILTERS>"', lines[header])
    }
  }
  for (i in seq_along(lines)) {
    if (!grepl("^`{3,} \\{#(FIG_[^ ]+ \\.FIG|TAB_[^ ]+ \\.TAB)( |\\}).*\\}$", lines[i])) next
    prefix <- sub("^(\\x60+ \\{).*", "\\1", lines[i])
    inside <- substr(lines[i], nchar(prefix) + 1L, nchar(lines[i]) - 1L)
    # Atributos emitidos por Pandoc: conservar valores, clases y claves duplicadas.
    pattern <- '[^ =]+="(?:[^"\\\\]|\\\\.)*"|[^ ]+'
    tokens <- regmatches(inside, gregexpr(pattern, inside, perl = TRUE))[[1]]
    if (!identical(paste(tokens, collapse = " "), inside)) next
    kv <- grepl("^[^#.][^=]*=", tokens)
    keys <- sub("=.*", "", tokens[kv])
    if (anyDuplicated(keys)) next
    tokens[kv] <- tokens[kv][order(keys, method = "radix")]
    lines[i] <- paste0(prefix, paste(tokens, collapse = " "), "}")
  }
  paste0(paste(lines, collapse = "\n"), if (final_newline) "\n" else "")
}

golden_compare <- function(reference, actual) {
  old <- golden_files(reference)
  new <- golden_files(actual)
  files <- sort(union(old, new))
  status <- vapply(files, function(file) {
    if (!file %in% new) return("faltante")
    if (!file %in% old) return("nuevo")
    if (identical(golden_normalize(file.path(reference, file)),
                  golden_normalize(file.path(actual, file)))) "igual" else "cambió"
  }, character(1))
  data.frame(file = files, status = unname(status), stringsAsFactors = FALSE)
}

golden_inputs <- function(root) {
  base <- file.path(root, "inst", "files-pkg", "example")
  issue <- file.path(base, "vol10num1")
  articles <- sort(list.dirs(issue, recursive = FALSE, full.names = FALSE))
  articles <- articles[grepl("^art[0-9]{3}(_|$)", articles)]
  if (!length(articles)) stop("No se encontraron artículos en inst/files-pkg/example/vol10num1.")
  config <- list.files(file.path(base, "_config"), recursive = TRUE, all.files = TRUE)
  files <- c("_journal.yaml", if (length(config)) paste0("_config/", config),
             "vol10num1/_issue.yaml")
  for (article in articles) {
    rel <- list.files(file.path(issue, article), recursive = TRUE, all.files = TRUE)
    rel <- rel[!grepl("(^|/)(_output|_temp|_log)(/|$)", rel)]
    files <- c(files, file.path("vol10num1", article, rel))
  }
  files <- gsub("\\\\", "/", files)
  if (!all(file.exists(file.path(base, files)))) stop("Faltan entradas en inst/files-pkg/example.")
  list(path = base, files = sort(files), articles = articles)
}

golden_code <- function(root) {
  files <- c("DESCRIPTION",
    paste0("R/", list.files(file.path(root, "R"), recursive = TRUE)),
    paste0("inst/", list.files(file.path(root, "inst"), recursive = TRUE)),
    "tests/testthat/helper-golden.R", "tests/golden/run.R",
    if (file.exists(file.path(root, ".guri"))) ".guri")
  golden_hashes(root, sort(files))
}

golden_collect <- function(journal, articles, target, jats_schema = NULL) {
  required <- character()
  for (article in articles) {
    id <- sub("_.*", "", article)
    path <- file.path(journal, "vol10num1", article)
    appendices <- list.files(path, pattern = paste0("^", id, "_app[0-9]+\\.docx$"))
    trans_files <- list.files(path, pattern = paste0("^", id, "_[A-Z]{2}\\.docx$"))
    trans_ids <- sub("\\.docx$", "", trans_files)
    names <- c(paste0(id, c(".md", ".tex", ".html", ".xml", "_scielo.xml", "_AST.native")),
               as.vector(outer(trans_ids, c(".md", ".tex", ".html"), paste0)),
               sub("\\.docx$", ".md", appendices))
    md <- file.path(path, "_temp", paste0(id, ".md"))
    if (file.exists(md) && !is.null(rmarkdown::yaml_front_matter(md)$article$doi))
      names <- c(names, paste0(id, "_crossref.xml"))
    required <- c(required, file.path("vol10num1", article, names))
    for (dir in c("_temp", "_output")) {
      pattern <- if (dir == "_temp") "(\\.(md|tex)|_(crossref|scielo)\\.xml|_AST\\.native)$" else "\\.(html|xml)$"
      generated <- list.files(file.path(path, dir), pattern = pattern)
      for (file in generated) {
        dest <- file.path(target, "vol10num1", article, file)
        dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
        if (!file.copy(file.path(path, dir, file), dest)) stop("No se pudo recoger: ", file)
      }
    }
  }
  missing <- setdiff(gsub("\\\\", "/", required), golden_files(target))
  if (length(missing)) stop("Productos faltantes: ", paste(missing, collapse = ", "))
  for (file in golden_files(target)) {
    if (file.info(file.path(target, file))$size == 0) stop("Producto vacío: ", file)
    if (grepl("\\.xml$", file)) {
      xml <- xml2::read_xml(file.path(target, file), options = "NONET")
      expected <- if (endsWith(file, "_crossref.xml")) "doi_batch" else "article"
      if (xml2::xml_name(xml) != expected)
        stop("Raíz XML inesperada en ", file, ". Se esperaba: ", expected)
      scielo <- endsWith(file, "_scielo.xml")
      if (scielo && !identical(xml2::xml_attr(xml, "specific-use"), "sps-1.9"))
        stop("Perfil SciELO inesperado en ", file, ". Se esperaba sps-1.9.")
      if (expected == "article" && !scielo && !is.null(jats_schema)) {
        valid <- xml2::xml_validate(xml, jats_schema)
        if (!isTRUE(valid))
          stop("XML fuera del esquema JATS (", file, ").\n",
               paste(attr(valid, "errors"), collapse = "\n"), call. = FALSE)
      }
    }
  }
}

golden_report <- function(reference, actual, run, approved, jats_xsd = NULL, pdf = FALSE) {
  table <- golden_compare(reference, actual)
  review <- file.path(run, "review")
  for (file in table$file) {
    for (side in c("reference", "actual")) {
      source <- file.path(if (side == "reference") reference else actual, file)
      if (!file.exists(source)) next
      target <- file.path(review, side, file)
      dir.create(dirname(target), recursive = TRUE, showWarnings = FALSE)
      writeChar(golden_normalize(source), target, eos = NULL, useBytes = TRUE)
    }
    if (table$status[table$file == file] == "cambió") {
      old <- strsplit(golden_normalize(file.path(reference, file)), "\n")[[1]]
      new <- strsplit(golden_normalize(file.path(actual, file)), "\n")[[1]]
      diff <- waldo::compare(old, new, x_arg = "Referencia", y_arg = "Nuevo",
                             max_diffs = Inf)
      writeLines(as.character(diff), file.path(review, "actual", paste0(file, ".diff")),
                 useBytes = TRUE)
    }
  }
  status <- if (!approved) "REFERENCIA PENDIENTE DE APROBACIÓN" else
    if (all(table$status == "igual")) "SIN DIFERENCIAS" else "DIFERENCIAS"
  writeLines(c("---", "title: Comparación de productos de example",
    paste0("date: '", format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"), "'"),
    "author: guri golden", "tipo: resultado", "---", "", paste("#", status), "",
    "Generación: guri::guri_outputs() y guri_scielo() sobre una copia de example.",
    "Se comparan MD, LaTeX, HTML, JATS, SciELO, Crossref y AST.",
    if (pdf) "Se verificó la compilación de los PDF." else "Se omitió la compilación de los PDF.",
    if (is.null(jats_xsd)) "JATS: se comprobó la lectura del XML y su elemento raíz." else
      paste0("Los XML generados pasaron la validación JATS con ", jats_xsd, "."),
    "",
    "Esta comparación editorial es independiente de las pruebas unitarias.", "",
    "| Archivo | Resultado |", "| --- | --- |",
    paste0("| ", table$file, " | ", table$status, " |"), "",
    "Las copias normalizadas están en review/reference y review/actual.",
    "Los archivos .diff detallan las diferencias tras normalizar. Los productos originales están en actual.",
    "Un resultado igual con referencia pendiente no constituye una prueba aprobada."),
    file.path(run, "report.md"), useBytes = TRUE)
  table
}

golden_run <- function(root = getwd(), pandoc_dir = Sys.getenv("GURI_TEST_PANDOC", ""),
                       load_source = TRUE, jats_xsd = Sys.getenv("GURI_TEST_JATS_XSD", ""),
                       pdf = FALSE) {
  root <- normalizePath(root, winslash = "/", mustWork = TRUE)
  if (nzchar(pandoc_dir)) {
    pandoc_dir <- normalizePath(pandoc_dir, winslash = "/", mustWork = TRUE)
    withr::local_envvar(RSTUDIO_PANDOC = pandoc_dir)
  }
  jats_schema <- if (nzchar(jats_xsd))
    xml2::read_xml(normalizePath(jats_xsd, winslash = "/", mustWork = TRUE), options = "NONET")
  input <- golden_inputs(root)
  if (load_source) pkgload::load_all(root, quiet = TRUE, helpers = FALSE)
  required <- get("pandoc_req", asNamespace("guri"))
  base <- file.path(root, "tests", "golden")
  dir.create(file.path(base, "runs"), recursive = TRUE, showWarnings = FALSE)
  run <- tempfile(paste0(format(Sys.time(), "%Y%m%d-%H%M%S"), "-"),
                  tmpdir = file.path(base, "runs"))
  dir.create(run)
  journal <- file.path(run, "example")
  dir.create(file.path(journal, "_config"), recursive = TRUE)
  golden_copy(input$path, journal, input$files)
  if (file.exists(file.path(root, ".guri"))) golden_copy(root, run, ".guri")
  manifest <- list(schema = 1L, complete = FALSE,
    time = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
    r = R.version.string, pandoc = required,
    package = as.character(utils::packageVersion("guri")),
    entrypoint = "guri::guri_outputs",
    arguments = list(art_id = "all", issue = "vol10num1", journal = "example",
                     verbose = TRUE, clean_files = TRUE),
    inputs = golden_hashes(input$path, input$files),
    code = golden_code(root))
  if (!pdf) manifest$arguments$pdf <- FALSE
  if (!is.null(jats_schema)) manifest$jats_xsd <- basename(jats_xsd)
  manifest_path <- file.path(run, "run.yaml")
  yaml::write_yaml(manifest, manifest_path)
  withr::local_dir(run)
  log <- file(file.path(run, "generation.log"), open = "wt", encoding = "UTF-8")
  on.exit(close(log), add = TRUE)
  error <- tryCatch({
    success <- withr::with_output_sink(log, withr::with_message_sink(log, {
      cat("Entrada: guri::guri_outputs\n")
      print(manifest$arguments)
      do.call(guri::guri_outputs, manifest$arguments)
    }))
    manifest$success <- as.list(success)
    if (length(success) != length(input$articles) || !all(success) ||
        !setequal(names(success), input$articles))
      stop("guri_outputs no completó todos los artículos; revisar generation.log.")
    pdfs <- unlist(lapply(input$articles, function(article) {
      id <- sub("_.*", "", article)
      trans <- sub("\\.docx$", "", list.files(file.path(journal, "vol10num1", article),
                                              pattern = paste0("^", id, "_[A-Z]{2}\\.docx$")))
      file.path("vol10num1", article, "_output", paste0(c(id, trans), ".pdf"))
    }), use.names = FALSE)
    pdf_paths <- file.path(journal, pdfs)
    if (pdf) {
      if (any(!file.exists(pdf_paths)) || any(file.size(pdf_paths) == 0))
        stop("Faltan PDF de la ejecución de guri_outputs.")
      manifest$pdfs <- golden_hashes(journal, pdfs)
    } else if (any(file.exists(pdf_paths))) {
      stop("guri_outputs generó PDF con pdf = FALSE.")
    }
    previous_pandoc <- rmarkdown::find_pandoc()
    if (previous_pandoc$version != required) {
      on.exit(rmarkdown::find_pandoc(dir = previous_pandoc$dir, cache = FALSE), add = TRUE)
      guri:::guri_select_pandoc()
    }
    journal_meta <- yaml::read_yaml(file.path(journal, "_journal.yaml"), readLines.warn = FALSE)$journal
    issue_meta <- yaml::read_yaml(file.path(journal, "vol10num1", "_issue.yaml"), readLines.warn = FALSE)
    prefix <- paste(journal_meta$eissn, journal_meta$scielo,
                    issue_meta$volume, issue_meta$issue, sep = "-")
    withr::with_output_sink(log, withr::with_message_sink(log, {
      cat("Salida SciELO: guri:::guri_scielo\n")
      for (article in input$articles) {
        guri:::guri_scielo(file.path(journal, "vol10num1", article),
                         sub("_.*", "", article), prefix)
      }
    }))
    golden_collect(journal, input$articles, file.path(run, "actual"), jats_schema)
    if (!golden_same_hashes(manifest$inputs,
                   golden_hashes(input$path, input$files)))
      stop("Las entradas originales cambiaron durante la prueba.")
    NULL
  }, error = function(e) conditionMessage(e))
  if (!is.null(error)) {
    manifest$error <- error
    yaml::write_yaml(manifest, manifest_path)
    stop("Generación incompleta: ", error, "\nEvidencia: ", run)
  }
  manifest$complete <- TRUE
  manifest$outputs <- golden_hashes(file.path(run, "actual"),
                                    golden_files(file.path(run, "actual")))
  yaml::write_yaml(manifest, manifest_path)
  ref <- yaml::read_yaml(file.path(base, "reference.yaml"))
  if (!golden_same_hashes(ref$files, golden_hashes(file.path(base, "reference"),
                                         golden_files(file.path(base, "reference")))))
    stop("La referencia no coincide con reference.yaml; revisar antes de comparar.")
  approved <- isTRUE(ref$approved)
  table <- golden_report(file.path(base, "reference"), file.path(run, "actual"),
                          run, approved, jats_xsd = manifest$jats_xsd, pdf = pdf)
  status <- if (!approved) 2L else if (all(table$status == "igual")) 0L else 1L
  message("Resultado: ", basename(run), "; código ", status,
          ". Informe: ", file.path(run, "report.md"))
  invisible(list(id = basename(run), path = run, status = status, comparison = table))
}

golden_accept <- function(run_id, reviewer, reason, root = getwd()) {
  if (!grepl("^[a-zA-Z0-9_-]+$", run_id)) stop("ID de ejecución inválido.")
  if (!nzchar(trimws(reviewer)) || !nzchar(trimws(reason)))
    stop("Indicar quién aprueba y el motivo.")
  root <- normalizePath(root, winslash = "/", mustWork = TRUE)
  base <- file.path(root, "tests", "golden")
  run <- file.path(base, "runs", run_id)
  manifest <- yaml::read_yaml(file.path(run, "run.yaml"))
  actual <- file.path(run, "actual")
  if (!isTRUE(manifest$complete)) stop("No se puede aprobar una generación incompleta.")
  if (!golden_same_hashes(manifest$outputs, golden_hashes(actual, golden_files(actual))))
    stop("Los productos de la ejecución cambiaron; volver a generar.")
  inputs <- golden_inputs(root)
  if (!golden_same_hashes(manifest$inputs,
                 golden_hashes(inputs$path, inputs$files)) ||
      !golden_same_hashes(manifest$code, golden_code(root)))
    stop("El código o las entradas cambiaron; volver a generar y revisar.")
  reference <- file.path(base, "reference")
  comparison <- golden_compare(reference, actual)
  replace <- comparison$file[comparison$status %in% c("nuevo", "cambió")]
  stale <- comparison$file[comparison$status == "faltante"]
  golden_copy(actual, reference, replace)
  if (length(stale)) unlink(file.path(reference, stale))
  ref <- list(schema = 1L, approved = TRUE,
    approved_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
    reviewer = reviewer, reason = reason, run = run_id,
    toolchain = manifest[c("r", "pandoc", "package")],
    inputs = manifest$inputs, code = manifest$code,
    files = golden_hashes(reference, golden_files(reference)))
  yaml::write_yaml(ref, file.path(base, "reference.yaml"))
  message("Referencia actualizada explícitamente. Revisar y registrar su diff en Git.")
  invisible(ref)
}
