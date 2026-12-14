# Earl Grey 7.4.1 (BioContainers image, unchanged) + GNU command-line tools in a separate folder.
# Why: the BioContainers image is BusyBox-based; Earl Grey's TEstrainer expects GNU tools and failed twice on
# CHM13 chr21 (BusyBox ps RSS "28m" in memory_guard.py; a grep option BusyBox lacks).
# The GNU tools are installed in a micromamba build stage (/opt/gnu, with their libraries) and copied in;
# Earl Grey's own environment (/usr/local) is untouched. PATH puts /opt/gnu/bin after /usr/local/bin and
# before BusyBox's /usr/bin. Versions recorded in /opt/gnu/GNU_TOOLS_VERSIONS.txt.
FROM mambaorg/micromamba:1.5.10 AS gnu
USER root
RUN micromamba create -y -p /opt/gnu -c conda-forge grep sed gawk coreutils findutils procps-ng \
 && micromamba list -p /opt/gnu | grep -E "^ *(grep|sed|gawk|coreutils|findutils|procps-ng) " > /opt/gnu/GNU_TOOLS_VERSIONS.txt \
 && micromamba clean -a -y
FROM quay.io/biocontainers/earlgrey@sha256:06bc5df55c8c6e3e84155c4903e6b70c97fb1a02afb15da693b9eb43796f1192
COPY --from=gnu /opt/gnu /opt/gnu
ENV PATH=/usr/local/bin:/usr/local/sbin:/opt/gnu/bin:/usr/sbin:/usr/bin:/sbin:/bin
