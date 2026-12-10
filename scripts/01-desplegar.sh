#!/usr/bin/env bash
# Despliega las dos pilas EN ORDEN: primero Oregon (replica), luego Virginia (principal).
# Uso (desde la raiz del repo, en CloudShell):
#   NOMBRE_BASE=bienestar-docs CORREO=tu@correo.com bash scripts/01-desplegar.sh
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/00-variables.sh

echo ">> 1/2 Pila caso07-replica en $REGION_REPLICA"
aws cloudformation deploy \
  --region "$REGION_REPLICA" \
  --stack-name caso07-replica \
  --template-file plantillas/replica.yaml \
  --parameter-overrides NombreBase="$NOMBRE_BASE" \
  --no-fail-on-empty-changeset

echo ">> 2/2 Pila caso07-principal en $REGION_PRINCIPAL"
aws cloudformation deploy \
  --region "$REGION_PRINCIPAL" \
  --stack-name caso07-principal \
  --template-file plantillas/principal.yaml \
  --parameter-overrides NombreBase="$NOMBRE_BASE" CorreoAlertas="$CORREO" ModoAlerta="$MODO_ALERTA" \
  --no-fail-on-empty-changeset

echo
echo "Listo. Revisa tu correo ($CORREO) y CONFIRMA la suscripcion de SNS (\"Confirm subscription\")."
aws cloudformation describe-stacks --region "$REGION_PRINCIPAL" --stack-name caso07-principal \
  --query "Stacks[0].Outputs" --output table
