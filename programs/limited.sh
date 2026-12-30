#!/bin/sh
# Runs a program for at most LIMIT seconds (300 by default); then a signal ends it with
# status 142. A map with an error in it can search for ever.
exec perl -e 'alarm shift; exec @ARGV or exit 127' "${LIMIT:-300}" "$@"
