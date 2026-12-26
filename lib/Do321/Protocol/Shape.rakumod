# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Protocol::Shape;

#| The protocol documents as field tables, in the order and with the
#| JSON semantics of the Go structs they replace.  Every document the
#| runtime reads or writes goes through a shape, so that:
#|
#|   - loading drops unknown fields, zero-fills scalars, checks types and
#|     keeps the difference between an absent list and an empty one;
#|   - marshalling emits exactly the fields Go's encoding/json would:
#|     omitempty scalars and lists left out when empty, a nested struct
#|     always present, a pointer struct present only when set, an absent
#|     list without omitempty rendered as null;
#|   - the field order on the wire is the struct order.
#|
#| Digests over documents (receipts, directives, proposals) are taken
#| over the marshalled form, so they equal the Go runtime's digests.
#|
#| Field specs: str int num bool strs anys any map:str, obj:<Type>,
#| ptr:<Type>, list:<Type>, map:<Type>; a trailing ? is omitempty.

use Do321::JSON;
use Do321::Words;

class X::Do321::Protocol::Shape is Exception {
    has Str $.message;
}

sub shape-error(Str $m) { X::Do321::Protocol::Shape.new(message => $m).throw }

# --------------------------------------------------------------- tables

my %TYPES;

sub define(Str $name, @fields) { %TYPES{$name} = @fields.List }

define 'AgentManifest', (
    schema => 'str', id => 'str', name => 'str', displayName => 'str', version => 'str',
    publisher => 'obj:Publisher', owner => 'obj:Owner', licence => 'obj:Licence', provenance => 'obj:Provenance',
    identity => 'obj:Identity', prompts => 'strs', skills => 'strs?', procedures => 'list:Procedure?',
    capabilities => 'obj:CapabilitySpec', harness => 'obj:HarnessSpec', placement => 'obj:PlacementSpec',
    outputSchemas => 'obj:OutputSchemas', evaluations => 'strs?', curation => 'str?', delegates => 'ptr:DelegationSpec?');
# An agent that delegates answers with a plan of work for other agents;
# 321 checks it and runs it.  These bound the plan it may propose, under
# 321's own limits: they ask for nothing.
define 'DelegationSpec', (maxUnits => 'int?', maxConcurrent => 'int?', maxRetries => 'int?');
define 'Publisher', (domain => 'str', url => 'str?');
define 'Owner', (legalName => 'str?', url => 'str?');
define 'Licence', (spdx => 'str?', url => 'str?');
define 'Provenance', (source => 'str?', builtAt => 'str?', builtBy => 'str?');
define 'Identity', (role => 'str', byline => 'str?', personality => 'str?', tone => 'str?', decisionStyle => 'str?', color => 'str?');
define 'Procedure', (name => 'str', matches => 'obj:ProcedureMatch', requires => 'strs?', steps => 'list:ProcedureStep');
define 'ProcedureMatch', (objectiveRegex => 'str?',);
define 'ProcedureStep', (
    kind => 'str', tool => 'str?', op => 'str?', text => 'str?', path => 'str?', content => 'str?',
    condition => 'int?', met => 'bool?', proof => 'str?', question => 'str?', action => 'str?',
    target => 'str?', params => 'any?', duration => 'str?');
define 'CapabilitySpec', (required => 'strs', optional => 'strs?', denied => 'strs?');
define 'HarnessSpec', (requires => 'strs', overlays => 'map:str?');
define 'PlacementSpec', (allowed => 'strs',);
define 'OutputSchemas', (default => 'str', byProcedure => 'map:str?');

define 'WorkPackage', (
    schema => 'str', packageId => 'str', issuer => 'obj:Issuer', issuedAt => 'str', expiresAt => 'str?',
    idempotencyKey => 'str?', supersedesPackageId => 'str?', correlation => 'obj:Correlation',
    agent => 'obj:AgentRef', placement => 'str', workspace => 'obj:Workspace',
    objective => 'str', instructions => 'str?', context => 'obj:Context', completion => 'obj:Completion',
    capabilities => 'obj:Grants', authority => 'obj:Authority', approval => 'ptr:Approval?', outputSchema => 'str?',
    resources => 'list:ResourceRef?', skills => 'list:PackageSkill?');
