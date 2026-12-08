# Actividad 6 — Problema de reglas de asociación

Proyecto de análisis de cestas de compra con R y `arules`, usando `DATASET_RP_3.xlsx`.

## Ejecutar en Google Colab

1. Abre `Actividad6_Reglas_de_Asociacion_Colab.ipynb` en Google Colab.
2. Ejecuta las celdas en orden. El notebook clona este repositorio, instala R y los paquetes requeridos, corre el análisis y descarga los resultados.
3. Revisa `resultados/resumen_analisis.txt` y los CSV antes de entregar.

También puede ejecutarse desde R/RStudio, con el Excel y el script en la misma carpeta:

```r
source("actividad6_reglas_asociacion.R")
```

El script reconoce columnas habituales de factura y producto. También repara el formato del Excel actual: si encuentra una columna combinada con valores como `536365,WHITE HANGING HEART T-LIGHT HOLDER`, la separa por la primera coma en factura y producto. Las columnas vacías se descartan.

## Importante: fecha ausente en el Excel disponible

El archivo del repositorio presenta los datos en una columna combinada de factura/producto y no contiene una columna de fecha. Por ello no se puede verificar ni aplicar el filtro 2010–2011. El script informa esta limitación y analiza las transacciones que sí están disponibles, sin inventar fechas. Si la consigna exige estrictamente ese intervalo, hace falta reemplazar el Excel por la versión original que incluya fecha y volver a ejecutar el cuaderno.

Se excluyen identificadores de factura que comienzan con `C`. Si el archivo proporciona una columna de cantidad, también se excluyen cantidades no positivas. Cada producto se cuenta una sola vez por factura. Se buscan reglas con confianza mínima de 75% y longitud entre 2 y 3; los resultados se ordenan por lift y se limita la salida a 30 reglas cuando hay más.

## Entregables

El script genera en `resultados/`:

- `reglas_asociacion.csv`: reglas con soporte, confianza y lift.
- `evaluacion_soportes.csv`: número de reglas obtenido en los soportes evaluados.
- `resumen_analisis.txt`: recuentos, soporte elegido y limitaciones del análisis.
- `reglas_interactivas.html`: visualización interactiva cuando es posible generarla.

Las reglas muestran asociaciones/coocurrencias; no prueban causalidad. No se deben reportar resultados numéricos hasta ejecutar correctamente el análisis con los datos.
