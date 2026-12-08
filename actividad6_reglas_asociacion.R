# ACTIVIDAD 6 — Reglas de asociación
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

# 2. Carga y reparación del formato -----------------------------------------
datos <- as.data.frame(readxl::read_excel(archivo, .name_repair = "minimal"),
                       stringsAsFactors = FALSE)
nombres_originales <- trimws(names(datos))

# El archivo entregado puede tener una sola columna con encabezado
# 'id_compra,item' y filas del tipo '536365,PRODUCTO'. Separar esos valores
# usando la primera coma; no se inventan fechas ni columnas ausentes.
normalizar <- function(x) {
  x <- iconv(x, from = "", to = "ASCII//TRANSLIT")
  tolower(gsub("[^[:alnum:]]", "", x))
}
nombres <- normalizar(nombres_originales)
idx_comb <- which(grepl("(idcompra|invoiceno|invoice|factura).*item|item.*(idcompra|invoiceno|invoice|factura)",
                        nombres))
if (length(idx_comb) == 0L && ncol(datos) >= 1L) {
  # También reconocer valores separados bajo un encabezado no estándar.
  muestras <- as.character(utils::head(datos[[1L]], 20L))
  if (any(grepl("^[^,]+,.*$", muestras), na.rm = TRUE) &&
      (ncol(datos) == 1L || all(vapply(datos[-1L], function(x) all(is.na(x)), logical(1))))) {
    idx_comb <- 1L
  }
}
if (length(idx_comb) > 0L) {
  idx <- idx_comb[1L]
  combinado <- as.character(datos[[idx]])
  separado <- strsplit(combinado, ",", fixed = TRUE)
  factura_extraida <- vapply(separado, function(x) if (length(x) >= 2L) trimws(x[1L]) else NA_character_, character(1))
  item_extraido <- vapply(separado, function(x) if (length(x) >= 2L) trimws(paste(x[-1L], collapse = ",")) else NA_character_, character(1))
  datos[[idx]] <- factura_extraida
  names(datos)[idx] <- "id_compra"
  datos$item <- item_extraido
  cat("Se separó la columna combinada de factura y producto.\n")
}

# Quitar columnas completamente vacías (por ejemplo, las importadas como ...2).
es_vacia <- vapply(datos, function(x) all(is.na(x) | trimws(as.character(x)) == ""), logical(1))
datos <- datos[, !es_vacia, drop = FALSE]
nombres_originales <- trimws(names(datos))
nombres <- normalizar(nombres_originales)

buscar_columna <- function(opciones, descripcion, obligatoria = TRUE) {
  i <- match(opciones, nombres, nomatch = 0L)
  i <- i[i > 0L]
  if (length(i) == 0L) {
    if (!obligatoria) return(NA_character_)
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
  "fecha de compra", obligatoria = FALSE
)

# 3. Filtro de datos ---------------------------------------------------------
factura <- trimws(as.character(datos[[col_factura]]))
producto <- trimws(as.character(datos[[col_item]]))
valido <- !is.na(factura) & factura != "" &
  !is.na(producto) & producto != "" &
  !grepl("^C", factura, ignore.case = TRUE)

if (!is.na(col_fecha)) {
  fecha <- datos[[col_fecha]]
  if (inherits(fecha, "Date") || inherits(fecha, "POSIXt")) {
    anio <- as.integer(format(as.Date(fecha), "%Y"))
  } else if (is.numeric(fecha)) {
    anio <- as.integer(format(as.Date(fecha, origin = "1899-12-30"), "%Y"))
  } else {
    fecha_texto <- as.character(fecha)
    anio_texto <- regmatches(fecha_texto, regexpr("(19|20)[0-9]{2}", fecha_texto))
    anio <- suppressWarnings(as.integer(anio_texto))
  }
  valido <- valido & !is.na(anio) & anio >= 2010 & anio <= 2011
  alcance_fecha <- "Se aplicó el filtro de fechas 2010–2011."
} else {
  # El archivo actual sólo proporciona factura y producto; es imposible aplicar
  # un filtro temporal sin una columna de fecha. Se conserva el conjunto dado y
  # se informa explícitamente esta limitación en consola y en el informe.
  alcance_fecha <- paste(
    "AVISO: el Excel no contiene una columna de fecha; no se pudo aplicar el filtro 2010–2011.",
    "Los resultados corresponden a todas las transacciones disponibles."
  )
  warning(alcance_fecha, call. = FALSE)
}

# Si existe una columna de cantidad, excluir devoluciones/cantidades no positivas.
col_cantidad <- buscar_columna(c("quantity", "cantidad", "qty"), "cantidad", obligatoria = FALSE)
if (!is.na(col_cantidad)) {
  cantidad <- suppressWarnings(as.numeric(datos[[col_cantidad]]))
  valido <- valido & !is.na(cantidad) & cantidad > 0
}

limpio <- data.frame(
  factura = factura[valido],
  producto = producto[valido],
  stringsAsFactors = FALSE
)
limpio <- unique(limpio)
if (nrow(limpio) == 0L) stop("No quedaron filas válidas después de limpiar el archivo.")

cat("\n", alcance_fecha, "\n", sep = "")
cat("Filas válidas:", nrow(limpio), "\n")
cat("Compras distintas:", length(unique(limpio$factura)), "\n")
cat("Productos distintos:", length(unique(limpio$producto)), "\n")

# 4. Construcción de cestas de compra ---------------------------------------
por_factura <- split(limpio$producto, limpio$factura)
transacciones <- arules::transactions(lapply(por_factura, unique))
cat("Transacciones preparadas:", length(transacciones), "\n")
if (length(transacciones) < 2L) stop("Se requieren al menos dos transacciones para buscar asociaciones.")

# 5. Búsqueda del soporte mínimo --------------------------------------------
confianza_minima <- 0.75
soportes <- exp(seq(log(0.02), log(0.0001), length.out = 30))
objetivo_min <- 10L
objetivo_max <- 30L
reglas_elegidas <- NULL
mejores_reglas <- NULL
soporte_elegido <- NA_real_
soporte_mejor <- NA_real_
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

  if (n_reglas > 0L && (is.null(mejores_reglas) || n_reglas > length(mejores_reglas))) {
    mejores_reglas <- reglas
    soporte_mejor <- soporte
  }
  if (n_reglas >= objetivo_min && n_reglas <= objetivo_max) {
    reglas_elegidas <- reglas
    soporte_elegido <- soporte
    break
  }
  if (n_reglas > objetivo_max) {
    reglas_elegidas <- reglas
    soporte_elegido <- soporte
    break
  }
}

