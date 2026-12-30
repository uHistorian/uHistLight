#!/usr/bin/env bash
#
# build-release.sh - Build the archive that the users download.
#
# Takes the last COMMIT of this repository (never the uncommitted files), leaves out
# the development files, writes VERSION, runs the checks, then creates:
#     uhistorian-<version>.tar.gz   and   SHA256SUMS
#
# It publishes nothing: the last lines printed show how to do it.
#
# Modified by     Date         Comments
# M. Daigle       26DEC2026    First version.
# M. Daigle       29DEC2026    Check the files of the update.
# M. Daigle       29DEC2026    Leave the documentation site out of the archive.
#
# Usage:
#   ./build-release.sh VERSION [options]        example: ./build-release.sh 1.0
#   ./build-release.sh --check                  only run the checks, create nothing
#
# Options:
#   --out FOLDER      Where to write the files (default: ~/uhistorian-releases/VERSION)
#   --test            Test build: a missing LICENSE is only a warning.
#                     Secrets still stop the build.
#   -h, --help        This help

set -euo pipefail

# Not useful to an end user (paths from the root of the repository).
EXCLUDE=(CLAUDE.md .gitignore .gitattributes .github .claude .vscode pyrightconfig.json
         ETC/Autostart ETC/Install/release docs mkdocs.yml)

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION=""; OUT=""; TEST=0; CHECK=0; ERRORS=0

die()  { echo "ERROR: $*" >&2; exit 1; }
ok()   { printf '  [ OK ] %s\n' "$*"; }
warn() { printf '  [WARN] %s\n' "$*"; }
fail() { printf '  [FAIL] %s\n' "$*"; ERRORS=$((ERRORS + 1)); }

while [[ $# -gt 0 ]]; do
    case "$1" in
        --out)     OUT="${2:?missing value}"; shift 2 ;;
        --test)    TEST=1; shift ;;
        --check)   CHECK=1; shift ;;
        -h|--help) sed -n '2,/^set -e/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*)        die "Unknown option: $1 (use --help)" ;;
        *)         [[ -z "${VERSION}" ]] || die "Only one version can be given."; VERSION="$1"; shift ;;
    esac
done

if (( CHECK )); then VERSION="${VERSION:-0.0}"; TEST=1
else [[ -n "${VERSION}" ]] || die "Give the version, for example: ./build-release.sh 1.0"; fi
[[ "${VERSION}" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?(-[a-z0-9.]+)?$ ]] || die "Invalid version: ${VERSION} (examples: 1.0, 1.0.2, 1.1-beta1)"

REPO="$(git -C "${HERE}" rev-parse --show-toplevel)" || die "This script must be in the Git repository."
COMMIT="$(git -C "${REPO}" rev-parse --short HEAD)"
NAME="uhistorian-${VERSION}"
OUT="${OUT:-${HOME}/uhistorian-releases/${VERSION}}"

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT
TREE="${WORK}/${NAME}"

echo "uHistorian ${VERSION}, from commit ${COMMIT}"
echo

git -C "${REPO}" archive --format=tar --prefix="${NAME}/" HEAD | tar -xf - -C "${WORK}"
for path in "${EXCLUDE[@]}"; do rm -rf "${TREE:?}/${path}"; done
echo "${VERSION}" > "${TREE}/VERSION"

# --- checks ----------------------------------------------------------------------
if [[ -n "$(git -C "${REPO}" status --porcelain)" ]]; then
    warn "Some files are not committed: they are NOT in the release (see: git status)"
else ok "Everything is committed"; fi

