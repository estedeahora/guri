#' Lists the articles in a journal issue
#'
#' @description Selects articles in a journal issue by `art_id`. Use `"all"` to
#'   select every article in the issue.
#'
#' @inheritParams guri_outputs
#'
#' @param path_issue Path to the issue directory.
#'
#' @return A tibble with one row per article selected by `art_id` and columns
#'   `path` (absolute path to the article directory), `dir` (directory name),
#'   and `id` (article ID). An empty selection raises an error.
#'
#' @export

guri_list_articles <- function(path_issue, art_id = "all"){

  if(!fs::dir_exists(path_issue)){
    ui_abort("The folder {.path ", path_issue, "} does not exist.\n",
             "Create the directory with the articles to format. ",
             "Remember to place a folder for each article using as folder name ",
             "'art' and three numbers, followed by the text of your choice ",
             "(example: art301_my-article).")
  }

  art <- dplyr::tibble(path = fs::dir_ls(path_issue, type = "directory") |> fs::path_abs(),
                       dir = fs::path_file(path),
                       id = stringr::str_extract(dir, "^art[0-9]{3}")) |>
    dplyr::filter(!is.na(id))

  if(!identical(art_id, "all")) {

    id_is_present <- art_id %in% art$id
    if (!all(id_is_present)) {
      ui_abort("Article IDs not found in the issue: ",
               paste(art_id[!id_is_present], collapse = ", "), ".")
    }

    # filter by art_id
    art <- art[art$id %in% art_id, ]
  }

  if (nrow(art) == 0L) {
    ui_abort("You must select at least one valid article id.")
  }

  return(art)
}
