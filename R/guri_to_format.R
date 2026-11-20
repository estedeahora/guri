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

  proj_dir <- setwd(fs::path(fs::path_wd(), art_path))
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

  rmarkdown::pandoc_convert(wd = file.path(getwd(), art_path),
                            input = file_input,
                            from = "docx+citations",
                            output = file_out ,
                            to = bib_type)
  cli_process_done(msg_done = col_grey(message))

  invisible(TRUE)
}

