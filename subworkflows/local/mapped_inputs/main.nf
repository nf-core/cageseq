//
// Create channel from mapping file content
//

workflow MAPPED_INPUTS {
    take:
    sample_file

    main:
    input_files = sample_file
        .splitCsv( header:true , sep:',')
        .map { row -> create_sample_channel(row) }

    emit:
    input_files
}

def create_sample_channel(LinkedHashMap row) {
    // bigWig layout: the two files of a sample in the columns path1 and path2.
    if (row.containsKey('path2')) {
        return [file(row.path1), file(row.path2)]
    }
    // BAM layout: one file in the column path. The layout of the list is checked at the
    // start of the run (validateCagerSampleList in utils_nfcore_cageseq_pipeline).
    return [file(row.path)]
}
