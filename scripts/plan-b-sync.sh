#!/usr/bin/env bash
# Plan B (diapositiva 24): si la replicacion con LabRole queda en FAILED,
# copia manual Virginia -> Oregon. No replica borrados (igual que la decision D3).
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/00-variables.sh >/dev/null
aws s3 sync "s3://$BUCKET_P" "s3://$BUCKET_R" \
  --source-region "$REGION_PRINCIPAL" --region "$REGION_REPLICA" \
  --storage-class STANDARD_IA --exclude "historico/*"
echo "Sincronizacion terminada (sin --delete, los borrados no viajan)."
