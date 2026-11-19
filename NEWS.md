# guri 1.0.0.9001 (en desarrollo hacia 1.1.0)

* Las pruebas de la edición de ejemplo comparan los XML de Crossref y los AST nativos de Pandoc.

# guri 1.0.0.9000 (en desarrollo hacia 1.1.0)

Trabajo de mantenimiento y ampliación de la versión 1.0.0 en producción. El soporte multilingüe forma parte del objetivo de esta versión y sigue pendiente.

## Mantenimiento realizado

* Se corrige el mínimo de R a 4.1.0 y se explicita stringr >= 1.5.0 en los metadatos.
* La versión de guri impresa en las salidas se obtiene de DESCRIPTION, evitando conservar una numeración distinta en los datos internos; se sincroniza codemeta.json.
* Se fija Pandoc 3.5 como versión del conversor, manteniendo la plantilla LaTeX activa. Se contrastó con 3.4 mediante dos ejemplos del paquete, con generación de Markdown, HTML, JATS, Crossref, LaTeX y PDF.
* `guri_outputs()` selecciona para sus conversiones la versión exacta de Pandoc, tanto si ya está disponible en el sistema como si se instaló desde R. Si falta, indica cómo instalarla con `guri_install()`.
* El ensayo de plantilla modular se conserva como experimental en data-raw/templates/latex_3-5 y no se distribuye ni se activa con este cambio.
* Se incorporan pruebas unitarias y comparación integral de la revista de ejemplo contra el estándar de oro. La prueba integral puede activarse desde testthat.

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
