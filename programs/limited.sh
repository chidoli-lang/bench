#!/bin/sh
# Runs a program for at most LIMIT seconds (300 by default) and gives its status, or 128
# and the number of the signal that ended it. After that time it is killed, and the
# status is 124: a map with an error in it can search for ever.
# shellcheck disable=SC2016 # Perl expands them.
exec perl -e '
    my $seconds = shift;
    my $child = fork;
    exit 126 if !defined $child;
    if (!$child) { { exec { $ARGV[0] } @ARGV } exit 127 }
    $SIG{ALRM} = sub { kill 9, $child; waitpid $child, 0; print STDERR "no end after $seconds seconds\n"; exit 124 };
    alarm $seconds;
    waitpid $child, 0;
    exit($? & 127 ? 128 + ($? & 127) : $? >> 8);' "${LIMIT:-300}" "$@"
