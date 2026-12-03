# Sistema Automatizado de Copias de Seguridad Diarias con Envío de Reporte (EFD)

**Institución:** IDAT — Ciclo V  
**Unidad Didáctica:** 5C003-ACSV — Shell Scripting  
**Docente:** Prof. Rommel Andrés Gonzales Guevara  
**Servidor de Pruebas:** `Ubuntu_Live_Server` (`srv-evaluacion`, Ubuntu 26.04 LTS)  

## Integrantes y Acreditación Modular en GitHub

| Integrante | Rama Git (`branch`) | Script / Componente Asignado | Responsabilidad Principal |
| :--- | :--- | :--- | :--- |
| **Gustavo Adolfo Gonzales Guzmán** | `feature/gustavo-backup-core` | `01_backup_diario.sh` | Compresión `.tar.gz`, validación de espacio libre (`df -P`), integridad criptográfica `sha256sum` y control de errores (`set -euo pipefail`, `trap`). |
| **Emelyn Roxana Palacios Mamani** | `feature/emelyn-reporte-envio` | `02_reporte_notificacion.sh` | Análisis de logs con `awk` y `sed`, generación del reporte diario consolidado y despacho de notificación por correo (`mail` + respaldo `.eml`). |
| **Edrian Eter Tapullima Sinarahua** | `feature/edrian-rotacion-permisos` | `03_rotacion_permisos.sh` | Política de retención automática (`find -mtime +7 -delete`), endurecimiento de permisos (`chmod 750`/`640`, `chown`) y auditoría con `stat -c`. |
| **Edder Manuel Zavala Amézquita** | `feature/edder-orquestador-cron` | `04_orquestador_cron.sh`, `config/backup.conf`, `README.md` | Configuración centralizada, orquestación encadenada (`01` → `03` → `02`), programación diaria en `crontab` e integración de Pull Requests (`v1.0`). |

## Mejoras Implementadas Respecto a la Evaluación Parcial (Paso 1)

1. **Modo estricto en Bash (`set -euo pipefail` + `trap`):** Detección inmediata de fallos en tuberías y variables no definidas, con registro automático en bitácora.
2. **Integridad criptográfica (`sha256sum`):** Evolución de copias simples `.bak` a archivos empaquetados `.tar.gz` con firma verificada `sha256sum -c`.
3. **Configuración desacoplada (`config/backup.conf`):** Eliminación de rutas y umbrales fijos en el código fuente; todos los módulos comparten un único archivo de parámetros.
4. **Control de versiones profesional en Git:** Flujo colaborativo basado en ramas `feature/*`, Pull Requests revisados y etiqueta de lanzamiento `v1.0`.

## Estructura del Repositorio

```text
.
├── config/
│   └── backup.conf                 # Parámetros centralizados (rutas, umbrales, retención, correo)
├── 01_backup_diario.sh             # Módulo 1: Compresión .tar.gz + SHA-256 (Gustavo)
├── 02_reporte_notificacion.sh      # Módulo 2: Reporte AWK/SED + Notificación (Emelyn)
├── 03_rotacion_permisos.sh         # Módulo 3: Retención >7d + chmod/chown (Edrian)
├── 04_orquestador_cron.sh          # Módulo 4: Orquestador + Crontab (Edder)
└── README.md                       # Documentación oficial del proyecto
```

## Ejecución Rápida en Ubuntu Live Server

```bash
chmod +x *.sh
./04_orquestador_cron.sh
```
