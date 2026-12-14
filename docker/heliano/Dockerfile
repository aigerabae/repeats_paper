# HELIANO 1.3.1 with GNU coreutils.
# Why: the BioContainers image (quay.io/biocontainers/heliano:1.3.1--hdfd78af_1) has BusyBox `sort`,
# which rejects `sort --parallel=16` that HELIANO calls; the run then "succeeds" with empty output.
# Same Bioconda package and build, on a Debian base (GNU coreutils) instead of BusyBox.
FROM mambaorg/micromamba:1.5.10
RUN micromamba install -y -n base -c conda-forge -c bioconda \
      "bioconda::heliano=1.3.1=hdfd78af_1" coreutils \
 && micromamba clean -a -y
ENV PATH=/opt/conda/bin:$PATH
USER root
RUN chmod -R a+rX /opt/conda