# A skill pinned for the run: which release, exactly.  It names a skill
# and grants nothing; where its folder is, the executing machine knows.
define 'PackageSkill', (id => 'str', version => 'str', bundleDigest => 'str', why => 'str?');
# A resource is named by what it is, never by where it is on a machine.
define 'ResourceRef', (name => 'str', url => 'str?', access => 'str?');
define 'Issuer', (kind => 'str', id => 'str', url => 'str?');
define 'Correlation', (refs => 'list:Ref?',);
define 'Ref', (kind => 'str', id => 'str');
define 'AgentRef', (id => 'str', version => 'str?', digest => 'str?');
# The agent as a receipt names it: what it was loaded as, and its own IZ4.
define 'RunAgentRef', (id => 'str', version => 'str?', digest => 'str?', iz4 => 'ptr:AgentIZ4?');
# The agent's own IZ4 as iz4 read it, on a receipt: facts about the file,
# never a claim that its promises were kept.
define 'AgentIZ4', (namespace => 'str?', sha256 => 'str', promises => 'strs', read => 'bool');
define 'Workspace', (kind => 'str', path => 'str?', branch => 'str?', ownership => 'str');
define 'Context', (lines => 'strs?', attachments => 'list:Attachment?', providers => 'strs?', team => 'list:TeamMember?');
# An agent a delegating run may hand work to, as the issuer knows it:
# words to choose by.  What it may be given is checked when it is.
define 'TeamMember', (agent => 'str', role => 'str?', needs => 'strs?');
define 'Attachment', (name => 'str', sha256 => 'str?', uri => 'str?');
define 'Completion', (
    conditions       => 'strs',
    expectedEvidence => 'strs?',
    landing          => 'str?',
    checks           => 'list:CompletionCheck?',
    target           => 'ptr:Target?',
);
# A target for a measure of the work, which 321 takes itself with one of
# the package's own checks: the line to cross, the commit the work
# starts from, how the figure is taken and the bounds on trying.
define 'Target', (
    metric    => 'str',
    unit      => 'str?',
    direction => 'str',
    operator  => 'str',
    value     => 'num',
    condition => 'int?',
    baseline  => 'obj:TargetBaseline',
    measure   => 'obj:TargetMeasure',
    stop      => 'obj:TargetStop',
);
define 'TargetBaseline', (
    revision  => 'str',
    expected  => 'num?',
    tolerance => 'num?',
);
define 'TargetMeasure', (
    check     => 'str',
    statistic => 'str?',
    warmups   => 'int?',
    samples   => 'int?',
);
define 'TargetStop', (
    maxAttempts             => 'int',
    attemptsWithoutProgress => 'int?',
    minimumImprovement      => 'num?',
);
# A check the issuer binds to the work before it starts, run by 321 once
# the agent has stopped and never by the agent: files the work must leave
# exactly as pinned (the tests that judge it, say), and a command that
# must exit 0.  condition names the done condition it decides, from 1.
define 'CompletionCheck', (name => 'str', condition => 'int?', argv => 'strs?', files => 'map:str?', timeout => 'str?', observe => 'bool?');
define 'Grants', (granted => 'strs', limits => 'obj:Limits', delegable => 'strs?');
define 'Limits', (maxUsd => 'num?', maxTurns => 'int?', timeout => 'str?', network => 'str?');
define 'Authority', (may => 'list:AuthorityGrant?', mayNot => 'strs?', approvalRequired => 'strs?');
define 'AuthorityGrant', (capability => 'str', scope => 'str?');
define 'Approval', (
    proposalRef => 'str', approvalRef => 'str', approvedBy => 'str', action => 'str', target => 'str?',
    params => 'any', paramsHash => 'str', proposal => 'ptr:DeploymentProposal?');

define 'WorkDirective', (
    schema => 'str', directiveId => 'str', packageId => 'str', runRef => 'str?', seq => 'int',
    issuer => 'obj:Issuer', issuedAt => 'str', kind => 'str', payload => 'obj:DirectivePayload', digest => 'str');
define 'DirectivePayload', (text => 'str?', answerTo => 'str?', reason => 'str?');

define 'RunEvent', (
    schema => 'str', eventId => 'str', packageId => 'str', runId => 'str', attempt => 'int', seq => 'int',
    at => 'str', kind => 'str', payload => 'any?');
define 'ProtocolError', (schema => 'str', code => 'str', message => 'str', line => 'int?');

