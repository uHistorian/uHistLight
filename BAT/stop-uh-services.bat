#!/bin/bash

# Unit directories, highest priority first (same precedence as systemd)
SERVICE_DIRS=("/etc/systemd/system" "/lib/systemd/system")

# A service can be stopped when it runs, or when systemd is (re)starting it:
# "activating" also covers the wait between two restarts (Restart=on-failure), the state
# of a service that fails in a loop — the one that most needs stopping
can_stop() {
    case "$(systemctl is-active "$1")" in
        active|activating|reloading|deactivating) return 0 ;;
        *) return 1 ;;
    esac
}

# Build list of the services that can be stopped
SERVICES=()
DESCRIPTIONS=()
declare -A SEEN
for SERVICE_DIR in "${SERVICE_DIRS[@]}"; do
    for SERVICE_FILE in "$SERVICE_DIR"/uh*.service; do
        [ -f "$SERVICE_FILE" ] || continue
        NAME="$(basename "$SERVICE_FILE")"
        [ -z "${SEEN[$NAME]}" ] || continue
        SEEN[$NAME]=1
        can_stop "$NAME" || continue
        SERVICES+=("$NAME")
        DESCRIPTIONS+=("$(grep -m 1 "^Description=" "$SERVICE_FILE" | cut -d'=' -f2-)")
    done
done

if can_stop apache2.service; then
    SERVICES+=("apache2.service")
    DESCRIPTIONS+=("Apache2 Web Server")
fi

if [ ${#SERVICES[@]} -eq 0 ]; then
    echo "No uHistorian services are currently running."
    exit 0
fi

SUCCESS=0
FAILED=0

stop_service() {
    local NAME="$1"
    local DESC="$2"
    echo "----------------------------------------"
    echo "  Service     : $NAME"
    echo "  Description : $DESC"
    echo ""
    sudo systemctl stop "$NAME"
    STATUS=$(systemctl is-active "$NAME")
    if [ "$STATUS" = "inactive" ]; then
        echo "  Status      : OK (stopped)"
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
    echo "Stopping all services..."
    echo ""
    for i in "${!SERVICES[@]}"; do
        stop_service "${SERVICES[$i]}" "${DESCRIPTIONS[$i]}"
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
    STATE=$(systemctl is-active "${SERVICES[$i]}")
    [ "$STATE" = "active" ] && STATE="running"
    [ "$STATE" = "activating" ] && STATE="restarting"
    printf "  [%2d]  %-35s %-12s %s\n" "$((i+1))" "${SERVICES[$i]}" "[$STATE]" "${DESCRIPTIONS[$i]}"
done
echo ""
echo "  [ 0]  Stop ALL services"
echo ""
echo "========================================"
read -p "  Your choice : " CHOICE
echo ""

if [ "$CHOICE" = "0" ]; then
    echo "Stopping all services..."
    echo ""
    for i in "${!SERVICES[@]}"; do
        stop_service "${SERVICES[$i]}" "${DESCRIPTIONS[$i]}"
    done
elif [[ "$CHOICE" =~ ^[0-9]+$ ]] && [ "$CHOICE" -ge 1 ] && [ "$CHOICE" -le "${#SERVICES[@]}" ]; then
    IDX=$((CHOICE - 1))
    stop_service "${SERVICES[$IDX]}" "${DESCRIPTIONS[$IDX]}"
else
    echo "Invalid choice : $CHOICE"
    exit 1
fi

print_summary
