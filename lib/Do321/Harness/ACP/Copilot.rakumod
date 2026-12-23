# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::ACP::Copilot;

use Do321::Protocol;
use Do321::Harness::Adapter;

#| GitHub Copilot CLI as an ACP agent: the grants it has tools for, and
#| how the flags it is started with hold it to them for one run.

#| The grants GitHub Copilot CLI has a tool for, as its tools.  Names as
#| its command reference gives them at 1.0.119.
constant COPILOT-TOOLS is export = %(
    CAP-REPO-READ,   ['view', 'glob', 'grep'],
    CAP-FILES-READ,  ['view', 'glob', 'grep'],
    CAP-REPO-WRITE,  ['create', 'edit', 'apply_patch'],
    CAP-FILES-WRITE, ['create', 'edit', 'apply_patch'],
    CAP-SHELL-RUN,   ['bash', 'list_bash', 'read_bash', 'stop_bash', 'write_bash'],
    CAP-NET-FETCH,   ['web_fetch'],
);

#| How GitHub Copilot CLI is held to these grants for one run: the tools
#| that exist for the model are named when it starts (--available-tools),
#| which its documentation says is fixed for the life of an ACP server.
#| Its built-in MCP servers and the repository's instructions are left
#| out, it is not let ask the person, and it does not update itself
#| mid-run.  Granted no tools it is given a name that is no tool, since
#| an empty list would not be a list.
sub copilot-hold(@grants, IO::Path $dir, *% --> Hash) is export {
    my @tools = tool-names(@grants, COPILOT-TOOLS);
    %(
        argv => [
            '--no-auto-update',
            '--available-tools=' ~ (@tools ?? @tools.join(',') !! '321-no-tools'),
            '--disable-builtin-mcps',
            '--no-custom-instructions',
            '--no-ask-user',
        ],
        env  => %( COPILOT_AUTO_UPDATE => 'false' ),
    );
}
