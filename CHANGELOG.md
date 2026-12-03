# nf-core/cageseq: Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## v2.0.0dev - [date]

Second release of nf-core/cageseq, created with the [nf-core](https://nf-co.re/) template.

### `Changed`

- The pipeline code complies with the strict Nextflow syntax (`nextflow lint` under
  Nextflow 26.10.5 reports no errors), so it runs on Nextflow 26.04 and later, whose
  parser rejects the old syntax. The changes do not alter what the pipeline produces:
  `script:` labels in local modules, `env('PWD')` for the implicit `PWD` variable,
  `def` for closure-local variables, `naturalKey` as a standalone function, `channel`
  instead of `Channel`, explicit closure parameters.
- The minimum Nextflow version is 26.04.0. `main.nf` declares the types of the switches (`fullpipeline`,
  `maponly`, `cageronly`, `bowtie2`, `dedup`, `nogtrim`, `remove_non_g`, `unique_only`, `sort_samples`,
  and the template switches `validate_params`, `monochrome_logs`, `plaintext_email`, `version`, `help_full`,
  `show_hidden`) and of `dist` in a typed `params` block, which Nextflow supports from 26.04.0. From 26.04 a
  value given on the command line reaches the workflow as text, so `--fullpipeline false` and
  `--validate_params false` acted as true; with the declared types they are false again.
- The `nf-schema` plugin is 2.7.3 instead of 2.4.2, and the `utils_nfschema_plugin` subworkflow is
  the nf-core/modules version of commit `a7b27fd`. Plugin 2.4.2 declares no config scope, so Nextflow
  26 logged `Unrecognized config option 'validation...'` six times in every run and `--help` failed.
  The help is now produced by the subworkflow from the parameters `help`, `help_full` and
  `show_hidden`, as in the nf-core template; the `validation.help` config block is removed. 2.7.3 is
  the newest plugin release that supports Nextflow 25.10.
- MultiQC plot export has a time limit of 300 s (`export_plots_timeout`). The default of 30 s lost
  plot files without failing the run in a scenario with 42 samples.
- The `singularity` profile sets `singularity.runOptions` and `singularity.envWhitelist`, which were
  never applied without the `singularity.` prefix: a task's `/tmp` is now `APPTAINER_TMPDIR` when that is
  set. The unapplied `cacheDir` option is removed, so `NXF_SINGULARITY_CACHEDIR` still decides the image cache.
- Stub mode (`-stub-run`) works for every process: the `SAMTOOLS_DEDUP` stub
  creates the files its script creates (`<prefix>.bam` and `<sample>_dedup_stats.txt`), and the six
  CAGEr modules (`CAGER_READIN`, `CAGER_TAG_QC`, `CAGER_PROCESSING`, `CAGER_TAGCLUSTER_QC`,
  `CAGEFIGHTR_ENHANCER_CALLING`, `CAGER_REPORT`) have stub blocks. Stub blocks only; no script,
  input, output or config line changed.
- The vendored `star/align` module is patched (`modules/nf-core/star/align/star-align.diff`): its stub
  creates the four wig files that STAR writes with `--outWigType wiggle read1_5p`, which the STAR
  subworkflow indexes. With one wig file, every STAR run in stub mode stopped at `CAGER_READIN`. Stub
  block only; real runs do not change.
- `CAGER_READIN` reads the copies of the bigWig or BAM files staged into its task directory, as it already
  did in cageronly mode, instead of the published files by absolute path. It no longer depends on what
  is bound into the container or on publishing having finished. The `inputFiles` slot of the CAGEr
  objects of a full run now holds file names, not absolute published paths.
- The published `cager_sample_list.csv` is written with `launchDir.resolve(params.outdir)`, so its paths are
  right with an absolute `--outdir`, which previously made `CAGER_READIN` fail.
- `move` is no longer an allowed value of `--publish_dir_mode`. Outputs that later processes use must stay in
  the work directory, and Nextflow documents `move` only for terminal processes.
- `seq_platform` is empty by default instead of having no value, so a STAR run no longer stops at the start
  when it is not given. The parameter sets the `PL` field of the read group in the STAR BAM files and nothing
  else; an empty value writes no `PL` field.
- A parameter that the pipeline does not declare (a misspelt or removed one) now stops the run at the start
  with a message naming it: Nextflow rejects undeclared parameters once a typed `params` block exists.
- `seq_center` is the name of the sequencing centre (a string, empty by default) instead of a boolean. It is
  written to the `CN` field of the read group in the STAR BAM files; an empty value writes no `CN` field.
  `seq_center: false` in an existing params file is now rejected by the parameter validation: remove the line.
- The run mode has to be chosen: `fullpipeline`, `maponly` and `cageronly` are all `false` by default (`fullpipeline`
  was `true`), and the run stops at the start, before any task, unless exactly one of them is true. The message
  names the flags that are set. Before, `maponly: true` alone ran the full pipeline, `maponly` with `cageronly`
  ran both halves, and all three `false` finished without running CAGEr. A full run now needs `--fullpipeline`.
- A `fullpipeline` or `maponly` run stops at the start unless exactly one of `input` and `infolder` is given. With
  both, the sample sheet was used and the folder ignored without a message.
- The BSgenome options are checked at the start in the `fullpipeline` and `cageronly` modes: either `bsgenome`, or
  both `forgeseed` and `sourcedir`, never mixed. In `cageronly` they were not checked (the run stopped with an
  unrelated message, or forged a package it did not use). The `maponly` mode no longer requires a BSgenome option
  and warns if one is given. The misspelling `--sourcerdir` in the message is gone.
- The directory given with `index` is checked at the start: it has to hold a STAR index, or a Bowtie 2 index with
  `bowtie2`. The message says which kind was found. A STAR index given to Bowtie 2 failed in the alignment step.
- `gtf` is no longer required in a `maponly` run with `bowtie2`, which never read it. In every other case a missing
  `gtf` stops the run at the start with a message from the pipeline instead of the schema's.
- The sample sheet given with `input` is validated at the start against `assets/schema_input.json`; a sheet that
  does not fit stops the run with a message naming the row and the column. The schema now requires `fastq_2` in a
  paired-end row. A sheet without the `single_end` column used to stop with
  `Cannot invoke method toBoolean() on null object`.
- `norm_method: simpleTpm` and `norm_method: none` run to the end of the report. The normalisation script wrote
  the reverse cumulative plots for `powerLaw` only and the report read them for every method, so `CAGER_REPORT`
  failed. The plot of the raw tag counts is now written for every method (without a power-law fit unless the
  method is `powerLaw`), the plot of the normalised values for `powerLaw` and `simpleTpm`, and the Normalization
  section of the report has a text for each method.
- `pipeline_info/cageseq_software_mqc_versions.yml` also lists `MULTIQC`, `UCSC_WIGTOBIGWIG`, `SAMTOOLS_VIEW_MAPQ`,
  `SAMTOOLS_DEDUP`, `READ_REMOVAL` (Python) and `CAGER_REPORT` (R, rmarkdown). `SAMTOOLS_VIEW_MAPQ` and
  `SAMTOOLS_DEDUP` no longer write a `versions.yml` file into `samtools_view_mapq/` and `samtools_sort/`.
- `cager/tables/consensus_clusters_tpm.csv` is comma-separated, with the cluster identifiers in a column called
  `names`. It was space-separated, with a header row one field shorter than the data rows.
- With `dedup`, the statistics file of `samtools markdup` is `samtools_sort/<sample>_dedup_stats.txt` instead of
  `<sample>_dedup_dedup_stats.txt`.
- Each BAM index is published once, in `samtools_sort/` beside its BAM. The `samtools_index/` directory, which held
  a second copy of `<sample>_sorted.bam.bai`, is no longer written.
- Mapping runs no longer print the warning about the operator `first` being useless on the value channel `ch_fasta`:
  the two subworkflows that sort the alignments received a value channel and applied `first` to it again.
- `.nf-core.yml` and the README badge both give the nf-core template version as 3.3.2, the last template update
  merged into the pipeline (`4021821`) and the version most template files are identical to. They said 3.2.0 and
  3.5.1.
- The `datatype` parameter is removed. The CAGEr half works out the file type itself: from the aligner in the
  `fullpipeline` mode (bigWig after STAR, BAM after Bowtie 2), and from the columns of `cager_sample_file` in the
  `cageronly` mode (`path`: BAM; `path1` and `path2`: bigWig). A sample list with neither layout, or with both,
  stops the run at the start. `bowtie2` no longer changes the file type in the `cageronly` mode. A mismatch between
  `datatype` and the list used to fail in `CAGER_READIN` with a message about single-end and paired-end reads.
  The older layout with a bracketed pair of bigWig files in the `path` field is no longer read: such a list
  stops the run at the start with a message that shows the two plain layouts.
- `markdown_path` has no default value; without it the report is rendered from the bundled template,
  `assets/cager_report.Rmd`, as before. The run summary no longer lists the parameter as changed in every run.
- `READ_REMOVAL`, `WRITE_SAMPLE_LIST` and `RELATIVISATION` run in a container, `docker.io/sviatsidorov/cageseq-utils:1.0.0`
  (Python 3.13, bash, ps; `modules/local/read_removal/Dockerfile`). They had none and ran on the host under
  Singularity.
- `-profile test` runs the full pipeline to the end on the cageseq test data in nf-core/test-datasets
  (`conf/test.config` pointed at viralrecon sample sheets and set no reference). `conf/test_full.config` and the
  `test_full` profile are removed: there is no full-size test dataset.
- A `cageronly` or `maponly` run prints one warning at the start that lists the parameters of the other half that are
  set to a value other than their default, and carries on. `cager_sample_file` in a `maponly` run is part of that
  warning instead of an error; in a `fullpipeline` run it still stops the run.
- `outdir` is required and has no default, as in the nf-core template; a run without `--outdir` stops at the start
  with the parameter validation's message. The default was derived from the run mode (`results_full`,
  `results_maponly` or `results_cageronly`) when the config was read, before a profile or a `-c` file could set the
  mode, so `-profile test` wrote a full run to `results_cageronly`.
