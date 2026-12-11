# Traspaso · Kit de herramientas para proveedores de datos (MigraMar)

Actualizado: 9 de diciembre de 2026. Documento para retomar el trabajo en una nueva cuenta de Claude.

## 1. Qué es el proyecto

Kit para proveedores de datos del Plan Regional de Monitoreo de Especies Prioritarias del PET (MigraMar / CMAR). Los proveedores calculan sus indicadores anuales y la evaluación AVP (Ámbito de Variación Permisible) y entregan un CSV para la plataforma Marine Manager (Global Fishing Watch).

- **Sitio (Quarto book en GitHub Pages):** https://datamanagement-mgrmr.github.io/pet-proveedores-datos/
- **Repositorio (público):** github.com/datamanagement-mgrmr/pet-proveedores-datos
- **Copia local:** `C:\GitHub\pet-proveedores-datos` (fuente única y oficial; OneDrive `data_protocols-development` solo para archivo histórico y material interno).
- **Herramientas:** H1 Referencia metodológica (`referencia.qmd`) · H2 Plantillas de datos (`descargas/H2_plantillas-datos.xlsx`) · H3 App Shiny (`descargas/app.R`, publicada con Shinylive) + código de R de ejemplo (`codigo-ejemplo/codigo-R_calculo-indicadores-sinGAMM.qmd`) · H4 Catálogo de vocabulario (`descargas/H4_catalogo-vocabulario.xlsx`). Además el Manual (`manual.qmd`).

## 2. Estructura del repositorio (ver README.md)

| Carpeta o archivo | Qué es | Tipo |
|----|----|----|
| `index.qmd`, `manual.qmd`, `referencia.qmd`, `herramientas.qmd` | Páginas del sitio | Maestro |
| `descargas/` | H2, H4, `app.R`, CSV de ejemplo, presentación (maestros) + PDF del Manual y H1 y HTML del código (generados) | Maestro + generado |
| `codigo-ejemplo/` | `.qmd` del código de ejemplo; `quarto render codigo-ejemplo` deja el HTML en `descargas` | Maestro |
| `word/` | Genera los PDF del Manual y H1 en `descargas` (`quarto render word`; desde el 11 dic con Typst, ya no en Word). Letra en `word/fuentes` | Configuración |
| `mantenimiento/actualizar_app.R` | Copia `descargas/app.R` + H4 a `app/` y exporta `app-web/` con Shinylive | Configuración |
| `mantenimiento/` (documentación) | Este traspaso, `guia_interna_mantener_kit.docx` (Guía interna) y `anexo_app_shiny.docx` (Anexo de la app). Se actualizan junto con los cambios | Interno (el repo es público) |
| `app/`, `app-web/`, `docs/` | Generados: no se editan | Generado |

Rutina de publicación: editar maestros y hacer un commit por tema (los commits no publican; se pueden acumular) → antes de publicar: (si cambió app.R o H4) *Source* de `mantenimiento/actualizar_app.R` → `/c/quarto/bin/quarto.exe render word` / `render codigo-ejemplo` según aplique → `/c/quarto/bin/quarto.exe render` → revisar `docs/index.html` → commit de lo generado y Push en GitHub Desktop → verificar en incógnito. No hacer Push de un cambio a medias (ej. H4 nuevo sin la app que lo lee).

## 3. Cómo trabajar con la usuaria (importante)

- Está aprendiendo GitHub, Quarto y Shiny a la vez: explicaciones breves, en español, pasos concretos.
- **Cambios mínimos** al código, respetando el trabajo del equipo. Ir **por partes** (ella hace un commit por tema en GitHub Desktop).
- Dos modos: (a) Claude da instrucciones línea por línea (número de línea + texto exacto a reemplazar; ordenadas de abajo hacia arriba para que los números no se muevan) y ella edita; o (b) ella pide explícitamente que Claude edite el archivo directo. **No editar sin que lo pida; ante la duda, confirmar primero.**
- Al editar `app.R` directo: conservar finales de línea **CRLF**, editar siempre `descargas/app.R` (nunca `app/`), y probar antes de entregar (en la nube: `apt-get install r-base-core r-cran-shiny r-cran-bslib r-cran-readxl r-cran-dplyr r-cran-tidyr r-cran-ggplot2`, correr la app con `shiny::runApp` y Playwright con el CSV de ejemplo; descargar CSV y PDF).
- Quarto se corre como `/c/quarto/bin/quarto.exe` (el Quarto de RStudio falla por una tilde en la ruta del usuario).
- **Repositorio público:** nunca subir datos de monitoreo, contraseñas ni datos personales. `contact_email` se guarda en el CSV solo para uso interno: no va en `description` ni en el PDF.
- Recargar el sitio con Ctrl + Shift + R o en incógnito (el navegador guarda versiones viejas).

