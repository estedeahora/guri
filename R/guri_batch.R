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

  previous_pandoc <- rmarkdown::find_pandoc()
  if (previous_pandoc$version != pandoc_req) {
    on.exit(rmarkdown::find_pandoc(dir = previous_pandoc$dir, cache = FALSE), add = TRUE)
    guri_select_pandoc()
  }

  # Construct path to issue
  if(is.null(journal)){
    path_issue <- fs::path_wd(issue)
  }else{
    path_issue <- fs::path_wd(journal, issue)
  }

  # List of articles present in the issue
  list_art <- guri_list_articles(path_issue, art_id = art_id)

  # Aplicar funciones `guri_batch_*` en base a `batch` (ej: `guri_batch_doi`)
  .fn_batch <- paste("guri", "batch", batch, sep = "_")

  .fn_batch_present <- rlang::env_has(nms = .fn_batch, env = rlang::ns_env("guri"))
  if (!length(batch) || !all(.fn_batch_present)) {
    ui_abort("Not a valid function: ",
             paste(.fn_batch[!.fn_batch_present], collapse = "," ),
             ".")
  }

  purrr::walk(.fn_batch,
              \(.fn, list_art, path_issue) {
                rlang::exec(.fn, list_art = list_art, path_issue = path_issue)
              },
              list_art = list_art,
              path_issue = path_issue
  )
  return(invisible(TRUE))
}
