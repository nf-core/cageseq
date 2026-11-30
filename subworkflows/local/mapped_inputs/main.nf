//
// Create channel from mapping file content
//

include { pathFieldFiles } from '../utils_nfcore_cageseq_pipeline/main.nf'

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
    // A path column: one BAM file, or the older bigWig layout with both files of the sample
    // in one bracketed field. The list is checked at the start of the run
    // (validateCagerSampleList), so every row holds one file or every row two.
    return pathFieldFiles(row.path).collect { name -> file(name) }
}
