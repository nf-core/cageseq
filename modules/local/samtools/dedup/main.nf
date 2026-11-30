process SAMTOOLS_DEDUP {
    tag "$meta.id"
    label 'process_low'

    input:
    tuple val(meta), path(bam)

    output:
    tuple val(meta), path("*.bam"), emit: bam
    path "*_dedup_stats.txt"      , emit: txt
    tuple val("${task.process}"), val('samtools'), eval("samtools version | sed '1!d;s/.* //'"), emit: versions_samtools, topic: versions

    script:
    def args = task.ext.args ?: ''
    args = params.dist ? "${args} -d ${params.dist}" : args
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    samtools \\
        markdup \\
        $args \\
        -s -f ${prefix}_dedup_stats.txt \\
        -@ $task.cpus \\
        $bam \\
        ${prefix}.bam
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.bam
    touch ${prefix}_dedup_stats.txt
    """
}
