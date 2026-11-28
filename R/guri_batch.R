#' Assemble batches from selected articles in an issue
#'
#' @inheritParams guri_outputs
#'
#' @param batch A character vector of batch types. The default requests
#'   `"doi"` (Crossref), `"redalyc"` (Redalyc), and `"scielo"` (SciELO).
#'
#' @return `TRUE`, invisibly, if all requested batch functions complete
#'   without an error.
#'
#' @export

guri_batch <- function(art_id, issue, journal = NULL,
                       batch = c("doi", "redalyc", "scielo") ){

  # Construct path to issue
  if(is.null(journal)){
    path_issue <- fs::path_wd(issue)
  }else{
    path_issue <- fs::path_wd(journal, issue)
  }

  # List of articles present in the issue
  article_list <- guri_list_articles(path_issue, art_id = art_id)

  # Aplicar funciones `guri_batch_*` en base a `batch`
  .fn_batch <- paste("guri", "batch", batch, sep = "_")

  .fn_batch_present <- rlang::env_has(nms = .fn_batch, env = rlang::ns_env("guri"))
  if (!length(batch) || !all(.fn_batch_present)) {
    ui_abort("Not a valid function: ",
             paste(.fn_batch[!.fn_batch_present], collapse = "," ),
             ".")
  }

  purrr::walk(.fn_batch,
              \(.fn, article_list = article_list, path_issue = path_issue) {
                rlang::exec(.fn = .fn,
                            article_list = article_list,
                            path_issue = path_issue)
              })
  return(invisible(TRUE))
}
