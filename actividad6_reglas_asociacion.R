# ACTIVIDAD 6 — Reglas de asociación (DATASET_RP_3)
# Ejecutar desde la carpeta que contiene DATASET_RP_3.xlsx.
# Los resultados se guardan en resultados/.

# 1. Preparación ------------------------------------------------------------
paquetes <- c("readxl", "arules", "arulesViz", "htmlwidgets")
pendientes <- paquetes[!vapply(paquetes, requireNamespace, logical(1), quietly = TRUE)]
if (length(pendientes) > 0) {
  install.packages(pendientes, repos = "https://cloud.r-project.org")
}

suppressPackageStartupMessages({
  library(readxl)
  library(arules)
  library(arulesViz)
  library(htmlwidgets)
})

archivo <- "DATASET_RP_3.xlsx"
if (!file.exists(archivo)) {
  stop("No se encontró '", archivo, "'. Coloca el archivo Excel junto a este script.")
}

# 2. Carga e identificación de variables -----------------------------------
datos <- readxl::read_excel(archivo)
nombres_originales <- names(datos)
normalizar <- function(x) {
  x <- iconv(x, from = "", to = "ASCII//TRANSLIT")
  tolower(gsub("[^[:alnum:]]", "", x))
}
nombres <- normalizar(nombres_originales)

buscar_columna <- function(opciones, descripcion) {
  i <- match(opciones, nombres, nomatch = 0L)
  i <- i[i > 0L]
  if (length(i) == 0L) {
    stop("No se identificó la columna de ", descripcion,
         ". Columnas disponibles: ", paste(nombres_originales, collapse = ", "))
  }
  nombres_originales[i[1L]]
}

col_factura <- buscar_columna(
  c("idcompra", "invoiceno", "invoicenumber", "invoice", "factura", "numerofactura"),
  "número de factura/id_compra"
)
col_item <- buscar_columna(
  c("item", "description", "product", "producto", "descripcion", "nombreproducto"),
  "producto/item"
)
col_fecha <- buscar_columna(
  c("invoicedate", "date", "fecha", "fechafactura", "fechacompra"),
  "fecha de compra"
)

# 3. Filtro de fechas y transacciones válidas -------------------------------
# readxl normalmente carga las fechas como POSIXct/Date. Para texto se extrae
# el año de cuatro dígitos, evitando ambigüedades entre día y mes.
fecha <- datos[[col_fecha]]
if (inherits(fecha, "Date") || inherits(fecha, "POSIXt")) {
  anio <- as.integer(format(as.Date(fecha), "%Y"))
} else if (is.numeric(fecha)) {
  anio <- as.integer(format(as.Date(fecha, origin = "1899-12-30"), "%Y"))
} else {
  anio_texto <- regmatches(as.character(fecha), regexpr("(19|20)[0-9]{2}", as.character(fecha)))
  anio <- suppressWarnings(as.integer(anio_texto))
}

factura <- trimws(as.character(datos[[col_factura]]))
producto <- trimws(as.character(datos[[col_item]]))
valido <- !is.na(factura) & factura != "" &
  !is.na(producto) & producto != "" &
  !is.na(anio) & anio >= 2010 & anio <= 2011 &
  !grepl("^C", factura, ignore.case = TRUE)

# Si existe una columna de cantidad, excluir devoluciones/cantidades no positivas.
col_cantidad_idx <- match(c("quantity", "cantidad", "qty"), nombres, nomatch = 0L)
col_cantidad_idx <- col_cantidad_idx[col_cantidad_idx > 0L]
if (length(col_cantidad_idx) > 0L) {
  cantidad <- suppressWarnings(as.numeric(datos[[nombres_originales[col_cantidad_idx[1L]]]]))
  valido <- valido & !is.na(cantidad) & cantidad > 0
}

limpio <- data.frame(
  factura = factura[valido],
  producto = producto[valido],
  stringsAsFactors = FALSE
)
# Una compra contiene un producto una sola vez, aunque aparezca repetido en filas.
limpio <- unique(limpio)
if (nrow(limpio) == 0L) stop("No quedaron filas después de aplicar los filtros.")

