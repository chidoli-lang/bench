#!/bin/sh
# Tests measure/code.sh, which counts the amount of code:
#   1. For each language a small source made here, whose tokens are written down here by hand.
#   2. The groups: the comments that name them, the checks of an index in C and C++, a processor, and functions
#      in a shared file that nobody uses. What the script does not know is an error and gives no number.
#   3. For C and C++ the files that count are those that the compiler reads.
#   4. A formatter changes no number: rustfmt, zig fmt, chidoli fmt and clang-format, each if it is there. With
#      ALL_FORMATTERS=1 all must be there. Odin has none in its distribution.
# shellcheck disable=SC2015,SC2016 # fail ends this script; the texts are meant as they are
cd "$(dirname "$0")/.." || exit 1
T=$PWD/out/measure/code/$$
AWK=$PWD/measure/code.awk
mkdir -p "$T/made/shared" || exit 1
fail() { echo "$1" >&2; exit 1; }
tokens() { # file, the tokens that must be found, with their group if it is not the task; the source is the input
    cat >"$T/made/$1"
    got=$(cd "$T/made" && awk -v show=1 -v processor=x86_64 -f "$AWK" "$1" | sed 's/^task //' | tr '\n' ' ')
    [ "$got" = "$2 " ] || fail "$1: $got
and must be: $2"
}
tokens a.c '#include " #include " enum N = 64 static int64_t f const struct P * p return p -> x ++ >= 0x1Fu ? '"'\\0'"' - 1.5f " N << 2' <<'E'
#include <stdint.h> // not this
#include "b.h"
enum { N = 64 };
static int64_t f(const struct P *p) {
    return p->x++ >= 0x1Fu ? '\0' - 1.5f : "a // \" b" "c"[N << 2];
}
E
tokens a.cpp "template class T std :: vector T g std :: map int std :: vector T & m return 64'000 >> 1 < m . size && a > b" <<'E'
template <class T> std::vector<T> g(std::map<int, std::vector<T>> &m) {
    return 64'000 >> 1 < m.size() && a > b;
}
E
tokens a.rs "derive Clone pub fn f 'a s & 'a str -> Option Vec u8 assert! s . len > 1 let x = concat! \" match c b'#' | b'\\'' => ! x . 0 0 ..= 5 => x << 2" <<'E'
#[derive(Clone)]
/// Not this.
pub fn f<'a>(s: &'a str) -> Option<Vec<u8>> {
    assert!(s.len() > 1);
    let x = concat!("a", "b",);
    match c {
        b'#' | b'\'' => !x.0,
        0..=5 => x << 2,
    }
}
E
tokens a.zig 'const std = @import " const t = " fn f p * T ! void for p . a 0 .. | * x i | x .* +%= @as i64 @intCast i *% 3 const e = . . x = p . q .?' <<'E'
const std = @import("std");
const t = "a" ++
    "b";
fn f(p: *T) !void {
    for (p.a, 0..) |*x, i| x.* +%= @as(i64, @intCast(i)) *% 3;
    const e = .{ .x = p.q.? };
}
E
tokens a.odin 'package main import " T :: " private f :: proc p ^ T $E typeid -> #soa E --- for i in 0 ..< len p x := p ^ . a i ? 1 2 x ~= x >> 3' <<'E'
package main
import "core:fmt"
T :: "a" +
	"b"
@(private)
f :: proc(p: ^T, $E: typeid) -> #soa[]E ---
for i in 0 ..< len(p) {
	x := p^.a[i] ? 1 : 2
	x ~= x >> 3
}
E
tokens a.chi "extern \" fn f x ref i64 -> Option T let n i64 = 5 for i in 0 .. n s . x += wrapping_add i 1 % 0.5 if c == '#' and not d return ok_or a ?" <<'E'
extern "f" fn f(x: ref []i64) -> Option[T]

let n: i64 = 5
for i in 0..n { // not this
    s.x += wrapping_add(i, 1) % 0.5
}
if c == '#' and not d {
    return ok_or(a)?
}
E

