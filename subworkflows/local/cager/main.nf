//
// CAGEr analysis steps
//
include { CAGER_READIN } from '../../../modules/local/cager/readin/main.nf'
include { CAGER_TAG_QC } from '../../../modules/local/cager/tag_qc/main.nf'
include { CAGER_PROCESSING } from '../../../modules/local/cager/processing/main.nf'
include { CAGER_TAGCLUSTER_QC } from '../../../modules/local/cager/tagcluster_qc/main.nf'
include { CAGER_REPORT } from "../../../modules/local/cager/report/main.nf"
include { CAGEFIGHTR_ENHANCER_CALLING } from '../../../modules/local/cagefightr/enhancer_calling/main.nf'


workflow CAGER {

    take:
        ch_bsgenome_file
        ch_bsgenome_name
        ch_sample_file
        ch_collected
        file_type       // 'bam' or 'bigwig': what the sample list holds, decided by the main workflow
        ch_txdb
        ch_versions

    main:

        // CAGEr analysis steps
        ch_data_type = channel.value(file_type)

        sample_table = ch_sample_file
            .splitCsv( header:true , sep:',')
            .map { row -> create_mapping_channel(row) }
            .collect()

        CAGER_READIN (
            ch_bsgenome_file,
            ch_bsgenome_name,
            sample_table,
            ch_data_type,
            ch_collected
        )

        cager_rds = CAGER_READIN.out.rds
        ch_versions = ch_versions.mix(CAGER_READIN.out.versions)

        CAGER_TAG_QC(cager_rds, ch_txdb, ch_bsgenome_file, ch_bsgenome_name)
        annotated_cager_rds = CAGER_TAG_QC.out.cager_rds
        ch_versions = ch_versions.mix(CAGER_TAG_QC.out.versions)
        // tag region annotation, correlations heatmap
        tra_ch_tss = CAGER_TAG_QC.out.plots
        // With one sample the correlation of samples is skipped and no matrix is written; the report then
        // gets an empty input in its place (and says that the step needs two or more samples)
        tag_corr_data = CAGER_TAG_QC.out.correlation_rds.ifEmpty([])

        CAGER_PROCESSING(annotated_cager_rds, ch_bsgenome_file, ch_bsgenome_name, ch_txdb)
        clustered_cager_rds = CAGER_PROCESSING.out.rds
        ch_versions = ch_versions.mix(CAGER_PROCESSING.out.versions)
        // reverse cumulative, iterquartile width, ctss counts
        ch_preproc_res = CAGER_PROCESSING.out.results

        CAGER_TAGCLUSTER_QC(clustered_cager_rds, ch_txdb, ch_bsgenome_file, ch_bsgenome_name)
        ch_versions = ch_versions.mix(CAGER_TAGCLUSTER_QC.out.versions)
        // tagcluster annotations, nucleotide frequencies, dinucleotide frequencies, TSSlogo
        ch_tagc_plots = CAGER_TAGCLUSTER_QC.out.plots
        tc_corr_data = CAGER_TAGCLUSTER_QC.out.correlation_rds.ifEmpty([])

        // enhancer calling
        CAGEFIGHTR_ENHANCER_CALLING(
            clustered_cager_rds,
            ch_txdb)
        ch_versions = ch_versions.mix(CAGEFIGHTR_ENHANCER_CALLING.out.versions)
        // enhancer calling plots
        // with one sample enhancer calling writes no plots; the report then gets empty inputs in their place
        enhancer_plots = CAGEFIGHTR_ENHANCER_CALLING.out.plots.ifEmpty([[], []])

        // R Markdown template of the report: the one bundled with the pipeline, unless
        // --markdown_path gives another
        ch_template = channel.fromPath(
            params.markdown_path ?: "${projectDir}/assets/cager_report.Rmd",
            checkIfExists: true)

        CAGER_REPORT(
            ch_template,
            tra_ch_tss,
            tag_corr_data,
            ch_preproc_res,
            ch_tagc_plots,
            tc_corr_data,
            enhancer_plots,
            CAGER_PROCESSING.out.sample_labels)
        ch_html = CAGER_REPORT.out.html

    emit:
        ch_html
        ch_versions

}

def create_mapping_channel(LinkedHashMap row) {
    def id = row.id
    def single_end = row.single_end
    def new_name = row.new_name
    // bigWig samples carry two paths in separate path1/path2 columns; BAM
    // samples carry a single "path" column.
    // Only the file names are handed on, so that cager_readin.R opens the copies
    // Nextflow stages into the task directory (path ch_collected). Those exist and
    // are complete when the task starts. The published files of the sample list may
    // still be being written, and they are visible in the container only if the
    // launch directory happens to be bound.
    if (row.containsKey('path2')) {
        return [id, single_end, file(row.path1).name, file(row.path2).name, new_name]
    }
    return [id, single_end, file(row.path).name, new_name]
}
