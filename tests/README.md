---
title: Pruebas de guri
date: '2026-11-17'
author: Codex
tipo: guía
---

# Pruebas

Hay dos comprobaciones distintas. Las rápidas detectan fallas de funciones y de la comparación. La integral ejecuta guri sobre una copia de la revista distribuida con el paquete y compara los resultados con el estándar de oro.

## Material de la comparación

| Material | Ubicación |
| --- | --- |
| Entradas: Word, YAML, CRediT, figuras y tablas | `inst/files-pkg/example/` |
| Productos de referencia: Markdown, LaTeX, HTML y JATS | `tests/golden/reference/` |
| Ejecuciones y productos nuevos, ignorados por Git | `tests/golden/runs/` |

El ejemplo distribuido es la única fuente de entradas. Git guarda las revisiones del estándar de oro y permite comparar versiones anteriores.

## Pruebas rápidas

Desde la raíz del paquete, en R:

```r
testthat::test_local()
```

Usan `testthat`, edición 3. Las comprobaciones rápidas usan casos pequeños de prueba; no generan los artículos de example ni acreditan la comparación editorial. No necesitan Pandoc, TinyTeX ni conexión. Comprueban inventario de artículos, organización de archivos sin alterar entradas, configuración de repositorios y el ciclo de comparación/aprobación. También se ejecutan mediante `R CMD check` y el workflow de revisión ya existente.

Agregar casos por comportamiento en `tests/testthat/test-*.R`. Para errores nuevos, primero conservar un caso que los reproduzca. Las carpetas temporales se crean y limpian con `withr`; no depender de archivos dejados por otra prueba.

## Comparación integral

La comparación genera todos los productos de referencia con `pdf = FALSE`. Se ejecuta sobre una copia del ejemplo, desde la raíz del paquete:

```r
withr::with_envvar(c(GURI_RUN_GOLDEN = "true"),
  testthat::test_local(filter = "integration")
)
```

La prueba usa la versión exacta que exige guri. Si ya tenés Pandoc 3.5 en una carpeta que guri no detecta, indicá esa ruta con `GURI_TEST_PANDOC`. Si te falta esa versión, instalala con `guri_install(pandoc = TRUE, tinytex = FALSE)`. Una diferencia hace fallar la prueba y el mensaje indica dónde está el informe. CRAN y la suite rápida omiten la conversión completa.

Para comparar y revisar una edición desde R, también podés ejecutar:

```r
source("tests/golden/run.R")
resultado <- golden_run()
resultado$comparison
```

Desde la terminal también podés ejecutar `Rscript tests/golden/run.R check`. Si tenés que indicar la carpeta de Pandoc, usá `golden_run(pandoc_dir = "C:/ruta/a/carpeta-con-pandoc")` en R. Podés hacer esta comparación sin instalar la distribución TinyTeX.

### Comprobar la compilación de PDF

Usá `Rscript tests/golden/run.R check-pdf` o `golden_run(pdf = TRUE)` desde R. Para ejecutarla desde `testthat`, agregá `GURI_TEST_PDF = "true"` junto a `GURI_RUN_GOLDEN`. Esta corrida usa el comportamiento por defecto de `guri_outputs()`, requiere TinyTeX y verifica que se generen los tres PDF.

Conviene ejecutarla si cambia el TeX de referencia, sus recursos (por ejemplo, figuras) o el entorno LaTeX. Para las comparaciones habituales alcanza con verificar el TeX junto con los otros productos.

### Validación de JATS

