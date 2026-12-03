#!/bin/bash
# ==============================================================================
# Proyecto EFD : Sistema Automatizado de Copias de Seguridad Diarias con Reporte
# Curso        : 5C003-ACSV - Shell Scripting (Ciclo V - IDAT)
# Docente      : Prof. Rommel Andrés Gonzales Guevara
# Autor Módulo : Gustavo Adolfo Gonzales Guzmán (Rama: feature/gustavo-backup-core)
# Archivo      : 01_backup_diario.sh
# Descripción  : Motor principal de copias de seguridad comprimidas (.tar.gz)
#                de directorios críticos, con validación de espacio en disco,
#                verificación de integridad SHA-256 y manejo defensivo de errores.
# Uso          : ./01_backup_diario.sh [directorio_origen_opcional]
# ==============================================================================

set -euo pipefail

# Cargar configuración centralizada (o crear valores por defecto si se ejecuta solo)
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF_FILE="$BASE_DIR/config/backup.conf"

if [[ -f "$CONF_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$CONF_FILE"
else
    ORIGEN_DIR="$BASE_DIR/datos_criticos"
    BACKUP_DIR="$BASE_DIR/backups"
    LOG_DIR="$BASE_DIR/logs"
    REPORT_DIR="$BASE_DIR/reportes"
    UMBRAL_DISCO_MAX=85
    DIAS_RETENCION=7
    CORREO_DESTINO="operaciones.ti@empresa.local"
fi

# Permitir sobreescribir el directorio origen por parámetro posicional ($1) para pruebas
if [[ $# -ge 1 ]]; then
    ORIGEN_DIR="$1"
fi

mkdir -p "$BACKUP_DIR" "$LOG_DIR" "$REPORT_DIR"

HISTORIAL_LOG="$LOG_DIR/historial_backups.log"
FECHA_TAG="$(date '+%Y%m%d_%H%M%S')"
FECHA_ISO="$(date '+%Y-%m-%d %H:%M:%S')"
ARCHIVO_BACKUP="$BACKUP_DIR/backup_empresa_${FECHA_TAG}.tar.gz"
ARCHIVO_SHA="${ARCHIVO_BACKUP}.sha256"

registrar_evento() {
    local archivo="$1"
    local tamano="$2"
    local hash_val="$3"
    local estado="$4"
    local detalle="$5"
    echo "${FECHA_ISO}|${archivo}\vert{}${tamano}|${hash_val}\vert{}${estado}|${detalle}" >> "$HISTORIAL_LOG"
}

manejar_error() {
    local linea="$1"
    echo "[ERROR CRÍTICO] Fallo inesperado en línea $linea durante la copia de seguridad." >&2
    registrar_evento "$(basename "$ARCHIVO_BACKUP")" "0B" "N/A" "ERROR" "Fallo en linea $linea"
    exit 1
}

trap 'manejar_error $LINENO' ERR

echo "======================================================================"
echo "  MÓDULO 1: MOTOR DE COPIA DE SEGURIDAD DIARIA (GUSTAVO GONZALES)     "
echo "======================================================================"

# 1. Crear datos semilla solo si se usa la ruta por defecto y aún no existe
if [[ "$ORIGEN_DIR" == "$BASE_DIR/datos_criticos" && ! -d "$ORIGEN_DIR" ]]; then
    echo "[INFO] Inicializando directorios críticos de prueba en: $ORIGEN_DIR"
    mkdir -p "$ORIGEN_DIR/finanzas" "$ORIGEN_DIR/rrhh" "$ORIGEN_DIR/operaciones"
    echo "Libro contable cierre mensual - $(date)" > "$ORIGEN_DIR/finanzas/balance_general.csv"
    echo "Planilla personal TI - IDAT 2026" > "$ORIGEN_DIR/rrhh/nomina_personal.txt"
    echo "Configuracion servicios criticos srv-evaluacion" > "$ORIGEN_DIR/operaciones/servicios_prod.cfg"
fi

# 2. Validación de existencia y permisos de lectura del directorio origen
if [[ ! -d "$ORIGEN_DIR" ]]; then
    echo "[ERROR DE VALIDACIÓN] El directorio origen '$ORIGEN_DIR' no existe." >&2
    registrar_evento "N/A" "0B" "N/A" "ERROR" "Directorio origen inexistente: $ORIGEN_DIR"
    exit 2
fi

if [[ ! -r "$ORIGEN_DIR" ]]; then
    echo "[ERROR DE VALIDACIÓN] Sin permisos de lectura sobre '$ORIGEN_DIR'." >&2
    registrar_evento "N/A" "0B" "N/A" "ERROR" "Sin permisos de lectura en: $ORIGEN_DIR"
    exit 3
fi

# 3. Validación preventiva de espacio en disco (mejora del Módulo 1 del Parcial)
USO_DISCO="$(df -P "$BACKUP_DIR" | awk 'NR==2 {gsub(/%/, "", $5); print $5}')"
echo "[1/4] Verificando espacio en disco en destino ($BACKUP_DIR)..."
echo "      -> Ocupación actual: ${USO_DISCO}% (Umbral máximo permitido: ${UMBRAL_DISCO_MAX}%)"

if [[ "$USO_DISCO" -ge "$UMBRAL_DISCO_MAX" ]]; then
    echo "[ERROR DE CAPACIDAD] Uso de disco (${USO_DISCO}%) supera el límite (${UMBRAL_DISCO_MAX}%)." >&2
    registrar_evento "N/A" "0B" "N/A" "ERROR" "Espacio en disco insuficiente (${USO_DISCO}%)"
    exit 4
fi

# 4. Compresión de directorios clave con tar + gzip
echo "[2/4] Comprimiendo directorios clave desde '$ORIGEN_DIR'..."
tar -czf "$ARCHIVO_BACKUP" -C "$(dirname "$ORIGEN_DIR")" "$(basename "$ORIGEN_DIR")"

# 5. Generación y verificación de firma criptográfica SHA-256
echo "[3/4] Generando y validando integridad criptográfica SHA-256..."
sha256sum "$ARCHIVO_BACKUP" > "$ARCHIVO_SHA"
sha256sum -c "$ARCHIVO_SHA" >/dev/null

HASH_CORTO="$(awk '{print substr($1,1,16)}' "$ARCHIVO_SHA")"
TAMANO_HUMANO="$(du -h "$ARCHIVO_BACKUP" | awk '{print $1}')"

# 6. Registro en bitácora estructurada
echo "[4/4] Registrando respaldo exitoso en bitácora..."
registrar_evento "$(basename "$ARCHIVO_BACKUP")" "$TAMANO_HUMANO" "$HASH_CORTO" "EXITOSO" "Integridad SHA-256 verificada"

echo "----------------------------------------------------------------------"
echo " [OK] RESPALDO COMPLETADO EXITOSAMENTE"
echo "  -> Archivo generado : $ARCHIVO_BACKUP"
echo "  -> Tamaño           : $TAMANO_HUMANO"
echo "  -> Firma SHA-256    : ${HASH_CORTO}... (verificada)"
echo "  -> Registro log     : $HISTORIAL_LOG"
echo "======================================================================"
exit 0
