# TRASH (Tandem Repeat Annotation and Structural Hierarchy; Wlodzimierz, Hong & Henderson 2023 Bioinformatics)
# No release tags: built from a local clone at a recorded commit (f7d53a0, 19 Mar 2025).
# R packages are installed by TRASH's own installer into its own library folder.
#
# Build (from /data/rkalendar/benchmark2), using the clone in tools/TRASH as the build context:
#   docker build -f scripts/docker/trash/Dockerfile -t trash:f7d53a0 tools/TRASH
FROM rocker/r-ver:4.4.2
RUN apt-get update && apt-get install -y --no-install-recommends \
      zlib1g-dev libcurl4-openssl-dev libxml2-dev libssl-dev ca-certificates \
 && rm -rf /var/lib/apt/lists/*
COPY . /opt/TRASH
WORKDIR /opt/TRASH
# unpack the bundled MAFFT 7.490, run TRASH's installer, record versions
RUN tar xzf src/mafft-7.490-linux.tgz -C src \
 && chmod +x TRASH_install.sh TRASH_run.sh \
 && ./TRASH_install.sh \
 && (git rev-parse HEAD 2>/dev/null || echo f7d53a013aa4664ec275f5f5544d3a3906a43c00) > COMMIT \
 && Rscript -e 'ip <- installed.packages(lib.loc=c(.libPaths(), list.dirs("/opt/TRASH", recursive=TRUE)[grepl("lib", list.dirs("/opt/TRASH", recursive=TRUE))])); p <- c("Biostrings","pwalign","circlize","doParallel","seqinr","stringdist","stringr"); print(ip[ip[,"Package"] %in% p, c("Package","Version")])' > R_PACKAGE_VERSIONS.txt 2>&1 \
 && chmod -R a+rwX /opt/TRASH
ENV PATH=/opt/TRASH:$PATH
