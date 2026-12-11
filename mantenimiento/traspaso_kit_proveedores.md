# Referencia interna · Kit de herramientas para proveedores de datos (MigraMar)

Actualizado: 11 de diciembre de 2026. Documento de consulta para quien mantiene el Kit: qué es, cómo está organizado, cómo se publica y por qué se decidió cada cosa. El paso a paso está en la *Guía interna* (`guia_interna_mantener_kit.docx`) y los pendientes se siguen en los **Issues** del repositorio.

## 1. Qué es el proyecto

Kit para proveedores de datos del Plan Regional de Monitoreo de Especies Prioritarias del PET (MigraMar / CMAR). Los proveedores calculan sus indicadores anuales y la evaluación AVP (Ámbito de Variación Permisible) y entregan un CSV para la plataforma Marine Manager (Global Fishing Watch).

- **Sitio (Quarto book en GitHub Pages):** https://datamanagement-mgrmr.github.io/pet-proveedores-datos/
- **Repositorio (público):** github.com/datamanagement-mgrmr/pet-proveedores-datos
- **Copia local:** `C:\GitHub\pet-proveedores-datos` (fuente única y oficial; OneDrive `data_protocols-development` solo para archivo histórico y material interno).
- **Herramientas:** H1 Referencia metodológica (`referencia.qmd`) · H2 Plantillas de datos (`descargas/H2_plantillas-datos.xlsx`) · H3 App Shiny (`descargas/app.R`, publicada con Shinylive) + código de R de ejemplo (`codigo-ejemplo/codigo-R_calculo-indicadores-sinGAMM.qmd`) · H4 Catálogo de vocabulario (`descargas/H4_catalogo-vocabulario.xlsx`). Además el Manual (`manual.qmd`).

## 2. Estructura del repositorio (ver también README.md)

| Carpeta o archivo | Qué es | Tipo |
|----|----|----|
| `index.qmd`, `manual.qmd`, `referencia.qmd`, `herramientas.qmd` | Páginas del sitio | Maestro |
| `descargas/` | H2, H4, `app.R`, CSV de ejemplo y presentación (maestros) + PDF del Manual y de la Referencia y HTML del código (generados) | Maestro + generado |
| `codigo-ejemplo/` | `.qmd` del código de ejemplo; `render codigo-ejemplo` deja el HTML en `descargas` | Maestro |
| `word/` | Genera los PDF del Manual y de la Referencia en `descargas` (`render word`, con Typst). La letra está en `word/fuentes` | Configuración |
| `images/` | Logos y figuras del Manual | Maestro |
| `.github/ISSUE_TEMPLATE/` | Plantillas de Issues (una por tipo de cambio) | Configuración |
| `mantenimiento/actualizar_app.R` | Copia `descargas/app.R` + H4 a `app/` y exporta `app-web/` con Shinylive | Configuración |
| `mantenimiento/generar_datos_ficticios.R` | Crea el CSV de ejemplo (semilla fija) | Configuración |
| `mantenimiento/figuras/` | Fuentes HTML de la Fig. 2 del Manual y de la figura de revisión de calidad (abrir en el navegador y capturar a 2x) | Maestro |
| `mantenimiento/` (documentación) | Este documento, la *Guía interna* y el *Anexo de la app* (Word) | Interno (el repo es público) |
| `app/`, `app-web/`, `docs/` | Generados: no se editan | Generado |

## 3. Publicar y buenas prácticas

- **Rutina:** editar maestros y hacer un commit por tema (los commits no publican; se pueden acumular) → antes de publicar: *Source* de `mantenimiento/actualizar_app.R` (si cambió `app.R` o el H4) → `render word` (si cambió el Manual o la Referencia) → `render codigo-ejemplo` (si cambió el código) → `render` → revisar `docs/index.html` → commit de lo generado y Push → verificar en incógnito. No hacer Push de un cambio a medias (ej. H4 nuevo sin la app que lo lee).
- Quarto se corre como `/c/quarto/bin/quarto.exe` (el Quarto de RStudio falla por una tilde en la ruta del usuario).
- Editar siempre `descargas/app.R`, nunca `app/`: el script copia `descargas` → `app` y borra lo que haya.
- **Fecha de versión:** cada archivo de `descargas` lleva su propia fecha ("Versión del …"), porque no todos cambian en cada publicación. Se cambia a mano, solo en el archivo que cambió: Manual y Referencia (línea de arriba del `.qmd`), H2 y H4 (celda A1 de las hojas readme), `app.R` (comentario inicial y `version_app`, visible al pie de la app), código de ejemplo (`date:` del `.qmd`) y presentación (portada).
- **Repositorio público:** nunca subir datos de monitoreo, contraseñas ni datos personales; tampoco en los Issues.
- Recargar el sitio con Ctrl + Shift + R o en incógnito (el navegador guarda versiones viejas).

## 4. Decisiones tomadas (por qué el Kit es así)

**Estructura de datos (H2 y H4, dic 2026, acordada con los ingenieros de la plataforma)**

