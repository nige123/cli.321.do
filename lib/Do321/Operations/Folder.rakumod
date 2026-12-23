# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::Folder;

use Do321::JSON;
use Do321::Protocol;
use Do321::Clock;
use Do321::Operations::Address;

#| The folders an operation is kept in, and what is read from and
#| published to them:
#|
#|   NAME/operation.json                 the operation, written once
#|   NAME/steps/N/step.json              a step, written once
#|   NAME/steps/N/reports/000042.json    a report, written once
#|   NAME/digests/000003.json            a digest a sweep made
#|
#| Nothing is rewritten.  A document is published by hard-linking a
#| complete file to its number, which fails if the number is taken, so
#| two writers at once never share a number and a document is never seen
#| half written.  A crash leaves only a temporary file, which no reader
#| takes for a document.

constant SCHEMA-STEP           is export = 'step.v1';
constant SCHEMA-MISSION-REPORT is export = 'report.v1';

#| Words someone else wrote, made safe to keep and show: no terminal
#| escapes, no control characters but newlines and tabs.
sub clean(Str $s --> Str) is export {
    $s.subst(/ \e '[' <[0..9;?]>* <[A..Za..z]> /, '', :g)
      .subst(/ <[\x00..\x08 \x0B..\x1F \x7F]> /, '', :g);
}

#| The document a file holds, or Nil where there is no file or it does
#| not read as one.
sub document-at(IO::Path $file) is export {
    return Nil unless $file.e;
    my $document = try parse-json($file.slurp);
    $document ~~ Associative ?? $document !! Nil;
}

#| Publish a whole file at a path that must not exist yet.  True when it
#| was published, False when the path was already taken.
sub publish-once(IO::Path $final, Str $text --> Bool) is export {
    $final.parent.mkdir unless $final.parent.d;
    my $tmp = $final.parent.add('.tmp-' ~ new-ulid());
    my $h = $tmp.open(:w);
    $h.print($text);
    $h.close;
    my $ok = so try { $tmp.link($final.Str); True };
    $tmp.unlink;
    $ok;
}

#| Where one step of an operation is kept, with its reports.
class StepFolder is export {
    has IO::Path $.dir;
    has Str $.operation;    # the name of the operation it is a step of
    has Int $.n;

    method address(--> Str) { step-address($!operation, $!n) }

    #| The step as it was written, or Nil where there is no such step.
    method document() { document-at($!dir.add('step.json')) }

    method reports-dir(--> IO::Path) { $!dir.add('reports') }
    method report-file(Int $m --> IO::Path) { self.reports-dir.add(sprintf('%06d.json', $m)) }

    #| Every report on the step, oldest first.
    method reports(--> List) {
        return () unless self.reports-dir.d;
        self!report-files.sort.map({ document-at($_) // Empty }).List;
    }

    #| The report of this number, or Nil where there is none.
    method report(Int $m) { document-at(self.report-file($m)) }

    #| Publish a shaped report here.  It takes the next number, and is
    #| never written again.
    method publish-report(%shaped, :$operation-id --> Hash) {
        my $m = self!number-after-the-last-report;
        loop {
            my %report =
                schema    => SCHEMA-MISSION-REPORT,
                id        => new-ulid(),
                address   => report-address($!operation, $!n, $m),
                operation => $operation-id,
                step      => $!n,
                seq       => $m,
                recorded  => now-to-the-second(),
                |%shaped;
            return %report if publish-once(self.report-file($m), encode-json-pretty(%report) ~ "\n");
            $m++;
        }
    }

    method !report-files() { self.reports-dir.dir(test => /^ \d ** 6 '.json' $/) }

    method !number-after-the-last-report(--> Int) {
        return 1 unless self.reports-dir.d;
        (self!report-files.map(*.basename.substr(0, 6).Int).max max 0) + 1;
    }
}

#| Where one operation is kept, with its steps and its digests.
class OperationFolder is export {
    has IO::Path $.dir;
    has Str $.name;

    method address(--> Str) { operation-address($!name) }

    #| The operation as it was written, or Nil where the folder holds none.
    method document() { document-at($!dir.add('operation.json')) }

    method steps-dir(--> IO::Path) { $!dir.add('steps') }

    #| Where step N is kept, whether or not there is one yet.
    method step(Int $n --> StepFolder) { StepFolder.new(dir => self.steps-dir.add(~$n), operation => $!name, :$n) }

    #| Every step of the operation as it was written, in order.
    method steps(--> List) {
        return () unless self.steps-dir.d;
        self.steps-dir.dir.grep({ .d and .basename ~~ /^ \d+ $/ }).sort(*.basename.Int)
            .map({ document-at(.add('step.json')) // Empty }).List;
    }

    method digests-dir(--> IO::Path) { $!dir.add('digests') }

    #| The digest of this number a sweep made, or Nil where there is none.
    method digest(Int $k) { document-at(self.digests-dir.add(sprintf('%06d.json', $k))) }

    #| Add the next step, numbered after the last.  Two writers at once
    #| get two numbers.  A step may say who runs it (`run`: agent,
    #| request, grants) and when (`schedule`, Do321::Operations::Schedule);
    #| both are written with it, once.
    method add-step(Str $objective, :$operation-id, :@after, :%run, :%schedule --> Hash) {
        my $n = (self.steps.map(*<n>).max max 0) + 1;
        loop {
            my %step =
                schema    => SCHEMA-STEP,
                id        => new-ulid(),
                operation => $operation-id,
                n         => $n,
                address   => step-address($!name, $n),
                objective => clean($objective.trim),
                created   => now-to-the-second(),
                |(@after ?? (after => [@after.map(*.Int)]) !! ()),
                |(%run ?? (run => %run) !! ()),
                |(%schedule ?? (schedule => %schedule) !! ());
            return %step if publish-once(self.step($n).dir.add('step.json'), encode-json-pretty(%step) ~ "\n");
            $n++;
        }
    }
}
