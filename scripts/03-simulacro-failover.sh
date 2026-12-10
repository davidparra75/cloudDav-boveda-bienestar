#!/usr/bin/env bash
# P-07 / HU-05: simulacro de perdida de la region primaria (T0 a T4).
# Simula la caida de Virginia con una politica Deny y opera desde Oregon.
# Las horas quedan en docs/simulacro-failover.txt para llenar la diapositiva 31.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/00-variables.sh >/dev/null
mkdir -p tmp docs
LOG="docs/simulacro-failover.txt"
exec > >(tee -a "$LOG") 2>&1
ahora() { date -u +%Y-%m-%dT%H:%M:%SZ; }
K="confidencial/ultimo-antes-del-desastre.pdf"
POL_ORIGINAL="tmp/politica-original.json"

echo "===== Simulacro $(ahora) ====="
aws s3api get-bucket-policy --bucket "$BUCKET_P" --query Policy --output text > "$POL_ORIGINAL"
ETAG_V=$(aws s3api head-object --bucket "$BUCKET_P" --key "$K" --query ETag --output text)
echo "ETag en Virginia antes del desastre: $ETAG_V"

# T0 - Desastre: se agrega un Deny a la politica existente (se mantiene "solo HTTPS")
python3 - "$POL_ORIGINAL" "$BUCKET_P" > tmp/politica-desastre.json <<'EOF'
import json, sys
p = json.load(open(sys.argv[1])); b = sys.argv[2]
p["Statement"].append({"Sid": "SimulacroDesastre", "Effect": "Deny", "Principal": "*",
  "Action": ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject"],
  "Resource": f"arn:aws:s3:::{b}/*"})
print(json.dumps(p))
EOF
aws s3api put-bucket-policy --bucket "$BUCKET_P" --policy file://tmp/politica-desastre.json
T0=$(ahora); echo "T0 Desastre: $T0"; sleep 5

# T1 - Deteccion
if ! aws s3 cp "s3://$BUCKET_P/$K" tmp/x.pdf >/dev/null 2>tmp/err.txt && grep -qE "AccessDenied|Forbidden|403" tmp/err.txt; then
  T1=$(ahora); echo "T1 Virginia no responde (Access Denied): $T1"
else T1=$(ahora); echo "AVISO: Virginia aun responde ($T1); espera unos segundos y reintenta"; fi

# T2 - Failover: lectura desde Oregon
aws s3 cp "s3://$BUCKET_R/$K" tmp/desde-oregon.pdf --region "$REGION_REPLICA" >/dev/null
ETAG_R=$(aws s3api head-object --bucket "$BUCKET_R" --key "$K" --region "$REGION_REPLICA" --query ETag --output text)
T2=$(ahora); echo "T2 Descarga desde Oregon: $T2 | ETag Oregon: $ETAG_R"

# T3 - Contingencia: se trabaja en Oregon
echo "Documento creado durante el incidente $(ahora)" > tmp/creado-durante-incidente.pdf
aws s3 cp tmp/creado-durante-incidente.pdf "s3://$BUCKET_R/confidencial/creado-durante-incidente.pdf" --region "$REGION_REPLICA" >/dev/null
T3=$(ahora); echo "T3 Documento nuevo en Oregon: $T3"

read -rp "Toma las capturas (Access Denied en Virginia y descarga en Oregon). Enter para hacer failback... "

# T4 - Failback: se quita el bloqueo y se devuelve lo nuevo a Virginia
aws s3api put-bucket-policy --bucket "$BUCKET_P" --policy "file://$POL_ORIGINAL"
aws s3 cp "s3://$BUCKET_R/confidencial/creado-durante-incidente.pdf" \
  "s3://$BUCKET_P/confidencial/creado-durante-incidente.pdf" --source-region "$REGION_REPLICA" --region "$REGION_PRINCIPAL" >/dev/null
T4=$(ahora); echo "T4 Region restablecida: $T4"

python3 - "$T0" "$T2" <<'EOF'
import sys; from datetime import datetime as d
f = lambda s: d.strptime(s, "%Y-%m-%dT%H:%M:%SZ")
print(f"RTO (T2 - T0): {(f(sys.argv[2]) - f(sys.argv[1])).total_seconds()/60:.1f} min")
EOF
[ "$ETAG_V" = "$ETAG_R" ] && echo "Integridad: ETag igual -> RPO = 0 documentos" || echo "Integridad: ETag DISTINTO"
echo "Versiones en Oregon:"; aws s3api get-bucket-versioning --bucket "$BUCKET_R" --region "$REGION_REPLICA"
