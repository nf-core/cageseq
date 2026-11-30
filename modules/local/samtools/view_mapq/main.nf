process SAMTOOLS_VIEW_MAPQ {
    tag "$meta.id"
    label 'process_low'

    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/samtools:1.20--h50ea8bc_0' :
        'biocontainers/samtools:1.20--h50ea8bc_0' }"

    input:
    tuple val(meta), path(input)

    output:
    tuple val(meta), path("*.bam"),  emit: bam
    tuple val("${task.process}"), val('samtools'), eval("samtools version | sed '1!d;s/.* //'"), emit: versions_samtools, topic: versions

    script:
    def args = task.ext.args ?: ''
    def prefix = "${meta.id}_mapq"
    def file_type = "bam"
    """
    samtools \\
        view \\
        --threads ${task.cpus-1} \\
        -b \\
        $args \\
        -o ${prefix}.${file_type} \\
        $input
    """

    stub:
    def prefix = "${meta.id}_mapq"
    def file_type = "bam"
    """
    touch ${prefix}.${file_type}
    """
}
