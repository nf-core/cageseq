//
// Create channel from folder
//

include { fixSampleName } from '../sample_names/main.nf'

workflow INPUT_FROM_FOLDER {

    take:
    infolder

    main:
    // Samples read from a folder are always put in natural order (S1, S2, ..., S10),
    // so --sort_samples has no effect here: say so once and carry on.
    if (params.sort_samples) {
        log.warn "Samples read from an input folder (--infolder) are sorted naturally by default " +
            "(S1, S2, ..., S10), so the --sort_samples option is ignored."
    }

    // The folder holds paired-end data if any file name marks a second read: _R2 (Illumina
    // naming) or, failing that, _2. files() always returns the list of matching files, so
    // its size is their number. (file() returns a list only when several files match, and
    // Nextflow warns when it is called with a glob pattern.)
    def any_R2_file = files("$infolder/**_R2*fastq.gz")
    def singleEnd = true
    if (any_R2_file.size() > 0){
        singleEnd = false
    }
    if (singleEnd){
        def any_2_file = files("$infolder/**_2*fastq.gz")
        if (any_2_file.size() > 0){
            singleEnd = false
        }
    }

    ch_fastq = channel
        .fromFilePairs(
            ["$infolder/**_R{1,2}*fastq.gz", "$infolder/**_{1,2}*fastq.gz"],
            size: singleEnd ? 1 : 2)
        .map{
            old_meta, fastq ->
                def meta = [:]
                def num_fields_of_interest = "$params.sample_name_fields".toInteger()
                def split_field_num = old_meta.split('_').size()
                def sample_name
                def lane_n_fastq
                if (split_field_num == 1 ){
                    sample_name = old_meta
                    lane_n_fastq = tuple(fastq.name, fastq)
                } else {
                    def num_fields_to_cut = split_field_num - num_fields_of_interest
                    num_fields_to_cut = num_fields_to_cut == 0 ? 2 : num_fields_to_cut + 1
                    sample_name = old_meta.split('_')[0..-num_fields_to_cut].join('_')
                    lane_n_fastq = tuple((fastq.name =~ /L00\d/)[0], fastq)
                }
                // Names derived from file names are corrected rather than rejected:
                // hyphens -> underscores, 'Sample' prefix for a leading digit.
                def (fixed_name, changes) = fixSampleName(sample_name)
                if (changes) {
                    log.warn "Sample name '${sample_name}', derived from the FASTQ file name(s) in --infolder, " +
                        "was changed to '${fixed_name}': ${changes.join('; ')}. " +
                        "Sample names must not contain hyphens and must not start with a digit."
                }
                meta.id = fixed_name
                meta.single_end = singleEnd
                [meta, lane_n_fastq] }
        .groupTuple()
        .map{
            meta, lane_n_fastq ->
                def fastq = lane_n_fastq*.getAt(1).flatten()
                [meta, fastq] }

    emit:
    ch_fastq
}
