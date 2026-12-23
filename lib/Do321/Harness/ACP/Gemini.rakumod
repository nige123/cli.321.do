# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::ACP::Gemini;

use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Words;

#| Gemini CLI as an ACP agent: the grants it has tools for, and how its
#| own policy file holds it to them for one run.

#| The grants Gemini CLI has a tool for, as its tools.  Names as its
#| tools reference gives them at 0.72.0.
constant GEMINI-TOOLS is export = %(
    CAP-REPO-READ,   ['read_file', 'read_many_files', 'glob', 'grep_search', 'list_directory'],
    CAP-FILES-READ,  ['read_file', 'read_many_files', 'glob', 'grep_search', 'list_directory'],
    CAP-REPO-WRITE,  ['replace', 'write_file'],
    CAP-FILES-WRITE, ['replace', 'write_file'],
    CAP-SHELL-RUN,   ['run_shell_command'],
    CAP-NET-FETCH,   ['web_fetch'],
);

my sub toml-str(Str $s --> Str) { '"' ~ $s.subst('\\', '\\\\', :g).subst('"', '\\"', :g) ~ '"' }

#| How Gemini CLI is held to these grants for one run: what to add to its
#| command.  A policy file at the admin tier (--admin-policy), which is
#| above anything the person, an extension or the repository has set:
#| it allows the list and denies every other tool, an MCP server's
#| included.  It is written into $dir, which is the run's own.
#|
#| Its other means, a system settings file naming tools.core, is not
#| used: 0.72.0 skips one whose directory root does not own.
sub gemini-hold(@grants, IO::Path $dir, *% --> Hash) is export {
    my @tools = tool-names(@grants, GEMINI-TOOLS);
    my $policy = $dir.add('321.toml');
    my $allow = "[[rule]]\ntoolName = [{@tools.map({ toml-str($_) }).join(', ')}]\n"
        ~ "decision = \"allow\"\npriority = 900\n\n";
    my $deny = "[[rule]]\ntoolName = \"*\"\ndecision = \"deny\"\npriority = 100\n"
        ~ "denyMessage = \"{phrase('harness.no-such-tool-for-this-run')}\"\n";
    $policy.spurt((@tools ?? $allow !! '') ~ $deny);
    %( argv => [ '--admin-policy', $policy.Str ], env => %() );
}

#| Why Gemini CLI's own means would not hold here, or ''.  Its
#| documentation says a policy directory of the machine's replaces the
#| one named on the command line.
sub gemini-lacks(--> Str) is export {
    my $d = '/etc/gemini-cli/policies'.IO;
    ($d.d && (try $d.dir.first({ .extension eq 'toml' })).defined)
        ?? phrase('harness.the-machine-has-policies-of-its-own', directory => $d) !! '';
}
