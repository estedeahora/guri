guri_batch_redalyc <- function(list_art, path_issue){

  # Create 'JOURNAL/ISSUE/doi_register'
  path_redalyc <- fs::path(path_issue, "redalyc-batch")
  fs::dir_create(path_redalyc)

  list_art$path_crossref <- fs::path(list_art[["path"]], "output", list_art[["id"]],
                                     ext = "xml")

  xml_exists <- fs::file_exists(list_art$path_crossref) |> unname()

  if(!any(xml_exists)){
    ui_alert_warning("No xml files found.")
    return(NULL)
  }
  if(!all(xml_exists)){
    ui_alert_info("The following articles do not have a xml file: ",
                  paste0(list_art$id[!xml_exists], collapse = ", "))
  }

  # read xml files
  xml_docs <- list_art$path_crossref[doi_exists] |>
    purrr::map(xml2::read_xml)

  xml2::xml_set_text(xml2::xml_find_first(head, "./d1:timestamp"), time_stamp)
  xml2::xml_set_text(xml2::xml_find_first(head, "./d1:doi_batch_id"), batch_id)

  # Find all <journal_article> in xml_docx
  journal_article <- purrr::map(xml_docs,
                                \(.x) xml2::xml_find_all(.x, "//d1:journal_article"))

  # Check for duplicated DOIs
  dois <- purrr::map_chr(journal_article,
                         \(.x) xml2::xml_find_all(.x, "./d1:doi_data/d1:doi") |>
                           xml2::xml_text())
  duplicate <- duplicated(stringr::str_to_lower(dois))

  if(any(duplicate)){
    ui_abort("There are duplicated DOIs in the articles: ",
             paste0(paste0("'", dois[duplicate], "'"), collapse = ", "), ".")
  }

  batch_message <- paste0("Creating DOI batch for Crossref (", sum(doi_exists), " articles).")
  cli_process_start(col_yellow(batch_message))

  # Add all <journal_article> to `xml_base`
  purrr::walk(journal_article,
              \(art) xml2::xml_add_child(.x = xml2::xml_find_all(xml_base, "//d1:journal"),
                                         .value = art) )

  batch_name <- paste0("doi_batch_", time_stamp)
  info_file <- fs::path(path_redalyc, batch_name, ext = "txt")
  doi_batch_file <- fs::path(path_redalyc, batch_name, ext = "xml")
  cat(xml_journal_info(xml_base, journal_article), file = info_file)
  xml2::write_xml(xml_base, doi_batch_file)

  cli_process_done(msg_done = col_grey(batch_message))
  ui_alert_info("See files:\n",
                "* XML: {.path ", doi_batch_file, "}\n",
                "* INFO: {.path ", info_file, "}")

  return(doi_batch_file)

}