# The groups. The index of at is no check, also with another at in it; a method with this name is none.
tokens groups.c 'a pools b pools c checks at pools i pools + pools j checks n checks - checks 1 checks d e checks at checks at k checks 5 checks 6 f . at 1 2' <<'E'
a;
// Counted as: pools and maps
b; c[at(i + j, n - 1)];
// Counted as: checks
d;
// Counted as: task
e[at(at(k, 5), 6)]; f.at(1, 2);
E
tokens processors.rs 'a b' <<'E'
// Counted as: task, on x86_64
a;
// Counted as: task, on aarch64
c;
// Counted as: task
b;
E
tokens shared/part.c 'shared a shared * shared b shared at shared i shared 1' <<'E'
a *b;
at(i, 1);
E
# Of a shared file only what is used, also by another part that is used.
cat >"$T/made/shared/used.h" <<'E'
static inline int one(int a) {
    return two(a);
}
static inline int two(int a) { return a; }
static inline int more(int a) { return one(a); }
void three(void);
int x;
E
used() { # numbers, main file
    echo "$2" >"$T/made/main.c"
    got=$(cd "$T/made" && awk -v processor=x86_64 -f "$AWK" main.c shared/used.h)
    [ "$got" = "$1" ] || fail "used by '$2': $got and must be $1"
}
used "0 0 0 3" "y;"
used "0 0 0 20" "one;"
used "0 0 0 11" "two;"
used "0 0 0 6" "three;"
refused() { # what must be said, source
    echo "$2" >"$T/made/refused.c"
    if got=$(cd "$T/made" && awk -f "$AWK" refused.c); then fail "taken: $2"; fi
    case $got in *"$1"*) ;; *) fail "another reason: $got" ;; esac
}
refused "no such group" "// Counted as: something"
refused "no such group" "// Counted as: task, on another"
refused "a text without an end" 'a "b'
refused "not closed" "f(a;"
refused "too many" "f);"
refused "not known" "/* a */"

all=$(measure/code.sh x86_64) || fail "code.sh fails"
[ "$(echo "$all" | cut -d ' ' -f 1,2 | sort | uniq -d)" = "" ] && [ "$(echo "$all" | wc -l | tr -d ' ')" = 46 ] || fail "other programs: $all"
wrong=$(echo "$all" | awk '$2 ~ /^(rust|zig|chidoli)$/ && $4 || $2 == "chidoli" && $5 || $2 ~ /^c(pp)?$/ && !$4 || $1 == "spawn" && $2 !~ /^(odin|chidoli)$/ && !$5')
[ -z "$wrong" ] || fail "checks or pools where there are none, or none where there are some: $wrong"
# The shared parts are the same for all languages of a workload.
[ "$(echo "$all" | awk '{ print $1, $3 }' | sort -u | wc -l | tr -d ' ')" = 8 ] || fail "the shared parts differ: $all"

echo "$all" | while read -r w l _; do
    case $l in c) c=${CLANG:-clang} std=c17 ;; cpp) c=${CLANGXX:-clang++} std=c++20 ;; *) continue ;; esac
    measure/code_files.sh "$w" "$l" | grep -v -e '^shared/.*[.]c$' -e run_measure | LC_ALL=C sort >"$T/files" || exit 1
    "$c" "-std=$std" -DCAPACITY=64 -MM "programs/${w%_[46]*}/main.$l" >"$T/read" || exit 1
    tr ' ' '\n' <"$T/read" | grep -E '^(programs|shared)/' | sed -e ':a' -e 's|[a-z_]*/\.\./||' -e 'ta' | LC_ALL=C sort -u >"$T/read_files"
    diff "$T/read_files" "$T/files" || fail "$w $l: other files than the compiler reads"
done || exit 1

# The formatters change copies.
F=$T/formatted
mkdir "$F" && cp -R measure programs shared "$F/" || exit 1
there() { command -v "$1" >/dev/null || { [ -z "$ALL_FORMATTERS" ] || fail "$1 is missing"; echo "not tested: $1"; false; }; }
RUSTFMT=${RUSTFMT:-rustfmt} ZIG=${ZIG:-zig} CLANG_FORMAT=${CLANG_FORMAT:-clang-format} CHIDOLI=${CHIDOLI:-chidoli}
if there "$RUSTFMT"; then "$RUSTFMT" --edition 2024 "$F"/programs/*/main.rs || fail "rustfmt fails"; fi
if there "$ZIG"; then "$ZIG" fmt "$F/programs" >/dev/null || fail "zig fmt fails"; fi
if there "$CLANG_FORMAT"; then find "$F/programs" "$F/shared" \( -name '*.[ch]' -o -name '*.[ch]pp' \) -exec "$CLANG_FORMAT" -i --style=LLVM {} + || fail "clang-format fails"; fi
if there "$CHIDOLI"; then for f in "$F"/programs/*/*.chi; do "$CHIDOLI" fmt "$f" || exit 1; done || fail "chidoli fmt fails"; fi
formatted=$("$F/measure/code.sh" x86_64) || fail "code.sh fails with formatted sources"
[ "$formatted" = "$all" ] || { echo "$all" >"$T/all"; echo "$formatted" >"$T/after"; diff "$T/all" "$T/after"; fail "a formatter changes the numbers"; }
echo "the amount of code as expected"
