# scripts/lib/common.sh: shared settings and helpers for every run script. Sourced, not run.
#
# Every run script follows the same protocol (see PROTOCOL.md):
#   - one tool run = one Docker container, pinned to one CPU slot (16 physical cores on one NUMA node)
#     with a hard memory limit (56 GB, no swap);
#   - timing with GNU time INSIDE the container (time.log in the output folder);
#   - images pinned by digest (or, for locally built images, by image ID), logged in the run log;
#   - a run is marked DONE only if it exits 0 AND its main output passes the script's check AND the kernel
#     killed none of its processes for memory (TRASH once lost 11 of 16 workers and still exited 0).
#
# Settings come from three files:
#   config/machine.env   paths, CPU slots, memory per slot (one per machine; see machine.env.example)
#   config/genomes.tsv   per-genome input files and species-dependent tool settings
#   config/images.env    every image, pinned
#
# Environment overrides for any script:
#   SLOT=A            use this slot (default: first free slot in SLOT_ORDER)
#   CPUS=.. MEMS=..   use these CPUs / NUMA node instead of a slot
#   DRY_RUN=1         print the docker commands instead of running them (nothing is written to the run log)
#   WAIT_FOR=pattern  wait until no process matches this pattern (pgrep -f) before starting

set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
MACHINE_ENV=${MACHINE_ENV:-$REPO/config/machine.env}
[ -f "$MACHINE_ENV" ] || { echo "!! Missing $MACHINE_ENV. Copy config/machine.env.example (or config/prom.env) to config/machine.env and edit it." >&2; exit 1; }
# shellcheck disable=SC1090
source "$MACHINE_ENV"
# shellcheck disable=SC1091
source "$REPO/config/images.env"
: "${MACHINE:?set MACHINE in machine.env}" "${BASE:?set BASE in machine.env}" "${SLOTS:?set SLOTS in machine.env}"
MEM=${MEM:-56g}
THREADS=${THREADS:-16}
MIN_FREE_GB=${MIN_FREE_GB:-64}
SEQUENCER_CHECK=${SEQUENCER_CHECK:-0}
SEQUENCER_DATA_DIR=${SEQUENCER_DATA_DIR:-/data}
DRY_RUN=${DRY_RUN:-0}
TIME_BIN=$BASE/bin/time
GENOMES_TSV=$REPO/config/genomes.tsv
LOG_HEADER="machine,tool,genome,start,end,wall_seconds,exit_code,image,load_start,load_end"

die()  { echo "!! $*" >&2; exit 1; }
note() { echo "$(date '+%F %T')  $*"; }

# ---------------------------------------------------------------- genome settings (config/genomes.tsv)
gcol() {   # gcol <genome> <column name>
  awk -F'\t' -v g="$1" -v k="$2" '
    /^#/ || /^[[:space:]]*$/ {next}
    !h {for (i = 1; i <= NF; i++) c[$i] = i; h = 1; next}
    $1 == g {if (!(k in c)) exit 2; print $c[k]; f = 1}
    END {exit !f}' "$GENOMES_TSV"
}

