# Copia de referencia del codigo que va en linea (ZipFile) en plantillas/principal.yaml
import os
import boto3
from urllib.parse import unquote_plus

sns = boto3.client("sns")
TOPICO = os.environ["TOPICO"]


def lambda_handler(event, context):
    for registro in event.get("Records", []):
        archivo = unquote_plus(registro["s3"]["object"]["key"])
        tamano_kb = registro["s3"]["object"].get("size", 0) / 1024
        hora = registro["eventTime"]
        quien = registro.get("userIdentity", {}).get("principalId", "desconocido")
        mensaje = (
            "Se subió un documento CRÍTICO a la bóveda de Bienestar.\n\n"
            f"Archivo: {archivo}\n"
            f"Tamaño: {tamano_kb:.1f} KB\n"
            f"Fecha y hora (UTC): {hora}\n"
            f"Subido por: {quien}\n\n"
            "Se copiará automáticamente a la región de respaldo (Oregón)."
        )
        sns.publish(
            TopicArn=TOPICO,
            Subject="Archivo critico subido",
            Message=mensaje,
        )
    return {"procesados": len(event.get("Records", []))}
