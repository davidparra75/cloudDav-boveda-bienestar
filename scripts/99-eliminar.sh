#!/usr/bin/env bash
# Borra todo en orden inverso: primero Virginia, luego Oregon.
# Los buckets versionados deben vaciarse (versiones y marcadores) antes de borrar la pila.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/00-variables.sh >/dev/null
read -rp "Esto BORRA ambos buckets y todas sus versiones. Escribe 'borrar' para continuar: " ok
[ "$ok" = "borrar" ] || exit 1

vaciar() {
python3 - "$1" "$2" <<'EOF'
import sys, boto3
b = boto3.resource("s3", region_name=sys.argv[2]).Bucket(sys.argv[1])
try:
    b.object_versions.delete(); print(f"Vaciado {sys.argv[1]}")
except Exception as e:
    print(f"Aviso {sys.argv[1]}: {e}")
EOF
}

aws s3api delete-bucket-replication --bucket "$BUCKET_P" 2>/dev/null || true
vaciar "$BUCKET_P" "$REGION_PRINCIPAL"
aws cloudformation delete-stack --region "$REGION_PRINCIPAL" --stack-name caso07-principal
aws cloudformation wait stack-delete-complete --region "$REGION_PRINCIPAL" --stack-name caso07-principal
vaciar "$BUCKET_R" "$REGION_REPLICA"
aws cloudformation delete-stack --region "$REGION_REPLICA" --stack-name caso07-replica
aws cloudformation wait stack-delete-complete --region "$REGION_REPLICA" --stack-name caso07-replica
echo "Todo eliminado."
