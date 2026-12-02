#' Extract CTSS score per sample per region

overlapper <- function(ce, sample){
    ctss <- CAGEr::CTSSnormalizedTpmGR(ce, sample=sample)
    overlap <- GenomicRanges::findOverlaps(
            query = consensusClustersGR(ce),
            subject = ctss)
    grouped_scores <- extractList(score(ctss), overlap)
    return(grouped_scores)
}

sum_scores_per_location <- function(scores){
    # sum values
    result_vector <- numeric(length(scores))
    # Loop through each element and add the value at the correct position
    for (i in seq_along(scores)) {
        result_vector[i] <- sum(as.numeric(scores[[i]]))
    }
    return(result_vector)
}

# Replace scores in consensus clusters with the sum of normalized CTSS scores
score_from_ctss <- function(ce){
    # use normalized CTSS to calculate and update score
    ctss_score_df <- data.frame(names = names(consensusClustersGR(ce)))
    sample_sum <- 0

    for (sample in CAGEr::sampleLabels(ce)){
        new_scores <- overlapper(ce, sample)
        ctss_score_df[[sample]] <- sum_scores_per_location(new_scores)
        sample_sum <- sample_sum + ctss_score_df[[sample]]
    }

    write.csv(
        ctss_score_df,
        "tables/consensus_cluster_per_sample_ctss.csv",
        row.names = FALSE,
        quote = FALSE)

    # Convert to Rle and assign to consensus cluster
    # add to a new column called ctss_score
    elementMetadata(consensusClustersGR(ce))[["ctss_score"]] <- Rle(sample_sum)

    return(ce)
}

#' Replace CAGEr's internal .CCtoSE() with a copy that works with one sample
#'
#' WORKAROUND for a bug in CAGEr 2.8.0 to 2.21.0 (checked in 2.19.2, the version in the pipeline's image
#' docker.io/nikitinpavel/cager:0.7.1). Remove this function and its call in consensus_clustering() when the
#' pipeline runs a CAGEr in which the bug is fixed.
#'
#' The bug: aggregateTagClusters() builds the expression table of the consensus clusters in .CCtoSE(), whose
#' helper .rowsumAsMatrix() subsets the CTSS table with DF[names != "", ]. With one sample the table has one
#' column, and the subsetting (drop = TRUE by default) turns it into a vector, which loses the sample name;
#' consensusClustersSE<- then stops with "The expression data must match the CAGEexp object, with samples in
#' the same order." It is a regression of CAGEr issue #16 (https://github.com/charles-plessy/CAGEr/issues/16):
#' commit 7d61e3a (2020, CAGEr 1.30.0) had fixed it with drop = FALSE, and commit 7c8b145 (2023, CAGEr 2.8.0)
#' rewrote the helper without it (R/AggregationMethods.R, line 176 in CAGEr's devel branch at f83a1fb).
#'
#' The fix: the method below is CAGEr 2.19.2's .CCtoSE() for RangedSummarizedExperiment, unchanged except for
#' drop = FALSE in .rowsumAsMatrix(). With two or more samples drop has no effect, so the results are the same
#' as CAGEr's. The CAGEr namespace is locked, so setMethod() cannot replace the method from a script;
#' trace(edit = ) installs the replacement in CAGEr's own methods table, where aggregateTagClusters() finds it.
override_CCtoSE_for_one_sample <- function() {
    fixed_CCtoSE <- function(se, consensus.clusters) {
        if (is.null(assays(se)[["normalizedTpmMatrix"]]))
            stop("Needs normalised data; run ", sQuote("normalizeTagCount()"), " first.")
        if (is.null(rowRanges(se)$cluster))
            rowRanges(se)$cluster <- ranges2names(rowRanges(se), consensus.clusters)
        .rowsumAsMatrix <- function(DF, names) {
            # First, remove CTSS that do not match clusters; drop = FALSE keeps a one-column table a table
            DF <- DF[names != "", , drop = FALSE]
            names <- names[names != ""]
            rs <- rowsum(as.data.frame(DF), as.factor(names), reorder = FALSE)
            as.matrix(rs)
        }
        counts <- .rowsumAsMatrix(assays(se)[["counts"]], rowRanges(se)$cluster)
        norm   <- .rowsumAsMatrix(assays(se)[["normalizedTpmMatrix"]], rowRanges(se)$cluster)
        SummarizedExperiment(rowRanges = consensus.clusters[rownames(counts)],
                             assays    = SimpleList(counts = counts, normalized = norm))
    }
    # evaluate the replacement in CAGEr's namespace, as the original method is
    environment(fixed_CCtoSE) <- asNamespace("CAGEr")
    suppressMessages(trace(".CCtoSE", signature = "RangedSummarizedExperiment",
                           where = asNamespace("CAGEr"),
                           edit = function(name, file, title) fixed_CCtoSE))
    message("; CAGEr's internal .CCtoSE() is replaced by the pipeline's copy with drop = FALSE ",
            "(bin/cager_consensus_clustering.R), so that consensus clustering works with one sample ",
            "(CAGEr ", as.character(packageVersion("CAGEr")), ", CAGEr issue #16).")
    invisible(NULL)
}