- H4: hojas de la plataforma `species`, `indicator`, `area`, `dispersion_type`, `analysis`, `model` (columna `id` en todas) + hoja propia del Kit `indicator_species` + `readme`. En el H4 del Kit se quitaron espacios sobrantes de los ids (ej. `etp`, `monte_submarino_paramount`).
- `indicator_species` la mantiene MigraMar (viene del indicators master): `codigo_corto` (ej. SLE-01) y los parámetros de la Referencia, parte 2 (`estadistico_anual`, `interpretacion`, `anios_linea_base`). Si cambia la Referencia, se actualizan estas columnas.
- H2: hojas `readme_crudos`, `data_crudos`, `readme_calculados`, `data_calculados`. Crudos en inglés (`area`, `date`, `day`, `month`, `year`, `value`, `effort_1`, `effort_2`), sin columnas del proveedor. Calculados: `analysis` = códigos unidos con `&` sin espacios (`observado&predicho_por_modelo`); p < 0.001 se escribe `<0.001`; valores con 2 decimales. Las descripciones del readme son neutras (alguien puede preparar el archivo con su propio código).
- `downloadable` no está en la plantilla: MigraMar la llena a mano para la plataforma; la app y el código no la escriben.
- `description` (en la plataforma: "Comments") no lleva los datos del proveedor: la plataforma los muestra aparte como "Fuente de datos" a partir de `data_owner`, `data_owner_website` y `contact_name`. `data_owner_website` empieza con `https://`. `contact_email` va en el CSV solo para uso interno: no aparece en `description` ni en el PDF. Los datos del proveedor se escriben a mano en la app, no se toman de columnas del archivo.

**Cálculo (app y código de ejemplo)**

- Línea base automática: 5 años = primeros 5 años con ≥ 20 réplicas dentro de un rango de 10 años; 10 años = primeros 10 años con valor anual dentro de un rango de 20 años; valor directo: basta 1 valor por año. Si no se cumple, se entregan solo los valores anuales (sin AVP; P10–P75 y `baseline_years` vacíos). `baseline_years` = "año inicial-año final"; los años exactos van en `description` y en el PDF.
- Los parámetros del indicador vienen del H4 y el proveedor no los cambia; solo escribe la unidad. Interpretación "Por definir" → no se calcula AVP. Línea base "No aplica (modelo poblacional propio)" (indicadores de captura-marca-recaptura) → solo valores anuales, sin AVP ni modelo (`analysis` = `no_analisis`).
- `analysis`: la app pone `observado` si hay AVP y `no_analisis` si no hay línea base.
- SLE-07, RTY-06 y CMA-06 son "Valor directo" con dispersión "Desviación estándar": es intencional.
- Indicadores y especies del catálogo sin `codigo_corto` (ej. `giant_manta`, `sailfish` y 9 indicadores de `indicator`) quedan fuera de la app y de la Referencia hasta que se definan sus parámetros. RTY-02 corresponde a `effective_population_size_based_on_genetics`, pero se deja sin id porque por ahora no es relevante.
- Los textos del Kit hablan de "modelo estadístico" en general, no de GAMM: el tipo de modelo depende del indicador.
- El código de ejemplo calcula lo mismo que la app, pero sus parámetros se escriben a mano (no los lee del H4).

**Documentos**

- El Manual y la Referencia se descargan en PDF (Typst, desde los mismos `.qmd`), ya no en Word.
- La figura de revisión de calidad del Manual va sin número, para no mover la numeración de las Fig. 1 a 3.
- El CSV de ejemplo (`ejemplo_ficticio_SLE-01_parque_nacional_isla_coco.csv`, Latin1) tiene 2012–2025, 20–25 réplicas por año salvo 2015 (12) y 2020 (8); su línea base de 5 años es 2012, 2013, 2014, 2016, 2017, igual al ejemplo del readme del H2.

## 5. Pendientes

Desde diciembre de 2026 los pendientes se siguen en los **Issues** del repositorio. Esta lista es la que se pasa a Issues; una vez creados, se puede borrar esta sección.

- **Decidir:** varios propietarios del dato en una misma línea (indicador): escuchar la solución que propone el ingeniero de la plataforma.
- **Decidir:** formato de archivo para indicadores de recaptura (reavistamientos, foto-identificación, tasas de crecimiento) y si la app puede leerlos.
- **Decidir:** valor directo anual y `analysis`: aplicar AVP y modelo estadístico también a los indicadores de pesca de "valor directo anual" (por definir con expertos).
- **Decidir:** modelo estadístico de tendencia (fase 2): tipo de modelo por indicador (GAM, GAMM u otro), con el equipo y un estadístico. Propuesta en el documento "Árbol de decisión…" y en el indicators master (columnas AF–AM, hoja 06). La estructura de datos ya lo permite; la app y el código solo calculan el AVP.
- **Decidir:** fecha en los datos crudos: ¿siempre día, mes y año en columnas separadas, o puede haber una sola columna de fecha? ¿Para qué se usa la fecha además del año?
- **Decidir:** parámetros de los indicadores y especies nuevos del catálogo, para agregarlos a `indicator_species` y a la Referencia, parte 2.
- **Sitio:** agregar el logo de Global Fishing Watch y el enlace a Marine Manager cuando el portal esté listo.
- **Plataforma:** avisar a los ingenieros que en su vocabulario los ids `"etp "` y `" monte_submarino_paramount"` traen espacios.
- **Manual:** términos de uso: el correo es interno ("escriba a MigraMar y le pondremos en contacto"); la plataforma permitirá descargar el gráfico con créditos (redactarlo sin asustar al proveedor).
- **Presentación:** la diapositiva 4 aún muestra miniaturas del Manual anterior (detalle menor).
- **Guía interna:** revisar que la Fig. 2 (recorrido de un cambio) muestre el orden actual (commit antes de generar).
- **App (no prioritario):** filtros opcionales de datos (especie, fechas o sitios dentro de un archivo), con advertencias sobre sitios y épocas centinela y sobre datos bien depurados.
- **Limpieza del repo:** borrar las copias viejas `codigo/` y `scripts/actualizar_app.R`.
- **Código (más adelante):** posible archivo de funciones compartidas entre la app y el código de ejemplo.
