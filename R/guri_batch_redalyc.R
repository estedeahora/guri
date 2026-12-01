guri_batch_redalyc <- function(list_art, path_issue){

  cli::cli_h1("Creating redalyc xml file.")

  # Create 'JOURNAL/ISSUE/doi_register'
  path_redalyc <- fs::path(path_issue, "redalyc-batch")
  fs::dir_create(path_redalyc)


  # read xml files
  xml_files <- purrr::map2(path = list_art$path, id = list_art$id,
                           .f = .add_mixed_citation)

  return(xml_files)
  # TODO: [ARMAR LOTE SIGUIENDO MODELO DE SCIELO]
  # REFACTORIZAR: BUSCAR REUTILIZAR FUNCION DE COPIA DE ARCHIVOS `.batch_move_files`
}

.add_mixed_citation <- function(path, id){

  file_xml <- fs::path(path, "_output", id, ext = "xml")

  if(!fs::file_exists(file_xml)){
    ui_abort("")
  }
  file_temp <- fs::file_temp(ext = "xml")

  rmarkdown::pandoc_convert(input = file_xml, from = "jats",
                            output = file_temp, to = "jats_publishing",
                            citeproc = T, options = c("-s", "--ascii=true"), verbose = F)

  # 1. Cargar xml Scielo
  xml_redalyc <- xml2::read_xml(file_xml)

  # 2. Modificar referencias bibliográficas
  # if(verbose){
  #   guri:::ui_alert_info("Añadir <element-citation> a <ref>.")
  # }

  # Obtener ids de referencias en art[~]_scielo.xml
  ref_id <- xml_redalyc |>
    xml2::xml_find_all(".//back//ref-list//ref") |>
    xml2::xml_attr("id")

  # Obtener referencias en xml-jats (<element-citation>)
  ref_jats <- file_temp |>
    xml2::read_xml() |>
    xml2::xml_find_all(".//back//ref-list//ref")

  # Ordenar ref_jats según id
  ref_jats <- ref_jats[order(match(xml2::xml_attr(ref_jats, "id"), ref_id))]

  if(!all(xml2::xml_attr(ref_jats, "id") == ref_id)){
    ui_abort("The order of the reference IDs must be the same in both XML files.")
  }

  # Añadir <element-citation> a <ref>
  purrr::walk2(.x = xml2::xml_find_all(xml_redalyc, ".//back//ref"),
               .y = ref_jats,
               ~ xml2::xml_add_child(.x, xml2::xml_child(.y, "mixed-citation"))
  )

  # 3. Guardar archivo XML
  file_output <- fs::path(path, "_temp", paste(id, "redalyc", sep = "_"), ext = "xml")

  xml2::write_xml(x = xml_redalyc, file = file_output )

  return(invisible(file_output))
}