# What is known of one skill pinned for a run, and how it is known.
define 'RunSkill', (id => 'str', version => 'str', bundleDigest => 'str', publisher => 'str?', why => 'str?',
    adapter => 'str?', mode => 'str', available => 'bool', activation => 'str', activations => 'int?',
    resourcesRead => 'list:SkillFileSeen?', scriptsInvoked => 'list:SkillFileSeen?', briefChars => 'int?', limits => 'strs?');
define 'SkillFileSeen', (path => 'str', digest => 'str', times => 'int?');
define 'RunReceipt', (
    schema => 'str', receiptId => 'str', packageId => 'str', supersedesPackageId => 'str?', runId => 'str',
    issuer => 'obj:Issuer', correlation => 'obj:Correlation', packageDigest => 'str', conditionsDigest => 'str',
    continues => 'ptr:Continuation?', follows => 'ptr:RunLink?', dossier => 'ptr:Dossier?', agent => 'obj:RunAgentRef', harness => 'obj:HarnessInfo',
    attempts => 'list:Attempt', directives => 'obj:DirectiveSummary', instructionHistory => 'obj:HistoryRef',
    events => 'obj:EventSummary', startedAt => 'str', endedAt => 'str', status => 'str', summary => 'str?',
    blockedOn => 'str?', blockedEvidence => 'str?', conditions => 'list:ConditionProof', evidence => 'obj:Evidence', cost => 'obj:Cost',
    stop => 'ptr:StopInfo?', denied => 'ptr:DenialInfo?', uncertain => 'strs?', plan => 'ptr:ExecutionPlan?',
    authority => 'ptr:RunAuthority?', skills => 'list:RunSkill?', checks => 'list:CheckResult?',
    target => 'ptr:TargetEvidence?', receiptDigest => 'str', signature => 'ptr:Signature?');
# What 321 measured of work toward a target: the commit it started from,
# each attempt's candidate, the best that passed every check, and why
# the attempts stopped.  All of it is the runtime's own observation.
define 'TargetEvidence', (
    by         => 'str',
    metric     => 'str',
    unit       => 'str?',
    direction  => 'str',
    operator   => 'str',
    value      => 'num',
    check      => 'str',
    statistic  => 'str',
    warmups    => 'int?',
    samples    => 'int',
    baseline   => 'obj:TargetMeasurement',
    attempts   => 'list:TargetMeasurement',
    best       => 'ptr:TargetMeasurement?',
    gained     => 'num?',
    outcome    => 'str',
    stopReason => 'str',
);
define 'TargetMeasurement', (
    attempt  => 'int?',
    revision => 'str',
    measured => 'num?',
    samples  => 'anys?',
    checks   => 'list:TargetCheck?',
    verdict  => 'str?',
    reason   => 'str?',
);
define 'TargetCheck', (name => 'str', result => 'str');
# What the run was allowed and what held it to that.  Five things are
# kept apart: what a harness can do is its report and is not here; what
# this run was asked to be granted and was granted is; so is each thing
# that had to be held, and whether it was enforced (by the harness or by
# 321), only advised, or could not be had.  A guarantee is never said
# to be enforced because an agent was told of it.
define 'RunAuthority', (requested => 'strs', granted => 'strs', withheld => 'strs?', policyDigest => 'str?',
    guarantees => 'list:Guarantee?', selection => 'ptr:Selection?');
define 'Guarantee', (name => 'str', why => 'str?', status => 'str', by => 'str?', evidence => 'str?', detail => 'str?');
# Why this harness had the work: who or what put it first, and each one
# passed over with its reason.
define 'Selection', (harness => 'str', because => 'strs', passedOver => 'list:PlanRejected?');
# What the run was pinned to before it began: who chose what, and why.
# The agent's curation asks; the runtime checks, pins and records.
define 'ExecutionPlan', (schema => 'str', task => 'str?', taskFrom => 'str?', profile => 'str?', harness => 'str',
    harnessVersion => 'str?', provider => 'str?', model => 'str?', modelName => 'str?', tier => 'str?', access => 'str?',
    effort => 'str?', skills => 'list:PlanSkill?', reasons => 'strs?', considered => 'list:PlanRejected?',
    overrides => 'strs?', ladder => 'list:PlanStep?', maxEscalations => 'int?', escalateOn => 'strs?', escalated => 'list:PlanEscalation?',
    evidence => 'ptr:PlanEvidence?', planDigest => 'str');
