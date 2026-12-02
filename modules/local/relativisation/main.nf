//
// Modifying sample sheet for relative inputs for processing
//

process RELATIVISATION {
    label 'process_single'    // single-threaded Python, little memory
    stageInMode 'copy'

    // Python 3, bash and ps only; built from modules/local/read_removal/Dockerfile and shared by
    // READ_REMOVAL, RELATIVISATION and WRITE_SAMPLE_LIST. The registry is written out because
    // nextflow.config sets quay.io as the default registry.
    container "docker.io/sviatsidorov/cageseq-utils:1.0.0"

    input:
    path sample_file

    // Published as cager_sample_list/cager_sample_list_cageronly.csv: a name of its own, so that it never
    // overwrites the cager_sample_list.csv that a maponly or fullpipeline run writes to the same directory
    // (a run that shares an output directory with a maponly run would otherwise replace that list, which
    // holds full paths, with this one, which holds file names only and cannot be used as an input).
    output:
    path "cager_sample_list_cageronly.csv"

    script:
    """
    make_paths_relative.py -f "${sample_file}"
    mv sample_list_relativepath.csv cager_sample_list_cageronly.csv
    """
}
