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
                def (sample_name, lane) = folderSampleName(old_meta, fastq.name)
                def lane_n_fastq = tuple(lane, fastq)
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
                // The files of a sample in lane order (L001, L002, ...), then by file name, whatever order
                // fromFilePairs emitted them in; the order decides the order of the reads after CAT_FASTQ.
                // A name without a lane token has its file name in place of the lane.
                def in_lane_order = lane_n_fastq.sort(false) { a, b ->
                    (a[0].toString() <=> b[0].toString()) ?: (a[1].toString() <=> b[1].toString())
                }
                def fastq = in_lane_order*.getAt(1).flatten()
                [meta, fastq] }

    emit:
    ch_fastq
}

//
// Sample name and lane of a FASTQ file of the folder, from the grouping key of fromFilePairs (the part of the
// file name before the read token, e.g. WT_rep1_L001 for WT_rep1_L001_R1_001.fastq.gz or .fq.gz) and the file name
// (fastq_name: a list of two names for paired-end files).
//   1. A lane token at the end of the key, _L followed by three digits, is removed and kept as the lane.
//   2. The rest is split at the underscores; the sample name is its first --sample_name_fields fields. A key
//      with fewer fields stops the run with a message that names the file.
//   3. Without a lane token, the file name stands in for the lane (it only orders the files of a sample).
// Used by INPUT_FROM_FOLDER and, at the start of the run, by validateFolderReadType(), so that both derive the
// same names and a name that cannot be derived stops the run before any task.
// Before round 3 (item 11), the last field of every key with more than one field was dropped as the lane, an
// L00<digit> anywhere in the file name was required (index is out of range without one), and the token was
// then discarded: CTRL001_rep1 and CTRL001_rep2 with 2 fields became one sample, CTRL001.
//
def folderSampleName(String key, fastq_name) {
    def num_fields_of_interest = "$params.sample_name_fields".toInteger()
    def lane_match = key =~ /^(.*)_(L\d{3})$/
    def has_lane = lane_match.matches()
    def base = has_lane ? lane_match.group(1) : key
    def fields = base.split('_') as List
    if (fields.size() < num_fields_of_interest) {
        def file_name = fastq_name instanceof List ? fastq_name[0] : fastq_name
        error("File '${file_name}' in --infolder has ${fields.size()} field${fields.size() == 1 ? '' : 's'} " +
            "before the lane and read tokens (${fields.collect { field -> "'${field}'" }.join(', ')}), and " +
            "--sample_name_fields asks for ${num_fields_of_interest}. Give --sample_name_fields " +
            "${fields.size()} or fewer, or rename the files.")
    }
    def lane = has_lane ? lane_match.group(2) : fastq_name.toString()
    return [fields[0..<num_fields_of_interest].join('_'), lane]
}

//
// Naming scheme of the FASTQ files in a folder given with --infolder. Illumina's _R1/_R2 if any
// file name has it; otherwise _1/_2. Only the files of that one scheme are read. Both patterns
// together let a single-end folder whose names hold _2 elsewhere (a date such as _20171106)
// count as paired-end, and its samples were then paired with each other. files() returns the
// list of matching files. Also used by validateFolderReadType() at the start of the run.
//
def folderReadNaming(String infolder) {
    // file names ending in fastq.gz or fq.gz (Slava, 2026-12-03); the two never match the same file
    def ext = '{fastq,fq}.gz'
    def illumina = files("${infolder}/**_R{1,2}*${ext}").size() > 0
    return [
        pattern: illumina ? "${infolder}/**_R{1,2}*${ext}" : "${infolder}/**_{1,2}*${ext}",
        // the read marker in a file name: the last _R1/_R2, or the last _1/_2
        marker: illumina ? /^(.*)_R([12])(.*)$/ : /^(.*)_([12])(.*)$/,
        paired: files(illumina ? "${infolder}/**_R2*${ext}" : "${infolder}/**_2*${ext}").size() > 0,
    ]
}
