# Resultados de las pruebas

Ejecutadas el 9 de diciembre de 2026 en AWS Academy Learner Lab (cuenta 6136-0604-9309), modo de alerta `LAMBDA`.
Las capturas están en [`capturas/`](capturas/).

## Plan de pruebas

| ID | HU | Prueba | Resultado esperado | Obtenido | Evidencia |
|---|---|---|---|---|---|
| P-01 | HU-01 | Subir y descargar con etiquetas | Archivo íntegro y etiquetado | ✅ 4 archivos subidos, etiquetas `area` y `clasificacion`, descarga idéntica | `P-01-*.png` |
| P-02 | HU-01 | URL prefirmada de 10 min | Funciona y luego caduca | ✅ Descarga con la URL (66 B), vigencia de 600 s | `P-02-*.png` |
| P-03 | HU-02 | Estado de replicación y ETag | COMPLETED / REPLICA, ETag igual | ✅ COMPLETED en Virginia, REPLICA + STANDARD_IA en Oregón, ETag `6ae107311da8303b42c461bb27a9f838` en ambos | `P-03-*.png` |
| P-04 | HU-03 | Sobrescribir y restaurar versión | Contenido original recuperado | ✅ Versión original restaurada y verificada byte a byte | `P-04-*.png` |
| P-05 | HU-03 | Borrar y quitar marcador | Reaparece; Oregón intacto | ✅ Delete marker creado, archivo intacto en Oregón, recuperado al quitar el marcador | `P-05-*.png` |
| P-06 | HU-04 | Regla de 730 días y restauración Glacier | Regla activa; objeto restaurado | ✅ Regla activa; restauración Standard solicitada 17:09 y completada | `P-06-*.png` |
| P-07 | HU-05 | Simulacro de pérdida de región | Operación desde Oregón, RPO = 0 | ✅ RPO = 0, RTO = 9 s | `P-07-*.png` |
| P-08 | Reto | Archivo en criticos/ y en general/ | Correo solo por el crítico | ✅ Un solo correo, por `criticos/caso-estudiante-0457.pdf` | `P-08-*.png` |

## Simulacro de failover (hora de Colombia, UTC−5)

| Momento | Hora |
|---|---|
| T0 · Desastre (política Deny en Virginia) | 17:02:19 |
| T1 · Virginia no responde (Access Denied) | entre 17:02:19 y 17:02:28 |
| T2 · Descarga desde Oregón | 17:02:28 |
| T3 · Documento nuevo en Oregón | 17:02:29 |
| T4 · Región restablecida (failback) | 17:05:50 |

| Métrica | Objetivo | Obtenido |
|---|---|---|
| RPO | 0 documentos | 0 documentos |
| RTO (T2 − T0) | ≤ 15 min | 9 segundos (con script; manual por consola, pocos minutos) |
| Integridad (ETag) | Igual | Igual |
| Versiones en Oregón | Sí | Sí (Enabled) |

## Notas

- La replicación con `LabRole` funcionó en este Learner Lab; no fue necesario el plan B (`plan-b-sync.sh`).
- La salida del primer simulacro muestra «AVISO: Virginia aun responde». Fue un error de lectura del script (con `pipefail` el `grep` no detectaba el 403), no de AWS: la captura `P-07-access-denied-virginia.png` confirma el bloqueo. El script ya está corregido.
- S3 no pasa a Glacier objetos de menos de 128 KB (`TransitionDefaultMinimumObjectSize`). No afecta a los documentos reales de la oficina.
