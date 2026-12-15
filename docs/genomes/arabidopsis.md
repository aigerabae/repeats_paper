# *Arabidopsis thaliana* Col-CC

Plant T2T genome of the benchmark (small, gapless, Col-0).

| Item | Value |
|---|---|
| Assembly | Col-CC, GenBank `GCA_028009825.2` (Community-Consensus Arabidopsis Thaliana Reference Genome Assembly Consortium, 2023-10-18), assembly level "Complete Genome", ecotype Col-0 |
| Download | `GCA_028009825.2_Col-CC_genomic.fna.gz`, 2026-12-14, md5 `b0dc2588eb31864e5f910b6c71791593` (matches NCBI `md5checksums.txt`); kept in `genomes/download/arabidopsis/` with the assembly report |
| Prepared FASTA | `genomes/arabidopsis/arabidopsis.fa`: 5 sequences `Chr1`–`Chr5`, uppercase, 142,481,245 bp, 0 N |
| md5 of prepared FASTA | `e6c5e91110bd8e2d1c2581ee15b551c5` |
| Per-chromosome files | `genomes/arabidopsis_chroms/ChrN.fa` (+ `.complete`) |
| Validation genome | `arabidopsis_Chr3` (`genomes/arabidopsis_Chr3/arabidopsis_Chr3.fa`, 26,149,336 bp, md5 `57cf27f582ddcd4f04c53df3d4f639e7`) for TE tools |
| Truth sets | not chosen yet (§3) |

## 1. Download and prepare

```bash
cd $BASE && mkdir -p genomes/download/arabidopsis && cd genomes/download/arabidopsis
N=https://ftp.ncbi.nlm.nih.gov/genomes/all/GCA/028/009/825/GCA_028009825.2_Col-CC
wget $N/GCA_028009825.2_Col-CC_genomic.fna.gz $N/GCA_028009825.2_Col-CC_assembly_report.txt $N/md5checksums.txt
grep _genomic.fna.gz md5checksums.txt; md5sum GCA_028009825.2_Col-CC_genomic.fna.gz      # must match

# rename GenBank accessions to Chr1..Chr5 (TAIR naming); stop on any other header
zcat GCA_028009825.2_Col-CC_genomic.fna.gz \
  | awk '/^>/ { if (match($0, /chromosome [1-5]$/)) {print ">Chr" substr($0, RSTART+11); next}
               else {print "!! unexpected header " $0 > "/dev/stderr"; exit 1} } {print}' > colcc_renamed.fa

cd $REPO
bash tools/prepare_genome.sh arabidopsis      $BASE/genomes/download/arabidopsis/colcc_renamed.fa
bash tools/prepare_genome.sh arabidopsis_Chr3 $BASE/genomes/arabidopsis_chroms/Chr3.fa
```

| Name | GenBank | Length (bp) | TAIR10 length (bp) |
|---|---|---|---|
| Chr1 | CP116280.1 | 32,637,894 | 30,427,671 |
| Chr2 | CP116281.2 | 27,782,540 | 19,698,289 |
| Chr3 | CP116282.1 | 26,149,336 | 23,459,830 |
| Chr4 | CP116283.2 | 25,768,865 | 18,585,056 |
| Chr5 | CP116284.1 | 30,142,610 | 26,975,502 |

- The assembly has no organelle or unplaced sequences: nothing was dropped.
- NCBI's file was soft-masked (39,487,508 bp lowercase, 27.7%); `prepare_genome.sh` uppercased it.
- Chr2 and Chr4 are ~7–8 Mb longer than in TAIR10, more than the centromere gain on the other chromosomes
  (2–3 Mb). They carry the two nucleolus organiser regions, so this is most likely rDNA; **to confirm** before
  scoring (rDNA would be a separate tandem category, as on CHM13).
- **Validation chromosome: Chr3**, not the shortest (Chr4), so the validation run is not dominated by an rDNA array.

## 2. Species settings (`config/genomes.tsv`)

