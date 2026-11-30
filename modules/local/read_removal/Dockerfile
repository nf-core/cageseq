# Image for the three steps of nf-core/cageseq that run a helper script from bin/ or a
# plain shell command and need no bioinformatics tool:
#   READ_REMOVAL       bin/remove_non_g_fastq_se.py, bin/remove_non_g_fastq_pe.py (Python: gzip, argparse)
#   RELATIVISATION     bin/make_paths_relative.py (Python: argparse, os), mv
#   WRITE_SAMPLE_LIST  echo
# The scripts are not in the image: Nextflow puts the pipeline's bin/ directory on the PATH
# of every task. The image holds what they call: Python 3 with its standard library, and
# from the base image bash, coreutils (mv), sed and gzip. procps is added for `ps`, which
# Nextflow needs in every container to collect the task metrics.
#
# Build and push (the version is the image tag used in the three modules):
#   docker build -t sviatsidorov/cageseq-utils:1.0.0 modules/local/read_removal
#   docker push sviatsidorov/cageseq-utils:1.0.0
FROM python:3.13.18-slim-bookworm

LABEL org.opencontainers.image.title="cageseq-utils" \
      org.opencontainers.image.description="Python 3, bash and ps for the helper steps READ_REMOVAL, RELATIVISATION and WRITE_SAMPLE_LIST of nf-core/cageseq" \
      org.opencontainers.image.version="1.0.0" \
      org.opencontainers.image.source="https://github.com/nf-core/cageseq" \
      org.opencontainers.image.authors="Sviatoslav Sidorov"

RUN apt-get update \
    && apt-get install -y --no-install-recommends procps \
    && rm -rf /var/lib/apt/lists/*

# Nextflow starts every task with bash
CMD ["bash"]
