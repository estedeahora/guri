#' Assemble batches from selected articles in an issue
#'
#' @inheritParams guri_outputs
#' @param batch Character vector of batch types. Use "doi" for Crossref,
#'   "redalyc" for Redalyc, and "scielo" for SciELO. The default requests all
#'   three. In the current development version, pass "doi" explicitly to
#'   generate a Crossref batch.
#' @return Invisibly, the selected batch types.
#' @export

guri_batch <- function(art_id, issue, journal = NULL,
                       batch = c("doi", "redalyc", "scielo") ){

  # Construct path to issue
  if(is.null(journal)){
    path_issue <- fs::path_wd(issue)
  }else{
    path_issue <- fs::path_wd(journal, issue)
  }

  # CHECK: mandatorory issue folder
  if(!fs::dir_exists(path_issue)){
    ui_abort("The specified folder does not exist (",
             "{.path ", path_issue, "}.) ",
             "Check the `journal` and `issue` parameters.")
  }

  # List of articles present in the issue
  article_list <- guri_list_articles(path_issue)

  # filter by art_id
  id_is_present <- art_id %in% article_list$id

  if(sum(id_is_present) == 0 ){
    ui_abort("You must select at least one valid article id.")
  }else if(!all(id_is_present)){
    ui_abort("Theare are ids not present in the issue folder (see: ",
             paste0(paste0("'", art_id[!id_is_present], "'"), collapse = ", "),
             ").")
  }
  article_list <- article_list[id_is_present, ]

  walk(batch,
       \(.type, article_list = article_list, path_issue = path_issue){
         .fn <- paste("guri", "batch", .type, sep = "_")
         if(rlang::env_has(.fn)){
           rlang::exec(.fn = .fn,
                       article_list = article_list,
                       path_issue = path_issue)
         }else{
           abort_ui(.f, "debe ser una función válida.",
                    "revise el valor de `batch``.")
         }

       }  )

  # if("doi" %in% batch ){#
  #
  #   cli_h1("Doi batch creation")
  #
  #   guri_batch_doi(article_list, path_issue)
  # }
  # if("redalyc" %in% batch ){
  #
  #   cli_h1("Redalyc batch creation")
  #
  #   guri_batch_redalyc(article_list, path_issue)
  # }
  # if("scielo" %in% batch ){
  #
  #   cli_h1("Scielo batch creation")
  #
  #   guri_batch_scielo(article_list[success, ], path_issue)
  # }
}
