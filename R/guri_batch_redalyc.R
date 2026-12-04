guri_batch_redalyc <- function(list_art, path_issue){

  cli::cli_h1("Creating Redalyc batch.")

  # 1. Preparar metadata

  aux_file1 <- fs::path(path_issue, "..", "_journal", ext = "yaml") |> fs::path_abs()

  if(!fs::file_exists(aux_file1)){
    ui_abort("The journal configuration file does not exist: {.path ", aux_file1, "}.")
  }

  redalyc <- aux_file1 |>
    yaml::read_yaml(readLines.warn = FALSE) |>
    purrr::pluck("journal", "redalyc", .default = "")

  if(!nzchar(trimws(redalyc))){
    ui_abort("Redalyc requires journal.redalyc in _journal.yaml.")
  }

  aux_file2 <- fs::path(path_issue, "_issue", ext = "yaml") |> fs::path_abs()

  if(!fs::file_exists(aux_file2)){
    ui_abort("The issue configuration file does not exist: {.path ", aux_file2, "}.")
  }

  aux_redalyc2 <- yaml::read_yaml(aux_file2, readLines.warn = FALSE)
  aux_redalyc2 <- aux_redalyc2[c("volume", "issue")] |> unlist()

  if (length(aux_redalyc2) == 0) {
    ui_abort("Redalyc requires a volume or issue number in _issue.yaml.")
  }

  # 000 representa un volumen o número ausente en el prefijo.
  if(any(!grepl("^[0-9]{1,3}$", aux_redalyc2)) || any(as.integer(aux_redalyc2) == 0L)){
    ui_abort("Redalyc requires volume and issue values between 1 and 999 in _issue.yaml.")
  }

  issue_parts <- c(volume = 0L, issue = 0L)
  issue_parts[names(aux_redalyc2)] <- as.integer(aux_redalyc2)
  issue_prefix <- paste0(sprintf("%03d", issue_parts), collapse = "")

  issue_dir <- paste0(if ("volume" %in% names(aux_redalyc2)) paste0("v", aux_redalyc2["volume"]) else "",
                      if ("issue" %in% names(aux_redalyc2)) paste0("n", aux_redalyc2["issue"]) else "")


  list_art <- list_art |>
    dplyr::select(-dir) |>
    dplyr::mutate(file_prefix = paste0(redalyc, issue_prefix,
                                       stringr::str_remove(id, "^art")))

  # 2. Generar los XML de Redalyc
  list_art |> dplyr::select(art_path = path, art_id = id, file_prefix) |>
    purrr::pwalk(.f = guri_redalyc)

  # 3. Armar el lote en una carpeta temporal
  dir_temp <- fs::file_temp("redalyc-batch-")
  dir_redalyc <- fs::path(dir_temp, issue_dir)

  fs::dir_create(dir_redalyc)
  cat(dir_redalyc)
  batch_files <- c(as.list(list_art), xml_suffix = "redalyc",
                   path_project = dir_redalyc) |>
    purrr::pmap(.batch_move_files)

  # Generar carpeta por artículo
  fs::dir_create(fs::path(dir_redalyc, list_art$file_prefix))

  purrr::walk2(batch_files, list_art$file_prefix, \(files, file_prefix){
    fs::file_move(fs::path(dir_redalyc, files),
                  fs::path(dir_redalyc, file_prefix, files))
  })

  # Renombrar pdf (-> `art<ID>_org.pdf`)
  pdf_files_orig <- fs::dir_ls(dir_redalyc, recurse = 1, type = "file",
                               glob = "*.pdf") |> fs::path_abs()
  pdf_files <- stringr::str_replace(pdf_files_orig, "\\.pdf$", "_org.pdf")

  fs::file_move(path = pdf_files_orig, new_path = pdf_files)

  # 4. Crear los zipfile: (a) XML y figuras (por artículo); (b) `dir_batch` para todo el número

  # 4.a zipfile: XML y figuras de cada artículo
  xml_files <- fs::path(dir_redalyc, list_art$file_prefix) |>
    purrr::map(\(art_path){
                  archivos <- fs::dir_ls(art_path, type = "file",
                                         regexp = "\\.pdf$", invert = TRUE) |>
                    fs::path_file()
                  zip_art <- fs::path(art_path,
                                      fs::path_ext_set(fs::path_file(art_path), "zip") )

                  .batch_zip(zip_art, archivos, art_path)
                  return(zip_art)
               }) |>
    purrr::simplify()

  # 4.b zipfile: en `dir_batch` para todo el número
  dir_batch <- fs::path(path_issue, "redalyc-batch")
  fs::dir_create(dir_batch)

  zip_file <- .batch_next_zip(dir_batch, paste0("redalyc-", fs::path_file(path_issue)))

  .batch_zip(zipfile = zip_file,
             files = fs::path_rel(c(pdf_files, xml_files), dir_redalyc),
             directory = dir_redalyc)

  invisible(TRUE)
}
