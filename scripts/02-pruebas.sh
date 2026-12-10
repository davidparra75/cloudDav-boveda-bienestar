#!/usr/bin/env bash
# Pruebas P-01 a P-06 y P-08 del plan de pruebas. El simulacro (P-07) va en 03-simulacro-failover.sh.
# Uso: bash scripts/02-pruebas.sh [P-01|P-02|...|todas]
# Guarda la salida en docs/resultados-pruebas.txt para la memoria.
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/00-variables.sh >/dev/null
mkdir -p tmp docs
LOG="docs/resultados-pruebas.txt"
exec > >(tee -a "$LOG") 2>&1
echo; echo "===== Ejecucion $(date -u +%Y-%m-%dT%H:%M:%SZ) ====="

crear_pdf() { printf '%%PDF-1.4\n%% %s - documento de prueba cloudDav\n' "$1" > "tmp/$1"; }

p01() {
  echo "--- P-01 Subir y descargar con etiquetas (HU-01)"
  for f in formato-apoyo-alimentario.docx calendario-actividades-2026.pdf; do crear_pdf "$f"
    aws s3api put-object --bucket "$BUCKET_P" --key "general/$f" --body "tmp/$f" \
      --tagging "clasificacion=general&area=bienestar" >/dev/null; done
  for f in acta-comite-2026-11.pdf ultimo-antes-del-desastre.pdf; do crear_pdf "$f"
    aws s3api put-object --bucket "$BUCKET_P" --key "confidencial/$f" --body "tmp/$f" \
      --tagging "clasificacion=confidencial&area=bienestar" >/dev/null; done
  aws s3 ls "s3://$BUCKET_P" --recursive
  aws s3api get-object-tagging --bucket "$BUCKET_P" --key confidencial/acta-comite-2026-11.pdf
  aws s3 cp "s3://$BUCKET_P/confidencial/acta-comite-2026-11.pdf" tmp/descargado.pdf >/dev/null
  cmp tmp/acta-comite-2026-11.pdf tmp/descargado.pdf && echo "RESULTADO P-01: archivo integro y etiquetado"
}

p02() {
  echo "--- P-02 URL prefirmada de 10 minutos (HU-01)"
  aws s3 presign "s3://$BUCKET_P/confidencial/acta-comite-2026-11.pdf" --expires-in 600 --region "$REGION_PRINCIPAL"
  echo "Abre la URL ahora (funciona) y otra vez pasados 10 minutos (debe decir AccessDenied / Request has expired)."
}

p03() {
  echo "--- P-03 Estado de replicacion y ETag (HU-02)"
  local k="confidencial/ultimo-antes-del-desastre.pdf"
  for i in $(seq 1 12); do
    st=$(aws s3api head-object --bucket "$BUCKET_P" --key "$k" --query ReplicationStatus --output text)
    echo "Virginia ReplicationStatus: $st"; [ "$st" = "COMPLETED" ] || [ "$st" = "FAILED" ] && break; sleep 10; done
  aws s3api head-object --bucket "$BUCKET_P" --key "$k" --query '{ETag:ETag,Estado:ReplicationStatus}' --region "$REGION_PRINCIPAL"
  aws s3api head-object --bucket "$BUCKET_R" --key "$k" --query '{ETag:ETag,Estado:ReplicationStatus,Clase:StorageClass}' --region "$REGION_REPLICA" \
    || echo "AVISO: no esta en Oregon. Si el estado es FAILED, LabRole no permite CRR en tu lab: usa scripts/plan-b-sync.sh"
}

