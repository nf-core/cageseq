<!--
  Generated from nextflow_schema.json by docs/dev/make-parameters-md.py. Do not edit by hand.
  Regenerate it whenever nextflow_schema.json changes, from the pipeline directory:
    python3 docs/dev/make-parameters-md.py > docs/parameters.md && prettier --write docs/parameters.md
-->

# nf-core/cageseq: Parameters

Every parameter of the pipeline, in the groups and order of `nextflow run nf-core/cageseq -r cageseq2 --help --show_hidden`, with its type, default, description and help text as `nextflow_schema.json` gives them. `--help` without `--show_hidden` leaves out the parameters marked as hidden here; `--help <parameter>` prints the help text of one parameter. A parameter with no default here is unset unless you set it (a boolean is then false). How to set parameters, and how they act together, is described in the [usage documentation](usage.md).

## Input/output options

Define where the pipeline should find input data and save output data.

### `--outdir`

The output directory where the results will be saved. You have to use absolute paths to storage on Cloud infrastructure.

Type: `string`. No default. Required.

### `--email`

Email address for completion summary.

Type: `string`. No default.

<details><summary>Help</summary>

Set this parameter to your e-mail address to get a summary e-mail with details of the run sent to you when the workflow exits. If set in your user config file (`~/.nextflow/config`) then you don't need to specify this on the command line for every run.

</details>

### `--multiqc_title`

MultiQC report title. Printed as page header, used for filename if not otherwise specified.

Type: `string`. No default.

## Institutional config options

Parameters used to describe centralised config profiles. These should not be edited.

The centralised nf-core configuration profiles use a handful of pipeline parameters to describe themselves. This information is then printed to the Nextflow log when you run a pipeline. You should not need to change these values when you run a pipeline.

### `--custom_config_version`

Git commit id for Institutional configs.

Type: `string`. Default: `master`. Hidden: shown by `--help` only with `--show_hidden`.

### `--custom_config_base`

Base directory for Institutional configs.

Type: `string`. Default: `https://raw.githubusercontent.com/nf-core/configs/master`. Hidden: shown by `--help` only with `--show_hidden`.

<details><summary>Help</summary>

If you're running offline, Nextflow will not be able to fetch the institutional config files from the internet. If you don't need them, then this is not a problem. If you do need them, you should download the files from the repo and tell Nextflow where to find them with this parameter.

</details>

### `--config_profile_name`

Institutional config name.

Type: `string`. No default. Hidden: shown by `--help` only with `--show_hidden`.

### `--config_profile_description`

Institutional config description.

Type: `string`. No default. Hidden: shown by `--help` only with `--show_hidden`.

### `--config_profile_contact`

Institutional config contact information.

Type: `string`. No default. Hidden: shown by `--help` only with `--show_hidden`.

### `--config_profile_url`

Institutional config URL link.

Type: `string`. No default. Hidden: shown by `--help` only with `--show_hidden`.

## Generic options

Less common options for the pipeline, typically set in a config file.

These options are common to all nf-core pipelines and allow you to customise some of the core preferences for how the pipeline runs.

Typically these options would be set in a Nextflow config file loaded for all pipeline runs, such as `~/.nextflow/config`.

### `--version`

Display version and exit.

Type: `boolean`. No default. Hidden: shown by `--help` only with `--show_hidden`.

### `--publish_dir_mode`

Method used to save pipeline results to output directory.

Type: `string`. Default: `copy`. Accepted values: `symlink`, `rellink`, `link`, `copy`, `copyNoFollow`. Hidden: shown by `--help` only with `--show_hidden`.

<details><summary>Help</summary>