- The custom containers of the CAGEr half are named `docker.io/nikitinpavel/bsgenomeforge:1.12.0`,
  `docker.io/nikitinpavel/cager:0.7.1` and `docker.io/sviatsidorov/rmarkdowner:1.5.3`. With the former `docker://`
  prefix Docker rejected the names (`invalid reference format`), so the CAGEr half could not run under
  `-profile docker`. Singularity pulls the same images as before.
- When `alpha` is not set, the normalisation script no longer receives the text `null` for it: the `--alpha` option
  is left out, alpha is fitted from the data, and the warning `double expected, got "null"` is gone. The script
  prints whether alpha was given by the user or fitted, and the report says the same.
- `INPUT_FROM_FOLDER` finds paired-end files with `files()` instead of `file()` with a glob pattern, which removes the
  warning `The file() function was called with a glob pattern`. The samples and files it emits are the same.
- `tests/default.nf.test` snapshots the versions file as lines of text, so a version such as `2.30` is recorded as
  `2.30`, not as the number `2.3`. No tool version changed; the snapshot was refreshed for the new form.
- A `cageronly` run publishes its sample list as `cager_sample_list/cager_sample_list_cageronly.csv` instead of
  `cager_sample_list.csv`, so it no longer replaces the list of a `maponly` run in the same results directory, after
  which a second `cageronly` run on that list failed in `CAGER_READIN`.