missing=""
for f in install.sh update.sh INSTALL.md ETC/Install/update.sh ETC/Install/uh-update ETC/Install/lib/dbupdate.sh ETC/Install/lib/dbupdate_pg.sh ETC/Install/lib/update.sh ETC/Install/uhist-db-deploy-pg/update.sh ETC/Install/install.sh ETC/Install/01-check.sh ETC/Install/06-validate.sh \
         ETC/Install/install-sqlserver-2025.sh ETC/Install/lib/common.sh ETC/Install/lib/mssql.sh ETC/Install/lib/progress.sh \
         ETC/Install/uhist-db-deploy/deploy.sh ETC/Install/uhist-db-deploy/sql/03_schema.sql \
         ETC/Install/uhist-db-deploy/sql/07_base_data.sql ETC/Install/uhist-deploy/deploy_uhist.sh \
         ETC/Install/uhist-web-deploy/deploy_uhistorian_web.sh ETC/Install/uhist-web-deploy/deploy_rest.sh \
         BIN/Lib/UHistLib.py WEB/FLASK/REST/REST.py; do
    [[ -s "${TREE}/${f}" ]] || missing+=" ${f}"
done
if [[ -z "${missing}" ]]; then ok "The files needed by the installer are present"; else fail "Missing:${missing}"; fi

if [[ -s "${TREE}/LICENSE" ]]; then ok "LICENSE is present"
elif (( TEST )); then warn "No LICENSE file (required for a real release)"
else fail "No LICENSE file at the root of the repository"; fi

bad=""; noexec=""; crlf=""
while IFS= read -r -d '' f; do
    r="${f#"${TREE}"/}"
    bash -n "${f}" 2>/dev/null || bad+=" ${r}"
    [[ -x "${f}" || "${r}" == */lib/* ]] || noexec+=" ${r}"
    ! grep -q $'\r' "${f}" || crlf+=" ${r}"
done < <(find "${TREE}/install.sh" "${TREE}/update.sh" "${TREE}/ETC/Install" -type f \( -name '*.sh' -o -name uh-update \) -print0 2>/dev/null)
if [[ -z "${bad}" ]]; then ok "Installation scripts: syntax"; else fail "Syntax error in:${bad}"; fi
if [[ -z "${crlf}" ]]; then ok "Installation scripts: line endings"; else fail "Windows line endings in:${crlf}"; fi
if [[ -z "${noexec}" ]]; then ok "Installation scripts: executable"
else fail "Not executable:${noexec}   (fix: git update-index --chmod=+x FILE, then commit)"; fi

if result="$(python3 "${HERE}/scan_secrets.py" "${TREE}" --allow "${HERE}/scan-allow.txt")"; then ok "No secret found"
else
    fail "Possible secrets (the values are not shown):"
    printf '%s\n' "${result}" | sed 's/^/       /'
    echo "         Open each line. A real secret: remove it, change it where it is used, commit."
    echo "         Not a secret: add its identifier to ETC/Install/release/scan-allow.txt, with the reason, and commit."
fi

echo
(( ERRORS == 0 )) || { echo "${ERRORS} problem(s): nothing was created."; exit 1; }
if (( CHECK )); then echo "The checks are good. Nothing was created."; exit 0; fi

# --- archive ---------------------------------------------------------------------
mkdir -p "${OUT}"
[[ ! -e "${OUT}/${NAME}.tar.gz" ]] || die "${OUT}/${NAME}.tar.gz already exists. Delete it, or choose another version."
tar -C "${WORK}" --owner=0 --group=0 --numeric-owner --sort=name \
    --mtime="@$(git -C "${REPO}" log -1 --format=%ct)" -cf - "${NAME}" | gzip -n > "${OUT}/${NAME}.tar.gz"
( cd "${OUT}" && sha256sum "${NAME}.tar.gz" > SHA256SUMS )

cat <<END
Created in ${OUT}:
$(cd "${OUT}" && ls -lh "${NAME}.tar.gz" SHA256SUMS | awk '{print "  " $5 "  " $NF}')

1. Test it on a clean Ubuntu 24.04 (restore the checkpoint first).
2. On GitHub: Releases > Draft a new release, tag v${VERSION}, attach the two files, Publish.
END
