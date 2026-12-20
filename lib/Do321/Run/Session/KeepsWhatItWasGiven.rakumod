# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::KeepsWhatItWasGiven;

#| What 321 itself put before the harness in an attempt.  Each delivery is
#| hashed, counted and logged as it is made, and at the attempt's end the
#| receipt gets one salted digest of them all, with the gaps 321 knows of
#| named.  The material is kept only where the person asked for it.
#|
#| A part of Session (Do321::Run): it reads the session's options, clock
#| and adapter.  Deliveries come from more than one thread, so the list of
#| them, the gaps and the attempt's number are touched only under this
#| part's own lock.

use Data::Native;
use Do321::JSON;
use Do321::Harness::Adapter;

role KeepsWhatItWasGiven is export {
    # Harness-input provenance: what 321 itself put before the harness in
    # an attempt, as sha256 per delivery in order (the material is never
    # kept), logged to input-N.log beside the run's history, and a digest
    # salted per run so the receipt names what was delivered without
    # letting anyone test a guess at it.  The harness's own system prompt,
    # tools and workspace files are outside this by definition; what 321
    # knows reached the harness by another way is named in `incomplete`.
    has @!inputs;
    has @!input-gaps;
    has Lock $!input-lock = Lock.new;
    has Blob $!input-salt;
    has Int $!input-n = 0;

    #| The salt this run's input digests are made with: 32 random bytes,
    #| kept beside the run's history (private) so the digest can be made
    #| again from input-N.log, here and nowhere else.
    method !salt(--> Blob) {
        return $!input-salt if $!input-salt.defined;
        my $dir = self.opts.history-dir;
        my $f = $dir ne '' ?? $dir.IO.add('input.salt') !! IO::Path;
        if $f.defined && $f.e {
            my $hex = $f.slurp.trim;
            return $!input-salt = Blob.new($hex.comb(2).map(*.parse-base(16))) if $hex ~~ / ^ <xdigit> ** 64 $ /;
        }
        $!input-salt = Blob.new((^256).roll(32));
        with $f { try { .spurt($!input-salt.list.map(*.fmt('%02x')).join ~ "\n"); .chmod(0o600) } }
        $!input-salt;
    }
    method input-begin(Int $n) {
        $!input-lock.protect({ @!inputs = (); @!input-gaps = (); $!input-n = $n });
    }
    #| One delivery: hashed, counted and logged.  The material itself is
    #| kept only where the person asked for it (DO_321_KEEP_INPUT=1), beside
    #| the run under its own hash, readable by them alone.
    method deliver(Str $kind, $material) {
        my Blob $b = $material ~~ Blob ?? $material !! ($material // '').Str.encode;
        my $sha = sha256-hex($b);
        my $dir = self.opts.history-dir;
        my $kept = False;
        if ($dir ne '') && (%*ENV<DO_321_KEEP_INPUT> // '') eq '1' {
            $kept = so try self!keep-the-material($dir, $sha, $b);
        }
        self.deliver-hash($kind, $sha, $b.elems, :$kept);
    }

    #| The material itself, beside the run under its own hash and readable
    #| by the person alone.  True once it is there; it throws where it cannot be.
    method !keep-the-material(Str $dir, Str $sha, Blob $b) {
        my $d = $dir.IO.add('input');
        $d.mkdir unless $d.d;
        $d.chmod(0o700);
        my $f = $d.add($sha);
        return True if $f.e;
        my $tmp = $d.add(".tmp-$sha");
        $tmp.spurt($b);
        $tmp.chmod(0o600);
        $tmp.rename($f);
        True;
    }

    method deliver-hash(Str $kind, Str $sha, Int $bytes, Bool :$kept = False) {
        $!input-lock.protect({
            @!inputs.push($sha);
            my $dir = self.opts.history-dir;
            if $dir ne '' {
                my $ok = try {
                    my $fh = $dir.IO.add("input-{$!input-n}.log").open(:a);
                    $fh.say(encode-json(%(
                        seq    => @!inputs.elems,
                        :$kind,
                        sha256 => $sha,
                        :$bytes,
                        at     => self.now.(),
                        |($kept ?? (kept => "input/$sha") !! ())
                    )));
                    $fh.close;
                    True;
                };
                @!input-gaps.push('input_log_unwritten') unless $ok || 'input_log_unwritten' ∈ @!input-gaps;
            }
        });
    }
    #| What the receipt says of this attempt's input.
    method input-end(Spec $spec --> Hash) {
        my @gaps = @!input-gaps;
        # Claude Code loading the person's own settings runs their hooks too,
        # and those put words before the model that 321 never sees
        @gaps.push('hook_bypasses_321')
            if self.adapter.defined && self.adapter.name eq 'claude_code' && !$spec.no-state;
        my $joined = Blob.new(|self!salt.list, |@!inputs.map({ |.comb(2).map(*.parse-base(16)) }));
        %(
            digest     => 'sha256:' ~ sha256-hex($joined),
            deliveries => @!inputs.elems,
            complete   => !@gaps,
            |(@gaps ?? (incomplete => [ |@gaps.unique ]) !! ())
        );
    }

    #| A hook's line that could not be read: the gap is named once.  The
    #| part that hears the hooks calls this, since the gaps are kept here.
    method !note-a-hook-went-unrecorded() {
        $!input-lock.protect({ @!input-gaps.push('hook_unrecorded') unless 'hook_unrecorded' ∈ @!input-gaps });
    }
}
