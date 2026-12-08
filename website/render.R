# Render the multilingual Quarto documentation site for {guri}.
#
# Usage (from repository root):
#   Rscript website/render.R              # renders into docs/
#   Rscript website/render.R _site        # renders into _site/ (e.g. CI)

args <- commandArgs(trailingOnly = TRUE)
out_root <- if (length(args) >= 1 && nzchar(args[[1]])) args[[1]] else "docs"

langs <- c("es", "en", "pt", "fr")
default_lang <- "es"

if (!dir.exists("website")) {
  stop("Run this script from the repository root (directory 'website/' not found).")
}

out_root_abs <- normalizePath(out_root, winslash = "/", mustWork = FALSE)

# 1. Clean output directory completely so stale assets from older Quarto versions never linger
if (dir.exists(out_root_abs)) {
  unlink(out_root_abs, recursive = TRUE, force = TRUE)
}
dir.create(out_root_abs, recursive = TRUE, showWarnings = FALSE)

# 2. Sync canonical figures/ and styles.css into each language source directory before rendering
src_figures <- list.files("website/figures", full.names = TRUE)
for (lang in langs) {
  lang_fig_dir <- file.path("website", lang, "figures")
  dir.create(lang_fig_dir, recursive = TRUE, showWarnings = FALSE)
  ok <- file.copy(src_figures, lang_fig_dir, overwrite = TRUE)
  if (!all(ok)) {
    stop("Failed to copy figures into ", lang_fig_dir)
  }
  ok_css <- file.copy("website/styles.css", file.path("website", lang, "styles.css"), overwrite = TRUE)
  if (!isTRUE(ok_css)) {
    stop("Failed to copy styles.css into website/", lang)
  }
}

# 3. Render default language first into out_root, then each secondary language into out_root/<lang>
render_order <- c(default_lang, setdiff(langs, default_lang))

for (lang in render_order) {
  lang_dir <- file.path("website", lang)
  target_dir <- if (lang == default_lang) {
    out_root_abs
  } else {
    file.path(out_root_abs, lang)
  }

  message(sprintf("[guri docs] Rendering '%s' -> %s", lang, target_dir))
  status <- system2(
    "quarto",
    args = c("render", lang_dir, "--output-dir", target_dir)
  )
  if (!identical(status, 0L)) {
    stop("Quarto render failed for language '", lang, "' (exit code ", status, ").")
  }
}

# 4. Ensure GitHub Pages serves files without Jekyll processing
nojekyll <- file.path(out_root_abs, ".nojekyll")
if (!file.exists(nojekyll)) {
  file.create(nojekyll)
}

message(sprintf("[guri docs] Done. Rendered %d languages into '%s'.", length(langs), out_root))