## 4. Estado actual (hecho)

- Referencia Parte 2 desde el indicators master; H2 `datos_calculados` (columnas: species, indicator, area, analysis, dispersion_type, baseline_years, P10–P75, años `observado;dispersión;predicho` con 2 decimales, significance_p, Estimated_initial_value, Estimated_final_value, Net_percent_range, data_owner, data_owner_website, contact_name, contact_email, description, downloadable). Columnas GAMM se mantienen vacías. Pero se debe reemplazar esta plantilla por la nueva versión donde se corrigieron errores. Ella te lo brindará.
- App y código de ejemplo: sin correo en texto público/PDF; unidad escrita por el proveedor y eje Y desde el catálogo (`eje_y_es`); "réplicas" (sin "independientes"); asteriscos \* (Herramienta 1) y \*\* (acordado con MigraMar) en el paso 3.
- **Línea base automática (app.R, 9 dic, con commit; ya la publicó):**
  - El proveedor marca la duración (5 o 10 años). La app elige los años: 5 años = primeros 5 años con ≥ 20 réplicas dentro de un rango de 10 años; 10 años = primeros 10 años con valor anual dentro de un rango de 20 años. Valor directo: basta con 1 valor por año.
  - Si no se cumple: "Aún no se calcula el AVP"; igual entrega CSV y PDF con valores anuales (P10–P75 y `baseline_years` vacíos, puntos grises, línea base "aún no definida").
  - Aviso informativo por años posteriores al inicio de la línea base, fuera de ella, con \< 20 réplicas.
  - `baseline_years` = rango "año inicial-año final"; los años exactos van en `description` ("Años de línea base: …") y en el PDF.
- Documentos internos en Word, ahora en `mantenimiento/`: *Guía interna* (actualizada el 9 dic: commit antes de generar; render solo antes del Push) y *Anexo de la app* (aún describe la app anterior).
- **H2 y H4 nuevos (9 dic, commit hecho, sin Push):**
  - H4: hojas de la plataforma `species`, `indicator`, `area`, `dispersion_type`, `analysis`, `model` (columna `id` en todas) + hoja propia del Kit `indicator_species` (`codigo_corto`, `species`, `indicator`, `nota`; viene del indicators master vía el H4 anterior) + `readme`. Se quitaron espacios sobrantes (incluidos los ids `etp` y `monte_submarino_paramount`).
  - H2: hojas `readme_crudos`, `data_crudos`, `readme_calculados`, `data_calculados`. Crudos en inglés (`area`, `date`, `day`, `month`, `year`, `value`, `effort_1`, `effort_2`), sin columnas del proveedor. Calculados: columnas nuevas `model`, `significance_p_model`, `estimated_initial_value`, `estimated_final_value`, `net_change_percent`; `analysis` = códigos unidos con `&` sin espacios (`observado&predicho_por_modelo`); p \< 0.001 se escribe `<0.001`.
  - **`downloadable` se eliminó** de la plantilla (la usuaria la llena a mano para la plataforma): la app y el código no deben escribirla.
  - `description` (en la plataforma: "Comments") ya **no** lleva los datos del proveedor: la plataforma los muestra aparte como "Fuente de datos" a partir de `data_owner`, `data_owner_website` y `contact_name`. El PDF de revisión imita esa tarjeta (Modelo / Comentarios / Fuente de datos), de forma aproximada.
  - Las descripciones de `readme_calculados` son neutras (no dicen "se escribe a mano"): alguien podría preparar el archivo con otro código.

## 5. Próximo gran paso: armonizar con la nueva H2 y el nuevo H4

La usuaria tiene una **nueva plantilla de datos calculados** (cambios menores) y **nuevos catálogos de vocabulario** (las áreas ahora tienen país y tipo de área, más otras correcciones). Revisar las diferencias y ajustar todo lo afectado:

