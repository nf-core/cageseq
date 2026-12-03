#!/usr/bin/env Rscript

#
# Process data with CAGEr: normalization, clustering of tags, consensus cluster calling, and track export
#

# Load libraries
required.libraries <- c(
    "optparse",
    "rlang",
    "CAGEr",
    "GenomicFeatures",
    "dplyr",
    "purrr",
    "magrittr",
    "stringr",
    "tidyr",
    "tibble",
    "data.table",
    "rtracklayer")

for (lib in required.libraries) {
    suppressPackageStartupMessages(library(lib, character.only=TRUE, quietly = T))
}

# parse options
option_list = list(
    make_option(
        c("-i", "--cageexp_object"),
        type = "character",
        default = NULL,
        help = "Path to the CAGEexp object with tags (Mandatory)"),
    make_option(
        c("-n", "--range_min"),
        type = "integer",
        default = 10,
        help = "Lower end of the range of tag counts in which the power law is fitted (Default = 10; the pipeline passes --norm_range_min)"),
    make_option(
        c("-m", "--range_max"),
        type = "integer",
        default = 10000,
        help = "Upper end of the range of tag counts in which the power law is fitted (Default = 10000; the pipeline passes --norm_range_max)"),
    make_option(
        c("-e", "--method"),
        type = "character",
        default = "powerLaw",
        help = "Method for normalization (Optional)"),
    make_option(
        c("-t", "--t_norm"),
        type = "integer",
        default = 1*10^6,
        help = "Total number of tags. Setting it to 1 million (default) results in normalized tags per million (tpm) values (Optional)"),
    make_option(
        c("-a", "--alpha"),
        type = "double",
        help = "Alpha of the reference power-law distribution: the slope on the log-log plot taken with the opposite sign, for example 1.2. If the option is not given, alpha is fitted from the data (Optional)"),
    make_option(
        c("-s", "--sample_num_thr"),
        type = "integer",
        default = 1,
        help = "Number of samples in which the CTSS Tpm threshold (ctss_thr) should be passed (Default = 1)"),
    make_option(
        c("-r", "--ctss_thr"),
        type = "double",
        default = 1,
        help = "CTSS Tpm threshold which should be passed in sample_num_thr number of samples. May be a non-integer positive number, e.g. 0.5 or 1.5 (Default = 1)"),
    make_option(
        c("-l", "--distclu_maxDist"),
        type = "integer",
        default = 20,
        help = "Maximum distance parameter for distclu CAGEr function (Default = 20)"),
    make_option(
        c("-k", "--keepSingletonsAbove"),
        type = "double",
        default = 5,
        help = "TPM at or above which a tag cluster made of a single CTSS is kept (Default = 5)"),
    make_option(
        c("-o", "--iq_low"),
        type = "double",
        default = 0.1,
        help = "Lower boundary of interquantile range (Default = 0.1)"),
    make_option(
        c("-g", "--iq_high"),
        type = "double",
        default = 0.9,
        help = "Higher boundary of interquantile range (Default = 0.9)"),
    make_option(
        c("-w", "--iqw_tpm_threshold"),
        type = "double",
        default = 3,
        help = "Tpm threshold for plotting tagcluster IQwidth (Default = 3)"),
    make_option(
        c("-u", "--consensus_thr"),
        type = "double",
        default = 5,
        help = "TPM threshold of the tag clusters that define the consensus clusters: tag clusters with at least this TPM are aggregated (Default = 5)"),
    make_option(
        c("-d", "--consensus_dist"),
        type = "integer",
        default = 100,
        help = "Tag clusters that overlap or are separated by a gap shorter than this many bp are merged into one consensus cluster (Default = 100)"),
    make_option(
        c("-T", "--threshold_is_tpm"),
        type = "character",
        default = "true",
        help = "Whether ctss_thr is in normalized tpm ('true', default) or in raw tag counts ('false'). Passed to the thresholdIsTpm argument of CAGEr::filterLowExpCTSS()"),
    make_option(
        c("-S", "--sort_samples"),
        type = "character",
        default = "false",
        help = "If 'true', samples are shown in natural order in the plots; otherwise in the order of the sample list (Default = false)"),
    make_option(
        c("-f", "--cons_full_span"),
        type = "character",
        default = "false",
        help = paste(
            "Whether to aggregate tag clusters into consensus clusters using",
            "their whole span ('true') instead of their interquantile range",
            "bounded by iq_low/iq_high ('false', default)")),
    make_option(
        c("-x", "--annotation"),
        type = "character",
        default = NULL,
        help = "SQLite file with a TxDb genome annotation package (Mandatory)"),
    make_option(
        c("-p", "--project_dir"),
        type = "character",
        default = 0,
        help = "Project directory, from which the analysis is run."),
    make_option(
        c("-b", "--bsgenome"),
        type = "character",
        default = NULL,
        help = "Name of the BSgenome version to be used (Mandatory)"),
    make_option(
        c("-c", "--num_core"),
        type = "integer",
        default = 0,
        help = "Number of cores to use (Optional), defaults to 0 (no parallelization)")
)

