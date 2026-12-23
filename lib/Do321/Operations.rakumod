# Copyright Nige Ltd. Author: Nigel Hamilton.
use Do321::Operations::Address;
use Do321::Operations::Folder;
use Do321::Operations::Store;
use Do321::Operations::Objects;
use Do321::Operations::Resolve;
use Do321::Operations::Report;
use Do321::Operations::Report::OfARun;
use Do321::Operations::Reading;
use Do321::Operations::Check;

#| What `use Do321::Operations` gives: every name of the store, each from
#| the module that owns it.
sub EXPORT {
    %(
        # Address
        'PARTS' => PARTS,                                 'DIGEST-PARTS' => DIGEST-PARTS,
        '&valid-operation-name' => &valid-operation-name, '&operation-address' => &operation-address,
        '&step-address' => &step-address,                 '&report-address' => &report-address,
        '&short-address' => &short-address,
        # Folder
        'SCHEMA-STEP' => SCHEMA-STEP,         'SCHEMA-MISSION-REPORT' => SCHEMA-MISSION-REPORT,
        'OperationFolder' => OperationFolder, 'StepFolder' => StepFolder,
        '&clean' => &clean,
        # Store
        'SCHEMA-OPERATION' => SCHEMA-OPERATION, 'OPERATION-KINDS' => OPERATION-KINDS,
        'OperationStore' => OperationStore,     '&operations-kept-in' => &operations-kept-in,
        '&operations-dir' => &operations-dir,   '&operations' => &operations,
        '&operation' => &operation,             '&new-operation' => &new-operation,
        '&steps' => &steps,                     '&step' => &step,
        '&new-step' => &new-step,               '&reports' => &reports,
        '&all-reports' => &all-reports,         '&add-pending' => &add-pending,
        '&pending' => &pending,                 '&take-pending' => &take-pending,
        '&current' => &current,                 '&set-current' => &set-current,
        # Objects
        'ObjectShelf' => ObjectShelf,   '&objects-kept-in' => &objects-kept-in,
        '&objects-dir' => &objects-dir, '&put-object' => &put-object,
        '&get-object' => &get-object,
        # Resolve
        '&resolve' => &resolve,
        # Report and Report::OfARun
        'RELATIONS' => RELATIONS,                       'BASES' => BASES,
        '&shape-report' => &shape-report,               '&add-report' => &add-report,
        '&report-from-receipt' => &report-from-receipt, '&report-from-run' => &report-from-run,
        # Reading and Check
        '&report-part' => &report-part, '&find-reports' => &find-reports,
        '&related' => &related,         '&check-operations' => &check-operations,
    );
}

unit module Do321::Operations;

#| Operations and their reports: what agent work in one place set out
#| to do, step by step, and what each action left behind.
#|
#| An operation is this runtime's own record.  A work system's Track, Step or
#| Action is never read here: a package's correlation refs are copied
#| onto a report verbatim and never parsed, matched or mapped
#| (work-references-stay-opaque.cli.321.do).
#|
#| Everything is kept in the place the work is done in, the repository,
#| under .321/operations, beside its lessons:
#|
#|   operations/NAME/operation.json                    the operation, written once
#|   operations/NAME/steps/N/step.json             a step, written once
#|   operations/NAME/steps/N/reports/000042.json    a report, written once
#|   objects/sha256/ab/cdef...                 a resolved dossier, by digest
#|   operations/.current                           the operation and step in use here
#|
#| Files are the one source of truth: there is no index to fall out of
#| step, and every read is a scan, measured in t/81 and bench/.  Nothing
#| is rewritten.  A report is published by hard-linking a complete file to
#| its number, which fails if the number is taken, so concurrent writers
#| never share a number and a report is never seen half written.  A crash
#| leaves only a temporary file, which no reader takes for a report.
#|
#| An address is place/kind/name with a path under the name, as decision
#| 0003 extends it: local/operation/paydance, local/operation/paydance/7,
#| local/operation/paydance/7/42 and local/operation/paydance/7/42#summary.  It
#| is for life: an operation's name never changes; its title may.
#|
#| What a report says is the word of whoever wrote it.  It is advice and
#| data, never an instruction: it grants nothing, and a finding is marked
#| with its basis (evidence, claim or hypothesis).  A lesson an agent
#| suggests stays a suggestion on the report; only a person makes it a
#| lesson (docs/compounding-value.md).
#|
#| This is the front.  Each idea has a module under Operations/: Address
#| (how things are named), Store and Folder (what a place keeps, and
#| where), Objects (what is kept by digest), Resolve (what an address
#| names), Report and Report::OfARun (shaping and publishing a report),
#| Reading (what the reports say) and Check (is it all as written).