load_genome() {   # load_genome <name>: sets GENOME FASTA_REL FASTA (inside container) CHROMS_REL NSEQ RUNLOG + species settings (incl. RM_DFAM)
  GENOME=${1:?genome name: a row of config/genomes.tsv}
  gcol "$GENOME" fasta >/dev/null || die "Genome '$GENOME' is not in $GENOMES_TSV"
  FASTA_REL=$(gcol "$GENOME" fasta)
  CHROMS_REL=$(gcol "$GENOME" chroms_dir)
  RM_SPECIES=$(gcol "$GENOME" rm_species)
  EDTA_SPECIES=$(gcol "$GENOME" edta_species)
  HITE_PLANT=$(gcol "$GENOME" hite_plant)
  TIR_SPECIES=$(gcol "$GENOME" tir_species)
  RM_DFAM=$(gcol "$GENOME" rm_dfam) || RM_DFAM=curated   # curated | folder (relative to BASE) with uncurated partitions
  FASTA=/data/$FASTA_REL
  FASTA_BASE=$(basename "$FASTA_REL")
  [ -f "$BASE/$FASTA_REL" ]     || die "No FASTA at $BASE/$FASTA_REL (prepare it with tools/prepare_genome.sh)"
  [ -f "$BASE/$FASTA_REL.fai" ] || die "No index $BASE/$FASTA_REL.fai (tools/prepare_genome.sh makes it)"
  NSEQ=$(wc -l < "$BASE/$FASTA_REL.fai")
  RUNLOG=$BASE/runs/run_log_${MACHINE}.csv
  [ "$GENOME" = test ] && RUNLOG=$BASE/runs/run_log_test.csv
  if [ "$DRY_RUN" != 1 ]; then mkdir -p "$BASE/runs"; [ -f "$RUNLOG" ] || echo "$LOG_HEADER" > "$RUNLOG"; fi
}

