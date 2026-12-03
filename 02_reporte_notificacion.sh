#!/bin/bash
# ==============================================================================
# Proyecto EFD : Sistema Automatizado de Copias de Seguridad Diarias con Reporte
# Curso        : 5C003-ACSV - Shell Scripting (Ciclo V - IDAT)
# Docente      : Prof. Rommel Andrés Gonzales Guevara
# Autor Módulo : Emelyn Roxana Palacios Mamani (Rama: feature/emelyn-reporte-envio)
# Archivo      : 02_reporte_notificacion.sh
# Descripción  : Analiza el historial de backups con AWK y SED, genera el
#                reporte diario consolidado y gestiona el envío por correo
#                electrónico (o genera despacho auditable .eml si no hay SMTP).
# Uso          : ./02_reporte_notificacion.sh [correo_destino_opcional]
# ==============================================================================

set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF_FILE="$BASE_DIR/config/backup.conf"

if [[ -f "$CONF_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$CONF_FILE"
else
    LOG_DIR="$BASE_DIR/logs"
    REPORT_DIR="$BASE_DIR/reportes"
    CORREO_DESTINO="operaciones.ti@empresa.local"
fi

if [[ $# -ge 1 ]]; then
    CORREO_DESTINO="$1"
fi

mkdir -p "$LOG_DIR" "$REPORT_DIR"

HISTORIAL_LOG="$LOG_DIR/historial_backups.log"
FECHA_HOY="$(date '+%Y%m%d')"
FECHA_LEGIBLE="$(date '+%Y-%m-%d %H:%M:%S')"
REPORTE_TXT="$REPORT_DIR/reporte_diario_${FECHA_HOY}.txt"
DESPACHO_EML="$REPORT_DIR/despacho_correo_${FECHA_HOY}.eml"

echo "======================================================================"
echo "  MÓDULO 2: REPORTE DIARIO Y NOTIFICACIÓN (EMELYN PALACIOS)           "
echo "======================================================================"

# 1. Validar que exista el log de historial
if [[ ! -s "$HISTORIAL_LOG" ]]; then
    echo "[ERROR DE VALIDACIÓN] No existe historial de backups en '$HISTORIAL_LOG'." >&2
    echo "                      Ejecute primero './01_backup_diario.sh'." >&2
    exit 2
fi

# 2. Procesamiento analítico con AWK (conteo de exitosos, errores y último respaldo)
TOTAL_EVENTOS="$(awk -F'|' 'END {print NR}' "$HISTORIAL_LOG")"
TOTAL_OK="$(awk -F'|' '$5=="EXITOSO" {c++} END {print c+0}' "$HISTORIAL_LOG")"
TOTAL_ERR="$(awk -F'|' '$5=="ERROR" {c++} END {print c+0}' "$HISTORIAL_LOG")"
ULTIMA_LINEA="$(tail -n 1 "$HISTORIAL_LOG")"

ULT_FECHA="$(echo "$ULTIMA_LINEA" | awk -F'|' '{print $1}')"
ULT_ARCHIVO="$(echo "$ULTIMA_LINEA" | awk -F'|' '{print $2}')"
ULT_TAMANO="$(echo "$ULTIMA_LINEA" | awk -F'|' '{print $3}')"
ULT_HASH="$(echo "$ULTIMA_LINEA" | awk -F'|' '{print $4}')"
ULT_ESTADO="$(echo "$ULTIMA_LINEA" | awk -F'|' '{print $5}')"

# 3. Formateo de estados en flujo con SED (sin alterar el archivo original)
DETALLE_FORMATEADO="$(tail -n 10 "$HISTORIAL_LOG" | sed -E 's/\|EXITOSO\|/ | [OK - VERIFICADO] | /g; s/\|ERROR\|/ | [CRÍTICO - REVISAR] | /g')"

# 4. Construcción del reporte consolidado
{
    echo "======================================================================"
    echo "         REPORTE DIARIO DE COPIAS DE SEGURIDAD - ÁREA DE TI           "
    echo "======================================================================"
    echo " Fecha de emisión : $FECHA_LEGIBLE"
    echo " Servidor origen  : $(hostname) (Usuario: ${USER:-$(whoami)})"
    echo " Destinatario     : $CORREO_DESTINO"
    echo "----------------------------------------------------------------------"
    echo " RESUMEN EJECUTIVO (PROCESADO CON AWK)"
    echo "  -> Total de eventos registrados : $TOTAL_EVENTOS"
    echo "  -> Respaldos EXITOSOS           : $TOTAL_OK"
    echo "  -> Respaldos con ERROR          : $TOTAL_ERR"
    echo "  -> Último respaldo              : $ULT_ARCHIVO ($ULT_TAMANO)"
    echo "  -> Firma SHA-256                : $ULT_HASH"
    echo "  -> Estado último evento         : $ULT_ESTADO ($ULT_FECHA)"
    echo "----------------------------------------------------------------------"
    echo " ÚLTIMOS EVENTOS REGISTRADOS (TRANSFORMADOS CON SED)"
    echo "$DETALLE_FORMATEADO"
    echo "======================================================================"
} > "$REPORTE_TXT"

cat "$REPORTE_TXT"

# 5. Envío de correo (con respaldo auditable .eml si el servidor no tiene SMTP activo)
ASUNTO="[TI-BACKUP] Reporte Diario de Respaldos ($(hostname)) - Estado: $ULT_ESTADO"

if command -v mail >/dev/null 2>&1; then
    if mail -s "$ASUNTO" "$CORREO_DESTINO" < "$REPORTE_TXT" 2>/dev/null; then
        echo "[OK] Reporte enviado vía servicio 'mail' hacia: $CORREO_DESTINO"
    else
        echo "[AVISO] Comando 'mail' sin servidor SMTP configurado. Generando despacho local..."
    fi
else
    echo "[INFO] Sin cliente SMTP local activo. Generando archivo de despacho auditable..."
fi

{
    echo "From: backup-bot@$(hostname).local"
    echo "To: $CORREO_DESTINO"
    echo "Date: $(date -R)"
    echo "Subject: $ASUNTO"
    echo "Content-Type: text/plain; charset=UTF-8"
    echo ""
    cat "$REPORTE_TXT"
} > "$DESPACHO_EML"

echo " [OK] Reporte guardado en   : $REPORTE_TXT"
echo " [OK] Despacho correo (.eml): $DESPACHO_EML"
echo "======================================================================"
exit 0
