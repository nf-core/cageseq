//
// Subworkflow with functionality specific to the nf-core/cageseq pipeline
//

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT FUNCTIONS / MODULES / SUBWORKFLOWS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

include { UTILS_NFSCHEMA_PLUGIN     } from '../../nf-core/utils_nfschema_plugin'
include { paramsSummaryMap          } from 'plugin/nf-schema'
include { completionEmail           } from '../../nf-core/utils_nfcore_pipeline'
include { completionSummary         } from '../../nf-core/utils_nfcore_pipeline'
include { imNotification            } from '../../nf-core/utils_nfcore_pipeline'
include { UTILS_NFCORE_PIPELINE     } from '../../nf-core/utils_nfcore_pipeline'
include { UTILS_NEXTFLOW_PIPELINE   } from '../../nf-core/utils_nextflow_pipeline'
include { logColours                } from '../../nf-core/utils_nfcore_pipeline'
include { getWorkflowVersion        } from '../../nf-core/utils_nfcore_pipeline'
include { folderReadNaming          } from '../input_from_folder/main.nf'
include { folderSampleName          } from '../input_from_folder/main.nf'
include { stopOnAmendedNameCollisions } from '../sample_names/main.nf'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    SUBWORKFLOW TO INITIALISE PIPELINE
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow PIPELINE_INITIALISATION {

    take:
    version           // boolean: Display version and exit
    validate_params   // boolean: Boolean whether to validate parameters against the schema at runtime
    monochrome_logs   // boolean: Do not use coloured log outputs
    nextflow_cli_args //   array: List of positional nextflow CLI args
    outdir            //  string: The output directory where the results will be saved
    help              // boolean: Display help message and exit
    help_full         // boolean: Show the full help message
    show_hidden       // boolean: Show hidden parameters in the help message

    main:

    ch_versions = channel.empty()

    //
    // Print the pipeline ASCII banner
    //
    log.info(cageseqLogo(monochrome_logs))

    //
    // Print version and exit if required and dump pipeline parameters to JSON file
    //
    UTILS_NEXTFLOW_PIPELINE (
        version,
        true,
        outdir,
        workflow.profile.tokenize(',').intersect(['conda', 'mamba']).size() >= 1
    )

    //
    // Validate parameters and generate parameter summary to stdout
    //
    UTILS_NFSCHEMA_PLUGIN (
        workflow,
        validate_params,
        null,
        help,
        help_full,
        show_hidden,
        "",
        "",
        "nextflow run nf-core/cageseq -profile <docker/singularity/.../institute> --fullpipeline --input samplesheet.csv --outdir <OUTDIR> --fasta genome.fa --gtf genes.gtf --bsgenome <BSgenome package>",
        null
    )

    //
    // Check config provided to the pipeline
    //
    UTILS_NFCORE_PIPELINE (
        nextflow_cli_args
    )

    //
    // Check the parameter combinations that the schema cannot express
    //
    validateInputParameters()

    emit:
    versions    = ch_versions
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    SUBWORKFLOW FOR PIPELINE COMPLETION
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow PIPELINE_COMPLETION {

    take:
    email           //  string: email address
    email_on_fail   //  string: email address sent on pipeline failure
    plaintext_email // boolean: Send plain-text email instead of HTML
    outdir          //    path: Path to output directory where results will be published
    monochrome_logs // boolean: Disable ANSI colour codes in log output
    hook_url        //  string: hook URL for notifications
    multiqc_report  //  string: Path to MultiQC report

    main:

    summary_params = paramsSummaryMap(workflow, parameters_schema: "nextflow_schema.json")
    def multiqc_report_list = multiqc_report.toList()

    //
    // Completion email and summary
    //
    workflow.onComplete {
        if (email || email_on_fail) {
            completionEmail(
                summary_params,
                email,
                email_on_fail,
                plaintext_email,
                outdir,
                monochrome_logs,
                multiqc_report_list.getVal(),
            )
        }

        completionSummary(monochrome_logs)

        if (hook_url) {
            imNotification(summary_params, hook_url)
        }
    }

    workflow.onError {
        log.error "Pipeline failed. Please refer to troubleshooting docs: https://nf-co.re/docs/usage/troubleshooting"
    }
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    FUNCTIONS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

//
// Check the parameter combinations that the schema cannot express. Called at the end of
// PIPELINE_INITIALISATION, so a wrong combination stops the run before any task starts,
// with a message that names the parameters to change.
//
def validateInputParameters() {
    validateRunMode()
    warnIgnoredParameters()
    // after validateRunMode exactly one of the three mode flags is true
    def runs_mapping_half = params.fullpipeline || params.maponly
    if (runs_mapping_half) {
        warnNogtrim()
        validateReadSource()
        validateIndexKind()
        if (params.input) {
            validateSampleSheetReadType()
        } else {
            validateFolderReadType()
        }
    }
    validateGtf()
    validateBsgenomeRoute()
    warnUniqueOnlyNotUsed()
    if (params.cageronly && params.cager_sample_file) {
        validateCagerSampleList()
    }
    if (params.fullpipeline || params.cageronly) {
        validateRanges()
    }
}

//
// --nogtrim in a run that maps reads: the G that CAGE adds at the 5' end of read 1 then stays in the reads, and
// nothing later removes it (CAGER_READIN calls getCTSS() with removeFirstG = FALSE and correctSystematicG = FALSE,
// and bigWig files hold no read sequence), so the TSS of such a read is placed 1 bp upstream. It is meant for
// CAGE-like data without that G; one warning line says so. In cageronly it is an ignored parameter
// (warnIgnoredParameters).
//
def warnNogtrim() {
    if (params.nogtrim) {
        log.warn "--nogtrim is set: the G that CAGE adds at the 5' end of read 1 is not removed, so the TSS of a read that has it is placed 1 bp upstream. Do not set it for CAGE data; it is meant for CAGE-like data without the added G."
    }
}

//
// Whether the reads of a fullpipeline or maponly run are paired-end, from the sample sheet (its single_end
// column, read as create_fastq_channel() reads it) or the folder (folderReadNaming()). A run has one kind only
// (validateSampleSheetReadType(), validateFolderReadType()). Used to give MultiQC its paired-end settings.
//
def readsArePairedEnd() {
    if (params.input) {
        def first_row = file(params.input, checkIfExists: true).splitCsv(header: true, sep: ',').first()
        return !first_row.single_end?.trim()?.toBoolean()
    }
    return folderReadNaming(params.infolder).paired
}

//
// Whether the user gave a parameter in this run, on the command line (--name, --name value, --name=value) or in
// the params file (-params-file), whatever its value; a value equal to the default counts too. Parameters are
// never given through -c (cageseq/CLAUDE.md), so other config files are not read.
//
def paramGivenByUser(String name) {
    def args = workflow.commandLine.tokenize(' ')
    if (args.any { arg -> arg == "--${name}" || arg.startsWith("--${name}=") }) {
        return true
    }
    def i = args.indexOf('-params-file')
    if (i >= 0 && i + 1 < args.size()) {
        def params_file = file(args[i + 1])
        if (params_file.exists()) {
            // YAML (name: value) or JSON ("name": value): without quotes and spaces the line starts with name:
            return params_file.readLines().any { line -> line.replace('"', '').trim().startsWith("${name}:") }
        }
    }
    return false
}

//
// --unique_only where its value is not used (round 3, item 4b, Slava's wording): in a fullpipeline run with
// Bowtie 2 the MAPQ filter is always applied (conf/modules.config) and CAGEr applies MAPQ 20 itself; a cageronly
// run maps nothing. The warnings come only when the user gives the option, to either value.
//
def warnUniqueOnlyNotUsed() {
    if (!paramGivenByUser('unique_only')) {
        return
    }
    if (params.fullpipeline && params.bowtie2) {
        log.warn "--unique_only is set, but a fullpipeline run with Bowtie 2 does not use its value: the MAPQ >= 20 " +
            "filter is applied in any case. The published BAM files keep the reads with MAPQ 20 or more (single-end) " +
            "or the read pairs whose read 1 has MAPQ 20 or more (paired-end), and CAGEr counts only alignments with " +
            "MAPQ 20 or more."
    }
    if (params.cageronly) {
        log.warn "--unique_only is set, but a cageronly run does not use it. With BAM files in the CAGEr sample list, " +
            "CAGEr counts only alignments with MAPQ 20 or more in any case; with bigWig files the signal is not " +
            "filtered for uniqueness, because it is not an alignment."
    }
}

//
// Pairs of CAGEr parameters that bound a range: the lower one must be below the upper one. The schema checks
// each value alone (iq_low and iq_high between 0 and 1); a swapped or empty range passed until CAGEr used it.
// The fitting range of the power law is read only with --norm_method powerLaw. tssregion_up and tssregion_down
// need no check here: the schema keeps the first at 0 or below and the second at 0 or above.
//
def validateRanges() {
    def problems = []
    if (!(params.iq_low < params.iq_high)) {
        problems << "--iq_low (${params.iq_low}) must be smaller than --iq_high (${params.iq_high}): they are the " +
            "lower and upper quantiles of the interquantile range of a tag cluster."
    }
    if (params.norm_method == 'powerLaw' && !(params.norm_range_min < params.norm_range_max)) {
        problems << "--norm_range_min (${params.norm_range_min}) must be smaller than --norm_range_max " +
            "(${params.norm_range_max}): they bound the range of tag counts in which the power law is fitted."
    }
    if (problems) {
        error(problems.join('\n'))
    }
}

//
// Run mode: exactly one of fullpipeline, maponly and cageronly has to be true. All three
// are false by default, so every run names its mode.
//
def validateRunMode() {
    def flags_set = [fullpipeline: params.fullpipeline, maponly: params.maponly, cageronly: params.cageronly]
        .findAll { _name, value -> value }
        .collect { name, _value -> "--${name}" }
    if (flags_set.size() != 1) {
        def found = flags_set ? "${flags_set.join(' and ')} are true" : "none of them is true"
        error("Exactly one of the run mode flags --fullpipeline, --maponly and --cageronly has to be true, but ${found}. " +
            "All three are false by default. Choose the mode with --fullpipeline (from reads to the CAGEr report), " +
            "--maponly (the mapping half only) or --cageronly (the CAGEr half only) on the command line, " +
            "or with 'fullpipeline: true', 'maponly: true' or 'cageronly: true' in a params file.")
    }
}

//
// Parameters that the run mode does not use. The cageronly mode runs only the CAGEr half and
// reads none of the parameters of the mapping half; the maponly mode runs only the mapping
// half and reads none of the parameters of the CAGEr half. If the user set any of them to a
// value other than its default, one warning lists them and the run carries on. Parameters that
// act in every mode (gtf, sort_samples, the nf-core template's parameters) are in neither list.
//
def warnIgnoredParameters() {
    def mapping_half_parameters = [
        'input', 'infolder', 'sample_name_fields', 'genome_name', 'fasta', 'index', 'save_merged_fastq',
        'seq_platform', 'seq_center', 'remove_non_g', 'params_trimgalore', 'nogtrim',
        'bowtie2', 'dedup', 'dist',
    ]
    // unique_only is not listed for cageronly: warnUniqueOnlyNotUsed() gives it a warning of its own
    def cager_half_parameters = [
        'cager_sample_file', 'markdown_path', 'bsgenome', 'forgeseed', 'sourcedir',
        'corrplot_tagCountThreshold', 'norm_range_min', 'norm_range_max', 'norm_method', 'alpha', 't_norm',
        'sample_num_thr', 'ctss_thr', 'threshold_is_tpm', 'distclu_maxDist', 'keepSingletonsAbove',
        'iq_low', 'iq_high', 'iqw_tpm_threshold', 'tssregion_up', 'tssregion_down', 'tsslogo_upstream',
        'consensus_thr', 'consensus_dist', 'cons_full_span', 'cfBalanceThreshold', 'unexpressed', 'minSamples',
    ]
    def mode = params.cageronly ? 'cageronly' : params.maponly ? 'maponly' : 'fullpipeline'
    def not_used = mode == 'cageronly' ? mapping_half_parameters : mode == 'maponly' ? cager_half_parameters : []
    if (!not_used) {
        return
    }
    // The parameters whose value differs from the default: nf-schema works them out from the
    // schema for the run summary, grouped by schema section.
    def set_by_user = paramsSummaryMap(workflow, parameters_schema: "nextflow_schema.json")
        .values()
        .collectMany { group -> group.keySet() }
    def set_and_not_used = not_used.findAll { name -> name in set_by_user }.collect { name -> "--${name}" }
    if (set_and_not_used) {
        log.warn "The ${mode} mode does not use " +
            (set_and_not_used.size() == 1 ? "the parameter ${set_and_not_used[0]}, which is set and is ignored in this run."
                : "these parameters, which are set and are ignored in this run: ${set_and_not_used.join(', ')}.")
    }
}

//
// Source of the reads for the mapping half: a sample sheet (--input) or a folder of
// FASTQ files (--infolder), never both and never neither.
//
def validateReadSource() {
    if (params.input && params.infolder) {
        error("Both --input (${params.input}) and --infolder (${params.infolder}) are given. " +
            "The reads are taken either from a sample sheet or from a folder of FASTQ files: give exactly one of the two.")
    }
    if (!params.input && !params.infolder) {
        error("Neither --input nor --infolder is given. The fullpipeline and maponly modes map reads: " +
            "give either a sample sheet with --input or a folder of FASTQ files with --infolder.")
    }
    // INPUT_FROM_FOLDER takes the sample names from the file names, cut to --sample_name_fields fields
    if (params.infolder && !params.sample_name_fields) {
        error("--infolder (${params.infolder}) needs --sample_name_fields: the number of underscore-separated fields " +
            "at the start of the file names that form the sample name (1 for S1_R1.fastq.gz).")
    }
}

//
// One run takes either single-end or paired-end reads, not both. The mapping steps work per
// sample, but the CAGEr half reads all samples in one call with one file type, and stopped in
// CAGER_READIN, after all of the mapping, on a mix. A folder with a mix lost its single-end
// samples without a message. These checks stop the run at the start instead.
//
// The sample sheet (--input): the single_end column, read as create_fastq_channel() reads it.
// The sheet has been validated against assets/schema_input.json before this check.
//
def validateSampleSheetReadType() {
    def rows = file(params.input, checkIfExists: true).splitCsv(header: true, sep: ',')
    // a sheet with a header and no row gives no sample, and the run would go on without any
    if (!rows) {
        error("The sample sheet '${params.input}' has no sample: it holds a header line and no row.")
    }
    stopOnAmendedNameCollisions(rows.collect { row -> row.sample }, "sample sheet '${params.input}' (column 'sample')")
    stopOnMixedReadTypes(
        "The sample sheet '${params.input}'",
        rows.findAll { row -> row.single_end?.trim()?.toBoolean() }.collect { row -> row.sample }.unique(),
        rows.findAll { row -> !row.single_end?.trim()?.toBoolean() }.collect { row -> row.sample }.unique())
}

//
// The folder (--infolder): the files that INPUT_FROM_FOLDER reads (the same naming scheme,
// folderReadNaming()), grouped by their name without the read marker and directory. A group
// with a read 2 file is paired-end, one without is single-end. The groups are named by the
// part of the file name before the read marker.
//
def validateFolderReadType() {
    // a missing folder, or one without a file that INPUT_FROM_FOLDER reads, gives no sample, and the run
    // would go on without any
    if (!file(params.infolder).isDirectory()) {
        error("The input folder '${params.infolder}' (--infolder) does not exist or is not a directory.")
    }
    def naming = folderReadNaming(params.infolder)
    if (!files(naming.pattern)) {
        error("The input folder '${params.infolder}' (--infolder) has no FASTQ file that the pipeline reads: " +
            "the names have to end in fastq.gz or fq.gz and contain _R1 or _R2 (or _1 or _2), for example S1_R1.fastq.gz.")
    }
    def read_groups = [:]
    files(naming.pattern).each { fastq ->
        def marker = (fastq.name =~ naming.marker)
        if (marker.matches()) {
            // the extension is left out of the key, so that two mates named .fastq.gz and .fq.gz are one pair
            def after_marker = marker.group(3).replaceAll(/(fastq|fq)\.gz$/, '')
            def key = "${fastq.parent}/${marker.group(1)}|${after_marker}"
            def group = read_groups.get(key, [name: marker.group(1), file: fastq.name, has_read_2: false])
            group.has_read_2 = group.has_read_2 || marker.group(2) == '2'
        }
    }
    // The sample names derived from the file names, as INPUT_FROM_FOLDER derives them; a file name with fewer
    // fields than --sample_name_fields stops the run here, before any task
    def derived_names = read_groups.values().collect { group -> folderSampleName(group.name, group.file)[0] }
    stopOnAmendedNameCollisions(derived_names, "input folder '${params.infolder}' (--infolder; names derived from the file names)")
    stopOnMixedReadTypes(
        "The input folder '${params.infolder}' (--infolder)",
        read_groups.values().findAll { group -> !group.has_read_2 }.collect { group -> group.name }.unique().sort(),
        read_groups.values().findAll { group -> group.has_read_2 }.collect { group -> group.name }.unique().sort())
}

//
// The message of the three checks above, naming the samples (up to five) of each kind
//
def stopOnMixedReadTypes(String source, List single_end_samples, List paired_end_samples) {
    if (single_end_samples && paired_end_samples) {
        error("${source} has both single-end and paired-end reads, but one run takes either single-end or " +
            "paired-end reads, not both. Single-end: ${firstFewNames(single_end_samples)}. " +
            "Paired-end: ${firstFewNames(paired_end_samples)}. Run the two kinds separately.")
    }
}

def firstFewNames(List names) {
    return names.size() > 5 ? "${names.take(5).join(', ')} and ${names.size() - 5} more" : names.join(', ')
}

//
// Kind of the prebuilt index given with --index: it has to belong to the aligner of this
// run. A STAR index has its files directly in the directory (STAR reads --genomeDir, and
// the pipeline reads chrNameLength.txt from it). A Bowtie 2 index is found by its
// *.rev.1.bt2 or *.rev.1.bt2l file anywhere below the directory, as BOWTIE2_ALIGN does.
//
def validateIndexKind() {
    if (!params.index) {
        return
    }
    def index_dir = file(params.index, checkIfExists: true)
    if (!index_dir.isDirectory()) {
        error("--index (${params.index}) is not a directory. Give the directory that holds the STAR or Bowtie 2 index files.")
    }
    def is_star_index = ['Genome', 'SA', 'SAindex', 'genomeParameters.txt'].every { name -> index_dir.resolve(name).exists() }
    def is_bowtie2_index = files("${params.index}/**.rev.1.{bt2,bt2l}").size() > 0
    def found = is_star_index && is_bowtie2_index ? "both a STAR index and a Bowtie 2 index"
        : is_star_index ? "a STAR index"
        : is_bowtie2_index ? "a Bowtie 2 index"
        : "neither a STAR index (Genome, SA, SAindex and genomeParameters.txt directly in the directory) " +
          "nor a Bowtie 2 index (a *.rev.1.bt2 or *.rev.1.bt2l file in the directory or below it)"
    if (params.bowtie2 && !is_bowtie2_index) {
        error("The directory given with --index (${params.index}) contains ${found}, " +
            "but this run aligns with Bowtie 2 (--bowtie2 is true) and needs a Bowtie 2 index.")
    }
    if (!params.bowtie2 && !is_star_index) {
        error("The directory given with --index (${params.index}) contains ${found}, " +
            "but this run aligns with STAR (the default; --bowtie2 is false) and needs a STAR index.")
    }
}

//
// GTF file: STAR uses it for the splice junctions and the CAGEr half builds the transcript
// database from it. Only a maponly run with Bowtie 2 reads it nowhere.
//
def validateGtf() {
    def gtf_is_read = !(params.maponly && params.bowtie2)
    if (gtf_is_read && !params.gtf) {
        error("The --gtf option is required: STAR uses the annotation for the splice junctions, " +
            "and the CAGEr half builds the transcript database from it. " +
            "Only a maponly run with --bowtie2 can be run without it.")
    }
}

//
// BSgenome package for CAGEr: either --bsgenome (a Bioconductor package name or a package
// file), or --forgeseed together with --sourcedir (the pipeline forges the package), never
// a mix. Checked in the fullpipeline and cageronly modes. The maponly mode reads none of
// the three options; warnIgnoredParameters() lists them there if they are set.
//
def validateBsgenomeRoute() {
    if (params.maponly) {
        return
    }
    def options_given = [bsgenome: params.bsgenome, forgeseed: params.forgeseed, sourcedir: params.sourcedir]
        .findAll { _name, value -> value }
        .collect { name, _value -> "--${name}" }
    def forging_given = params.forgeseed || params.sourcedir
    if (params.bsgenome && forging_given) {
        error("${options_given.join(', ')} are given, but --bsgenome and the two forging options --forgeseed and --sourcedir " +
            "are mutually exclusive: give either --bsgenome, or both --forgeseed and --sourcedir.")
    }
    if (!params.bsgenome && !(params.forgeseed && params.sourcedir)) {
        def found = options_given ? "only ${options_given.join(', ')} is given" : "none of the three is given"
        error("CAGEr needs a BSgenome package: give either --bsgenome, or both --forgeseed and --sourcedir (${found}).")
    }
}

//
// CAGEr sample list of a cageronly run (--cager_sample_file): a plain comma-separated file
// in one of the two layouts that cagerSampleListFileType() knows, the layouts the pipeline
// itself writes to <outdir>/cager_sample_list/cager_sample_list.csv. Called at the start of
// the run, so that a list in another form stops the run before any task. Earlier versions
// also read both bigWig files of a sample from one bracketed 'path' field
// ("[a.str1.bw a.str2.bw]"); that form is no longer read and is named in the message.
//
def validateCagerSampleList() {
    def list_file = file(params.cager_sample_file, checkIfExists: true)
    def header = list_file.readLines().find { line -> line.trim() }.split(',').collect { col -> col.trim() }
    def file_type = cagerSampleListFileType(header, params.cager_sample_file)
    // single_end has to be true or false in lower case: bin/cager_readin.R reads BAM files as single-end only
    // for the exact value true, so TRUE or True would make it read single-end BAM files as paired-end
    def list_rows = list_file.splitCsv(header: true, sep: ',')
    if (!list_rows) {
        error("The CAGEr sample list '${params.cager_sample_file}' has no sample: it holds a header line and no row.")
    }
    def bad_single_end = list_rows.findAll { row -> !(row.single_end?.trim() in ['true', 'false']) }
        .collect { row -> "${row.id} (${row.single_end})" }
    if (bad_single_end) {
        error("In the CAGEr sample list '${params.cager_sample_file}', the single_end field has to be true or false, " +
            "in lower case; it is not for ${firstFewNames(bad_single_end)}.")
    }
    // ids and new names that differ but become equal after the amendment would be merged (new_name) or
    // read as one sample label twice (id)
    stopOnAmendedNameCollisions(list_rows.collect { row -> row.id }, "CAGEr sample list '${params.cager_sample_file}' (column 'id')")
    stopOnAmendedNameCollisions(list_rows.collect { row -> row.new_name }, "CAGEr sample list '${params.cager_sample_file}' (column 'new_name')")
    // one run reads either single-end or paired-end samples (CAGER_READIN stops on a list with both)
    stopOnMixedReadTypes(
        "The CAGEr sample list '${params.cager_sample_file}'",
        list_rows.findAll { row -> row.single_end.trim() == 'true' }.collect { row -> row.id }.unique(),
        list_rows.findAll { row -> row.single_end.trim() == 'false' }.collect { row -> row.id }.unique())
    if (file_type == 'bam') {
        def bracketed = list_file.splitCsv(header: true, sep: ',')
            .findAll { row -> row.path?.trim()?.startsWith('[') }
            .collect { row -> row.id }
        if (bracketed) {
            error("In the CAGEr sample list '${params.cager_sample_file}', the path field of ${bracketed.join(', ')} " +
                "holds a bracketed pair of files, a layout that is no longer read. " +
                "Give the two bigWig files of a sample in two columns, without brackets:\n" +
                "  id,single_end,path1,path2,new_name\n" +
                "  S1,true,/path/to/S1.str1.bw,/path/to/S1.str2.bw,S1\n" +
                "A path column holds one BAM file per sample:\n" +
                "  id,single_end,path,new_name\n" +
                "  S1,true,/path/to/S1.bam,S1")
        }
    }
}

//
// The CAGEr half with one sample: the R scripts skip the steps that compare samples, and consensus clustering
// with everything made from the consensus clusters (they write no file, and the report's section says why);
// enhancer calling uses the sample's tag clusters as the promoter set. This warning says so in the
// console. Called by the main workflow once the number of samples is known: in a cageronly
// run from the sample list (rows with the same new_name are one CAGEr sample), in a
// fullpipeline run from the sample sheet or the folder.
//
def warnStepsSkippedWithOneSample(int n_samples) {
    if (n_samples == 1) {
        log.warn "This run has one sample, so these steps of the CAGEr half are skipped: the correlation of " +
            "samples at the raw and at the normalized tag count level and the PCA of samples based on normalized " +
            "tag counts and on enhancer expression, which need two or more samples; and consensus clustering, with " +
            "everything made from the consensus clusters (their tables, count plot, PCA and track). Enhancer calling " +
            "removes the sites that overlap the sample's tag clusters instead of consensus clusters. The CAGEr report " +
            "says so in their sections."
    }
}

//
// --sample_num_thr above the number of samples of the CAGEr half. CAGEr's filterLowExpCTSS() then uses the
// number of samples instead (CAGEr 2.19.2, flagLowExpCTSS(): nr.pass.threshold >= min(nrPassThreshold,
// ncol(object))), so the threshold of the run is not the one the user set; this warning says so. Called where
// warnStepsSkippedWithOneSample() is, with the samples counted the same way.
//
def warnSampleNumThrAboveSamples(int n_samples) {
    if (params.sample_num_thr > n_samples) {
        def samples = n_samples == 1 ? 'the 1 sample' : "the ${n_samples} samples"
        log.warn "--sample_num_thr is ${params.sample_num_thr}, more than the number of samples of this run " +
            "(${n_samples}). CAGEr then uses the number of samples instead: a TSS is kept for tag clustering " +
            "when its signal is above --ctss_thr (${params.ctss_thr}) in all of ${samples}."
    }
}

//
// File type that the CAGEr half reads in a cageronly run, from the header of the CAGEr
// sample list (there is no parameter for it):
//   id,single_end,path,new_name           one BAM file per sample      -> 'bam'
//   id,single_end,path1,path2,new_name    two bigWig files per sample  -> 'bigwig'
// Stops with a message if a column is missing or the two layouts are mixed.
// Used by validateCagerSampleList() at the start of the run and by the main workflow.
//
def cagerSampleListFileType(List header, String list_name) {
    def expected = "The list needs the columns id,single_end,path,new_name for BAM files " +
        "or id,single_end,path1,path2,new_name for bigWig files."
    def missing = ['id', 'single_end', 'new_name'].findAll { col -> !(col in header) }
    if (missing) {
        error("The CAGEr sample list '${list_name}' has no column ${missing.join(', ')} " +
            "(its header is: ${header.join(',')}). ${expected}")
    }
    def has_bam_column = 'path' in header
    def has_bigwig_columns = 'path1' in header && 'path2' in header
    if (has_bam_column && ('path1' in header || 'path2' in header)) {
        error("The CAGEr sample list '${list_name}' mixes the BAM layout (column path) with the bigWig layout " +
            "(columns path1 and path2); its header is: ${header.join(',')}. ${expected}")
    }
    if (!has_bam_column && !has_bigwig_columns) {
        error("The CAGEr sample list '${list_name}' has neither a column path (BAM files) nor both columns " +
            "path1 and path2 (bigWig files); its header is: ${header.join(',')}. ${expected}")
    }
    return has_bam_column ? 'bam' : 'bigwig'
}

//
// cageseq ASCII banner, framed in the nf-core dashed-line style
//
def cageseqLogo(monochrome_logs=true) {
    def colors = logColours(monochrome_logs) as Map
    String.format(
        """\n
        ${dashedLine(monochrome_logs)}

           ${colors.bblue} ######     ###     ######   ########${colors.bgreen}  ######  ########  ####### ${colors.reset}
           ${colors.bblue}##    ##   ## ##   ##    ##  ##      ${colors.bgreen} ##    ## ##       ##     ##${colors.reset}
           ${colors.bblue}##        ##   ##  ##        ##      ${colors.bgreen} ##       ##       ##     ##${colors.reset}
           ${colors.bblue}##       ##     ## ##   #### ######  ${colors.bgreen}  ######  ######   ##     ##${colors.reset}
           ${colors.bblue}##       ######### ##    ##  ##      ${colors.bgreen}       ## ##       ##  ## ##${colors.reset}
           ${colors.bblue}##    ## ##     ## ##    ##  ##      ${colors.bgreen} ##    ## ##       ##    ## ${colors.reset}
           ${colors.bblue} ######  ##     ##  ######   ########${colors.bgreen}  ######  ########  ##### ##${colors.reset}

              ${colors.white}Cap Analysis of Gene Expression data processing and analysis${colors.reset}
        ${colors.purple}                        ${workflow.manifest.name} ${getWorkflowVersion()}${colors.reset}
        ${dashedLine(monochrome_logs)}
        """.stripIndent()
    )
}

//
// Return dashed line bracketing the banner
//
def dashedLine(monochrome_logs=true) {
    def colors = logColours(monochrome_logs) as Map
    return "-${colors.dim}----------------------------------------------------------------------${colors.reset}-"
}

//
// Generate methods description for MultiQC
//
//
// Tools for the methods section of the MultiQC report: the main tools of the run, chosen by its mode,
// aligner and normalisation (Slava's choices of round 3, item 19). Every reference is also in CITATIONS.md.
// toolCitationText() and toolBibliographyText() take the same conditions, so the two lists match.
//
def mapsReads()      { params.fullpipeline || params.maponly }
def runsCager()      { params.fullpipeline || params.cageronly }

def toolCitationText() {
    def citation_text = [
            "Tools used in the workflow included:",
            mapsReads() ? "FastQC (Andrews 2010), Trim Galore! (Krueger), Cutadapt (Martin 2011)," : "",
            mapsReads() && params.bowtie2 ? "Bowtie 2 (Langmead and Salzberg 2012; Langmead et al. 2019)," : "",
            mapsReads() && !params.bowtie2 ? "STAR (Dobin et al. 2013), wigToBigWig (Kent et al. 2010)," : "",
            mapsReads() ? "SAMtools (Li et al. 2009; Danecek et al. 2021)," : "",
            runsCager() ? "CAGEr (Haberle et al. 2015)," : "",
            runsCager() && params.norm_method == 'powerLaw' ? "power-law normalisation (Balwierz et al. 2009)," : "",
            runsCager() ? "CAGEfightR (Thodberg et al. 2019), ChIPseeker (Yu et al. 2015; Wang et al. 2022), " +
                "GenomicRanges and GenomicFeatures (Lawrence et al. 2013), rtracklayer (Lawrence et al. 2009), " +
                "Bioconductor (Huber et al. 2015), R (R Core Team)," : "",
            "MultiQC (Ewels et al. 2016)."
        ].findAll { entry -> entry }.join(' ')    // the entries of tools a run does not use are empty strings

    return citation_text
}

// one entry of the bibliography: the reference and its DOI as a link
def bibEntry(String text, String doi) {
    return "<li>${text} doi: <a href='https://doi.org/${doi}'>${doi}</a></li>"
}

def toolBibliographyText() {
    def reference_text = [
            mapsReads() ? "<li>Andrews S. (2010). FastQC: A Quality Control Tool for High Throughput Sequence Data. https://www.bioinformatics.babraham.ac.uk/projects/fastqc/</li>" : "",
            mapsReads() ? "<li>Trim Galore!: https://www.bioinformatics.babraham.ac.uk/projects/trim_galore/</li>" : "",
            mapsReads() ? bibEntry("Martin M. (2011). Cutadapt removes adapter sequences from high-throughput sequencing reads. EMBnet.journal, 17(1), 10-12.", "10.14806/ej.17.1.200") : "",
            mapsReads() && params.bowtie2 ? bibEntry("Langmead B., & Salzberg S. L. (2012). Fast gapped-read alignment with Bowtie 2. Nature Methods, 9(4), 357-359.", "10.1038/nmeth.1923") : "",
            mapsReads() && params.bowtie2 ? bibEntry("Langmead B., Wilks C., Antonescu V., & Charles R. (2019). Scaling read aligners to hundreds of threads on general-purpose processors. Bioinformatics, 35(3), 421-432.", "10.1093/bioinformatics/bty648") : "",
            mapsReads() && !params.bowtie2 ? bibEntry("Dobin A., Davis C. A., Schlesinger F., Drenkow J., Zaleski C., Jha S., Batut P., Chaisson M., & Gingeras T. R. (2013). STAR: ultrafast universal RNA-seq aligner. Bioinformatics, 29(1), 15-21.", "10.1093/bioinformatics/bts635") : "",
            mapsReads() && !params.bowtie2 ? bibEntry("Kent W. J., Zweig A. S., Barber G., Hinrichs A. S., & Karolchik D. (2010). BigWig and BigBed: enabling browsing of large distributed datasets. Bioinformatics, 26(17), 2204-2207.", "10.1093/bioinformatics/btq351") : "",
            mapsReads() ? bibEntry("Li H., Handsaker B., Wysoker A., Fennell T., Ruan J., Homer N., Marth G., Abecasis G., Durbin R., & 1000 Genome Project Data Processing Subgroup (2009). The Sequence Alignment/Map format and SAMtools. Bioinformatics, 25(16), 2078-2079.", "10.1093/bioinformatics/btp352") : "",
            mapsReads() ? bibEntry("Danecek P., Bonfield J. K., Liddle J., Marshall J., Ohan V., Pollard M. O., Whitwham A., Keane T., McCarthy S. A., Davies R. M., & Li H. (2021). Twelve years of SAMtools and BCFtools. GigaScience, 10(2), giab008.", "10.1093/gigascience/giab008") : "",
            runsCager() ? bibEntry("Haberle V., Forrest A. R. R., Hayashizaki Y., Carninci P., & Lenhard B. (2015). CAGEr: precise TSS data retrieval and high-resolution promoterome mining for integrative analyses. Nucleic Acids Research, 43(8), e51.", "10.1093/nar/gkv054") : "",
            runsCager() && params.norm_method == 'powerLaw' ? bibEntry("Balwierz P. J., Carninci P., Daub C. O., Kawai J., Hayashizaki Y., Van Belle W., Beisel C., & van Nimwegen E. (2009). Methods for analyzing deep sequencing expression data: constructing the human and mouse promoterome with deepCAGE data. Genome Biology, 10(7), R79.", "10.1186/gb-2009-10-7-r79") : "",
            runsCager() ? bibEntry("Thodberg M., Thieffry A., Vitting-Seerup K., Andersson R., & Sandelin A. (2019). CAGEfightR: analysis of 5'-end data using R/Bioconductor. BMC Bioinformatics, 20(1), 487.", "10.1186/s12859-019-3029-5") : "",
            runsCager() ? bibEntry("Yu G., Wang L. G., & He Q. Y. (2015). ChIPseeker: an R/Bioconductor package for ChIP peak annotation, comparison and visualization. Bioinformatics, 31(14), 2382-2383.", "10.1093/bioinformatics/btv145") : "",
            runsCager() ? bibEntry("Wang Q., Li M., Wu T., Zhan L., Li L., Chen M., Xie W., Xie Z., Hu E., Xu S., & Yu G. (2022). Exploring epigenomic datasets by ChIPseeker. Current Protocols, 2(10), e585.", "10.1002/cpz1.585") : "",
            runsCager() ? bibEntry("Lawrence M., Huber W., Pagès H., Aboyoun P., Carlson M., Gentleman R., Morgan M. T., & Carey V. J. (2013). Software for computing and annotating genomic ranges. PLoS Computational Biology, 9(8), e1003118.", "10.1371/journal.pcbi.1003118") : "",
            runsCager() ? bibEntry("Lawrence M., Gentleman R., & Carey V. (2009). rtracklayer: an R package for interfacing with genome browsers. Bioinformatics, 25(14), 1841-1842.", "10.1093/bioinformatics/btp328") : "",
            runsCager() ? bibEntry("Huber W., Carey V. J., Gentleman R., Anders S., Carlson M., Carvalho B. S., Bravo H. C., Davis S., Gatto L., Girke T., Gottardo R., Hahne F., Hansen K. D., Irizarry R. A., Lawrence M., Love M. I., MacDonald J., Obenchain V., Oleś A. K., Pagès H., Reyes A., Shannon P., Smyth G. K., Tenenbaum D., Waldron L., & Morgan M. (2015). Orchestrating high-throughput genomic analysis with Bioconductor. Nature Methods, 12(2), 115-121.", "10.1038/nmeth.3252") : "",
            runsCager() ? "<li>R Core Team. R: A language and environment for statistical computing. R Foundation for Statistical Computing, Vienna, Austria. https://www.R-project.org/</li>" : "",
            bibEntry("Ewels P., Magnusson M., Lundin S., & Käller M. (2016). MultiQC: summarize analysis results for multiple tools and samples in a single report. Bioinformatics, 32(19), 3047-3048.", "10.1093/bioinformatics/btw354")
        ].join(' ').trim()

    return reference_text
}

def methodsDescriptionText(mqc_methods_yaml) {
    // Convert  to a named map so can be used as with familiar NXF ${workflow} variable syntax in the MultiQC YML file
    def meta = [:]
    meta.workflow = workflow.toMap()
    meta["manifest_map"] = workflow.manifest.toMap()

    // Pipeline DOI
    if (meta.manifest_map.doi) {
        // Using a loop to handle multiple DOIs
        // Removing `https://doi.org/` to handle pipelines using DOIs vs DOI resolvers
        // Removing ` ` since the manifest.doi is a string and not a proper list
        def temp_doi_ref = ""
        def manifest_doi = meta.manifest_map.doi.tokenize(",")
        manifest_doi.each { doi_ref ->
            temp_doi_ref += "(doi: <a href=\'https://doi.org/${doi_ref.replace("https://doi.org/", "").replace(" ", "")}\'>${doi_ref.replace("https://doi.org/", "").replace(" ", "")}</a>), "
        }
        meta["doi_text"] = temp_doi_ref.substring(0, temp_doi_ref.length() - 2)
    } else meta["doi_text"] = ""
    meta["nodoi_text"] = meta.manifest_map.doi ? "" : "<li>If available, make sure to update the text to include the Zenodo DOI of version of the pipeline used. </li>"

    // Tool references
    meta["tool_citations"] = ""
    meta["tool_bibliography"] = ""

    meta["tool_citations"] = toolCitationText().replaceAll(", \\.", ".").replaceAll("\\. \\.", ".").replaceAll(", \\.", ".")
    meta["tool_bibliography"] = toolBibliographyText()


    def methods_text = mqc_methods_yaml.text

    def engine =  new groovy.text.SimpleTemplateEngine()
    def description_html = engine.createTemplate(methods_text).make(meta)

    return description_html.toString()
}
