#!/usr/bin/env bash
# Pull every registry image (pinned in config/images.env) and build the five local images from docker/.
# Prints the image IDs at the end: record them in docs/tools/<tool>.md for this machine (a rebuild gives a
# new ID even from the same Dockerfile; the run scripts log the ID of the image actually used).
#
# Needs, under $BASE/tools/ (fetched by this script if missing, at the pinned commits):
#   TRASH/   git clone of TRASH at f7d53a013aa4664ec275f5f5544d3a3906a43c00
#   misa/    misa.pl and misa.ini, MISA source release 25.08.2020 (NOT fetched: copy from prom's
#            $BASE/tools/misa or download from IPK Gatersleben; record their md5 in docs/tools/misa.md)
#
# Usage: bash tools/build_images.sh [pull|earlgrey|heliano|misa|srf|trash ...]   (default: all)
set -uo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
source "${MACHINE_ENV:-$REPO/config/machine.env}"
source "$REPO/config/images.env"
WHAT=" ${*:-pull earlgrey heliano misa srf trash} "
want() { [[ $WHAT == *" $1 "* ]]; }
fail=""

if want pull; then
  for v in IMG_BLAST IMG_TANTAN IMG_LONGDUST IMG_TETOOLS IMG_TRF IMG_RED IMG_MREPS IMG_ULTRA IMG_EDTA IMG_HITE IMG_JAVA; do
    echo "== pull ${!v}"; docker pull -q "${!v}" || fail+=" $v"
  done
fi
want earlgrey && { docker build -t "$IMG_EARLGREY" "$REPO/docker/earlgrey" || fail+=" earlgrey"; }
want heliano  && { docker build -t "$IMG_HELIANO"  "$REPO/docker/heliano"  || fail+=" heliano"; }
want srf      && { docker build -t "$IMG_SRF" --build-arg SRF_COMMIT=e54ca8c8eccf6b1f19428b0f862f2c90575290a0 "$REPO/docker/srf" || fail+=" srf"; }
if want trash; then
  T=$BASE/tools/TRASH
  [ -d "$T/.git" ] || git clone https://github.com/vlothec/TRASH "$T"
  git -C "$T" checkout -q f7d53a013aa4664ec275f5f5544d3a3906a43c00 \
    && docker build -f "$REPO/docker/trash/Dockerfile" -t "$IMG_TRASH" "$T" || fail+=" trash"
fi
if want misa; then
  M=$BASE/tools/misa
  if [ -f "$M/misa.pl" ] && [ -f "$M/misa.ini" ]; then
    md5sum "$M/misa.pl" "$M/misa.ini"
    docker build -f "$REPO/docker/misa/Dockerfile" -t "$IMG_MISA" "$M" || fail+=" misa"
  else echo "!! put misa.pl and misa.ini in $M first"; fail+=" misa"; fi
fi

echo; echo "== local image IDs on $MACHINE (record them):"
for v in IMG_EARLGREY IMG_HELIANO IMG_MISA IMG_SRF IMG_TRASH; do
  printf '  %-22s %s\n' "${!v}" "$(docker inspect --format '{{.Id}} built {{.Created}}' "${!v}" 2>/dev/null || echo 'not built')"
done
[ -z "$fail" ] && echo "All OK." || { echo "!! failed:$fail"; exit 1; }
