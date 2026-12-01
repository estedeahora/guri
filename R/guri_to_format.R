#' Convert a manuscript between formats.
#'
#' @description An internal wrapper for [guri_convert()] that reports progress
#' while generating the requested output.
#'
#' @inheritParams guri_article
#' @param output Format to generate: `md`, `jats`, `html`, `tex`,
#'   `crossref` or `AST`.
#' @param message Progress message for the conversion.
#' @return Invisible `TRUE` on success. Crossref returns invisible `FALSE`
#'   when the article has no DOI.

guri_to_format <- function(art_path, art_id, output, message, verbose = TRUE){
  cli_process_start(col_yellow(message))
  guri_convert(art_path = art_path, art_id = art_id,
               output = output, verbose = verbose)
  cli_process_done(msg_done = col_grey(message))

  invisible(TRUE)
}

#' @rdname guri_to_format

guri_compile_pdf <- function(art_path, art_id){

  proj_dir <- setwd(fs::path_wd(art_path))
  on.exit(setwd(proj_dir), add = TRUE)

  cli_process_start(col_yellow("Compiling pdf file (tex -> pdf)."))
  tinytex::lualatex(fs::path(art_id, ext = "tex"))
  cli_process_done(msg_done = col_grey("Compiling pdf file (tex -> pdf)."))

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

# Genera archivo con bibliografia (en biblatex o csljson)

#' @rdname guri_to_format
#'
#' @param bib_type Bibliography format, `csljson` or `biblatex`.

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

guri_scielo <- function(art_path, art_id, fig_prefix){

  msg <- paste("Art.",
               fs::path_file(art_path) |>
                 stringr::str_replace_all("_", ": ") |>
                 stringr::str_replace_all("-", " ")
  )

  guri_to_format(art_path, art_id, output = "scielo",
                 message = msg,
                 verbose = FALSE)

  .guri_scielo_xml(art_path, art_id, fig_prefix)
}


### Modificar el archivo XML
.guri_scielo_xml <- function(art_path, art_id, fig_prefix, verbose = TRUE){

  file_output <- fs::path(art_path, "_temp", paste(art_id, "scielo", sep = "_"), ext = "xml")

  # 1. Cargar xml Scielo
  xml_scielo <- xml2::read_xml(file_output)

  # 2. Agregar el atributo 'fn-type' en las notas al pie
  if(verbose){
    ui_alert_info("Modified <fn> elements in the XML file.")
  }
  xml_scielo |>
    xml2::xml_find_all(".//back//fn-group//fn") |>
    xml2::xml_set_attr(attr = "fn-type", value = "other")

  # 3. Alinear el identificador electrónico y los enlaces de figuras con el lote
  if(verbose){
    guri:::ui_alert_info("Modified <elocation-id> element in the XML file.")
  }

  scielo_id <- stringr::str_replace(art_id, "^art", "e")
  
  xml_scielo |>
    xml2::xml_find_all("./front/article-meta/elocation-id") |>
    xml2::xml_set_text(scielo_id)

  # 4. Modificar atributo xlink:href en fig > graphic
  if(verbose){
    guri:::ui_alert_info("Modified `href` attribute in <graphic> elements in the XML file.")
  }

  graphic_element <- xml_scielo |> xml2::xml_find_all(".//body//fig//graphic")

  new_attr <- paste(fig_prefix,
                    scielo_id,
                    xml2::xml_attr(graphic_element, "href"),
                    sep = "-")

  graphic_element |> xml2::xml_set_attr(attr = "xlink:href", value = new_attr)

  # 5. Modificar referencias bibliográficas
  if(verbose){
    guri:::ui_alert_info("Modified <ref> elements to include <element-citation>.")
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
  #   confproc <- speech                HACER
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

  # ordenar ref_jats según id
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
    guri:::ui_alert_info("Modified @product-type in <product> element for thesis.")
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

  invisible(T)
}

.guri_scielo_group_table <- function(table) {
  if (xml2::xml_find_lgl(table, "boolean(thead or tbody)")) {
    return(invisible(NULL))
  }

  rows <- xml2::xml_find_all(table, "./tr")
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
