#!/usr/bin/env bash
# Fetch the FROZEN TotalRepeats release used in the benchmark and check the JAR's md5
# (config/totalrepeats_frozen.txt). Conflict of interest: see PROTOCOL.md; never update this version.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
source "${MACHINE_ENV:-$REPO/config/machine.env}"
D=$BASE/tools/TotalRepeats
FROZEN=$REPO/config/totalrepeats_frozen.txt
COMMIT=$(grep -o 'commit [0-9a-f]*' "$FROZEN" | cut -d' ' -f2)
WANT=$(grep -o 'md5 [0-9a-f]*' "$FROZEN" | cut -d' ' -f2)
[ -d "$D/.git" ] || git clone https://github.com/rkalendar/TotalRepeats "$D"
git -C "$D" checkout -q "$COMMIT"
GOT=$(md5sum < "$D/dist/TotalRepeats.jar" | cut -d' ' -f1)
[ "$GOT" = "$WANT" ] && echo "OK: TotalRepeats at $COMMIT, JAR md5 $GOT" || { echo "!! JAR md5 $GOT differs from frozen $WANT"; exit 1; }
