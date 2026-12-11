# =============================================================================
# Herramienta 3 · Aplicación de cálculo de indicadores con AVP
# Plan Regional de Monitoreo de Especies Prioritarias del PET · MigraMar
# Versión del 11 de diciembre de 2026 (cámbiela también en version_app, abajo)
#
# Misma lógica que el código de R (sin modelo estadístico de tendencia), presentada como una
# aplicación donde el usuario solo sube su archivo, rellena espacios y elige
# opciones.
#
# Cómo abrirla: abra este archivo en RStudio y dé clic en "Run App".
# Coloque el Catálogo de vocabulario ("H4_catalogo-vocabulario.xlsx") en la
# misma carpeta para que especie, indicador y área se elijan de una lista.
#
# Cómo está organizado (vea el panel "Outline" de RStudio, arriba a la derecha):
#   1. Paquetes y opciones
#   2. Catálogo de vocabulario (Herramienta 4)
#   3. Cálculo del indicador (Secciones II a IV del código de R)
#   4. Gráficos
#   5. Textos en oraciones
#   6. Reporte de revisión en PDF
#   7. Interfaz: lo que ve el usuario (pasos 1 a 4)
#   8. Servidor: lo que hace la app en cada paso
#   9. Iniciar la aplicación
# =============================================================================

# 1. Paquetes y opciones -------------------------------------------------------
version_app <- "11 de diciembre de 2026"  # se muestra al pie de la aplicación
paquetes <- c("shiny", "bslib", "ggplot2", "dplyr", "tidyr", "readxl")
faltantes <- paquetes[!(paquetes %in% installed.packages()[, "Package"])]
if (length(faltantes) > 0) install.packages(faltantes)
suppressPackageStartupMessages({
  library(shiny); library(bslib); library(ggplot2); library(dplyr); library(tidyr)
})
library(grid)

options(shiny.maxRequestSize = 50 * 1024^2)   # archivos de hasta 50 MB

# 2. Catálogo de vocabulario (Herramienta 4) -----------------------------------
archivo_catalogo <- "H4_catalogo-vocabulario.xlsx"

# Carpeta donde está este app.R (por si R está trabajando en otra carpeta)
carpeta_app <- tryCatch(dirname(normalizePath(sys.frame(1)$ofile)), error = function(e) getwd())

# Busca el catálogo en la carpeta de trabajo y en la carpeta de la aplicación.
# Acepta el nombre exacto o cualquier .xlsx cuyo nombre contenga "catalogo" (ej. catalogo-campos-proveedores.xlsx).
buscar_catalogo <- function() {
  carpetas <- unique(c(getwd(), carpeta_app))
  candidatos <- c(file.path(carpetas, archivo_catalogo),
                  unlist(lapply(carpetas, list.files, pattern = "^[^~].*catalogo.*\\.xlsx$",
                                ignore.case = TRUE, full.names = TRUE)))
  candidatos <- unique(candidatos[file.exists(candidatos)])
  if (length(candidatos)) candidatos[1] else NULL
}

# Lee el catálogo. Devuelve los datos, o NULL y el motivo del error para mostrarlo al usuario.
leer_catalogo <- function(ruta) {
  if (is.null(ruta) || !file.exists(ruta))
    return(list(datos = NULL, ruta = ruta,
                error = paste0("No se encontró el archivo '", archivo_catalogo, "' en: ",
                               paste(unique(c(getwd(), carpeta_app)), collapse = " | "))))
  leer_desde <- function(r) {
    leer <- function(hoja) suppressMessages(readxl::read_excel(r, sheet = hoja))
    esp <- leer("species")
    # Indicadores por especie: la hoja indicator_species (del Kit) da el código corto de cada
    # indicador y especie; la hoja indicator (de la plataforma) da sus nombres y el título del eje Y.
    ind <- leer("indicator_species") %>%
      filter(!is.na(codigo_corto), !is.na(indicator)) %>%
      left_join(leer("indicator") %>% select(id, label_es_long, y_axis_es), by = c("indicator" = "id"))
    are <- leer("area") %>%
      mutate(country = ifelse(is.na(country) | country == "NA", "Regional (PET)", country),
             tipo_txt = c(MPA = "Área marina protegida", `Study Site` = "Sitio de estudio")[type],
             tipo_txt = ifelse(is.na(tipo_txt), type, tipo_txt))
    list(especies = esp, indicadores = ind, areas = are)
  }
  intento <- tryCatch(leer_desde(ruta), error = function(e) e)
  # En Windows, una ruta con tildes (ej. "Lucía") puede impedir la lectura: se reintenta con la ruta corta
  if (inherits(intento, "error") && .Platform$OS.type == "windows")
    intento <- tryCatch(leer_desde(utils::shortPathName(ruta)), error = function(e) intento)
  if (inherits(intento, "error"))
    return(list(datos = NULL, ruta = ruta,
                error = paste0("Se encontró el catálogo (", ruta, ") pero no se pudo leer: ",
                               conditionMessage(intento),
                               ". Revise que no esté abierto en Excel y que tenga las hojas species, indicator, indicator_species y area.")))
  list(datos = intento, ruta = ruta, error = NULL)
}

colores_avp <- c("Crítico" = "#8B0000", "Alerta" = "#FF8C00", "Estable" = "#FFD700",
                 "Bueno" = "#90EE90", "Muy Bueno" = "#006400")
niveles_avp <- names(colores_avp)
`%||%` <- function(a, b) if (is.null(a)) b else a

f2 <- function(x, d = 2) formatC(round(x, d), format = "f", digits = d)

