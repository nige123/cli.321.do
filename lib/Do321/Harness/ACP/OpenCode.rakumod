# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::ACP::OpenCode;

use Do321::JSON;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Words;

#| OpenCode as an ACP agent: the grants it has permissions for, how the
#| configuration it is given holds it to them for one run, how it names
#| a model, and whose models it reaches on this machine.

#| The grants OpenCode has a permission for, as its permissions.  `edit`
#| is its one permission for edit, write and apply_patch.
constant OPENCODE-TOOLS is export = %(
    CAP-REPO-READ,   ['read', 'grep', 'glob', 'list'],
    CAP-FILES-READ,  ['read', 'grep', 'glob', 'list'],
    CAP-REPO-WRITE,  ['edit'],
    CAP-FILES-WRITE, ['edit'],
    CAP-SHELL-RUN,   ['bash'],
    CAP-NET-FETCH,   ['webfetch'],
);

#| The providers OpenCode names differently from 321.
constant %OPENCODE-PROVIDER-ID = %( github => 'github-copilot' );

#| How OpenCode is held to these grants for one run.  Its configuration
#| is given whole in the environment (OPENCODE_CONFIG_CONTENT): every
#| permission denied, then those the grants cover allowed.  So that
#| nothing loosens it: the repository's own configuration, agents and
#| plugins are not read (OPENCODE_DISABLE_PROJECT_CONFIG, --pure), the
#| person's configuration directory is replaced by an empty one of the
#| run's own, and Claude Code's skills are not borrowed.  Where it keeps
#| its sign-in is left alone.
sub opencode-hold(@grants, IO::Path $dir, :@providers, Str :$model = '', *% --> Hash) is export {
    my @allow = tool-names(@grants, OPENCODE-TOOLS);
    my $config = $dir.add('config');
    $config.mkdir(0o700);
    # the order is kept and the last rule that matches wins: the denial of everything comes first
    my @rules = '"*":"deny"',
        |@allow.map({ encode-json($_) ~ ':"allow"' }),
        '"todowrite":"allow"',
        '"external_directory":"deny"';
    my $permission = '{' ~ @rules.join(',') ~ '}';
    # only the providers it is signed in to: left alone it also offers
    # hosted models of its own that nobody chose
    my @enabled = @providers.map({ %OPENCODE-PROVIDER-ID{$_} // $_ });
    my $enabled = '[' ~ (@enabled || ('321-no-provider',)).map({ encode-json($_) }).join(',') ~ ']';
    my $configuration = '{"share":"disabled",' ~ opencode-model($model)
        ~ '"enabled_providers":' ~ $enabled
        ~ ',"permission":' ~ $permission
        ~ ',"agent":{"build":{"permission":' ~ $permission ~ '}}}';
    %(
        argv => [ '--pure' ],
        env  => %(
            OPENCODE_CONFIG_CONTENT         => $configuration,
            OPENCODE_DISABLE_PROJECT_CONFIG => '1',
            OPENCODE_DISABLE_CLAUDE_CODE    => '1',
            XDG_CONFIG_HOME                 => $config.Str,
        ),
    );
}

#| The model of one run, as OpenCode's configuration names it; nothing
#| when none was named, and it takes its own.  Its small model, which
#| titles a session, is named the same: left alone it is another model
#| of OpenCode's choosing, billed beside the one asked for.
sub opencode-model(Str $model --> Str) {
    return '' if $model eq '';
    '"model":' ~ encode-json($model) ~ ',"small_model":' ~ encode-json($model) ~ ',';
}

#| A run's model as a harness reaching several providers names it:
#| `provider/model`, by the name the harness has for the provider.  A
#| name already written so is left as it is.
sub held-model($spec --> Str) is export {
    my $model = $spec.model;
    return $model if $model eq '' || $model.contains('/') || $spec.model-provider eq '';
    (%OPENCODE-PROVIDER-ID{$spec.model-provider} // $spec.model-provider) ~ '/' ~ $model;
}

#| Whose models OpenCode reaches on this machine now: the providers it
#| lists models for, which are those it holds a credential or a key for.
#| It is asked for model names alone; no credential is read.  Its own
#| hosted models are listed whether or not anyone signed in to them, so
#| they count only when their key is in the environment or its own list
#| of sign-ins names them.
sub opencode-reaches(Str $path --> List) is export {
    my $said = said-by($path, 'models');
    return () without $said;
    my %name = %OPENCODE-PROVIDER-ID.antipairs;
    my @listed = $said.lines.map(*.trim).grep(/^ <[a..z0..9_.-]>+ '/' \S/).map({ .split('/')[0] }).unique;
    return () unless @listed;
    my $own = @listed.first('opencode') && opencode-own-signed-in($path);
    @listed.grep({ $_ ne 'opencode' || $own }).map({ %name{$_} // $_ }).sort.List;
}

#| Whether anyone signed in to OpenCode's own hosted models: their key
#| is in the environment, or `opencode auth list` names the sign-in.
#| That list gives names and kinds and never a credential.
sub opencode-own-signed-in(Str $path --> Bool) {
    return True if (%*ENV<OPENCODE_API_KEY> // '') ne '';
    my $said = said-by($path, 'auth', 'list') // '';
    so $said.subst(/ \e '[' <[0..9;]>* 'm' /, '', :g).lines.first(/^ \s* '●' \s+ 'OpenCode' >> /);
}

#| What a command printed, or nothing when it could not be run or failed.
sub said-by(Str $path, *@args --> Str) {
    my $p = try run $path, |@args, :out, :err;
    return Str without $p;
    my $said = $p.out.slurp(:close); $p.err.slurp(:close);
    $p.exitcode == 0 ?? $said !! Str;
}

#| Why OpenCode, installed, still cannot run: it reaches no provider
#| anyone signed it in to.
sub opencode-ready(Str $path --> Str) is export {
    opencode-reaches($path) ?? '' !! phrase('harness.opencode-is-not-signed-in');
}
