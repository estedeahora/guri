#' Convert a manuscript between formats.
#'
#' @description An internal wrapper for [guri_convert()] that reports progress
#' while generating the requested output.
#'
#' @inheritParams guri_article
#' @param output Format to generate: `md`, `jats`, `html`, `tex`,
#'   `crossref`, `AST` or `scielo`.
#' @param message Progress message for the conversion.
#' @param lang Optional uppercase ISO 639-1 code passed to [guri_convert()].
#'
#' @details
#' `guri_compile_pdf()` compiles the article's TeX file with LuaLaTeX.
#' `guri_to_crossref()` creates a deposit record using the DOI in the article's
#' Markdown metadata. `guri_biblio()` extracts bibliographic data from the DOCX.
#'
#' `guri_scielo()` generates the SciELO XML from Markdown and adds structured
#' references from the editorial JATS. `guri_redalyc()` adds missing
#' `mixed-citation` elements to a copy of the editorial JATS, matching
#' references by ID. Both write their XML to the article's `_temp/` folder.
#'
#' @return `guri_redalyc()` returns the path to the generated XML. The other
#'   functions return invisible `TRUE` on success. `guri_to_crossref()`
#'   returns invisible `FALSE` when the article has no DOI.

guri_to_format <- function(art_path, art_id, output, message, verbose = TRUE,
                           lang = NULL){
  if (!is.null(lang) && !is.na(lang)) {
    message <- stringr::str_replace(message, " \\(", paste0(" [", lang, "] ("))
  }

  cli_process_start(col_yellow(message))
  guri_convert(art_path = art_path, art_id = art_id,
               output = output, verbose = verbose,
               lang = lang)
  cli_process_done(msg_done = col_grey(message))

  invisible(TRUE)
}

#' @rdname guri_to_format

guri_to_md <- function(art_path, art_id, verbose = TRUE){
  translations <- .guri_list_translations(art_path, art_id)

  purrr::walk(translations, \(lang) {
    guri_to_format(
      art_path = art_path,
      art_id = paste0(art_id, "_", lang),
      output = "md_lang",
      message = "Creating translation markdown (docx -> md).",
      verbose = verbose,
      lang = lang
    )
  })

  guri_to_format(
    art_path = art_path,
    art_id = art_id,
    output = "md",
    message = "Creating markdown file (docx -> md).",
    verbose = verbose
  )
}

#' @rdname guri_to_format

guri_compile_pdf <- function(art_path, art_id){
  langs <- c(NA_character_, .guri_list_translations(art_path, art_id))

  proj_dir <- setwd(fs::path_wd(art_path))
  on.exit(setwd(proj_dir), add = TRUE)

  purrr::walk(langs, \(lang) {
    doc_id <- if (is.na(lang)) art_id else paste0(art_id, "_", lang)
    tag <- if (is.na(lang)) "" else paste0(" [", lang, "]")
    msg <- paste0("Compiling pdf file", tag, " (tex -> pdf).")

    cli_process_start(col_yellow(msg))
    tinytex::lualatex(fs::path(doc_id, ext = "tex"))
    cli_process_done(msg_done = col_grey(msg))
  })

  invisible(TRUE)
}

#' @rdname guri_to_format

guri_to_crossref <- function(art_path, art_id, verbose = TRUE) {

  is_doi <- fs::path(art_path, art_id, ext = "md") |>
    rmarkdown::yaml_front_matter() |>
    purrr::pluck("article") |>
    purrr::pluck("doi")

  if(is.null(is_doi)){
    if(verbose){
      ui_alert_info("There is no DOI present. Does not generate DOI register files for Crossref.")
    }
    return(invisible(F))
  }

  guri_to_format(art_path, art_id, output = "crossref",
                 message = "Creating crossref xml file (md -> xml-crossref).",
                 verbose = verbose)
}

#' @rdname guri_to_format
#'
#' @param bib_type Bibliography format, `csljson` or `biblatex`.
#'
guri_biblio <- function(art_path, art_id, bib_type = "csljson"){

  extension <- switch(as.character(bib_type),
    csljson = "json",
    biblatex = "bib",
    ui_abort("'bib_type' argument must be 'biblatex' or 'csljson'.")
  )

  file_input <- fs::path(art_id, ext = "docx")
  file_out <- fs::path(paste0(art_id, "_biblio"), ext = extension)

  message <- paste0("Creating biblio file (docx -> ", bib_type, ").")
  cli_process_start(col_yellow(message))

  rmarkdown::pandoc_convert(wd = fs::path_wd(art_path),
                            input = file_input,
                            from = "docx+citations",
                            output = file_out ,
                            to = bib_type)
  cli_process_done(msg_done = col_grey(message))

  invisible(TRUE)
}

