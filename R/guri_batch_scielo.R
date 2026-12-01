guri_batch_scielo <- function(list_art, path_issue){

  cli::cli_h1("Creating scielo xml file (sps-1.9).")

  # 1. Obteniendo metadata

  aux_file1 <- fs::path(path_issue, "..", "_journal", ext = "yaml") |> fs::path_abs()

  if(!fs::file_exists(aux_file1)){
    ui_abort("The journal configuration file does not exist: {.path ", aux_file1, "}.")
  }

  aux_scielo1 <- aux_file1 |>
    yaml::read_yaml(readLines.warn = FALSE) |>
    purrr::pluck("journal") |>
    purrr::keep_at(c("eissn", "scielo")) |>
    purrr::simplify()

  aux_file2 <- fs::path(path_issue, "_issue", ext = "yaml") |> fs::path_abs()

  if(!fs::file_exists(aux_file2)){
    ui_abort("The issue configuration file does not exist: {.path ", aux_file2, "}.")
  }

  aux_scielo2 <- yaml::read_yaml(aux_file2, readLines.warn = FALSE)
  aux_scielo2 <- aux_scielo2[c("volume", "issue")] |> unlist()

  if (length(aux_scielo2) == 0) {
    ui_abort("SciELO requires a volume or issue number in _issue.yaml.")
  }

  scielo_info <- c(aux_scielo1, issue = paste(aux_scielo2, collapse = "-"))

  issue_dir <- paste0(if ("volume" %in% names(aux_scielo2)) paste0("v", aux_scielo2["volume"]) else "",
                      if ("issue" %in% names(aux_scielo2)) paste0("n", aux_scielo2["issue"]) else "")

  # 2. Generando archivos xml-scielo (`guri_convert` + modiffied xml)
  purrr::walk2(.x = list_art$path, .y = list_art$id,
               .f = guri_scielo,
               fig_prefix = paste(scielo_info, collapse = "-") )

  # 3. Crear batch de Scielo
  .create_scielo_batch(path_issue, list_art, scielo_info, issue_dir)

  return(invisible(TRUE))
}

#' .create_scielo_batch
#'
#' Crear archivos para batch de Scielo

.create_scielo_batch <- function(path_issue, list_art, scielo_info, issue_dir){

  # Armar el lote en una carpeta temporal
  SCIELO <- paste(scielo_info, collapse = "-")
  dir_batch <- fs::path_abs(fs::path(path_issue, "scielo-batch"))
  fs::dir_create(dir_batch)

  dir_temp <- fs::file_temp("scielo-batch-")
  fs::dir_create(dir_temp)
  wd <- setwd(dir_temp)

  on.exit(setwd(wd), add = TRUE)

  dir_scielo <- fs::path(issue_dir, SCIELO)
  fs::dir_create(dir_scielo)

  batch_files <- purrr::map2(.x = list_art$path, .y = list_art$id,
                             ~.batch_move_files(.x, .y, dir_scielo)) |>
    purrr::simplify()

  # Crear zipfile

  # Identifico el último lote presente
  lote_n <- fs::dir_ls(dir_batch, type = "file", glob = fs::path(dir_batch, paste0(SCIELO, "_lote*.zip"))) |>
    fs::path_file() |>
    stringr::str_remove_all(paste0(SCIELO, "_lote", "|", "\\.zip")) |>
    as.numeric()

  if(length(lote_n) == 0){
    lote_n <- 0
  }else{
    lote_n <- max(lote_n)
  }

  zip_file <- fs::path(dir_batch, paste0(SCIELO, "_lote", lote_n + 1), ext = "zip")

  zip_status <- zip(zip_file, fs::path(dir_scielo, batch_files))

  if (zip_status != 0L || !fs::file_exists(zip_file)) {
    if (fs::file_exists(zip_file)) {
      fs::file_delete(zip_file)
    }
    ui_abort("Could not create SciELO ZIP ", fs::path_file(zip_file),
             " (zip exit status ", zip_status, ").")
  }

  invisible(batch_files)

}

