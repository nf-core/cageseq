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
    // ext.read1_pair_rule (paired-end reads with the MAPQ filter on): a pair is kept, both mates, when its read 1
    // has MAPQ 20 or more, and dropped otherwise (bin/read1_pair_filter.awk); samtools collate first puts the
    // mates of each pair next to each other. Otherwise samtools view judges each record alone with ext.args.
    if (task.ext.read1_pair_rule) {
        """
        samtools collate -O -u --threads ${task.cpus-1} $input \\
            | samtools view -h - \\
            | read1_pair_filter.awk \\
            | samtools view --threads ${task.cpus-1} -b $args -o ${prefix}.${file_type} -
        """
    } else {
        """
        samtools \\
            view \\
            --threads ${task.cpus-1} \\
            -b \\
            $args \\
            -o ${prefix}.${file_type} \\
            $input
        """
    }

    stub:
    def prefix = "${meta.id}_mapq"
    def file_type = "bam"
    """
    touch ${prefix}.${file_type}
    """
}
