data_excel <- fs::path("data-raw", "pandoc_options.xlsx")
sheets <- c("type", "opts", "lua")
# pandoc_options <- purrr::map(sheets, \(.x) readxl::read_excel(data_excel, sheet = .x)) |>
#   purrr::set_names(sheets)

pandoc_options <- lapply(sheets, \(.x) readxl::read_excel(data_excel, sheet = .x))
names(pandoc_options) <- sheets

purrr::walk2(pandoc_options, names(pandoc_options), \(.x, .y) {
  write.csv(.x, fs::path("data-raw", paste0("pandoc_options_", .y, ".csv")),
            row.names = FALSE, fileEncoding = "UTF-8")
})

pandoc_req <- "3.5"
# ISO 639-1 codes supported by language-elements.lua (uppercase in DOCX suffixes).
guri_langs <- c("EN", "ES", "PT", "FR", "IT", "DE", "ZH", "LA")

usethis::use_data(pandoc_options, pandoc_req, guri_langs,
                  overwrite = TRUE, internal = TRUE)
