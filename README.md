# nf-core/cageseq

[![Open in GitHub Codespaces](https://img.shields.io/badge/Open_In_GitHub_Codespaces-black?labelColor=grey&logo=github)](https://github.com/codespaces/new/nf-core/cageseq)
[![GitHub Actions CI Status](https://github.com/nf-core/cageseq/actions/workflows/nf-test.yml/badge.svg)](https://github.com/nf-core/cageseq/actions/workflows/nf-test.yml)
[![GitHub Actions Linting Status](https://github.com/nf-core/cageseq/actions/workflows/linting.yml/badge.svg)](https://github.com/nf-core/cageseq/actions/workflows/linting.yml)[![Cite with Zenodo](http://img.shields.io/badge/DOI-10.5281/zenodo.XXXXXXX-1073c8?labelColor=000000)](https://doi.org/10.5281/zenodo.XXXXXXX)
[![nf-test](https://img.shields.io/badge/unit_tests-nf--test-337ab7.svg)](https://www.nf-test.com)

[![Nextflow](https://img.shields.io/badge/version-%E2%89%A526.04.0-green?style=flat&logo=nextflow&logoColor=white&color=%230DC09D&link=https%3A%2F%2Fnextflow.io)](https://www.nextflow.io/)
[![nf-core template version](https://img.shields.io/badge/nf--core_template-3.3.2-green?style=flat&logo=nfcore&logoColor=white&color=%2324B064&link=https%3A%2F%2Fnf-co.re)](https://github.com/nf-core/tools/releases/tag/3.3.2)
[![run with conda](http://img.shields.io/badge/run%20with-conda-3EB049?labelColor=000000&logo=anaconda)](https://docs.conda.io/en/latest/)
[![run with docker](https://img.shields.io/badge/run%20with-docker-0db7ed?labelColor=000000&logo=docker)](https://www.docker.com/)
[![run with singularity](https://img.shields.io/badge/run%20with-singularity-1d355c.svg?labelColor=000000)](https://sylabs.io/docs/)
[![Launch on Seqera Platform](https://img.shields.io/badge/Launch%20%F0%9F%9A%80-Seqera%20Platform-%234256e7)](https://cloud.seqera.io/launch?pipeline=https://github.com/nf-core/cageseq)

## Introduction

**nf-core/cageseq** is a bioinformatics pipeline for Cap Analysis of Gene Expression (CAGE) sequencing data. It takes a samplesheet and FASTQ files as input, trims and aligns the reads, and then uses [CAGEr](https://bioconductor.org/packages/CAGEr/) and [CAGEfightR](https://bioconductor.org/packages/CAGEfightR/) to find transcription start sites (TSSs) at single-base resolution, cluster them into tag clusters and consensus clusters, and call enhancers. It produces genome browser tracks, tables, R objects and an HTML report of the analysis.

The pipeline has two halves that can be run together or separately, in the following modes:

- `fullpipeline`: from FASTQ files to the CAGEr report.
- `maponly`: the mapping half, from FASTQ files to strand-specific bigWig files (STAR) or BAM files (Bowtie 2).
- `cageronly`: the CAGEr half, from the bigWig or BAM files of an earlier run to the CAGEr report.

The pipeline is built using [Nextflow](https://www.nextflow.io), a workflow tool to run tasks across multiple compute infrastructures in a very portable manner. It uses Docker/Singularity containers making installation trivial and results highly reproducible. The current pipeline makes use of the existing [nf-core/modules](https://github.com/nf-core/modules) whenever possible.

> [!NOTE]
> In line with community standards, we are aiming to provide one container per process which makes it much easier to maintain and update software dependencies. Currently, the CAGEr processes are using a single shared container.
> Processes which can be used in other contexts are also planned to be submitted to and installed from [nf-core/modules](https://github.com/nf-core/modules) in order to make them available to all nf-core pipelines, and to everyone within the Nextflow community.

## Pipeline summary

Mapping half (`fullpipeline` and `maponly`):

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/cageseq_mapping-half_dark.svg">
  <img alt="nf-core/cageseq mapping half" src="docs/images/cageseq_mapping-half_light.svg">
</picture>

1. Merge re-sequenced FastQ files ([`cat`](http://www.linfo.org/cat.html)).
2. Raw read QC ([`FastQC`](https://www.bioinformatics.babraham.ac.uk/projects/fastqc/)).
3. Optional removal of reads that do not start with a G.
4. Adapter and quality trimming ([`Trim Galore!`](https://www.bioinformatics.babraham.ac.uk/projects/trim_galore/)).
5. Removal of the G added to the 5' end by the CAGE protocol, skipped with `--nogtrim` ([`Cutadapt`](https://cutadapt.readthedocs.io/)).
6. Prepare the reference: chromosome sizes from the genome FASTA file ([`SAMtools`](http://www.htslib.org/) faidx; with only `--index`, from the STAR index), and the aligner index from the FASTA file ([`STAR`](https://github.com/alexdobin/STAR) genomeGenerate, with the GTF file, or [`Bowtie 2`](http://bowtie-bio.sourceforge.net/bowtie2/index.shtml) bowtie2-build), skipped when an index is given with `--index`.
7. Choice of two aligners:
   1. [`STAR`](https://github.com/alexdobin/STAR) (default), with the splice junctions of the GTF file, also with `--index`; it also writes the number of read 5' ends per position and strand, of the uniquely mapped reads (`--unique_only false`, in either run mode, adds the multimapping reads); these are converted to bigWig ([`wigToBigWig`](http://hgdownload.soe.ucsc.edu/admin/exe/)).
   2. [`Bowtie 2`](http://bowtie-bio.sourceforge.net/bowtie2/index.shtml), with a mapping quality filter (MAPQ at least 20 by default; on read pairs, read 1 decides) and optional duplicate removal; in `maponly` runs, `--unique_only false` turns the filter off and keeps every aligned read once, at its primary alignment ([`SAMtools`](http://www.htslib.org/)).
8. Sort and index alignments, alignment statistics ([`SAMtools`](http://www.htslib.org/)).
9. Write the list of mapped files for the CAGEr half.
10. Present QC for raw reads, trimming and alignment ([`MultiQC`](http://multiqc.info/)).

CAGEr half (`fullpipeline` and `cageronly`):

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/cageseq_cager-half_dark.svg">
  <img alt="nf-core/cageseq CAGEr half" src="docs/images/cageseq_cager-half_light.svg">
</picture>

1. Prepare the reference: load a [`BSgenome`](https://bioconductor.org/packages/BSgenome/) package by its Bioconductor name or from a package file, or forge one from the genome sequence ([`BSgenomeForge`](https://bioconductor.org/packages/BSgenomeForge/)); build a transcript database from the GTF file ([`txdbmaker`](https://bioconductor.org/packages/txdbmaker/)).
2. Read the TSS signal into [`CAGEr`](https://bioconductor.org/packages/CAGEr/) (from BAM files, the alignments with MAPQ at least 20), annotate it and, with two or more samples, correlate the samples by raw tag counts.
3. Normalise the tag counts (power law TPM by default).
4. Call tag clusters in each sample and, with two or more samples, consensus clusters across samples; export genome browser tracks of the raw and normalised TSS signal (bigWig) and of the clusters (BED), and a table of the normalised TSS signal per consensus cluster and sample.
5. QC of TSSs and tag clusters: annotation by genomic region ([`ChIPseeker`](https://bioconductor.org/packages/ChIPseeker/)), dinucleotide frequencies and sequence logos; with two or more samples, also correlation of samples by normalised tag counts, PCA of samples, and a table of consensus cluster expression (TPM).
6. Call enhancers as sites of balanced bidirectional transcription ([`CAGEfightR`](https://bioconductor.org/packages/CAGEfightR/)), leaving out sites that overlap the consensus clusters (with one sample, the tag clusters); export them as a BED track and a table of enhancer expression per sample.
7. Render the HTML report ([`R Markdown`](https://rmarkdown.rstudio.com)).

## Usage

> [!NOTE]
> If you are new to Nextflow and nf-core, please refer to [this page](https://nf-co.re/docs/usage/installation) on how to set-up Nextflow.

First, prepare a samplesheet with your input data that looks as follows:

```csv title="samplesheet.csv"
sample,fastq_1,fastq_2,single_end
CONTROL_REP1,AEG588A1_S1_L002_R1_001.fastq.gz,,true
CONTROL_REP1,AEG588A1_S1_L003_R1_001.fastq.gz,,true
TREATED_REP1,AEG588A4_S4_L003_R1_001.fastq.gz,,true
```

Each row represents a fastq file (single-end) or a pair of fastq files (paired end). Rows with the same sample identifier are considered technical replicates and merged automatically.

Then put the parameters of the run in a params file:

```yaml title="params.yaml"
fullpipeline: true
input: "samplesheet.csv"
outdir: "results"
fasta: "genome.fa"
gtf: "genes.gtf"
bsgenome: "BSgenome.Hsapiens.UCSC.hg38"
```

Now, you can run the pipeline using:

```bash
nextflow run nf-core/cageseq \
   -profile <docker/singularity/.../institute> \
   -params-file params.yaml
```

The BSgenome package can be given by its Bioconductor name, as a package file, or be forged by the pipeline from the genome sequence. The run mode has to be chosen: exactly one of `fullpipeline`, `maponly` and `cageronly` is set to `true`. To run only the mapping half or only the CAGEr half, set `maponly: true` or `cageronly: true` instead of `fullpipeline: true`. An [example params file](docs/examples/params.yaml) runs the full pipeline on the test data.

> [!WARNING]
> Please provide pipeline parameters via the Nextflow `-params-file` option or the CLI. Custom config files including those provided by the `-c` Nextflow option can be used to provide any configuration _**except for parameters**_; see [docs](https://nf-co.re/docs/usage/getting_started/configuration#custom-configuration-files).

<!--
  Before the 2.0.0 release, switch the links to the usage, parameter and output documentation below back to the
  nf-co.re links of the nf-core template: https://nf-co.re/cageseq/usage, https://nf-co.re/cageseq/parameters and
  https://nf-co.re/cageseq/output. Until then those pages show release 1.0.2, so the links point to the files of the
  branch the reader is on.
-->

For more details and further functionality, please refer to the [usage documentation](docs/usage.md) and the [parameter documentation](docs/parameters.md).

## Pipeline output

<!-- Before the 2.0.0 release, switch this link back to https://nf-co.re/cageseq/output (see the note above). -->

For more details about the output files and reports, please refer to the
[output documentation](docs/output.md).

## Credits

nf-core/cageseq was originally written by Kevin Menden ([@KevinMenden](https://github.com/KevinMenden)), Tristan Kast ([@TrisKast](https://github.com/TrisKast)) and Matthias Hörtenhuber ([@mashehu](https://github.com/mashehu)).

Version 2, which adds the CAGEr and CAGEfightR analysis, the report and the three run modes, has been developed by Katalin Ferenc ([@ferenckata](https://github.com/ferenckata)), Sviatoslav Sidorov ([@sidorov-si](https://github.com/sidorov-si)), Pavel Nikitin ([@nikitin-p](https://github.com/nikitin-p)), Damir Baranasic ([@da-bar](https://github.com/da-bar)), Elena Gómez-Marín ([@ElenaGoMa](https://github.com/ElenaGoMa)), Xinchen Zou ([@Xinchen-github](https://github.com/Xinchen-github)), and Matthias Hörtenhuber ([@mashehu](https://github.com/mashehu)).

## Contributions and Support

If you would like to contribute to this pipeline, please see the [contributing guidelines](.github/CONTRIBUTING.md).

For further information or help, don't hesitate to get in touch on the [Slack `#cageseq` channel](https://nfcore.slack.com/channels/cageseq) (you can join with [this invite](https://nf-co.re/join/slack)).

## Citations

An extensive list of references for the tools used by the pipeline can be found in the [`CITATIONS.md`](CITATIONS.md) file.

This pipeline uses code and infrastructure developed and maintained by the [nf-core](https://nf-co.re) community, reused here under the [MIT license](https://github.com/nf-core/tools/blob/main/LICENSE).

You can cite the `nf-core` publication as follows:

> **The nf-core framework for community-curated bioinformatics pipelines.**
>
> Philip Ewels, Alexander Peltzer, Sven Fillinger, Harshil Patel, Johannes Alneberg, Andreas Wilm, Maxime Ulysse Garcia, Paolo Di Tommaso & Sven Nahnsen.
>
> _Nat Biotechnol._ 2020 Feb 13. doi: [10.1038/s41587-020-0439-x](https://dx.doi.org/10.1038/s41587-020-0439-x).