The Nextflow `publishDir` option specifies which intermediate files should be saved to the output directory. This option tells the pipeline what method should be used to move these files. See [Nextflow docs](https://www.nextflow.io/docs/latest/process.html#publishdir) for details.

</details>

### `--email_on_fail`

Email address for completion summary, only when pipeline fails.

Type: `string`. No default. Hidden: shown by `--help` only with `--show_hidden`.

<details><summary>Help</summary>

An email address to send a summary email to when the pipeline is completed - ONLY sent if the pipeline does not exit successfully.

</details>

### `--plaintext_email`

Send plain-text email instead of HTML.

Type: `boolean`. No default. Hidden: shown by `--help` only with `--show_hidden`.

### `--max_multiqc_email_size`

File size limit when attaching MultiQC reports to summary emails.

Type: `string`. Default: `25.MB`. Hidden: shown by `--help` only with `--show_hidden`.

### `--monochrome_logs`

Do not use coloured log outputs.

Type: `boolean`. No default. Hidden: shown by `--help` only with `--show_hidden`.

### `--hook_url`

Incoming hook URL for messaging service

Type: `string`. No default. Hidden: shown by `--help` only with `--show_hidden`.

<details><summary>Help</summary>

Incoming hook URL for messaging service. Currently, MS Teams and Slack are supported.

</details>

### `--multiqc_config`

Custom config file to supply to MultiQC.

Type: `string`. No default. Hidden: shown by `--help` only with `--show_hidden`.

### `--multiqc_logo`

Custom logo file to supply to MultiQC. File name must also be set in the MultiQC config file

Type: `string`. No default. Hidden: shown by `--help` only with `--show_hidden`.

### `--multiqc_methods_description`

Custom MultiQC yaml file containing HTML including a methods description.

Type: `string`. No default.

### `--validate_params`

Boolean whether to validate parameters against the schema at runtime

Type: `boolean`. Default: `true`. Hidden: shown by `--help` only with `--show_hidden`.

### `--pipelines_testdata_base_path`

Base URL or local path to location of pipeline test dataset files

Type: `string`. Default: `https://raw.githubusercontent.com/nf-core/test-datasets/`. Hidden: shown by `--help` only with `--show_hidden`.

### `--trace_report_suffix`

Suffix to add to the trace report filename. Default is the date and time in the format yyyy-MM-dd_HH-mm-ss.

Type: `string`. No default. Hidden: shown by `--help` only with `--show_hidden`.

### `--help`

Display the help message.

Type: `boolean`, `string`. No default.

### `--help_full`

Display the full detailed help message.

Type: `boolean`. No default.

### `--show_hidden`

Display hidden parameters in the help message (only works when --help or --help_full are provided).

Type: `boolean`. No default.

## Pipeline parameters

### `--fullpipeline`

Run mode: the whole pipeline, from reads to the CAGEr report. Exactly one of fullpipeline, maponly and cageronly has to be true.

Type: `boolean`. No default.

### `--maponly`

Run mode: only the mapping half, up to bigWig or BAM files. Exactly one of fullpipeline, maponly and cageronly has to be true.

Type: `boolean`. No default.

### `--cageronly`

Run mode: only the CAGEr half, from the bigWig or BAM files listed in cager_sample_file. Exactly one of fullpipeline, maponly and cageronly has to be true.

Type: `boolean`. No default.

### `--gtf`

Genome annotation file in GTF format. Required, except in a maponly run with bowtie2.

Type: `string`. No default.

### `--input`

Path to the comma-separated sample sheet with the columns sample, fastq_1, fastq_2 and single_end. The mapping half needs exactly one of input and infolder.

Type: `string`. No default.

### `--infolder`

Path to the folder with FASTQ files. The mapping half needs exactly one of input and infolder. Requires sample_name_fields.

Type: `string`. No default.

<details><summary>Help</summary>

The folder is searched recursively. Files whose names end in `fastq.gz` or `fq.gz` and contain `_R1` or `_R2` (or `_1` or `_2`) are read; the part of the name before that read token, without a lane token `_L001` at its end, gives the sample name (see `--sample_name_fields`). A folder with a read 2 file is read as paired-end.

</details>

### `--save_merged_fastq`

Whether to save the per-sample merged FASTQ files

Type: `boolean`. Default: `true`.

### `--sample_name_fields`

Number of underscore-separated fields of the file name that form the sample name. Required when infolder is used.

Type: `integer`. No default.

### `--genome_name`

Name of the reference genome. It is used as meta information

Type: `string`. No default.

### `--fasta`

FASTA file containing a reference genome. Used to build the aligner index when index is not given. At least one of fasta and index is required for mapping.

Type: `string`. No default.

### `--index`

Directory with a prebuilt index of the aligner in use (STAR by default, Bowtie 2 with bowtie2). The kind of index is checked at the start of the run.

Type: `string`. No default.

### `--seq_platform`

Sequencing platform, for example illumina, written to the read group (PL) of the STAR alignments. Must not contain a single quote or a tab. If empty (the default), no PL field is written. STAR only.

Type: `string`. No default.

### `--seq_center`

Name of the sequencing centre, written to the read group (CN) of the STAR alignments. Must not contain a single quote or a tab. If empty (the default), no CN field is written. STAR only.

Type: `string`. No default.

### `--unique_only`

Keep only reliably placed reads: with STAR the uniquely mapped reads; with Bowtie 2 in a maponly run the alignments (single-end) or the read pairs judged on read 1 (paired-end) with a mapping quality (MAPQ) of 20 or more.

Type: `boolean`. Default: `true`.

<details><summary>Help</summary>

STAR: true uses the Signal.Unique wiggle files (uniquely mapped reads), false the Signal.UniqueMultiple files (uniquely and multiply mapped reads, the count of a multiply mapped read divided between its alignments). Bowtie 2 in a maponly run: true keeps the single-end alignments with MAPQ 20 or more (samtools view -q 20) and the read pairs whose read 1 has MAPQ 20 or more, both mates (bin/read1_pair_filter.awk), which removes both multi-mapped reads and reads whose single alignment is poor; false keeps every aligned read once, at the primary alignment Bowtie 2 reports, with no MAPQ filter (samtools view -F 0x904), so a read with several equally good alignments sits at the one Bowtie 2 chose. A fullpipeline run with Bowtie 2 always applies the filter of true, and CAGEr counts only BAM alignments with MAPQ 20 or more (for paired-end files, read 1 of proper pairs); a cageronly run does not use the option. Where the value is not used, giving it prints a warning.

</details>

### `--remove_non_g`

Whether to keep only those reads that start with G base

Type: `boolean`. No default.

### `--params_trimgalore`

Additional parameters that can be passed to TrimGalore!

Type: `string`. No default.

### `--nogtrim`

Skip the removal of the G that CAGE adds at the 5' end of read 1. Not for CAGE data.

Type: `boolean`. No default.

<details><summary>Help</summary>

By default Cutadapt removes one G from the 5' end of read 1 (`-g ^G -e 0`), the G that CAGE adds at the cap. With `nogtrim: true` this step is skipped and the reads go from Trim Galore! straight to the aligner. Nothing later removes the G: the CAGEr half reads the files with `removeFirstG` and `correctSystematicG` switched off, so the TSS of every read that starts with the added G is placed 1 bp upstream. Do not set it for CAGE data; it is meant for CAGE-like data without the added G (for example CAGEscan with its own 5' clipping through `params_trimgalore`). A run with `nogtrim: true` prints a warning at the start.

