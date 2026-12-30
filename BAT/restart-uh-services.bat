#!/bin/bash

# Unit directories, highest priority first (same precedence as systemd)
SERVICE_DIRS=("/etc/systemd/system" "/lib/systemd/system")

# Build service list
SERVICES=()
DESCRIPTIONS=()
SERVICE_FILES=()
declare -A SEEN
for SERVICE_DIR in "${SERVICE_DIRS[@]}"; do
    for SERVICE_FILE in "$SERVICE_DIR"/uh*.service; do
        [ -f "$SERVICE_FILE" ] || continue
        NAME="$(basename "$SERVICE_FILE")"
        [ -z "${SEEN[$NAME]}" ] || continue
        SEEN[$NAME]=1
        SERVICES+=("$NAME")
        DESCRIPTIONS+=("$(grep -m 1 "^Description=" "$SERVICE_FILE" | cut -d'=' -f2-)")
        SERVICE_FILES+=("$SERVICE_FILE")
    done
done

if [ ${#SERVICES[@]} -eq 0 ]; then
    echo "No uHistorian services found in: ${SERVICE_DIRS[*]}"
    exit 1
fi

SERVICES+=("apache2.service")
DESCRIPTIONS+=("Apache2 Web Server")
SERVICE_FILES+=("/lib/systemd/system/apache2.service")

SUCCESS=0
FAILED=0

restart_service() {
    local NAME="$1"
    local DESC="$2"
    echo "----------------------------------------"
    echo "  Service     : $NAME"
    echo "  Description : $DESC"
    echo ""
    sudo systemctl restart "$NAME"
    STATUS=$(systemctl is-active "$NAME")
    if [ "$STATUS" = "active" ]; then
        echo "  Status      : OK (running)"
        SUCCESS=$((SUCCESS + 1))
    else
        echo "  Status      : ERROR ($STATUS)"
        FAILED=$((FAILED + 1))
    fi
    echo ""
}

print_summary() {
    echo "========================================"
    echo "  Success : $SUCCESS service(s)"
    echo "  Failed  : $FAILED service(s)"
    echo "  Total   : $((SUCCESS + FAILED)) service(s) processed"
    echo "========================================"
    echo ""
    read -s -n 1 -p "Press any key to continue . . ."
    echo ""
}

# Handle 'all' parameter — skip menu
if [ "$1" = "all" ]; then
    echo "Restarting all services..."
    echo ""
    for i in "${!SERVICES[@]}"; do
        restart_service "${SERVICES[$i]}" "${DESCRIPTIONS[$i]}"
    done
    print_summary
    exit 0
fi

# Display menu
echo ""
echo "========================================"
echo "  uHistorian Services"
echo "========================================"
echo ""
for i in "${!SERVICES[@]}"; do
    printf "  [%2d]  %-35s %s\n" "$((i+1))" "${SERVICES[$i]}" "${DESCRIPTIONS[$i]}"
done
echo ""
echo "  [ 0]  Restart ALL services (normal mode)"
echo ""
echo "========================================"
read -p "  Your choice : " CHOICE
echo ""

# Restart ALL — normal mode only
if [ "$CHOICE" = "0" ]; then
    echo "Restarting all services..."
    echo ""
    for i in "${!SERVICES[@]}"; do
        restart_service "${SERVICES[$i]}" "${DESCRIPTIONS[$i]}"
    done
    print_summary
    exit 0
fi

# Single service selected
if ! [[ "$CHOICE" =~ ^[0-9]+$ ]] || [ "$CHOICE" -lt 1 ] || [ "$CHOICE" -gt "${#SERVICES[@]}" ]; then
    echo "Invalid choice : $CHOICE"
    exit 1
fi

IDX=$((CHOICE - 1))
SERVICE_NAME="${SERVICES[$IDX]}"
SERVICE_DESC="${DESCRIPTIONS[$IDX]}"
SERVICE_FILE="${SERVICE_FILES[$IDX]}"

# Startup mode menu
echo "========================================"
echo "  $SERVICE_NAME"
echo "  $SERVICE_DESC"
echo "========================================"
echo ""
echo "  [1]  Normal  — restart as systemd service"
echo "  [2]  Verbose — run in foreground, live output (Ctrl+C to stop)"
echo "  [3]  Debug   — run in foreground with Python -v flag (Ctrl+C to stop)"
echo ""
echo "========================================"
read -p "  Your choice : " MODE
echo ""

case "$MODE" in
    1)
        restart_service "$SERVICE_NAME" "$SERVICE_DESC"
        print_summary
        ;;
    2|3)
        EXEC_START=$(grep -m 1 "^ExecStart=" "$SERVICE_FILE" | cut -d'=' -f2-)
        if [ -z "$EXEC_START" ]; then
            echo "ERROR: Could not read ExecStart from $SERVICE_FILE"
            exit 1
        fi

        # Run as the service does: same account (User=) and same directory
        # (WorkingDirectory=, a leading '-' only marks it optional). Without User=,
        # systemd runs the service as root.
        RUN_USER=$(grep -m 1 "^User=" "$SERVICE_FILE" | cut -d'=' -f2-)
        WORK_DIR=$(grep -m 1 "^WorkingDirectory=" "$SERVICE_FILE" | cut -d'=' -f2-)
        WORK_DIR="${WORK_DIR#-}"
        RUN_USER="${RUN_USER:-root}"
        WORK_DIR="${WORK_DIR:-/}"

        if [ "$MODE" = "3" ]; then
            # -v goes right after the interpreter (first word), whatever its path:
            # python3, or the venv's /opt/uhistorian/venv/<component>/bin/python
            read -r INTERPRETER ARGS <<< "$EXEC_START"
            if [[ "$(basename "$INTERPRETER")" == python* ]]; then
                EXEC_START="$INTERPRETER -v $ARGS"
                echo "  Mode        : Debug (Python -v)"
            else
                echo "  Mode        : Debug requested, but $INTERPRETER is not Python — running in verbose mode"
            fi
        else
            echo "  Mode        : Verbose (foreground)"
        fi

        if ! sudo test -d "$WORK_DIR"; then
            echo "ERROR: WorkingDirectory not found: $WORK_DIR"
            exit 1
        fi

        echo "Stopping service $SERVICE_NAME..."
        sudo systemctl stop "$SERVICE_NAME"
        echo ""

        echo "  User        : $RUN_USER"
        echo "  Directory   : $WORK_DIR"
        echo "  Command     : $EXEC_START"
        echo ""
        echo "--- Output ---"
        echo ""
        # Ctrl+C stops the program, not this script: the end message is still shown
        trap ':' INT
        (cd "$WORK_DIR" && eval "sudo -u \"\$RUN_USER\" $EXEC_START")
        trap - INT
        echo ""
        echo "--- Service stopped ---"
        echo ""
        echo "To restart as service, run:"
        echo "  sudo systemctl start $SERVICE_NAME"
        echo ""
        read -s -n 1 -p "Press any key to continue . . ."
        echo ""
        ;;
    *)
        echo "Invalid choice : $MODE"
        exit 1
        ;;
esac
