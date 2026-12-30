#!/bin/sh
# Tests how a program computes with floating-point numbers, by rule 9 of METHOD.md: with the
# inputs of workloads/floats.txt, each of which has another result if operations are joined or
# rearranged, computed in a wider type or rounded otherwise, or if very small numbers become 0.
#   programs/floats.sh WORKLOAD    particles_columns, particles_lanes or spawn
# In a copy of all programs in out/floats the first state takes these inputs in place of the
# numbers that it computes. All else is the measured program: the function that does a frame,
# the options and the number of particles. Then one frame is done and compared.
# After it errors are put into the C program on purpose, and the test must find each of them.
# PROGRAMS and the compilers are as for programs/build.sh.
cd "$(dirname "$0")/.." || exit 1
W=$1 D=out/floats/$1
if [ $# = 3 ]; then # one program of one copy, for this script
    cd "$D/$2" || exit 1
    export FLOATS_WORKLOAD="$W" FLOATS_RUN=0
    # Each run moves the inputs on by 3. After as many runs as there are inputs, each of the three
    # particles that are left over behind the vectors had each of them.
    runs=$(grep -c '^particle ' workloads/floats.txt)
    [ "$runs" -gt 10 ] || { echo "floats: inputs are missing"; exit 1; }
    while [ $FLOATS_RUN -lt "$runs" ]; do
        got=$(LIMIT=60 programs/limited.sh "out/programs/$W/$3.check" 2>&1)
        status=$?
        case "$status/$got" in "0/same: "*) ;; *) echo "floats: $3: status $status: $(printf %s "$got" | head -3 | tr '\n' ' ' | sed 's/ $//')"; exit 1 ;; esac
        FLOATS_RUN=$((FLOATS_RUN + 1))
    done
    exit
