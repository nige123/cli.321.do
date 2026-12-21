# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::Catalogues;

#| Where each part's words are kept, by language.  A catalogue is a
#| module of its own, lib/Do321/Words/<LANGUAGE>/<Part>.rakumod, and is
#| read the first time its part speaks and not before, so 321 starts by
#| reading the words of the one command it was asked.
#|
#| A new part, or a part in a new language, is a new module and one line
#| here.  The module is named in full on its line: the compiled 321
#| carries only the modules it can see named.

#| The words of a part in a language; nothing where nobody has written them.
sub catalogue-for(Str $language, Str $part --> Hash) is export {
    given $language {
        when 'en' { english-from-a-to-o($part) // english-from-p-to-z($part) // %() }
        default   { %() }
    }
}

# English is two tables, so each can be read at a glance: the parts from
# agents to orchestrate, then from packages to wire.
my sub english-from-a-to-o(Str $part) {
    given $part {
        when 'agents'      { require Do321::Words::EN::Agents <&agents-in-english>; agents-in-english() }
        when 'bench'       { require Do321::Words::EN::Bench <&bench-in-english>; bench-in-english() }
        when 'commands'    { require Do321::Words::EN::Commands <&commands-in-english>; commands-in-english() }
        when 'controller'  { require Do321::Words::EN::Controller <&controller-in-english>; controller-in-english() }
        when 'deck'        { require Do321::Words::EN::Deck <&deck-in-english>; deck-in-english() }
        when 'doctor'      { require Do321::Words::EN::Doctor <&doctor-in-english>; doctor-in-english() }
        when 'harness'     { require Do321::Words::EN::Harness <&harness-in-english>; harness-in-english() }
        when 'hook'        { require Do321::Words::EN::Hook <&hook-in-english>; hook-in-english() }
        when 'host'        { require Do321::Words::EN::Host <&host-in-english>; host-in-english() }
        when 'issuers'     { require Do321::Words::EN::Issuers <&issuers-in-english>; issuers-in-english() }
        when 'learning'    { require Do321::Words::EN::Learning <&learning-in-english>; learning-in-english() }
        when 'lessons'     { require Do321::Words::EN::Lessons <&lessons-in-english>; lessons-in-english() }
        when 'loading'     { require Do321::Words::EN::Loading <&loading-in-english>; loading-in-english() }
        when 'mission'     { require Do321::Words::EN::Mission <&mission-in-english>; mission-in-english() }
        when 'models'      { require Do321::Words::EN::Models <&models-in-english>; models-in-english() }
        when 'operations'  { require Do321::Words::EN::Operations <&operations-in-english>; operations-in-english() }
        when 'orchestrate' { require Do321::Words::EN::Orchestrate <&orchestrate-in-english>; orchestrate-in-english() }
        default             { Nil }
    }
}

my sub english-from-p-to-z(Str $part) {
    given $part {
        when 'packages' { require Do321::Words::EN::Packages <&packages-in-english>; packages-in-english() }
        when 'prompt'   { require Do321::Words::EN::Prompt <&prompt-in-english>; prompt-in-english() }
        when 'protocol' { require Do321::Words::EN::Protocol <&protocol-in-english>; protocol-in-english() }
        when 'receipt'  { require Do321::Words::EN::Receipt <&receipt-in-english>; receipt-in-english() }
        when 'registry' { require Do321::Words::EN::Registry <&registry-in-english>; registry-in-english() }
        when 'render'   { require Do321::Words::EN::Render <&render-in-english>; render-in-english() }
        when 'reports'  { require Do321::Words::EN::Reports <&reports-in-english>; reports-in-english() }
        when 'run'      { require Do321::Words::EN::Run <&run-in-english>; run-in-english() }
        when 'runner'   { require Do321::Words::EN::Runner <&runner-in-english>; runner-in-english() }
        when 'session'  { require Do321::Words::EN::Session <&session-in-english>; session-in-english() }
        when 'skills'   { require Do321::Words::EN::Skills <&skills-in-english>; skills-in-english() }
        when 'slash'    { require Do321::Words::EN::Slash <&slash-in-english>; slash-in-english() }
        when 'status'   { require Do321::Words::EN::Status <&status-in-english>; status-in-english() }
        when 'sys'      { require Do321::Words::EN::Sys <&sys-in-english>; sys-in-english() }
        when 'terrain'  { require Do321::Words::EN::Terrain <&terrain-in-english>; terrain-in-english() }
        when 'tool'     { require Do321::Words::EN::Tool <&tool-in-english>; tool-in-english() }
        when 'trust'    { require Do321::Words::EN::Trust <&trust-in-english>; trust-in-english() }
        when 'upgrade'  { require Do321::Words::EN::Upgrade <&upgrade-in-english>; upgrade-in-english() }
        when 'value'    { require Do321::Words::EN::Value <&value-in-english>; value-in-english() }
        when 'wire'     { require Do321::Words::EN::Wire <&wire-in-english>; wire-in-english() }
        default          { Nil }
    }
}
