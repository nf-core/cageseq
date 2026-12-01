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

    // One naming scheme for the whole folder (folderReadNaming below): the files with _R1/_R2 if
    // there are any, otherwise those with _1/_2. The folder holds paired-end data if a file of
    // that scheme marks a second read.
    def naming = folderReadNaming(infolder)
    def singleEnd = !naming.paired

    ch_fastq = channel
        .fromFilePairs(
            naming.pattern,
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

//
// Naming scheme of the FASTQ files in a folder given with --infolder. Illumina's _R1/_R2 if any
// file name has it; otherwise _1/_2. Only the files of that one scheme are read. Both patterns
// together let a single-end folder whose names hold _2 elsewhere (a date such as _20171106)
// count as paired-end, and its samples were then paired with each other. files() returns the
// list of matching files. Also used by validateFolderReadType() at the start of the run.
//
def folderReadNaming(String infolder) {
    def illumina = files("${infolder}/**_R{1,2}*fastq.gz").size() > 0
    return [
        pattern: illumina ? "${infolder}/**_R{1,2}*fastq.gz" : "${infolder}/**_{1,2}*fastq.gz",
        // the read marker in a file name: the last _R1/_R2, or the last _1/_2
        marker: illumina ? /^(.*)_R([12])(.*)$/ : /^(.*)_([12])(.*)$/,
        paired: files(illumina ? "${infolder}/**_R2*fastq.gz" : "${infolder}/**_2*fastq.gz").size() > 0,
    ]
}