fi
case $W in particles_columns | particles_lanes | spawn) ;; *) echo "no floating-point numbers in $W" >&2; exit 2 ;; esac
rm -rf "${D:?}" && mkdir -p "$D" || exit 1
copy() { # name
    mkdir "$D/$1" && cp -R reference shared workloads programs "$D/$1/" && cp programs/common/run_floats.c "$D/$1/programs/common/run_check.c" || exit 1
    perl -0777 -i -e '
        my $w = shift;
        while (<>) {
            my ($language) = $ARGV =~ /\.(\w+)$/;
            # The new function stands beside bench_bias.
            if ($ARGV =~ m{/run/run\.odin$}) { s/^(\tbench_bias :: .*\n)/$1\tbench_input :: proc(field: i64, i: i64) -> f32 ---\n/m or die "$ARGV: no bench_bias\n"; print; next }
            if ($ARGV =~ m{/run\.rs$}) { s/^( *pub safe fn bench_bias.*\n)/$1    pub safe fn bench_input(field: i64, i: i64) -> f32;\n/m or die "$ARGV: no bench_bias\n"; print; next }
            if ($ARGV =~ m{/run\.zig$}) { s/^(pub extern fn bench_bias.*\n)/$1pub extern fn bench_input(field: i64, i: i64) f32;\n/m or die "$ARGV: no bench_bias\n"; print; next }
            if ($ARGV =~ m{/run\.h$}) { s/^(void bench_start.*\n)/$1float bench_input(int64_t field, int64_t i);\n/m or die "$ARGV: no bench_start\n"; print; next }
            if ($language eq "chi") { s/^(extern "bench_bias".*\n)/$1\nextern "bench_input" fn bench_input(field: i64, i: i64) -> f32\n/m or die "$ARGV: no bench_bias\n" }
            my %number = (x => 0, y => 1, vx => 2, vy => 3);
            my $f = $w eq "particles_columns" ? "px|py|vx|vy" : "x|y|vx|vy";
            my $count = 0;
            my $input = sub { (my $name = shift) =~ s/^p//; $count++; ($language eq "zig" || $language eq "odin" ? "run." : "") . "bench_input($number{$name}, " . shift() . ")" };
            # Only the function that makes the first state is changed.
            s{^((?:static |fn |first_state)[^\n]*first_?[sS]tate[^\n]*\n|first_state ::[^\n]*\n)(.*?)^\}}{
                my ($head, $body) = ($1, $2);
                my $i = $language eq "odin" && $w ne "spawn" ? "i64(i)" : "i";
                $i = "i" if $w eq "particles_columns";
                if ($w eq "spawn") {
                    $body =~ s/^[^\n]*\bf :?= [^\n]*0\.04[^\n]*\n//m or die "$ARGV: no f\n";
                    $body =~ s/^(\s*\.?)($f)(: | = )[^\n]*,$/$1 . $2 . $3 . $input->($2, $i) . ","/gme;
                } elsif ($language eq "rs") {
                    $body =~ s/^(\s*ps\.)($f)\.push\([^\n]*\);$/"$1$2.push(" . $input->($2, "ps.$2.len() as i64") . ");"/gme;
                } elsif ($language eq "zig" && $w eq "particles_lanes") {
                    $body =~ s/\|_\|/|n|/ or die "$ARGV: no loop\n";
                    $body =~ s/^    var rng[^\n]*\n/    _ = bias;\n/m or die "$ARGV: no rng\n";
                    $body =~ s/^(\s*const )($f) = [^\n]*;$/"$1$2 = " . $input->($2, "\@intCast(n)") . ";"/gme;
                } elsif ($language eq "zig" || ($language eq "odin" || $language eq "chi") && $w eq "particles_columns") {
                    $body = "    _ = bias;\n$body" if $language eq "zig";
                    $body =~ s/^(\s*\.?)($f)(\s*=|:) [^\n]*,$/"$1$2$3 " . $input->($2, $i) . ","/gme;
                } elsif ($language eq "chi") {
                    $body =~ s/^(\s*let )($f) = [^\n]*$/"$1$2 = " . $input->($2, $i)/gme;
                } else {
                    my $n = $language eq "cpp" ? "static_cast<std::int64_t>(" . ($w eq "particles_columns" ? "k" : "i") . ")" : $i;
                    $body =~ s/^(\s*ps(?:\[i\])?\.)($f)(\[\w\])? = [^\n;]*(;?)$/$1 . $2 . ($3 \/\/ "") . " = " . $input->($2, $n) . $4/gme;
                }
                $head . $body . chr(125); # the closing brace
            }mse or die "$ARGV: no first state\n";
            $count == 4 or die "$ARGV: $count inputs in place of 4\n";
            print;
        }' "$W" "$D/$1/programs/common/run/run.odin" "$D/$1"/programs/common/run.h "$D/$1"/programs/common/run.rs "$D/$1"/programs/common/run.zig "$D/$1/programs/$W"/main.* || exit 1
}
compare() { # name
    xargs -P "${JOBS:-$(getconf _NPROCESSORS_ONLN)}" -n 1 programs/floats.sh "$W" "$1" <"$D/$1/out/programs/$W/names.txt"
}
build() { # name
    ONLY=check "$D/$1/programs/build.sh" "$W" >"$D/$1/log" 2>&1 || { cat "$D/$1/log" >&2; exit 1; }
    "$D/$1/programs/names.sh" "$W" || exit 1
}
copy right
build right
compare right >&2 || exit 1
case " ${PROGRAMS:-c} " in *" c "*) ;; *) echo "the floating-point numbers as expected" && exit ;; esac
wrong() { # name, what the test must say, change for sed
    copy "$1"
    f=$D/$1/programs/$W/main.c
    sed "$3" "$f" >"$f.new" || exit 1
    ! cmp -s "$f" "$f.new" || { echo "$1: nothing was changed" >&2; exit 1; }
    mv "$f.new" "$f"
    PROGRAMS=c build "$1"
    compare "$1" >"$D/$1/found"
    while read -r program; do
        grep -Eq "^floats: $program: status 1: $2($|: [0-9a-f]+ and must be [0-9a-f]+ differs)" "$D/$1/found" || { echo "$program with the error $1: not found: $(cat "$D/$1/found")" >&2; exit 1; }
    done <"$D/$1/out/programs/$W/names.txt"
}
pids=
case $W in
particles_columns)
    wrong joined 'x of [0-9]+ \(move_[a-z_]+\)' 's/px\[k\] += vx\[k\] \* DT;/px[k] = __builtin_fmaf(vx[k], DT, px[k]);/' & pids="$pids $!"
    wrong wide 'y of [0-9]+ \(move_[a-z_]+\)' 's/py\[k\] += vy\[k\] \* DT;/py[k] = (float)((double)py[k] + (double)vy[k] * (double)DT);/' & pids="$pids $!"
    wrong small 'x of [0-9]+ \(move_small_[a-z]+\)' 's/px\[k\] += vx\[k\] \* DT;/float p = vx[k] * DT; px[k] += __builtin_fabsf(p) < 0x1p-126f ? 0 : p;/' & pids="$pids $!"
    wrong skipped 'x of [0-9]+ \(move_no_step\)' 's/px\[k\] += vx\[k\] \* DT;/if (vx[k] != 0) &/' & pids="$pids $!"
    ;;