# 3. Cálculo del indicador (Secciones II a IV del código de R) -----------------
# Devuelve una lista con los resultados y los mensajes para el usuario.
calcular_indicador <- function(df_crudo, cfg) {
  msj <- list()
  aviso <- function(tipo, texto) msj[[length(msj) + 1]] <<- list(tipo = tipo, texto = texto)
  fallar <- function(texto) { aviso("error", texto); return(list(ok = FALSE, mensajes = msj)) }

  ## II.1 Verificar que el archivo tenga información ----
  if (nrow(df_crudo) == 0 || ncol(df_crudo) == 0)
    return(fallar("El archivo no contiene datos válidos. Revise que cargó el archivo correcto."))

  ## II.2 Homologación de nombres de columnas ----
  df_crudo$Anio  <- suppressWarnings(as.integer(df_crudo[[cfg$col_anio]]))
  df_crudo$Valor <- suppressWarnings(as.numeric(df_crudo[[cfg$col_valor]]))
  if (all(is.na(df_crudo$Anio)))  return(fallar(paste0("La columna de año ('", cfg$col_anio, "') no contiene años válidos.")))
  if (all(is.na(df_crudo$Valor))) return(fallar(paste0("La columna del valor ('", cfg$col_valor, "') no contiene números. Revise que los decimales usen punto.")))

  ## II.3 Datos del proveedor (escritos a mano en el paso 2) ----
  meta_institucion <- trimws(cfg$dato_institucion)
  meta_dueno       <- trimws(cfg$dato_dueno)
  meta_contacto    <- trimws(cfg$dato_contacto)
  meta_web         <- if (nzchar(trimws(cfg$web))) trimws(cfg$web) else NA_character_
  # La plataforma pide que la página web empiece con https://
  if (!is.na(meta_web)) meta_web <- paste0("https://", sub("^https?://", "", meta_web, ignore.case = TRUE))

  ## II.4 Estandarización por esfuerzo de muestreo ----
  if (cfg$tipo_esfuerzo == "simple") {
    df_crudo$Esfuerzo <- suppressWarnings(as.numeric(df_crudo[[cfg$esf1]]))
    df_crudo$Valor <- df_crudo$Valor / df_crudo$Esfuerzo
    aviso("ok", paste0("Valor dividido entre el esfuerzo de la columna '", cfg$esf1, "'."))
  } else if (cfg$tipo_esfuerzo == "compuesto") {
    df_crudo$Esfuerzo <- suppressWarnings(as.numeric(df_crudo[[cfg$esf1]]) * as.numeric(df_crudo[[cfg$esf2]]))
    df_crudo$Valor <- df_crudo$Valor / df_crudo$Esfuerzo
    aviso("ok", paste0("Valor dividido entre el esfuerzo compuesto '", cfg$esf1, "' × '", cfg$esf2, "'."))
  } else {
    aviso("ok", "Indicador ya estandarizado (sin división por esfuerzo).")
  }

  ## II.5 Eliminar filas vacías o incompletas ----
  n_antes <- nrow(df_crudo)
  df_crudo <- df_crudo[!is.na(df_crudo$Anio) & !is.na(df_crudo$Valor) & is.finite(df_crudo$Valor), ]
  if (n_antes > nrow(df_crudo))
    aviso("aviso", paste(n_antes - nrow(df_crudo), "fila(s) sin año o sin valor válido se excluyeron del cálculo."))

  ## II.6 Años con datos ----
  anios_unicos <- sort(unique(df_crudo$Anio))
  aviso("ok", paste0("Años con datos: ", min(anios_unicos), " a ", max(anios_unicos),
                     " (", length(anios_unicos), " años)."))

  ## III.A Línea base automática (Herramienta 1) ----
  # · Línea base de 5 años: los primeros 5 años con ≥ 20 réplicas, dentro de un rango de 10 años.
  # · Línea base de 10 años: los primeros 10 años con valor anual, dentro de un rango de 20 años.
  # · Valor directo (un valor por año): basta con que el año tenga valor.
  # Si no se cumple, se reportan solo los valores anuales, sin AVP (avp_ok = FALSE).
  # Tampoco hay AVP si el indicador no lo usa (cfg$sin_avp: interpretación por definir o
  # línea base que no aplica, según la hoja indicator_species del Catálogo).
  sin_avp <- cfg$sin_avp %||% ""
  n_anios_base <- cfg$anios_base
  eventos_por_anio <- df_crudo %>% count(Anio, name = "n_eventos")
  anios_base <- integer(0)
  min_replicas <- 1
  if (!nzchar(sin_avp)) {
    min_replicas <- if (n_anios_base == 5 && cfg$tipo_metrica != "valor_directo") 20 else 1
    rango_max    <- if (n_anios_base == 5) 10 else 20
    anios_validos <- eventos_por_anio$Anio[eventos_por_anio$n_eventos >= min_replicas]
    for (a in anios_validos) {   # recorre los años en orden hasta encontrar un rango que cumpla
      candidatos <- anios_validos[anios_validos >= a & anios_validos <= a + rango_max - 1]
      if (length(candidatos) >= n_anios_base) { anios_base <- head(candidatos, n_anios_base); break }
    }
    requisito <- if (min_replicas > 1) paste0("≥ ", min_replicas, " réplicas") else "valor anual"
  }
  avp_ok <- length(anios_base) > 0
  if (nzchar(sin_avp)) {
    anio_inicio_base <- anio_final_base <- NA
    aviso("aviso", paste0("No se calcula el AVP para este indicador: ", sin_avp, ". Se reportan solo los valores anuales."))
  } else if (avp_ok) {
    anio_inicio_base <- min(anios_base); anio_final_base <- max(anios_base)
    aviso("ok", paste0("Línea base de ", n_anios_base, " años (", paste(anios_base, collapse = ", "),
                       "): primeros años con ", requisito, " dentro de un rango de ", rango_max, " años."))
  } else {
    anio_inicio_base <- anio_final_base <- NA
    aviso("aviso", paste0("Aún no se calcula el AVP: no hay ", n_anios_base, " años con ", requisito,
                          " dentro de un rango de ", rango_max, " años (Herramienta 1). ",
                          "Se reportan solo los valores anuales, sin percentiles ni categorías."))
  }
  df_linea_base <- df_crudo %>% filter(Anio %in% anios_base)
  total_eventos_base <- nrow(df_linea_base)
  if (avp_ok && min_replicas > 1) {
    pocos_post <- eventos_por_anio$Anio[eventos_por_anio$n_eventos < min_replicas & eventos_por_anio$Anio > anio_inicio_base &
                                         !eventos_por_anio$Anio %in% anios_base]
    if (length(pocos_post) > 0)
      aviso("aviso", paste0("Años siguientes con menos de ", min_replicas, " réplicas: ",
                            paste(pocos_post, collapse = ", "), ". Se muestran, pero revíselos con MigraMar."))
  }
  base_txt <- if (avp_ok) paste(anios_base, collapse = ", ") else if (nzchar(sin_avp)) "no aplica" else "aún no definida"

  ## III.B Estadísticas descriptivas de la línea base (referencia) ----
  v <- df_linea_base$Valor
  if (!avp_ok) v <- NA_real_   # sin línea base: estadísticas vacías
  estadisticas <- data.frame(Mínimo = min(v), Máximo = max(v), Media = mean(v), Mediana = median(v),
                             `Desv. est.` = sd(v), Varianza = var(v), check.names = FALSE)

  ## III.C Percentiles del AVP ----
  perc <- quantile(v, probs = c(0.10, 0.25, 0.50, 0.75), na.rm = TRUE)
  P10 <- perc[[1]]; P25 <- perc[[2]]; P50 <- perc[[3]]; P75 <- perc[[4]]
  if (!avp_ok) P10 <- P25 <- P50 <- P75 <- NA_real_

  ## III.D Valor anual y categoría AVP ----
  # Por año: réplicas, mediana, rango intercuartílico (RIC), promedio y desviación estándar (DE).
  # El valor anual es el estadístico elegido en el paso 3.
  indicador_anual <- df_crudo %>% group_by(Anio) %>%
    summarise(n_eventos = n(),
              Mediana   = median(Valor, na.rm = TRUE),
              RIC       = IQR(Valor, na.rm = TRUE),   # P75 - P25 de las réplicas del año
              Promedio  = mean(Valor, na.rm = TRUE),
              DE        = sd(Valor, na.rm = TRUE),    # NA si el año tiene una sola réplica
              Primero   = dplyr::first(Valor),
              .groups   = "drop") %>%
    mutate(Valor_Anual = case_when(cfg$tipo_metrica == "promedio"      ~ Promedio,
                                   cfg$tipo_metrica == "valor_directo" ~ Primero,
                                   TRUE                                ~ Mediana))

  # Dispersión que acompaña al valor anual:
  # mediana -> RIC · promedio -> DE · valor directo -> no aplica (NA)
  # Los códigos de 'dispersion_type' vienen del Catálogo de vocabulario (hoja dispersion_id).
  if (cfg$tipo_metrica == "mediana") {
    indicador_anual$Dispersion <- indicador_anual$RIC;  dispersion_type <- "interquartile_range"
  } else if (cfg$tipo_metrica == "promedio") {
    indicador_anual$Dispersion <- indicador_anual$DE;   dispersion_type <- "standard_deviation"
  } else {
    indicador_anual$Dispersion <- NA_real_;             dispersion_type <- "not_applicable"
  }
  indicador_anual$Categoria <- if (cfg$tipo_interpretacion == "A") {
    case_when(indicador_anual$Valor_Anual <= P10 ~ "Crítico", indicador_anual$Valor_Anual <= P25 ~ "Alerta",
              indicador_anual$Valor_Anual <= P50 ~ "Estable", indicador_anual$Valor_Anual <= P75 ~ "Bueno",
              TRUE ~ "Muy Bueno")
  } else {
    case_when(indicador_anual$Valor_Anual > P75 ~ "Crítico", indicador_anual$Valor_Anual > P50 ~ "Alerta",
              indicador_anual$Valor_Anual > P25 ~ "Estable", indicador_anual$Valor_Anual > P10 ~ "Bueno",
              TRUE ~ "Muy Bueno")
  }
  if (!avp_ok) indicador_anual$Categoria <- NA
  indicador_anual$Categoria <- factor(indicador_anual$Categoria, levels = niveles_avp)

  ## IV. Tabla final con el formato de la hoja data_calculados (Herramienta 2) ----
  # Cada celda de año: observado;dispersión;predicho (predicho = NA sin modelo), 2 decimales
  f3 <- function(x) ifelse(is.na(x), "NA", sprintf("%.2f", x))
  valores_anchos <- indicador_anual %>%
    mutate(Celda = paste(f3(Valor_Anual), f3(Dispersion), "NA", sep = ";")) %>%
    select(Anio, Celda) %>%
    pivot_wider(names_from = Anio, values_from = Celda)
  # Columnas de la hoja data_calculados (Herramienta 2, versión de diciembre 2026).
  # 'analysis' usa los códigos del Catálogo (hoja analysis): "observado" si hay AVP y
  # "no_analisis" si aún no hay línea base. Cuando se incorpore el modelo estadístico de tendencia
  # será "observado&predicho_por_modelo" y 'model' llevará su código (hoja model).
  # Por ahora las columnas del modelo van vacías y el valor predicho de cada año es NA.
  tabla_final <- data.frame(
    species = cfg$meta_species, indicator = cfg$meta_indicator, area = cfg$meta_area,
    analysis = if (avp_ok) "observado" else "no_analisis", model = NA,
    dispersion_type = dispersion_type,
    baseline_years = if (avp_ok) paste0(anio_inicio_base, "-", anio_final_base) else NA,
    P10 = round(P10, 2), P25 = round(P25, 2), P50 = round(P50, 2), P75 = round(P75, 2),
    check.names = FALSE) %>%
    bind_cols(valores_anchos) %>%
    mutate(significance_p_model = NA, estimated_initial_value = NA,
           estimated_final_value = NA, net_change_percent = NA,
           data_owner = meta_institucion, data_owner_website = meta_web,
           contact_name = meta_dueno, contact_email = meta_contacto)

  r <- list(ok = TRUE, mensajes = msj, anual = indicador_anual, estadisticas = estadisticas,
       P10 = P10, P25 = P25, P50 = P50, P75 = P75,
       base_inicio = anio_inicio_base, base_fin = anio_final_base, base_anios = anios_base, base_txt = base_txt,
       n_base = total_eventos_base, avp_ok = avp_ok, sin_avp = sin_avp,
       tabla_final = tabla_final,
       meta_dueno = meta_dueno, meta_contacto = meta_contacto,
       meta_institucion = meta_institucion, meta_web = meta_web)
  # 'description': texto público (botón "info" de la plataforma).
  # ('downloadable' no se escribe: MigraMar la completa aparte.)
  r$tabla_final$description <- texto_fuente(r, cfg)
  r
}

