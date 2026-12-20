# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Demo::ChristmasEve;

#| Christmas Eve at the North Pole, the story '321 tui demo' tells in
#| season: the reindeer are out delivering, Comet waits on an answer,
#| and '/start hal ...' sends Hal to light the way.  It was written for
#| the Raku advent calendar of 2026.

use Do321::Deck::Demo::Story;

#| The reindeer, their colours and the words each is known by.  Hal
#| leads, and lights the way.
my constant %REINDEER =
    hal    => %(
        color  => '#ff4d4d',
        byline => 'reads the route, lights the way',
    ),
    dasher => %(
        color  => '#e8b04b',
        byline => 'the dashing deliverer',
    ),
    dancer => %(
        color  => '#c678dd',
        byline => 'double-checks the list',
    ),
    vixen  => %(
        color  => '#56b6c2',
        byline => 'wraps with vim',
    ),
    comet  => %(
        color  => '#98c379',
        byline => 'covers the far side of the world',
    ),
    cupid  => %(
        color  => '#ff7eb6',
        byline => 'cares for every chimney',
    ),
    donner => %(
        color  => '#d19a66',
        byline => 'does the north',
    );

#| The evening: each mission, when it began (seconds from the moment
#| Mission Control shows; before that is the evening so far) and what it
#| does after, as [seconds from its start, what, words].
my constant @EVENING =
    %(
        agent   => 'dancer',
        end     => 'NCE',
        harness => 'claude_code',
        begins  => -2400,
        request => 'check the naughty and nice list twice',
        steps   => (
            (100, 'read',      'nice-list.csv'),
            (400, 'say',       'checked once; checking it twice'),
            (550, 'completed', 'checked twice: 1.9 billion nice, 3 naughty (all on appeal)'),
        ),
    ),
    %(
        agent   => 'cupid',
        end     => 'TKY',
        harness => 'codex',
        begins  => -2000,
        request => 'deliver presents to Tokyo',
        steps   => (
            (500, 'say',       'over Shibuya, rooftops all lit'),
            (750, 'completed', 'delivered: 2.1 million presents under 2.1 million trees'),
        ),
    ),
    %(
        agent   => 'comet',
        end     => 'SYD',
        harness => 'gemini',
        begins  => -1100,
        request => 'deliver presents to Sydney',
        steps   => (
            (300, 'say',     'over the Harbour Bridge'),
            (450, 'blocked', 'no chimney at 42 Wallaby Way: which way in?'),
        ),
    ),
    %(
        agent   => 'dasher',
        end     => 'WC2',
        harness => 'claude_code',
        begins  => -900,
        request => 'deliver presents to London',
        steps   => (
            ( 50, 'read',      'chimneys/london.json'),
            (780, 'say',       'over Hampstead: 1,206 chimneys to go'),
            (906, 'say',       'over Camden: 412 chimneys to go'),
            (914, 'completed', 'delivered: 8.9 million stockings filled in London'),
        ),
    ),
    %(
        agent   => 'vixen',
        end     => 'WRP',
        harness => 'codex',
        begins  => -700,
        request => 'wrap the last 4,000 presents',
        steps   => (
            (400, 'edit',      'presents.csv'),
            (610, 'say',       'wrapped 3,412 of 4,000'),
            (708, 'say',       'wrapped 3,780 of 4,000'),
            (718, 'say',       'wrapped 4,000 of 4,000: bows on'),
            (721, 'completed', 'all 4,000 wrapped, bows on'),
        ),
    ),
    %(
        agent   => 'donner',
        end     => 'KEF',
        harness => 'gemini',
        begins  => -400,
        request => 'deliver presents to Reykjavik',
        steps   => (
            (340, 'say',       'loading the sleigh'),
            (418, 'say',       'over Hallgrímskirkja: 96,000 stockings to go'),
            (430, 'completed', 'delivered: every stocking in Reykjavik'),
        ),
    );

#| What Hal does when the person sends him out.
my constant @HAL-LIGHTS-THE-WAY =
    (2,  'say',       'nose on full beam'),
    (4,  'read',      'fog-map.json'),
    (7,  'say',       'the fog is lifting over Rovaniemi'),
    (10, 'say',       'every sleigh is through the fog'),
    (12, 'completed', 'lit the way: every sleigh home before dawn');

#| What Comet does once her question is answered.
my constant @COMET-IS-ANSWERED =
    (2,  'say',       'in by the front door'),
    (5,  'say',       'carrots on the step, presents under the tree'),
    (7,  'completed', 'delivered to Sydney: front door, carrots on the step');

#| What any other reindeer does when sent out.
my constant @ANY-OTHER-REINDEER =
    (2,  'say',       'loading the sleigh'),
    (5,  'say',       'over the rooftops'),
    (8,  'completed', 'done, with a jingle');

sub christmas-eve(--> Story) is export {
    Story.new(
        name           => 'christmas',
        publisher      => 'north.pole',
        workspace      => '/north-pole/sleigh',
        crew           => %REINDEER,
        at-the-windows => <comet cupid dancer dasher hal vixen>,
        under-way      => @EVENING,
        started        => %( hal => %( end => 'RED', steps => @HAL-LIGHTS-THE-WAY ) ),
        answered       => %( comet => %( end => 'SYE', steps => @COMET-IS-ANSWERED ) ),
        any-other      => @ANY-OTHER-REINDEER,
        first-line     => 'Christmas Eve, a demo: no agent runs here. Try /start hal light the way through the fog',
        when-it-ends   => 'Christmas Eve is over; no agent ran, and its home is gone',
    );
}
