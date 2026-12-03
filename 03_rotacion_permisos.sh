#!/bin/bash
# ==============================================================================
# Proyecto EFD : Sistema Automatizado de Copias de Seguridad Diarias con Reporte
# Curso        : 5C003-ACSV - Shell Scripting (Ciclo V - IDAT)
# Docente      : Prof. Rommel Andrés Gonzales Guevara
# Autor Módulo : Edrian Eter Tapullima Sinarahua (Rama: feature/edrian-rotacion-permisos)
# Archivo      : 03_rotacion_permisos.sh
# Descripción  : Aplica la política de retención eliminando backups antiguos
#                (>N días con find -mtime), endurece permisos bajo mínimo
#                privilegio (chmod 750/640, chown) y genera log de auditoría.
# Uso          : ./03_rotacion_permisos.sh [dias_retencion] [--demo]
# ==============================================================================

set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF_FILE="$BASE_DIR/config/backup.conf"

if [[ -f "$CONF_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$CONF_FILE"
else
    BACKUP_DIR="$BASE_DIR/backups"
    LOG_DIR="$BASE_DIR/logs"
    DIAS_RETENCION=7
fi

MODO_DEMO="false"
for arg in "$@"; do
    if [[ "$arg" == "--demo" ]]; then
        MODO_DEMO="true"
    elif [[ "$arg" =~ ^[0-9]+$ ]]; then
        DIAS_RETENCION="$arg"
    else
        echo "[ERROR DE VALIDACIÓN] Parámetro inválido: '$arg'. Use un entero positivo o --demo." >&2
        exit 2
    fi
done

mkdir -p "$BACKUP_DIR" "$LOG_DIR"
AUDITORIA_LOG="$LOG_DIR/auditoria_seguridad.log"
FECHA_ISO="$(date '+%Y-%m-%d %H:%M:%S')"

echo "======================================================================"
echo "  MÓDULO 3: ROTACIÓN Y SEGURIDAD DE BACKUPS (EDRIAN TAPULLIMA)        "
echo "======================================================================"

# 1. En modo --demo crear 2 backups simulados antiguos (10 y 15 días) para evidenciar la purga en vivo
if [[ "$MODO_DEMO" == "true" ]]; then
    echo "[DEMO] Generando 2 backups simulados antiguos (10 y 15 días) para prueba de retención..."
    touch -d "10 days ago" "$BACKUP_DIR/backup_antiguo_10d.tar.gz"
    touch -d "15 days ago" "$BACKUP_DIR/backup_antiguo_15d.tar.gz"
fi

# 2. Política de retención: detectar y eliminar backups con antigüedad > DIAS_RETENCION
echo "[1/3] Aplicando política de retención (eliminar backups > $DIAS_RETENCION días)..."
ELIMINADOS=0
while IFS= read -r archivo_viejo; do
    [[ -z "$archivo_viejo" ]] && continue
    echo "      -> Eliminando archivo vencido: $(basename "$archivo_viejo")"
    rm -f "$archivo_viejo" "${archivo_viejo}.sha256"
    echo "[$FECHA_ISO] RETENCION | Eliminado por antiguedad (>${DIAS_RETENCION}d): $(basename "$archivo_viejo")" >> "$AUDITORIA_LOG"
    ELIMINADOS=$((ELIMINADOS + 1))
done < <(find "$BACKUP_DIR" -maxdepth 1 -type f -name "*.tar.gz" -mtime +"$DIAS_RETENCION")

echo "      -> Total de respaldos vencidos eliminados: $ELIMINADOS"

# 3. Endurecimiento de permisos bajo el principio de mínimo privilegio
echo "[2/3] Endureciendo permisos (chmod 750 en carpeta, chmod 640 en respaldos)..."
chmod 750 "$BACKUP_DIR"
chown "${USER:-$(whoami)}:${USER:-$(whoami)}" "$BACKUP_DIR" 2>/dev/null || true

COUNT_ENDURECIDOS=0
shopt -s nullglob
for f in "$BACKUP_DIR"/*.tar.gz "$BACKUP_DIR"/*.sha256; do
    chmod 640 "$f"
    chown "${USER:-$(whoami)}:${USER:-$(whoami)}" "$f" 2>/dev/null || true
    COUNT_ENDURECIDOS=$((COUNT_ENDURECIDOS + 1))
done
shopt -u nullglob

# 4. Auditoría de verificación con stat -c
echo "[3/3] Verificando permisos y propietarios vigentes (stat -c):"
{
    echo "[$FECHA_ISO] AUDITORIA | Carpeta: $(stat -c '%n | Permisos: %a (%A) | Propietario: %U:%G' "$BACKUP_DIR")"
    shopt -s nullglob
    for f in "$BACKUP_DIR"/*.tar.gz; do
        echo "[$FECHA_ISO] AUDITORIA | Archivo: $(stat -c '%n | Permisos: %a (%A) | Propietario: %U:%G' "$f")"
    done
    shopt -u nullglob
} | tee -a "$AUDITORIA_LOG"

echo "----------------------------------------------------------------------"
echo " [OK] ROTACIÓN Y ENDURECIMIENTO COMPLETADOS"
echo "  -> Respaldos eliminados (>${DIAS_RETENCION}d): $ELIMINADOS"
echo "  -> Archivos protegidos (640)   : $COUNT_ENDURECIDOS"
echo "  -> Log de auditoría            : $AUDITORIA_LOG"
echo "======================================================================"
exit 0