La prueba integral comprueba que cada XML se pueda leer y que su raíz sea `article`. Para verificar también su estructura, descomprimí el [XSD oficial de JATS Publishing 1.3 con MathML 2](https://public.nlm.nih.gov/projects/jats/publishing/1.3/xsd/JATS-Publishing-1-3-MathML2-XSD.zip) y conservá juntos los archivos del ZIP. Es la versión que declara la plantilla actual.

```r
withr::with_envvar(c(
  GURI_RUN_GOLDEN = "true",
  GURI_TEST_JATS_XSD = "C:/ruta/al/esquema/JATS-journalpublishing1-3.xsd"
), testthat::test_local(filter = "integration"))
```

También podés pasar `jats_xsd` a `golden_run()`. La comprobación usa `xml2`, que ya es una dependencia de guri, con el esquema local. Si un XML incumple el esquema, la prueba falla e indica el artículo y el error. Las reglas específicas de PMC y las recomendaciones de JATS4R se pueden revisar por separado.

### Resultados

Cada ejecución tiene su carpeta en `tests/golden/runs/`:

- `example/`: copia de las entradas de `inst/files-pkg/example`, sin salidas anteriores. También se copia la configuración `.guri` de la raíz cuando existe.
- `actual/`: productos nuevos, tal como fueron generados.
- `review/reference/` y `review/actual/`: copias normalizadas para comparar.
- `review/actual/*.diff`: diferencias de los archivos modificados.
- `generation.log`: llamada y mensajes del flujo real de guri.
- `report.md`: tabla de resultados; `run.yaml`: función ejecutada, argumentos, resultado por artículo, versiones y huellas de código/configuración/entradas/productos.

La referencia está en `tests/golden/reference/` y su estado en `reference.yaml`. Detecta archivos modificados, faltantes y nuevos. Exige Markdown, TeX, HTML, JATS, SciELO y AST nativo de cada artículo, el XML Crossref de los artículos con DOI y el Markdown de sus anexos. La edición de ejemplo suma **23 productos**. Un error de conversión impide aprobar esa ejecución.

La generación normal empieza con la función pública del paquete, cargado desde este proyecto:

```r
guri::guri_outputs(
  art_id = "all",
  issue = "vol10num1",
  journal = "example",
  verbose = TRUE,
  clean_files = TRUE,
  pdf = FALSE
)
```

La prueba prepara la copia y deja que guri seleccione y procese los artículos con sus comprobaciones, CRediT, metadatos, filtros, plantillas, anexos y organización final. No sustituye conversores ni llama directamente a Pandoc para convertir. La selección de la versión exacta queda a cargo de `guri_outputs()`, igual que en el flujo editorial.

Exige que `guri_outputs()` informe éxito para todos los artículos. Con esos productos, `guri_scielo()` genera los tres XML SciELO. Las pruebas rápidas comprueban el agrupamiento de tablas y el armado del lote, incluido un fallo de compresión simulado. La bibliografía y, si se pidió compilarlos, los PDF quedan en la copia generada. Se comprueba que el XML de Crossref se pueda leer y que su raíz sea `doi_batch`. La validación del esquema de Crossref se sigue en GURI_0005. Para JATS habitual se puede habilitar la [validación con XSD](#validación-de-jats). Los golden SciELO comparan el XML generado y comprueban el perfil SPS 1.9. La verificación editorial de entrega se hace con su esquema JATS 1.1 y las reglas SPS. En `example`, `art301` omite el resumen y sirve como caso de salida sin ese dato.

Códigos del comando: `0` coincide con referencia aprobada; `1` hay diferencias; `2` la referencia está pendiente de aprobación; `3` error o generación incompleta. En R se devuelve ese código en `resultado$status`, sin cerrar la sesión.

## Revisar una corrida

Desde la raíz del paquete, ejecutá `source("tests/golden/run.R")` y `resultado <- golden_run()`.

1. Abrí el `report.md` de la carpeta que devuelve `resultado$path`. La tabla marca cada producto como igual, cambiado, faltante o nuevo.
2. Por cada archivo que diga **cambió**, abrí el archivo `.diff` en `review/actual/`, junto a la copia del producto. Para ver el contexto completo en VS Code, compará el mismo archivo en `review/reference/` (anterior) y `review/actual/` (nuevo). Ambas copias usan la misma normalización que el comparador. Para abrir la vista lado a lado desde la terminal de VS Code, usá `code --diff "ruta/al/archivo-anterior" "ruta/al/archivo-nuevo"`.
3. Para ver el HTML o los PDF de una corrida con compilación, abrí los archivos generados en `example/<número>/<artículo>/_output/` dentro de la corrida. Las copias de `review/` son para comparar el código fuente.

### Limpiar corridas anteriores

Al cerrar una revisión, eliminá desde el Explorador las carpetas fechadas de corridas que ya no necesites. Conservá las que estén enlazadas como evidencia y la que todavía debas revisar o aprobar. Si borrás una corrida aprobada, el estándar de oro sigue guardado en `tests/golden/reference/` y `tests/golden/reference.yaml`, pero se pierde el informe de esa corrida.

Revisá el contenido antes de limpiar toda `tests/golden/runs/`. Conservá el esquema JATS local si lo usás para repetir las pruebas. La copia `example-original` y su inventario son archivos de la migración del ejemplo.

## Aprobar un cambio esperado

Si un cambio intencional modifica los productos de example, regenerarlos con guri y actualizar el estándar de oro como parte del mismo trabajo una vez revisadas las diferencias. Si los productos coinciden, conservar la referencia vigente.

1. Leer `report.md` y los cambios de cada producto. Abrir también el HTML/LaTeX cuando corresponda.
2. Corregir lo inesperado y volver a generar. La prueba nunca actualiza la referencia por fallar.
3. Después de la aprobación humana, ejecutar explícitamente:

```r
golden_accept(
  resultado$id,
  reviewer = "Nombre de quien aprueba",
  reason = "Qué cambios se revisaron y por qué se aceptan"
)
```

La función rechaza productos alterados o código/entradas que cambiaron desde la generación. Registra la decisión y reemplaza el conjunto de referencia; revisar su diff y registrarlo en Git junto con el cambio que lo justifica. No ejecutar `golden_accept()` automáticamente en CI.

## Cómo se genera la comparación

`golden_run()` copia las entradas y llama a `guri_outputs()`. Recoge Markdown, LaTeX, HTML, JATS, SciELO, Crossref y AST, empareja los archivos por ruta relativa y compara copias normalizadas. Los estados son `igual`, `cambió`, `faltante` y `nuevo`. Para los archivos que cambiaron, `waldo` muestra las líneas afectadas en los `.diff`. El informe incluye el resultado por archivo y las versiones efectivas quedan en `run.yaml`.

El comparador tolera solamente estas diferencias:

- BOM inicial y finales de línea CRLF/LF.
- Ruta técnica `config_path` en el YAML de cabecera de Markdown.
- Orden de atributos clave-valor de las figuras y tablas generadas por guri en Markdown y AST. Se comparan las claves, los valores, el ID y las clases. Los atributos duplicados se conservan en su orden original.
- En Crossref, el valor numérico de `timestamp` y el sufijo temporal de `doi_batch_id`.
- Números de versión en los campos del generador. En Markdown se reconoce `GURI_VERSION` en la cabecera. En HTML, el metadato `generator` y los créditos generados. En LaTeX, `pdfcreator`. En JATS, el metadato `Conversion Vendor` de guri.

Una cita nueva o eliminada, un título distinto, un cambio de ruta de imagen o una versión mencionada en el texto del artículo son cambios de contenido. Cualquiera de ellos produce una diferencia y, con una referencia aprobada, el comando sale con código `1`.

La cita de Cicero es parte del caso revisado. Ya está en el Word de entrada y en el estándar de oro. Su incorporación histórica fue un cambio editorial intencional. Si vuelve a cambiar, el comparador lo señalará.

## Git, distribución y próximos casos

Versionar la revista de ejemplo en `inst/files-pkg/example` y el estándar de oro y las herramientas dentro de `tests`. Las salidas nuevas se generan en `tests/golden/runs` y se ignoran; la referencia sólo cambia por aprobación explícita. Evitar reglas que ignoren extensiones completas: `float/TAB_01.html` y `TAB_01.tex` son entradas.

`.Rbuildignore` mantiene `tests/golden` fuera del paquete distribuido. La prueba integral se ejecuta desde una copia del repositorio; las pruebas rápidas sí viajan con el paquete. Una revista `example` que se genere manualmente en la raíz queda ignorada; las referencias de prueba se guardan en `tests`. `.gitattributes` conserva los bytes de las referencias para que la conversión automática CRLF/LF de Git no invalide sus huellas.

Para ampliar: casos mínimos de errores de filtros y metadatos; revisión visual de PDF con herramientas fijadas; versiones lingüísticas principal/traducción cuando exista ese contrato. Agregar cada caso al implementar o corregir ese comportamiento, sin convertir el ejemplo grande en la única prueba.

Criterios usados: [Testing basics](https://r-pkgs.org/testing-basics.html), [Designing your test suite](https://r-pkgs.org/testing-design.html) y [Advanced testing techniques](https://r-pkgs.org/testing-advanced.html): pruebas independientes, archivos de entrada explícitos, trabajo en copias y revisión de las referencias.
