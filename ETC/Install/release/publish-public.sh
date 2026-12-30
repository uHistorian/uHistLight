#!/usr/bin/env bash
#
# publish-public.sh - Copy a released version to the public repository.
#
# The public repository receives ONE commit per release, made from the last commit of this
# repository. The private history is never sent. Nothing is pushed before you confirm.
#
# Modified by     Date         Comments
# M. Daigle       29DEC2026    First version.
#
# Usage:
#   ./publish-public.sh VERSION          example: ./publish-public.sh 1.1-beta6
# Run build-release.sh VERSION first, from the same commit.
# UH_PUBLIC_URL changes the public repository.

set -euo pipefail

PUBLIC_URL="${UH_PUBLIC_URL:-https://github.com/uHistorian/uHistLight.git}"
# Internal files of the private repository (paths from its root).
EXCLUDE=(CLAUDE.md .claude .vscode .github)

die() { echo "ERROR: $*" >&2; exit 1; }

VERSION="${1:-}"
[[ "${VERSION}" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?(-[a-z0-9.]+)?$ ]] || die "Usage: ./publish-public.sh VERSION"

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "${HERE}" rev-parse --show-toplevel)" || die "This script must be in the Git repository."
KIT="${HOME}/uhistorian-releases/${VERSION}/uhistorian-${VERSION}.tar.gz"
NAME="$(git -C "${REPO}" config user.name)" || die "Set your Git name: git config --global user.name ..."
EMAIL="$(git -C "${REPO}" config user.email)" || die "Set your Git email: git config --global user.email ..."

[[ -z "$(git -C "${REPO}" status --porcelain)" ]] || die "Some files are not committed (see: git status)."
[[ -s "${KIT}" ]] || die "${KIT} not found. Run build-release.sh ${VERSION} first."

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT

# The archive carries the date of its commit: it must be the commit published now.
tar -xzf "${KIT}" -C "${WORK}" "uhistorian-${VERSION}/VERSION"
[[ "$(stat -c %Y "${WORK}/uhistorian-${VERSION}/VERSION")" == "$(git -C "${REPO}" log -1 --format=%ct)" ]] \
    || die "${KIT} was not built from the last commit. Use a new version number."

# What will be published: the last commit, without the internal files.
TREE="${WORK}/tree"; mkdir "${TREE}"
git -C "${REPO}" archive --format=tar HEAD | tar -xf - -C "${TREE}"
for path in "${EXCLUDE[@]}"; do rm -rf "${TREE:?}/${path}"; done
echo "Searching for secrets in what will be published..."
python3 -I "${HERE}/scan_secrets.py" "${TREE}" --allow "${HERE}/scan-allow.txt" \
    || die "Possible secrets (above): nothing was published."
[[ -s "${TREE}/LICENSE" ]] || die "No LICENSE file."

PUB="${WORK}/public"
git clone -q "${PUBLIC_URL}" "${PUB}"
[[ -z "$(git -C "${PUB}" ls-remote --tags origin "v${VERSION}")" ]] || die "v${VERSION} is already published."

# Replace the whole content of the public repository by the last commit.
git -C "${PUB}" rm -rq --ignore-unmatch .
cp -a "${TREE}/." "${PUB}/"

git -C "${PUB}" add -A -f
git -C "${PUB}" diff --cached --quiet && die "Nothing new to publish."

echo
echo "Repository : ${PUBLIC_URL}"
echo "Version    : ${VERSION} (private commit $(git -C "${REPO}" rev-parse --short HEAD))"
echo "Author     : ${NAME} <${EMAIL}>   (this address will be PUBLIC)"
echo "License    : $(head -1 "${PUB}/LICENSE")"
echo "Files      : $(git -C "${PUB}" ls-files | wc -l)"
git -C "${PUB}" ls-files | awk -F/ '{print (NF>1 ? $1 "/" : $1)}' | sort | uniq -c
echo
echo "Once published, it cannot be taken back: anyone may have copied it."
read -rp "Type PUBLISH to send: " answer
[[ "${answer}" == PUBLISH ]] || die "Cancelled: nothing was published."

git -C "${PUB}" -c user.name="${NAME}" -c user.email="${EMAIL}" commit -qm "uHistorian ${VERSION}"
git -C "${PUB}" tag "v${VERSION}"
git -C "${PUB}" push -q --atomic origin HEAD:main "v${VERSION}"

cat <<END

Published. Now create the release on GitHub:
  Releases > Draft a new release > tag v${VERSION}
  Attach: uhistorian-${VERSION}.tar.gz and SHA256SUMS
          (from ${HOME}/uhistorian-releases/${VERSION}/)
END
