#!/bin/sh
# Prints the programs that must be measured on a system, workload and name: measure/programs.sh [SYSTEM]
# SYSTEM is Linux or Darwin, that of this machine if it is left out. Those of measure/programs.txt are for Linux;
# the Mac has no GCC, so there the ones built with it are left out.
case ${1:-$(uname -s)} in
Linux) cat measure/programs.txt ;;
Darwin) grep -v '^[^ ]* [a-z]*_gcc-' measure/programs.txt ;;
*) echo "no such system: $1" >&2; exit 1 ;;
esac
