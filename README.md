# Actividad 6 — Problema de reglas de asociación

Proyecto de análisis en R del archivo `DATASET_RP_3.xlsx` (Online Retail II).
El script `actividad6_reglas_asociacion.R` realiza el análisis de cestas de compra
para transacciones de 2010 y 2011, excluyendo facturas canceladas cuyo código
empieza con `C`.

## Ejecución

1. Coloca `DATASET_RP_3.xlsx` en la misma carpeta que el script.
2. Abre esa carpeta como directorio de trabajo en R/RStudio.
3. Ejecuta:

```r
source("actividad6_reglas_asociacion.R")
```

El script instala, si hace falta, los paquetes `readxl`, `arules`, `arulesViz` y
`htmlwidgets`. Identifica las columnas de factura, producto y fecha por nombres
habituales; también acepta los nombres `id_compra` e `item` del enunciado.
Si la hoja Excel usa otros nombres, el script muestra las columnas detectadas y
señala cuál debe ajustarse.

## Criterios del análisis

- Se conservan únicamente compras fechadas entre 2010 y 2011.
- Se excluyen facturas canceladas (identificador iniciado por `C`).
- Si existe una columna de cantidad, se descartan filas con cantidad no positiva
  para evitar tratar devoluciones como ventas.
- Cada producto se cuenta una sola vez por factura.
- La confianza mínima es 75%, con reglas de longitud 2 a 3.
- Se explora el soporte mínimo desde 0.02 hasta 0.0001 y se busca un conjunto
  manejable de 10 a 30 reglas. El soporte efectivo y el recuento por umbral se
  registran durante la ejecución.

## Entregables generados

En `resultados/` se crean:

- `reglas_asociacion.csv`: reglas ordenadas por lift (incluye soporte y confianza).
- `evaluacion_soportes.csv`: cantidad de reglas obtenida para cada soporte probado.
- `reglas_interactivas.html`: visualización interactiva de arulesViz, para abrir
  en un navegador.

El archivo Excel contiene los datos de entrada y no se modifica. Las reglas
muestran asociaciones frecuentes, no una relación causal entre productos.