define 'PlanSkill', (name => 'str', version => 'str?', digest => 'str?');
define 'PlanRejected', (harness => 'str', why => 'str');
define 'PlanStep', (profile => 'str', tier => 'str', effort => 'str?');
define 'PlanEscalation', (attempt => 'int', from => 'str', to => 'str', why => 'str');
define 'PlanEvidence', (comparable => 'int', judged => 'int', accepted => 'int', medianUsd => 'num?', medianSeconds => 'int?',
    usdRuns => 'int?', basis => 'str');
define 'Continuation', (runId => 'str', receiptId => 'str', receiptDigest => 'str', attempts => 'int');
define 'RunLink', (runId => 'str', receiptId => 'str', receiptDigest => 'str');
define 'Dossier', (step => 'str', digest => 'str');
define 'HarnessInfo', (adapter => 'str', version => 'str?', procedure => 'str?', sessionRefs => 'strs?', held => 'ptr:HarnessHeld?');
# What policy held the harness to for this run, beyond the grants: only
# what was in force is named.  The run was given to no harness that
# could not hold it; the means are the harness's own (docs/harnesses.md).
define 'HarnessHeld', (state => 'str?', reach => 'str?');
define 'Attempt', ( n => 'int', adapter => 'str', startedAt => 'str', endedAt => 'str', endReason => 'str',
    sessionRef => 'str?', cost => 'obj:Cost', model => 'str?', effort => 'str?', profile => 'str?', input => 'ptr:AttemptInput?');
define 'AttemptInput', (digest => 'str', deliveries => 'int', complete => 'bool', incomplete => 'strs?');
define 'DirectiveSummary', ( received => 'strs', applied => 'strs', rejected => 'list:RejectedDirective',
    duplicates => 'strs?', gaps => 'list:SequenceGap?');
define 'RejectedDirective', (directiveId => 'str', reason => 'str');
define 'SequenceGap', (directiveId => 'str', expectedSeq => 'int', receivedSeq => 'int');
define 'HistoryRef', (uri => 'str?', digest => 'str');
define 'EventSummary', (emitted => 'int', coalesced => 'int');
define 'ConditionProof', (met => 'bool', proof => 'str?');
# What came of one of the package's own checks.  by is always runtime:
# the result is 321's observation, never the agent's word.
define 'CheckResult', (name => 'str', condition => 'int?', observe => 'bool?', result => 'str', by => 'str', reason => 'str', exitCode => 'int?',
    output => 'str?', files => 'list:CheckedFile?');
define 'CheckedFile', (path => 'str', expected => 'str', found => 'str');
define 'Evidence', (
    filesChanged => 'strs?', artifacts => 'list:Artifact?', externalAction => 'ptr:ExternalAction?',
    approvalCheck => 'ptr:ApprovalCheck?', denials => 'strs?', errors => 'strs?', toolFailures => 'strs?', noChange => 'bool?',
    toolCalls => 'list:ToolCall?', proposal => 'ptr:DeploymentProposal?', controllers => 'list:ControllerEvidence?',
    resources => 'list:ResourceEvidence?', delegation => 'ptr:Delegation?', needs => 'ptr:Needs?');
# The plan of work a delegating agent proposed, as it gave it: a proposal,
# never authority.  321 checks each unit before anything starts.
define 'Needs', (capabilities => 'list:NeedPath?', skills => 'list:NeedPath?');
define 'NeedPath', (name => 'str', path => 'str', why => 'str');
define 'Delegation', (units => 'list:DelegatedUnit',);
define 'DelegatedUnit', (id => 'str', agent => 'str', request => 'str', after => 'strs?', reviews => 'str?');
# Where the work was done: the working area and each resource the run was
# given, with the branch and commit it began at and what it left changed.
define 'ResourceEvidence', (name => 'str', kind => 'str', access => 'str', path => 'str?', url => 'str?', worktreeOf => 'str?',
    branch => 'str?', base => 'str?', head => 'str?', filesChanged => 'strs?', changedThoughReadOnly => 'bool?');
# What governed the work besides the runtime's own grants: one record per
# controller (IZ4, say) that applied, with what really operated.
define 'ControllerEvidence', (name => 'str', harness => 'str', subject => 'str', digest => 'str?', levels => 'strs',
    controls => 'map:str?', checks => 'list:ControllerCheck?', hooksFired => 'int?', humanDecision => 'str?', gaps => 'strs?',
    promises => 'list:PromiseStanding?');