#' @rdname guri_to_format
#'
#' @param prefix SciELO batch prefix used in the XML figure links.
#'
guri_scielo <- function(art_path, art_id, prefix){

  msg <- paste("Art.",
               fs::path_file(art_path) |>
                 stringr::str_replace_all("_", ": ") |>
                 stringr::str_replace_all("-", " ")
  )

  guri_to_format(art_path, art_id, output = "scielo",
                 message = msg,
                 verbose = FALSE)

  file_xml <- .guri_scielo_xml(art_path, art_id, prefix)

  return(invisible(file_xml))
}

#' Modifica el xml ./_temp/[art_id]_scielo.xml para cumplir con los requisitos de SciELO.
.guri_scielo_xml <- function(art_path, art_id, prefix, verbose = TRUE){

  file_output <- fs::path(art_path, "_temp", paste(art_id, "scielo", sep = "_"), ext = "xml")

  # 1. Cargar xml Scielo
  xml_scielo <- xml2::read_xml(file_output)

  # 2. Agregar el atributo 'fn-type' en las notas al pie y separar notas por <sub-article>
  if(verbose){
    ui_alert_info("Modified <fn> elements in the XML file.")
  }
  xml_scielo |>
    xml2::xml_find_all(".//back//fn-group//fn") |>
    xml2::xml_set_attr(attr = "fn-type", value = "other")
  .guri_scielo_split_footnotes(xml_scielo)

  # 3. Asignar el identificador electrónico de SciELO
  if(verbose){
    ui_alert_info("Modified <elocation-id> element in the XML file.")
  }

  scielo_id <- stringr::str_replace(art_id, "^art", "e")

  xml_scielo |>
    xml2::xml_find_all("./front/article-meta/elocation-id") |>
    xml2::xml_set_text(scielo_id)

  # 4. Alinear los enlaces a figuras con sus nombres en el lote
  if(verbose){
    ui_alert_info("Modified `href` attribute in <graphic> elements in the XML file.")
  }

  xml_scielo <- .xml_graphic(xml_scielo, prefix = prefix, art_id = scielo_id)

  # 5. Modificar referencias bibliográficas
  if(verbose){
    ui_alert_info("Modified <ref> elements to include <element-citation>.")
  }

  # Obtener ids de referencias en art[~]_scielo.xml
  id <- xml_scielo |>
    xml2::xml_find_all(".//back//ref") |>
    xml2::xml_attr("id")

  # Obtener referencias en xml-jats (<element-citation>)
  ref_jats <- fs::path(art_path, "_output", art_id, ext = "xml") |>
    xml2::read_xml() |>
    xml2::xml_find_all(".//back//ref")

  # Modificar attr publication-type
  #   journal <- article-journal
  #   book <- chapter
  #   confproc <- paper-conference
  #   confproc <- speech
  #   report <- document
  #   newspaper <- article-newspaper
  #   other <- standard, map, article-magazine, graphic

  purrr::map2(
    .x = c("article-journal", "chapter", "paper-conference", "speech",
           "document", "article-newspaper", "standard",
           "map", "article-magazine", "graphic", "interview"),
    .y = c("journal", "book", "confproc", "confproc",
           "report", "newspaper", "other",
           "other", "other", "other", "other"),
    function(.x, .y){
      ref_jats |>
        xml2::xml_find_all(
          paste0(".//element-citation[@publication-type='", .x, "']")
        ) |>
        xml2::xml_set_attr("publication-type", .y)
    }
  )

  # Ordenar las referencias del JATS por ID para copiarlas a su referencia en SciELO.
  ref_jats <- ref_jats[order(match(xml2::xml_attr(ref_jats, "id"), id))]

  if(!all(xml2::xml_attr(ref_jats, "id") == id)){
    ui_abort("EL ORDEN DE ID DEBERIAN SER IGUAL A XML-JATS")
  }

  # Añadir <element-citation> a <ref> en art[~]_scielo.xml
  purrr::walk2(xml2::xml_find_all(xml_scielo, ".//back//ref"),
               ref_jats,
               ~ xml2::xml_add_child(.x, xml2::xml_child(.y, "element-citation"))
  )

  # 6. Modificar attr publication-type para tesis
  if(verbose){
    ui_alert_info("Modified @product-type in <product> element for thesis.")
  }
  xml_scielo  |>
    xml2::xml_find_all(paste0(".//product[@product-type='thesis']")) |>
    xml2::xml_set_attr("product-type", "other")

  # 7. Agrupar las filas sueltas de las tablas
  xml_scielo |>
    xml2::xml_find_all(".//table[tr]") |>
    purrr::walk(.guri_scielo_group_table)

  # 8. Guardar archivo XML
  xml2::write_xml(xml_scielo, file = file_output)

  return(invisible(file_output))
}

