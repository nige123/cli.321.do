# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::ACP::Grants;

use Do321::Protocol;

#| Which grants cover a kind of tool, as the protocol names kinds.

#| The grant a kind of tool needs: any one of those listed.  A kind that
#| changes nothing and reaches nothing needs none; one 321 does not know
#| is covered by no grant.
sub acp-kind-grants(Str $kind --> List) is export {
    given $kind {
        when 'read' | 'search'          { (CAP-REPO-READ, CAP-FILES-READ) }
        when 'edit' | 'delete' | 'move' { (CAP-REPO-WRITE, CAP-FILES-WRITE) }
        when 'execute'                  { (CAP-SHELL-RUN,) }
        when 'fetch'                    { (CAP-NET-FETCH,) }
        default                         { () }
    }
}

#| Whether these grants cover a tool of this kind.
sub acp-covered(Str $kind, @grants --> Bool) is export {
    return True if $kind eq 'think' | 'switch_mode';
    so acp-kind-grants($kind).first({ is-in($_, @grants) });
}