# How one promise stood when the finished work was checked: checked by
# tests that name it (passed or failed), or left for a person's review.
define 'PromiseStanding', (id => 'str', standing => 'str', outcome => 'str?', by => 'strs?');
define 'ControllerCheck', (point => 'str', result => 'str', reason => 'str?', invariants => 'strs?', control => 'str?');
define 'ToolCall', (
    tool => 'str', op => 'str', capability => 'str', params => 'map:str?', argv => 'strs?', ok => 'bool',
    exitCode => 'int', durationMs => 'int', unavailable => 'str?', summary => 'str?', outputSha256 => 'str?');
define 'DeploymentProposal', (
    schema => 'str', proposalId => 'str', packageId => 'str', supersedesPackageId => 'str?',
    agent => 'obj:AgentRef', operation => 'str', status => 'str', question => 'str?', service => 'str?',
    target => 'str?', targetHost => 'any?', repository => 'any?', revision => 'any?', manifest => 'any?',
    engine => 'any?', observed => 'any?', operations => 'anys?', checks => 'anys?', unperformed => 'strs',
    blockers => 'strs', health => 'any?', rollback => 'any?', engineCommands => 'anys?', observedAt => 'str',
    proposalDigest => 'str');
define 'Artifact', (name => 'str', sha256 => 'str', uri => 'str?');
define 'ExternalAction', ( proposalRef => 'str', approvalRef => 'str', action => 'str', target => 'str?',
    params => 'any', performedAt => 'str', result => 'str?', outcome => 'str?', rolledBack => 'bool?');
define 'ApprovalCheck', (paramsHashMatched => 'bool', operationMatched => 'bool', detail => 'str?');
define 'Cost', (usd => 'num', turns => 'int', tokens => 'int', basis => 'str?');
define 'StopInfo', (issuer => 'obj:Issuer', at => 'str', reason => 'str?', directiveId => 'str?', limit => 'num?', reached => 'num?');
define 'DenialInfo', (reason => 'str', details => 'strs?');
define 'Signature', (keyId => 'str', algorithm => 'str', value => 'str');

# trust-config.v1
define 'TrustConfig', ( schema => 'str', publishers => 'map:TrustPublisher?', local => 'map:LocalPin?',
    aliases => 'map:str?', policy => 'obj:Policy');
define 'TrustPublisher', (keys => 'list:Key?', packages => 'map:Pin?');
define 'Key', (keyId => 'str', publicKey => 'str', since => 'str?', note => 'str?');
define 'Pin', (path => 'str', version => 'str', digest => 'str', trust => 'str?');
define 'LocalPin', (path => 'str',);
define 'Policy', (capabilityCeiling => 'strs?', limits => 'obj:Limits', now => 'int?', adapters => 'obj:AdapterPolicy',
    standingApprovals => 'list:StandingApproval?', knowledge => 'list:KnowledgeStore?');
define 'KnowledgeStore', (name => 'str', path => 'str', places => 'strs', providers => 'strs?');
define 'StandingApproval', (action => 'str', targets => 'strs', approvedBy => 'str', note => 'str?');
define 'AdapterPolicy', (preferred => 'strs?', denied => 'strs?', providers => 'strs?', deniedProviders => 'strs?', state => 'str?', reach => 'str?', readable => 'strs?');

# the instruction history line
define 'HistoryLine', ( kind => 'str', package => 'ptr:WorkPackage?', directive => 'ptr:WorkDirective?',
    continues => 'ptr:Continuation?', follows => 'ptr:RunLink?', disposition => 'str?', attempt => 'int?', instructions => 'strs?',
    sessionRef => 'str?', endReason => 'str?');

#| The field names a shape declares, in order (for the schema tests).
sub shape-fields(Str $type --> List) is export {
    shape-error(phrase('protocol.no-shape-named', :$type)) unless %TYPES{$type}:exists;
    %TYPES{$type}.List.map(*.key).List;
}

sub shape-names(--> List) is export { %TYPES.keys.sort.List }

sub parse-spec(Str $spec) {
    my $omit = $spec.ends-with('?');
    my $s = $omit ?? $spec.chop !! $spec;
    my ($kind, $sub) = $s.contains(':') ?? $s.split(':', 2) !! ($s, '');
    ($kind, $sub, $omit);
}

# --------------------------------------------------------------- loading

