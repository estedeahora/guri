guri_batch_scielo <- function(list_art, path_issue){

  cli::cli_h1("Creating scielo batch (sps-1.9).")

  # 1. Preparar metadata

  aux_file1 <- fs::path(path_issue, "..", "_journal", ext = "yaml") |> fs::path_abs()

  if(!fs::file_exists(aux_file1)){
    ui_abort("The journal configuration file does not exist: {.path ", aux_file1, "}.")
  }

  journal <- aux_file1 |>
    yaml::read_yaml(readLines.warn = FALSE) |>
    purrr::pluck("journal")

  if(!nzchar(trimws(purrr::pluck(journal, "scielo", .default = "")))){
    ui_abort("SciELO requires journal.scielo in _journal.yaml.")
  }

  aux_scielo1 <- journal |>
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
  SCIELO <- paste(scielo_info, collapse = "-")

  issue_dir <- paste0(if ("volume" %in% names(aux_scielo2)) paste0("v", aux_scielo2["volume"]) else "",
                      if ("issue" %in% names(aux_scielo2)) paste0("n", aux_scielo2["issue"]) else "")

  list_art <- list_art |>
    dplyr::select(-dir) |>
    # Construir prefijo de artículo (`<SCIELO>-e<ID>)
    dplyr::mutate(file_prefix = paste(SCIELO, stringr::str_replace(id, "^art", "e"), sep = "-") )

  # 2. Generando archivos xml-scielo (`guri_convert` + modiffied xml)
  purrr::walk2(.x = list_art[["path"]], .y = list_art[["id"]],
               .f = guri_scielo,
               prefix = SCIELO )

  # 3. Armar el lote en una carpeta temporal
  dir_temp <- fs::file_temp("scielo-batch-")
  dir_scielo <- fs::path(issue_dir, SCIELO)

  fs::dir_create(fs::path(dir_temp, dir_scielo))

  batch_files <- c(as.list(list_art), xml_suffix = "scielo",
                   path_project = fs::path(dir_temp, dir_scielo)) |>
    purrr::pmap(.batch_move_files) |>
    purrr::simplify()

  # 4. Crear zipfile en `dir_batch`
  dir_batch <- fs::path_abs(fs::path(path_issue, "scielo-batch"))
  fs::dir_create(dir_batch)

  zip_file <- .batch_next_zip(dir_batch, SCIELO)

  .batch_zip(zip_file, fs::path(dir_scielo, batch_files), dir_temp)

  return(invisible(batch_files))
}

