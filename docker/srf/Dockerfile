# SRF (Satellite Repeat Finder; Zhang, Chu, Cheng & Li 2023 Genome Res) with the tools its documented workflow needs:
# KMC (k-mer counting), minimap2 (mapping SRF units back to the assembly), k8 (runs srfutils.js).
# SRF has no release tags, so the exact commit is recorded in /opt/srf/COMMIT and in the image tag.
FROM mambaorg/micromamba:1.5.10
USER root
RUN apt-get update && apt-get install -y --no-install-recommends \
      git make gcc libc6-dev zlib1g-dev ca-certificates && rm -rf /var/lib/apt/lists/*
RUN micromamba install -y -n base -c conda-forge -c bioconda \
      kmc=3.2.4 minimap2=2.31 k8=1.2 && micromamba clean -a -y
ARG SRF_COMMIT=e54ca8c8eccf6b1f19428b0f862f2c90575290a0   # pinned (was "master" with the commit passed at build time on prom)
RUN git clone https://github.com/lh3/srf /opt/srf && cd /opt/srf && git checkout $SRF_COMMIT \
 && make && git rev-parse HEAD > /opt/srf/COMMIT && chmod 755 /opt/srf/srf /opt/srf/srfutils.js
ENV PATH=/opt/srf:/opt/conda/bin:$PATH