cat("Filas válidas:", nrow(limpio), "\n")
cat("Compras distintas:", length(unique(limpio$factura)), "\n")
cat("Productos distintos:", length(unique(limpio$producto)), "\n")

# 4. Construcción de cestas de compra ---------------------------------------
por_factura <- split(limpio$producto, limpio$factura)
transacciones <- arules::transactions(lapply(por_factura, unique))
cat("Transacciones preparadas:", length(transacciones), "\n")

# 5. Búsqueda del soporte mínimo --------------------------------------------
# Se prueba una secuencia descendente de soportes. Se escoge el primer umbral
# que genera entre 10 y 30 reglas con confianza >= 75% (máxima especificidad
# posible). Si no existe un umbral en ese rango, se usa el más cercano con al
# menos 10 reglas; los resultados exportados se limitan a 30 reglas.
confianza_minima <- 0.75
soportes <- exp(seq(log(0.02), log(0.0001), length.out = 30))
objetivo_min <- 10L
objetivo_max <- 30L
reglas_elegidas <- NULL
soporte_elegido <- NA_real_
conteos <- data.frame(soporte = numeric(), reglas = integer())

for (soporte in soportes) {
  reglas <- suppressWarnings(arules::apriori(
    transacciones,
    parameter = list(supp = soporte, conf = confianza_minima,
                     minlen = 2, maxlen = 3, target = "rules")
  ))
  n_reglas <- length(reglas)
  conteos <- rbind(conteos, data.frame(soporte = soporte, reglas = n_reglas))
  cat(sprintf("Soporte %.6f -> %d reglas\n", soporte, n_reglas))

  if (n_reglas >= objetivo_min && n_reglas <= objetivo_max) {
    reglas_elegidas <- reglas
    soporte_elegido <- soporte
    break
  }
  if (n_reglas > objetivo_max) {
    # Al reducir soporte normalmente aumenta el número de reglas; no seguimos
    # hacia umbrales menores para evitar explosión de resultados.
    reglas_elegidas <- reglas
    soporte_elegido <- soporte
    break
  }
}

if (is.null(reglas_elegidas) || length(reglas_elegidas) < objetivo_min) {
  stop("No se encontraron al menos 10 reglas con confianza >= 75% en el rango ",
       "de soportes evaluado. Revisa los datos o amplía la búsqueda de soportes.")
}

# Si el primer umbral que alcanza 10 reglas supera 30, conservar las 30 de
# mayor lift para mantener una salida legible e informar el umbral usado.
if (length(reglas_elegidas) > objetivo_max) {
  reglas_elegidas <- head(sort(reglas_elegidas, by = "lift", decreasing = TRUE), objetivo_max)
}

# 6. Revisión y exportación de reglas ---------------------------------------
reglas_elegidas <- sort(reglas_elegidas, by = "lift", decreasing = TRUE)
dir.create("resultados", showWarnings = FALSE)
write.csv(conteos, "resultados/evaluacion_soportes.csv", row.names = FALSE)
write.csv(as(reglas_elegidas, "data.frame"),
          "resultados/reglas_asociacion.csv", row.names = FALSE)

cat("\nSoporte mínimo seleccionado:", format(soporte_elegido, digits = 6), "\n")
cat("Confianza mínima:", confianza_minima, "\n")
cat("Reglas presentadas:", length(reglas_elegidas), "\n\n")
inspect(head(reglas_elegidas, 20))

# 7. Visualización interactiva con arulesViz -------------------------------
# El HTML se puede abrir en un navegador o adjuntar como anexo del informe.
if (length(reglas_elegidas) >= 2L) {
  grafico <- arulesViz::plot(reglas_elegidas, method = "graph", engine = "htmlwidget")
  htmlwidgets::saveWidget(grafico,
                          "resultados/reglas_interactivas.html",
                          selfcontained = TRUE)
  cat("Visualización interactiva: resultados/reglas_interactivas.html\n")
} else {
  warning("No hay suficientes reglas para generar el grafo interactivo.")
}

# Fin del análisis. La asociación indica coocurrencia, no causalidad.
