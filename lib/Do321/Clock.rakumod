# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Clock;

#| The time, as 321 writes it down in the records people read: lessons,
#| operations, issuers, the registry.  Those are stamped to the second,
#| in UTC, because a person reads them and no two are compared closer
#| than that.
#|
#| The wire's own stamp, with its fraction of a second, is `now-stamp`
#| in Do321::Protocol: events are ordered by it, so it keeps the fraction.

#| Now, in UTC, to the second: 2026-12-19T18:56:07Z.
sub now-to-the-second(--> Str) is export { DateTime.now.utc.Str.subst(/\.\d+/, '') }