1.  `descargas/H2_plantillas-datos.xlsx` y `descargas/H4_catalogo-vocabulario.xlsx`: reemplazar por las versiones nuevas (mismos nombres).
2.  `descargas/app.R`: lectura del catálogo (hojas y columnas por nombre: `especie_id`, `indicador_id`, `area_id`, `dispersion_id`, `analisis_id`), tabla final (sección `# IV`) según las columnas nuevas, textos.
3.  `codigo-ejemplo/…sinGAMM.qmd`: mismos cambios que la app, **incluida la línea base automática** (aún tiene la lógica anterior de 15 réplicas y extensión a 10 años). Incluso se debe crear un nuevo set de datos ficticios.
4.  `referencia.qmd` (Parte 1 §2 línea base y réplicas; Parte 2 si cambian códigos/columnas) y `manual.qmd` (pasos, figuras 2 y 3, línea base automática).
5.  H2 `diccionario_calculados`:
    - `baseline_years`: "Rango de la línea base, del primer al último año (año inicial-año final). La línea base tiene 5 o 10 años efectivos según el indicador (Herramienta 1). Si hubo años sin datos o excluidos, el rango puede abarcar más años que los efectivos: por ejemplo, 2018-2023 con 5 años efectivos (sin 2020). Los años exactos se detallan en la columna `description`." Ejemplo `2018-2023`; vacío si aún no hay línea base.
    - Ejemplo de `description`: incluir "Años de línea base: 2018, 2019, 2021, 2022, 2023."
    - Revisar en la versión nueva: decía "redondeados a 3 decimales" (son 2), "valoeres" y un espacio faltante antes de "Los".
6.  ~~CSV de ejemplo~~: resuelto (10 dic). Nuevo `descargas/ejemplo_ficticio_SLE-01_parque_nacional_isla_coco.csv` (Latin1): 2012–2025, 20–25 réplicas por año salvo 2015 (12) y 2020 (8), sin columnas del proveedor. Línea base de 5 años = 2012, 2013, 2014, 2016, 2017 (igual al ejemplo del readme del H2); aparecen las 5 categorías. Se genera con semilla fija (`mantenimiento/generar_datos_ficticios.R`). El CSV viejo (`…_cocos_island.csv`) se borra; `codigo/` (copia vieja) aún lo nombra.
7.  Publicar: `actualizar_app.R`, `render word`, `render codigo-ejemplo`, `render`, Commit y Push.

## 6. Cambios de funcionalidad pendientes (app y código de ejemplo)

1.  **Reglas del indicador automáticas:** al elegir el indicador, el estadístico anual, el tipo de interpretación (A/B) y la duración de la línea base (5/10) se fijan según la Herramienta 1. Requiere columnas en H4 `indicador_id` (del indicators master: `estadistico_anual`, `tipo_interpretacion`, `linea_base_anios`); verificar si el H4 nuevo ya las trae. Nota: SLE-07, RTY-06 y CMA-06 son "Valor directo" con dispersión "Desviación estándar": es intencional, no cambiar.
2.  **Datos del proveedor escritos a mano:** institución, página web, punto de contacto y correo como casillas; quitar la opción de tomarlos de columnas del archivo.
3.  **Fecha en la sección de columnas:** el proveedor indica sus columnas de día, mes y año; explicar que su archivo original debe tenerlas así; la app/código las une en una "fecha". *Por confirmar con la usuaria:* ¿siempre tres columnas separadas o puede haber una sola columna de fecha? ¿Para qué se usa la fecha además del año (el valor anual hoy sale solo del año)?
4.  **Áreas por país y tipo:** en el paso 3, filtrar el área por país y tipo de área (columnas nuevas del H4).
5.  **(No prioritario) Filtros opcionales de datos:** filtrar especie, fechas o sitios dentro de un archivo, con advertencias sobre sitios y épocas centinela acordados con MigraMar y sobre datos bien depurados (una errata hace que el filtro omita datos).
6.  Opcional: los cuadros P10–P75 del paso 4 muestran "NA" cuando aún no hay AVP.
7.  Actualizar las imágenes y la pptx según todos los demás cambios.
8.  Actualizar el manual y cualquier otro texto afectado por los cambios.

## 7. Otros pendientes (tal vez algunos se resuelve con el nuevo H2 y H4)

- ~~Logo de Rewild~~: agregado en la portada de la presentación (10 dic); en el sitio ya estaba en `images/logos_organizaciones.png`.

- **Modelo estadístico de tendencia (fase 2):** el tipo de modelo por indicador (GAM, GAMM u otro) aún se decide en equipo y con un estadístico; propuesta en el documento "Árbol de decisión para el análisis de tendencia (GAM / GAMM)" y en el indicators master (columnas AF–AM, hoja 06). La estructura de datos (H2: `analysis`, `model`, columnas del modelo; H4: hoja `model`) ya lo permite, pero la app y el código de ejemplo solo calculan el AVP. En los textos del Kit se habla de "modelo estadístico" en general, no de GAMM.