message("; Reading arguments from command line.")
opt_parser = optparse::OptionParser(option_list = option_list)
opt = optparse::parse_args(opt_parser)

# set variable names

ce_path             <- opt$cageexp_object
range_min           <- opt$range_min
range_max           <- opt$range_max
method              <- opt$method
t_norm              <- opt$t_norm
alpha               <- opt$alpha
sample_num_thr      <- opt$sample_num_thr
ctss_thr            <- opt$ctss_thr
distclu_maxDist     <- opt$distclu_maxDist
keepSingletonsAbove <- opt$keepSingletonsAbove
iqlow               <- opt$iq_low
iqhigh              <- opt$iq_high
iqw_tpm_threshold   <- opt$iqw_tpm_threshold
consensus_thr       <- opt$consensus_thr
consensus_dist      <- opt$consensus_dist
cons_full_span      <- tolower(as.character(opt$cons_full_span)) %in% c("true", "t", "yes", "1")
threshold_is_tpm    <- tolower(as.character(opt$threshold_is_tpm)) %in% c("true", "t", "yes", "1")
sort_samples        <- tolower(as.character(opt$sort_samples)) %in% c("true", "t", "yes", "1")
tx_annotation       <- opt$annotation
project_dir         <- opt$project_dir
bsgenome            <- opt$bsgenome
num_core            <- opt$num_core

# import functions
# installing BSgenome
source(file.path(project_dir, "bin/install_bsgenome.R"))

# for analysis
# source(file.path(project_dir, "bin/cager_merge_replicates.R"))
source(file.path(project_dir, "bin/cager_normalization.R"))
source(file.path(project_dir, "bin/plot_saving.R"))
source(file.path(project_dir, "bin/qc_plots.R"))
source(file.path(project_dir, "bin/cager_clustering.R"))
source(file.path(project_dir, "bin/cager_consensus_clustering.R"))
source(file.path(project_dir, "bin/cager_track_export.R"))

reference_name <- install_bsgenome(bsgenome)

# Create folders for organized analysis
dir.create(file.path("plots"))
dir.create(file.path("tracks"))
dir.create(file.path("tables"))
dir.create(file.path("intermediate_cagerobj"))

# Read in CAGEexp object
ce <- readRDS(ce_path)

# Normalization
ce <- cager_normalization(
    ce=ce,
    rangeMin=range_min,
    rangeMax=range_max,
    method=method,
    t_norm=t_norm,
    user_alpha=alpha)

# CTSS clustering
# uses functions from qc_plots.R
ce <- cager_clustering(
    ce=ce,
    iqw_plot_lim=c(0, 150),
    sample_num_thr=sample_num_thr,
    ctss_thr=ctss_thr,
    threshold_is_tpm=threshold_is_tpm,
    distclu_maxDist=distclu_maxDist,
    keepSingletonsAbove=keepSingletonsAbove,
    iqw_tpm_threshold=iqw_tpm_threshold,
    num_core=num_core,
    iqlow=iqlow,
    iqhigh=iqhigh,
    sort_samples=sort_samples)

# Consensus clustering of clustered CTSS, with two or more samples. With one sample the pipeline skips it,
# with everything made from the consensus clusters (their tables and track here, the table and plots of
# CAGER_TAGCLUSTER_QC); enhancer calling then uses the sample's tag clusters as the promoter set. The report says so. The reason: CAGEr 2.19.2's
# aggregateTagClusters() stops with one sample ("The expression data must match the CAGEexp object, with
# samples in the same order").
several_samples <- length(CAGEr::sampleLabels(ce)) >= 2
if (several_samples) {
    ce <- consensus_clustering(
        ce=ce,
        tpmThreshold=consensus_thr,
        maxDist=consensus_dist,
        tx_annotation=tx_annotation,
        num_core=1,
        iqlow=iqlow,
        iqhigh=iqhigh,
        cons_full_span=cons_full_span)
} else {
    message("; Skipped: consensus clustering, with its tables and track, because this run has one sample.")
}

# The sample names, in CAGEr's order (sampleLabels()), one per line, for the CAGEr report: with them the
# report does not need to load a CAGEr object (CAGER_REPORT runs in another container, with another CAGEr).
writeLines(unname(CAGEr::sampleLabels(ce)), "sample_labels.txt")

# save output
# RDS
saveRDS(ce, file = "intermediate_cagerobj/normalized_clustered_cagexp.rds")

# Track export (bigwig and bed)
export_tagclusters(ce, iqlow, iqhigh)
if (several_samples) {
    export_consensus_clusters(ce)
}
