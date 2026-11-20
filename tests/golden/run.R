# Ejecutar desde la raíz del paquete, o source() para usar las funciones en R.
source("tests/testthat/helper-golden.R", encoding = "UTF-8")

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  status <- tryCatch({
    command <- if (length(args)) args[1] else "check"
    if (command %in% c("check", "check-pdf")) {
      golden_run(pandoc_dir = if (length(args) >= 2L) args[2] else
                   Sys.getenv("GURI_TEST_PANDOC", ""), pdf = command == "check-pdf")$status
    } else if (args[1] == "accept" && length(args) == 4L) {
      golden_accept(args[2], reviewer = args[3], reason = args[4])
      0L
    } else stop("Uso: check [carpeta-pandoc] | check-pdf [carpeta-pandoc] | accept ID persona motivo")
  }, error = function(e) {
    message(conditionMessage(e))
    3L
  })
  quit(status = status)
}
