# cloudDav · Bóveda de Bienestar (Caso 07)

Gestor de archivos con recuperación ante desastres en Amazon S3: replicación entre regiones (Virginia → Oregón), versionado, ciclo de vida a Glacier, alertas por archivo crítico (S3 → SNS / Lambda) e infraestructura como código con CloudFormation.

**Gestión de Tecnologías en la Nube** · Universidad Nacional de Colombia, Sede Manizales · Diciembre 2026
**Equipo:** Valeria Martinez · Alejandra Rendón · David Parra

---

## Estructura del repositorio

```
├── plantillas/
│   ├── replica.yaml          # Pila caso07-replica   (us-west-2) · se crea PRIMERO
│   └── principal.yaml        # Pila caso07-principal (us-east-1) · se crea DESPUÉS
├── lambda/
│   └── alerta_criticos.py    # Código de la Lambda (opción B del reto; va en línea en principal.yaml)
├── scripts/
│   ├── 00-variables.sh       # Nombre base, correo, regiones, nombres de buckets
│   ├── 01-desplegar.sh       # Despliega las dos pilas en orden
│   ├── 02-pruebas.sh         # Pruebas P-01 a P-06 y P-08
│   ├── 03-simulacro-failover.sh  # P-07: simulacro de pérdida de región (T0–T4, RTO, RPO)
│   ├── plan-b-sync.sh        # Copia manual si la replicación con LabRole falla
│   └── 99-eliminar.sh        # Vacía y elimina todo (orden inverso)
├── politicas-iam/            # Anexo B: políticas de mínimo privilegio para una cuenta real
├── docs/
│   ├── resultados.md         # Resultados de las 8 pruebas y del simulacro
│   └── capturas/             # 23 capturas de pantalla (P-01 a P-08)
└── Presentacion_Capstone_cloudDav_Boveda_Bienestar.pdf
```

## Arquitectura

| Componente | Virginia (us-east-1) | Oregón (us-west-2) |
|---|---|---|
| Bucket | `bienestar-docs-primario-<cuenta>` | `bienestar-docs-replica-<cuenta>` |
| Clase vigente | S3 Standard | S3 Standard-IA |
| A los 730 días | Glacier Flexible Retrieval | Glacier Deep Archive |
| Versiones viejas | Glacier a los 30 días; se borran al año, se guardan las 3 últimas | Igual |
| Seguridad | SSE-S3, solo HTTPS, sin acceso público, ACL desactivadas | Igual |
| Extra | Replicación CRR con LabRole (sin replicar borrados), alerta en `criticos/` | — |

## Cómo desplegar en AWS Academy Learner Lab

1. Entra al curso en AWS Academy → **Modules → Launch AWS Academy Learner Lab** → **Start Lab**. Espera a que el punto junto a "AWS" se ponga verde y haz clic en **AWS** para abrir la consola.
2. En la consola abre **CloudShell** (icono `>_` arriba a la derecha). Puede estar en cualquier región; los scripts indican la región en cada comando.
3. Trae el código a CloudShell:
   ```bash
   git clone https://github.com/<usuario>/cloudDav-boveda-bienestar.git
   cd cloudDav-boveda-bienestar
   ```
   (Si el repo es privado, usa un token personal de GitHub como contraseña, o sube el .zip con **Actions → Upload file** de CloudShell y haz `unzip`.)
4. Despliega (cambia el correo por uno real del equipo):
   ```bash
   NOMBRE_BASE=bienestar-docs CORREO=tu.correo@unal.edu.co MODO_ALERTA=LAMBDA bash scripts/01-desplegar.sh
   ```
   `MODO_ALERTA=SNS` usa la opción A (sin código); `LAMBDA` usa la opción B (correo legible).
5. Abre el correo de **AWS Notifications** y haz clic en **Confirm subscription**. Sin esto no llegan las alertas.
6. Corre las pruebas y el simulacro:
   ```bash
   bash scripts/02-pruebas.sh todas
   bash scripts/03-simulacro-failover.sh
   ```
   Los resultados quedan en `docs/` para llenar las diapositivas 27 y 31.

### Alternativa por consola (sin CLI)
CloudFormation → región **us-west-2** → *Create stack* → subir `plantillas/replica.yaml` → nombre `caso07-replica`. Cuando esté en `CREATE_COMPLETE`, cambia a **us-east-1** y repite con `plantillas/principal.yaml`, nombre `caso07-principal`, y los parámetros `NombreBase` (el mismo) y `CorreoAlertas`.

### Si la replicación queda en `FAILED`
Algunos Learner Lab no dejan que S3 asuma `LabRole`. Comprueba con:
```bash
aws s3api head-object --bucket bienestar-docs-primario-<cuenta> --key confidencial/ultimo-antes-del-desastre.pdf --query ReplicationStatus
```
Si dice `FAILED`, usa el plan B documentado en la diapositiva 24: `bash scripts/plan-b-sync.sh`.

### Limpieza
Al terminar la evaluación: `bash scripts/99-eliminar.sh` (vacía las versiones y borra las pilas en orden inverso). Los objetos en Glacier cobran mínimo 90 días, así que no archives muchos archivos de prueba.

## Resultados

Las 8 pruebas se cumplieron (9 de diciembre de 2026). Simulacro de failover: **RPO = 0 documentos, RTO = 9 s**, mismo ETag en Virginia y Oregón. Detalle en [`docs/resultados.md`](docs/resultados.md) y capturas en [`docs/capturas/`](docs/capturas/).

## Plan de pruebas

| ID | HU | Prueba | Script |
|---|---|---|---|
| P-01 | HU-01 | Subir y descargar con etiquetas | `02-pruebas.sh P-01` |
| P-02 | HU-01 | URL prefirmada de 10 min | `02-pruebas.sh P-02` |
| P-03 | HU-02 | Estado de replicación y ETag | `02-pruebas.sh P-03` |
| P-04 | HU-03 | Sobrescribir y restaurar versión | `02-pruebas.sh P-04` |
| P-05 | HU-03 | Borrar y quitar marcador | `02-pruebas.sh P-05` |
| P-06 | HU-04 | Regla de 730 días y restauración Glacier | `02-pruebas.sh P-06` |
| P-07 | HU-05 | Simulacro de pérdida de región | `03-simulacro-failover.sh` |
| P-08 | Reto | Correo solo por archivo en `criticos/` | `02-pruebas.sh P-08` |

## Limitaciones del Learner Lab

No se pueden crear usuarios ni roles IAM, así que la replicación y la Lambda usan `LabRole`. Las políticas de mínimo privilegio para asistente, auditor, director y rol de replicación están en `politicas-iam/` (reemplaza `<ID_CUENTA>`) para aplicarlas en una cuenta real.

## Costo estimado

≈ 2,06 USD/mes para 50 GB vigentes (26 % del presupuesto de 8 USD). Detalle en la presentación, diapositivas 32 a 35.
