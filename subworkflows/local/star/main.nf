//
// Subworkflow to define flow from STAR
//

include { STAR_ALIGN } from '../../../modules/nf-core/star/align/main.nf'
include { STAR_GENOMEGENERATE } from '../../../modules/nf-core/star/genomegenerate/main.nf'
include { UCSC_WIGTOBIGWIG } from '../../../modules/nf-core/ucsc/wigtobigwig/main.nf'

workflow STAR {

    take:
        ch_reads_to_align
        ch_fasta
        ch_index
        ch_gtf
        ch_chrom_sizes
        ch_multiqc_files

    main:

        ch_genome_name = channel.of(params.genome_name)

        sample_meta = ch_reads_to_align.map{ meta, _fastq ->
            [meta]}

        if (!params.index) {
            STAR_GENOMEGENERATE (
                ch_fasta,
                ch_genome_name.combine(ch_gtf)
            )
            ch_index = sample_meta.combine(STAR_GENOMEGENERATE.out.index.map { it -> it[1] })
        }

        STAR_ALIGN (
            ch_reads_to_align,
            ch_index,
            sample_meta.combine(ch_gtf),
            false,
            // Read group fields PL and CN. Both parameters are empty by default, and STAR_ALIGN
            // writes no field for an empty value. `?: ''` keeps a null (a parameter left blank
            // in a params file) from reaching the process, which Nextflow would refuse.
            params.seq_platform ?: '',
            params.seq_center ?: ''
        )

        ch_aligned = STAR_ALIGN.out.bam_sorted_aligned

        ch_multiqc_files = ch_multiqc_files.mix(STAR_ALIGN.out.log_final.collect{ it -> it[1] })

        ch_chrom_sizes_for_wig = ch_chrom_sizes.map{ _meta, sizes ->
            sizes}

        wigs = STAR_ALIGN.out.wig

        if (params.unique_only){
            wigs_for_conversion = wigs.map{ meta, wig_files ->
                def wigs_to_use = [wig_files[0], wig_files[1]]
                [meta, wigs_to_use]
            }
        } else {
            wigs_for_conversion = wigs.map{ meta, wig_files ->
                def wigs_to_use = [wig_files[2], wig_files[3]]
                [meta, wigs_to_use]
            }
        }

        UCSC_WIGTOBIGWIG (
            wigs_for_conversion,
            ch_chrom_sizes_for_wig
        )

        bigwig_ch_for_cager = UCSC_WIGTOBIGWIG.out.bw

        // UCSC_WIGTOBIGWIG writes its version to a versions.yml file and not to the versions
        // topic, so the file is handed to the main workflow, which collates the versions.
        ch_versions = UCSC_WIGTOBIGWIG.out.versions

    emit:
        bigwig_ch_for_cager
        ch_aligned
        ch_multiqc_files
        ch_versions
}