sub json-type(Any $v --> Str) {
    given $v {
        when Bool { 'bool' }
        when Numeric { 'number' }
        when Str { 'string' }
        when Associative { 'object' }
        when Positional { 'array' }
        default { $v.defined ?? $v.^name !! 'null' }
    }
}

#| Load plain data (as parse-json returns it, or as code built it) into a
#| document of the named shape.  Unknown fields are dropped; a wrong type
#| throws X::Do321::Protocol::Shape; scalars and nested structs are always present
#| afterwards, lists and maps only when given.  Idempotent.
sub load(Str $type, Any $data, Str :$path = $type --> Hash) is export {
    shape-error(phrase('protocol.no-shape-named', :$type)) unless %TYPES{$type}:exists;
    my @fields = %TYPES{$type}.List;
    shape-error(phrase('protocol.cannot-unmarshal-into', found => json-type($data), where => $path))
        if $data !~~ Associative and $data.defined;
    my %in = $data.defined ?? %($data) !! %();
    my %out;
    for @fields -> $field {
        my ($name, $spec) = $field.key, $field.value;
        my ($kind, $sub, $) = parse-spec($spec);
        my $v = %in{$name};
        next if not $v.defined and $kind (elem) THERE-ONLY-WHEN-GIVEN;
        %out{$name} = a-field-of-its-kind($kind, $sub, $v, "$path.$name", $spec);
    }
    %out;
}

#| The kinds of field that are left out of a document unless given: lists,
#| maps and pointers.  A scalar or a nested struct is always there.
constant THERE-ONLY-WHEN-GIVEN = set <strs anys any map ptr list>;

#| One field's value, as its kind wants it; a value of the wrong kind throws.
sub a-field-of-its-kind(Str $kind, Str $sub, $v, Str $here, Str $spec) {
    given $kind {
        when 'str'  { return a-string($v, $here) }
        when 'int'  { return an-int($v, $here) }
        when 'num'  { return a-number($v, $here) }
        when 'bool' { return a-bool($v, $here) }
        when 'strs' { return some-strings($v, $here) }
        when 'anys' {
            shape-error(phrase('protocol.cannot-unmarshal-as',
                found => json-type($v), where => $here,
                go-type => '[]interface'))
                unless $v ~~ Positional;
            return [ |@$v ];   # Raku++: [ @$v ] nests
        }
        when 'any'  {
            shape-error(phrase('protocol.cannot-unmarshal-as',
                found => json-type($v), where => $here,
                go-type => 'map'))
                unless $v ~~ Associative;
            return %( $v );
        }
        when 'map'  { return a-map($sub, $v, $here) }
        when 'obj' | 'ptr' { return load($sub, $v, :path($here)) }
        when 'list' {
            shape-error(phrase('protocol.cannot-unmarshal-as',
                found => json-type($v), where => $here,
                go-type => '[]' ~ $sub))
                unless $v ~~ Positional;
            return [ @$v.kv.map(-> $i, $e { load($sub, $e, :path("$here\[$i]")) }) ];
        }
        default { shape-error(phrase('protocol.bad-spec-for', :$spec, where => $here)) }
    }
}

sub a-string($v, Str $here) {
    return '' unless $v.defined;
    return $v if $v ~~ Str;
    shape-error(phrase('protocol.cannot-unmarshal-as',
        found => json-type($v), where => $here,
        go-type => 'string'));
}

sub an-int($v, Str $here) {
    return 0 unless $v.defined;
    return $v if $v ~~ Int;
    return $v.Int if $v ~~ Numeric and $v == $v.Int;
    shape-error(phrase('protocol.cannot-unmarshal-as',
        found => json-type($v), where => $here,
        go-type => 'int'));
}

sub a-number($v, Str $here) {
    return 0 unless $v.defined;
    return $v if $v ~~ Numeric and $v !~~ Bool;
    shape-error(phrase('protocol.cannot-unmarshal-as',
        found => json-type($v), where => $here,
        go-type => 'float64'));
}

sub a-bool($v, Str $here) {
    return False unless $v.defined;
    return $v if $v ~~ Bool;
    shape-error(phrase('protocol.cannot-unmarshal-as',
        found => json-type($v), where => $here,
        go-type => 'bool'));
}

sub some-strings($v, Str $here --> Array) {
    unless $v ~~ Positional {
        shape-error(phrase('protocol.cannot-unmarshal-as',
            found => json-type($v), where => $here,
            go-type => '[]string'));
    }
    my @l;
    for @$v.kv -> $i, $e {
        shape-error(phrase('protocol.cannot-unmarshal-as',
            found => json-type($e), where => "$here\[$i]",
            go-type => 'string'))
            unless $e ~~ Str;
        @l.push($e);
    }
    @l;
}