# 4. Gráficos ------------------------------------------------------------------
grafico_avp <- function(r, cfg) {
  ggplot(r$anual, aes(x = Anio, y = Valor_Anual)) +
    geom_hline(yintercept = r$P50, color = "#00B0FF", linewidth = 0.8) +
    geom_hline(yintercept = c(r$P25, r$P75), linetype = "dashed", color = "#90A4AE", linewidth = 0.6) +
    geom_line(color = "#002447", linewidth = 0.8) +
    geom_point(aes(color = Categoria), size = 3.5) +
    scale_color_manual(values = colores_avp, drop = FALSE, na.value = "grey60") +
    scale_x_continuous(breaks = r$anual$Anio) +
    labs(subtitle = "Línea azul = P50 (mediana de la línea base); líneas grises punteadas = P25 y P75",
         x = NULL, y = paste0(cfg$eje_y, " (", cfg$unidad, ")"), color = "Categoría AVP") +
    theme_minimal(base_size = 13) +
    theme(axis.text.x = element_text(angle = 45, hjust = 1), legend.position = "bottom",
          panel.grid.minor = element_blank())
}

grafico_marine_manager <- function(r, cfg) {
  ggplot(r$anual, aes(x = Anio, y = Valor_Anual)) +
    { if (r$avp_ok) list(   # sombrea de forma continua del primer al último año de línea base
      annotate("rect", xmin = min(r$base_anios) - 0.5, xmax = max(r$base_anios) + 0.5,
               ymin = -Inf, ymax = Inf, fill = "grey85", alpha = 0.6),
      annotate("text", x = mean(range(r$base_anios)), y = Inf, vjust = 1.5,
               label = "Línea base", size = 3, color = "grey40")) } +
    geom_line(color = "grey70", linewidth = 0.5) +
    geom_point(aes(color = Categoria), size = 3) +
    scale_color_manual(values = colores_avp, drop = FALSE, name = NULL, na.value = "grey60") +
    scale_x_continuous(breaks = r$anual$Anio) +
    labs(x = NULL, y = cfg$eje_y) +
    theme_minimal(base_size = 10) +
    theme(legend.position = "bottom", panel.grid.minor = element_blank(),
          axis.text.x = element_text(angle = 45, hjust = 1))
}