- A `maponly` or `fullpipeline` run that stops before every sample is mapped no longer writes
  `cager_sample_list/cager_sample_list.csv` with the samples that got through; it writes no list and prints a warning
  naming the samples without mapped files.
- The CAGEr half runs with one sample. The steps that compare samples, which need two or more, are skipped: the
  correlations of samples at the raw and the normalized tag count level and the PCA plots of samples based on
  normalized tag counts, consensus clusters and enhancer expression. A warning at the start names them, and their
  sections in the report say that the step needs two or more samples. With one sample the run failed in
  `CAGER_TAG_QC` (`Error in combn(ncol(object), 2) : n < m`).
- The version is `2.0.0dev` everywhere (`manifest.version`, `.nf-core.yml`, the RO-Crate, the changelog), a semantic
  version as nf-core expects; it was `2.0dev` in `nextflow.config` against `2.0.0dev` in `.nf-core.yml`.
- The methods section of the MultiQC report cites the main tools of the run, chosen by its mode, aligner and
  normalisation, with a bibliography; before, it held the template's two entries and was switched off.
- Resources: `maxForks = 2` is removed from `conf/base.config`, so the number of tasks that run at once is limited only
  by the executor's CPUs and memory. `CAGER_PROCESSING` gets 6 CPUs and 36 GB (`process_medium`, with the time of
  `process_verylong`), so its tag clustering runs on 6 cores; `CAGER_TAG_QC` and `CAGEFIGHTR_ENHANCER_CALLING` get
  36 GB instead of 6 GB; `CAGER_TAGCLUSTER_QC` 6 CPUs and 36 GB instead of 12 and 72 GB; `READ_REMOVAL`,
  `RELATIVISATION` and `WRITE_SAMPLE_LIST` `process_single`.
