#!/usr/bin/env bash
# Variables comunes. Se cargan con:  source scripts/00-variables.sh
# Edita NOMBRE_BASE y CORREO antes de desplegar.

export NOMBRE_BASE="${NOMBRE_BASE:-bienestar-docs}"
export CORREO="${CORREO:-director@ejemplo.com}"
export MODO_ALERTA="${MODO_ALERTA:-LAMBDA}"   # SNS (opcion A) o LAMBDA (opcion B)

export REGION_PRINCIPAL="us-east-1"
export REGION_REPLICA="us-west-2"
export ID_CUENTA="$(aws sts get-caller-identity --query Account --output text)"
export BUCKET_P="${NOMBRE_BASE}-primario-${ID_CUENTA}"
export BUCKET_R="${NOMBRE_BASE}-replica-${ID_CUENTA}"

echo "Cuenta:    $ID_CUENTA"
echo "Principal: s3://$BUCKET_P ($REGION_PRINCIPAL)"
echo "Replica:   s3://$BUCKET_R ($REGION_REPLICA)"
echo "Alertas:   $MODO_ALERTA -> $CORREO"
