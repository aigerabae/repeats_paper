# T2T-CHM13 v2.0

Main genome of the benchmark: complete human assembly with a curated repeat annotation (truth tier T1).

| Item | Value |
|---|---|
| Assembly | T2T-CHM13 v2.0. Downloaded as RefSeq `GCF_009914755.1` (the same assembly as GenBank `GCA_009914755.4`) |
| Prepared FASTA | `genomes/chm13/chm13v2.0.fa`: 24 sequences `chr1`–`chr22`, `chrX`, `chrY` (no chrM), uppercase, 3,117,292,070 bp |
| md5 of prepared FASTA | `f166ab2f2e90ee7153245fc22f2ca1f6` |
| Per-chromosome files | `genomes/chm13_chroms/chrN.fa` (+ `.complete`) |
| Validation genomes | `chr21` (`genomes/chm13_chroms/chr21.fa`, 45 Mb) for TE tools; `test` (first ~2 Mb of chr21 as `>t21` + `>known`, 107 bp with planted (AC)15 and (GGGTTT)8) as a setup check |
| Truth sets | CenSat v2.1 (satellites) and T2T RepeatMasker 2022Apr14 (TEs, simple repeats, low complexity); see below |

## 1. Download and prepare the genome

```bash
cd $BASE && mkdir -p genomes/chm13 && cd genomes/chm13
NCBI=https://ftp.ncbi.nlm.nih.gov/genomes/all/GCF/009/914/755/GCF_009914755.1_T2T-CHM13v2.0
wget $NCBI/GCF_009914755.1_T2T-CHM13v2.0_genomic.fna.gz \
     $NCBI/GCF_009914755.1_T2T-CHM13v2.0_assembly_report.txt \
     $NCBI/md5checksums.txt
grep genomic.fna.gz md5checksums.txt; md5sum GCF_009914755.1_T2T-CHM13v2.0_genomic.fna.gz   # must match

# uppercase the sequence (removes NCBI's soft-masking; headers untouched)
zcat GCF_009914755.1_T2T-CHM13v2.0_genomic.fna.gz | awk '/^>/ {print; next} {print toupper($0)}' > chm13v2.0.upper.fa
grep -v "^>" chm13v2.0.upper.fa | grep -c "[acgt]"     # must print 0

# rename RefSeq accessions to chr1..chrY, the names used by the truth sets
awk '/^>/ { match($0, /chromosome [0-9XY]+/); n = substr($0, RSTART+11, RLENGTH-11); print ">chr" n; next } {print}' \
  chm13v2.0.upper.fa > chm13v2.0.fa
grep "^>" chm13v2.0.fa          # must list >chr1 ... >chr22, >chrX, >chrY and nothing else
samtools faidx chm13v2.0.fa     # or: the .fai step of tools/prepare_genome.sh
awk '{s += $2} END {print s}' chm13v2.0.fa.fai     # 3,117,292,070
md5sum chm13v2.0.fa > chm13v2.0.fa.md5             # f166ab2f2e90ee7153245fc22f2ca1f6
rm chm13v2.0.upper.fa
```

Soft-masking is removed on purpose (PROTOCOL.md §2): every tool must find repeats itself, and some tools skip
or treat lowercase sequence differently.

Per-chromosome files (`genomes/chm13_chroms/`) were made on prom by script 05 (for mreps); on a new machine use
the last step of `tools/prepare_genome.sh` (one file per sequence + `.complete`). The `chr21` and `test` rows
of `config/genomes.tsv` need their own `.fai` and chroms folders (`tools/prepare_genome.sh chr21 …`).

## 2. Truth sets

Downloaded 2026-11-26 from the T2T consortium annotation folder
(`https://s3-us-west-2.amazonaws.com/human-pangenomics/T2T/CHM13/assemblies/annotation/`) into `truth/chm13/`.

```bash
cd $BASE && mkdir -p truth/chm13 && cd truth/chm13
S3=https://s3-us-west-2.amazonaws.com/human-pangenomics
curl -s "$S3?prefix=T2T/CHM13/assemblies/annotation/&delimiter=/" \
  | grep -o "<Key>[^<]*</Key>" | sed 's/<[^>]*>//g' > s3_listing.txt
for K in $(grep -i -E "chm13v2.0.*(censat|repeatmasker).*\.bed(\.gz)?$" s3_listing.txt); do wget -nv "$S3/$K"; done
{ echo "downloaded $(date -Iseconds) from $S3/T2T/CHM13/assemblies/annotation/"; ls -l *.bed*; md5sum *.bed*; } > DOWNLOAD_INFO.txt
```

| Use | File | md5 |
|---|---|---|
| Satellites | `chm13v2.0_censat_v2.1.bed` (June 2024) | `9838d9f172e34930425d7582243d4041` |
| TEs, simple repeats, low complexity | `chm13v2.0_RepeatMasker_4.1.2p1.2022Apr14.bed` | `a08290b83c8b2b20ff1b5e820bfa90e5` |
| Not used (superseded) | `chm13v2.0_censat_v2.0.bed`; `chm13v2.0_RepeatMasker_4.1.2p1.bed` (Feb 2022 draft) | |

Both are 0-based BED with `chr1`–`chrY` names (the RepeatMasker file also has `chrM`, dropped).

Scoring categories (fixed before scoring):
- **Satellites** (CenSat v2.1, 230.5 Mb, 7.4% of the genome): alpha HOR (`hor`), divergent (`dhor`), monomeric
  (`mon`), HSat1A, HSat1B, HSat2, HSat3, beta (`bsat`), gamma (`gsat`), other (`censat`). rDNA (9.9 Mb) is a
  separate tandem category. `ct` (centromeric transition, 206.7 Mb) is not scored as satellite.
- **TEs** (RepeatMasker truth, 1,422.5 Mb, 45.6%): LINE, SINE, LTR, DNA, DNA?, RC, Retroposon. Tandem and
  low complexity: Satellite, Simple_repeat, Low_complexity, Beta (270.7 Mb). `Unknown` (5.4 Mb) scored
  separately; RNA-gene classes excluded.
- RepeatMasker + Dfam is a **reference outside the ranking** on CHM13: the TE truth was made with RepeatMasker.

## 3. Dfam (for RepeatMasker, Earl Grey)

Dfam 4.0 curated FamDB partitions in `$BASE/dfam/4.0` (`DFAM_DIR`), as listed in Dfam's `README.txt`:
```bash
cd $BASE/dfam/4.0
URL=https://www.dfam.org/releases/current/families/FamDB
for f in dfam40.0.h5.gz dfam40.curated.consensus.0.h5.gz dfam40.curated.hmm.0.h5.gz dfam40.curated.hmm.1.h5.gz; do
  wget -c $URL/$f $URL/$f.md5; done
wget $URL/README.txt
for f in *.h5.gz; do echo "$f: expected $(cut -d' ' -f1 $f.md5)  got $(md5sum $f | cut -d' ' -f1)"; done
gunzip *.h5.gz
```
For another taxon, check in `README.txt` which partition holds it and add that partition. If `current` has
moved past Dfam 4.0, download from the 4.0 release folder instead, so every genome uses the same Dfam.
