#!/usr/bin/env Rscript

#
# QC 2: Tag cluster annotation, nucleotide and dinucleotide composition
#


# Load libraries
required.libraries <- c(
    "optparse",
    "rlang",
    "CAGEr",
    "GenomicFeatures",
    "ChIPseeker",
    "Biostrings",
    "tidyr",
    "viridis",
    "tidyverse",
    "ggplot2",
    "dplyr"
    )

for (lib in required.libraries) {
    suppressPackageStartupMessages(library(lib, character.only=TRUE, quietly = T))
}

# parse options
option_list = list(
    make_option(
        c("-i", "--cageexp_object"),
        type = "character",
        default = NULL,
        help = "Path to the CAGEexp object with tag clusters (Mandatory)"),
    make_option(
        c("-a", "--annotation"),
        type = "character",
        default = NULL,
        help = "TxDb SQLite file made from the GTF by the GTF2TXDB step (Mandatory)"),
    make_option(
        c("-b", "--bsgenome"),
        type = "character",
        default = NULL,
        help = "Name of the BSgenome version to be used (Mandatory)"),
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
        c("-u", "--tssregion_up"),
        type = "integer",
        default = -3000,
        help = "Upstream distance to consider into TSS region for ChIPseeker annotation. Should be negative (Default = -3000)"),
    make_option(
        c("-d", "--tssregion_down"),
        type = "integer",
        default = 3000,
        help = "Downstream distance to consider into TSS region for ChIPseeker annotation. Should be positive (Default = 3000)"),
    make_option(
        c("-l", "--tsslogo_upstream"),
        type = "integer",
        default = 35,
        help = "Upstream nucleotides to consider fot the TSS logo plot (Default = 35)"),
    make_option(
        c("-p", "--project_dir"),
        type = "character",
        default = 0,
        help = "Project directory, from which the analysis is run."),
    make_option(
        c("-t", "--corrplot_tagCountThreshold"),
        type = "double",
        default = 1,
        help = "Threshold for considering tags when calculating correlations of normalized CTSS (Default = 1)"),
    make_option(
        c("-r", "--ctss_thr"),
        type = "double",
        default = 1,
        help = "CTSS Tpm threshold used to select the high-fidelity CTSS set for the all-TSS dinucleotide plot. May be a non-integer positive number, e.g. 0.5 or 1.5 (Default = 1)"),
    make_option(
        c("-s", "--sample_num_thr"),
        type = "integer",
        default = 1,
        help = "Number of samples in which the CTSS threshold (ctss_thr) should be passed for the all-TSS dinucleotide plot (Default = 1)"),
    make_option(
        c("-T", "--threshold_is_tpm"),
        type = "character",
        default = "true",
        help = "Whether ctss_thr is in normalized tpm ('true', default) or in raw tag counts ('false'), as in the pre-clustering filter"),
    make_option(
        c("-O", "--sort_samples"),
        type = "character",
        default = "false",
        help = "If 'true', samples are shown in natural order in the plots; otherwise in the order of the sample list (Default = false)")
)

message("; Reading arguments from command line.")
opt_parser = optparse::OptionParser(option_list = option_list)
opt = optparse::parse_args(opt_parser)

# set variable names

ce_path         <- opt$cageexp_object
tx_annotation   <- opt$annotation
bsgenome        <- opt$bsgenome
iqlow           <- opt$iq_low
iqhigh          <- opt$iq_high
tssregion_up    <- opt$tssregion_up
tssregion_down  <- opt$tssregion_down
tsslogo_upstream    <- opt$tsslogo_upstream
project_dir     <- opt$project_dir
corrplot_tagCountThreshold <- opt$corrplot_tagCountThreshold
ctss_thr        <- opt$ctss_thr
sample_num_thr  <- opt$sample_num_thr
threshold_is_tpm <- tolower(as.character(opt$threshold_is_tpm)) %in% c("true", "t", "yes", "1")
sort_samples    <- tolower(as.character(opt$sort_samples)) %in% c("true", "t", "yes", "1")

# installing BSgenome
source(file.path(project_dir, "bin/install_bsgenome.R"))
# import functions for second quality control and plotting
source(file.path(project_dir, "bin/plot_saving.R"))
source(file.path(project_dir, "bin/cager_nucleotide_composition_functions.R"))
source(file.path(project_dir, "bin/qc_plots.R"))

# Create folders for organized analysis
dir.create(file.path("plots"))
dir.create(file.path("tracks"))
dir.create(file.path("tables"))
dir.create(file.path("intermediate_cagerobj"))

reference_name <- install_bsgenome(bsgenome)

# Read in TxDb object
tx_annotation_obj <- loadDb(tx_annotation)

# Read in CAGEexp object
ce <- readRDS(ce_path)

# plot PCA
# extract normalized data
count_mat <- CTSSnormalizedTpmDF(ce)
for (i in 1:ncol(count_mat)){
    count_mat[,i] <- as.vector(count_mat[,i])
}
count_matmat <- as.matrix(count_mat)

