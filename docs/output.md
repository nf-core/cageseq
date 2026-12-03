# nf-core/cageseq: Output

<!-- Before the 2.0.0 release, switch the links to usage.md back to https://nf-co.re/cageseq/usage (with the same anchors), as in the nf-core template. Until then the nf-co.re pages show release 1.0.2. -->

## Introduction

This document describes the output produced by the pipeline. The file names in the examples are from a run on the pipeline test data (two single-end samples, `S1` and `S2`) with a command similar to the one below:

```bash
nextflow run nf-core/cageseq -profile <docker/singularity/institute> -params-file docs/examples/params.yaml
```

The directories listed below will be created in the results directory after the pipeline has finished. All paths are relative to the top-level results directory given with `--outdir`.

## Pipeline overview

The pipeline is built using [Nextflow](https://www.nextflow.io/) and processes data using the following steps:

- [Preprocessing](#preprocessing)
  - [cat](#cat) - Merge re-sequenced FastQ files
  - [FastQC](#fastqc) - Raw read QC
  - [Removal of reads without a 5' G](#removal-of-reads-without-a-5-g) - Optional filter
  - [Trim Galore!](#trim-galore) - Adapter and quality trimming
  - [Cutadapt](#cutadapt) - Removal of the 5' G
- [Alignment](#alignment)
  - [STAR](#star) - Alignment and TSS signal tracks (default)
  - [Bowtie 2](#bowtie-2) - Alignment with `--bowtie2`
- [Alignment post-processing](#alignment-post-processing)
  - [SAMtools](#samtools) - Sorting, indexing and alignment statistics
  - [Duplicate removal](#duplicate-removal) - With `--dedup`
- [CAGEr sample list](#cager-sample-list) - List of the mapped files that the CAGEr half reads
- [CAGEr analysis](#cager-analysis)
  - [BSgenome and TxDb](#bsgenome-and-txdb) - Reference packages for CAGEr
  - [CAGEr report](#cager-report) - HTML report of the analysis
  - [CAGEr objects](#cager-objects) - R objects of each analysis stage
  - [Plots](#plots) - All plots of the report as PDF and R objects
  - [Tables](#tables) - Expression of consensus clusters and enhancers
  - [Genome browser tracks](#genome-browser-tracks) - TSS signal, tag clusters, consensus clusters and enhancers
- [Quality control](#quality-control)
  - [MultiQC](#multiqc) - Aggregate report of the mapping half
- [Workflow reporting](#workflow-reporting)
  - [Pipeline information](#pipeline-information) - Report metrics generated during the workflow execution

Which directories are written depends on the run mode and the aligner:

| Directory                                                                       | `fullpipeline` | `maponly` | `cageronly` |
| ------------------------------------------------------------------------------- | -------------- | --------- | ----------- |
| `cat_fastq/`, `fastqc/`, `trimgalore/`, `cutadapt/`                             | yes            | yes       | no          |
| `star_genomegenerate/`, `star_align/`, `bigwig/` (STAR)                         | yes            | yes       | no          |
| `bowtie2_build/`, `bowtie2_align/`, `samtools_view_mapq/` (Bowtie 2)            | yes            | yes       | no          |
| `samtools_sort/`, `samtools_stats/`, `samtools_flagstat/`, `samtools_idxstats/` | yes            | yes       | no          |
| `samtools_sort_for_fixmate/`, `samtools_fixmate/` (Bowtie 2 with `--dedup`)     | yes            | yes       | no          |
| `cager_sample_list/`                                                            | yes            | yes       | yes         |
| `txdb/`, `cager/`, and `bsgenome/` when a BSgenome package is forged            | yes            | no        | yes         |
| `multiqc/`, `pipeline_info/`                                                    | yes            | yes       | yes         |

## Preprocessing

### cat

<details markdown="1">
<summary>Output files</summary>

- `cat_fastq/`
  - `*.merged.fastq.gz`: The reads of each sample in one file (one file per read for paired-end data). If a sample has several FastQ files in the sample sheet or input folder, they are concatenated; a single file is saved under the sample name.

</details>

If multiple libraries/runs have been provided for the same sample in the input samplesheet (e.g. to increase sequencing depth) then these will be merged at the very beginning of the pipeline in order to have consistent sample naming throughout the pipeline. Please refer to the [usage documentation](usage.md#samplesheet-input) to see how to specify these samples in the input samplesheet. The directory is not written with `--save_merged_fastq false`.

### FastQC

<details markdown="1">
<summary>Output files</summary>

- `fastqc/`
  - `*_fastqc.html`: FastQC report containing quality metrics.
  - `*_fastqc.zip`: Zip archive containing the FastQC report, tab-delimited data file and plot images.

</details>

[FastQC](http://www.bioinformatics.babraham.ac.uk/projects/fastqc/) gives general quality metrics about your sequenced reads. It provides information about the quality score distribution across your reads, per base sequence content (%A/T/G/C), adapter contamination and overrepresented sequences. For further reading and documentation see the [FastQC help pages](http://www.bioinformatics.babraham.ac.uk/projects/fastqc/Help/).

The FastQC reports in this directory are for the raw reads. The reports for the trimmed reads are in `trimgalore/`.

### Removal of reads without a 5' G

With `--remove_non_g true`, reads whose read 1 does not start with a G are removed before trimming (for paired-end data, the whole pair). The filtered reads are passed on to Trim Galore! and are not saved in the results directory. The step runs a Python script of the pipeline in the container `sviatsidorov/cageseq-utils`, which also serves the two steps that write the CAGEr sample list.

### Trim Galore!

<details markdown="1">
<summary>Output files</summary>

- `trimgalore/`
  - `*.fq.gz`: FastQ files **after** adapter and quality trimming.
  - `*_trimming_report.txt`: Log file generated by Trim Galore!.
  - `*_fastqc.html`: FastQC report for the trimmed reads.
  - `*_fastqc.zip`: Zip archive containing the FastQC report, tab-delimited data file and plot images.

</details>

[Trim Galore!](https://www.bioinformatics.babraham.ac.uk/projects/trim_galore/) is a wrapper tool around Cutadapt and FastQC to consistently apply quality and adapter trimming to FastQ files. By default, Trim Galore! will automatically detect and trim the appropriate adapter sequence. Additional options can be passed with `--params_trimgalore`.

### Cutadapt

<details markdown="1">
<summary>Output files</summary>

- `cutadapt/`
  - `*.trim.fastq.gz`: FastQ files after removal of the 5' G. These are the reads that are aligned.
  - `*.cutadapt.log`: Log file generated by Cutadapt.

</details>

CAGE protocols add a G to the 5' end of most reads, which does not come from the genome. [Cutadapt](https://cutadapt.readthedocs.io/) removes one G from the start of read 1 where it is present (`-g ^G -e 0`). The directory is not written with `--nogtrim true`; the reads trimmed by Trim Galore! are then aligned as they are.

## Alignment

### STAR

<details markdown="1">
<summary>Output files</summary>

- `star_genomegenerate/star/`
  - STAR genome index built from `--fasta` and `--gtf`. Not written when `--index` is given. The directory can be passed to later runs with `--index`.
- `star_align/`
  - `*.Aligned.sortedByCoord.out.bam`: Alignments sorted by coordinate, including unmapped reads.
  - `*.Signal.Unique.str1.out.wig`, `*.Signal.Unique.str2.out.wig`: Number of 5' ends of uniquely mapped reads per position, one file per strand, not normalised.
  - `*.Signal.UniqueMultiple.str1.out.wig`, `*.Signal.UniqueMultiple.str2.out.wig`: The same for uniquely and multiply mapped reads together.
  - `*.SJ.out.tab`: File containing filtered splice junctions detected after mapping the reads.
  - `*.Log.final.out`: STAR alignment report containing the mapping results summary.
  - `*.Log.out` and `*.Log.progress.out`: STAR log files containing detailed information about the run. Typically only useful for debugging purposes.
- `bigwig/`
  - `*.Signal.Unique.str1.out.wig.bw`, `*.Signal.Unique.str2.out.wig.bw`: The two wiggle files of each sample converted to bigWig. These are the files that CAGEr reads. With `--unique_only false` the `*.Signal.UniqueMultiple.*` files are converted instead.

</details>

[STAR](https://github.com/alexdobin/STAR) is a read aligner designed for splice aware mapping typical of RNA sequencing data. The pipeline runs it with `--alignEndsType Extend5pOfRead1`, so that the 5' end of read 1, which marks the transcription start site, is always part of the alignment, and with `--outWigType wiggle read1_5p`, which makes STAR count the 5' ends of the reads at each position of each strand.

### Bowtie 2

<details markdown="1">
<summary>Output files</summary>

- `bowtie2_build/bowtie2/`
  - Bowtie 2 genome index built from `--fasta`. Not written when `--index` is given. The directory can be passed to later runs with `--index`.
- `bowtie2_align/`
  - `*.bam`: The alignments written by the alignment step. Single-end reads: with the MAPQ filter on (`--unique_only true`, the default, and every `fullpipeline` run) those with a mapping quality of at least 20, otherwise every aligned read once at its primary alignment. Paired-end reads with the filter on: every record Bowtie 2 writes (the filter on pairs follows in the next step).
  - `*.bowtie2.log`: Bowtie 2 alignment summary.
- `samtools_view_mapq/`
  - `*_mapq.bam`: The alignments after the second filter: single-end reads, the same filter applied a second time; paired-end reads with the filter on, the read pairs whose read 1 has a mapping quality of at least 20, both mates (no mate without the other); with the filter off, every aligned record at its primary alignment. These files are sorted in the next step. See the [usage documentation](usage.md#bowtie-2) for the filters and for what CAGEr counts in them.

</details>

With `--bowtie2 true`, reads are aligned with [Bowtie 2](http://bowtie-bio.sourceforge.net/bowtie2/index.shtml) in end-to-end mode. No bigWig files are written; CAGEr reads the sorted BAM files, and counts in them only alignments with a mapping quality of at least 20 and, for paired-end reads, only read 1 of properly paired reads. A CAGEr library size can therefore be smaller than the number of reads (or read 1 records) in the BAM file; the [usage documentation](usage.md#what-cager-counts-in-bam-files) gives the details.

## Alignment post-processing

### SAMtools

<details markdown="1">
<summary>Output files</summary>

- `samtools_sort/`
  - `*_sorted.bam`: Alignments sorted by coordinate. With Bowtie 2 and without `--dedup`, these are the files that CAGEr reads.
  - `*_sorted.bam.bai`: Index of the sorted alignments.
- `samtools_stats/`
  - `*.stats`: Output of `samtools stats`.
- `samtools_flagstat/`
  - `*.flagstat`: Output of `samtools flagstat`.
- `samtools_idxstats/`
  - `*.idxstats`: Output of `samtools idxstats`.

</details>

The alignments of both aligners are sorted and indexed with [SAMtools](http://www.htslib.org/), and mapping statistics are collected for the MultiQC report.

### Duplicate removal

<details markdown="1">
<summary>Output files</summary>

- `samtools_sort_for_fixmate/`
  - `*_namesorted.bam`: Alignments sorted by read name.
- `samtools_fixmate/`
  - `*_fixed.bam`: Alignments with mate scores added by `samtools fixmate -m`.
- `samtools_sort/`
  - `*_sorted.bam`: The fixed alignments sorted by coordinate.
  - `*_sorted.bam.bai`: Index of the fixed, sorted alignments.
  - `*_dedup.bam`, `*_dedup.bam.bai`: Alignments after removal of duplicates, and their index. These are the files that CAGEr reads.
  - `*_dedup_stats.txt`: Statistics written by `samtools markdup`.

</details>

With `--bowtie2 true --dedup true`, duplicate reads are removed with `samtools markdup -r`. The statistics in `samtools_stats/`, `samtools_flagstat/` and `samtools_idxstats/` then describe the deduplicated alignments.

## CAGEr sample list

<details markdown="1">
<summary>Output files</summary>

- `cager_sample_list/`
  - `cager_sample_list.csv` (`fullpipeline` and `maponly`): Comma-separated list of the samples and the mapped files that the CAGEr half reads.
  - `cager_sample_list_cageronly.csv` (`cageronly`): The list given with `--cager_sample_file`, as the CAGEr half read it.

</details>

In the `fullpipeline` and `maponly` modes the list contains one row per sample with the full paths of the files in the results directory: two bigWig files (`id,single_end,path1,path2,new_name`) after STAR, or one BAM file (`id,single_end,path,new_name`) after Bowtie 2. The file is written before the CAGEr half starts, once every sample has been mapped, and can be given to a later `cageronly` run with `--cager_sample_file`. A run that stops before every sample is mapped writes no list and says so in a warning. The paths are those of the run; if the results directory is moved, the list has to be edited before it is used.

In the `cageronly` mode the directory contains `cager_sample_list_cageronly.csv`: the list that was given with `--cager_sample_file` after the automatic amendment of sample names, with the file names without their directories. It has a name of its own so that it does not replace the list of a `maponly` run in the same results directory.

The samples are listed in the order in which they appear in the results; see [Sample order](usage.md#sample-order).

## CAGEr analysis

### BSgenome and TxDb

<details markdown="1">
<summary>Output files</summary>

- `bsgenome/`
  - `BSgenome.*.tar.gz`: BSgenome source package forged from `--forgeseed` and `--sourcedir`. Only written when the package is forged. It can be passed to later runs with `--bsgenome`.
- `txdb/`
  - `annotation_from_gtf.sqlite`: Transcript database (TxDb) built from the GTF file, used for all annotation steps. It can be loaded in R with `AnnotationDbi::loadDb()`.

</details>

### CAGEr report

<details markdown="1">
<summary>Output files</summary>

- `cager/`
  - `cager_report.html`: Standalone HTML report of the CAGEr analysis.

</details>

The report follows the analysis from the raw tag counts to the enhancers. Each section explains what is shown, prints the values of the parameters that the step used, and shows the plots listed under [Plots](#plots):

1. **Raw reads**: annotation of the raw tags by genomic region and the correlation of the samples by raw tag counts.
2. **Normalization**: reverse cumulative distributions of the tag counts before and after normalisation, the correlation of the samples by normalised tag counts and a PCA of the samples. The text and the distributions depend on `--norm_method`: with `powerLaw`, both distributions with the fitted power law and the parameters of the fit; with `simpleTpm`, both distributions without a fit; with `none`, the distribution of the raw tag counts only, and a note that all later steps use raw tag counts.
3. **Tag clustering**: interquantile width of the tag clusters, their number per sample, their annotation by genomic region, the dinucleotide frequencies at the TSSs and the sequence logos around the dominant TSSs.
4. **Consensus clustering**: number of consensus clusters with signal per sample and a PCA of the samples.
5. **Enhancer calling**: number of enhancers per sample, their annotation by genomic region and a PCA of the samples.
6. **Genome browser tracks**: description of the track files.
7. **Session info**: versions of R and the R packages in the container that rendered the report; the analysis steps ran in another container, whose versions are in `pipeline_info/cageseq_software_mqc_versions.yml`.

Where the samples are not clustered, they are shown in the order described under [Sample order](usage.md#sample-order). The sequence logos are shown in the report for up to 60 samples; with more samples they are only saved as files. The dinucleotide frequencies are drawn as bar plots for up to 10 samples and as heatmaps for more.

With one sample, the pipeline skips the steps that compare samples (the two correlations of samples and the PCA of samples by normalised tag counts and by enhancer expression) and consensus clustering with everything made from the consensus clusters (see [Consensus clusters](usage.md#consensus-clusters) in the usage documentation). Their files are not written: `CTSS_correlations_*`, `norm_CTSS_correlations_*`, `CTSS_pca_plot.*`, `enhancer_expression_pca_plot.*`, `consensus_counts_plot.*`, `consensus_clusters_pca_plot.*`, `tables/consensus_clusters_tpm.csv`, `tables/consensus_cluster_per_sample_ctss.csv` and `tracks/consensusClusters.bed`. Enhancer calling runs, and removes the sites that overlap the tag clusters of the sample instead of consensus clusters (see [Enhancers](usage.md#enhancers)); its other files are written. In the report, the sections of the correlations and of the three PCA plots say that the step needs two or more samples; the consensus clustering section, its two plots and its track say that consensus clustering was not done because the run has one sample; the enhancer calling section says that the tag clusters of the sample were used. A warning at the start of the run names all of them.

If a part of the analysis cannot produce its plot (for example the sequence logo of a sample without tag clusters in promoters, or the enhancer plots when no enhancer was called), the report shows a placeholder with a message in its place, and the error message, if there was one, is saved as `plots/*_error.txt`. The pipeline does not stop in these cases.

### CAGEr objects

<details markdown="1">
<summary>Output files</summary>

- `cager/intermediate_cagerobj/`
  - `initial_cagexp.rds`: `CAGEexp` object after reading the bigWig or BAM files, with the raw tag counts of all TSSs (CTSSs).
  - `annotated_cagexp.rds`: The object after annotation of the TSSs with the TxDb.
  - `normalized_clustered_cagexp.rds`: The object after normalisation, tag clustering and consensus clustering (with one sample, without consensus clusters). This is the object to load for further analysis in R.
  - `supported_enhancers.rds`: Bidirectional clusters called by CAGEfightR that have support in at least `--minSamples` samples.
  - `nonTSS_enhancers.rds`: The enhancers: the bidirectional clusters that do not overlap a consensus cluster (with one sample, a tag cluster of that sample).

</details>

The objects can be read with `readRDS()` in an R session that has [CAGEr](https://bioconductor.org/packages/CAGEr/) and the BSgenome package of the run installed. The `inputFiles` of the `CAGEexp` objects hold the names of the bigWig or BAM files without their directories. The two enhancer files contain an empty object when enhancer calling failed.

### Plots

<details markdown="1">
<summary>Output files</summary>

- `cager/plots/`
  - `tag_region_annotation_plot.pdf`: Proportion of raw tags in promoters, exons, introns and intergenic regions, per sample.
  - `CTSS_correlations_plot.pdf`: Pairwise correlation of the samples by raw tag counts per TSS.
  - `reverse_cumulative_plot.pdf`: Reverse cumulative distribution of the raw tag counts. With `--norm_method powerLaw` it shows the range and the result of the power-law fit.
  - `reverse_cumulative_normalized_plot.pdf`: The same for the normalised tag counts. Not written with `--norm_method none`, where it would repeat the plot of the raw tag counts.
  - `norm_CTSS_correlations_plot.pdf`: Pairwise correlation of the samples by normalised tag counts per TSS.
  - `CTSS_pca_plot.pdf`: PCA of the samples on the 500 most variable TSSs.
  - `interquantile_width_tagclusters_plot.pdf`: Distribution of the interquantile width of the tag clusters, per sample.
  - `tag_clusters_counts_plot.pdf`: Number of tag clusters per sample.
  - `sample_tag_cluster_count.txt`: The same numbers as text.
  - `chipseeker_tagCluster_annotation_plot.pdf`: Annotation of the tag clusters by genomic region, per sample.
  - `dinucleotide_frequencies_plot.pdf`: Frequencies of the dinucleotides at the dominant TSSs of the tag clusters (positions -1 and +1), weighted by expression.
  - `dinucleotide_frequencies_all_tss_plot.pdf`: The same for all TSSs that pass the low-expression filter.
  - `<SAMPLE>_tagcluster_dominantTSSlogos_plot.pdf`: Sequence logo around the dominant TSSs of the tag clusters annotated as promoters by ChIPseeker (with the default `--tssregion_up` and `--tssregion_down`, those of the class `Promoter (<=1kb)`, within 1 kb of an annotated TSS), one file per sample.
  - `consensus_counts_plot.pdf`: Number of consensus clusters with signal per sample, and their total number.
  - `consensus_clusters_pca_plot.pdf`: PCA of the samples on the 500 most variable consensus clusters.
  - `enhancer_count_per_sample_plot.pdf`: Number of enhancers with signal per sample, and their total number.
  - `chipseeker_enhancer_annotation_plot.pdf`: Annotation of the enhancers by genomic region.
  - `enhancer_expression_pca_plot.pdf`: PCA of the samples on the 500 most variable enhancers.
  - `*_plot.rds`: Each plot as an R object, with the same name as its PDF file. The report is built from these files.
  - `CTSS_correlations_matrix.rds`, `norm_CTSS_correlations_matrix.rds`: The correlation matrices of the two correlation plots.
  - `*_error.txt`: Error message of a plot that could not be produced. Only written in that case.

</details>

### Tables

<details markdown="1">
<summary>Output files</summary>

- `cager/tables/`
  - `consensus_clusters_tpm.csv`: Expression of each consensus cluster (rows, named `<chromosome>:<start>-<end>:<strand>`) in each sample (columns), in TPM, as returned by `CAGEr::consensusClustersTpm()`. Comma-separated; the first column, `names`, holds the cluster identifiers.
  - `consensus_cluster_per_sample_ctss.csv`: Comma-separated. For each consensus cluster (`names`) and sample, the sum of the normalised signal of all TSSs that lie in the cluster. `consensus_clusters_tpm.csv` sums only the TSSs that pass the filter applied before tag clustering (`--ctss_thr`, `--sample_num_thr`), so the values here are greater than or equal to the values there. This is the preferred table for downstream analysis.
  - `enhancer_expression_per_sample.tsv`: Tab-separated. For each enhancer (rows, named `<chromosome>:<start>-<end>`) and sample (columns), the sum of the normalised signal of the TSSs that lie in the enhancer. The file is empty when no enhancers were called.

</details>

### Genome browser tracks

<details markdown="1">
<summary>Output files</summary>

- `cager/tracks/`
  - `<SAMPLE>_raw_plus.bw`, `<SAMPLE>_raw_minus.bw`: Raw tag counts of the TSSs on the plus and the minus strand.
  - `<SAMPLE>_normalized_plus.bw`, `<SAMPLE>_normalized_minus.bw`: Normalised values (TPM) of the TSSs on the plus and the minus strand.
  - `<SAMPLE>_tagClusters.bed`: Tag clusters of the sample (BED12).
  - `consensusClusters.bed`: Consensus clusters of all samples (BED9).
  - `enhancers.bed`: Enhancers (BED6). The file is empty when no enhancers were called.

</details>

The values of the minus strand are stored as negative numbers in the bigWig files, so that the two strands of a sample can be displayed as one track mirrored around zero.

In the tag cluster files, each feature spans the whole tag cluster, the blocks mark its interquantile range between the `--iq_low` and `--iq_high` quantiles of the signal, and the thick part marks the dominant TSS, the position with the highest signal. The score is the expression of the tag cluster in TPM.

The consensus clusters are plain stranded features named by their identifier (for example `chrIII:17250-17274:+`, as in the `names` column of the tables), with the expression summed over all samples as the score. They are coloured by strand, red for plus and blue for minus; the UCSC Genome Browser shows the colours when the track line contains `itemRgb="On"`.

The enhancers are named by their coordinates, have no strand, and carry as the score the TPM of their TSSs summed over all samples, counting in each sample only TPM values above `--unexpressed`.

All BED files are written without a `track` header line.

## Quality control

### MultiQC

<details markdown="1">
<summary>Output files</summary>

- `multiqc/`
  - `multiqc_report.html`: a standalone HTML file that can be viewed in your web browser.
  - `multiqc_data/`: directory containing parsed statistics from the different tools used in the pipeline.
  - `multiqc_plots/`: directory containing static images from the report in various formats.

</details>

[MultiQC](http://multiqc.info) is a visualization tool that generates a single HTML report summarising all samples in your project. Most of the pipeline QC results are visualised in the report and further statistics are available in the report data directory.

Results generated by MultiQC collate pipeline QC from FastQC (raw and trimmed reads), Trim Galore!, Cutadapt, STAR or Bowtie 2, and `samtools stats`, `flagstat` and `idxstats`. The report also lists the software versions and the parameters of the run. The results of the CAGEr half are not part of the MultiQC report; they are in the [CAGEr report](#cager-report). In the `cageronly` mode the MultiQC report therefore contains the software versions and the run summary only.

With paired-end reads, the General Statistics table has one row per sample, with the values of read 1 and read 2 (FastQC, Trim Galore!) in two sub-rows, `Read 1` and `Read 2`, under it. In the other sections of the report, and in `multiqc_data/`, the two reads keep their own names (`<sample>_1`, `<sample>_2`, and `<sample>_1_val_1`, `<sample>_2_val_2` after trimming).

With `--multiqc_title`, the title is also put in front of the file names, for example `my-title_multiqc_report.html`.

The pipeline has special steps which also allow the software versions to be reported in the MultiQC output for future traceability. For more information about how to use MultiQC reports, see <http://multiqc.info>.

## Workflow reporting

### Pipeline information

<details markdown="1">
<summary>Output files</summary>

- `pipeline_info/`
  - Reports generated by Nextflow: `execution_report_<timestamp>.html`, `execution_timeline_<timestamp>.html`, `execution_trace_<timestamp>.txt` and `pipeline_dag_<timestamp>.html`.
  - Reports generated by the pipeline: `pipeline_report.html`, `pipeline_report.txt` and `cageseq_software_mqc_versions.yml`. The `pipeline_report*` files will only be present if the `--email` / `--email_on_fail` parameter's are used when running the pipeline. `cageseq_software_mqc_versions.yml` lists every process of the run that runs a versioned tool, with the versions of the tools it ran, including MultiQC (`WRITE_SAMPLE_LIST` and `RELATIVISATION`, which run Python scripts of the pipeline, are not listed); the table of software versions in the MultiQC report is the same list without MultiQC itself, whose version the report shows in its footer.
  - Parameters used by the pipeline run: `params_<timestamp>.json`.

</details>

[Nextflow](https://www.nextflow.io/docs/latest/tracing.html) provides excellent functionality for generating various reports relevant to the running and execution of the pipeline. This will allow you to troubleshoot errors with the running of the pipeline, and also provide you with other information such as launch commands, run times and resource usage.
