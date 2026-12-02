//
// Removing reads which do not start with G
//

process READ_REMOVAL {
    label 'process_single'    // single-threaded Python, little memory
    stageInMode 'copy'

    // Python 3, bash and ps only; built from modules/local/read_removal/Dockerfile and shared by
    // READ_REMOVAL, RELATIVISATION and WRITE_SAMPLE_LIST. The registry is written out because
    // nextflow.config sets quay.io as the default registry.
    container "docker.io/sviatsidorov/cageseq-utils:1.0.0"

    input:
    tuple val(meta), path(input_fastq)

    output:
    tuple val(meta), path("filtered_output.fastq*.gz"), emit: reads
    tuple val("${task.process}"), val('python'), eval("python3 --version | sed 's/Python //'"), emit: versions_python, topic: versions

    script:
    if (meta.single_end) {
        """
        remove_non_g_fastq_se.py -f ${input_fastq} -b 'G'
        """
    } else {
        """
        remove_non_g_fastq_pe.py -f ${input_fastq[0]} -r ${input_fastq[1]} -b 'G'
        """
    }
}
