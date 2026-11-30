//
// Modifying sample sheet for relative inputs for processing
//

process RELATIVISATION {
    label 'process_medium'
    stageInMode 'copy'

    // Python 3, bash and ps only; built from modules/local/read_removal/Dockerfile and shared by
    // READ_REMOVAL, RELATIVISATION and WRITE_SAMPLE_LIST. The registry is written out because
    // nextflow.config sets quay.io as the default registry.
    container "docker.io/sviatsidorov/cageseq-utils:1.0.0"

    input:
    path sample_file

    output:
    path "cager_sample_list.csv"

    script:
    """
    make_paths_relative.py -f "${sample_file}"
    mv sample_list_relativepath.csv cager_sample_list.csv
    """
}