</details>

### `--bowtie2`

Switches the aligner from STAR to bowtie2

Type: `boolean`. No default.

### `--dedup`

Switches on duplicate removal with samtools markdup. Requires bowtie2.

Type: `boolean`. No default.

### `--dist`

Sets an optical duplicate distance, used together with dedup

Type: `integer`. No default.

### `--cager_sample_file`

The input CSV sample list with the names of the samples, their pairedness and the location of their mapped files: the columns id,single_end,path,new_name for BAM files, or id,single_end,path1,path2,new_name for bigWig files. The columns decide which file type CAGEr reads. Required when cageronly is true. The fullpipeline mode generates this sample list itself and stops if one is given; the maponly mode ignores it with a warning.

Type: `string`. No default.

### `--forgeseed`

Seed file for BSgenome forging. Requires sourcedir; mutually exclusive with bsgenome.

Type: `string`. No default.

### `--sourcedir`

Directory containing either a set of FASTA files, one per reference chromosome, or a 2bit file for the whole reference genome. Used for BSgenome forging

Type: `string`. No default.

### `--bsgenome`

BSgenome R package to use (if not forged): the name of a Bioconductor package, or the path of a package file ending in .tar.gz

Type: `string`. No default.

### `--markdown_path`

R Markdown template for the CAGEr report. If not given, the template bundled with the pipeline (assets/cager_report.Rmd) is used; set it only to render a customised report.

Type: `string`. No default. Hidden: shown by `--help` only with `--show_hidden`.

### `--sort_samples`

If false (default), the samples keep the order of the user's sample sheet (fullpipeline/maponly) or sample list (cageronly) in the CAGEr object and in all report plots that do not cluster samples. If true, they are sorted in natural order (S1, S2, ..., S10) instead. Samples read from an input folder (infolder) are always in natural order, and the option is then ignored with a warning.

Type: `boolean`. Default: `false`.

### `--corrplot_tagCountThreshold`

A CTSS enters the correlation of two samples when its signal is at least this value in one of them: raw tag counts for the raw correlation, TPM for the normalized one (may be a fraction, e.g. 0.5)