#' Consensus clustering of CTSS across samples
#'
#' @param ce normalized CAGEexp object
#' @param tpmThreshold Threshold for calling consensus clusters (in aggregateTagClusters function)
#' @param maxDist Maximum distance for calling consensus clusters (in aggregateTagClusters function)
#' @param tx_annotation SQLite file with a TxDb genome annotation package
#' @param cons_full_span If TRUE, aggregate tag clusters into consensus clusters
#'   using their whole span (qLow/qUp set to NULL) instead of the interquantile
#'   range bounded by iqlow/iqhigh (the default, FALSE).
#' @return ce clustered CAGEexp object
#' @examples
#' consensus_clustering(
#' ce,
#' tpmThreshold = 5,
#' maxDist = 100,
#' tx_annotation = "annotation_from_gtf.sqlite",
#' num_core = 4)

consensus_clustering <- function(
        ce,
        tpmThreshold,
        maxDist,
        tx_annotation,
        num_core,
        iqlow,
        iqhigh,
        cons_full_span = FALSE){

    multicore <- TRUE
    if(num_core < 2){
        multicore <- FALSE
        num_core <- NULL
    }

    # When cons_full_span is TRUE, the interquantile boundaries are not used for
    # aggregation: passing qLow/qUp = NULL makes CAGEr aggregate tag clusters on
    # their whole span. Otherwise the iqlow/iqhigh interquantile range is used.
    if (cons_full_span) {
        agg_qLow <- NULL
        agg_qUp  <- NULL
    } else {
        agg_qLow <- iqlow
        agg_qUp  <- iqhigh
    }

    # CAGEr 2.19.2's aggregateTagClusters() fails with one sample; see override_CCtoSE_for_one_sample()
    override_CCtoSE_for_one_sample()
    ce <- CAGEr::aggregateTagClusters(
        ce,
        tpmThreshold = tpmThreshold,
        qLow = agg_qLow,
        qUp = agg_qUp,
        maxDist = maxDist)

    ce <- score_from_ctss(ce)

    # Read in TxDb object
    tx_annotation_obj <- loadDb(tx_annotation)
    ce <- annotateConsensusClusters(
        ce,
        tx_annotation_obj)

    ce <- CAGEr::cumulativeCTSSdistribution(
        ce,
        clusters = "consensusClusters",
        useMulticore = multicore,
        nrCores = num_core)
    ce <- CAGEr::quantilePositions(
        ce,
        clusters = "consensusClusters",
        qLow = iqlow,
        qUp = iqhigh,
        useMulticore = multicore,
        nrCores = num_core)

    return(ce)
}
