# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Help;

#| Help a person can hold in their head.
#|
#| '321 help' shows the handful of commands for everyday work and the
#| few for when intent must hold, and stops.  Everything else is one
#| step away: '321 help more' lists the rest in small groups, '321 help
#| machine' the commands a tool calls, and '321 help <command>' says
#| what one command is for, how to call it, and gives one example.  No
#| screen here is long, on purpose: a person reading help is in the
#| middle of something else.
#|
#| An action is a word, never a flag: '321 iz4 install', '321 key new'.
#| Flags only adjust how a command does its one thing.
#|
#| Examples are built from what is configured on this machine (the first
#| alias in the trust file) so they are the person's own commands.  When
#| nothing is configured the examples use 'helper', the unbranded fixture
#| name, never an official agent: the runtime hard-codes no agent name.

use Do321::Screen::Look;

#| What a capability lets an agent do, in the words a person weighing one
#| agent against another can read.  A capability with no plain words is
#| shown by its own name rather than guessed at.
constant %CAP-PLAIN = (
    'repo.read'     => 'read the files in your workspace',
    'repo.write'    => 'change files in your workspace',
    'shell.run'     => 'run shell commands there',
    'net.fetch'     => 'fetch things over the network',
    'files.read'    => 'read files outside the workspace',
    'files.write'   => 'write files outside the workspace',
    'model.text'    => 'ask a model for text',
    'deploy.read'   => 'read what is deployed',
    'deploy.plan'   => 'plan a deployment without carrying it out',
    'deploy.invoke' => 'carry out a deployment',
    'browser.read'  => 'open and read pages in the browser on your machine, with the sign-ins it holds',
    'browser.act'   => 'click, type and fill in forms on those pages',
);
sub capability-plain(Str $cap --> Str) is export { %CAP-PLAIN{$cap} // $cap }

#| A topic: the words that name it, how it is shown in a list, the group
#| it is listed under, one line saying what it is for, how to call it, a
#| few lines more, and one example.  '<agent>' in any of them becomes the
#| person's own first agent.
class Topic is export {
    has Str $.name    is required;
    has Str $.shown   = '';
    has Str $.group   is required;
    has Str $.summary is required;
    has @.usage;
    has Str $.more = '';
    has Str $.example = '';
    method listed(--> Str) { $!shown ne '' ?? $!shown !! $!name }
}

sub t(Str $name, Str $group, Str $summary, @usage, Str $more = '', Str $example = '', Str :$shown = '') {
    Topic.new(:$name, :$shown, :$group, :$summary, :@usage, :$more, :$example);
}

constant EVERY-DAY = 'Every day';
constant HOLD      = 'When intent must hold';
constant MACHINE   = 'For tools';
constant RUNS      = 'Runs that outlive the terminal';
constant RUNS-MORE = 'Runs';
constant STEERING  = 'Steering a run';
constant LEARN     = 'Getting better';

#| Every command, in the order it is listed.
sub topics(--> List) is export {
    (
    t('ask', EVERY-DAY, 'hand an agent the work; the receipt says what happened',
      ['321 <agent> <request...>', '321 <publisher>/<agent> <request...>', '321 <agent> -                      (the request from standard input)'],
      'The request is plain words. It becomes the objective of a work package and is never handed to a shell. While it runs at a terminal, type to steer, /pause, /resume, /stop; Ctrl-C stops. The screen is the verdict, what changed and the receipt; --verbose before the name shows the trust, grants, every event and tool call. Other options: 321 help options.',
      '321 <agent> note: remember the milk', :shown('<agent> <request...>')),
    t('agents', EVERY-DAY, 'who you can ask here',
      ['321 agents', '321 agents <agent>'],
      'Each configured package with its trust level, version and alias, read from ~/.321/trust.json. With a name it is 321 whois: an introduction to that agent. 321 help trust says how one is added.',
      '321 agents'),
    t('status', EVERY-DAY, 'your last runs, and what to do next',
      ['321 status', '321 status --runs N'],
      'One screen: where you are and whether an IZ4 governs it, the agents, the deploy binding, whether receipts are signed, the last runs, and the next step the newest run that needs you is waiting for. A receipt says what ran and what changed, never that the work is right.',
      '321 status'),
    t('log', EVERY-DAY, 'what the crew has done, and what came of it',
      ['321 log', '321 log --days N', '321 log --agent NAME'],
      'The receipts read back, newest first: a count for each outcome that happened and none for an outcome that did not, what was actually spent and how many runs reported nothing, then a row per run with who did it and how it ended. The last seven days unless --days says otherwise. It reads receipts and changes nothing.',
      '321 log --days 30'),
    t('receipt', EVERY-DAY, 'what a run did, and what its receipt proves',
      ['321 receipt show <run>', '321 receipt verify FILE', '321 receipt verify FILE --key B64'],
      'show reads a run\'s receipt back: what was asked and happened, what ran it, what changed, what checked it and what nothing established, its authority, time and cost, lessons, what was said since, and the signature; e shows it in Mission Control. verify checks the digest and the signature against this 321\'s key, or --key. A receipt never says the work is right.',
      '321 receipt show 3by', :shown('receipt show <run>')),

    t('tui', RUNS, 'every run on one screen, watched and steered',
      ['321 tui', '321 tui welcome', '321 tui demo [hal <request...>]'],
      '321 alone at a terminal opens it too. Mission Control: a line an agent, the 3 2 1 (what to do about the run under the cursor; Enter does the first) and a prompt to speak to it. Runs keep going when you close it. A welcome plays the first time; welcome plays it again, and demo plays a made-up day, where no agent runs. In a pipe: this help, and 321 start, 321 stop and --brief.',
      '321 tui'),
    t('start', RUNS-MORE, 'start a run that keeps going when you leave',
      ['321 start <agent> <request...>', '321 start --package FILE [--signature FILE] [--continue|--follows RECEIPT]'],
      'The run has its own id, host and budget, and goes on after this terminal closes. --harness asks for one harness; the run is refused if it cannot enforce what the agent needs. --isolate gives it a git worktree of its own. --package FILE hosts a work package something else issued, as it stands; --continue RECEIPT goes on from that receipt as a new run; --follows RECEIPT comes after the run of another package, on its harness session.',
      '321 start <agent> tidy the README', :shown('start <agent> <request...>')),
    t('orchestration', RUNS-MORE, 'an agent that delegates plans; 321 checks it and runs it',
      ['321 <agent that delegates> <objective...>', '321 orchestration [list|show|follow|stop|resume] [<id>]'],
      'An agent whose package delegates (n1on) answers with a plan: units, each for one agent, in order or at once, with an independent review where it asks. The plan is refused whole if a unit is for an agent off its team or needs more than you could grant that agent yourself. Each unit is a run of its own, spending from what is left of the budget; stop stops every run under it. Units that write work at once; 321 commits each one\'s finished work.',
      '321 n1on fix the failing test and have the fix checked', :shown('orchestration')),
    t('stop', RUNS-MORE, 'ask a run to stop, and wait for its own word',
      ['321 stop <run>', '321 stop <run> --force'],
      'Asks through the run\'s inbox and waits for the run to say it stopped. --force stops a run whose host is not answering, by process identity. A run is named by its id or the last three characters of it.',
      '321 stop 3by', :shown('stop <run>')),

    t('steer', STEERING, 'say something to a run while it works',
      ['321 steer <run> <words...>'],
      'The words go to the run through its inbox, and the result says whether the run took them. On Mission Control, typing on the input line does the same for the run you are on.',
      '321 steer 3by use the newer file', :shown('steer <run> <words...>')),
    t('hold', STEERING, 'end its current step now and wait',
      ['321 hold <run>'],
      'The run stops at the end of what it is doing and waits; nothing is lost. 321 resume carries it on. On Mission Control it is /hold, or the Hold it choice of the 3 2 1.',
      '321 hold 3by', :shown('hold <run>')),
    t('resume', STEERING, 'carry on a held run where it was',
      ['321 resume <run>'],
      'A held run carries on its conversation where it was held. On Mission Control it is /resume, or the Carry on choice of the 3 2 1.',
      '321 resume 3by', :shown('resume <run>')),

    t('attach', RUNS-MORE, 'open Mission Control on one run',
      ['321 attach <run>'],
      'Mission Control with that run selected. In a pipe it prints the run\'s phase instead.',
      '321 attach 3by', :shown('attach <run>')),
    t('restart', RUNS-MORE, "run an ended run's request again, with its own budget",
      ['321 restart <run>', '321 restart <run> --harness NAME'],
      'A new run with its own id and budget; the old receipt is unchanged. It asks first on a terminal and takes --yes in a pipe. --harness runs it on another harness.',
      '321 restart 3by', :shown('restart <run>')),

    t('value', LEARN, 'what the work cost, and what it saved',
      ['321 value', '321 value --days N --agent NAME --here', '321 value baseline --minutes N --rate DOLLARS'],
      'Money and tokens as each harness reported them, time, retries, and what people said of the results. A run that reported no cost is unknown, never free. Savings are an estimate against your own baseline: they count only accepted work, set everything spent against it, and are withheld until there is enough of it. --here counts this repository\'s runs. --json is all of it.',
      '321 value --days 30'),
    t('outcome', LEARN, 'say what came of a run',
      ['321 outcome <run> accepted|rejected|corrected [why...]', '  [--steer WORDS]... [--steered N] [--answered N]', '  [--cause WHAT] [--judge KIND] [--met|--unmet CONDITION]... [--rework WORDS]'],
      'Typed here, an outcome is a person\'s; a work system says --judge (person, agent, deterministic, self). It is kept beside the receipt. --cause says what went wrong; a request, harness, model or authority teaches the agent nothing. A correction and each --steer become lessons on trial where the run worked.',
      '321 outcome 3by accepted', :shown('outcome <run> WORD')),
    t('lessons', LEARN, 'what agents have learnt in this repository',
      ['321 lessons [show ID | review]', '321 lessons add [--agent A] [--path FILES] [--to STORE] <words...>',
       '321 lessons why [--agent A] [the request]', '321 lessons scope ID --path FILES | --everywhere',
       '321 lessons keep|revert|restore|remove ID'],
      'Advice learnt doing work here, kept in .321/lessons and told only to the runs here it is for. A correction is for the files or operation its run worked on until scope says more; why says who is told. Grants nothing.',
      '321 lessons add --agent helper run the tests with prove -j4'),

    t('operations', LEARN, 'agent work in this repository, step by step',
      ['321 operations [show ADDRESS]', '321 operations new NAME [--title WORDS] [--personal AGENT]', '321 operations step OPERATION <what it is for...>', '321 --step OPERATION/STEP [--recall REPORT] <agent> <request...>'],
      'Kept under .321/operations here and nowhere else. A run on --step is told what that step waits on found, what it left open and what waits on it, and leaves its report on the step. Addresses are for life: local/operation/NAME/STEP/REPORT, or a number under 321 operations use.',
      '321 --step paydance/2 b1ll add the unique constraint'),
    t('operations due', LEARN, 'steps set to run later, and what starts them',
      ['321 operations step OPERATION <words...> --agent A [--at TIME]', '321 operations step ... --every day --time HH:MM [--tz ZONE]', '321 operations due', '321 operations wake [status | install | remove]', '321 operations hold|release STEP'],
      'operations wake starts what is due, once per occurrence, under today\'s trust; a missed day is not made up. Nothing wakes 321 by itself: wake install, with your yes, adds a line to your crontab.',
      '321 operations step n1on sweep --sweep all --every day --time 02:00'),
    t('reports', LEARN, 'what each action left, recalled by address or words',
      ['321 reports show ADDRESS[#PART]', '321 reports record RUN [--step ADDRESS]', '321 reports add FILE|- | find WORDS | related ADDRESS | check', '321 reports sweep [OPERATION]'],
      'Written once, never changed. #summary, #digest or #dossier gives as little as is needed. A report is its writer\'s word: it grants nothing. sweep makes a digest of an operation (NAME/digest/N), each item naming its reports; a run takes it in place of the reports it covers.',
      '321 reports record 3by --step paydance/2'),

    t('issuers', LEARN, 'work systems whose signed work joins Terrain here',
      ['321 issuers [list]', '321 issuers trust NAME --key KEY --link-kind KIND --place DIR', '321 issuers refresh NAME --from FILE|-', '321 issuers key|suspend|resume|forget NAME ...'],
      'Trusted once, its signed work joins an operation of its own here. It grants nothing; a signature that fails is refused. refresh takes its key list: a signed revocation holds for good, an endorsed key waits for your --accept.',
      '321 issuers trust api.123.do --key <base64> --link-kind track --place any'),

    t('resources', 'Agents and trust', 'other repositories and files a run can be given',
      ['321 resources [add NAME PATH [--url ADDRESS] | remove NAME]', '321 --with NAME[:write] <agent> <request...>'],
      'What a run is given besides its own directory. A resource has a name; where it is on this machine stays in ~/.321/resources.json. A run gets those named with --with and no others, to read, or NAME:write to change. With 321 start --isolate each one it may change is a worktree of its own. The receipt records where the work was done. Not a sandbox.',
      '321 --with api:write --with docs b1ll rename the field in both'),

    t('skills', LEARN, 'skills here, and those the registry offers',
      ['321 skills [available] | install|show|rollback|remove PUBLISHER/NAME', '321 skills make NAME LESSON... | make NAME --from PATH | always ID [off]', '321 skills publish mine/NAME | draft AGENT | export ID DIR | check ID|DIR', '321 --skill PUBLISHER/NAME <agent> <request...>'],
      'Know-how a person wrote, in the open skill format. make keeps yours as mine/NAME, from a SKILL.md, a skill folder or this repository\'s kept lessons; always gives one to every run you start; publish sends it to the registry. It grants nothing.',
      '321 skills install acme/review'),
    t('commands', LEARN, 'the slash commands here, where each comes from',
      ['321 commands [list|show NAME|check [FILE...]]', '321 /NAME [@AGENT] [--harness H] [words...]'],
      'Type / in Mission Control to find one. Native ones are 321 itself and call no model; agent ones are a request written once: review, test, security, explain, a .md file in .321/commands (this repository) or ~/.321/commands (yours), or an installed skill by its name. What a command requires is asked for as grants of the run: it grants nothing. A nearer one shadows a name; /builtin:review reaches the other.',
      '321 /review src/'),
    t('registry', LEARN, 'the agent registry and your copy of it',
      ['321 registry [sync]', '321 registry token   (the token from standard input)', '321 registry use URL'],
      'Agents and skills are described at agents.321.do. sync reads what you may see, with your token when you have one, and keeps a copy; 321 works from the copy when the registry cannot be reached, and says how old it is. A failed sync keeps the copy there was. The registry never serves agent packages: those are pinned in the trust file. Needs curl.',
      '321 registry sync'),
    t('record', LEARN, 'how an agent has done, as reported',
      ['321 record AGENT', '321 record share [on|off]'],
      'An agent version shows its record at the registry once enough people have reported: how often its work was accepted, and what it took. They are reports, not verified. share on adds yours at the next registry sync: only runs you gave an outcome, and never the request, files, lessons or notes. share alone shows what would go. Off by default.',
      '321 record 1da'),
    t('choose', LEARN, 'what an agent would run a request on, and why',
      ['321 choose AGENT <request...>', '321 --profile deep choose AGENT <request...>'],
      'An agent reads what kind of work a request is and asks for a size of model and an effort; 321 picks a harness here that holds the package to its grants and can run it, and pins that. choose shows the plan and its reasons and runs nothing. Earlier comparable runs you gave an outcome move the choice once there are three. --task, --profile, --model and --effort, before the agent name, set it by hand.',
      '321 choose b1ll fix the failing test'),
    t('harness check', LEARN, 'which version of a harness is trusted here',
      ['321 harness check [NAME]', '321 harness pin NAME [VERSION]', '321 harness rollback NAME'],
      'A harness updates itself. check reads each one here: its version, and whether its help still names every flag 321 passes. No model is called. pin promotes a version as known good; where versions are kept side by side, 321 then runs that one. rollback returns to the one before. A receipt names the version its run was on.',
      '321 harness check'),
    t('models', LEARN, 'the models each harness here can be asked for',
      ['321 models', '321 models --json'],
      'A row per model a harness here can be asked for: its size class and its list price. The harness signs in and pays; 321 names the model to it and holds no key. A price is for estimates: what a run cost is on its receipt. A file in ~/.321/models adds a provider (model-connector.v1).',
      '321 models'),

    t('iz4 install', HOLD, 'wire the project\'s IZ4 into the harness here',
      ['321 iz4 install', '321 iz4 install --advisory', '321 iz4 install --harness NAME'],
      'Writes the hooks that put the IZ4 before the agent, hold an edit or a shell command until it is checked, and check the finished turn, as strongly as the harness allows, then reads them back. Installing again changes nothing. --advisory wires the context alone: nothing is refused. --workspace DIR names another directory.',
      '321 iz4 install'),
    t('iz4 status', HOLD, 'what is enforced here, one verdict per harness',
      ['321 iz4 status', '321 iz4 status --verbose'],
      'A row per harness: its level (aware, checked or guarded), what that is made of, and when iz4 last checked work here, from the hooks\' own records. A row marked ? had calls that could not reach iz4. --verbose lists every control, the warnings and the checks of the last seven days. 321 help enforcement explains the levels.',
      '321 iz4 status'),

    t('whois', 'Agents and trust', 'meet an agent: what it is for, how it works, what it may do',
      ['321 whois <agent>'],
      'An introduction in the package\'s own words: what it is for, its personality, how it speaks and how it decides, what each skill it carries says it does, what it asks to be allowed and what it refuses, and the trust it holds here. A run gets only what that, your grants and this machine\'s policy agree on. In a pipe, --brief gives id, version, level, byline and role.',
      '321 whois <agent>', :shown('whois <agent>')),
    t('trust', 'Agents and trust', 'the trust file: what may run here',
      ['321 trust show', '321 trust check', '321 trust project [pin AGENT]', '321 trust network [none|provider_only|open]', '321 trust now [N|none]'],
      '~/.321/trust.json (--trust FILE names another) says what may run: a pinned package, a development pin or a local path. check loads each. project shows what this repository pins (.321/pins.json); a run on another is refused.',
      '321 trust network open'),
    t('packages', 'Agents and trust', 'check, digest and read agent packages',
      ['321 packages validate DIR', '321 packages digest DIR [--write]', '321 packages show ID', '321 packages builtin prompt'],
      'A package is a directory with agent.json, a DIGEST and optionally a SIGNATURE. Loading one never runs anything in it and installs nothing. builtin prompt writes the built-in prompt-only package and prints its path: into a pipe, the path alone.',
      '321 packages validate ./my-package'),
    t('doctor', 'Agents and trust', 'what this machine can run and enforce',
      ['321 doctor', '321 doctor --verbose'],
      'A row per adapter 321 knows: whether it is here and how much it enforces; then the tools bound to procedures by explicit path, whether iz4 can be driven, the trust file and the policy in words. --verbose lists what each adapter enforces, feature by feature.',
      '321 doctor'),
    t('key', 'Agents and trust', 'this 321\'s receipt-signing key',
      ['321 key', '321 key new'],
      'With a key under ~/.321 every receipt this 321 writes is signed over its digest; the public half is what a checker pins. Alone it shows the key; new makes one.',
      '321 key new'),

    t('deploy', 'Deploying', 'look, plan, then go: the deploy tool and its boundary',
      ['321 <agent> status', '321 <agent> plan SERVICE TARGET', '321 <agent> go SERVICE TARGET'],
      'An agent\'s procedures call the dp tool at DP_BIN; nothing is found by PATH. plan gives an exact, checkable plan, and a plan is not an approval. At a terminal, typing the go is your approval: 321 plans first, binds the approval to that exact plan, checks nothing moved, then executes where DP_EXECUTE allows. 321 status shows the binding on this machine.',
      '321 <agent> plan app.web live', :shown('<agent> plan|go SERVICE TARGET')),

    t('harness detect', 'Harnesses', 'the agent environments 321 knows, and which are here',
      ['321 harness detect', '321 harness detect --verbose'],
      'A row per harness: whether it is installed and whether this project is wired into it. --verbose lists the controls it can be driven from: what it enforces, what it only advises, what it cannot do.',
      '321 harness detect'),
    t('harness recommend', LEARN, 'which harness your judged runs point to',
      ['321 harness recommend AGENT [request...]'],
      'Advice, never a choice made for you: you name a harness with --harness. Only harnesses that may have the work are weighed; grants and policy are settled first. It reads this machine\'s own runs of the agent and the outcomes you gave them, and sends nothing. Fewer than three judged runs on a harness is not evidence, and it says so.',
      '321 harness recommend b1ll'),
    t('harness notes', LEARN, 'what 321 knows about driving each harness',
      ['321 harness notes [NAME]'],
      'How a harness behaves when driven: its flags, its limits, what it keeps. Each note says where it came from: the harness\'s documentation, the real harness asked made-up questions, or the benchmark. Never a run of anyone\'s work. The notes are part of the release; nothing is fetched or sent, and a note grants nothing.',
      '321 harness notes codex'),
    t('harness can', 'Harnesses', 'what each harness can enforce when it runs an agent',
      ['321 harness can'],
      'A row per harness 321 can run an agent on: whether it is ready, what it enforces and what it cannot. An agent runs only on a harness that enforces what its package needs.',
      '321 harness can'),
    t('iz4 remove', 'Harnesses', 'take out only what 321 installed for IZ4',
      ['321 iz4 remove', '321 iz4 remove --harness NAME'],
      'Removes the hooks 321 wrote and nothing else; wiring an earlier iz4 made is left as it is.',
      '321 iz4 remove'),
    t('enforcement', 'Harnesses', 'what aware, checked and guarded mean',
      ['321 help enforcement'],
      'Four levels, as separate facts. aware: the agent is given the IZ4 before it works. checked: the finished turn is checked against it. guarded: an edit or a shell command is held until it is checked. verified is earned by a run and recorded on its receipt. A context in a prompt is told, never enforced, so aware alone refuses nothing.',
      '321 iz4 status', :shown('help enforcement')),
    t('hooks', 'Harnesses', 'the older direct wiring: see it, or take it out',
      ['321 hooks status --command CMD', '321 hooks remove --command CMD'],
      'An earlier iz4 wrote its own hook command into a harness. 321 no longer writes one: install is refused, status reports what is there, remove takes it out. 321 iz4 install adopts old wiring instead.',
      "321 hooks status --command 'iz4 hook'"),

    t('options', 'The tool', 'the options that go before the agent name',
      ['321 [options] <agent> <request...>',
       '  --workspace DIR        --package-dir DIR      --attach FILE',
       '  --done TEXT            --grant CAP            --harness NAME',
       '  --placement client|server|either   --network none|provider_only|open',
       '  --non-interactive  --trust FILE  --verbose  --json  --brief  --plain'],
      'workspace: where the work happens. done: a completion condition. grant: a capability. harness: which one runs it. network: the agent\'s own; shell never implies it. verbose: everything. json, brief, plain: for pipes.',
      "321 --done 'a note exists' <agent> note: remember the milk", :shown('help options')),
    t('version', 'The tool', 'which 321 this is', ['321 version'], '', '321 version'),
    t('help', 'The tool', 'this help',
      ['321 help', '321 help COMMAND', '321 help more', '321 help machine'], '', '321 help status'),

    t('run', MACHINE, 'a work package in, events and a receipt out',
      ['321 run --package FILE|- [--workspace DIR] [--receipt FILE] [--events FILE]',
       '321 run --continue RECEIPT --package FILE'],
      'Standard input carries the package (with --package -), then directives, one JSON object per line; standard output carries run events, then exactly one receipt. --run-id, --history-dir, --adapter and --package-dir as for a person. continue resumes a blocked run of the same package: cost and attempts carry forward, the old receipt is linked. Schemas: schemas/*.v1.json.',
      '321 run --package work.json --receipt receipt.json'),
    t('hook', MACHINE, 'the glue a harness calls at one of its events',
      ['321 hook HARNESS CONTROLLER CONTROL'],
      'Reads the harness\'s native event on standard input, asks the controller, and answers in the harness\'s own terms. 321 iz4 install writes it into a project\'s settings; it is not typed by hand.',
      '321 hook claude_code iz4 filesystem_guard < event.json'),
    t('host', MACHINE, 'the process that keeps one run going',
      ['321 host DIR'],
      'What 321 start leaves running: it drives one run in its directory, takes steers and stops from the inbox there, and writes the status Mission Control reads. 321 start and 321 restart start it; a person does not.',
      '321 start <agent> <request...>', :shown('host DIR')),
    t('completion', MACHINE, 'what your shell offers when you press TAB',
      ['321 completion bash|zsh|fish', '321 completion words -- <typed...>    (a shell calls this)'],
      'Write the line your shell sources: bash in ~/.bashrc, zsh in ~/.zshrc, fish in ~/.config/fish/completions/321.fish. The script holds no list of its own; it asks 321 completion words, which reads the same registry dispatch and help read, so nothing goes stale. Completing starts nothing and asks for no authority.',
      '321 completion bash >> ~/.bashrc', :shown('completion bash|zsh|fish')),
    t('upgrade', MACHINE, 'put the latest released 321 where this one is',
      ['321 upgrade', '321 upgrade check', '321 upgrade to VERSION'],
      'It happens only when you type it: 321 never looks for a newer version by itself. The file is compared with the sha256 its release publishes, and run once to say which 321 it is, before anything changes; the one it replaces is kept beside it. That shows the download is whole, not who built it. check only looks. A 321 built in its own repository is brought up to date there.',
      '321 upgrade', :shown('upgrade')),
    t('brief', MACHINE, 'pipeline mode: one tab-separated record per line',
      ['321 --brief COMMAND...', 'DO_321_BRIEF=1 321 COMMAND...'],
      'The result alone, no title, rows or next step; a failure is one line on standard error and the exit code; --json is the other form, not both. Records: status when agent status request waiting-on; agents id level version alias; trust check loads|failed id level why; packages validate valid id version digest; packages builtin and digest the value alone; a run kind text per event, then status package summary receipt waiting-on.',
      '321 --brief status | cut -f3'),
    )
}

sub topic(Str $name --> Topic) is export { topics().first({ .name eq $name }) // Topic }

sub topic-names(--> List) is export { topics().map(*.name).List }

#| The agent name used in examples: the first configured alias, else the
#| first configured id, else the unbranded 'helper'.
sub example-agent(%ctx --> Str) is export {
    my @a = @(%ctx<agents> // []);
    @a ?? @a[0].Str !! 'helper';
}

my sub own(Str $s, %ctx --> Str) { $s.subst('<agent>', example-agent(%ctx), :g) }

#| The mark in text, one line: the icon, then the name and what it is for.
sub text-logo(--> Str) is export {
    "{icon()} 321.do - Ready. Set. Do.";
}

my sub listing(Topic $t, Int $w, %ctx --> Str) { sprintf("  321 %-{$w}s %s", own($t.listed, %ctx), $t.summary) }

#| The first screen: what 321 is, the commands for everyday work, the
#| few for when intent must hold, and where the rest is.  Nothing more.
sub help-index(%ctx = %() --> Str) is export {
    my @l = '', text-logo() ~ '  Drive agents that learn while they work.', '';
    for EVERY-DAY, RUNS, HOLD -> $g {
        @l.push: $g;
        @l.push: listing($_, 22, %ctx) for topics().grep({ .group eq $g });
        @l.push: '';
    }
    @l.push: '321 help COMMAND    more on one command, with an example';
    @l.push: '321 help more       the rest: runs, trust, deploying, harnesses, the tool';
    @l.push: '';
    own(@l.join("\n") ~ "\n", %ctx);
}

#| Everything not on the first screen, in small groups.  The commands a
#| tool calls are left to '321 help machine'.
sub help-more(%ctx = %() --> Str) is export {
    my @l = '', "{icon()} 321 help more: runs, trust, deploying, harnesses, the tool", '';
    # the groups the other screens show are left to them
    my @groups = topics().map(*.group).unique;
    for @groups.grep({ $_ ne EVERY-DAY && $_ ne RUNS && $_ ne HOLD && $_ ne MACHINE && $_ ne LEARN }) -> $g {
        @l.push: $g;
        # help itself is the screen being read, and the line under says how to ask
        @l.push: listing($_, 28, %ctx) for topics().grep({ .group eq $g && .name ne 'help' });
        @l.push: '';
    }
    @l.push: '321 help COMMAND    more on one command, with an example';
    @l.push: '321 help learning   cost and savings, outcomes, lessons, skills';
    @l.push: '321 help machine    the commands a tool calls';
    @l.push: '';
    @l.push: 'Highlights appear only on a terminal: NO_COLOR, --plain or DO_321_COLOR=0 turns them off, '
        ~ 'DO_321_COLOR=1 keeps them; --json and --brief are for tools.';
    @l.push: '';
    own(@l.join("\n") ~ "\n", %ctx);
}

#| Getting better: what the work cost, what came of it, and what was learnt.
sub help-learning(%ctx = %() --> Str) is export {
    my @l = '', "{icon()} 321 help learning: cost, outcomes, lessons, skills", '';
    @l.push: listing($_, 24, %ctx) for topics().grep({ .group eq LEARN });
    @l.push: '';
    @l.push: 'A lesson belongs to the repository it was learnt in (.321/lessons) and is told';
    @l.push: 'only to runs there, as what is already known. It grants nothing. What you want';
    @l.push: 'an agent to do everywhere is a skill you wrote: 321 skills always gives it to';
    @l.push: 'every run you start. A work system keeps the lessons of its own places.';
    @l.push: '';
    @l.push: '321 help COMMAND    more on one command, with an example';
    @l.push: '';
    own(@l.join("\n") ~ "\n", %ctx);
}

sub help-machine(%ctx = %() --> Str) is export {
    my @l = '', "{icon()} 321 help machine: what a work system, a harness or a CI job calls", '';
    @l.push: listing($_, 14, %ctx) for topics().grep({ .group eq MACHINE });
    @l.push: '';
    @l.push: 'Every command answers as a document with --json or, in pipeline mode, as';
    @l.push: 'one tab-separated record per line (--brief, or DO_321_BRIEF=1 for a';
    @l.push: 'session; 321 help brief lists the records). A run with --json prints';
    @l.push: 'events as JSON lines, then the receipt.';
    @l.push: 'Exit codes: 0 completed or no change, 2 blocked,';
    @l.push: '3 stopped, 4 failed, 5 denied, 64 usage, 65 malformed input, 70 internal.';
    @l.push: '';
    own(@l.join("\n") ~ "\n", %ctx);
}

#| One command: what it is for, how to call it, a little more, one example.
sub help-topic(Topic $t, %ctx = %() --> Str) is export {
    my @l = '', header($t.name, $t.summary), '';
    @l.push: "  $_" for $t.usage;
    if $t.more ne '' { @l.push: ''; @l.append: wrap-at($t.more, 76) }
    if $t.example ne '' { @l.push: '', 'For example:', "  {$t.example}" }
    @l.push: '';
    own(@l.join("\n") ~ "\n", %ctx);
}

# How many letters apart two words are: a slip of the fingers is one or two.
sub distance(Str $a, Str $b --> Int) {
    my @prev = 0 .. $b.chars;
    for 1 .. $a.chars -> $i {
        @prev = next-row-of-letters(@prev, $i, $a.substr($i - 1, 1), $b);
    }
    @prev[*-1];
}

#| One more row of the table: how many letters apart each start of $b is
#| from the first $i letters of $a, the last of which is $letter.
my sub next-row-of-letters(@prev, Int $i, Str $letter, Str $b --> List) {
    my @row = $i;
    for 1 .. $b.chars -> $j {
        my $cost = $letter eq $b.substr($j - 1, 1) ?? 0 !! 1;
        @row.push: min(@prev[$j] + 1, @row[$j - 1] + 1, @prev[$j - 1] + $cost);
    }
    @row.List;
}

#| Help for what was asked: nothing (the first screen), 'more', 'machine',
#| a command, or a word that begins some commands.  Returns the text and
#| whether the request was understood.
sub help-for(@words, %ctx = %() --> List) is export {
    my $asked = @words.join(' ').trim.lc;
    return (help-index(%ctx), True) if $asked eq '';
    return (help-more(%ctx), True) if $asked eq 'more' | 'all';
    return (help-machine(%ctx), True) if $asked eq 'machine' | 'tools';
    return (help-learning(%ctx), True) if $asked eq 'learning' | 'learn';
    with topic($asked) { return (help-topic($_, %ctx), True) }
    # '321 help iz4 install --advisory': the action is part of the command it belongs to
    my @w = $asked.words;
    for (1 ..^ @w.elems).reverse -> $n {
        with topic(@w.head($n).join(' ')) { return (help-topic($_, %ctx), True) }
    }
    # 'iz4' is three commands: show the one when there is one, else name them
    my @under = topics().grep({ .name.starts-with("$asked ") });
    return (help-topic(@under[0], %ctx), True) if @under == 1;
    if @under {
        my @l = '', "321 $asked has more than one form:", '';
        @l.push: listing($_, 14, %ctx) for @under;
        @l.push: '';
        return (@l.join("\n") ~ "\n", True);
    }
    my @near = topics().grep({ .name.contains($asked) || $asked.contains(.name.words[0])
                               || distance($asked, .name) <= 2 }).head(3);
    my $hint = @near ?? " Did you mean: {@near.map({ '321 help ' ~ .name }).join(', ')}?" !! '';
    ("There is no 321 command '$asked'.$hint\n'321 help' lists the commands.\n", False);
}

# ------------------------------------------------------------ after a run

#| The next step for a finished run, from the receipt and what was typed.
#| It names a real next step for this outcome, in the person's own terms:
#| their agent alias, their request, the service and target the tool saw.
#| It never claims more than the receipt shows: a plan stays a plan, and
#| execution that is not enabled here is said to be not enabled here.
sub next-after-run(%r, Str :$invocation, Str :$prefix, Str :$workspace = '', Bool :$dp-bound = False,
                   Str :$dp-execute = '' --> Str) is export {
    given %r<status> // '' {
        when 'completed' | 'no_change' { return next-after-it-is-done(%r, $_, :$prefix, :$workspace, :$dp-execute) }
        when 'blocked' { return next-after-it-is-blocked(%r, :$invocation) }
        when 'failed'  { return next-after-it-failed(%r, :$invocation) }
        when 'denied'  { return next-after-it-is-denied(%r, :$invocation) }
        when 'stopped' { return next-text('ask again when ready', $invocation) }
    }
    next-text('read the receipt', '321 help receipt');
}

#| After a run that is done, or found nothing to change: review what it changed, see a deployment for
#| yourself, type the go a plan waits for, ask for an exact plan, or ask the next thing.
sub next-after-it-is-done(%r, Str $status, Str :$prefix, Str :$workspace, Str :$dp-execute --> Str) {
    my @files = @(%r<evidence><filesChanged> // []);
    if @files and $workspace ne '' {
        return next-text('review the changes, then commit them yourself; a run never commits',
            "git -C $workspace diff");
    }
    with next-for-a-deployment(%r, $status, :$prefix, :$dp-execute) { return $_ }
    my @calls = @(%r<evidence><toolCalls> // []);
    with @calls.first({ .<tool> eq 'dp' && .<op> eq 'status' && .<ok> }) -> %st {
        # both already named: the plan for that very service is one word away
        my ($svc, $tgt) = ((%st<params> // {})<service> // '', (%st<params> // {})<target> // '');
        return next-text("an exact plan for $svc on $tgt, when you want one", "$prefix plan $svc $tgt")
            if $svc ne '' and $tgt ne '';
        return next-text('name a service and a target to get an exact plan', "$prefix plan <service> <target>");
    }
    return next-text('ask the next thing the same way', "$prefix <request...>");
}

#| What a deployment asks next: to see it serving, that it is there already, or the go a plan waits for.
#| Nothing, where the run proposed none.
sub next-for-a-deployment(%r, Str $status, Str :$prefix, Str :$dp-execute --> Str) {
    my %p = (%r<evidence><proposal> // {}).Hash;
    my ($service, $target) = ((%p<service> // ''), (%p<target> // ''));
    my @allowed = $dp-execute.split(',').map(*.trim).grep(* ne '');
    my $action = %r<evidence><externalAction>;
    my $deployed = $action.defined && ($action<outcome> // '') ne 'failed';
    if $deployed and $service ne '' {
        return next-text('check it is serving as you expect', "$prefix status $service $target");
    }
    my $at = (%p<observed> // {})<deployedRevision> // '';
    my $want = (%p<revision> // {})<sha> // '';
    my $serves-it-already = $want ne '' && $at eq $want;
    if $status eq 'no_change' and $service ne '' and $serves-it-already {
        return next-text("$service is serving $target at that revision already; see it for yourself",
            "$prefix status $service $target");
    }
    if %p and %p<status> eq 'planned' and $service ne '' {
        return $target ∈ @allowed
            ?? next-text('if this plan is what you want deployed, type the go; typing it is your approval',
                         "$prefix go $service $target")
            !! next-text("nothing will deploy from here: $target is not in DP_EXECUTE on this machine",
                         "DP_EXECUTE=$target $prefix go $service $target");
    }
    Str;
}

#| After a run that is blocked: what is not enabled here, what it needs and a person may grant, or its question.
sub next-after-it-is-blocked(%r, Str :$invocation --> Str) {
    my @calls = @(%r<evidence><toolCalls> // []);
    my %p = (%r<evidence><proposal> // {}).Hash;
    my ($service, $target) = ((%p<service> // ''), (%p<target> // ''));
    my $not-performed = so @calls.grep({ (.<unavailable> // '') ne '' });
    if $not-performed {
        return $target ne ''
            ?? next-text("nothing was deployed: executing on $target is not enabled on this machine (DP_EXECUTE)",
                         "DP_EXECUTE=$target $invocation")
            !! next-text('nothing was performed: that step is not enabled on this machine', '321 help deploy');
    }
    # it said what it needs: a person may run it again with that
    my $n = (%r<evidence> // {})<needs> // {};
    my @g = @($n<capabilities> // []).grep({ (.<path> // '') eq 'ask' }).map(*.<name>);
    my @s = @($n<skills> // []).grep({ (.<path> // '') eq 'ask' }).map(*.<name>);
    my $said-what-it-needs = @g || @s;
    if $said-what-it-needs and $invocation.starts-with('321 ') {
        my $flags = (|@g.map({ "--grant $_" }), |@s.map({ "--skill $_" })).join(' ');
        my $needs = (|@g, |@s).join(', ');
        return next-text("run it again with what it needs, if you grant it: $needs",
            "321 $flags {$invocation.substr(4)}");
    }
    my $q = (%r<blockedOn> // '').Str;
    return next-text("answer it in a new request: $q", "$invocation <answer>") if $q ne '';
    return next-text('it needs something it may not take itself; the lines above say what', '321 help receipt');
}

sub next-after-it-failed(%r, Str :$invocation --> Str) {
    my @errs = @(%r<evidence><errors> // []);
    return next-text('bind the deployment engine, then ask again', "DP_BIN=/path/to/dp $invocation")
        if @errs.grep(*.contains('DP_BIN'));
    return next-text('fix what the ! lines name, then ask again', $invocation);
}

#| After a run that was denied: what each harness here lacks, from its own line, and where to look.
sub next-after-it-is-denied(%r, Str :$invocation --> Str) {
    my @why = @((%r<denied> // {})<details> // []);
    # what each harness lacks, from its own line: never from the list of what is required
    my @lack = @why.map({ what-it-cannot-enforce($_) }).unique;
    if @lack and @lack.all eq 'spend_limit' {
        return next-text('a spend limit is set and no harness here can hold it: run it where one can '
            ~ '(321 doctor says which enforce spend_limit), or set no limit for this run in a trust file of its own',
            '321 doctor');
    }
    if @lack and @lack.all eq 'network_deny' and $invocation.starts-with('321 ') {
        return next-text(
            'grant the run its own network; shell.run never implies it (321 trust network open makes it standing)',
            $invocation.subst(/ ^ '321 ' /, '321 --network open '));
    }
    my $lacks = "no harness here can enforce {@lack.join(', ')}: see what each enforces against what the package needs";
    return next-text($lacks, '321 doctor') if @lack;
    return next-text('see what this machine enforces against what the package needs', '321 doctor');
}

#| What one harness's line of a denial says it cannot enforce, word by
#| word; nothing when the line does not say so.
my sub what-it-cannot-enforce($line) {
    return Empty unless $line ~~ / ^ \s* (\S+?) ':' \s+ 'cannot enforce' \s+ (<-[(]>+) /;
    $1.Str.split(/',' \s*/).map(*.trim).grep(*.chars).Slip;
}
