# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Demo::LaunchDay;

#| Launch day at a shop, the story '321 tui demo' tells for most of the
#| year: release 2.4 is nearly out.  Three of the crew are finishing
#| their part, two have finished, Cal waits on an answer about the
#| orders table, and '/start hal ...' sends Hal to ship it.

use Do321::Deck::Demo::Story;

#| The crew, their colours and the words each is known by.  Hal leads.
my constant %SHOP-CREW =
    hal => %(
        color  => '#ff4d4d',
        byline => 'holds the plan, heads the launch',
    ),
    ada => %(
        color  => '#e8b04b',
        byline => 'adds what was asked, and its tests',
    ),
    bea => %(
        color  => '#56b6c2',
        byline => 'bug hunter, by the book',
    ),
    cal => %(
        color  => '#98c379',
        byline => 'careful with every column',
    ),
    dot => %(
        color  => '#ff7eb6',
        byline => 'drafts the docs',
    ),
    eve => %(
        color  => '#c678dd',
        byline => 'examines every edge',
    ),
    fin => %(
        color  => '#d19a66',
        byline => 'finishes what the crew began',
    );

#| The day so far, and how it goes on once Mission Control shows.
my constant @THE-DAY =
    %(
        agent   => 'eve',
        end     => 'TST',
        harness => 'claude_code',
        begins  => -2400,
        request => 'run the checkout tests twice',
        steps   => (
            (100, 'read',      'tests/checkout.t'),
            (400, 'say',       'passed once; running them again'),
            (550, 'completed', 'passed twice: 412 tests, none flaky'),
        ),
    ),
    %(
        agent   => 'dot',
        end     => 'NTS',
        harness => 'codex',
        begins  => -2000,
        request => 'write the release notes for 2.4',
        steps   => (
            (500, 'say',       'reading 31 merged changes'),
            (750, 'completed', 'release notes written: 9 changes a customer will notice'),
        ),
    ),
    %(
        agent   => 'cal',
        end     => 'DB1',
        harness => 'gemini',
        begins  => -1100,
        request => 'move the orders table to the new schema',
        steps   => (
            (300, 'say',     'a dry run on a copy of orders came out clean'),
            (450, 'blocked', 'the move locks orders for 40 seconds: now, or at 02:00?'),
        ),
    ),
    %(
        agent   => 'ada',
        end     => 'KEY',
        harness => 'claude_code',
        begins  => -900,
        request => 'add passkey sign-in to the shop',
        steps   => (
            ( 50, 'read',      'lib/Shop/SignIn.pm'),
            (780, 'say',       'a passkey registers; on to signing in'),
            (906, 'say',       'signs in on a phone and on a laptop'),
            (914, 'completed', 'passkey sign-in added: 14 new tests pass'),
        ),
    ),
    %(
        agent   => 'bea',
        end     => 'CRT',
        harness => 'codex',
        begins  => -700,
        request => 'fix the flaky cart test',
        steps   => (
            (400, 'edit',      't/cart.t'),
            (610, 'say',       'it fails 1 run in 30: the clock at midnight'),
            (708, 'say',       'clock pinned: 120 runs clean'),
            (718, 'say',       '200 runs clean'),
            (721, 'completed', 'fixed: the cart test passed 200 runs in a row'),
        ),
    ),
    %(
        agent   => 'fin',
        end     => 'STG',
        harness => 'gemini',
        begins  => -400,
        request => 'build release 2.4 and check it on staging',
        steps   => (
            (340, 'say',       'building release 2.4'),
            (418, 'say',       'on staging: 38 of 38 pages answer'),
            (430, 'completed', 'release 2.4 built, and checked on staging'),
        ),
    );

#| What Hal does when the person sends him to ship it.
my constant @HAL-SHIPS-IT =
    (2,  'say',       'reading the release checklist'),
    (4,  'read',      'RELEASE.md'),
    (7,  'say',       'tests, notes and staging are green'),
    (10, 'say',       'rolling out, one server at a time'),
    (12, 'completed', 'shipped: release 2.4 is live on every server');

#| What Cal does once his question is answered, whichever way.
my constant @CAL-IS-ANSWERED =
    (2,  'say',       'as you say'),
    (5,  'say',       'orders moved: 81,204 rows, none lost'),
    (7,  'completed', 'orders are on the new schema: 81,204 rows, none lost');

#| What any other of the crew does when sent out.
my constant @ANY-OTHER-OF-THE-CREW =
    (2,  'say',       'reading the request'),
    (5,  'say',       'working through it'),
    (8,  'completed', 'done, and checked');

sub launch-day(--> Story) is export {
    Story.new(
        name           => 'launch',
        publisher      => 'example.shop',
        workspace      => '/work/shop',
        crew           => %SHOP-CREW,
        at-the-windows => <ada bea cal dot eve hal>,
        under-way      => @THE-DAY,
        started        => %( hal => %( end => 'SHP', steps => @HAL-SHIPS-IT ) ),
        answered       => %( cal => %( end => 'DB2', steps => @CAL-IS-ANSWERED ) ),
        any-other      => @ANY-OTHER-OF-THE-CREW,
        first-line     => 'Launch day, a demo: no agent runs here. Try /start hal ship release 2.4',
        when-it-ends   => 'launch day is over; no agent ran, and its home is gone',
    );
}
