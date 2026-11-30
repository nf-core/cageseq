//
// Processing of files after mapping
//

include { SAMTOOLS_SORT } from '../../../modules/nf-core/samtools/sort/main.nf'
include { SAMTOOLS_INDEX } from '../../../modules/nf-core/samtools/index/main.nf'

workflow SAMTOOLS_PROCESSING {
    take:
        ch_aligned
        ch_fasta
        ch_for_cager

    main:

        ch_index_format = channel.value("bai")

        // ch_fasta has to be a value channel, so that the same reference is used for
        // every BAM in ch_aligned; with a queue channel SAMTOOLS_SORT would run for the
        // first sample only. The main workflow passes a value channel on every route
        // (ch_fasta_for_samtools: ch_fasta.first(), or channel.value(...) without --fasta).
        SAMTOOLS_SORT(ch_aligned, ch_fasta, ch_index_format)
        SAMTOOLS_INDEX (SAMTOOLS_SORT.out.bam)
        ch_bam_bai = SAMTOOLS_SORT.out.bam.join(SAMTOOLS_INDEX.out.bai)
        if (params.bowtie2) {
            ch_for_cager = SAMTOOLS_SORT.out.bam
        }

    emit:
        ch_for_cager
        ch_bam_bai

}