Type: `number`. Default: `1`.

### `--norm_range_min`

Defines the lower threshold for fitting the power-law distribution

Type: `integer`. Default: `5`.

### `--norm_range_max`

Defines the upper threshold for fitting the power-law distribution

Type: `integer`. Default: `10000`.

### `--norm_method`

Method used for normalizing the samples

Type: `string`. Default: `powerLaw`. Accepted values: `powerLaw`, `simpleTpm`, `none`.

### `--alpha`

User specified alpha, the `-1 *` fitted slope in the log-log representation of the power-law distribution. If none, the median of the per-sample fitted alphas is used. Whether fitted or user-provided, alpha is never allowed to be less than 1.05: a smaller value is replaced by 1.05.

Type: `number`. No default.

### `--t_norm`

Total number of CAGE tags in the reference power-law distribution

Type: `integer`. Default: `1000000`.

### `--sample_num_thr`

Parameters for filtering low expressed CTSS before clustering. `ctss_thr` specifies the lower threshold above which CTSS are considered, and `sample_num_thr` specifies the number of samples where this threshold should be passed.

Type: `integer`. Default: `1`.

### `--ctss_thr`

Parameters for filtering low expressed CTSS before clustering. `ctss_thr` specifies the lower threshold (may be a non-integer positive number, e.g. 0.5 or 1.5) above which CTSS are considered, and `sample_num_thr` specifies the number of samples where this threshold should be passed.

Type: `number`. Default: `1`.

### `--threshold_is_tpm`

Whether `ctss_thr` is expressed in normalized TPM (true, default) or in raw tag counts (false). Passed to the `thresholdIsTpm` argument of `CAGEr::filterLowExpCTSS()`; the same choice is used for the all-TSS dinucleotide plot.

Type: `boolean`. Default: `true`.

### `--distclu_maxDist`

Maximum distance for distance-based clustering (distclu)

Type: `integer`. Default: `20`.

### `--keepSingletonsAbove`

TPM at or above which a tag cluster made of a single CTSS is kept (may be a fraction, e.g. 2.5)

Type: `number`. Default: `5`.

### `--iq_low`

Define the lower quantile boundaries of the interquantile range

Type: `number`. Default: `0.1`.

### `--iq_high`

Define the upper quantile boundaries of the interquantile range

Type: `number`. Default: `0.9`.

### `--iqw_tpm_threshold`

Tag clusters with an expression of at least this many TPM are shown in the interquantile width plot (may be a fraction, e.g. 0.5)

Type: `number`. Default: `3`.

### `--tssregion_up`

Upstream distance to consider into TSS region for ChIPseeker annotation

Type: `integer`. Default: `-3000`.

### `--tssregion_down`

Downstream distance to consider into TSS region for ChIPseeker annotation

Type: `integer`. Default: `3000`.

### `--tsslogo_upstream`

The number of bases to include upstream of the TSS for TSS logos

Type: `integer`. Default: `35`.

### `--consensus_thr`

TPM threshold of the tag clusters that define the consensus clusters: tag clusters with an expression of at least `consensus_thr` TPM are aggregated (may be a fraction, e.g. 0.5). It does not filter the TSSs that make up the expression of a consensus cluster.

Type: `number`. Default: `2`.

### `--consensus_dist`

Tag clusters (or their interquantile ranges, see `cons_full_span`) that overlap or are separated by a gap shorter than `consensus_dist` base pairs are merged into one consensus cluster.

Type: `integer`. Default: `100`.

### `--cons_full_span`

If false (default), tag clusters are aggregated into consensus clusters using their interquantile range bounded by `iq_low`/`iq_high`. If true, `iq_low`/`iq_high` are not used for consensus clustering and the whole span of tag clusters is used instead when they are aggregated.

Type: `boolean`. Default: `false`.

### `--cfBalanceThreshold`

Defines the balance threshold above which bidirectionality is considered balanced and enhancers are called

Type: `number`. Default: `0.95`.

### `--unexpressed`

TPM at or below which a TSS counts as not expressed in a sample, for enhancer calling: such values are set to 0 before the bidirectional clusters are called on the pooled signal, and a sample supports an enhancer only with expression above it on both strands.

Type: `number`. Default: `0`.

### `--minSamples`

Minimum number of samples (inclusive, so 1 means at least one sample) in which an enhancer has to show bidirectional expression above `unexpressed` to be kept.

Type: `integer`. Default: `1`.