particles_lanes)
    # The first two only in the last three particles, which are done one by one.
    wrong joined 'x of 50000[012] \(move_[a-z_]+\)' 's/xs\[k\] += vxs\[k\] \* DT;/xs[k] = __builtin_fmaf(vxs[k], DT, xs[k]);/' & pids="$pids $!"
    wrong joined_square 'vx of 50000[012] \(touch_[a-z_]+\)' 's/return dx \* dx + dy \* dy < post.r/return __builtin_fmaf(dx, dx, dy * dy) < post.r/' & pids="$pids $!"
    # Only the first of the three and only its second post, so each needs all inputs.
    wrong joined_once 'vx of 500000 \(touch_[a-z_]+\)' 's/hit |= touches(posts\[at(p, POSTS)\], xs\[k\], ys\[k\]);/{ struct Post q = posts[p]; float dx = xs[k] - q.x, dy = ys[k] - q.y; hit |= i == 500000 \&\& p == 1 ? __builtin_fmaf(dx, dx, dy * dy) < q.r * q.r : touches(q, xs[k], ys[k]); }/' & pids="$pids $!"
    wrong early 'vx of [0-9]+ \(touch_early_x\)' 's/hit |= touches8(posts\[at(p, POSTS)\], x, y);/{ f32x8 dx = load8(xs, i, n) - filled(posts[p].x) + vx * filled(DT), dy = y - filled(posts[p].y); hit |= dx * dx + dy * dy < filled(posts[p].r * posts[p].r); }/' & pids="$pids $!"
    wrong moved 'vx of [0-9]+ \(touch_[a-z_]+\)' 's/return dx \* dx + dy \* dy < filled(post.r \* post.r)/return dx * dx < filled(post.r * post.r) - dy * dy/' & pids="$pids $!"
    wrong zero 'vx of [0-9]+ \(touch_[a-z_]+\)' 's/select8(hit, -vx, vx)/select8(hit, filled(0) - vx, vx)/' & pids="$pids $!"
    ;;
spawn)
    wrong no_sum 'a value at a wrong place' 's/bench_put_f64(results\[at(r, FRAMES)\].pos);/bench_put_i64(0);/' & pids="$pids $!"
    wrong apart 'the sum of 0 \(sum_mixed_[0-9]+\)' 's/removed.pos += (double)(e.x + e.y);/removed.pos += (double)e.x + (double)e.y;/' & pids="$pids $!"
    wrong turned 'the sum of 0 \(sum_mixed_[0-9]+\)' 's/int64_t i = order\[at(add(offset, k) % COUNT, COUNT)\];/int64_t i = order[at(add(offset, BATCH - 1 - k) % COUNT, COUNT)];/' & pids="$pids $!"
    wrong small 'the sum of 0 \(sum_small_[a-z]+\)' 's/removed.pos += (double)(e.x + e.y);/float s = e.x + e.y; removed.pos += __builtin_fabsf(s) < 0x1p-126f ? 0 : (double)s;/' & pids="$pids $!"
    wrong joined 'x of [0-9]+ \(move_[a-z_]+\)' 's/e->x += e->vx \* DT;/e->x = __builtin_fmaf(e->vx, DT, e->x);/' & pids="$pids $!"
    ;;
esac
bad=0
for p in $pids; do wait "$p" || bad=1; done
[ $bad = 0 ] && echo "the floating-point numbers as expected"
exit $bad
