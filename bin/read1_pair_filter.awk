#!/usr/bin/awk -f
#
# read1_pair_filter.awk: the read-1 pair rule of the Bowtie 2 route for paired-end reads (round 3, item 4b).
#
# Reads SAM text in which the records of a read name are next to each other (samtools collate output) and keeps
# a read pair, both mates, when its primary read 1 (flag 0x40, not secondary 0x100 or supplementary 0x800) has a
# mapping quality of at least min_mapq (20). Otherwise both mates are dropped. Secondary and supplementary records
# are never written. Header lines pass unchanged, and no record is changed. So no mate is left without the other
# (an orphan mate arises when each record is judged on its own MAPQ, as samtools view -q does).
# CAGEr's getCTSS() judges a paired-end BAM file on read 1 too, so the pairs it can count are those kept here.
# Used by modules/local/samtools/view_mapq; prints the numbers of pairs kept and dropped on standard error.
#
BEGIN {
    FS = OFS = "\t"
    min_mapq = 20
    name = ""; n = 0; keep = 0; kept = 0; dropped = 0
}

# 1 when bit (a power of two) is set in flag
function has_bit(flag, bit) { return int(flag / bit) % 2 }

# write the records of the finished name group if its read 1 passed, and reset the group
function flush_group(    i, fields) {
    if (n > 0) {
        if (keep) {
            kept++
            for (i = 1; i <= n; i++) {
                split(records[i], fields, "\t")
                if (!has_bit(fields[2], 256) && !has_bit(fields[2], 2048)) print records[i]
            }
        } else {
            dropped++
        }
    }
    delete records; n = 0; keep = 0
}

/^@/ { print; next }

$1 != name { flush_group(); name = $1 }

{
    records[++n] = $0
    flag = $2 + 0
    if (has_bit(flag, 64) && !has_bit(flag, 256) && !has_bit(flag, 2048) && !has_bit(flag, 4) && $5 + 0 >= min_mapq) keep = 1
}

END {
    flush_group()
    printf "read1_pair_filter.awk: %d read pairs kept (read 1 MAPQ >= %d), %d dropped\n", kept, min_mapq, dropped > "/dev/stderr"
}
