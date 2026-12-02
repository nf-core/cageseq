//
// Write sample list to file
//

process WRITE_SAMPLE_LIST {
    label 'process_single'

    // Python 3, bash and ps only; built from modules/local/read_removal/Dockerfile and shared by
    // READ_REMOVAL, RELATIVISATION and WRITE_SAMPLE_LIST. The registry is written out because
    // nextflow.config sets quay.io as the default registry.
    container "docker.io/sviatsidorov/cageseq-utils:1.0.0"

    input:
    tuple val(meta), path(bw_or_bam)

    output:
    path("sample_list.csv")

    script:
    if ( bw_or_bam[1] != null )
        """
        line="${meta.id},${meta.single_end},${launchDir.resolve(params.outdir)}/bigwig/${bw_or_bam[0]},${launchDir.resolve(params.outdir)}/bigwig/${bw_or_bam[1]},${meta.id}"
        echo \$line > sample_list.csv
        """
    else
        """
        line="${meta.id},${meta.single_end},${launchDir.resolve(params.outdir)}/samtools_sort/${bw_or_bam[0]},${meta.id}"
        echo \$line > sample_list.csv
        """
}