# The correlation of samples and the PCA plots of samples need two or more samples (one sample gives no
# correlation and no second principal component). With one sample they are skipped and their files are
# not written; the report says why.
n_samples <- length(CAGEr::sampleLabels(ce))
skip_message <- function(step) {
    message("; Skipped: ", step, ". It needs two or more samples, and this run has one.")
}
if (n_samples >= 2) {
    plot_correlation(
        datatype="norm_CTSS",
        dataframe=CTSSnormalizedTpmDF(ce),
        corrplot_tagCountThreshold=corrplot_tagCountThreshold)
    print("Normalized CTSS correlation plotted")
} else {
    skip_message("correlation of samples at the normalized tag count level")
}

if (n_samples >= 2) {
    pca_plot <- plot_pcs(count_matmat)
    save_plot(
        "CTSS_pca_plot.pdf",
        pca_plot
    )
    print("CTSS PCA plotted")
} else {
    skip_message("PCA of samples, based on normalized tag counts")
}


# extract tag clusters to GRanger object
sampleNames <- unname(CAGEr::sampleLabels(ce))
tag_clusters <- lapply(
    sampleNames,
    function (x) CAGEr::tagClustersGR(
        ce,
        sample = x,
        qLow = iqlow,
        qUp = iqhigh))
names(tag_clusters) <- sampleNames

# annotate peaks with chipseeker
peakAnno_list <- lapply(
    tag_clusters,
    function(x) ChIPseeker::annotatePeak(
        x,
        TxDb = tx_annotation_obj,
        tssRegion = c(tssregion_up, tssregion_down),
        sameStrand = TRUE,
        level = "transcript",
        genomicAnnotationPriority = c(
            "Promoter", "5UTR", "3UTR",
            "Exon", "Intron",
            "Downstream", "Intergenic"))
)

chipannot_plot <- ChIPseeker::plotAnnoBar(peakAnno_list)
save_plot(
    "chipseeker_tagCluster_annotation_plot.pdf",
    chipannot_plot
)

samplename <- names(peakAnno_list)[1]

# Plot sequence distribution at the dominant TSS for each sample
# "Promoter (<= 1kb)" is a proper annotation if tssRegion in annotatePeak is bigger than 1kb
# otherwise it would be just "Promoter"
# If there is only Promoter in the TxDb file, use that
if (abs(tssregion_up-tssregion_down) < 1000){
    promoter_annot <- "Promoter"
}else if ("Promoter (<=1kb)" %in% peakAnno_list[[samplename]]@annoStat$Feature) {
    promoter_annot <- "Promoter (<=1kb)"
}else{
    promoter_annot <- "Promoter"
}
for (sample in sampleNames){
    # Generating a TSS logo can fail (e.g. when a sample has no tag clusters
    # annotated as promoters). Rather than crashing the whole pipeline, record
    # the error to a published text file and drop a placeholder plot in the
    # spot the real logo would have occupied so the CAGEr report still renders.
    tryCatch({
        sample_annotation <- peakAnno_list[[sample]]@anno
        tsslogo_plot <- CAGEr::TSSlogo(
            sample_annotation |> subset(
                sample_annotation@elementMetadata$annotation == promoter_annot),
            upstream = tsslogo_upstream)
        # Shift the x-axis numbering one position to the right for non-positive
        # labels so that 0 is excluded: 0 -> -1, -1 -> -2, ... while positive
        # labels stay in place. Going from left to right the axis now jumps from
        # -1 straight to 1. Of the resulting numbers, keep only -1, 1 and the
        # multiples of 5 (positive and negative); the rest are blanked out.
        # CAGEr::TSSlogo stores the axis labels as a numeric vector on the scale
        # objects, so we relabel those in place.
        for (i in seq_along(tsslogo_plot$scales$scales)) {
            scale_labels <- tsslogo_plot$scales$scales[[i]]$labels
            if (!is.null(scale_labels) && is.numeric(scale_labels)) {
                shifted <- ifelse(
                    scale_labels <= 0, scale_labels - 1, scale_labels)
                keep <- shifted == -1 | shifted == 1 | shifted %% 5 == 0
                tsslogo_plot$scales$scales[[i]]$labels <- ifelse(
                    keep, as.character(shifted), "")
            }
        }
        # Add the sample name as a centered, black title. The font family is
        # left unset so it inherits the plot's base font (same as the rest of
        # the text). The size stays comfortably readable even with three columns
        # of logos without overwhelming the logo itself. Also bring the x-axis
        # numbers closer to the axis: a quarter of the default gap (tick length
        # 3pt and label margin 2.4pt).
        tsslogo_plot <- tsslogo_plot +
            ggtitle(sample) +
            theme(
                plot.title = element_text(
                    hjust = 0.5,
                    colour = "black",
                    size = 18),
                axis.ticks.length = grid::unit(0.75, "pt"),
                axis.text.x = element_text(margin = margin(t = 0.6)))
        save_plot(
            paste0(sample, "_tagcluster_dominantTSSlogos_plot.pdf"),
            tsslogo_plot,
            height = 10 / 1.5
        )
    }, error = function(e) {
        message("TSSlogo failed for ", sample, ": ", conditionMessage(e))
        save_error_log(
            paste0(sample, "_tagcluster_dominantTSSlogos_error.txt"), e)
        save_plot(
            paste0(sample, "_tagcluster_dominantTSSlogos_plot.pdf"),
            make_message_plot("Error occurred when generating the TSS logo"),
            height = 10 / 1.5
        )
    })
}