- `--consensus_thr`, `--keepSingletonsAbove`, `--iqw_tpm_threshold` and `--corrplot_tagCountThreshold` take fractions
  (for example 0.5), as `--ctss_thr` does: they are numbers of at least 0 in the schema, and the R scripts read them
  as numbers (before, the schema allowed only whole numbers, and the scripts would have cut a fraction to a whole
  number).
- The unused iGenomes leftovers of the nf-core template are removed: `conf/igenomes.config`,
  `conf/igenomes_ignored.config` and `defaultIgnoreParams = ["genomes"]`; `.nf-core.yml` lists `igenomes` under
  `template.skip_features`, so that template updates do not add them back.
- With paired-end reads, a sample has one row in MultiQC's General Statistics, with its two reads as sub-rows
  (`Read 1`, `Read 2`), instead of six rows (`S1`, `S1_1`, `S1_2`, `S1_1_val_1`, `S1_2_val_2`,
  `S1_1_val_1_S1_2_val_2`); `assets/multiqc_config_paired_end.yml` is added to the MultiQC config in such runs.
- Sample names from an input folder: a lane token at the end of the part before the read token (`_L001`) is removed,
  and the first `--sample_name_fields` underscore-separated fields of the rest are the name. A name without a lane
  token works (before, `WT_rep1_R1.fastq.gz` stopped with `index is out of range`), a name with `L00<digit>` inside a
  field is no longer cut (before, `CTRL001_rep1` and `CTRL001_rep2` with 2 fields both became `CTRL001` and were
  merged), and a name with fewer fields than `--sample_name_fields` stops the run at the start with a message.
- The FASTQ files of a sample read from an input folder are concatenated in lane order (`L001`, `L002`, ...), then by
  file name; before, in the order in which Nextflow listed them.
- An input folder is read with file names ending in `fq.gz` as well as `fastq.gz`, also mixed in one folder or one
  pair; before, `*.fq.gz` files were not found.
- A parameter page, `docs/parameters.md`, lists every parameter with its type, default, description and help text;
  it is generated from `nextflow_schema.json` by `docs/dev/make-parameters-md.py`. The README and the docs link the
  usage, parameter and output documentation of the branch (`docs/usage.md`, `docs/parameters.md`, `docs/output.md`)
  instead of the nf-co.re pages, which show release 1.0.2, until the 2.0.0 release.
- A run stops at the start when two different sample names become the same name after the automatic amendment
  (for example `S-1` and `S_1`), in a sample sheet, in the names derived from an input folder, or in the `id` or
  `new_name` column of a CAGEr sample list; the message names them and the name they become. Before, their samples
  were merged with only the amendment warnings.
- `--nogtrim true` prints a warning at the start: the G that CAGE adds at the 5' end of read 1 then stays, and the TSSs
  of the reads that have it are placed 1 bp upstream; the option is for CAGE-like data without that G.
- A run stops at the start when `--iq_low` is not smaller than `--iq_high`, or, with `--norm_method powerLaw`, when
  `--norm_range_min` is not smaller than `--norm_range_max`; the message names both values.
- A run whose `--sample_num_thr` is larger than its number of CAGEr samples warns at the start that CAGEr uses the
  number of samples instead (a TSS must then pass `--ctss_thr` in all samples).
- The CAGEr report no longer loads a CAGEr object: `CAGER_PROCESSING` writes the sample names to a file
  (`sample_labels.txt`, not published) that the report reads. A custom template given with `--markdown_path` gets
  `sample_labels` (a character vector) instead of the object `ce`.
- The CAGEr report, the parameter help and the docs describe consensus clustering as CAGEr 2.19.2 does it: tag
  clusters that overlap or are separated by a gap shorter than `consensus_dist` bp are merged (a gap of exactly
  `consensus_dist` bp is not), and the expression of a consensus cluster is the sum over its TSSs that pass the filter
  applied before tag clustering (`ctss_thr`, `sample_num_thr`), not over those above `consensus_thr`.
