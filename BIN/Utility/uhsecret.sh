#!/usr/bin/env bash
#
# uhsecret.sh - Create or update uHistorian secret files.
#
# Layout : /etc/uhistorian/<category>/<username>   (category: sql, web, sys, mqtt)
# Usage  : sudo ./uhsecret.sh                        interactive
#          sudo ./uhsecret.sh <category> <username>  create or update one secret
#          sudo ./uhsecret.sh list                   list existing secrets (names only)
#
# The password is never accepted as a command line argument (it would be visible
# in the shell history and in "ps").

set -euo pipefail
umask 077

BASE_DIR="${UH_SECRET_DIR:-/etc/uhistorian}"
OWNER="${UH_SECRET_OWNER:-root}"
GROUP="${UH_SECRET_GROUP:-uhistorian}"   # group allowed to read the secrets
CATEGORIES=(sql web sys mqtt)

TMP_FILE=""
trap '[[ -n "$TMP_FILE" ]] && rm -f -- "$TMP_FILE"' EXIT

die() { echo "Error: $*" >&2; exit 1; }

valid_category() {
    local c
    for c in "${CATEGORIES[@]}"; do
        [[ "$1" == "$c" ]] && return 0
    done
    return 1
}

# Letters, digits, "_", "-", "." and "@"; no "/" and no leading "." or "-"
valid_username() {
    [[ "$1" =~ ^[A-Za-z0-9_][A-Za-z0-9_.@-]*$ ]]
}

# Create the directory tree and (re)apply ownership and permissions
prepare_dirs() {
    local c
    getent group "$GROUP" >/dev/null || groupadd --system "$GROUP"
    install -d -o "$OWNER" -g "$GROUP" -m 0750 "$BASE_DIR"
    for c in "${CATEGORIES[@]}"; do
        install -d -o "$OWNER" -g "$GROUP" -m 0750 "$BASE_DIR/$c"
    done
}

list_secrets() {
    local c f found
    for c in "${CATEGORIES[@]}"; do
        echo "$c:"
        found=0
        for f in "$BASE_DIR/$c"/*; do
            [[ -f "$f" ]] || continue
            echo "  ${f##*/}"
            found=1
        done
        [[ $found -eq 1 ]] || echo "  (none)"
    done
}

# Result is returned in the global variable SECRET
read_secret() {
    local first second
    while true; do
        IFS= read -rsp "Password: " first || die "input aborted"
        echo
        [[ -n "$first" ]] || { echo "Password cannot be empty."; continue; }
        IFS= read -rsp "Confirm : " second || die "input aborted"
        echo
        [[ "$first" == "$second" ]] && break
        echo "Passwords do not match, try again."
    done
    SECRET="$first"
}

write_secret() {
    local category="$1" user="$2"
    local dir="$BASE_DIR/$category"
    local file="$dir/$user"
    local answer action="created"

    [[ ! -L "$file" ]] || die "$file is a symbolic link, refusing to write"
    [[ ! -d "$file" ]] || die "$file is a directory"

    if [[ -e "$file" ]]; then
        read -rp "$file already exists. Replace it? [y/N] " answer || die "input aborted"
        [[ "$answer" =~ ^[YyOo]$ ]] || { echo "Unchanged."; return 0; }
        action="updated"
    fi

    read_secret

    # Write to a temporary file in the same directory, then rename (atomic)
    TMP_FILE="$(mktemp "$dir/.tmp.XXXXXX")"
    printf '%s' "$SECRET" > "$TMP_FILE"      # no trailing newline
    chown "$OWNER:$GROUP" "$TMP_FILE"
    chmod 0640 "$TMP_FILE"
    mv -f -- "$TMP_FILE" "$file"
    TMP_FILE=""
    unset SECRET

    echo "Secret $action: $file"
}

main() {
    local category="" user=""

    [[ $EUID -eq 0 ]] || die "this script must be run as root (use sudo)"
    prepare_dirs

    case $# in
        0)
            PS3="Category number: "
            select category in "${CATEGORIES[@]}"; do
                [[ -n "$category" ]] && break
                echo "Invalid choice."
            done
            [[ -n "$category" ]] || die "no category selected"
            echo "Existing users in '$category':"
            ls -1 "$BASE_DIR/$category"
            read -rp "Username: " user || die "input aborted"
            ;;
        1)
            [[ "$1" == "list" ]] || die "usage: $0 [list | <category> <username>]"
            list_secrets
            return 0
            ;;
        2)
            category="$1"
            user="$2"
            ;;
        *)
            die "usage: $0 [list | <category> <username>]"
            ;;
    esac

    valid_category "$category" || die "invalid category '$category' (${CATEGORIES[*]})"
    valid_username "$user" || die "invalid username '$user'"
    write_secret "$category" "$user"
}

main "$@"