# 5. Textos en oraciones -------------------------------------------------------
# Qué representa cada valor anual y su dispersión (por si la plataforma no muestra 'dispersion_type')
texto_dispersion <- function(cfg) {
  switch(cfg$tipo_metrica,
    mediana  = "Cada valor anual es la mediana de las réplicas del año, acompañada del rango intercuartílico como medida de dispersión.",
    promedio = "Cada valor anual es el promedio de las réplicas del año, acompañado de la desviación estándar como medida de dispersión.",
    "Cada valor anual es un valor único por año, por lo que no se reporta una medida de dispersión.")
}
# Texto de la columna 'description' (en la plataforma: "Comments"). No lleva los datos del
# proveedor: la plataforma los muestra aparte ("Fuente de datos") a partir de las columnas
# data_owner, data_owner_website y contact_name.
texto_fuente <- function(r, cfg) {
  paste0("Este indicador se calcula con datos tomados en ", cfg$sitios, " (", cfg$area_txt, "), durante ",
         cfg$estacion, ", entre ", min(r$anual$Anio), " y ", max(r$anual$Anio), ". ",
         if (r$avp_ok) paste0("Años de línea base: ", r$base_txt, ". "),
         texto_dispersion(cfg), " Los valores se expresan en ", cfg$unidad, ".")
}
# "Fuente de datos" como la mostrará la plataforma (columnas data_owner, data_owner_website y contact_name)
texto_fuente_datos <- function(r) {
  paste0(r$meta_institucion, if (!is.na(r$meta_web)) paste0(" (", r$meta_web, ")") else "",
         " · Contacto: ", r$meta_dueno)
}
texto_modelo <- function(r) {
  if (r$avp_ok) "Ámbito de Variación Permisible (AVP)" else if (nzchar(r$sin_avp)) "Solo valores anuales observados" else "Solo valores observados (aún sin línea base)"
}
texto_avp <- function(r, cfg) {
  if (nzchar(r$sin_avp)) return(paste0("No se calcula el Ámbito de Variación Permisible (AVP) para este indicador: ",
                                       r$sin_avp, ". Se muestran solo los valores anuales."))
  if (!r$avp_ok) return(paste0("Aún no se calcula el Ámbito de Variación Permisible (AVP): la línea base no cumple ",
                               "el mínimo de réplicas de la Herramienta 1. Se muestran solo los valores anuales."))
  paste0("La línea base (", paste(r$base_anios, collapse = ", "), ") define los umbrales del ",
         "Ámbito de Variación Permisible: P10 = ", f2(r$P10), ", P25 = ", f2(r$P25),
         ", P50 = ", f2(r$P50), " y P75 = ", f2(r$P75), " ", cfg$unidad, ".")
}

# 6. Reporte de revisión en PDF (Sección VI del código de R) --------------------
crear_reporte_pdf <- function(archivo, r, cfg) {
  y_pos <- 0.95
  escribir <- function(txt, tam = 10, negrita = FALSE, color = "#1f2d33", sangria = 0.07,
                       ancho = round(1080 / tam)) {
    for (l in unlist(lapply(txt, strwrap, width = ancho))) {
      grid.text(l, x = sangria, y = y_pos, just = c("left", "top"),
                gp = gpar(fontsize = tam, fontface = if (negrita) "bold" else "plain", col = color))
      y_pos <<- y_pos - (tam * 1.45) / (11 * 72)
    }
    y_pos <<- y_pos - 0.008
  }
  titulo <- function(txt) { y_pos <<- y_pos - 0.012; escribir(txt, 12.5, TRUE, "#0b4f6c") }

  dispositivo <- if (capabilities("cairo")) grDevices::cairo_pdf else grDevices::pdf
  dispositivo(archivo, width = 8.5, height = 11, onefile = TRUE)
  on.exit(dev.off(), add = TRUE)

  # Página 1: así aparecerá en Marine Manager
  grid.newpage(); y_pos <- 0.95
  escribir("Reporte de revisión previa a publicación", 17, TRUE, "#0b4f6c")
  escribir(paste0("Indicador ", cfg$codigo, " · ", cfg$area_txt, " · Generado el ",
                  format(Sys.Date(), "%d/%m/%Y")), 9.5, color = "#4a6572")
  escribir("BORRADOR PARA REVISIÓN DEL PROVEEDOR — NO PUBLICADO", 9, TRUE, "#c0392b")
  titulo("Así aparecerá su indicador en Marine Manager")
  escribir(paste0(cfg$especie_txt, " · ", cfg$indicador_txt), 10, TRUE)
  print(grafico_marine_manager(r, cfg), vp = viewport(x = 0.5, y = y_pos, width = 0.88, height = 0.33, just = "top"))
  y_pos <- y_pos - 0.345
  escribir(paste0("Análisis: ", texto_modelo(r)), 9.5)
  escribir(paste0("Comentarios: ", texto_fuente(r, cfg)), 9.5)
  escribir(paste0("Fuente de datos: ", texto_fuente_datos(r)), 9.5)
  escribir("Vista aproximada: el diseño final en Marine Manager puede variar.", 8.5, color = "#4a6572")

  ## Bloque "Solo para su referencia": ficha -> AVP y estadísticos -> valores por año ----
  # Si un apartado no cabe, continúa en una página nueva dentro del mismo recuadro gris.
  alto_linea <- function(tam) (tam * 1.45) / (11 * 72)
  nueva_pagina_referencia <- function(continuacion = TRUE) {
    grid.newpage(); y_pos <<- 0.95
    grid.rect(x = 0.5, y = 0.965, width = 0.90, height = 0.93, just = "top",
              gp = gpar(fill = "#f3f5f6", col = "#c9d1d6"))
    if (continuacion) {
      escribir("Solo para su referencia (continuación) — esta información NO aparecerá en Marine Manager", 11, TRUE, "#4a6572")
    } else {
      escribir("Solo para su referencia — esta información NO aparecerá en Marine Manager", 11, TRUE, "#4a6572")
      escribir("Le compartimos estos resultados para que pueda revisar el cálculo de su indicador.", 9, color = "#4a6572")
    }
  }
  asegurar_espacio <- function(necesario) if (y_pos - necesario < 0.035) nueva_pagina_referencia()


  # 1. Ficha del indicador
  ficha <- c(
    paste0("Especie: ", cfg$especie_txt),
    paste0("Indicador: ", cfg$codigo, " (", cfg$indicador_txt, ")"),
    paste0("Área de estudio: ", cfg$area_txt),
    paste0("Sitio(s) de muestreo: ", cfg$sitios),
    paste0("Estación o época de muestreo: ", cfg$estacion),
    paste0("Periodo con datos: ", min(r$anual$Anio), "-", max(r$anual$Anio), " (", nrow(r$anual), " años)"),
    if (r$avp_ok) paste0("Años de línea base: ", r$base_txt),
    paste0("Estadístico anual: ", cfg$tipo_metrica_txt, " (", cfg$unidad, ") · Interpretación: ", cfg$tipo_interpretacion_txt),
    paste0("Propietario del dato: ", r$meta_institucion, if (!is.na(r$meta_web)) paste0(" (", r$meta_web, ")") else ""),
    paste0("Punto de contacto: ", r$meta_dueno),
    "Correo de contacto: se guarda para uso interno de MigraMar y no se publica.")
  # El bloque empieza en la página 1 solo si cabe la ficha completa; si no, empieza en una página nueva
  espacio_ficha <- 0.02 + 0.06 + 0.05 + length(ficha) * alto_linea(9.5)
  if (y_pos - espacio_ficha < 0.035) {
    nueva_pagina_referencia(continuacion = FALSE)
  } else {
    y_pos <- y_pos - 0.02
    grid.rect(x = 0.5, y = y_pos + 0.008, width = 0.90, height = y_pos - 0.03, just = "top",
              gp = gpar(fill = "#f3f5f6", col = "#c9d1d6"))
    escribir("Solo para su referencia — esta información NO aparecerá en Marine Manager", 11, TRUE, "#4a6572")
    escribir("Le compartimos estos resultados para que pueda revisar el cálculo de su indicador.", 9, color = "#4a6572")
  }
  titulo("Ficha del indicador")
  escribir(ficha, 9.5)

  # 2. Ámbito de Variación Permisible y estadísticos descriptivos de la línea base
  asegurar_espacio(0.19)
  titulo("Ámbito de Variación Permisible")
  escribir(texto_avp(r, cfg))
  escribir("Estadísticos descriptivos de la línea base", 10, TRUE)
  est <- c(`Réplicas (n)` = as.character(r$n_base),
           setNames(f2(unlist(r$estadisticas[1, ]), 3), names(r$estadisticas)))
  cols_est <- 0.07 + (seq_along(est) - 1) * 0.125
  for (j in seq_along(est)) {
    grid.text(names(est)[j], x = cols_est[j], y = y_pos, just = c("left", "top"),
              gp = gpar(fontsize = 9, fontface = "bold"))
    grid.text(est[[j]], x = cols_est[j], y = y_pos - 0.02, just = c("left", "top"), gp = gpar(fontsize = 9.5))
  }
  y_pos <- y_pos - 0.055

  # 3. Valores por año
  asegurar_espacio(0.05 + min(nrow(r$anual) + 1, 12) * 0.019)
  titulo("Valores por año")
  cols_x <- c(0.07, 0.14, 0.21, 0.33, 0.48, 0.60, 0.71, 0.83)
  encab  <- c("Año", "n", "Valor anual", "Categoría AVP", "Mediana", "RIC", "Promedio", "DE")
  alto <- min(0.019, (y_pos - 0.06) / (nrow(r$anual) + 1))
  for (j in seq_along(encab)) grid.text(encab[j], x = cols_x[j], y = y_pos, just = c("left", "top"),
                                        gp = gpar(fontsize = 9, fontface = "bold"))
  for (i in seq_len(nrow(r$anual))) {
    a <- r$anual[i, ]
    fila_i <- c(a$Anio, a$n_eventos, f2(a$Valor_Anual, 3), as.character(a$Categoria),
                f2(a$Mediana, 3), f2(a$RIC, 3), f2(a$Promedio, 3), f2(a$DE, 3))
    for (j in seq_along(fila_i)) grid.text(fila_i[j], x = cols_x[j], y = y_pos - i * alto,
                                           just = c("left", "top"), gp = gpar(fontsize = 9))
  }
  y_pos <- y_pos - (nrow(r$anual) + 1) * alto - 0.01
  grid.text("Valor anual = mediana, promedio o valor directo según su indicador · RIC = rango intercuartílico (P75 - P25 de las réplicas del año) · DE = desviación estándar",
            x = 0.07, y = y_pos, just = c("left", "top"), gp = gpar(fontsize = 8, col = "#4a6572"))
}

