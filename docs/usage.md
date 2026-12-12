# nf-core/cageseq: Usage

<!--
  Before the 2.0.0 release, restore the two lines of the nf-core template here:
    ## :warning: Please read this documentation on the nf-core website: [https://nf-co.re/cageseq/usage](https://nf-co.re/cageseq/usage)
    > _Documentation of pipeline parameters is generated automatically from the pipeline schema and can no longer be found in markdown files._
  and switch the link to parameters.md back to https://nf-co.re/cageseq/parameters. Until then the nf-co.re pages show release 1.0.2.
-->

This page describes the pipeline as it is on the branch you are reading it on. Every parameter, with its type, default and help text, is listed in the [parameter documentation](parameters.md), which is generated from the pipeline schema (`nextflow_schema.json`).

## Usage summary

### Requirements

The pipeline needs Nextflow 26.04.0 or later; an older Nextflow stops at the start. Nextflow itself runs in a Java virtual machine, whose memory can be limited with `NXF_OPTS='-Xms1g -Xmx4g'` in your environment (see [Nextflow memory requirements](#nextflow-memory-requirements)).

### A typical command

```bash
nextflow run nf-core/cageseq \
    -profile docker \
    --fullpipeline \
    --input ./samplesheet.csv \
    --fasta ./genome.fa \
    --gtf ./genes.gtf \
    --bsgenome BSgenome.Hsapiens.UCSC.hg38 \
    --outdir ./results
```

- `-profile docker`: run every step in a Docker container (see [Profiles](#profiles) below).
- `--fullpipeline`: the run mode; both halves run, from the reads to the CAGEr report.
- `--input`: the sample sheet that names the FASTQ files of each sample (see [Samplesheet input](#samplesheet-input)).
- `--fasta`: the genome sequence, from which the pipeline builds the STAR index and the chromosome sizes.
- `--gtf`: the gene annotation, for the splice junctions of STAR and the transcript database of the CAGEr half.
- `--bsgenome`: the BSgenome R package of the same genome, which CAGEr needs (see [BSgenome package](#bsgenome-package)).
- `--outdir`: the directory the results are written to.

The same parameters can be given in a YAML file with `-params-file params.yaml` (see [Running the pipeline](#running-the-pipeline)). Parameters have two hyphens; Nextflow's own options, such as `-profile`, have one.

### Mandatory options

A run that lacks a mandatory option stops at the start, before any task, with a message that names it.

- **Every run**: exactly one run mode, `--fullpipeline` (both halves), `--maponly` (reads to bigWig or BAM files) or `--cageronly` (bigWig or BAM files to the CAGEr report); and `--outdir`, the output directory.
- **Runs that map reads** (`fullpipeline`, `maponly`):
  - the reads: either `--input`, a sample sheet, or `--infolder`, a folder of FASTQ files, together with `--sample_name_fields`, the number of fields of the file name that make the sample name;
  - the reference: `--fasta`, the genome sequence, or `--index`, a prebuilt index of the aligner, or both.
- **`--gtf`**, the gene annotation: in every run except a `maponly` run with `--bowtie2`.
- **Runs of the CAGEr half** (`fullpipeline`, `cageronly`): a BSgenome package, either `--bsgenome` (a Bioconductor package name or a package file) or `--forgeseed` with `--sourcedir` (the pipeline forges the package from the genome sequence).
- **`cageronly` runs**: `--cager_sample_file`, the list of the bigWig or BAM files to read, for example the one a `maponly` run writes.

[Run modes](#run-modes) has these rules as a table.

### Profiles

`-profile` chooses one or more configuration profiles, separated by commas. The pipeline ships with these:

- software: `docker`, `singularity`, `apptainer`, `podman`, `shifter`, `charliecloud`, `conda` and `mamba`; `wave` together with one of the container profiles;
- `test`: a small run of the full pipeline on test data, for example `-profile test,docker --outdir ./results`;
- `arm`, `gpu`, `gitpod` and `debug`, for particular machines and for troubleshooting.

At the start of each run the pipeline also loads the institutional profiles of [nf-core/configs](https://github.com/nf-core/configs), so that `-profile <institution>` gives the settings of a cluster listed there. See [`-profile`](#-profile) for details.

### Further reading

- The [README](../README.md): what the pipeline does, step by step, with its schematics.
- [Output](output.md): the files a run writes.
- [Parameters](parameters.md): every parameter with its type, default and full description.
- The [nf-core usage documentation](https://nf-co.re/docs/usage/getting_started/introduction), including [configuration](https://nf-co.re/docs/usage/getting_started/configuration).
- The [Nextflow documentation](https://www.nextflow.io/docs/latest/).

## All parameters

The detailed description of every pipeline parameter is in the [parameter documentation](parameters.md), and below is a list of all parameters with brief descriptions.

### Run mode

| Parameter        | Default | Description                                                              |
| ---------------- | ------- | ------------------------------------------------------------------------ |
| `--fullpipeline` | `false` | Run both halves, from the reads to the CAGEr report.                     |
| `--maponly`      | `false` | Run the mapping half only, from the reads to bigWig or BAM files.        |
| `--cageronly`    | `false` | Run the CAGEr half only, from the files listed in `--cager_sample_file`. |

### Input and output

| Parameter              | Default | Description                                                                                     |
| ---------------------- | ------- | ----------------------------------------------------------------------------------------------- |
| `--input`              | not set | Sample sheet with the FASTQ files of each sample.                                               |
| `--infolder`           | not set | Folder of FASTQ files, read in place of a sample sheet.                                         |
| `--sample_name_fields` | not set | Number of underscore-separated fields of a file name in `--infolder` that form the sample name. |
| `--save_merged_fastq`  | `true`  | Save the FASTQ files concatenated per sample.                                                   |
| `--cager_sample_file`  | not set | CAGEr sample list of bigWig or BAM files, the input of a `cageronly` run.                       |
| `--outdir`             | not set | Output directory; required in every run.                                                        |

### Reference genome

| Parameter       | Default | Description                                                        |
| --------------- | ------- | ------------------------------------------------------------------ |
| `--fasta`       | not set | Genome FASTA file, for the aligner index and the chromosome sizes. |
| `--index`       | not set | Directory with a prebuilt STAR or Bowtie 2 index.                  |
| `--gtf`         | not set | Gene annotation in GTF format, for STAR and the CAGEr half.        |
| `--genome_name` | not set | Label for the reference; it does not change the results.           |

### BSgenome options

| Parameter     | Default | Description                                                                          |
| ------------- | ------- | ------------------------------------------------------------------------------------ |
| `--bsgenome`  | not set | BSgenome package for CAGEr: a Bioconductor package name or a `.tar.gz` package file. |
| `--forgeseed` | not set | Seed file for forging a BSgenome package; needs `--sourcedir`.                       |
| `--sourcedir` | not set | Directory with the sequence files that the seed file names, for forging.             |

### Read preprocessing

| Parameter             | Default | Description                                                                          |
| --------------------- | ------- | ------------------------------------------------------------------------------------ |
| `--remove_non_g`      | `false` | Remove the reads (or read pairs) whose read 1 does not start with a G.               |
| `--params_trimgalore` | empty   | Additional Trim Galore! options, as one string.                                      |
| `--nogtrim`           | `false` | Skip the removal of the G that CAGE adds at the 5' end of read 1; not for CAGE data. |

### Alignment

| Parameter        | Default | Description                                                                                                    |
| ---------------- | ------- | -------------------------------------------------------------------------------------------------------------- |
| `--bowtie2`      | `false` | Align with Bowtie 2 instead of STAR.                                                                           |
| `--unique_only`  | `true`  | STAR: count only uniquely mapped reads; Bowtie 2 in `maponly` runs: keep only alignments with MAPQ 20 or more. |
| `--dedup`        | `false` | Remove duplicate reads with `samtools markdup`; needs `--bowtie2`.                                             |
| `--dist`         | not set | Optical duplicate distance of `samtools markdup`; needs `--dedup`.                                             |
| `--seq_platform` | empty   | Sequencing platform, written to the read group (`PL`) of the STAR alignments.                                  |
| `--seq_center`   | empty   | Sequencing centre, written to the read group (`CN`) of the STAR alignments.                                    |

### CAGEr normalisation

| Parameter          | Default    | Description                                                                                             |
| ------------------ | ---------- | ------------------------------------------------------------------------------------------------------- |
| `--norm_method`    | `powerLaw` | Normalisation method: `powerLaw`, `simpleTpm` or `none`.                                                |
| `--norm_range_min` | `5`        | Lower end of the range of tag counts in which the power law is fitted.                                  |
| `--norm_range_max` | `10000`    | Upper end of that range.                                                                                |
| `--t_norm`         | `1000000`  | Total number of tags of the reference power-law distribution.                                           |
| `--alpha`          | not set    | Slope of the reference power-law distribution, with the opposite sign; fitted from the data if not set. |

### CAGEr tag clustering

| Parameter               | Default | Description                                                                                 |
| ----------------------- | ------- | ------------------------------------------------------------------------------------------- |
| `--ctss_thr`            | `1`     | A TSS is clustered only if its value is above this threshold in `--sample_num_thr` samples. |
| `--sample_num_thr`      | `1`     | Number of samples in which a TSS has to pass `--ctss_thr`.                                  |
| `--threshold_is_tpm`    | `true`  | `--ctss_thr` is in TPM (`true`) or in raw tag counts (`false`).                             |
| `--distclu_maxDist`     | `20`    | Maximum distance in bp between two TSSs of the same tag cluster.                            |
| `--keepSingletonsAbove` | `5`     | TPM from which a tag cluster of a single TSS is kept.                                       |
| `--iq_low`              | `0.1`   | Lower quantile of the interquantile range of a cluster.                                     |
| `--iq_high`             | `0.9`   | Upper quantile of the interquantile range of a cluster.                                     |

### CAGEr consensus clusters

| Parameter          | Default | Description                                                                     |
| ------------------ | ------- | ------------------------------------------------------------------------------- |
| `--consensus_thr`  | `2`     | TPM from which a tag cluster takes part in the consensus clusters.              |
| `--consensus_dist` | `100`   | Tag clusters closer than this many bp are merged into one consensus cluster.    |
| `--cons_full_span` | `false` | Merge the whole span of the tag clusters instead of their interquantile ranges. |

### CAGEr annotation and plots

| Parameter                      | Default | Description                                                                           |
| ------------------------------ | ------- | ------------------------------------------------------------------------------------- |
| `--corrplot_tagCountThreshold` | `1`     | A TSS enters the correlation of two samples if its value reaches this in one of them. |
| `--iqw_tpm_threshold`          | `3`     | Minimum TPM of the tag clusters shown in the interquantile width plot.                |
| `--tssregion_up`               | `-3000` | Upstream end of the promoter region for the ChIPseeker annotation.                    |
| `--tssregion_down`             | `3000`  | Downstream end of the promoter region for the ChIPseeker annotation.                  |
| `--tsslogo_upstream`           | `35`    | Number of bases upstream of the dominant TSS in the sequence logos.                   |
| `--sort_samples`               | `false` | Put the samples in natural order instead of the order of the input.                   |

### CAGEr enhancers

| Parameter              | Default | Description                                                                  |
| ---------------------- | ------- | ---------------------------------------------------------------------------- |
| `--cfBalanceThreshold` | `0.95`  | A site is bidirectional if its balance score is above this value.            |
| `--unexpressed`        | `0`     | A TSS counts as expressed in a sample if its TPM is above this value.        |
| `--minSamples`         | `1`     | Minimum number of samples in which an enhancer is expressed on both strands. |

### CAGEr report

| Parameter         | Default | Description                                                                         |
| ----------------- | ------- | ----------------------------------------------------------------------------------- |
| `--markdown_path` | not set | Own R Markdown template for the CAGEr report, in place of the bundled one (hidden). |

### nf-core generic options

| Parameter                        | Default                                                    | Description                                                                           |
| -------------------------------- | ---------------------------------------------------------- | ------------------------------------------------------------------------------------- |
| `--email`                        | not set                                                    | Email address for a summary when the run ends.                                        |
| `--email_on_fail`                | not set                                                    | Email address for a summary only when the run fails (hidden).                         |
| `--plaintext_email`              | `false`                                                    | Send the summary email as plain text instead of HTML (hidden).                        |
| `--max_multiqc_email_size`       | `25.MB`                                                    | Largest MultiQC report that is attached to the summary email (hidden).                |
| `--hook_url`                     | not set                                                    | Incoming hook URL of a messaging service, for a summary message (hidden).             |
| `--multiqc_title`                | not set                                                    | Title of the MultiQC report.                                                          |
| `--multiqc_config`               | not set                                                    | Own MultiQC configuration file (hidden).                                              |
| `--multiqc_logo`                 | not set                                                    | Own logo for the MultiQC report (hidden).                                             |
| `--multiqc_methods_description`  | not set                                                    | Own methods description for the MultiQC report.                                       |
| `--publish_dir_mode`             | `copy`                                                     | How results are put into the output directory, for example copied or linked (hidden). |
| `--monochrome_logs`              | `false`                                                    | Log without colours (hidden).                                                         |
| `--validate_params`              | `true`                                                     | Check the parameters and the sample sheet against the schema at the start (hidden).   |
| `--trace_report_suffix`          | date and time of the start                                 | Suffix of the file names of the trace, timeline, report and DAG files (hidden).       |
| `--pipelines_testdata_base_path` | `https://raw.githubusercontent.com/nf-core/test-datasets/` | Where the `test` profile finds its data (hidden).                                     |
| `--version`                      | `false`                                                    | Print the pipeline version and stop (hidden).                                         |
| `--help`                         | `false`                                                    | Print the help message and stop; with a parameter name, the help of that parameter.   |
| `--help_full`                    | `false`                                                    | Print the full help message, with the long description of each parameter, and stop.   |
| `--show_hidden`                  | `false`                                                    | Include the hidden parameters in the help message.                                    |

### nf-core institutional options

| Parameter                      | Default                                                    | Description                                                                                |
| ------------------------------ | ---------------------------------------------------------- | ------------------------------------------------------------------------------------------ |
| `--custom_config_version`      | `master`                                                   | Branch, tag or commit of nf-core/configs to load the institutional profiles from (hidden). |
| `--custom_config_base`         | `https://raw.githubusercontent.com/nf-core/configs/master` | Location of nf-core/configs, a URL or a local directory (hidden).                          |
| `--config_profile_name`        | not set                                                    | Name of the institutional profile, set by the profile (hidden).                            |
| `--config_profile_description` | not set                                                    | Description of the institutional profile, set by the profile (hidden).                     |
| `--config_profile_contact`     | not set                                                    | Contact person of the institutional profile, set by the profile (hidden).                  |
| `--config_profile_url`         | not set                                                    | Web page of the institutional profile, set by the profile (hidden).                        |

## Introduction

nf-core/cageseq has two halves. The **mapping half** takes CAGE reads in FASTQ format, trims them, aligns them to the reference genome and writes one pair of strand-specific bigWig files (STAR) or one BAM file (Bowtie 2) per sample, together with a sample list that describes these files. The **CAGEr half** reads the bigWig or BAM files into [CAGEr](https://bioconductor.org/packages/CAGEr/), normalises the tag counts, calls tag clusters, consensus clusters and enhancers, and renders an HTML report.

The [run mode](#run-modes) decides which half runs: both (`fullpipeline`), the mapping half only (`maponly`) or the CAGEr half only (`cageronly`). Every run has to name its mode.

The pipeline requires Nextflow 26.04.0 or later.

## Pipeline parameters

Please provide pipeline parameters via the Nextflow `-params-file` option or the CLI. Custom config files including those provided by the `-c` Nextflow option can be used to provide any configuration except for parameters; see [docs](https://nf-co.re/usage/configuration#custom-configuration-files).

Switches can be set in a params file (`maponly: true`) or on the command line, where `--maponly` and `--maponly true` switch an option on and `--unique_only false` switches one off.

## Run modes

The run mode is set with three boolean parameters, `fullpipeline`, `maponly` and `cageronly`. All three are `false` by default, and exactly one of them has to be set to `true`.

| Mode           | Parameter            | What runs                   | Reads from                |
| -------------- | -------------------- | --------------------------- | ------------------------- |
| `fullpipeline` | `fullpipeline: true` | mapping half and CAGEr half | `--input` or `--infolder` |
| `maponly`      | `maponly: true`      | mapping half                | `--input` or `--infolder` |
| `cageronly`    | `cageronly: true`    | CAGEr half                  | `--cager_sample_file`     |

```yaml title="params.yaml"
maponly: true
```

On the command line the same mode is chosen with `--maponly`.

If none of the three is true, or more than one, the run stops at the start, before any task, with a message that names the flags that are set, for example `Exactly one of the run mode flags --fullpipeline, --maponly and --cageronly has to be true, but --fullpipeline and --maponly are true.`

The parameters each mode needs:

| Parameter                                         | `fullpipeline` | `maponly`          | `cageronly`       |
| ------------------------------------------------- | -------------- | ------------------ | ----------------- |
| `--gtf`                                           | required       | required with STAR | required          |
| `--input` or `--infolder`                         | exactly one    | exactly one        | not used          |
| `--fasta` and/or `--index`                        | required       | required           | not used          |
| `--bsgenome`, or `--forgeseed` with `--sourcedir` | required       | ignored (warning)  | required          |
| `--cager_sample_file`                             | not allowed    | ignored (warning)  | required          |
| Read preprocessing and alignment options          | used           | used               | ignored (warning) |
| CAGEr options                                     | used           | ignored (warning)  | used              |

A `cageronly` or `maponly` run ignores the parameters of the half it does not run. If any of them is set to a value other than its default, the run prints one warning at the start that lists them, for example `The maponly mode does not use these parameters, which are set and are ignored in this run: --bsgenome, --ctss_thr.`, and carries on. In `cageronly` these are the parameters of the mapping half (`--input`, `--infolder`, `--sample_name_fields`, `--genome_name`, `--fasta`, `--index`, `--save_merged_fastq`, `--seq_platform`, `--seq_center`, `--remove_non_g`, `--params_trimgalore`, `--nogtrim`, `--bowtie2`, `--dedup`, `--dist`); in `maponly` they are `--cager_sample_file`, `--markdown_path`, the three BSgenome options and all [CAGEr options](#cager-options) except `--sort_samples`. `--cager_sample_file` in a `fullpipeline` run is an error and stops the run at the start, because the full pipeline writes that list itself. `--unique_only` has a warning of its own in `cageronly` and in a `fullpipeline` run with Bowtie 2 (see [Bowtie 2](#bowtie-2)).

## Samplesheet input

You will need to create a samplesheet with information about the samples you would like to analyse before running the mapping half of the pipeline. Use this parameter to specify its location. It has to be a comma-separated file with 4 columns, and a header row as shown in the examples below.

```bash
--input '[path to samplesheet file]'
```

```csv title="samplesheet.csv"
sample,fastq_1,fastq_2,single_end
S1,/path/to/fastq/S1.fastq.gz,,true
S2,/path/to/fastq/S2.fastq.gz,,true
```

| Column       | Description                                                                                                                                                                                                                                                                                |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `sample`     | Custom sample name. This entry will be identical for multiple sequencing libraries/runs from the same sample. See [Sample names](#sample-names) for the characters that are amended automatically.                                                                                         |
| `fastq_1`    | Full path or URL to the gzipped FastQ file for read 1. The file has to exist, and its name has to end in `.fastq.gz` or `.fq.gz` and must not contain spaces.                                                                                                                              |
| `fastq_2`    | Full path or URL to the gzipped FastQ file for read 2, with the same rules. Leave empty for single-end data; required when `single_end` is `false`.                                                                                                                                        |
| `single_end` | `true` for single-end data, `false` for paired-end data (upper or lower case). The column must be present and filled in every row. All samples of a run must have the same value: a sheet with both values stops the run at the start, with a message that names the samples of each kind. |

The columns are found by their names in the header row, so their order does not matter and additional columns are ignored. The sample sheet is validated at the start of the run against `assets/schema_input.json`. A sheet that does not fit stops the run before any task with a message that names the row and the column, for example `Entry 2: Missing required field(s): single_end`. The validation is skipped with `--validate_params false`.

Example sample sheets are provided with the pipeline for [single-end](examples/samplesheet_sacer_se.csv) and [paired-end](examples/samplesheet_sacer_pe.csv) data. The single-end example points to the pipeline test data and can be used as it is; the paired-end example contains placeholder paths.

### Multiple runs of the same sample

The `sample` identifiers have to be the same when you have re-sequenced the same sample more than once e.g. to increase sequencing depth, or when the sample was sequenced on several lanes. The pipeline will concatenate the raw reads before performing any downstream analysis. Below is an example for a paired-end sample sequenced across 2 lanes:

```csv title="samplesheet.csv"
sample,fastq_1,fastq_2,single_end
WT_REP1,/path/to/fastq/WT_REP1_L001_R1.fastq.gz,/path/to/fastq/WT_REP1_L001_R2.fastq.gz,false
WT_REP1,/path/to/fastq/WT_REP1_L002_R1.fastq.gz,/path/to/fastq/WT_REP1_L002_R2.fastq.gz,false
WT_REP2,/path/to/fastq/WT_REP2_L001_R1.fastq.gz,/path/to/fastq/WT_REP2_L001_R2.fastq.gz,false
```

The concatenated reads are saved in `cat_fastq/` unless `--save_merged_fastq false` is given.

### Sample names

Sample names end up as file names, column names and R identifiers, so a name must not contain spaces or hyphens and must not start with a digit. Names that break these rules are amended automatically, never rejected, and the pipeline prints one warning per amended name:

| In the name     | Amendment                 | Example            |
| --------------- | ------------------------- | ------------------ |
| Spaces          | replaced with underscores | `S 3` to `S_3`     |
| Hyphens         | replaced with underscores | `S-1` to `S_1`     |
| A leading digit | `Sample` is put in front  | `2S` to `Sample2S` |

The same rules apply to the sample names derived from the file names in `--infolder` (see later) and to the `id` and `new_name` columns of the CAGEr sample list (see later).

If two different names become the same name after the amendment (for example `S-1` and `S_1`, or `2S` and `Sample2S`), the run stops at the start with a message that names them, because their samples would otherwise be merged into one. Rename one of them. Names that are equal as given are not affected: rows of the same sample in a sample sheet, lanes of a sample in a folder and rows with the same `new_name` in a CAGEr sample list are merged on purpose.

### Sample order

The order of the samples in the CAGEr sample list, in the CAGEr object and in every report plot that does not cluster the samples is:

- with `--input`: the order of first appearance in the sample sheet;
- with `--infolder`: the natural order of the sample names (`S1`, `S2`, ..., `S10`);
- with `--cager_sample_file`: the order of the sample list.

`--sort_samples true` puts the samples in natural order instead. With `--infolder` (see below) the option changes nothing, and the pipeline prints a warning that it is ignored.

## Input folder

Instead of a sample sheet, the mapping half can read all FastQ files of a folder. The folder is searched recursively, so the files can be stored together or in per-sample subdirectories.

```bash
--infolder '[path to folder or folder of folders with FastQ files]' --sample_name_fields 1
```

`--input` and `--infolder` are alternatives: a `fullpipeline` or `maponly` run needs exactly one of them and stops at the start if both or neither are given. The `cageronly` mode reads neither.

The file names decide what is read and how the samples are named:

- Only files whose names end in `fastq.gz` or `fq.gz` and contain `_R1` or `_R2` (or `_1` or `_2`) are read. The two endings can be mixed in one folder, and the two files of a pair can end differently.
- If the folder contains any file with `_R2` (or `_2`) in its name, all samples are treated as paired-end, otherwise all as single-end. A folder in which some read 1 files have a read 2 file and others do not stops the run at the start, with a message that names the files of each kind by the part of their name before `_R1`/`_R2`.
- The sample name is taken from the part of the file name before `_R1`/`_R2` (or `_1`/`_2`). A lane token at the end of this part, `_L` followed by three digits as in the Illumina convention `<sample name>_<sample number>_L001_R1_001.fastq.gz`, is removed first. The rest is split at the underscores, and its first `--sample_name_fields` fields are the sample name, so the parameter is the number of underscore-separated fields of the sample name. A file name with fewer fields than that stops the run at the start, with a message that names the file.
- Files that give the same sample name are concatenated into one sample: in lane order (`L001`, `L002`, ...), then by file name.

| File name                     | `--sample_name_fields` | Sample name |
| ----------------------------- | ---------------------- | ----------- |
| `S1_R1.fastq.gz`              | 1                      | `S1`        |
| `S1_L001_R1.fastq.gz`         | 1                      | `S1`        |
| `S10_S6_L001_R1_001.fastq.gz` | 1                      | `S10`       |
| `WT_rep1_L001_R1.fastq.gz`    | 1                      | `WT`        |
| `WT_rep1_L001_R1.fastq.gz`    | 2                      | `WT_rep1`   |
| `WT_rep1_R1.fastq.gz`         | 2                      | `WT_rep1`   |
| `WT_rep1_L001_R1.fastq.gz`    | 3                      | run stops   |

`--sample_name_fields` has no default and has to be given whenever `--infolder` is used; without it the run stops at the start with a message that asks for it.

## CAGEr sample list

In the `cageronly` mode the CAGEr half starts from mapped data that are listed in a comma-separated sample list:

```bash
--cager_sample_file '[path to sample list file]'
```

The mapping half writes such a list to `<outdir>/cager_sample_list/cager_sample_list.csv`, so the list of a `maponly` (or full) run can be passed to a later `cageronly` run as it is. The list has one of two layouts, and its columns tell the pipeline which file type CAGEr reads: a `path` column means BAM files, the columns `path1` and `path2` mean bigWig files. There is no parameter for the file type.

BigWig files, two per sample:

```csv title="cager_sample_list.csv"
id,single_end,path1,path2,new_name
S1,true,/path/to/bigwig/S1.Signal.Unique.str1.out.wig.bw,/path/to/bigwig/S1.Signal.Unique.str2.out.wig.bw,S1
S2,true,/path/to/bigwig/S2.Signal.Unique.str1.out.wig.bw,/path/to/bigwig/S2.Signal.Unique.str2.out.wig.bw,S2
```

BAM files, one per sample:

```csv title="cager_sample_list.csv"
id,single_end,path,new_name
S1,true,/path/to/bam/S1_sorted.bam,S1
S2,true,/path/to/bam/S2_sorted.bam,S2
```

| Column           | Description                                                                                                                                                                                                                                                                                                             |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `id`             | Sample name. See [Sample names](#sample-names).                                                                                                                                                                                                                                                                         |
| `single_end`     | `true` or `false`, in lower case; another value stops the run at the start. All rows must have the same value; a list with both stops the run at the start. For BAM files, `true` makes CAGEr read them as single-end and any other value as paired-end; for bigWig files the value is not used otherwise.              |
| `path1`, `path2` | Full paths or URLs of the two bigWig files of the sample, one per strand, as STAR writes them: `path1` the `str1` file and `path2` the `str2` file. CAGEr is given the `str1` file and opens the second file by replacing `str1` with `str2` in its name, so both files have to be in the same place under those names. |
| `path`           | Full path or URL of the BAM file of the sample.                                                                                                                                                                                                                                                                         |
| `new_name`       | Name under which the sample appears in the results. Give it the value of `id` to keep the name. Rows with the same `new_name` are merged into one sample after they are read in. A row with an empty `new_name` is left out of the analysis.                                                                            |

The layout is checked at the start of the run. A list that has neither layout, mixes the two, or lacks the `id`, `single_end` or `new_name` column stops the run before any task, with a message that shows its header. The list is a plain comma-separated file, in the layout that the pipeline itself writes. The layout of earlier versions with both bigWig files of a sample in one bracketed `path` field (`[/path/to/a.str1.bw /path/to/a.str2.bw]`) is no longer read: it stops the run in the same way, with a message that shows the two layouts. To convert such a list, put the two files into the columns `path1` and `path2`, without brackets. `--bowtie2` has no effect in the `cageronly` mode. In the `fullpipeline` mode the file type follows from the aligner: bigWig files after STAR, BAM files after Bowtie 2. CAGEr counts only the alignments of the BAM files with a mapping quality of 20 or more, and for paired-end files only read 1 of properly paired reads (see [What CAGEr counts in BAM files](#what-cager-counts-in-bam-files)); the pipeline applies no other filter to BAM files from elsewhere.

An [example sample list](examples/samplesheet_cager.csv) for the pipeline test data is provided with the pipeline.

For bigWig files that were not listed by the pipeline, the script `bin/sample_list_from_bigwig_list.py` writes a sample list (`sample_list.csv`) from a text file with one bigWig path per line. The sample name is the part of the file name before `.Signal.`; `--delimiter` and `--field` remove a leading part of it.

```bash
ls /path/to/bigwig_folder/*.bw > bigwigs.txt
bin/sample_list_from_bigwig_list.py --filepath bigwigs.txt --singleend true
```

A `cageronly` run writes the list it read to `<outdir>/cager_sample_list/cager_sample_list_cageronly.csv`. That copy contains the file names without their directories and cannot be used as an input.

## Reference genome files

| Parameter        | Description                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `--fasta`        | Genome FASTA file. Used to build the STAR or Bowtie 2 index when `--index` is not given, and to obtain the chromosome sizes.                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `--index`        | Directory with a prebuilt index for the aligner in use: a STAR index by default, a Bowtie 2 index with `--bowtie2`. The pipeline checks the kind of index at the start and stops if it does not fit the aligner, saying which kind it found. A STAR index has to have its files (`Genome`, `SA`, `SAindex`, `genomeParameters.txt`) directly in the directory; the `*.bt2` files of a Bowtie 2 index may also be in a subdirectory. With a STAR index and no `--fasta`, the chromosome sizes are read from `chrNameLength.txt` in the index directory. |
| `--gtf`          | Gene annotation in GTF format. STAR uses it for the splice junctions, and the CAGEr half builds from it the transcript database (TxDb) for the annotation of TSSs, tag clusters and enhancers. Required, except in a `maponly` run with `--bowtie2`, which does not read it.                                                                                                                                                                                                                                                                           |
| `--genome_name`  | Label for the reference. Optional; it has no effect on the results.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| `--seq_platform` | Sequencing platform, for example `--seq_platform illumina`. It is written to the read group of the STAR alignments (`PL`) and has no other effect. Empty by default, and then no `PL` field is written. Must not contain a single quote or a tab. Not used by Bowtie 2.                                                                                                                                                                                                                                                                                |
| `--seq_center`   | Name of the sequencing centre, for example `--seq_center MRC_LMS`. It is written to the read group of the STAR alignments (`CN`). Empty by default, and then no `CN` field is written. The name must not contain a single quote or a tab. Not used by Bowtie 2.                                                                                                                                                                                                                                                                                        |

At least one of `--fasta` and `--index` has to be given for the mapping half; both can be given together. The index built by the pipeline is saved in `star_genomegenerate/star/` (STAR) or `bowtie2_build/` (Bowtie 2) and can be passed to later runs with `--index`, giving that directory.

## BSgenome package

CAGEr needs the reference genome as a [BSgenome](https://bioconductor.org/packages/BSgenome/) R package. There are three ways to provide it, and exactly one has to be chosen:

1. **A package from Bioconductor**, by name. The package is installed from Bioconductor inside the CAGEr tasks, so these tasks need internet access.

   ```bash
   --bsgenome BSgenome.Hsapiens.UCSC.hg38
   ```

2. **A package file**, built earlier. A value of `--bsgenome` that ends in `.tar.gz` is read as a source package file. The part of the file name before the first underscore has to be the package name.

   ```bash
   --bsgenome /path/to/BSgenome.sacCer3ChrIII.Test.sacCer3ChrIII_1.0.tar.gz
   ```

3. **A package forged by the pipeline** from the genome sequence, for genomes without a Bioconductor package. `--forgeseed` is a BSgenome [seed file](https://bioconductor.org/packages/release/bioc/vignettes/BSgenomeForge/inst/doc/AdvancedBSgenomeForge.pdf) and `--sourcedir` the directory with the sequence files that the seed file names (one FASTA file per chromosome, or one 2bit file).

   ```bash
   --forgeseed /path/to/BSgenome.sacCer3ChrIII.Test.sacCer3ChrIII-seed --sourcedir /path/to/seq_dir
   ```

   The forged package is saved in `<outdir>/bsgenome/` and can be reused in later runs through `--bsgenome` (route 2), which saves the forging step.

The chromosome names of the BSgenome package have to be the same as in the FASTA and GTF files.

In the `fullpipeline` and `cageronly` modes the pipeline checks at the start that either `--bsgenome` or both `--forgeseed` and `--sourcedir` are given, and that the two routes are not mixed; otherwise the run stops before any task. The `maponly` mode does not use a BSgenome package: none of the three options is needed there, and one that is given is listed in the warning about [ignored parameters](#run-modes).

## Read preprocessing options

The mapping half processes the reads of each sample in this order:

1. The FastQ files of the sample are concatenated (`cat_fastq/`; `--save_merged_fastq false` stops them from being saved).
2. [FastQC](https://www.bioinformatics.babraham.ac.uk/projects/fastqc/) is run on the raw reads.
3. With `--remove_non_g true`, reads (or read pairs) whose read 1 does not start with a G are removed. CAGE protocols add a G at the 5' end of most reads, so this keeps only reads with that signature. Off by default.
4. [Trim Galore!](https://www.bioinformatics.babraham.ac.uk/projects/trim_galore/) trims adapters and low-quality bases and runs FastQC on the trimmed reads. Additional Trim Galore! options can be given as one string, for example `--params_trimgalore '--length 25'`.
5. [Cutadapt](https://cutadapt.readthedocs.io/) removes one G from the 5' end of read 1 if it is there (`-g ^G -e 0`). `--nogtrim true` skips this step.

`--nogtrim true` is not meant for CAGE data. CAGE adds a G at the 5' end of most reads (the cap is reverse-transcribed into an extra C on the cDNA), and step 5 removes it. Nothing later in the pipeline does: the CAGEr half reads the BAM or bigWig files with CAGEr's `removeFirstG` and `correctSystematicG` switched off, and a bigWig file holds no read sequence to correct. So with `--nogtrim true` the TSS of every read that starts with the added G is placed 1 bp upstream of the true TSS (in the paired-end test data, 85 % of the reads). The option is for CAGE-like data without the added G, for example CAGEscan reads clipped with `--params_trimgalore` (see the example below). A run with `--nogtrim true` prints a warning at the start.

## Alignment options

### STAR (default)

Reads are aligned with [STAR](https://github.com/alexdobin/STAR) using `--alignEndsType Extend5pOfRead1`, which forces the 5' end of read 1, the position of the TSS, to be aligned. STAR writes a coordinate-sorted BAM file and strand-specific wiggle files with the number of read 5' ends per position (`--outWigType wiggle read1_5p`, not normalised). The wiggle files are converted to bigWig and passed to CAGEr.

By default only uniquely mapped reads are counted (`Signal.Unique` files). With `--unique_only false` the counts of uniquely and multiply mapped reads are used (`Signal.UniqueMultiple` files). STAR divides the count of a multiply mapped read between its alignments, so these files contain non-integer counts. The number of alignments allowed per read is the STAR default (10); it and the other STAR options are set in `conf/modules.config`. With Bowtie 2 the option chooses between a mapping quality filter and none; see [Bowtie 2](#bowtie-2).

### Bowtie 2

`--bowtie2 true` aligns the reads with [Bowtie 2](http://bowtie-bio.sourceforge.net/bowtie2/index.shtml) in end-to-end mode instead. Bowtie 2 reports one alignment per read (its best; among equally good ones, one it chooses), and the sorted BAM files are passed to CAGEr, which reads BAM files more slowly than bigWig files. Bowtie 2 does not align reads across splice junctions.

`--unique_only` decides which alignments are kept, and it acts differently from STAR. On the Bowtie 2 route its value is used only in a `maponly` run:

- `--unique_only true` (the default):
  - single-end reads: the alignments with a mapping quality (MAPQ) of 20 or more (`samtools view -q 20`);
  - paired-end reads: the read pairs whose read 1 has a MAPQ of 20 or more, both mates, whatever the MAPQ of read 2; the other pairs are dropped, both mates (the read-1 pair rule: `samtools collate`, then `bin/read1_pair_filter.awk`). No mate is kept without the other, and secondary and supplementary records are not kept.

  This is a filter on MAPQ, not a test for a second alignment. Bowtie 2's MAPQ falls when a second alignment scores close to the best one and also when the best alignment scores close to the lowest score Bowtie 2 accepts (a read with many mismatches), so the filter removes both multi-mapped reads and reads with a poor single alignment. With STAR, `true` keeps the uniquely mapped reads whatever their quality.

- `--unique_only false`: every aligned read once, at the alignment Bowtie 2 reports (`samtools view -F 0x904`: no unmapped, secondary or supplementary records), with no MAPQ filter. A read with several equally good alignments sits at one of them, chosen by Bowtie 2, and counts fully there. With STAR, `false` divides such a read between its alignments instead. For paired-end reads the filter judges each record, so a pair whose mate is unaligned keeps only its aligned mate.

In a `fullpipeline` run with Bowtie 2 the filter of `true` is always applied, because CAGEr counts only alignments with MAPQ 20 or more in any case (see below). If `--unique_only` is given in such a run, with either value, a warning at the start says that its value is not used. In a `cageronly` run `--unique_only` is not used either, and a warning says so when it is given: BAM files in the CAGEr sample list are read with CAGEr's own MAPQ threshold of 20, and bigWig files hold a signal that is not filtered for uniqueness, because it is not an alignment.

For paired-end reads Bowtie 2 gives each mate the mapping quality of the pair, so a mate whose own best alignment is tied can still have a high MAPQ when its partner places the pair uniquely.

#### What CAGEr counts in BAM files

The CAGEr half reads BAM files with `getCTSS()` of CAGEr 2.19.2 (`bin/cager_readin.R`, with `mappingQualityThreshold = 20`), which counts one TSS per record it keeps, at the 5' end of the read:

- paired-end BAM files: read 1 only, and only when the pair is properly paired (flag `0x2`) and read 1 has a MAPQ of at least 20; read 2 is not read. Secondary and supplementary records of read 1 are counted too (Bowtie 2 in the pipeline's settings writes none);
- single-end BAM files: every mapped record with a MAPQ of at least 20, secondary and supplementary records included;
- in both, the mean base quality of the read must be at least 10.

So a pair that the read-1 pair rule keeps in the published BAM file is not counted by CAGEr when it is not a proper pair: for Bowtie 2, among other cases, when the fragment is longer than its maximum fragment length (`-X`, 500 bp by default), when the mates point away from each other, or when the mate is unaligned or on another chromosome. A CAGEr library size can therefore be smaller than the number of read 1 records in the BAM file. For example, in 500 000 read pairs of one paired-end CAGE sample of yeast (SRR27506805) aligned to the whole genome with Bowtie 2 during the development of the pipeline, 326 001 read 1 records had a MAPQ of 20 or more, 246 589 of them in proper pairs, and CAGEr counted 246 589. On the STAR route CAGEr reads bigWig files, and none of this applies: which reads are counted is decided by `--unique_only` through the STAR signal files.

The filters are set in `conf/modules.config`: inside the alignment step (`ext.args2` of `BOWTIE2_ALIGN`, passed to `samtools view`) and in a separate step (`SAMTOOLS_VIEW_MAPQ`). For single-end reads both apply `-q 20` (or `-F 0x904`), and the stricter decides: changing only `ext.args2` of `BOWTIE2_ALIGN` to a threshold below 20 has no effect, because `SAMTOOLS_VIEW_MAPQ` still removes everything below 20. For paired-end reads with the filter on, `BOWTIE2_ALIGN` writes every record (`-b`) and the read-1 pair rule in `SAMTOOLS_VIEW_MAPQ` uses a fixed threshold of 20. A lower threshold changes only the published BAM files of a `maponly` run: CAGEr counts only alignments with MAPQ 20 or more in any case. To lower it for single-end reads in a `maponly` run, change both steps:

```groovy
process {
    withName: 'BOWTIE2_ALIGN' {
        ext.args2 = '-b -q 10'
    }
    withName: 'SAMTOOLS_VIEW_MAPQ' {
        ext.args = '-q 10'
    }
}
```

### Duplicate removal

`--dedup true` removes duplicate reads with `samtools markdup -r` after the alignment. It is available with Bowtie 2 only: `--dedup true` without `--bowtie2 true` stops the run at the start. `--dist <integer>` sets the optical duplicate distance (`samtools markdup -d`) and requires `--dedup true`. It has to be 1 or greater.

CAGE reads that start at the same position are expected for a strongly used TSS, so removing duplicates is generally not recommended for CAGE data.

## CAGEr options

All options of the CAGEr half have defaults. The CAGEr report prints the value of each option next to the plot it affects.

### Normalisation

| Parameter          | Default    | Description                                                                                                                                                                                                                                                                                                                                                         |
| ------------------ | ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `--norm_method`    | `powerLaw` | Normalisation method of `CAGEr::normalizeTagCount`: `powerLaw` (normalisation to a reference power-law distribution), `simpleTpm` (tags per million of each sample) or `none` (no normalisation: every later step uses the raw tag counts, and the thresholds given in TPM are applied to raw tag counts). The four parameters below are used with `powerLaw` only. |
| `--norm_range_min` | `5`        | Lower end of the range of tag counts in which the power-law distribution is fitted.                                                                                                                                                                                                                                                                                 |
| `--norm_range_max` | `10000`    | Upper end of that range; must be larger than `--norm_range_min`, or a `powerLaw` run stops at the start.                                                                                                                                                                                                                                                            |
| `--t_norm`         | `1000000`  | Total number of tags of the reference power-law distribution. One million gives normalised values in tags per million (TPM).                                                                                                                                                                                                                                        |
| `--alpha`          | not set    | Slope of the reference power-law distribution, taken with the opposite sign (a number, for example `--alpha 1.2`). If not set, the median of the per-sample fitted values is used. A value below 1.05 is replaced by 1.05.                                                                                                                                          |

The schema checks these values at the start of the run: a `--norm_method` other than the three above, or a value outside the stated range of another option, stops the run before any task.

### Tag clustering

| Parameter               | Default | Description                                                                                                                                                                                  |
| ----------------------- | ------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `--ctss_thr`            | `1`     | Threshold for the low-expression filter before clustering. A TSS is kept if its value is strictly greater than `ctss_thr` in at least `sample_num_thr` samples.                              |
| `--sample_num_thr`      | `1`     | Number of samples in which `ctss_thr` has to be exceeded, 1 or greater. If it is larger than the number of samples, all samples are required, and the run says so in a warning at the start. |
| `--threshold_is_tpm`    | `true`  | Whether `ctss_thr` is in normalised TPM (`true`) or in raw tag counts (`false`).                                                                                                             |
| `--distclu_maxDist`     | `20`    | Maximum distance in bp between two TSSs of the same tag cluster (`CAGEr::distclu`).                                                                                                          |
| `--keepSingletonsAbove` | `5`     | TPM at or above which a tag cluster that consists of a single TSS is kept. May be a fraction.                                                                                                |
| `--iq_low`              | `0.1`   | Lower quantile of the interquantile range of a tag cluster, between 0 and 1.                                                                                                                 |
| `--iq_high`             | `0.9`   | Upper quantile of the interquantile range of a tag cluster, between 0 and 1; must be larger than `--iq_low`, or the run stops at the start.                                                  |

### Consensus clusters

| Parameter          | Default | Description                                                                                                                                                                                              |
| ------------------ | ------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `--consensus_thr`  | `2`     | Tag clusters with an expression of at least this many TPM define the consensus clusters (may be a fraction). It does not filter the TSSs that make up the expression of a consensus cluster (see below). |
| `--consensus_dist` | `100`   | Tag clusters (or their interquantile ranges) that overlap or are separated by a gap shorter than this many bp are merged into one consensus cluster.                                                     |
| `--cons_full_span` | `false` | With `false`, the interquantile ranges of the tag clusters (`iq_low` to `iq_high`) are aggregated. With `true`, the whole span of the tag clusters is aggregated.                                        |

The expression of a consensus cluster in a sample is the sum of the expression, in that sample, of all its TSSs that pass the filter applied before tag clustering (more than `--ctss_thr` in at least `--sample_num_thr` samples), as in CAGEr 2.19.2's `aggregateTagClusters()`.

With one sample the pipeline does not do consensus clustering, because CAGEr 2.19.2's `aggregateTagClusters()` stops with an error on an object with one sample (`The expression data must match the CAGEexp object, with samples in the same order.`). Everything made from the consensus clusters is skipped with it, and enhancer calling uses the tag clusters of the sample in their place (see [Enhancers](#enhancers)); a warning at the start of the run and the CAGEr report say so. The files that are then not written are listed under [CAGEr report](output.md#cager-report) in the output documentation.

### Annotation and plots

| Parameter                      | Default | Description                                                                                                                                                                 |
| ------------------------------ | ------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `--corrplot_tagCountThreshold` | `1`     | A TSS enters the correlation between two samples if its value reaches this threshold in at least one of the two. Used for raw and for normalised values. May be a fraction. |
| `--iqw_tpm_threshold`          | `3`     | Minimum TPM of the tag clusters shown in the interquantile width plot. May be a fraction.                                                                                   |
| `--tssregion_up`               | `-3000` | Upstream end of the promoter region around annotated TSSs for the ChIPseeker annotation of tag clusters and enhancers. Zero or negative.                                    |
| `--tssregion_down`             | `3000`  | Downstream end of that region. Zero or positive.                                                                                                                            |
| `--tsslogo_upstream`           | `35`    | Number of bases upstream of the dominant TSS in the TSS sequence logos.                                                                                                     |
| `--sort_samples`               | `false` | See [Sample order](#sample-order).                                                                                                                                          |

### Enhancers

Enhancers are called with [CAGEfightR](https://bioconductor.org/packages/CAGEfightR/) as sites of balanced bidirectional transcription that do not overlap a promoter. With two or more samples the promoters are the consensus clusters. With one sample, for which the pipeline does not do consensus clustering, they are the tag clusters of that sample; the task log of `CAGEFIGHTR_ENHANCER_CALLING` and the CAGEr report say which set was used. The PCA of samples based on enhancer expression needs two or more samples and is skipped with one.

| Parameter              | Default | Description                                                                                                   |
| ---------------------- | ------- | ------------------------------------------------------------------------------------------------------------- |
| `--cfBalanceThreshold` | `0.95`  | A site is bidirectional if its balance score is strictly greater than this value, which lies between 0 and 1. |
| `--unexpressed`        | `0`     | A TSS counts as expressed in a sample if its TPM is strictly greater than this value.                         |
| `--minSamples`         | `1`     | Minimum number of samples in which an enhancer has expressed TSSs on both strands.                            |

### Report

`--markdown_path` (hidden, not set by default) replaces the R Markdown template of the CAGEr report, `assets/cager_report.Rmd`, with a customised one. The report file takes the name of the template: `cager/cager_report.html` with the bundled template, `cager/<template name>.html` with another. The template is rendered in a directory that holds the plot files (`*.rds`) of the CAGEr steps, and it gets the CAGEr parameters as R variables and the sample names, in the order of the CAGEr object, as the character vector `sample_labels`; it gets no CAGEr object.

## Running the pipeline

The typical command for running the full pipeline is as follows:

```bash
nextflow run nf-core/cageseq \
    --fullpipeline \
    --input ./samplesheet.csv \
    --outdir ./results \
    --fasta ./genome.fa \
    --gtf ./genes.gtf \
    --bsgenome BSgenome.Hsapiens.UCSC.hg38 \
    -profile docker
```

This will launch the pipeline with the `docker` configuration profile. See below for more information about profiles.

Note that the pipeline will create the following files in your working directory:

```bash
work                # Directory containing the nextflow working files
<OUTDIR>            # Finished results in specified location (defined with --outdir)
.nextflow_log       # Log file from Nextflow
# Other nextflow hidden files, eg. history of pipeline runs and old logs.
```

`--outdir` has no default and has to be given in every run; a run without it stops at the start.

Give each run its own output directory. A run writes into the directory without looking at what is already there: it overwrites, without a message, every file of an earlier run that it writes again, and leaves the other files as they are. The directory then mixes the results of two runs, for example the alignments of a sample that the second run no longer has, next to a MultiQC report that does not mention it. Two cases matter in particular:

- **The CAGEr sample list.** A `maponly` or `fullpipeline` run writes `<outdir>/cager_sample_list/cager_sample_list.csv` only when every sample has been mapped. A run that stops earlier writes no list, so in a directory used before, the list of the earlier run stays in place, and a later `cageronly` run given that list reads the earlier run's files.
- **A `cageronly` run on the list of a `maponly` run.** It may use the same directory as the `maponly` run (the examples below use separate ones): it writes its own list under another name (`cager_sample_list_cageronly.csv`), so the `maponly` list stays as it was. Its MultiQC report (`multiqc/multiqc_report.html` and `multiqc/multiqc_data/`) and its versions file (`pipeline_info/cageseq_software_mqc_versions.yml`), however, replace those of the `maponly` run.

If you wish to repeatedly use the same parameters for multiple runs, rather than specifying each flag in the command, you can specify these in a params file.

Pipeline settings can be provided in a `yaml` or `json` file via `-params-file <file>`.

:::warning
Do not use `-c <file>` to specify parameters as this will result in errors. Custom config files specified with `-c` must only be used for [tuning process resource specifications](https://nf-co.re/docs/usage/configuration#tuning-workflow-resources), other infrastructural tweaks (such as output directories), or module arguments (args).
:::

The above pipeline run specified with a params file in yaml format:

```bash
nextflow run nf-core/cageseq -profile docker -params-file params.yaml
```

with `params.yaml` containing:

```yaml title="params.yaml"
fullpipeline: true
input: "./samplesheet.csv"
outdir: "./results/"
fasta: "./genome.fa"
gtf: "./genes.gtf"
bsgenome: "BSgenome.Hsapiens.UCSC.hg38"
```

A `maponly` run, here with Bowtie 2:

```yaml title="params.yaml"
maponly: true
input: "./samplesheet.csv"
outdir: "./results_maponly"
fasta: "./genome.fa"
bowtie2: true
```

A `cageronly` run on the sample list written by a `maponly` run with STAR:

```yaml title="params.yaml"
cageronly: true
cager_sample_file: "./results_maponly/cager_sample_list/cager_sample_list.csv"
outdir: "./results_cageronly"
gtf: "./genes.gtf"
bsgenome: "BSgenome.Hsapiens.UCSC.hg38"
```

CAGEscan libraries, which need 9 nt removed from the 5' end of read 1 and 6 nt from the 5' end of read 2 and no separate G trimming ([Bertin et al., 2017](https://doi.org/10.1038/sdata.2017.147)):

```yaml title="params.yaml"
fullpipeline: true
input: "./samplesheet.csv"
outdir: "./results"
index: "./star_index/"
gtf: "./genes.gtf"
bsgenome: "BSgenome.Hsapiens.NCBI.T2T.CHM13v2.0"
params_trimgalore: "--clip_R1 9 --clip_R2 6"
nogtrim: true
```

A complete [example params file](examples/params.yaml) that runs the full pipeline on the test data is provided with the pipeline.

You can also generate such `YAML`/`JSON` files via [nf-core/launch](https://nf-co.re/launch).

### Updating the pipeline

When you run the above command, Nextflow automatically pulls the pipeline code from GitHub and stores it as a cached version. When running the pipeline after this, it will always use the cached version if available - even if the pipeline has been updated since. To make sure that you're running the latest version of the pipeline, make sure that you regularly update the cached version of the pipeline:

```bash
nextflow pull nf-core/cageseq
```

### Reproducibility

It is a good idea to specify the pipeline version when running the pipeline on your data. This ensures that a specific version of the pipeline code and software are used when you run your pipeline. If you keep using the same tag, you'll be running the same version of the pipeline, even if there have been changes to the code since.

First, go to the [nf-core/cageseq releases page](https://github.com/nf-core/cageseq/releases) and find the latest pipeline version - numeric only (eg. `1.0.2`). Then specify this when running the pipeline with `-r` (one hyphen) - eg. `-r 1.0.2`. Of course, you can switch to another version by changing the number after the `-r` flag.

This version number will be logged in reports when you run the pipeline, so that you'll know what you used when you look back in the future. For example, at the bottom of the MultiQC reports.

To further assist in reproducibility, you can use share and reuse [parameter files](#running-the-pipeline) to repeat pipeline runs with the same settings without having to write out a command with every single parameter.

:::tip
If you wish to share such profile (such as upload as supplementary material for academic publications), make sure to NOT include cluster specific paths to files, nor institutional specific profiles.
:::

## Core Nextflow arguments

:::note
These options are part of Nextflow and use a _single_ hyphen (pipeline parameters use a double-hyphen)
:::

### `-profile`

Use this parameter to choose a configuration profile. Profiles can give configuration presets for different compute environments.

Several generic profiles are bundled with the pipeline which instruct the pipeline to use software packaged using different methods (Docker, Singularity, Podman, Shifter, Charliecloud, Apptainer, Conda) - see below.

:::info
We highly recommend the use of Docker or Singularity containers for full pipeline reproducibility, however when this is not possible, Conda is also supported.
:::

The pipeline also dynamically loads configurations from [https://github.com/nf-core/configs](https://github.com/nf-core/configs) when it runs, making multiple config profiles for various institutional clusters available at run time. For more information and to see if your system is supported, please see the [nf-core/configs documentation](https://github.com/nf-core/configs#documentation).

Note that multiple profiles can be loaded, for example: `-profile test,docker` - the order of arguments is important!
They are loaded in sequence, so later profiles can overwrite earlier profiles.

If `-profile` is not specified, the pipeline will run locally and expect all software to be installed and available on the `PATH`. This is _not_ recommended, since it can lead to different results on different machines dependent on the computer environment.

- `test`
  - A profile with a complete configuration for automated testing. It runs the full pipeline on a small test dataset from nf-core/test-datasets (two single-end samples, chromosome III of yeast) and needs no other parameter than `--outdir`: `nextflow run nf-core/cageseq -profile test,docker --outdir <OUTDIR>`. The run takes a few minutes and needs internet access.
- `docker`
  - A generic configuration profile to be used with [Docker](https://docker.com/)
- `singularity`
  - A generic configuration profile to be used with [Singularity](https://sylabs.io/docs/). If the environment variable `APPTAINER_TMPDIR` is set, that directory is mounted as `/tmp` in every task.
- `podman`
  - A generic configuration profile to be used with [Podman](https://podman.io/)
- `shifter`
  - A generic configuration profile to be used with [Shifter](https://nersc.gitlab.io/development/shifter/how-to-use/)
- `charliecloud`
  - A generic configuration profile to be used with [Charliecloud](https://hpc.github.io/charliecloud/)
- `apptainer`
  - A generic configuration profile to be used with [Apptainer](https://apptainer.org/)
- `wave`
  - A generic configuration profile to enable [Wave](https://seqera.io/wave/) containers. Use together with one of the above (requires Nextflow `24.03.0-edge` or later).
- `conda`
  - A generic configuration profile to be used with [Conda](https://conda.io/docs/). Please only use Conda as a last resort i.e. when it's not possible to run the pipeline with Docker, Singularity, Podman, Shifter, Charliecloud, or Apptainer. The CAGEr steps of this pipeline and the local steps `READ_REMOVAL`, `RELATIVISATION`, `WRITE_SAMPLE_LIST` and `SAMTOOLS_DEDUP` are provided as containers only.

### `-resume`

Specify this when restarting a pipeline. Nextflow will use cached results from any pipeline steps where the inputs are the same, continuing from where it got to previously. For input to be considered the same, not only the names must be identical but the files' contents as well. For more info about this parameter, see [this blog post](https://www.nextflow.io/blog/2019/demystifying-nextflow-resume.html).

You can also supply a run name to resume a specific run: `-resume [run-name]`. Use the `nextflow log` command to show previous run names.

### `-c`

Specify the path to a specific config file (this is a core Nextflow command). See the [nf-core website documentation](https://nf-co.re/usage/configuration) for more information.

## Custom configuration

### Resource requests

Whilst the default requirements set within the pipeline will hopefully work for most people and with most input data, you may find that you want to customise the compute resources that the pipeline requests. Each step in the pipeline has a default set of requirements for number of CPUs, memory and time. For most of the pipeline steps, if the job exits with any of the error codes specified [here](https://github.com/nf-core/rnaseq/blob/4c27ef5610c87db00c3c5a3eed10b1d161abf575/conf/base.config#L18) it will automatically be resubmitted with higher resources request (2 x original). If it still fails after the second attempt then the pipeline execution is stopped.

Three of the CAGEr steps (`CAGER_TAG_QC`, `CAGER_PROCESSING` and `CAGEFIGHTR_ENHANCER_CALLING`) are given a time limit of 160 hours, and `CAGER_PROCESSING` passes its number of CPUs to CAGEr, which then computes the tag cluster quantiles on several cores. The pipeline does not limit how many tasks run at the same time; that is left to the executor. On a single machine shared with others, cap the total in a custom config file given with `-c`, for example `executor { cpus = 64; memory = 380.GB }`, so that the tasks together stay within the CPUs and memory you may use.

To change the resource requests, please see the [max resources](https://nf-co.re/docs/usage/configuration#max-resources) and [tuning workflow resources](https://nf-co.re/docs/usage/configuration#tuning-workflow-resources) section of the nf-core website.

### Custom Containers

In some cases, you may wish to change the container or conda environment used by a pipeline steps for a particular tool. By default, nf-core pipelines use containers and software from the [biocontainers](https://biocontainers.pro/) or [bioconda](https://bioconda.github.io/) projects. However, in some cases the pipeline specified version maybe out of date.

To use a different container from the default container or conda environment specified in a pipeline, please see the [updating tool versions](https://nf-co.re/docs/usage/configuration#updating-tool-versions) section of the nf-core website.

### Custom Tool Arguments

A pipeline might not always support every possible argument or option of a particular tool used in pipeline. Fortunately, nf-core pipelines provide some freedom to users to insert additional parameters that the pipeline does not include by default.

To learn how to provide additional arguments to a particular tool of the pipeline, please see the [customising tool arguments](https://nf-co.re/docs/usage/configuration#customising-tool-arguments) section of the nf-core website.

### nf-core/configs

In most cases, you will only need to create a custom config as a one-off but if you and others within your organisation are likely to be running nf-core pipelines regularly and need to use the same settings regularly it may be a good idea to request that your custom config file is uploaded to the `nf-core/configs` git repository. Before you do this please can you test that the config file works with your pipeline of choice using the `-c` parameter. You can then create a pull request to the `nf-core/configs` repository with the addition of your config file, associated documentation file (see examples in [`nf-core/configs/docs`](https://github.com/nf-core/configs/tree/master/docs)), and amending [`nfcore_custom.config`](https://github.com/nf-core/configs/blob/master/nfcore_custom.config) to include your custom profile.

See the main [Nextflow documentation](https://www.nextflow.io/docs/latest/config.html) for more information about creating your own configuration files.

If you have any questions or issues please send us a message on [Slack](https://nf-co.re/join/slack) on the [`#configs` channel](https://nfcore.slack.com/channels/configs).

## Running in the background

Nextflow handles job submissions and supervises the running jobs. The Nextflow process must run until the pipeline is finished.

The Nextflow `-bg` flag launches Nextflow in the background, detached from your terminal so that the workflow does not stop if you log out of your session. The logs are saved to a file.

Alternatively, you can use `screen` / `tmux` or similar tool to create a detached session which you can log back into at a later time.
Some HPC setups also allow you to run nextflow within a cluster job submitted your job scheduler (from where it submits more jobs).

## Nextflow memory requirements

In some cases, the Nextflow Java virtual machines can start to request a large amount of memory.
We recommend adding the following line to your environment to limit this (typically in `~/.bashrc` or `~./bash_profile`):

```bash
NXF_OPTS='-Xms1g -Xmx4g'
```