# dinculeotide composition
# If the dinucleotide frequency analysis or its plotting fails, log the error to
# a published text file and substitute a placeholder plot so the pipeline keeps
# running and the CAGEr report can still be generated.
tryCatch({
    weigthed_dinuc_vals_df <- extract_dinucleotide_information(
        ce, reference_name, qLow = iqlow, qUp = iqhigh)
    dinuclfreq_plot <- plot_dinucleotide_frequency(
        weigthed_dinuc_vals_df,
        title = NULL,
        sort_samples = sort_samples)
    save_plot(
        "dinucleotide_frequencies_plot.pdf",
        dinuclfreq_plot
    )
}, error = function(e) {
    message("Dinucleotide composition failed: ", conditionMessage(e))
    save_error_log("dinucleotide_frequencies_error.txt", e)
    save_plot(
        "dinucleotide_frequencies_plot.pdf",
        make_message_plot(
            "Error occurred when generating the dinucleotide frequency plot")
    )
})

# dinucleotide composition based on ALL high-fidelity TSSs (not only the dominant
# TSS of each tag cluster): every CTSS expressed at tpm > ctss_thr in at least
# sample_num_thr samples, weighted by its per-sample normalized tpm. Wrapped in
# the same tryCatch/placeholder pattern as the dominant-TSS plot above.
tryCatch({
    weigthed_dinuc_vals_all_df <- extract_dinucleotide_information_all_ctss(
        ce, reference_name, ctss_thr = ctss_thr, sample_num_thr = sample_num_thr,
        threshold_is_tpm = threshold_is_tpm)
    dinuclfreq_all_plot <- plot_dinucleotide_frequency(
        weigthed_dinuc_vals_all_df,
        title = NULL,
        sort_samples = sort_samples)
    save_plot(
        "dinucleotide_frequencies_all_tss_plot.pdf",
        dinuclfreq_all_plot
    )
}, error = function(e) {
    message("All-TSS dinucleotide composition failed: ", conditionMessage(e))
    save_error_log("dinucleotide_frequencies_all_tss_error.txt", e)
    save_plot(
        "dinucleotide_frequencies_all_tss_plot.pdf",
        make_message_plot(
            "Error occurred when generating the all-TSS dinucleotide frequency plot")
    )
})

# Consensus clustered CTSS quality plots: the table of consensus cluster expression, the number of
# consensus clusters per sample and the PCA. With one sample there are no consensus clusters (CAGER_PROCESSING
# skips consensus clustering when the run has one sample), so none of these is written.
if (n_samples >= 2) {

    consclustTpm <- CAGEr::consensusClustersTpm(ce)
    # save matrix of sample per consensus cluster TPM as a comma-separated table: the
    # cluster identifiers in a column called "names", as in
    # consensus_cluster_per_sample_ctss.csv, then one column per sample
    write.csv(
        data.frame(
            names = rownames(consclustTpm),
            as.matrix(consclustTpm),
            check.names = FALSE),
        file = "tables/consensus_clusters_tpm.csv",
        row.names = FALSE,
        quote = FALSE)
    print("Consensus cluster tpms saved")

    # count and plot the number of consensus clusters with signal
    sample_cons_ctss_count <- list()
    for (sample in CAGEr::sampleLabels(ce)) {
        sample_cons_ctss_count[[sample]] <- sum(
            as.vector(consclustTpm[,sample]) > 0)
    }
    sample_cons_ctss_count[["Union"]] <- dim(consclustTpm)[1]
    consensus_ctss_plot <- plot_number_of_tag_clusters(
        sample_tag_count=sample_cons_ctss_count,
        yaxistitle="Number of non-zero consensus clusters",
        mytitle="Non-zero consensus clusters per sample and their union",
        sort_samples=sort_samples)
    save_plot(
        "consensus_counts_plot.pdf",
        consensus_ctss_plot)
    print("Number of non-zero consensus clusters plotted")

    # plot PCAs
    pca_plot <- plot_pcs(consclustTpm)
    save_plot(
        "consensus_clusters_pca_plot.pdf",
        pca_plot)
    print("Consensus cluster PCA plotted")
} else {
    message("; Skipped: the consensus cluster table, count plot and PCA. This run has one sample, so consensus ",
            "clustering was not done.")
}