.guri_scielo_split_footnotes <- function(xml_scielo) {
  subs <- xml2::xml_find_all(xml_scielo, "./sub-article")
  main_fg <- xml2::xml_find_first(xml_scielo, "./back/fn-group")
  if (length(subs) == 0L || inherits(main_fg, "xml_missing")) {
    return(invisible(NULL))
  }

  for (sub in subs) {
    sub_lang <- xml2::xml_attr(sub, "lang")
    if (is.na(sub_lang) || !nzchar(sub_lang)) {
      sub_lang <- xml2::xml_attr(sub, "id")
    }
    xrefs <- xml2::xml_find_all(sub, ".//xref[@ref-type='fn']")
    all_rids <- unique(xml2::xml_attr(xrefs, "rid"))
    main_ids <- xml2::xml_attr(xml2::xml_find_all(main_fg, "./fn"), "id")
    rids <- all_rids[all_rids %in% main_ids]
    if (length(rids) == 0L) next

    sub_back <- xml2::xml_find_first(sub, "./back")
    if (inherits(sub_back, "xml_missing")) {
      sub_back <- xml2::xml_add_child(sub, "back")
    }
    sub_fg <- xml2::xml_find_first(sub_back, "./fn-group")
    if (inherits(sub_fg, "xml_missing")) {
      sub_fg <- xml2::xml_add_child(sub_back, "fn-group")
    }

    for (k in seq_along(rids)) {
      old_id <- rids[k]
      new_id <- paste0(sub_lang, "-fn", k)
      label_txt <- as.character(k)

      fn_node <- xml2::xml_find_first(main_fg, paste0("./fn[@id='", old_id, "']"))
      xml2::xml_set_attr(fn_node, "id", new_id)
      fn_label <- xml2::xml_find_first(fn_node, "./label")
      if (!inherits(fn_label, "xml_missing")) {
        xml2::xml_set_text(fn_label, label_txt)
      }
      xml2::xml_add_child(sub_fg, fn_node)
      xml2::xml_remove(fn_node)

      matched <- xrefs[xml2::xml_attr(xrefs, "rid") == old_id]
      xml2::xml_set_attr(matched, "rid", new_id)
      xml2::xml_set_text(matched, label_txt)
    }
  }

  rem_fns <- xml2::xml_find_all(main_fg, "./fn")
  if (length(rem_fns) == 0L) {
    xml2::xml_remove(main_fg)
    return(invisible(NULL))
  }

  old_ids <- xml2::xml_attr(rem_fns, "id")
  new_ids <- paste0("fn", seq_along(rem_fns))
  main_xrefs <- xml2::xml_find_all(
    xml_scielo,
    "./front//xref[@ref-type='fn'] | ./body//xref[@ref-type='fn'] | ./back//xref[@ref-type='fn']"
  )
  idx <- match(xml2::xml_attr(main_xrefs, "rid"), old_ids)

  for (k in seq_along(rem_fns)) {
    xml2::xml_set_attr(rem_fns[[k]], "id", new_ids[k])
    fn_label <- xml2::xml_find_first(rem_fns[[k]], "./label")
    if (!inherits(fn_label, "xml_missing")) {
      xml2::xml_set_text(fn_label, as.character(k))
    }
  }
  valid <- !is.na(idx)
  if (any(valid)) {
    xml2::xml_set_attr(main_xrefs[valid], "rid", new_ids[idx[valid]])
    xml2::xml_set_text(main_xrefs[valid], as.character(idx[valid]))
  }

  invisible(NULL)
}