require_chroms() {   # one FASTA per sequence in CHROMS_REL, made by tools/prepare_genome.sh
  [ -f "$BASE/$CHROMS_REL/.complete" ] || die "Per-sequence files missing in $BASE/$CHROMS_REL (tools/prepare_genome.sh makes them)"
  local n; n=$(ls "$BASE/$CHROMS_REL"/*.fa 2>/dev/null | wc -l)
  [ "$n" -eq "$NSEQ" ] || die "Expected $NSEQ files in $BASE/$CHROMS_REL, found $n"
}

# ---------------------------------------------------------------- CPU slots (machine.env: SLOTS="A=40-55:1 B=...")
slot_field() { local s v; for s in $SLOTS; do [ "${s%%=*}" = "$1" ] || continue; v=${s#*=}; [ "$2" = cpus ] && echo "${v%%:*}" || echo "${v##*:}"; return 0; done; return 1; }
slot_names() { local s; for s in $SLOTS; do printf '%s ' "${s%%=*}"; done; }
expand_cpus() { echo "$1" | tr ',' '\n' | awk -F- 'NF==2{for(i=$1;i<=$2;i++)print i;next} NF==1&&$1!=""{print $1}'; }
used_cpus() {
  local c; for c in $(docker ps -q 2>/dev/null); do expand_cpus "$(docker inspect --format '{{.HostConfig.CpusetCpus}}' "$c")"; done | sort -n | uniq
}
slot_free() {   # slot_free <slot name>: no running container uses any of its CPUs
  local used; used=$(used_cpus); [ -z "$used" ] && return 0
  ! comm -12 <(expand_cpus "$(slot_field "$1" cpus)" | sort) <(echo "$used" | sort) | grep -q .
}
choose_slot() {   # sets SLOT CPUS MEMS
  if [ -n "${CPUS:-}" ]; then : "${MEMS:?set MEMS (NUMA node) together with CPUS}"; SLOT=custom; return; fi
  if [ -n "${SLOT:-}" ]; then
    slot_field "$SLOT" cpus >/dev/null || die "Unknown slot '$SLOT' (machine.env has: $(slot_names))"
    [ "$DRY_RUN" = 1 ] || slot_free "$SLOT" || die "Slot $SLOT is busy"
  else
    local s; for s in ${SLOT_ORDER:-$(slot_names)}; do slot_free "$s" && { SLOT=$s; break; }; done
    [ -n "${SLOT:-}" ] || die "No free slot. Running containers: $(docker ps --format '{{.Image}}' | tr '\n' ' ')"
  fi
  CPUS=$(slot_field "$SLOT" cpus); MEMS=$(slot_field "$SLOT" node)
}

# ---------------------------------------------------------------- checks before starting
sequencer_busy() {   # only on machines that also drive a sequencer (machine.env: SEQUENCER_CHECK=1)
  [ "$SEQUENCER_CHECK" = 1 ] || return 1
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min; first hit only, at most 60 s of searching
  [ -n "$(timeout 60 find "$SEQUENCER_DATA_DIR" -path "$SEQUENCER_DATA_DIR/docker" -prune -o -path "$BASE" -prune \
        -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}
preflight() {   # call once before the first container
  [ -x "$TIME_BIN" ] || die "Missing $TIME_BIN: copy GNU time there (cp /usr/bin/time $BASE/bin/time)"
  if [ -n "${WAIT_FOR:-}" ]; then note "waiting for '$WAIT_FOR' to finish..."; while pgrep -f "$WAIT_FOR" >/dev/null; do sleep 120; done; fi
  if [ "$DRY_RUN" != 1 ]; then
    local free; free=$(awk '/MemAvailable/{print int($2/1048576)}' /proc/meminfo)
    [ "$free" -ge "$MIN_FREE_GB" ] || die "Only $free GB memory available; need $MIN_FREE_GB GB"
  fi
  if sequencer_busy; then die "Sequencing run detected; not starting."; fi
}

resolve_image() {   # tag or digest -> pinned reference: repository digest, or image ID for locally built images
  local t=$1 d
  if [ "$DRY_RUN" = 1 ] && ! docker image inspect "$t" >/dev/null 2>&1; then echo "$t"; return 0; fi
  d=$(docker inspect --format='{{index .RepoDigests 0}}' "$t" 2>/dev/null) && [ -n "$d" ] && { echo "$d"; return 0; }
  d=$(docker inspect --format='{{.Id}}' "$t" 2>/dev/null) && [ -n "$d" ] && { echo "$d"; return 0; }
  die "Image $t not found: docker pull it, or build it with tools/build_images.sh"
}

# ---------------------------------------------------------------- one tool run
# run_container <tool folder> <run-log label> <image> <command (bash -c inside the container)>
# Optional variables (reset after each call):
#   OUT_REL       output folder relative to BASE (default runs/<tool folder>/<genome>)
#   EXTRA_ARGS    array of extra docker arguments (mounts, --entrypoint "")
#   WORKDIR       working directory inside the container (default /data/$OUT_REL)
#   TOOL_LOG      file for the tool's stdout/stderr (default $OUT_REL/<tool folder>.log); APPEND=1 appends
#   TIME_IN_CMD=1 the command times itself (no outer time.log)
#   LOG_GENOME    genome field in the run log (default $GENOME)
# Sets RUN_CODE, RUN_SECONDS_WALL, RUN_OOM (number of memory kills of this container), OUT_REL.
run_container() {
  local tool=$1 label=$2 img=$3 cmd=$4
  OUT_REL=${OUT_REL:-runs/$tool/$GENOME}
  local out=$BASE/$OUT_REL wd=${WORKDIR:-/data/$OUT_REL} tlog=${TOOL_LOG:-$BASE/$OUT_REL/$tool.log}
  local tmpd=$BASE/tmp/${tool}_$GENOME cid
  local -a args inner
  args=(--rm --user "$(id -u):$(id -g)"
        --cpuset-cpus="$CPUS" --cpuset-mems="$MEMS" --memory="$MEM" --memory-swap="$MEM"
        -v "$BASE":/data -v "$TIME_BIN":/usr/bin/time:ro
        -v "$tmpd":/tmp -e TMPDIR=/tmp -e HOME=/tmp -w "$wd")
  [ -n "${EXTRA_ARGS+x}" ] && args+=("${EXTRA_ARGS[@]}")
  if [ "${TIME_IN_CMD:-0}" = 1 ]; then inner=(bash -c "$cmd")
  else inner=(/usr/bin/time -v -o "/data/$OUT_REL/time.log" bash -c "$cmd"); fi

  echo "=== $label on $GENOME started $(date) on slot $SLOT (CPUs $CPUS, node $MEMS) ==="
  if [ "$DRY_RUN" = 1 ]; then
    printf 'DRY RUN: docker run'; printf ' %q' "${args[@]}" "$img" "${inner[@]}"; printf ' %s %q\n' "$([ "${APPEND:-0}" = 1 ] && echo '>>' || echo '>')" "$tlog"
    RUN_CODE=0; RUN_SECONDS_WALL=0; RUN_OOM=0
  else
    mkdir -p "$out" "$tmpd"
    cid=$tmpd/.cid; rm -f "$cid"
    local l1 s si e ei l2; l1=$(cut -d' ' -f1 /proc/loadavg); s=$(date +%s); si=$(date -Iseconds)
    if [ "${APPEND:-0}" = 1 ]; then docker run --cidfile "$cid" "${args[@]}" "$img" "${inner[@]}" >> "$tlog" 2>&1
    else                            docker run --cidfile "$cid" "${args[@]}" "$img" "${inner[@]}" >  "$tlog" 2>&1; fi
    RUN_CODE=$?
    e=$(date +%s); ei=$(date -Iseconds); l2=$(cut -d' ' -f1 /proc/loadavg); RUN_SECONDS_WALL=$((e - s))
    echo "$MACHINE,$label,${LOG_GENOME:-$GENOME},$si,$ei,$RUN_SECONDS_WALL,$RUN_CODE,$img,$l1,$l2" >> "$RUNLOG"
    RUN_OOM=$(oom_kills "$(cat "$cid" 2>/dev/null)" "$s")
    if [ "$RUN_OOM" = unknown ]; then echo "   (could not read the kernel log; check memory kills by hand: journalctl -k | grep -i oom)"
    elif [ "$RUN_OOM" -gt 0 ]; then
      echo "!! the kernel killed $RUN_OOM process(es) of this container for memory; see $OUT_REL/OOM_KILLS"
      journalctl -k --since "@$s" 2>/dev/null | grep -A1 "docker-$(cat "$cid")" > "$out/OOM_KILLS"
    fi
  fi
  unset EXTRA_ARGS WORKDIR TOOL_LOG APPEND TIME_IN_CMD LOG_GENOME
}

oom_kills() {   # oom_kills <container id> <start epoch>: memory kills inside this container's cgroup since start
  [ -n "$1" ] || { echo unknown; return; }
  command -v journalctl >/dev/null || { echo unknown; return; }
  local j; j=$(journalctl -k --since "@$2" 2>/dev/null) || { echo unknown; return; }
  echo "$j" | grep "oom-kill:" | grep -c "docker-$1" || true
}

# finish <description of what was counted> <count>: DONE only if exit 0, count > 0 and no memory kills
finish() {
  local what=$1 n=${2:-0}
  if [ "$DRY_RUN" = 1 ]; then echo "    (dry run: no DONE marker)"; unset OUT_REL; return 0; fi
  local out=$BASE/$OUT_REL
  local oom=${RUN_OOM:-0}
  if [ "$RUN_CODE" -eq 0 ] && [ "$n" -gt 0 ] && { [ "$oom" = 0 ] || [ "$oom" = unknown ]; }; then
    echo "done $(date -Iseconds): exit 0, $n $what, memory kills: $oom" > "$out/DONE"
    echo "=== OK in $((RUN_SECONDS_WALL / 60)) min; $n $what ==="; unset OUT_REL; return 0
  fi
  echo "!! FAILED or INCOMPLETE: exit $RUN_CODE, $n $what, memory kills ${RUN_OOM:-0}; see $out"; unset OUT_REL; return 1
}

already_done() { [ -f "$BASE/${1}/DONE" ] && { echo "$1 already DONE, skipping"; return 0; }; return 1; }
fresh_dir()    { [ "$DRY_RUN" = 1 ] || { rm -rf "${BASE:?}/$1" "${BASE:?}/tmp/$2"; mkdir -p "$BASE/$1"; }; }
lines()        { local n=0 f; for f in "$@"; do [ -f "$f" ] && n=$((n + $(grep -vc '^#' "$f"))); done; echo $n; }