if (is.null(reglas_elegidas)) {
  if (is.null(mejores_reglas) || length(mejores_reglas) == 0L) {
    stop("No se encontraron reglas con confianza >= 75% en los soportes evaluados. Revisa los datos o los umbrales.")
  }
  reglas_elegidas <- mejores_reglas
  soporte_elegido <- soporte_mejor
  warning("Se encontraron menos de 10 reglas; se exportan todas las reglas disponibles con el mejor recuento.", call. = FALSE)
}
if (length(reglas_elegidas) > objetivo_max) {
  reglas_elegidas <- head(sort(reglas_elegidas, by = "lift", decreasing = TRUE), objetivo_max)
}
reglas_elegidas <- sort(reglas_elegidas, by = "lift", decreasing = TRUE)

# 6. Exportación, resumen e interpretación ----------------------------------
dir.create("resultados", showWarnings = FALSE)
write.csv(conteos, "resultados/evaluacion_soportes.csv", row.names = FALSE)
reglas_df <- as(reglas_elegidas, "data.frame")
write.csv(reglas_df, "resultados/reglas_asociacion.csv", row.names = FALSE)

resumen <- c(
  "ACTIVIDAD 6 — REGLAS DE ASOCIACIÓN",
  "",
  paste("Archivo de entrada:", archivo),
  alcance_fecha,
  paste("Filas válidas (factura-producto):", nrow(limpio)),
  paste("Compras distintas:", length(unique(limpio$factura))),
  paste("Productos distintos:", length(unique(limpio$producto))),
  paste("Transacciones preparadas:", length(transacciones)),
  paste("Soporte mínimo seleccionado:", format(soporte_elegido, digits = 6)),
  paste("Confianza mínima:", confianza_minima),
  paste("Reglas exportadas:", length(reglas_elegidas)),
  "",
  "Las reglas describen coocurrencia; no demuestran causalidad.",
  "La interpretación de una regla X => Y es que X aparece asociado con Y en las cestas analizadas."
)
writeLines(resumen, "resultados/resumen_analisis.txt", useBytes = TRUE)

cat("\nSoporte mínimo seleccionado:", format(soporte_elegido, digits = 6), "\n")
cat("Confianza mínima:", confianza_minima, "\n")
cat("Reglas presentadas:", length(reglas_elegidas), "\n\n")
arules::inspect(utils::head(reglas_elegidas, 20))

# 7. Visualización interactiva ----------------------------------------------
if (length(reglas_elegidas) >= 2L) {
  tryCatch({
    grafico <- arulesViz::plot(reglas_elegidas, method = "graph", engine = "htmlwidget")
    htmlwidgets::saveWidget(grafico, "resultados/reglas_interactivas.html", selfcontained = TRUE)
    cat("Visualización interactiva: resultados/reglas_interactivas.html\n")
  }, error = function(e) {
    warning("No se pudo crear la visualización interactiva: ", conditionMessage(e), call. = FALSE)
  })
} else {
  warning("Se generó el CSV, pero se necesitan al menos dos reglas para el grafo interactivo.", call. = FALSE)
}

cat("\nResumen guardado en resultados/resumen_analisis.txt\n")
# Fin del análisis. La asociación indica coocurrencia, no causalidad.