p04() {
  echo "--- P-04 Sobrescribir y restaurar version (HU-03)"
  local k="confidencial/acta-comite-2026-11.pdf"
  echo "CONTENIDO EQUIVOCADO" > tmp/malo.pdf
  aws s3 cp tmp/malo.pdf "s3://$BUCKET_P/$k" >/dev/null
  aws s3api list-object-versions --bucket "$BUCKET_P" --prefix "$k" --query 'Versions[].{Id:VersionId,Actual:IsLatest,Fecha:LastModified}' --output table
  local vieja; vieja=$(aws s3api list-object-versions --bucket "$BUCKET_P" --prefix "$k" --query 'Versions[?IsLatest==`false`]|[0].VersionId' --output text)
  aws s3api copy-object --bucket "$BUCKET_P" --key "$k" --copy-source "$BUCKET_P/$k?versionId=$vieja" >/dev/null
  aws s3 cp "s3://$BUCKET_P/$k" tmp/restaurado.pdf >/dev/null
  cmp tmp/acta-comite-2026-11.pdf tmp/restaurado.pdf && echo "RESULTADO P-04: contenido original recuperado"
}

p05() {
  echo "--- P-05 Borrar y quitar marcador de borrado (HU-03, D3)"
  local k="general/formato-apoyo-alimentario.docx"
  aws s3 rm "s3://$BUCKET_P/$k"
  aws s3api list-object-versions --bucket "$BUCKET_P" --prefix "$k" --query 'DeleteMarkers[].{Marcador:VersionId,Actual:IsLatest}' --output table
  echo "En Oregon (debe seguir existiendo):"; aws s3 ls "s3://$BUCKET_R/$k" --region "$REGION_REPLICA"
  local dm; dm=$(aws s3api list-object-versions --bucket "$BUCKET_P" --prefix "$k" --query 'DeleteMarkers[?IsLatest==`true`]|[0].VersionId' --output text)
  aws s3api delete-object --bucket "$BUCKET_P" --key "$k" --version-id "$dm" >/dev/null
  echo "En Virginia (recuperado):"; aws s3 ls "s3://$BUCKET_P/$k" && echo "RESULTADO P-05: documento reaparece; Oregon intacto"
}

p06() {
  echo "--- P-06 Regla de 730 dias y restauracion desde Glacier (HU-04)"
  aws s3api get-bucket-lifecycle-configuration --bucket "$BUCKET_P"
  crear_pdf acta-2022-03.pdf
  aws s3api put-object --bucket "$BUCKET_P" --key historico/acta-2022-03.pdf --body tmp/acta-2022-03.pdf \
    --storage-class GLACIER --tagging "clasificacion=confidencial&area=bienestar" >/dev/null
  aws s3api restore-object --bucket "$BUCKET_P" --key historico/acta-2022-03.pdf \
    --restore-request '{"Days":1,"GlacierJobParameters":{"Tier":"Standard"}}' && echo "Restauracion solicitada (Standard, 3-5 h)."
  echo "Revisa luego con: aws s3api head-object --bucket $BUCKET_P --key historico/acta-2022-03.pdf --query Restore"
}

p08() {
  echo "--- P-08 Alerta solo por archivos en criticos/ (reto)"
  crear_pdf caso-estudiante-0457.pdf; crear_pdf no-critico.pdf
  aws s3api put-object --bucket "$BUCKET_P" --key criticos/caso-estudiante-0457.pdf --body tmp/caso-estudiante-0457.pdf \
    --tagging "clasificacion=critico&area=bienestar" >/dev/null
  aws s3api put-object --bucket "$BUCKET_P" --key general/no-critico.pdf --body tmp/no-critico.pdf >/dev/null
  echo "Deberia llegar UN solo correo (por criticos/caso-estudiante-0457.pdf) y ninguno por general/no-critico.pdf."
}

case "${1:-todas}" in
  P-01) p01;; P-02) p02;; P-03) p03;; P-04) p04;; P-05) p05;; P-06) p06;; P-08) p08;;
  todas) p01; p02; p03; p04; p05; p06; p08;;
  *) echo "Uso: $0 [P-01|P-02|P-03|P-04|P-05|P-06|P-08|todas]"; exit 1;;
esac
