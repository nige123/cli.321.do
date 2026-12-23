# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::Resolve;

use Do321::Words;
use Do321::Operations::Address;
use Do321::Operations::Store;

#| What an address names in one place.

#| Why an address names nothing here.
my sub names-nothing(Str $why --> Hash) { %( error => $why ) }

#| An address someone gave, being resolved: taken apart once, then asked
#| what it names.
my class AddressBeingResolved {
    has OperationStore $.kept;
    has %.in-use;       # the operation, and the step, in use here
    has Str $.path;     # the address without its part
    has Str $.part;     # what follows the #, or ''
    has @.words;        # the words of the path, without the local/operation/ in front

    method of(Str $address, OperationStore :$kept, :%in-use --> AddressBeingResolved) {
        my ($path, $part) = $address.trim.split('#', 2);
        my @words = $path.split('/');
        @words = @words[2..*] if @words >= 3 and @words[0] eq 'local' and @words[1] eq 'operation';
        self.new(:$kept, :%in-use, :$path, part => $part // '', :@words);
    }

    #| What it names, or why it names nothing.
    method what-it-names(--> Hash) {
        return names-nothing(phrase('operations.not-a-part-of-a-report', part => $!part, parts => PARTS.join(', ')))
            if self!asks-for-a-part-nothing-has;
        return names-nothing(phrase('operations.no-address-given')) if $!path eq '';
        return self!the-report-with-its-id if self!is-the-id-of-a-report;
        return names-nothing(phrase('operations.not-an-address-here', path => $!path)) if self!names-another-place;
        return self!the-digest if self!names-a-digest;
        return names-nothing(phrase('operations.a-part-of-a-digest-not-of-a-report',
            part => $!part, parts => PARTS.join(', ')))
            if self!asks-a-report-for-a-part-of-a-digest;
        my %where = self!is-under-what-is-in-use ?? self!under-what-is-in-use !! self!named-in-full;
        return %where if %where<error>;
        self!what-is-at(%where<name>, %where<n>, %where<m>);
    }

    method !asks-for-a-part-nothing-has(--> Bool) {
        return False if $!part eq '';
        so $!part eq none(|PARTS, |DIGEST-PARTS);
    }

    #| A report can be named by its id alone, wherever in the place it is.
    method !is-the-id-of-a-report(--> Bool) { so $!path ~~ /^ <[0..9 A..H J K M N P..T V..Z]> ** 26 $/ }

    #| PLACE/operation/...: an address in some other place than this one.
    method !names-another-place(--> Bool) {
        return False if @!words < 3;
        return False if @!words[0] eq 'local';
        return False unless @!words[1] eq 'operation';
        so @!words[0] ~~ /^ <[a..z]>+ $/;
    }

    #| NAME/digest/N, or digest/N under the operation in use.
    method !names-a-digest(--> Bool) {
        return False if @!words < 2;
        @!words[*-2] eq 'digest';
    }

    #| #covers and the like are parts of a digest: a report has none.
    method !asks-a-report-for-a-part-of-a-digest(--> Bool) {
        return False if $!part eq '';
        return False if @!words < 3;
        so $!part eq none(PARTS);
    }

    #| N or N/M: it begins with a number, so it is under what is in use.
    method !is-under-what-is-in-use(--> Bool) { so @!words[0] ~~ /^ \d+ $/ }

    method !the-report-with-its-id(--> Hash) {
        my %report = $!kept.all-reports.first({ .<id> eq $!path })
            // return names-nothing(phrase('operations.no-report-has-the-id', id => $!path));
        self!names('report', %report<address>, :%report);
    }

    method !the-digest(--> Hash) {
        return names-nothing(phrase('operations.not-a-digest-number', word => @!words[*-1]))
            unless @!words[*-1] ~~ /^ \d+ $/;
        my $name = self!operation-of-the-digest
            // return names-nothing(phrase('operations.how-a-digest-is-named', path => $!path));
        my %operation = $!kept.operation($name)
            // return names-nothing(phrase('operations.no-operation-called', :$name));
        my $k = @!words[*-1].Int;
        my $address = "local/operation/$name/digest/$k";
        my %digest = $!kept.folder-of($name).digest($k)
            // return names-nothing(phrase('operations.no-digest-at', :$address));
        return names-nothing(phrase('operations.not-a-part-of-a-digest',
            part => $!part, parts => DIGEST-PARTS.join(', ')))
            if self!asks-a-digest-for-a-part-it-lacks;
        self!names('digest', $address, :%operation, :%digest);
    }

    #| NAME/digest/N says its operation; digest/N is under the one in
    #| use.  Nil where it says none and none is in use.
    method !operation-of-the-digest() {
        return @!words[0] if @!words == 3;
        return Nil if @!words > 3;
        %!in-use<operation> || Nil;
    }

    method !asks-a-digest-for-a-part-it-lacks(--> Bool) {
        return False if $!part eq '';
        so $!part eq none(DIGEST-PARTS);
    }

    #| N or N/M: a step or a report under the operation, or the step, in use.
    method !under-what-is-in-use(--> Hash) {
        my $name = %!in-use<operation>
            // return names-nothing(phrase('operations.relative-and-no-operation-in-use', path => $!path));
        return names-nothing(phrase('operations.too-many-parts-for-a-relative-address', path => $!path)) if @!words > 2;
        return %( :$name, n => @!words[0].Int, m => @!words[1].Int ) if @!words == 2;
        return %( :$name, n => %!in-use<step>.Int, m => @!words[0].Int ) if %!in-use<step>;
        %( :$name, n => @!words[0].Int );
    }

    #| NAME, NAME/STEP or NAME/STEP/REPORT.
    method !named-in-full(--> Hash) {
        return names-nothing(phrase('operations.too-many-parts-for-a-report', path => $!path)) if @!words > 3;
        return names-nothing(phrase('operations.not-a-step-number', word => @!words[1]))
            if @!words >= 2 and @!words[1] !~~ /^ \d+ $/;
        return names-nothing(phrase('operations.not-a-report-number', word => @!words[2]))
            if @!words == 3 and @!words[2] !~~ /^ \d+ $/;
        %(
            name => @!words[0],
            |(@!words >= 2 ?? (n => @!words[1].Int) !! ()),
            |(@!words == 3 ?? (m => @!words[2].Int) !! ()),
        );
    }

    #| The operation, the step or the report that a name and its numbers lead to.
    method !what-is-at($name, $n, $m --> Hash) {
        my %operation = $!kept.operation($name)
            // return names-nothing(phrase('operations.no-operation-called', :$name));
        return self!names('operation', operation-address($name), :%operation) without $n;
        my $step = $!kept.folder-of($name).step($n);
        my %step = $step.document // return names-nothing(phrase('operations.no-step-at', address => $step.address));
        return self!names('step', $step.address, :%operation, :%step) without $m;
        my $address = report-address($name, $n, $m);
        my %report = $step.report($m) // return names-nothing(phrase('operations.no-report-at', :$address));
        self!names('report', $address, :%operation, :%step, :%report);
    }

    #| What it names: the kind of thing, its whole address, the part of
    #| it asked for, and each document on the way to it.
    method !names(Str $kind, Str $address, *%documents --> Hash) {
        %( :$kind, :$address, part => $!part, |%documents );
    }
}

#| What an address names, or why it names nothing.  Never a guess: a form
#| that could mean two things here is refused with both.
#|
#|   local/operation/NAME[/N[/M]][#part]   the whole address
#|   NAME[/N[/M]][#part]               an operation named here
#|   N, N/M [#part]                    under the current operation or step
#|   a report's id                      that report, wherever it is
#|   [local/operation/]NAME/digest/N[#part] a digest Sweep made of the operation
sub resolve(Str $place, Str $address, Hash :$current = current($place) --> Hash) is export {
    return names-nothing(phrase('operations.an-operation-lives-in-a-repository')) if $place eq '';
    AddressBeingResolved.of($address, kept => operations-kept-in($place), in-use => $current).what-it-names;
}
