#!/bin/sh
# The checksums of the workloads after each change of rule 5 (measure/change.sh), from the
# reference programs: compares them with workloads/after_change.txt, or with -w writes that file.
cd "$(dirname "$0")/.." || exit 1
O=out/reference/after_change
mkdir -p $O || exit 1
one() { # workload, source, how often the number stands in it, step, more arguments
    w=$1 s=$2 many=$3 step=$4
    shift 4
    measure/change.sh "$w" "reference/$s.c" "$step" "$many" >"$O/$w.$step.c" &&
        "${CC:-cc}" -std=c17 -O2 -ffp-contract=off -Ireference "$@" "$O/$w.$step.c" shared/bias.c -o "$O/$w.$step" &&
        c=$("$O/$w.$step") && echo "$w $step $c" >"$O/$w.$step.txt"
}
for step in 1 2 3 4 5 6 7 8 9 10 11; do
    pids=""
    one spawn spawn 1 $step & pids="$pids $!"
    one particles_columns particles_columns 2 $step & pids="$pids $!"
    one particles_lanes particles_lanes 2 $step & pids="$pids $!"
    one maps maps 1 $step & pids="$pids $!"
    one sprites sprites 1 $step shared/sprites_draw.c & pids="$pids $!"
    one orders_64 orders 1 $step -DCAPACITY=64 -DORDERS_QUICK shared/orders_messages.c & pids="$pids $!"
    one orders_4096 orders 1 $step -DCAPACITY=4096 -DORDERS_QUICK shared/orders_messages.c & pids="$pids $!"
    for p in $pids; do wait "$p" || { echo "a program was not built or failed" >&2; exit 1; }; done
done
LC_ALL=C sort -k 1,1 -k 2,2n $O/*.txt >out/reference/after_change.list || exit 1
[ "$(cut -d ' ' -f 1,2 out/reference/after_change.list | sort -u | wc -l | tr -d ' ')" = 77 ] || { echo "not eleven changes of seven workloads" >&2; exit 1; }
if [ "$1" = -w ]; then cp out/reference/after_change.list workloads/after_change.txt || exit 1; fi
diff workloads/after_change.txt out/reference/after_change.list && echo "all as expected"