#| A map whose values are strings, or documents of the shape it names.
sub a-map(Str $sub, $v, Str $here --> Hash) {
    unless $v ~~ Associative {
        shape-error(phrase('protocol.cannot-unmarshal-as',
            found => json-type($v), where => $here,
            go-type => 'map'));
    }
    my %m;
    for $v.kv -> $k, $e {
        if $sub ne 'str' { %m{$k} = load($sub, $e, :path("$here.$k")); next }
        shape-error(phrase('protocol.cannot-unmarshal-as',
            found => json-type($e), where => "$here.$k",
            go-type => 'string'))
            unless $e ~~ Str;
        %m{$k} = $e;
    }
    %m;
}

#| A document of the named shape built from code: the same as load, but
#| for convenience with named arguments.
sub doc(Str $type, *%fields --> Hash) is export { load($type, %fields) }

# ------------------------------------------------------------ marshalling

sub empty-scalar($kind, $v --> Bool) {
    given $kind {
        when 'str'  { !$v.defined || $v eq '' }
        when 'int'  { !$v.defined || $v == 0 }
        when 'num'  { !$v.defined || $v == 0 }
        when 'bool' { !$v.defined || !$v }
        default     { !$v.defined || $v.elems == 0 }
    }
}

#| The plain data Go's encoding/json would emit for a document of the
#| named shape: an Ordered of the struct's fields, omitempty applied.
sub marshal(Str $type, Any $doc --> Ordered) is export {
    shape-error(phrase('protocol.no-shape-named', :$type)) unless %TYPES{$type}:exists;
    my @fields = %TYPES{$type}.List;
    my %in = $doc.defined ?? %($doc) !! %();
    my @pairs;
    for @fields -> $field {
        my ($name, $spec) = $field.key, $field.value;
        my ($kind, $sub, $omit) = parse-spec($spec);
        my $v = %in{$name};
        next if is-left-out($kind, $omit, $v);
        @pairs.push($name => as-written($kind, $sub, $v));
    }
    Ordered.new(:@pairs);
}

#| Whether Go's encoding/json leaves a field out: an omitempty field that
#| is empty, or a pointer that is not set.  A nested struct is always
#| there, and so is a list, map or any without omitempty (as null when it
#| was never given).
sub is-left-out(Str $kind, Bool $omit, $v --> Bool) {
    given $kind {
        when 'obj' { False }
        when 'ptr' { !$v.defined }
        when 'str' | 'int' | 'num' | 'bool' | 'strs' | 'anys' | 'any' | 'map' | 'list' {
            $omit && empty-scalar($kind, $v)
        }
        default    { True }
    }
}

#| A field's value as Go's encoding/json writes it.  A list, map or any
#| that was never given is null.
sub as-written(Str $kind, Str $sub, $v) {
    given $kind {
        when 'str'         { $v // '' }
        when 'int'         { ($v // 0).Int }
        when 'num'         { $v // 0 }
        when 'bool'        { $v // False }
        when 'obj' | 'ptr' { marshal($sub, $v) }
        default            { $v.defined ?? a-collection-as-written($kind, $sub, $v) !! Any }
    }
}

#| A list, map or any that was given, written out whole.
sub a-collection-as-written(Str $kind, Str $sub, $v) {
    given $kind {
        when 'strs' | 'anys' { [ |@$v ] }   # Raku++: [ @$v ] nests; |@$v flattens
        when 'any'           { %($v) }
        when 'map'           { %( $v.kv.map(-> $k, $e { $k => ($sub eq 'str' ?? $e !! marshal($sub, $e)) }) ) }
        when 'list'          { [ @$v.map({ marshal($sub, $_) }) ] }
    }
}

#| Wire JSON of a document, one line.
sub to-wire(Str $type, Any $doc --> Str) is export { encode-json(marshal($type, $doc)) }

#| Indented JSON of a document, for files.
sub to-pretty(Str $type, Any $doc --> Str) is export { encode-json-pretty(marshal($type, $doc)) }

#| The digest of a document: "sha256:<hex>" over its canonical form.
sub digest-doc(Str $type, Any $doc --> Str) is export { digest-of(marshal($type, $doc)) }
