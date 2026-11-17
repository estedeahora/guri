---
title: Prototipo de plantilla modular para Pandoc 3.5
date: '2026-11-17'
author: Codex
tipo: nota técnica
status: experimental
---

# Plantilla modular experimental

Este prototipo conserva el trabajo previo de adaptación a la división en parciales de Pandoc 3.5. Se movió desde inst/files-pkg/template/latex_3-5 sin alterar sus seis archivos. Data-raw está excluido del paquete distribuido.

El conversor sigue utilizando inst/files-pkg/template/template.latex o la plantilla personalizada de la revista. Esta carpeta no está conectada al flujo de producción.

## Pendientes comprobados

- La expansión directa con Pandoc 3.5 falla al buscar custom_journal.sty.
- Fonts, common e hypersetup difieren de los parciales oficiales 3.5; revisar las adaptaciones antes de sustituirlos.
- Resolver las dependencias de la plantilla y comprobar metadatos, personalizaciones de revista, figuras, tablas, referencias y PDF antes de integrarla.

La fijación de la dependencia a 3.5 se verifica sobre la plantilla que usa hoy el paquete y se registra por separado. Este prototipo no acredita compatibilidad con versiones posteriores.

Referencia: [notas oficiales de Pandoc 3.5](https://github.com/jgm/pandoc/releases/tag/3.5).
