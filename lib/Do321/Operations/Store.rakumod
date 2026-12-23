# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::Store;

use Do321::JSON;
use Do321::Protocol;
use Do321::Run::Dir;
use Do321::Clock;
use Do321::Words;
use Do321::Operations::Earlier;
use Do321::Operations::Address;
use Do321::Operations::Folder;

#| What one place keeps of its operations, under .321/operations beside
#| its lessons: a folder for each operation, the actions compiled for a
#| step and not yet ended, and which operation and step are in use.
#|
#| Files are the one source of truth: there is no index to fall out of
#| step, and every read is a scan, measured in t/81 and bench/.

constant SCHEMA-OPERATION is export = 'operation.v1';
constant OPERATION-KINDS  is export = <work personal>;

class OperationStore is export {
    has Str $.place;

    #| No repository: there is nowhere to keep an operation.
    method is-nowhere(--> Bool) { $!place eq '' }

    #| Where the place keeps its operations.  A store an earlier 321 kept
    #| as tracks is carried over the first time anything looks here.
    method dir(--> IO::Path) {
        carry-earlier-store-over($!place);
        $!place.IO.add('.321').add('operations');
    }

    #| Where the operation of this name is kept, whether or not there is
    #| one yet.
    method folder-of(Str $name --> OperationFolder) { OperationFolder.new(dir => self.dir.add($name), :$name) }

    #| Every operation here, as it was written.
    method all(--> List) {
        return () if self.is-nowhere;
        my $dir = self.dir;
        return () unless $dir.d;
        $dir.dir.grep(*.d).sort.map({ document-at(.add('operation.json')) // Empty }).List;
    }

    #| The operation of this name, or Nil where there is none.
    method operation(Str $name) {
        return Nil if self.is-nowhere;
        return Nil unless valid-operation-name($name);
        self.folder-of($name).document;
    }

    #| Start an operation.  Fails with the reason when the name is not a
    #| label or is already an operation's: a name is for life and is
    #| never given again.
    method start(Str $name, Str :$kind = 'work', Str :$agent = '', Str :$title = '', :@refs) {
        return fail(phrase('operations.an-operation-lives-in-a-repository')) if self.is-nowhere;
        return fail(phrase('operations.not-an-operation-name', :$name)) unless valid-operation-name($name);
        return fail(phrase('operations.not-an-operation-kind', kinds => OPERATION-KINDS.join(' or '), :$kind))
            unless $kind eq any(OPERATION-KINDS);
        return fail(phrase('operations.a-personal-operation-names-its-agent')) if $kind eq 'personal' and $agent eq '';
        my %operation =
            schema  => SCHEMA-OPERATION,
            id      => new-ulid(),
            name    => $name,
            address => operation-address($name),
            kind    => $kind,
            title   => clean($title),
            created => now-to-the-second(),
            |($agent ne '' ?? (agent => $agent) !! ()),
            |(@refs ?? (correlation => [@refs]) !! ());
        my $published = publish-once(self.dir.add($name).add('operation.json'), encode-json-pretty(%operation) ~ "\n");
        return fail(phrase('operations.already-an-operation-here', :$name, address => operation-address($name)))
            unless $published;
        %operation;
    }

    #| Add the next step to an operation, numbered after the last.
    method add-step(Str $name, Str $objective, :$after, :%run, :%schedule) {
        my @after = ($after // ()).flat;
        my %operation = self.operation($name) // return fail(phrase('operations.no-operation-called', :$name));
        return fail(phrase('operations.a-step-says-what-it-is-for')) if $objective.trim eq '';
        self.folder-of($name).add-step($objective, operation-id => %operation<id>, :@after, :%run, :%schedule);
    }

    #| Every report in the place, oldest first within each step.
    method all-reports(--> List) {
        self.all.map(-> %operation {
            my $folder = self.folder-of(%operation<name>);
            $folder.steps.map(-> %step { |$folder.step(%step<n>).reports })
        }).flat.List;
    }

    # An action compiled for a step and not yet ended, by its package id:
    # what lets the run's end find its step, and what NOW shows as in flight.

    method !pending-dir(--> IO::Path) { self.dir.add('.pending') }

    method add-pending(%action) {
        self!pending-dir.mkdir;
        write-atomic(self!pending-dir.add("{%action<packageId>}.json"), encode-json(%action) ~ "\n");
    }

    method pending(--> List) {
        return () if self.is-nowhere;
        return () unless self!pending-dir.d;
        self!pending-dir.dir(test => / '.json' $ /).sort.map({ document-at($_) // Empty }).List;
    }

    #| The pending action of this package, taken away: its run has ended.
    method take-pending(Str $package-id) {
        return Nil unless $package-id ~~ /^ <[0..9A..Z]> ** 26 $/;
        my $file = self!pending-dir.add("$package-id.json");
        my %action = document-at($file) // return Nil;
        $file.unlink;
        %action;
    }

    #| The operation and step this place is working in, as
    #| `321 operations use` set it.
    method in-use(--> Hash) {
        return %() if self.is-nowhere;
        document-at(self.dir.add('.current')) // %();
    }

    method work-in(Str $name, Int $step = 0) {
        self.dir.mkdir;
        my %in-use = operation => $name, |($step ?? (step => $step) !! ());
        write-atomic(self.dir.add('.current'), encode-json(%in-use) ~ "\n");
    }
}

sub operations-kept-in(Str $place --> OperationStore) is export { OperationStore.new(:$place) }

# The same, asked by the place: what callers have always said.

sub operations-dir(Str $place --> IO::Path) is export { operations-kept-in($place).dir }

sub operations(Str $place --> List) is export { operations-kept-in($place).all }
sub operation(Str $place, Str $name) is export { operations-kept-in($place).operation($name) }
sub new-operation(Str $place, Str $name, Str :$kind = 'work', Str :$agent = '', Str :$title = '', :@refs) is export {
    operations-kept-in($place).start($name, :$kind, :$agent, :$title, :@refs);
}

sub steps(Str $place, Str $name --> List) is export { operations-kept-in($place).folder-of($name).steps }
sub step(Str $place, Str $name, Int $n) is export { operations-kept-in($place).folder-of($name).step($n).document }
sub new-step(Str $place, Str $name, Str $objective, :$after, :%run, :%schedule) is export {
    operations-kept-in($place).add-step($name, $objective, :$after, :%run, :%schedule);
}

sub reports(Str $place, Str $name, Int $n --> List) is export {
    operations-kept-in($place).folder-of($name).step($n).reports;
}
sub all-reports(Str $place --> List) is export { operations-kept-in($place).all-reports }

sub add-pending(Str $place, %action) is export { operations-kept-in($place).add-pending(%action) }
sub pending(Str $place --> List) is export { operations-kept-in($place).pending }
sub take-pending(Str $place, Str $package-id) is export { operations-kept-in($place).take-pending($package-id) }

sub current(Str $place --> Hash) is export { operations-kept-in($place).in-use }
sub set-current(Str $place, Str $name, Int $step = 0) is export { operations-kept-in($place).work-in($name, $step) }