.guri_scielo_group_table <- function(table) {
  if (xml2::xml_find_lgl(table, "boolean(thead or tbody)")) {
    return(invisible(NULL))
  }

  rows <- xml2::xml_find_all(table, "./tr")
  # El encabezado abarca solo las primeras filas que tienen <th> y ningún <td>.
  is_header <- xml2::xml_find_lgl(rows, "boolean(th) and not(td)")
  first_body <- match(FALSE, is_header, nomatch = length(rows) + 1L)

  if (first_body > length(rows)) {
    ui_alert_warning("SciELO requires body rows in ", xml2::xml_path(table), ".")
    return(invisible(NULL))
  }

  body_rows <- rows[seq_along(rows) >= first_body]
  if (any(xml2::xml_find_lgl(body_rows, "boolean(th)"))) {
    ui_alert_warning("Review header cells in the body of ", xml2::xml_path(table),
                     " for SciELO.")
  }

  sections <- list(thead = rows[seq_len(first_body - 1L)], tbody = body_rows)
  purrr::iwalk(sections, function(section_rows, tag) {
    if (length(section_rows)) {
      section <- xml2::xml_add_sibling(section_rows[[1]], tag, .where = "before")
      purrr::walk(section_rows, function(row) xml2::xml_add_child(section, row))
      xml2::xml_remove(section_rows)
    }
  })
}

#' @rdname guri_to_format
#' @param file_prefix Redalyc article filename prefix, also used for its figure links.
guri_redalyc <- function(art_path, art_id, file_prefix){

  # 1. Cargar xml jats (sin mixed-citation)
  file_xml <- fs::path_abs(fs::path(art_path, "_output", art_id, ext = "xml"))
  if(!fs::file_exists(file_xml)){
    ui_abort("The JATS file does not exist: {.path ", file_xml, "}.")
  }
  xml_redalyc <- xml2::read_xml(file_xml, options = "NONET")

  # 2. Generar mixed-citation con pandoc.
  file_temp <- fs::file_temp(ext = "xml")
  rmarkdown::pandoc_convert(input = file_xml, from = "jats",
                            output = file_temp, to = "jats_publishing",
                            citeproc = TRUE, verbose = FALSE,
                            options = c("-s", "--ascii=true"))

  # 3. Modificar referencias bibliográficas (<ref>) para agregar <mixed-citation>
  xml_redalyc <- .guri_redalyc_citation(xml_redalyc, file_temp, id = art_id)

  # 4. Preparar los enlaces a las figuras del lote.
  xml_redalyc <- .xml_graphic(xml_redalyc, prefix = "",
                              art_id = file_prefix)

  # 5. Guardar el XML
  file_xml <- fs::path(art_path, "_temp", paste0(art_id, "_redalyc"), ext = "xml")
  xml2::write_xml(xml_redalyc, file_xml, options = character())

  return(file_xml)
}

#' Modifica el xml ./_temp/[art_id]_redalyc.xml para cumplir con los requisitos de Redalyc.
.guri_redalyc_citation <- function(xml_redalyc, file_temp, id){

  # a Obtener referencias en xml-redalyc (<ref>) (que no tienen <mixed-citation>).
  refs <- xml2::xml_find_all(xml_redalyc, ".//ref-list/ref[not(mixed-citation)]")
  if(length(refs) == 0){
    return(xml_redalyc)
  }

  # b Obtener referencias en xml-jats (<mixed-citation>), que se generaron con pandoc.
  ref_jats <- file_temp |>
    xml2::read_xml() |>
    xml2::xml_find_all(".//ref-list/ref[mixed-citation]")

  # c Emparejar citas por su ID y conservar las referencias del JATS.
  ref_id <- xml2::xml_attr(refs, "id")

  ref_pos <- match(ref_id, xml2::xml_attr(ref_jats, "id"))
  if(anyNA(ref_pos)){
    ui_abort("Redalyc (", id, "): could not generate mixed-citation for ",
             paste(ref_id[is.na(ref_pos)], collapse = ", "), ".")
  }

  # d Agregar <mixed-citation> a las referencias del Redalyc.
  mixed <- xml2::xml_find_first(ref_jats[ref_pos], "./mixed-citation")
  purrr::walk2(refs, mixed, xml2::xml_add_child)

  return(xml_redalyc)
}
