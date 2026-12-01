guri_batch_redalyc <- function(list_art, path_issue){

  cli::cli_h1("Creating Redalyc batch.")

  dir_temp <- fs::dir_create(fs::file_temp("redalyc-batch-"))
  batch_files <- purrr::map2(list_art$path, list_art$id, .redalyc_article,
                             dir_temp = dir_temp) |>
    purrr::simplify()

  dir_batch <- fs::dir_create(fs::path_abs(fs::path(path_issue, "redalyc-batch")))
  zip_file <- fs::path(dir_batch, paste0("redalyc-", fs::path_file(path_issue)), ext = "zip")

  # Publicar el lote cuando termina la compresion.
  zip_temp <- fs::file_temp("redalyc-", tmp_dir = dir_batch, ext = "zip")
  on.exit(if(fs::file_exists(zip_temp)) fs::file_delete(zip_temp), add = TRUE)
  .zip_redalyc(zip_temp, batch_files, dir_temp)
  fs::file_move(zip_temp, zip_file)

  invisible(TRUE)
}


.redalyc_article <- function(path, id, dir_temp){

  xml_redalyc <- .add_mixed_citation(path, id)

  # Copiar solo los recursos enlazados desde el XML.
  xlink <- c(xlink = "http://www.w3.org/1999/xlink")
  figures <- xml2::xml_find_all(xml_redalyc,
    ".//graphic[@xlink:href] | .//inline-graphic[@xlink:href]", ns = xlink)
  href <- xml2::xml_attr(figures, "xlink:href", ns = xlink)
  local <- !grepl("^([[:alpha:]][[:alnum:]+.-]*:|//|#)", href)
  filenames <- fs::path_file(utils::URLdecode(href[local]))
  figure_files <- character()
  if(length(filenames) > 0){
    figure_files <- unique(fs::path(path, "float", filenames))
    missing <- !fs::file_exists(figure_files)
    if(any(missing)){
      ui_abort("Redalyc (", id, "): missing graphics: ",
               paste(fs::path_file(figure_files[missing]), collapse = ", "), ".")
    }
    xml2::xml_set_attr(figures[local], "xlink:href", paste(id, filenames, sep = "-"))
  }

  # Preparar el ZIP del articulo y dejar el PDF a su lado.
  file_xml <- fs::path(path, "_temp", paste0(id, "_redalyc"), ext = "xml")
  fs::dir_create(fs::path_dir(file_xml))
  xml2::write_xml(xml_redalyc, file_xml, options = character())

  dir_article <- fs::dir_create(fs::path(dir_temp, id))
  files <- .batch_move_files(path, id, file_prefix = id, suffix = "redalyc",
                             path_project = dir_article, figure_files = figure_files)
  pdf <- paste0(id, ".pdf")
  pdf_out <- paste0(id, "_org.pdf")
  fs::file_move(fs::path(dir_article, pdf), fs::path(dir_article, pdf_out))
  zip_article <- paste0(id, ".zip")
  .zip_redalyc(fs::path(dir_article, zip_article), setdiff(files, pdf), dir_article)

  fs::path(id, c(zip_article, pdf_out))
}


.add_mixed_citation <- function(path, id){

  file_xml <- fs::path_abs(fs::path(path, "_output", id, ext = "xml"))
  if(!fs::file_exists(file_xml)){
    ui_abort("The JATS file does not exist: {.path ", file_xml, "}.")
  }

  xml_redalyc <- xml2::read_xml(file_xml, options = "NONET")
  refs <- xml2::xml_find_all(xml_redalyc, ".//ref-list/ref[not(mixed-citation)]")
  if(length(refs) == 0){
    return(xml_redalyc)
  }

  # Incluir tambien las referencias que solo aparecen en la bibliografia.
  metadata <- fs::file_temp(ext = "yaml")
  writeLines("nocite: '@*'", metadata)
  file_temp <- fs::file_temp(ext = "xml")
  rmarkdown::pandoc_convert(input = file_xml, from = "jats",
                            output = file_temp, to = "jats_publishing",
                            citeproc = TRUE, options = c("-s", "--ascii=true",
                              paste0("--metadata-file=", metadata)), verbose = FALSE)

  # Emparejar citas por su ID y conservar las referencias del JATS.
  ref_id <- xml2::xml_attr(refs, "id")
  ref_jats <- file_temp |>
    xml2::read_xml() |>
    xml2::xml_find_all(".//ref-list/ref[mixed-citation]")
  ref_pos <- match(ref_id, xml2::xml_attr(ref_jats, "id"))
  if(anyNA(ref_pos)){
    ui_abort("Redalyc (", id, "): could not generate mixed-citation for ",
             paste(ref_id[is.na(ref_pos)], collapse = ", "), ".")
  }
  mixed <- xml2::xml_find_first(ref_jats[ref_pos], "./mixed-citation")
  purrr::walk2(refs, mixed, xml2::xml_add_child)

  xml_redalyc
}


.zip_redalyc <- function(zipfile, files, directory){

  wd <- setwd(directory)
  on.exit(setwd(wd), add = TRUE)
  status <- zip(zipfile, files)
  if(status != 0L || !fs::file_exists(zipfile)){
    ui_abort("Could not create Redalyc ZIP ", fs::path_file(zipfile),
             " (zip exit status ", status, ").")
  }
}
