#!/bin/bash
# ==============================================================================
# Proyecto EFD : Sistema Automatizado de Copias de Seguridad Diarias con Reporte
# Curso        : 5C003-ACSV - Shell Scripting (Ciclo V - IDAT)
# Docente      : Prof. Rommel Andrés Gonzales Guevara
# Autor Módulo : Edder Manuel Zavala Amézquita (Rama: feature/edder-orquestador-cron)
# Archivo      : 04_orquestador_cron.sh
# Descripción  : Gestiona la configuración centralizada (config/backup.conf),
#                orquesta la ejecución secuencial de los módulos 01 -> 03 -> 02
#                y administra su programación diaria en Crontab.
# Uso          : ./04_orquestador_cron.sh [--auto]
# ==============================================================================

set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF_DIR="$BASE_DIR/config"
CONF_FILE="$CONF_DIR/backup.conf"
LOG_DIR="$BASE_DIR/logs"

mkdir -p "$CONF_DIR" "$LOG_DIR"

# 1. Crear archivo de configuración centralizada si no existe
inicializar_config() {
    if [[ ! -f "$CONF_FILE" ]]; then
        cat <<EOF > "$CONF_FILE"
# Configuración Centralizada - Sistema de Copias de Seguridad Diarias (IDAT EFD)
ORIGEN_DIR="$BASE_DIR/datos_criticos"
BACKUP_DIR="$BASE_DIR/backups"
LOG_DIR="$BASE_DIR/logs"
REPORT_DIR="$BASE_DIR/reportes"
UMBRAL_DISCO_MAX=85
DIAS_RETENCION=7
CORREO_DESTINO="operaciones.ti@empresa.local"
EOF
        echo "[INFO] Archivo de configuración inicializado en: $CONF_FILE"
    fi
    # shellcheck disable=SC1090
    source "$CONF_FILE"
}

ejecutar_flujo_completo() {
    local modo_extra="${1:-}"
    echo "======================================================================"
    echo "  ORQUESTADOR MAESTRO DE BACKUPS DIARIOS (EDDER ZAVALA)               "
    echo "======================================================================"

    for s in 01_backup_diario.sh 02_reporte_notificacion.sh 03_rotacion_permisos.sh; do
        if [[ ! -x "$BASE_DIR/$s" ]]; then
            chmod +x "$BASE_DIR/$s" 2>/dev/null || {
                echo "[ERROR] Falta el script requerido: $BASE_DIR/$s" >&2
                exit 2
            }
        fi
    done

    echo ">>> FASE 1/3: Ejecutando respaldo comprimido e integridad SHA-256..."
    bash "$BASE_DIR/01_backup_diario.sh"

    echo ">>> FASE 2/3: Ejecutando rotación de retención y endurecimiento de permisos..."
    if [[ "$modo_extra" == "--demo" ]]; then
        bash "$BASE_DIR/03_rotacion_permisos.sh" "$DIAS_RETENCION" --demo
    else
        bash "$BASE_DIR/03_rotacion_permisos.sh" "$DIAS_RETENCION"
    fi

    echo ">>> FASE 3/3: Generando y despachando reporte diario (AWK + SED)..."
    bash "$BASE_DIR/02_reporte_notificacion.sh"

    echo "[OK] FLUJO COMPLETO DE BACKUP, ROTACIÓN Y REPORTE FINALIZADO CON ÉXITO."
}

instalar_cron_diario() {
    local minuto="${1:-0}"
    local hora="${2:-2}"

    if [[ ! "$minuto" =~ ^([0-9]|[1-5][0-9])$ ]] || [[ ! "$hora" =~ ^([0-9]|1[0-9]|2[0-3])$ ]]; then
        echo "[ERROR DE VALIDACIÓN] Hora ($hora) o minuto ($minuto) fuera de rango." >&2
        return 2
    fi

    local tarea="$minuto $hora * * * $BASE_DIR/04_orquestador_cron.sh --auto >> $LOG_DIR/cron_orquestador.log 2>&1"
    local comentario="# [IDAT-EFD] Backup diario automatizado + rotacion + reporte"

    if command -v crontab >/dev/null 2>&1; then
        (crontab -l 2>/dev/null | grep -vF "04_orquestador_cron.sh" | grep -vF "[IDAT-EFD]"; echo "$comentario"; echo "$tarea") | crontab -
        echo "[OK] Tarea instalada en Crontab: $tarea"
    else
        echo "[AVISO] Comando 'crontab' no disponible. Regla generada: $tarea"
    fi
}

inicializar_config

# Modo desatendido (--auto) para ejecución directa desde Cron
if [[ "${1:-}" == "--auto" ]]; then
    ejecutar_flujo_completo
    exit 0
fi

# Menú interactivo para administración y demostración en vivo
while true; do
    echo ""
    echo "======================================================================"
    echo "     ORQUESTADOR Y AUTOMATIZACIÓN CRON (MÓDULO 4 - EDDER ZAVALA)      "
    echo "======================================================================"
    echo " 1) Ejecutar flujo completo ahora (Backup + Rotación + Reporte)"
    echo " 2) Ejecutar flujo completo en modo DEMO (simula purga de >7 días)"
    echo " 3) Programar ejecución diaria en Crontab (asistente hora/minuto)"
    echo " 4) Ver tareas programadas activas (crontab -l)"
    echo " 5) Ver configuración centralizada (config/backup.conf)"
    echo " 6) Salir"
    read -rp "Seleccione una opción [1-6]: " op

    case "$op" in
        1) ejecutar_flujo_completo ;;
        2) ejecutar_flujo_completo --demo ;;
        3)
            read -rp "Ingrese la HORA diaria (0-23) [ej. 2]: " h_in
            read -rp "Ingrese el MINUTO (0-59) [ej. 0]: " m_in
            instalar_cron_diario "${m_in:-0}" "${h_in:-2}"
            ;;
        4)
            echo "--- Tareas activas en Crontab ---"
            crontab -l 2>/dev/null || echo "(Sin tareas programadas actualmente)"
            ;;
        5)
            echo "--- Contenido de $CONF_FILE ---"
            cat "$CONF_FILE"
            ;;
        6) echo "Saliendo del orquestador..."; exit 0 ;;
        *) echo "[ERROR] Opción inválida. Ingrese un número del 1 al 6." ;;
    esac
done