| Setting | Value | Why |
|---|---|---|
| RepeatMasker `-species` | `arabidopsis thaliana` | taxon name in Dfam (NCBI taxid 3702) |
| `rm_dfam` | `dfam/4.0_brassicaceae` | see §4; RepeatMasker then runs with `-uncurated` |
| EDTA `--species` | `others` | only Rice and Maize have special settings |
| HiTE `--plant` | `1` | plant |
| TIR-Learner `-s` | `others` | only rice and maize have trained models |

## 3. Truth sets (open)

Not chosen yet. Decide and write the category rules here **before** looking at any tool output. Candidates
to check: TE and centromere annotations published with Col-CC or with the earlier Col-0 T2T assemblies
(Col-CEN, Col-XJTU), and the TAIR10 TE annotation lifted to Col-CC. For each: version, md5, coordinates
(Col-CC or lifted), and how it was made (a RepeatMasker-based truth makes RepeatMasker + Dfam a reference, as
on CHM13).

## 4. Dfam: uncurated Brassicaceae partition (protocol deviation)

Dfam 4.0 **curated** families contain no Arabidopsis families: `famdb.py lineage -a -c "Arabidopsis thaliana"`
on `$DFAM_DIR` gives `root [9]`, `Arabidopsis thaliana [0]`. With curated Dfam only (as on CHM13),
RepeatMasker + Dfam would find almost nothing. Decision (2026-12-14): use Dfam 4.0's **uncurated**
partitions for this genome, in a separate folder so the CHM13 setup is unchanged:

```bash
mkdir -p $BASE/dfam/4.0_brassicaceae && cd $BASE/dfam/4.0_brassicaceae
U=https://www.dfam.org/releases/Dfam_4.0/families/FamDB
for f in dfam40.uncurated.hmm.0.h5.gz dfam40.uncurated.hmm.15.h5.gz \
         dfam40.uncurated.consensus.0.h5.gz dfam40.uncurated.consensus.1.h5.gz; do
  wget -c $U/$f $U/$f.md5; done
for f in *.h5.gz; do echo "$f: expected $(cut -d' ' -f1 $f.md5)  got $(md5sum $f | cut -d' ' -f1)"; done
gunzip *.h5.gz
# the root and curated files are the same as in DFAM_DIR: hard links, not copies
for f in $BASE/dfam/4.0/*.h5; do ln "$f" .; done
```

| File (.gz) | md5 (matches Dfam's .md5) | Holds |
|---|---|---|
| `dfam40.uncurated.hmm.0.h5.gz` | `708cee4c7116d0e9391a72469926a1aa` | uncurated HMMs, root (35,359 families) |
| `dfam40.uncurated.hmm.15.h5.gz` | `f9733f154624a170c76df7fc71285741` | uncurated HMMs, Brassicaceae (56,236 families) |
| `dfam40.uncurated.consensus.0.h5.gz` | `e7092e3ba01d887d4e7f84c86fa2d2ba` | uncurated consensi, root (842 families) |
| `dfam40.uncurated.consensus.1.h5.gz` | `2803414c3420cd8b9ebbc077d78491c4` | uncurated consensi, Eukaryota (7,596,251 families) |

**Why the consensus partition 1:** RepeatMasker runs with `-engine rmblast` (as on CHM13), which searches
**consensus sequences**, not HMMs. The Arabidopsis uncurated consensi are not in the Brassicaceae HMM
partition but in the Eukaryota consensus partition (4.1 GB). Without it, FamDB had 503 Arabidopsis HMMs but
0 consensi; with it, 503 uncurated + 9 curated (root) consensi (`famdb.py families -ad --uncurated -f fasta_name "Arabidopsis thaliana"`). Folder size: 29 GB (the curated files are hard links).
`famdb.py lineage -a -u "Arabidopsis thaliana"`: `Arabidopsis thaliana [503]` uncurated families.
Script 03 reads `rm_dfam` from `config/genomes.tsv`: `curated` = `DFAM_DIR`, curated only (CHM13, unchanged);
a folder = that FamDB with `-uncurated` (run-log label `RepeatMasker-Dfam4.0-uncurated`).
Earl Grey runs de novo and keeps `DFAM_DIR`.

Report in the paper: on Arabidopsis, RepeatMasker + Dfam uses uncurated (DR) families, because curated Dfam
has none for this species.