- **Fechas de versión (11 dic):** cada archivo de `descargas` lleva su propia fecha ("Versión del …"), porque no todos cambian en cada publicación: Manual y Referencia (línea de arriba del .qmd), H2 y H4 (celda A1 de las hojas readme), app.R (comentario inicial y `version_app`, visible al pie de la app), código de ejemplo (`date:` del .qmd) y presentación (portada). Al cambiar un archivo, se actualiza solo su fecha.

- **Global Fishing Watch y Marine Manager:** agregar el logo de Global Fishing Watch y añadir el enlace a Marine Manager cuando el portal esté listo.

- **Formato de archivo para indicadores de recaptura** (reavistamientos, foto-identificación, tasas de crecimiento): aún no está claro qué formato esperar; tal vez la app no pueda leerlos. Definir el formato y si la app los acepta.

- **Varios propietarios del dato (futuro):** a veces hay colaboradores para un mismo indicador. Hoy `data_owner`, `data_owner_website`, `contact_name` y `contact_email` admiten uno solo; hay que definir con la plataforma cómo indicar varios. **Pendiente: escuchar la solución que propone el ingeniero de la plataforma para casos con más de un propietario del dato en una misma línea (indicador).**

- **Valor directo anual y `analysis`:** por definir con expertos. La intención es aplicar AVP y el modelo estadístico de tendencia también a los indicadores de pesca que el Kit trata como "valor directo anual" (como dice el indicators master). Por ahora la app pone `observado` si hay AVP y `no_analisis` si no hay línea base.

- **Indicadores y especies nuevos del catálogo** (`giant_manta`, `sailfish` y 9 indicadores de `indicator` sin renglón en `indicator_species`): aún no están en el indicators master ni tienen parámetros. No van en la Referencia por ahora; cuando se definan, agregar su `codigo_corto` en `indicator_species` y su fila en la Parte 2.

- RTY-02 corresponde a `effective_population_size_based_on_genetics`, pero se deja sin id en `indicator_species` porque por ahora no es relevante.

- Avisar a los ingenieros de la plataforma que en su vocabulario los ids `"etp "` y `" monte_submarino_paramount"` traen espacios (en el H4 del Kit ya se quitaron).

- Figuras del Manual (10 dic): Fig. 2 (correspondencia de columnas) se rehízo desde `mantenimiento/figuras/fig2_correspondencia-columnas.html` (abrir en el navegador y capturar a 2x); Fig. 3 se rehará en el commit de parámetros predefinidos (capturas de la app final). Fig. 1 sigue vigente.

- ~~Anexo de la app, sección 4~~: actualizado el 11 dic (capturas numeradas nuevas, tabla de piezas y números de línea). La Guía interna también (CSV nuevo, mapa de `mantenimiento/`, fila de dependencias Referencia → H4, y diseño con cada sección en página nueva).

- **Parámetros predefinidos por indicador (hecho, commit 6):** estadístico anual, interpretación y duración de la línea base son columnas de `indicator_species` (H4): `estadistico_anual`, `interpretacion`, `anios_linea_base`, tomados de la Referencia (si cambia la Referencia, actualizarlas); la app los muestra sin dejar cambiarlos y el proveedor solo escribe la unidad. Decisiones (10 dic): interpretación "Por definir" (8) → no se calcula AVP; línea base "No aplica (modelo poblacional propio)" (4, CMR) → solo valores anuales, sin AVP ni modelo (`no_analisis`); indicadores nuevos sin código corto siguen fuera de la app. El código de R de ejemplo sigue con parámetros escritos a mano.

- Presentación (10 dic): actualizadas las diapositivas 1, 3, 6, 7, 8, 9 y 10 (hojas nuevas, app en línea, capturas nuevas, `description` sin fuente). El PDF se exporta con LibreOffice (Impress). La diapositiva 4 aún muestra miniaturas del Manual anterior (detalle menor).

- Guía interna: la Fig. 2 (recorrido de un cambio) puede mostrar el orden viejo (generar antes del commit); revisar la imagen.

- ~~H4: área duplicada, 11 áreas 12NM sin `label_en`~~: resuelto en el H4 nuevo.

- Manual y Términos de uso: el correo es interno ("escriba a MigraMar y le pondremos en contacto"); la plataforma permitirá descargar el gráfico con créditos (redactarlo sin asustar al proveedor).

- Presentación (`descargas/presentacion-kit.pptx` y su PDF): revisar contra los cambios.

- Guía interna y Anexo de la app: actualizar con la línea base automática y los cambios de funcionalidad; añadir el flujo de Releases para versiones oficiales.

- Optimización del código (más adelante): posible archivo de funciones compartidas entre app y código de ejemplo.