- The pipeline replaces CAGEr's internal `.CCtoSE()` with a copy that subsets with `drop = FALSE`
  (`bin/cager_consensus_clustering.R`), so that consensus clustering, and with it enhancer calling, works with one
  sample. CAGEr 2.8.0 to 2.21.0 (the pipeline runs 2.19.2) stop there with one sample ("The expression data must match
  the CAGEexp object, with samples in the same order"), a regression of CAGEr issue #16; with two or more samples the
  results are unchanged. To be removed when the pipeline moves to a CAGEr with the fix.
- A run stops at the start when its reads mix single-end and paired-end samples: a sample sheet with both values of
  `single_end`, an input folder in which some read 1 files have a read 2 file and others do not, or a CAGEr sample list
  with both values of `single_end`. The message names the samples of each kind. A mixed sample sheet failed in
  `CAGER_READIN` after all of the mapping, a mixed `maponly` run finished without a message, and a mixed folder lost its
  single-end samples without a message.
- `unique_only` acts on the Bowtie 2 route of a `maponly` run: `true` (the default) keeps the single-end alignments
  with a mapping quality of 20 or more (`samtools view -q 20`), and the read pairs whose read 1 has a mapping quality of
  20 or more, both mates (the read-1 pair rule, `bin/read1_pair_filter.awk`); `false` keeps every aligned read once at
  its primary alignment (`samtools view -F 0x904`), with no mapping quality filter. A `fullpipeline` run with Bowtie 2
  always applies the filter of `true`, because CAGEr counts only alignments with MAPQ 20 or more. Before, the Bowtie 2
  route applied the MAPQ 20 filter to each record whatever `unique_only` said, which left one mate of 3 to 4 % of the
  pairs without the other.
- `versions.yml` is no longer published into `bigwig/`, `txdb/`, `bsgenome/` and `cager/`. The `cager/` copy held the
  versions of whichever of five CAGEr steps finished last; the versions of all steps are in
  `pipeline_info/cageseq_software_mqc_versions.yml`.
- `--infolder` without `--sample_name_fields` stops at the start with a message that asks for it, instead of
  `For input string: "null"`.
- The `single_end` field of a CAGEr sample list has to be `true` or `false` in lower case; another value stops the run at
  the start. `CAGER_READIN` reads BAM files as single-end only for the exact value `true`, so `TRUE` read them as
  paired-end.
- A sample sheet or CAGEr sample list with no row, and an input folder that is missing or holds no FASTQ file that the
  pipeline reads, stop the run at the start. Such a run used to start without a sample and write a sample list with
  only its header.
- An input folder is read with one naming scheme: the files with `_R1`/`_R2` if there are any, otherwise those with
  `_1`/`_2`. A single-end folder whose file names held `_2` elsewhere, such as a date, was read as paired-end and its
  samples were paired with each other.
- `ro-crate-metadata.json` is regenerated with nf-core tools 3.5.1 (`nf-core pipelines rocrate`); its description is
  the current README.
- `--unique_only`, when given (either value), prints a warning in the runs that do not use its value: a
  `fullpipeline` run with Bowtie 2 (the MAPQ 20 filter is applied in any case) and a `cageronly` run (CAGEr applies
  MAPQ 20 to BAM files; bigWig signal is not filtered for uniqueness). In `cageronly` it is no longer listed among the
  ignored parameters.
- `CAGER_READIN` gives CAGEr's `getCTSS()` its MAPQ threshold of 20 explicitly: CAGEr counts only alignments with MAPQ
  20 or more in BAM files, whatever the mapping half kept (for paired-end files, read 1 of proper pairs, judged on its
  own MAPQ). bigWig files are not filtered.
- The `genome` parameter is removed, with the unused functions `getGenomeAttribute` and `genomeExistsError`
  and the commented-out include of `conf/igenomes.config`. The pipeline never loaded iGenomes references.
- The parameter schema is stricter: `alpha` is a number (it could not be set while validation was on),
  `norm_method` has an enum, `iq_low`, `iq_high`, `cfBalanceThreshold`, `tssregion_up`,
  `tssregion_down`, `dist`, `sample_name_fields` and `sample_num_thr` have ranges, and several descriptions
  that contradicted the code are corrected.

## v1.0dev - [date]

Initial release of nf-core/cageseq, created with the [nf-core](https://nf-co.re/) template.

### `Added`

### `Fixed`

### `Dependencies`

### `Deprecated`
