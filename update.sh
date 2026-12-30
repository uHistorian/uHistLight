#!/usr/bin/env bash
# uHistorian update: starts ETC/Install/update.sh (see INSTALL.md).
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/ETC/Install/update.sh" "$@"