#' scielo_move_files
#'
#' Copiar artículos a carpeta Scielo

.batch_move_files <- function(path_art, id_art, path_project){

  # Obtener prefijo Scielo
  scielo_prefix <- fs::path_split(path_project) |>
    purrr::pluck(1) |>
    tail(1)

  scielo_id <- stringr::str_replace(id_art, "^art", "e")

  # Copiar archivo pdf
  f_ori_pdf <- fs::path(path_art, "_output", id_art, ext = "pdf")

  f_des_pdf <- fs::path(path_project,
                    paste(scielo_prefix,
                          scielo_id,
                          sep = "-"),
                    ext = "pdf")

  fs::file_copy(f_ori_pdf, f_des_pdf, overwrite = T)

  # Mover archivo xml scielo
  f_ori_xml <- fs::path(path_art, "_temp", paste0(id_art, "_scielo"), ext = "xml")

  f_des_xml <-  fs::path_ext_set(f_des_pdf, ext = "xml")

  fs::file_move(f_ori_xml, f_des_xml)

  # Copiar archivo de figuras
  float_dir <- fs::path(path_art, "float")
  img_des <- NULL
  if(fs::dir_exists(float_dir)){

    img_ori <- fs::dir_ls(float_dir, type = "file",
                          regexp = "float.FIG_*", fail = F)

    if(length(img_ori) > 0 ){
      img_des <- fs::path(path_project,
                          paste(scielo_prefix,
                                scielo_id,
                                fs::path_file(img_ori),
                                sep = "-"))

      fs::file_copy(img_ori, img_des, overwrite = T)
    }
  }
  list_files <- fs::path_file(c(f_des_pdf, f_des_xml, img_des))

  return(invisible(list_files))
}

#' Scielo maker
#'
#' Genera los archivos xml siguiendo la especificación Scielo (sps-1.9)