# 7. Interfaz: lo que ve el usuario (pasos 1 a 4) -------------------------------
ayuda <- function(...) tags$p(class = "text-muted small mb-2", ...)

ui <- page_navbar(
  title = "Cálculo de indicadores · Plan Regional de Monitoreo PET",
  id = "pasos",
  theme = bs_theme(version = 5, primary = "#0b4f6c",
                   base_font = font_collection("Segoe UI", "system-ui", "Roboto", "Arial", "sans-serif")),
  footer = div(class = "text-muted small text-center py-3", paste("Versión del", version_app)),
  header = tags$style(HTML("
    .paso-intro { max-width: 1250px; }
    .msj-ok { color: #2e7d5b; } .msj-aviso { color: #a35d00; } .msj-error { color: #b3261e; font-weight: 600; }
    .tabla-chica table { font-size: .9rem; }
  ")),

  ## Paso 1 · Datos ----
  nav_panel("1. Datos",
    div(class = "paso-intro",
      h4("Paso 1 · Suba su archivo de datos"),
      p("Use un archivo .csv con una fila por réplica, filtrado para un solo indicador, una especie y un área.",
        "Sus columnas pueden tener cualquier nombre: en el paso 2 indicará cuál es cuál."),
      layout_columns(col_widths = c(6, 6),
        fileInput("archivo", "Archivo de datos (.csv)", accept = ".csv",
                  buttonLabel = "Buscar…", placeholder = "Ningún archivo seleccionado"),
        radioButtons("encoding", "Codificación del archivo",
                     c("Latin1 (CSV normal de Excel)" = "Latin1", "UTF-8 (CSV UTF-8)" = "UTF-8"), inline = FALSE)
      ),
      ayuda("Si ve letras raras en tildes o ñ en la vista previa, cambie la codificación."),
      uiOutput("resumen_archivo"),
      div(class = "tabla-chica", tableOutput("vista_previa"))
    )
  ),

  ## Paso 2 · Columnas y datos del proveedor ----
  nav_panel("2. Columnas",
    div(class = "paso-intro",
      h4("Paso 2 · Indique sus columnas y los datos del proveedor"),
      layout_columns(col_widths = c(6, 6),
        card(card_header("Datos del monitoreo"),
          selectInput("col_anio", "Año", choices = NULL),
          selectInput("col_valor", "Valor medido del indicador (por réplica)", choices = NULL),
          radioButtons("tipo_esfuerzo", "Esfuerzo de muestreo",
                       c("El valor ya está estandarizado (sin esfuerzo)" = "ninguno",
                         "Una variable de esfuerzo (ej. horas de grabación)" = "simple",
                         "Dos variables de esfuerzo (ej. ancho × largo del transecto)" = "compuesto")),
          conditionalPanel("input.tipo_esfuerzo != 'ninguno'",
            selectInput("esf1", "Columna de esfuerzo", choices = NULL)),
          conditionalPanel("input.tipo_esfuerzo == 'compuesto'",
            selectInput("esf2", "Segunda columna de esfuerzo", choices = NULL))
        ),
        card(card_header("Datos del proveedor (para darle crédito)"),
          ayuda("Escríbalos tal como deben aparecer en Marine Manager."),
          tags$h6("1. Propietario del dato"),
          textInput("dato_institucion", "Institución, organización o proyecto propietario del dato", placeholder = "Ej. Universidad XYZ"),
          textInput("web", "Página web (opcional)", placeholder = "Ej. https://www.miproyecto.org"),
          tags$h6(class = "mt-3", "2. Punto de contacto"),
          textInput("dato_dueno", "Nombre del punto de contacto", placeholder = "Ej. Juana Pérez"),
          textInput("dato_contacto", "Correo del punto de contacto (uso interno, no se publica)", placeholder = "Ej. juana.perez@correo.org")
        )
      )
    )
  ),

  ## Paso 3 · Indicador ----
  nav_panel("3. Indicador",
    div(class = "paso-intro",
      h4("Paso 3 · Configure su indicador"),
      p(tags$b("*"), " Según la Referencia metodológica (Herramienta 1)  ·  ",
        tags$b("**"), " Según lo acordado con MigraMar"),
      layout_columns(col_widths = c(6, 6),
                     card(card_header("Especie, indicador y área (listas del Catálogo, Herramienta 4)"),
          uiOutput("ui_catalogo")
        ),
        card(card_header("Parámetros metodológicos"),
          uiOutput("ui_parametros"),   # predefinidos por indicador (Catálogo, hoja indicator_species)
          textInput("unidad", "Unidad de medida de sus datos**", placeholder = "Ej. cm"),
          ayuda("Ejemplos: cm (longitud) · cm/año (tasa de crecimiento) · ind/m² (densidad) · MaxN/hora (BRUVS) · ind/inmersión (buceo).")
        )
      ),
      card(card_header("Especificaciones del muestreo (aparecerán en Marine Manager)"),
        layout_columns(col_widths = c(6, 6),
          textInput("sitios", "Sitio(s) centinela específico de muestreo**", placeholder = "Ej. el sitio Roca Sucia"),
          textInput("estacion", "Estación, época o meses de muestreo**", placeholder = "Ej. la época seca (marzo a mayo)")),
        ayuda("Escríbalos como completarían la frase: “Este indicador se calcula con datos tomados en ___, durante ___”.")
      )
    )
  ),

  ## Paso 4 · Resultados ----
  nav_panel("4. Resultados",
    div(class = "paso-intro",
      h4("Paso 4 · Calcule y descargue sus resultados"),
      actionButton("calcular", "Calcular indicador", class = "btn-primary btn-lg mb-3"),
      uiOutput("mensajes"),
      uiOutput("bloque_resultados")
    )
  ),
  nav_spacer(),
  nav_item(tags$a(href = "https://drive.google.com/file/d/1-G_F7ugj53-c2q_byFD15HCKHz8Bs5O3/view", target = "_blank", "Plan Regional de Monitoreo ↗")),
  # Logos: se cargan desde el sitio del Kit; si no hay internet, simplemente no se muestran
  nav_item(tags$img(src = "https://datamanagement-mgrmr.github.io/pet-proveedores-datos/images/logos_organizaciones.png", height = "56px", alt = "CMAR, MigraMar, Bezos Earth Fund y Rewild",
                    onerror = "this.style.display='none'"))
)

# 8. Servidor: lo que hace la app en cada paso -----------------------------------
server <- function(input, output, session) {

  info_catalogo <- leer_catalogo(buscar_catalogo())
  catalogo_rv   <- reactiveVal(info_catalogo$datos)
  error_catalogo <- reactiveVal(info_catalogo$error)

  # Alternativa: el usuario carga el catálogo a mano si no se encontró o no se pudo leer
  observeEvent(input$catalogo_subido, {
    info <- leer_catalogo(input$catalogo_subido$datapath)
    catalogo_rv(info$datos); error_catalogo(info$error)
  })

  ## Paso 1 · Lectura del archivo ----
  datos <- reactive({
    req(input$archivo)
    tryCatch(read.csv(input$archivo$datapath, fileEncoding = input$encoding, check.names = FALSE),
             error = function(e) NULL)
  })

  output$resumen_archivo <- renderUI({
    req(input$archivo)
    d <- datos()
    if (is.null(d)) return(div(class = "msj-error", "No se pudo leer el archivo. Revise que sea un .csv o cambie la codificación."))
    div(class = "msj-ok mb-2", sprintf("✓ Archivo cargado: %d filas y %d columnas. Vista previa de las primeras filas:", nrow(d), ncol(d)))
  })
  output$vista_previa <- renderTable(head(datos(), 8), striped = TRUE, spacing = "xs")

  # Rellenar listas de columnas al cargar el archivo (adivina nombres comunes)
  observeEvent(datos(), {
    cols <- names(datos())
    adivinar <- function(patron, default = cols[1]) {
      m <- grep(patron, cols, ignore.case = TRUE, value = TRUE); if (length(m)) m[1] else default
    }
    updateSelectInput(session, "col_anio",  choices = cols, selected = adivinar("^(a[nñ]o|anio|year)$"))
    updateSelectInput(session, "col_valor", choices = cols, selected = adivinar("valor|maxn|value"))
    updateSelectInput(session, "esf1", choices = cols, selected = adivinar("esfuerzo|tiempo|hora|effort"))
    updateSelectInput(session, "esf2", choices = cols)
  })

  ## Paso 3 · Listas del catálogo ----
  output$ui_catalogo <- renderUI({
    if (is.null(catalogo_rv())) {
      tagList(
        div(class = "msj-aviso small mb-2",
            tags$b("No se pudo usar el Catálogo de vocabulario."), tags$br(), error_catalogo()),
        fileInput("catalogo_subido", "Cargue aquí el catálogo (.xlsx)", accept = ".xlsx",
                  buttonLabel = "Buscar…", placeholder = "H4_catalogo-vocabulario.xlsx"),
        ayuda("O escriba los valores exactos del catálogo:"),
        textInput("meta_species", "Especie (hoja species, columna id)"),
        textInput("meta_indicator", "Indicador (hoja indicator, columna id)"),
        textInput("codigo", "Código corto del indicador (hoja indicator_species, ej. SLE-01)"),
        textInput("meta_area", "Área de estudio (hoja area, columna id)")
      )
    } else {
      esp <- catalogo_rv()$especies %>% filter(id %in% catalogo_rv()$indicadores$species)
      are <- catalogo_rv()$areas
      todos <- c("Todos" = "")
      tagList(
        selectInput("meta_species", "Especie*",
                    setNames(esp$id, paste0(esp$label_es, " (", esp$label_scientific, ")"))),
        selectInput("codigo_indicador", "Indicador*", choices = NULL),
        tags$h6(class = "mt-3", "Área de estudio**"),
        layout_columns(col_widths = c(6, 6),
          selectInput("filtro_pais", "País", c(todos, sort(unique(are$country)))),
          selectInput("filtro_tipo", "Tipo de área", c(todos, sort(unique(are$tipo_txt))))),
        uiOutput("ui_filtro_subtipo"),
        selectizeInput("meta_area", "Área", choices = NULL,
                       options = list(placeholder = "Escriba para buscar…")),
        tags$div(class = "text-muted small mb-2",
          tags$b("¿Cómo encontrar su área?"), " Use los filtros País y Tipo de área, o escriba parte del nombre en la casilla Área.",
          tags$ul(class = "mb-1",
            tags$li("Áreas marinas protegidas: en Tipo de área elija «Área marina protegida»."),
            tags$li("Biorregiones, islas, playas de anidación, montes submarinos y mares territoriales: en Tipo de área elija «Sitio de estudio» y luego el Subtipo."),
            tags$li("Muchos sitios llevan en su nombre el área protegida en la que están. Por ejemplo, deje los filtros en «Todos» y escriba Galápagos en la casilla Área: verá la Reserva Marina de Galápagos, sus biorregiones y sus playas de anidación.")),
          "La lista completa está en el Catálogo de vocabulario (Herramienta 4, hoja area). ¿Su área no aparece? Comuníquese con el enlace técnico para agregarla al catálogo.")
      )
    }
  })

  # Indicadores de la especie elegida (hoja indicator_species)
  observeEvent(input$meta_species, {
    req(catalogo_rv())
    ind <- catalogo_rv()$indicadores %>% filter(species == input$meta_species)
    # IMPORTANTE: el valor de cada opción es el código corto (ej. SLE-05), que es único en el catálogo.
    # El id del indicador NO sirve como identificador porque se repite entre especies
    # (ej. "number_of_individuals_sighted_per_dive" es MOL-01, CMA-05, SLE-05 y RTY-03).
    updateSelectInput(session, "codigo_indicador",
                      choices = setNames(ind$codigo_corto, paste0(ind$codigo_corto, " · ", ind$label_es_long)))
  })

  # Parámetros metodológicos: vienen del Catálogo (hoja indicator_species) y no se pueden cambiar.
  # Sin catálogo, el proveedor los elige a mano.
  output$ui_parametros <- renderUI({
    if (is.null(catalogo_rv())) return(tagList(
      selectInput("tipo_metrica", "Estadístico anual*",
                  c("Mediana" = "mediana", "Promedio" = "promedio", "Valor directo" = "valor_directo")),
      radioButtons("tipo_interpretacion", "Tipo de interpretación*",
                   c("A · valores altos = condición favorable" = "A",
                     "B · valores altos = condición desfavorable" = "B")),
      radioButtons("anios_base", "Duración de la línea base*", c("5 años" = 5, "10 años" = 10), inline = TRUE),
      ayuda("Según su indicador (Herramienta 1). La app elige sola los años: 5 años con ≥ 20 réplicas en un rango de 10, o 10 años con valor anual en un rango de 20.")))
    req(input$codigo_indicador)
    cfg <- configuracion()
    disp <- c(mediana = "acompañada del rango intercuartílico", promedio = "acompañado de la desviación estándar",
              valor_directo = "sin medida de dispersión")[[cfg$tipo_metrica]]
    base <- if (is.na(cfg$anios_base)) "No aplica (valores anuales calculados por el científico)" else
      paste0(cfg$anios_base, " años · la app elige los ",
             if (cfg$anios_base == 5) "primeros 5 años que cumplan con ≥ 20 réplicas, dentro de un rango de 10 años"
             else "primeros 10 años que tengan valor anual, dentro de un rango de 20 años")
    fila <- function(et, val) tags$p(class = "mb-2", tags$b(paste0(et, ": ")), val)
    tagList(
      fila("Estadístico anual", paste0(cfg$tipo_metrica_txt, " (", disp, ")")),
      fila("Interpretación", cfg$tipo_interpretacion_txt),
      fila("Línea base", base),
      if (nzchar(cfg$sin_avp)) tags$p(class = "text-warning small", paste0("No se calculará el AVP: ", cfg$sin_avp, ".")),
      ayuda(paste0("Definidos para ", cfg$codigo, " en la Referencia metodológica (Herramienta 1).")))
  })

  # Áreas: se filtran por país, tipo y, si el tipo los tiene, subtipo (ej. playa de anidación)
  areas_filtradas <- function(con_subtipo = TRUE) {
    are <- catalogo_rv()$areas
    if (nzchar(input$filtro_pais %||% "")) are <- are[are$country == input$filtro_pais, ]
    if (nzchar(input$filtro_tipo %||% "")) are <- are[are$tipo_txt == input$filtro_tipo, ]
    if (con_subtipo && nzchar(input$filtro_subtipo %||% "")) are <- are[are$subtype_es %in% input$filtro_subtipo, ]
    are
  }
  output$ui_filtro_subtipo <- renderUI({
    req(catalogo_rv())
    subtipos <- sort(unique(na.omit(areas_filtradas(con_subtipo = FALSE)$subtype_es)))
    if (length(subtipos) == 0) return(NULL)
    selectInput("filtro_subtipo", "Subtipo", c("Todos" = "", subtipos))
  })
  observe({
    req(catalogo_rv())
    are <- areas_filtradas()
    are <- are[order(are$label_es), ]   # orden alfabético para encontrarlas fácil
    updateSelectizeInput(session, "meta_area", choices = setNames(are$id, are$label_es), selected = "")
  })

  ## Configuración reunida (pasos 2 y 3) ----
  configuracion <- reactive({
    lbl <- function(tabla, id_col, id, col) {
      if (is.null(catalogo_rv())) return(id)
      x <- catalogo_rv()[[tabla]][[col]][catalogo_rv()[[tabla]][[id_col]] == id]; if (length(x)) x[1] else id
    }
    # CÓDIGO DEL INDICADOR (define el nombre de los archivos): se toma directo de la opción elegida.
    # Con catálogo: el id del indicador (hoja indicator) y su nombre se buscan por el código corto (único).
    codigo         <- if (is.null(catalogo_rv())) input$codigo else input$codigo_indicador
    meta_indicator <- if (is.null(catalogo_rv())) input$meta_indicator else lbl("indicadores", "codigo_corto", codigo, "indicator")
    # PARÁMETROS METODOLÓGICOS: con catálogo vienen de la hoja indicator_species; sin catálogo, del paso 3.
    par <- function(col, entrada) if (is.null(catalogo_rv())) entrada else as.character(lbl("indicadores", "codigo_corto", codigo, col))
    tipo_metrica   <- par("estadistico_anual", input$tipo_metrica %||% "mediana")
    interpretacion <- par("interpretacion", input$tipo_interpretacion %||% "A")
    anios_base     <- suppressWarnings(as.integer(par("anios_linea_base", input$anios_base %||% "5")))   # NA si no aplica
    sin_avp <- if (interpretacion == "por_definir") "la interpretación del indicador aún está por definir"
               else if (is.na(anios_base)) "el indicador no usa línea base (valores anuales calculados por el científico)" else ""
    list(
      col_anio = input$col_anio, col_valor = input$col_valor,
      tipo_esfuerzo = input$tipo_esfuerzo, esf1 = input$esf1, esf2 = input$esf2,
      dato_institucion = input$dato_institucion, dato_dueno = input$dato_dueno,
      dato_contacto = input$dato_contacto, web = input$web,
      meta_species = input$meta_species, meta_indicator = meta_indicator, meta_area = input$meta_area,
      codigo = codigo,
      especie_txt = lbl("especies", "id", input$meta_species, "label_es"),
      indicador_txt = if (is.null(catalogo_rv())) meta_indicator else lbl("indicadores", "codigo_corto", codigo, "label_es_long"),
      eje_y = { e <- lbl("indicadores", "codigo_corto", codigo, "y_axis_es"); if (is.null(catalogo_rv()) || is.na(e)) input$unidad else e },
      area_txt = lbl("areas", "id", input$meta_area, "label_es"),
      tipo_metrica = tipo_metrica,
      tipo_metrica_txt = c(mediana = "Mediana", promedio = "Promedio", valor_directo = "Valor directo")[[tipo_metrica]],
      tipo_interpretacion = interpretacion,
      tipo_interpretacion_txt = c(A = "A · valores altos = condición favorable",
                                  B = "B · valores altos = condición desfavorable",
                                  por_definir = "Por definir")[[interpretacion]],
      anios_base = anios_base, sin_avp = sin_avp,
      unidad = input$unidad, sitios = input$sitios, estacion = input$estacion
    )
  })

  ## Paso 4 · Cálculo, resultados y descargas ----
  resultado <- eventReactive(input$calcular, {
    d <- datos(); cfg <- configuracion()
    faltan <- c(
      if (is.null(d)) "su archivo de datos (paso 1)",
      if (!nzchar(trimws(cfg$dato_institucion)) || !nzchar(trimws(cfg$dato_dueno)) || !nzchar(trimws(cfg$dato_contacto)))
        "el propietario del dato, el nombre y el correo del punto de contacto (paso 2)",
      if (!nzchar(cfg$meta_species %||% "") || !nzchar(cfg$meta_indicator %||% "") || !nzchar(cfg$meta_area %||% "")) "especie, indicador y área (paso 3)",
      if (!nzchar(cfg$codigo %||% "")) "el código corto del indicador (paso 3)",
      if (!nzchar(trimws(cfg$unidad))) "la unidad de medida de sus datos (paso 3)",
      if (!nzchar(trimws(cfg$sitios)) || !nzchar(trimws(cfg$estacion))) "los sitios y la época de muestreo (paso 3)")
    if (length(faltan)) return(list(ok = FALSE, mensajes = list(list(tipo = "error",
                          texto = paste0("Falta completar: ", paste(faltan, collapse = "; "), ".")))))
    tryCatch(calcular_indicador(d, cfg),
             error = function(e) list(ok = FALSE, mensajes = list(list(tipo = "error",
                                     texto = paste("Ocurrió un error en el cálculo:", conditionMessage(e))))))
  })

  output$mensajes <- renderUI({
    r <- resultado()
    icono <- c(ok = "✓ ", aviso = "⚠ ", error = "✗ ")
    tagList(lapply(r$mensajes, function(m) div(class = paste0("msj-", m$tipo), paste0(icono[[m$tipo]], m$texto))), tags$hr())
  })

  # NOMBRE DE LOS ARCHIVOS DESCARGADOS: [código corto]_[área]_calculado_[fecha]
  nombre_base <- reactive({
    cfg <- configuracion()
    paste0(cfg$codigo, "_", cfg$meta_area, "_calculado_", Sys.Date())
  })

  output$bloque_resultados <- renderUI({
    r <- resultado(); req(isTRUE(r$ok))
    tagList(
      if (r$avp_ok) tagList(
        tags$h5("Umbrales de comparación: percentiles de la línea base"),
        ayuda(paste0("Se calculan con los valores de los años de línea base (", r$base_txt, "). ",
                     "El valor de cada año se compara con estos umbrales para asignarle su categoría: ",
                     "Crítico, Alerta, Estable, Bueno o Muy bueno.")),
        layout_columns(col_widths = c(3, 3, 3, 3),
          value_box("P10", f2(r$P10, 3)), value_box("P25", f2(r$P25, 3)),
          value_box("P50 (mediana)", f2(r$P50, 3)), value_box("P75", f2(r$P75, 3)))),
      card(card_header(if (r$avp_ok) paste0("Indicador anual · línea base: ", r$base_txt) else "Indicador anual"),
           plotOutput("grafico", height = "420px")),
      card(card_header("Valores por año (RIC = rango intercuartílico · DE = desviación estándar)"),
           div(class = "tabla-chica", tableOutput("tabla_anual"))),
      layout_columns(col_widths = c(12),
        card(card_header("Así aparecerá en Marine Manager (texto)"),
             p(tags$b("Análisis: "), texto_modelo(r)),
             p(tags$b("Comentarios: "), texto_fuente(r, configuracion())),
             p(tags$b("Fuente de datos: "), texto_fuente_datos(r)),
             tags$hr(),
             tags$p(class = "text-muted small", "Solo para su referencia (no se publica):"),
             p(texto_avp(r, configuracion())),
             tags$p(class = "text-muted small mt-3", "Estadísticas descriptivas de la línea base (referencia):"),
             div(class = "tabla-chica", tableOutput("tabla_estadisticas")))
      ),
      card(card_header("Descargas"),
        p("El archivo .csv es el que se entrega para Marine Manager. El PDF es el reporte de revisión previa a publicación."),
        div(downloadButton("descargar_csv", "Descargar resultado (.csv)", class = "btn-primary me-2"),
            downloadButton("descargar_pdf", "Descargar reporte de revisión (.pdf)")))
    )
  })

  output$grafico <- renderPlot({ r <- resultado(); req(isTRUE(r$ok)); grafico_avp(r, configuracion()) })
  output$tabla_anual <- renderTable({
    r <- resultado(); req(isTRUE(r$ok))
    a <- r$anual
    data.frame(Año = as.character(a$Anio), `Réplicas (n)` = a$n_eventos, `Valor anual` = f2(a$Valor_Anual, 3),
               Categoría = as.character(a$Categoria), Mediana = f2(a$Mediana, 3),
               `RIC` = f2(a$RIC, 3), Promedio = f2(a$Promedio, 3), `DE` = f2(a$DE, 3), check.names = FALSE)
  }, striped = TRUE, spacing = "xs")
  output$tabla_estadisticas <- renderTable({ r <- resultado(); req(isTRUE(r$ok)); r$estadisticas },
                                           digits = 3, spacing = "xs")

  output$descargar_csv <- downloadHandler(
    filename = function() paste0(nombre_base(), ".csv"),
    content  = function(file) {
      # UTF-8 con marca BOM: así Excel muestra bien las tildes, la ñ y otros caracteres especiales
      con <- file(file, open = "w", encoding = "UTF-8")
      on.exit(close(con))
      writeChar("\ufeff", con, eos = NULL)
      write.csv(resultado()$tabla_final, con, row.names = FALSE, na = "")
    })
  output$descargar_pdf <- downloadHandler(
    filename = function() paste0(nombre_base(), "_reporte-revision.pdf"),
    content  = function(file) crear_reporte_pdf(file, resultado(), configuracion()))
}

# 9. Iniciar la aplicación -------------------------------------------------------
shinyApp(ui, server)
