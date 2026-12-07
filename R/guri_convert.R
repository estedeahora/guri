#' Converts the corrected manuscript between the formats required by `~!guri_`.
#'
#' @param output A string. The desired output format (see ).
#' @param lang Optional uppercase ISO 639-1 code (e.g. `"ES"`) for a translated
#'   version (`NULL` or `NA` for the main version).
#'
#' @inheritParams guri_article
#'
#' @description
#' This function converts a document using `~!guri_`. It takes the path to the
#' article, the article id, the desired output format, and an optional verbose
#' flag. It performs the conversion by calling the [rmarkdown::pandoc_convert]
#' function.
#'
#' @return Invisible TRUE

guri_convert <- function(art_path, art_id,
                         output,
                         verbose = TRUE,
                         lang = NULL){

  # Working directory
  if(!fs::is_absolute_path(art_path)){
    wdir <- fs::path_wd(art_path)
  }else{
    wdir <- art_path
  }

  # Input / output file names.
  opt_type <- pandoc_options$type[[output]]
  names(opt_type) <- pandoc_options$type[["type"]]

  is_lang <- !is.null(lang) && !is.na(lang)
  out_id <- if (is_lang && output != "md_lang") paste0(art_id, "_", lang) else art_id

  file_input  <- stringr::str_replace(opt_type["file_ext_input"], "%a", art_id) |> fs::path_norm()
  file_output <- stringr::str_replace(opt_type["file_ext_output"], "%a", out_id) |> fs::path_norm()

  # Geth paths: Program files ('GURI/inst/') and customised journal configuration files ('./JOURNAL/_config').
  program_path <- pkg_file()
  config_path <- fs::path_abs(fs::path(wdir, "..", "..", "_config"))
  config_files <- list.files(config_path)

  # General options
  opt_gral <- pandoc_options$opts[c("option", output)]
  opt_gral <- opt_gral$option[order(opt_gral[[output]]) & !is.na(opt_gral[[output]])]

  opt_gral <- c(opt_gral,
                paste0("--metadata=config_path:", fs::path(program_path, "filters")),
                paste0("--metadata=GURI_VERSION:", utils::packageVersion("guri")))

  if (is_lang) {
    meta_key <- if (output == "md_lang") "lang" else "render_lang"
    opt_gral <- c(opt_gral, paste0("--metadata=", meta_key, ":", stringr::str_to_lower(lang)))
  }
  if (output == "md") {
    translations <- .guri_list_translations(wdir, art_id)
    if (length(translations) > 0L) {
      opt_gral <- c(opt_gral, paste0("--metadata=translations:", art_id, "_", translations, ".md"))
    }
  }

  if(verbose){
    log_suffix <- if (is_lang) paste0("_", lang) else ""
    opt_gral <- c(opt_gral, paste0("--log=log-", output, log_suffix, ".log"))
  }

  # Lua Filters
  opt_filters <- pandoc_options$lua[c("filter", output)]
  opt_filters <- opt_filters$filter[order(opt_filters[[output]]) & !is.na(opt_filters[[output]])] # filter NA and order filters

  if(length(opt_filters) > 0 ){
    if(verbose){
      ui_alert_info("Internal lua filters used: ", paste(col_blue(opt_filters), collapse = "; "), ".")
    }
    opt_filters <- fs::path(program_path, "filters", opt_filters)                    # make path to internal program filters
    opt_filters <- paste0("--lua-filter=", opt_filters, ".lua")                       # add pandoc flags and lua extension
  }

  # Customised filters
  customised_filters <- stringr::str_extract(config_files, paste0("^", output, "_[0-9]{1,2}_.+\\.lua$"))  |> stats::na.omit()
  if(length(customised_filters) > 0){
    if(verbose){
      ui_alert_info("Customized lua filters used: ", paste(col_blue(customised_filters), collapse = "; "), ".")
    }
    customised_filters <- fs::path(config_path, sort(customised_filters))
    customised_filters <- paste0("--lua-filter=", customised_filters)
  }

  opt_filters <- c(opt_filters, customised_filters)

  # Appendix (Only in docx -> md)
  app_files <- NULL

  if(!is.na(opt_type[["appendix"]])) {
    app_files <- guri_appendix(wdir, art_id)
    if(length(app_files) > 0){
      if(verbose){
        ui_alert_info(length(app_files), " appendices are added.")
      }
      app_files <- paste0("--metadata=appendix:", app_files)
    }
  }

  # Bibliography options (Only in docx -> md)
  opt_biblio <- NULL

  if(!is.na(opt_type[["biblio"]])) {

    config_csl <- stringr::str_extract(config_files, ".*\\.csl$") |> stats::na.omit()

    if(length(config_csl) == 1){
      opt_biblio <- c(opt_biblio, paste0("--csl=", fs::path(config_path, config_csl) ))
      if(verbose){
        ui_alert_info("Citation style used: {.path ", config_csl, "}.")
      }
    }else if(length(config_csl) > 1){
      ui_abort("There are multiple 'csl' files in {.path 'JOURNAL/_config/'}. Only one csl file should be provided.")
    }else{
      ui_alert_info("Default csl is used. See: {.url https://pandoc.org/chunkedhtml-demo/9.2-specifying-a-citation-style.html}")
    }
  }

  # Templates (Only in md -> tex/html/jats)
  opt_templ <- NULL

  if(!is.na(opt_type[["template"]])) {

    template_file <- paste0("template.",  opt_type[["template"]])

    # Detects: (a) if customizable; + (b) if custom template exists in '_config'
    if(!is.na(opt_type[["custom"]]) && any(stringr::str_detect(config_files, paste0("^", template_file, "$")))){
      opt_templ <- paste0("--template=", fs::path(config_path, template_file))

      if(verbose){
        ui_alert_info("Customised template is used ({.path ",
                      "JOURNAL/_config/", template_file,"}).")
      }
    # Default template is used
    }else{
      if(verbose && !is.na(opt_type[["custom"]])){
        ui_alert_info("No custom template file exists in {.path JORUNAL/_config/}. ",
                      "Default ", opt_type["template"], " template is used.")
      }
      opt_templ <- paste0("--template=", fs::path(program_path, "template", template_file))
    }
  }

  # Metadata files
  opt_meta <- NULL

  if(output == "md"){

    metadata_files <- c(article = fs::path(art_id, ext = "yaml"),       # article
                        issue = fs::path("..", "_issue.yaml"),             # issue
                        journal = fs::path("..", "..", "_journal.yaml"))   # journal

    metadata_files <- fs::path_abs(fs::path(wdir, metadata_files))
    metadata_exist <- fs::file_exists(metadata_files)

    if(any(!metadata_exist)){
      ui_abort("Configuration file is not present. Missing: {.path ",
               metadata_files[!metadata_exist], "}" )
    }

    opt_meta <- paste0("--metadata-file=", metadata_files)

  }else if(!is.na(opt_type[["metadata"]]) ){

    metadata_file <- paste0(opt_type[["metadata"]], "_metadata.yaml")

    # Detects: (a) if customizable; + (b) if custom metadata exists in '_config'
    if(!is.na(opt_type[["custom"]]) && any(stringr::str_detect(config_files, paste0("^", metadata_file, "$")))){
      opt_meta <- paste0("--metadata-file=", fs::path(config_path, metadata_file))

      if(verbose){
        ui_alert_info("Customised metadata is used ({.path ",
                      "JOURNAL/_config/", metadata_file,"}).")
      }
    # Default metadata is used
    }else{
      if(verbose && !is.na(opt_type[["custom"]])){
        ui_alert_warning("No custom metadata file exists in {.path ", config_path, "}. ",
                         "It is desirable to provide a custom {.path ",  metadata_file, "}. ",
                          "Default ", opt_type["metadata"], " metadata is used.")
      }
      opt_meta <- paste0("--metadata-file=", fs::path(program_path, "pandoc", metadata_file))
    }

  }else{
    # xml/AST pasa por acá
    # pass
  }

  rmarkdown::pandoc_convert(wd = wdir,
                            input = file_input,
                            from = opt_type["from"],
                            output = file_output,
                            to = opt_type["to"],
                            citeproc = T,
                            verbose = F,
                            options = c(opt_gral, opt_meta, app_files,
                                        opt_filters, opt_biblio, opt_templ)
  )

  invisible(TRUE)
}


