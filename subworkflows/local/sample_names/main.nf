//
// Sample-name rules shared by the sample sheet (--input), the FASTQ folder
// (--infolder) and the CAGEr sample list (--cager_sample_file): a sample name
// must not contain spaces or hyphens and must not start with a digit, because
// the names end up as file names, column names and R identifiers downstream.
// Names that break the rules are amended automatically (never rejected):
//   spaces  -> underscores
//   hyphens -> underscores
//   leading digit -> 'Sample' is put in front (23_KO -> Sample23_KO)
// and one warning per amended name tells the user what was changed.
//

// Returns [amended_name, list_of_changes_applied] (changes is empty when the name was fine).
def fixSampleName(String name) {
    def fixed = name.trim()
    def changes = []
    if (fixed =~ /\s/) {
        fixed = fixed.replaceAll(/\s+/, '_')
        changes << "spaces were replaced with underscores"
    }
    if (fixed.contains('-')) {
        fixed = fixed.replaceAll('-', '_')
        changes << "hyphens were replaced with underscores"
    }
    if (fixed ==~ /^[0-9].*/) {
        fixed = "Sample" + fixed
        changes << "'Sample' was added at the beginning because the name started with a digit"
    }
    return [fixed, changes]
}

// Amend a list of user-provided names, warning once per amended name.
// Returns a map original_name -> amended_name (identity for valid names).
def amendSampleNames(List names, String source) {
    def mapping = [:]
    names.findAll { n -> n != null }.unique().each { String n ->
        def (fixed, changes) = fixSampleName(n)
        if (changes) {
            log.warn "Sample name '${n}' in the ${source} was automatically changed to '${fixed}': " +
                "${changes.join('; ')}. Sample names must not contain spaces or hyphens and must not start with a digit."
        }
        mapping[n] = fixed
    }
    return mapping
}

// Different names that the rules above turn into the same name would be merged into one sample without a
// message (S-1 and S_1 both become S_1). Stop at the start of the run instead, naming the original names and
// the name they become. Names that are equal before the amendment are not a collision: repeated names in a
// sample sheet, a folder or the new_name column of a CAGEr sample list are merged on purpose.
def stopOnAmendedNameCollisions(List names, String source) {
    def by_fixed = names.findAll { n -> n?.trim() }.collect { n -> n.trim() }.unique().groupBy { n -> fixSampleName(n)[0] }
    def collisions = by_fixed.findAll { _fixed, originals -> originals.size() > 1 }
    if (collisions) {
        def described = collisions.collect { fixed, originals ->
            def quoted = originals.collect { o -> "'${o}'" }
            (quoted.size() == 2 ? "${quoted[0]} and ${quoted[1]} both become" : "${quoted.join(', ')} all become") + " '${fixed}'"
        }
        error("In the ${source}, different sample names become the same name after the automatic amendment " +
            "(spaces and hyphens to underscores, 'Sample' before a leading digit), so their samples would be merged " +
            "into one: ${described.join('; ')}. Rename them so that they differ after the amendment.")
    }
}
