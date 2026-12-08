# guri 1.1.0

* Genera HTML y PDF por idioma a partir de un DOCX principal y versiones con sufijo de idioma, como `art201_ES.docx`, ignorando archivos `_orig`. El JATS 1.3 editorial y el XML de SciELO reúnen las versiones en un mismo artículo mediante `<sub-article>`. Cada traducción requiere su entrada en `metadata_lang` y los mismos IDs de citas que el principal.
* Soporta figuras y tablas en artículos multilingües: las marcas en Word declaran siempre el identificador base (`~!include=FIG_01`, `~!include=TAB_01`), y las traducciones resuelven `<LABEL>_<LL>.<ext>` en `float/` con respaldo al archivo base obligatorio y un único aviso acotado por idioma. Las marcas de floats admiten espacios tras `=` y recortan espacios en los extremos.
* Incorpora lotes de SciELO (SPS 1.9, incluido `<sub-article>`, notas al pie separadas por traducción y PDFs traducidos `<prefix>-<ll>.pdf`), Redalyc (`<mixed-citation>` junto a referencias estructuradas) y Crossref con `guri_batch()`. Crossref conserva un DOI por artículo, rechaza DOI duplicados y preserva las afiliaciones por autor.
* Selecciona Pandoc 3.5 para la generación editorial y los lotes. `guri_outputs(pdf = FALSE)` permite generar los demás productos sin compilar el PDF.
* Incorpora metadatos de indexación en HTML (`index_metadata.html`, incluido también en `guri_config_journal()`), normaliza DOI en las referencias con aviso y mejora el tratamiento de tablas (`longtable`, `longtblr` y `landscape`) y metadatos JATS.

# guri 1.0.0

Versión utilizada en producción desde el número 21 de Quid 16, según el mantenedor. El release público identifica el commit de origen de su instalación: b4c3e24b27b646aa041f47c0f784a2d17c719a49. Las numeraciones 0.1.x de los metadatos anteriores estaban desactualizadas.

## Funcionalidad de la base en producción

* Se modifica programa para que este disponible como paquete de R.
* Se simplifica estructura de funciones.
* Se modifican funciones para permitir diferentes plataformas y sistemas operativos (rutas con `file.path`).
* Se incorpora instalacion de dependencias de Pandoc y tinytex desde funcion integrada (ver `guri_install`).
* Se modifica la generacion de documentos finales unificando las funciones de generacion de documentos (`guri_to_*`) mediante funcion interna `guri_convert`.
* Se mejoran los mensajes (usando `{cli}` en lugar de interface base y ) y se traducen a ingles.
* Se permiten filtros personalizados.
* El idioma principal no necesita ser el español. Actualmente se da soporte completo para inglés y, parcialmente, para portugués. Nuevos idiomas pueden ser incorporados agregando diccionario de palabras.
* Se permite el uso de múltiples idiomas para metadatos.
* Se permite idioma del artículo diferente del idioma principal de la revista.
* Se actualiza templates para que sea compatible con Pandoc 3.1.13.
* Se genera documentacion y ejemplos para todas las funciones.
* Se soluciona problema de cambio de directorios usando `on.exit()`.
* La revistas de ejemplo se incorpora como opcional dentro de `guri_make_journal`.
