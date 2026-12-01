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

  # Construir prefijo
  list_art["id_e"] <- paste(SCIELO,
                            stringr::str_replace(list_art$id, "^art", "e"),
                            sep = "-")

  batch_files <- list(path_art = list_art$path,
                      id_art = list_art$id,
                      file_prefix = list_art$id_e,
                      path_project = dir_scielo,
                      suffix = "scielo") |>
    purrr::pmap(.batch_move_files) |>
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
#' Copiar archivos del artículo a la carpeta del lote

.batch_move_files <- function(path_art, id_art, file_prefix, suffix, path_project, figure_files = NULL){

  # Copiar archivo pdf
  f_ori_pdf <- fs::path(path_art, "_output", id_art, ext = "pdf")

  f_des_pdf <- fs::path(path_project, file_prefix, ext = "pdf")

  fs::file_copy(f_ori_pdf, f_des_pdf, overwrite = T)

  # Mover el XML de la salida seleccionada
  f_ori_xml <- fs::path(path_art, "_temp", paste(id_art, suffix, sep = "_"), ext = "xml")

  f_des_xml <-  fs::path_ext_set(f_des_pdf, ext = "xml")

  fs::file_move(f_ori_xml, f_des_xml)

  # Copiar figuras. SciELO toma por defecto las figuras de float.
  if(is.null(figure_files)){
    float_dir <- fs::path(path_art, "float")
    if(fs::dir_exists(float_dir)){
      figure_files <- fs::dir_ls(float_dir, type = "file", regexp = "float.FIG_*", fail = F)
    }
  }

  img_des <- NULL
  if(length(figure_files) > 0){
    img_des <- fs::path(path_project, paste(file_prefix, fs::path_file(figure_files), sep = "-"))
    fs::file_copy(figure_files, img_des, overwrite = T)
  }
  list_files <- fs::path_file(c(f_des_pdf, f_des_xml, img_des))

  return(invisible(list_files))
}
