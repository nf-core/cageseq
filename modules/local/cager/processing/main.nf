//
// Calling of tag clusters with CAGEr
//

process CAGER_PROCESSING {
    // CPUs and memory from process_medium (6 CPUs reach CAGEr through --num_core), time from process_verylong
    label 'process_medium'
    label 'process_verylong'
    stageInMode 'copy'

    input:
    path cager_obj
    path bsgenome_file
    val bsgenome_name
    path txdb

    output:
    path "intermediate_cagerobj/normalized_clustered_cagexp.rds",        emit: rds
    // the sample names for the CAGEr report (not published)
    path "sample_labels.txt",                                            emit: sample_labels
    tuple path("plots/*.pdf"), path("plots/*.txt"), path("plots/*plot.rds"), emit: results
    // with one sample there is no consensus clustering and so no table (tables/*.csv); arity allows none
    tuple path("tracks/*.bw"), path("tracks/*.bed"), path("tables/*.csv", arity: '0..*'), emit: tracks
    path "versions.yml", emit: versions

    script:
    // --alpha reaches the R script only when the user set it. Unset, the option is left out
    // (not passed as the text 'null'), and the script fits alpha from the data.
    def alpha_option = params.alpha != null ? "--alpha ${params.alpha}" : ''
    """
    if [ -z ${bsgenome_name} ]
    then
        bsgenome=${bsgenome_file}
    else
        bsgenome=${bsgenome_name}
    fi

    cager_processing.R  \
        --cageexp_object ${cager_obj} \
        --range_min ${params.norm_range_min} \
        --range_max ${params.norm_range_max} \
        --method ${params.norm_method} \
        --t_norm ${params.t_norm} \
        ${alpha_option} \
        --sample_num_thr ${params.sample_num_thr} \
        --ctss_thr ${params.ctss_thr} \
        --threshold_is_tpm ${params.threshold_is_tpm} \
        --distclu_maxDist ${params.distclu_maxDist} \
        --keepSingletonsAbove ${params.keepSingletonsAbove} \
        --iq_low ${params.iq_low} \
        --iq_high ${params.iq_high} \
        --iqw_tpm_threshold ${params.iqw_tpm_threshold} \
        --consensus_thr ${params.consensus_thr} \
        --consensus_dist ${params.consensus_dist} \
        --cons_full_span ${params.cons_full_span} \
        --sort_samples ${params.sort_samples} \
        --annotation ${txdb} \
        --project_dir ${projectDir} \
        --bsgenome \${bsgenome} \
        --num_core ${task.cpus}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        Bash: \$(echo "\$BASH_VERSION")
        R: \$(R --version | head -1 | awk '{print \$3}')
        R_CAGEr: \$(Rscript -e 'packageVersion("CAGEr")' | awk '{print \$2}' | tr -d "‘’")
    END_VERSIONS
    """

    stub:
    """
    mkdir -p intermediate_cagerobj plots tracks tables
    touch intermediate_cagerobj/normalized_clustered_cagexp.rds
    touch sample_labels.txt
    for p in interquantile_width_tagclusters_plot reverse_cumulative_normalized_plot reverse_cumulative_plot tag_clusters_counts_plot; do
        touch plots/\$p.pdf plots/\$p.rds
    done
    touch plots/sample_tag_cluster_count.txt
    touch tables/consensus_cluster_per_sample_ctss.csv
    touch tracks/consensusClusters.bed
    touch tracks/stub_tagClusters.bed
    touch tracks/stub_raw_plus.bw tracks/stub_raw_minus.bw tracks/stub_normalized_plus.bw tracks/stub_normalized_minus.bw

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        Bash: \$(echo "\$BASH_VERSION")
        R: \$(R --version | head -1 | awk '{print \$3}')
        R_CAGEr: \$(Rscript -e 'packageVersion("CAGEr")' | awk '{print \$2}' | tr -d "‘’")
    END_VERSIONS
    """
}