# scielo_maker <- function(art_path, art_id, fig_path, verbose = T){

  # # cli:::cli_h1(
  # #   paste("Art.",
  # #         fs::path_file(art_path) |>
  # #           stringr::str_replace_all("_", ": ") |>
  # #           stringr::str_replace_all("-", " ")
  # #   )
  # # )
  # #
  # # # Definiciones generales
  # # output = "scielo"
  #
  # # Input / output file names.
  # # opt_type <- c(# file_ext_input = "%a.md",
  #                 # file_ext_output = "%a_scielo.xml",
  #                 # from = "markdown",
  #                 # to = "jats_publishing",
  #                 # appendix = NA,
  #                 # biblio = NA,
  #                 # metadata = NA,
  #                 # template = "scielo",
  #                 # custom = NA)

  # # Working directory
  # # wdir <- file.path(getwd(), art_path)
  #
  # file_input  <- stringr::str_replace(opt_type["file_ext_input"], "%a", art_id)
  # file_input <- fs::path("_temp", file_input)
  #
  # file_output <- stringr::str_replace(opt_type["file_ext_output"], "%a", art_id)
  # file_output <- fs::path("_temp", file_output)
  #
  # # Geth paths: Program files ('GURI/inst/') and customised journal configuration files ('./JOURNAL/_config').
  # program_path <- guri:::pkg_file()
  # config_path  <- fs::path_abs(file.path(wdir, "..", "..", "_config"  ) )
  # config_files <- list.files(config_path)
  #
  # # General options
  # # ------------- CAMBIO A CROSRREF
  # # opt_gral <- guri:::pandoc_options$opts[c("option", "crossref")]
  # # opt_gral <- opt_gral$option[order(opt_gral[["crossref"]]) & !is.na(opt_gral[["crossref"]])]
  # opt_gral <- c("-s", "--wrap=none", "--metadata=link-citations",
  #               "--mathml", "--reference-links=true", "--ascii=true")
  #
  # opt_gral <- c(opt_gral,
  #               paste0("--metadata=config_path:", file.path(program_path, "filters")),
  #               paste0("--metadata=GURI_VERSION:", guri:::guri_version))
  #
  # # opt_gral <- c(opt_gral, paste0("--metadata=:", guri:::guri_version))
  # # if(verbose){
  # #   opt_gral <- c(opt_gral, paste0("--log=log-", output, ".log"))
  # # }

  # Lua Filters
  # ------------- CAMBIO A JATS
  # opt_filters <- guri:::pandoc_options$lua[c("filter", "jats")]                            # select pandoc options
  # opt_filters <- opt_filters$filter[order(opt_filters[["jats"]]) & !is.na(opt_filters[["jats"]])] # filter NA and order filters
  # opt_filters <- c("include-float-in-format",
  #                  "metadata-format-in-text",
  #                  "book-info")
  #
  # if(length(opt_filters) > 0 ){
  #   if(verbose){
  #     guri:::ui_alert_info("Internal lua filters used: ", paste((opt_filters), collapse = "; "), ".")
  #   }
  #   opt_filters <- file.path(program_path, "filters", opt_filters)                    # make path to internal program filters
  #   opt_filters <- paste0("--lua-filter=", opt_filters, ".lua")                       # add pandoc flags and lua extension
  # }
  #
  # # Customised filters
  # customised_filters <- stringr::str_extract(config_files, paste0("^", output, "_[0-9]{1,2}_.+\\.lua$"))  |> stats::na.omit()
  # if(length(customised_filters) > 0){
  #   if(verbose){
  #     guri:::ui_alert_info("Customized lua filters used: ", paste(customised_filters, collapse = "; "), ".")
  #   }
  #   customised_filters <- file.path(config_path, sort(customised_filters))
  #   customised_filters <- paste0("--lua-filter=", customised_filters)
  # }
  #
  # opt_filters <- c(opt_filters, customised_filters)
  #

  # # Templates (Only in md -> tex/html/jats)
  # opt_templ <- NULL
  #
  # if(!is.na(opt_type[["template"]])) {
  #
  #   template_file <- paste0("template.",  opt_type[["template"]])
  #
  #   # Detects: (a) if customizable; + (b) if custom template exists in '_config'
  #   if(TRUE){
  #     # if(!is.na(opt_type[["custom"]]) && any(stringr::str_detect(config_files, paste0("^", template_file, "$")))){
  #     opt_templ <- paste0("--template=", file.path(config_path, template_file))
  #
  #     if(verbose){
  #       guri:::ui_alert_info("Customised template is used ({.path ",
  #                            "JOURNAL/_config/", template_file,"}).")
  #     }
  #     # Default template is used
  #   }else{
  #     if(verbose && !is.na(opt_type[["custom"]])){
  #       ui_alert_info("No custom template file exists in {.path JORUNAL/_config/}. ",
  #                     "Default ", opt_type["template"], " template is used.")
  #     }
  #     opt_templ <- paste0("--template=", file.path(program_path, "template", template_file))
  #   }
  # }

  # # Correr conversión
  #
  # rmarkdown::pandoc_convert(wd = wdir,
  #                           input = file_input,
  #                           from = opt_type["from"],
  #                           output = file_output,
  #                           to = opt_type["to"],
  #                           citeproc = T,
  #                           verbose = F,
  #                           options = c(opt_gral, opt_filters, opt_templ)
  # )


  # # Modificar el archivo XML--------------
  #
  # # 1. Cargar xml Scielo
  # xml_scielo <- xml2::read_xml(fs::path(wdir, file_output))
  #
  # # 2. Agregar el atributo 'fn-type' en las notas al pie
  # if(verbose){
  #   guri:::ui_alert_info("Modified <fn> elements in the XML file.")
  # }
  # xml_scielo |>
  #   xml2::xml_find_all(".//back//fn-group//fn") |>
  #   xml2::xml_set_attr(attr = "fn-type", value = "other")
  #
  # # 3. Agregar el atributo 'pub-type' en elementos <pub-date>
  # if(verbose){
  #   guri:::ui_alert_info("Modified <pub-date> elements in the XML file.")
  # }
  # xml_scielo |>
  #   xml2::xml_find_all(".//front//article-meta//pub-date") |>
  #   xml2::xml_set_attr(attr = "pub-type", value = "epub")
  #
  # # 4. Modificar atributo xlink:href en fig > graphic
  # if(verbose){
  #   guri:::ui_alert_info("Modified `href` attribute in <graphic> elements in the XML file.")
  # }
  #
  # graphic_element <- xml_scielo |> xml2::xml_find_all(".//body//fig//graphic")
  #
  # new_attr <- paste(fig_path, # ISSN-ACRON-NUM-artID
  #                   stringr::str_match(art_id, "[0-9]+"),
  #                   xml2::xml_attr(graphic_element, "href"),
  #                   sep = "-")
  #
  # graphic_element |> xml2::xml_set_attr(attr = "xlink:href", value = new_attr)
  #
  # # 5. Modificar referencias bibliográficas
  # if(verbose){
  #   guri:::ui_alert_info("Modified <ref> elements to include <element-citation>.")
  # }
  #
  # # Obtener ids de referencias en art[~]_scielo.xml
  # id <- xml_scielo |>
  #   xml2::xml_find_all(".//back//ref") |>
  #   xml2::xml_attr("id")
  #
  # # Obtener referencias en xml-jats (<element-citation>)
  # ref_jats <- fs::path(wdir, "_output", art_id, ext = "xml") |>
  #   xml2::read_xml() |>
  #   xml2::xml_find_all(".//back//ref")
  #
  # # Modificar attr publication-type
  # #   journal <- article-journal
  # #   book <- chapter
  # #   confproc <- paper-conference
  # #   confproc <- speech                HACER
  # #   report <- document
  # #   newspaper <- article-newspaper
  # #   other <- standard, map, article-magazine, graphic
  #
  # purrr::map2(
  #   .x = c("article-journal", "chapter", "paper-conference", "speech",
  #          "document", "article-newspaper", "standard",
  #          "map", "article-magazine", "graphic", "interview"),
  #   .y = c("journal", "book", "confproc", "confproc",
  #          "report", "newspaper", "other",
  #          "other", "other", "other", "other"),
  #   function(.x, .y){
  #     ref_jats |>
  #       xml2::xml_find_all(
  #         paste0(".//element-citation[@publication-type='", .x, "']")
  #       ) |>
  #       xml2::xml_set_attr("publication-type", .y)
  #   }
  # )
  #
  # # ordenar ref_jats según id
  # ref_jats <- ref_jats[order(match(xml2::xml_attr(ref_jats, "id"), id))]
  #
  # if(!all(xml2::xml_attr(ref_jats, "id") == id)){
  #   stop("EL ORDEN DE ID DEBERIAN SER IGUAL A XML-JATS")
  # }
  #
  # # Añadir <element-citation> a <ref> en art[~]_scielo.xml
  # purrr::walk2(xml2::xml_find_all(xml_scielo, ".//back//ref"),
  #              ref_jats,
  #              ~ xml2::xml_add_child(.x, xml2::xml_child(.y, "element-citation"))
  # )
  #
  # # 6 Modificar attr publication-type para tesis
  # if(verbose){
  #   guri:::ui_alert_info("Modified @product-type in <product> element for thesis.")
  # }
  # xml_scielo  |>
  #   xml2::xml_find_all(paste0(".//product[@product-type='thesis']")) |>
  #   xml2::xml_set_attr("product-type", "other")
  #
  # # 6. Guardar archivo XML
  # xml2::write_xml(xml_scielo, file = fs::path(wdir, file_output) )
  #
  # invisible(T)
# }

