# =============================================================================
# Genera el archivo de datos FICTICIOS del Kit:
#   descargas/ejemplo_ficticio_SLE-01_parque_nacional_isla_coco.csv
# (tiburón martillo, BRUVS pelágicas, Isla del Coco · indicador SLE-01)
#
# Uso: abra el proyecto en RStudio y dé clic en "Source". Con la misma semilla
# siempre sale el mismo archivo. Solo hace falta correrlo si se quiere cambiar el ejemplo.
#
# Diseño del ejemplo:
#   · 2012 a 2025, con 20 a 25 réplicas por año (una fila por despliegue de cámara).
#   · 2015 (12 réplicas) y 2020 (8) tienen pocas réplicas: así la línea base de 5 años
#     queda en 2012, 2013, 2014, 2016 y 2017, y la app avisa sobre los años con pocas réplicas.
#   · Abundancia que baja en los últimos años, para que aparezcan las 5 categorías del AVP.
#   · Sin columnas del proveedor (casi nadie las tiene y es información sensible).
#   · Se guarda en Latin1, como un CSV normal de Excel.
# =============================================================================

set.seed(6)
anios <- 2012:2025
n_por_anio <- c(22, 24, 21, 12, 23, 25, 22, 21, 8, 20, 23, 22, 24, 21)
media_hora <- c(3.0, 3.4, 2.6, 3.0, 3.3, 2.8, 4.6, 2.4, 2.6, 1.4, 2.0, 0.7, 1.6, 1.1)  # MaxN por hora
names(n_por_anio) <- names(media_hora) <- anios
obs <- c("", "", "", "", "visibilidad baja", "corriente fuerte", "termoclina marcada")

d <- do.call(rbind, lapply(anios, function(a) {
  k <- as.character(a); n <- n_por_anio[[k]]
  fechas <- sort(sample(seq(as.Date(paste0(a, "-03-01")), as.Date(paste0(a, "-05-31")), by = "day"), n))
  horas  <- round(runif(n, 1.0, 2.0), 2)
  data.frame(Isla_AMP = "Isla del Coco", Fecha_muestreo = format(fechas),
             Dia = as.integer(format(fechas, "%d")), Mes = as.integer(format(fechas, "%m")), Year = a,
             Estacion = paste0("E", sample(1:8, n, replace = TRUE)),
             S_lewini_MaxN = rnbinom(n, mu = media_hora[[k]] * horas, size = 6),
             Tiempo_video_h = horas,
             Profundidad_m = sample(10:30, n, replace = TRUE),
             Observaciones = sample(obs, n, replace = TRUE))
}))

write.csv(d, "descargas/ejemplo_ficticio_SLE-01_parque_nacional_isla_coco.csv",
          row.names = FALSE, fileEncoding = "Latin1")
cat("✓ Archivo guardado:", nrow(d), "filas\n")
print(table(d$Year))
