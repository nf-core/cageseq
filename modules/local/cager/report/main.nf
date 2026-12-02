// Creating markdown report from results

process CAGER_REPORT {
    label 'process_medium'
    stageInMode 'copy'

    input:
    path rmarkd_template
    tuple path(tss_hm_ta_plots), path(tss_hm_ta_data)
    path tag_corr_m
    tuple path(cc_iqw_rc_plots), path(cc_txt), path(cc_iqw_rc_data)
    tuple path(tca_dn_n_plots), path(tca_dn_n_data)
    path tagcluster_corr_m
    tuple path(enhancer_plots), path(enhancer_data)
    path sample_labels    // the sample names in CAGEr's order, one per line (CAGER_PROCESSING)

    output:
    path "*.html", emit: html
    tuple val("${task.process}"), val('R'), eval("R --version | sed -n '1s/R version \\([0-9.]*\\).*/\\1/p'"), emit: versions_r, topic: versions
    tuple val("${task.process}"), val('R_rmarkdown'), eval('Rscript -e "cat(as.character(packageVersion(\'rmarkdown\')))"'), emit: versions_rmarkdown, topic: versions

    script:
    // The R code is written to a file and run with Rscript from a Bash script, not through an
    // Rscript shebang: Nextflow evaluates the two version outputs above (type eval) only for
    // Bash scripts. The delimiter is quoted, so Bash leaves the R code as it is.
    """
    # alpha is an empty string when the user did not set it; the template tells the two cases apart
    cat <<'END_R_CODE' > render_report.R
    library(rmarkdown)

    corrplot_tagCountThreshold <- '${params.corrplot_tagCountThreshold}'
    norm_range_min <- '${params.norm_range_min}'
    norm_range_max <- '${params.norm_range_max}'
    norm_method <- '${params.norm_method}'
    t_norm <- '${params.t_norm}'
    alpha <- '${params.alpha != null ? params.alpha : ''}'
    sample_num_thr <- '${params.sample_num_thr}'
    ctss_thr <- '${params.ctss_thr}'
    threshold_is_tpm <- '${params.threshold_is_tpm}'
    distclu_maxDist <- '${params.distclu_maxDist}'
    keepSingletonsAbove <- '${params.keepSingletonsAbove}'
    iq_low <- '${params.iq_low}'
    iq_high <- '${params.iq_high}'
    cons_full_span <- '${params.cons_full_span}'
    iqw_tpm_threshold <- '${params.iqw_tpm_threshold}'
    tssregion_up <- '${params.tssregion_up}'
    tssregion_down <- '${params.tssregion_down}'
    tsslogo_upstream <- '${params.tsslogo_upstream}'
    consensus_dist <- '${params.consensus_dist}'
    consensus_thr <- '${params.consensus_thr}'
    cfBalanceThreshold <- '${params.cfBalanceThreshold}'
    unexpressed <- '${params.unexpressed}'
    minSamples <- '${params.minSamples}'
    sort_samples <- '${params.sort_samples}'
    sample_labels <- readLines('${sample_labels}')

    rmarkdown::render('${rmarkd_template}')
    END_R_CODE

    Rscript render_report.R
    """

    stub:
    """
    touch ${rmarkd_template.baseName}.html
    """
}
