#!/bin/bash

# Unit directories, highest priority first (same precedence as systemd)
SERVICE_DIRS=("/etc/systemd/system" "/lib/systemd/system")

# Build service list
SERVICES=()
DESCRIPTIONS=()
declare -A SEEN
for SERVICE_DIR in "${SERVICE_DIRS[@]}"; do
    for SERVICE_FILE in "$SERVICE_DIR"/uh*.service; do
        [ -f "$SERVICE_FILE" ] || continue
        NAME="$(basename "$SERVICE_FILE")"
        [ -z "${SEEN[$NAME]}" ] || continue
        SEEN[$NAME]=1
        SERVICES+=("$NAME")
        DESCRIPTIONS+=("$(grep -m 1 "^Description=" "$SERVICE_FILE" | cut -d'=' -f2-)")
    done
done

if [ ${#SERVICES[@]} -eq 0 ]; then
    echo "No uHistorian services found in: ${SERVICE_DIRS[*]}"
    exit 1
fi

SERVICES+=("apache2.service")
DESCRIPTIONS+=("Apache2 Web Server")

# Display service menu
echo ""
echo "========================================"
echo "  uHistorian Services"
echo "========================================"
echo ""
for i in "${!SERVICES[@]}"; do
    # failed: stopped on an error (e.g. exit code 78, configuration error: no restart)
    # restarting: systemd restarts it after a failure (Restart=on-failure), maybe in a loop
    case "$(systemctl is-active "${SERVICES[$i]}")" in
        active)     FLAG="[running]" ;;
        failed)     FLAG="[failed]" ;;
        activating) FLAG="[restarting]" ;;
        *)          FLAG="[stopped]" ;;
    esac
    printf "  [%2d]  %-35s %-12s %s\n" "$((i+1))" "${SERVICES[$i]}" "$FLAG" "${DESCRIPTIONS[$i]}"
done
echo ""
echo "========================================"
read -p "  Your choice : " CHOICE
echo ""

if ! [[ "$CHOICE" =~ ^[0-9]+$ ]] || [ "$CHOICE" -lt 1 ] || [ "$CHOICE" -gt "${#SERVICES[@]}" ]; then
    echo "Invalid choice : $CHOICE"
    exit 1
fi

IDX=$((CHOICE - 1))
SERVICE_NAME="${SERVICES[$IDX]}"
SERVICE_DESC="${DESCRIPTIONS[$IDX]}"

# Display log mode menu
echo "========================================"
echo "  $SERVICE_NAME"
echo "  $SERVICE_DESC"
echo "========================================"
echo ""
echo "  [1]  Follow live logs       (Ctrl+C to exit)"
echo "  [2]  Last 50 lines"
echo "  [3]  Last 200 lines"
echo "  [4]  Since last boot"
echo ""
echo "========================================"
read -p "  Your choice : " MODE
echo ""

case "$MODE" in
    1) sudo journalctl -u "$SERVICE_NAME" -f ;;
    2) sudo journalctl -u "$SERVICE_NAME" -n 50 --no-pager ;;
    3) sudo journalctl -u "$SERVICE_NAME" -n 200 --no-pager ;;
    4) sudo journalctl -u "$SERVICE_NAME" -b --no-pager ;;
    *)
        echo "Invalid choice : $MODE"
        exit 1
        ;;
esac

echo ""
read -s -n 1 -p "Press any key to continue . . ."
echo ""
