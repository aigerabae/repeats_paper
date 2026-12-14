#!/usr/bin/env bash
# SRF (commit e54ca8c), the workflow for assemblies from its README:
#   kmc -fm -k151 -t16 -ci20 -cs100000 -> kmc_dump -> srf -> srfutils.js enlong -> minimap2 (units vs genome)
#   -> srfutils.js paf2bed. Main output: <genome>.srf-aln.bed. SRF targets long satellite arrays (151-mers
#   seen >= 20 times), not microsatellites.
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/10_satellite_srf.sh <genome>
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"
O=runs/srf/$GENOME; G=$GENOME
already_done $O && exit 0
choose_slot; preflight; fresh_dir $O srf_$GENOME
EXTRA_ARGS=(--entrypoint "")
run_container srf srf "$(resolve_image $IMG_SRF)" "ln -sf $FASTA $G.fa &&
    mkdir -p kmc_tmp &&
    kmc -fm -k151 -t$THREADS -ci20 -cs100000 $G.fa $G.count.kmc kmc_tmp &&
    kmc_dump $G.count.kmc $G.count.txt &&
    srf -p $G $G.count.txt > $G.srf.fa &&
    srfutils.js enlong $G.srf.fa > $G.srf.enlong.fa &&
    minimap2 -t $THREADS -c -N1000000 -f1000 -r100,100 $G.srf.enlong.fa $G.fa > $G.srf-aln.paf &&
    srfutils.js paf2bed $G.srf-aln.paf > $G.srf-aln.bed &&
    rm -rf kmc_tmp $G.count.kmc.kmc_pre $G.count.kmc.kmc_suf"
finish "satellite regions" "$(lines $BASE/$O/$G.srf-aln.bed)"
