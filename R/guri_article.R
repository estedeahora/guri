#' Generate the output files for individual article.
#'
#' @param art_path A string with the path to the article folder.
#' @param art_dir A string with the article folder name.
#' @param art_id A string with the article id.
#' @param pdf Logical. Compile the generated TeX file to PDF (default `TRUE`).
#'
#' @inheritParams guri_outputs
#'
#' @return Invisible TRUE.

guri_article <- function(art_path, art_dir, art_id,
                         verbose = TRUE, clean_files = TRUE, pdf = TRUE){

  title <- art_dir |> stringr::str_replace_all("_", ": ") |> stringr::str_replace_all("-", " ")
  cli_h1(col_green(paste0("Article ", title)))

  art_path <- fs::path_rel(art_path)

  # CHECK: arguments
  if(length(art_path) != 1 || length(art_dir) != 1 || length(art_id) != 1 ){
    ui_abort("'art_path', 'art_dir' and 'art_id' must be length() == 1.")
  }

  # CHECK: mandatory article files and folders
  art_files <- paste0(art_id, c(".docx", ".yaml"))

  if(!fs::dir_exists(art_path)){
    ui_abort("The specified article folder does not exist: ",
             "{.path ", art_path, "}.")
  }else if(!all(fs::file_exists(fs::path(art_path, art_files)))){
    ui_abort("It is necessary that ",
             paste0(paste0("'", art_files, "' "), collapse = "and "),
             "exist in the specified folder.")
  }

  # art[~]_CREDIT.xlsx -> to -> art[~]_CREDIT.csv
  CREDIT_to_CSV(art_path = art_path, art_id = art_id, verbose = verbose)

  # Check float directory
  if(verbose && !fs::dir_exists(fs::path(art_path, "float")) ){
    ui_alert_info("The folder `float` does not exist.")
  }

  cli::cli_text(col_yellow("Generating output files..."))

  # Unified Markdown (embedding translations if present).
  guri_to_md(art_path, art_id, verbose = verbose)

  # Generate the main formats (per-language formats iterate via pandoc_options$type).
  c(
    jats = "Creating xml-jats file (md -> xml-jats).",
    html = "Creating html file (md -> html).",
    tex = "Creating latex file (md -> tex)."
  ) |>
    purrr::iwalk(\(message, output) {
      langs <- .guri_format_langs(art_path, art_id, output)
      purrr::walk(langs, \(lang) {
        guri_to_format(art_path, art_id, output, message, verbose, lang = lang)
      })
    })

  if (pdf) {
    guri_compile_pdf(art_path, art_id)
  }

  # Metadata files
  guri_to_crossref(art_path, art_id, verbose = verbose)
  guri_biblio(art_path, art_id)

  # Auxiliary files
  guri_to_format(art_path, art_id, output = "AST",
                 message = "Creating AST file (md -> native).")


  # Cleaning of temporary files, log and output
  if(clean_files){
    guri_clean_files(art_path, art_id, verbose = verbose)
  }

  ui_alert_success(col_green("Output files generated correctly."))

  invisible(TRUE)
}

#' Convert the 'xlsx' file with the credit information to csv format.
#'
#' @inheritParams guri_article
#'
#' @return Invisible TRUE.

CREDIT_to_CSV <- function(art_path, art_id, verbose){

  credit_files <- paste0(art_id, "_credit.", c("xlsx", "csv"))
  credit_paths <- fs::path(art_path, credit_files)

  if(fs::file_exists(credit_paths[[1]])){

    readxl::read_xlsx(credit_paths[[1]]) |> write.csv(credit_paths[[2]], row.names = F, na = "")

    if(verbose){
      ui_alert_success("File preparation (converting '", credit_files[[1]], "' to csv file)")
    }
  }else{
    ui_alert_info("There is no '", credit_files[[1]],"' file with the credit data.")
  }

  invisible(T)

}

#' Detect translated DOCX versions in an article folder.
#'
#' Identifies files matching `<art_id>_<LL>.docx` with a two-letter uppercase
#' ISO 639-1 suffix supported by guri. Auxiliary files such as `_orig.docx` or
#' `_app1.docx` are ignored. Unsupported two-letter uppercase suffixes abort
#' the article so incomplete multilingual runs are not silently ignored.
#'
#' @inheritParams guri_article
#'
#' @return A character vector of uppercase ISO 639-1 language codes (e.g.
#'   `c("ES", "PT")`), or `character(0)` for monolingual articles.
#' @noRd

.guri_list_translations <- function(art_path, art_id) {
  files <- fs::dir_ls(art_path, recurse = FALSE,
                      type = "file", glob = "*.docx") |>
    fs::path_file()
  langs <- stringr::str_match(files, paste0("^", art_id, "_([A-Z]{2})\\.docx$"))[, 2L] |>
    stats::na.omit() |>
    as.character()

  unsupported <- setdiff(langs, guri_langs)
  if (length(unsupported) > 0L) {
    ui_abort(
      "Unsupported translation language code(s) for ", art_id, ": ",
      paste(unsupported, collapse = ", "), ". Supported codes: ",
      paste(guri_langs, collapse = ", "), "."
    )
  }

  return(langs)
}

.guri_format_langs <- function(art_path, art_id, output) {
  by_lang <- pandoc_options$type[[output]][pandoc_options$type$type == "by_lang"]
  if (isTRUE(by_lang == "x")) {
    c(NA_character_, .guri_list_translations(art_path, art_id))
  } else {
    NA_character_
  }
}
