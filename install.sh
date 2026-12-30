#!/usr/bin/env bash
# uHistorian installer: starts ETC/Install/install.sh (see INSTALL.md).
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/ETC/Install/install.sh" "$@"
