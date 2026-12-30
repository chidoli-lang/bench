#!/bin/sh
# Shows which instructions each compiler really used with the options of the measured programs
# (rule 7 of METHOD.md):
#   programs/build.sh instructions && programs/build.sh instructions_base && programs/instructions.sh
# It reads the machine code of programs/instructions/main.*, of five functions with names, see
# programs/instructions.awk. The libraries that come ready built keep the target they were built for.
# It fails if
# - the option for the processor is not in the command, or for Chidoli in that of the C compiler;
# - an instruction is missing that needs the option and no SIMD: shrx and andn on Linux, which are
#   new in x86-64-v3. On the Mac it is eor3, which came with apple-m1 and which is SIMD;
# - there is a register or one of the usual instructions of AVX-512, or of SVE on the Mac;
# - one of these is in instructions_base, the same programs for the oldest processors, or on Linux
#   an instruction in the form of AVX. So this script can tell the difference;
# - the work of a function is not found in a known form.
# How many elements a compiler does at once is a result and no error.
cd "$(dirname "$0")/.." || exit 1
case $(uname -s) in Linux) system=linux wide=8 ;; *) system=mac wide=4 ;; esac
O=out/programs/instructions
T=$O/read
rm -rf "$T" && mkdir -p "$T" || exit 1
bad=0
fail() { echo "$1" >&2; bad=1; }
look() { # file with the machine code, language
    LC_ALL=C awk -v language="$2" -v machine="$system" -f programs/instructions.awk "$1"
}
# The option in each command that makes machine code of the program.
option() { # workload, program
    log=out/programs/$1/log/$2.main.commands parts=out/programs/$1/parts
    case $1/$system/$2 in
    instructions/linux/zig*) want="-mcpu x86_64_v3" ;; instructions/linux/odin*) want=-microarch:x86-64-v3 ;;
    instructions/linux/rust*) want=target-cpu=x86-64-v3 ;; instructions/linux/*) want=-march=x86-64-v3 ;;
    instructions/mac/zig*) want="-mcpu apple_m1" ;; instructions/mac/odin*) want=-microarch:apple-m1 ;;
    instructions/mac/rust*) want=target-cpu=apple-m1 ;; instructions/mac/*) want=-mcpu=apple-m1 ;;
    */linux/zig*) want="-mcpu x86_64" ;; */linux/odin*) want=-microarch:x86-64 ;;
    */linux/rust*) want=target-cpu=x86-64 ;; */linux/*) want=-march=x86-64 ;;
    */mac/zig*) want="-mcpu generic" ;; */mac/odin*) want=-microarch:generic ;;
    */mac/rust*) want=target-cpu=generic ;; */mac/*) want=-mcpu=generic ;;
    esac
    case $2 in chidoli_*) log=$parts/${2%-both}.main.txt ;; esac
    grep -E "main\.(c|cpp|rs|zig|odin)( |$)|program\.c'" "$log" >"$T/commands" 2>/dev/null || { fail "$1, $2: no command found"; return; }
    while read -r line; do
        case " $line " in *" $want "*) ;; *) fail "$1, $2: without $want: $line" ;; esac
    done <"$T/commands"
    sed "s|$PWD/||g" "$T/commands" >>"$T/$1.options"
}

for w in instructions instructions_base; do
    programs/names.sh $w || exit 1
    : >"$T/$w.table" || exit 1
    while read -r n; do
        # What each program prints for so many elements and this number, computed apart from
        # them. 1 and 2 are for the chain, whose first steps a long one forgets.
        while read -r count from want; do
            got=$(GUARANTEE_CASE=$count GUARANTEE_VALUE=$from programs/limited.sh "out/programs/$w/$n" 2>&1)
            status=$?
            got=$(echo "$got" | tr '\n' ' ')
            [ "$status/$got" = "0/$want " ] || fail "$w, $n, $count elements: status $status, '$got' and must be '$want'"
        done <<END
997 3 2666849 517665 35806689726998
0 3 2509500 499500 0
1 5 2517500 499495 3086419725307
2 5 2517550 499459 1803454047998
9 12 2547286 498192 3540135225605
1000 1 2658471 517586 582097358048360
END
        option $w "$n"
        objdump -d --no-show-raw-insn "out/programs/$w/$n" >"$T/asm" || { fail "$w, $n: objdump failed"; continue; }
        answer=$(look "$T/asm" "${n%%[-_]*}") || { fail "$w, $n: $answer"; continue; }
        echo "$n $answer" >>"$T/$w.table" || exit 1
        [ "$w/$n" != instructions/c_clang-checked ] || cp "$T/asm" "$T/example" || exit 1
    done <"out/programs/$w/names.txt"
    LC_ALL=C sort "$T/$w.table" >"$T/$w.sorted" && cut -d ' ' -f 1 "$T/$w.sorted" >"$T/$w.names" || exit 1
    diff "out/programs/$w/names.want" "$T/$w.names" >/dev/null || fail "$w: not every program was read"
done

# The reader must refuse what it cannot read, and see what is changed in good machine code.
if [ -f "$T/example" ]; then
    tab=$(printf '\t')
    changed() { # what the answer must match, what is done, sed script
        sed "$3" "$T/example" >"$T/changed" || exit 1
        ! cmp -s "$T/example" "$T/changed" || fail "the reader: nothing changed: $2"
        got=$(look "$T/changed" c)
        echo "$got" | grep -Eq "$1" || fail "the reader: $2: '$got'"
    }
    changed '^the function chain is not there$' "a function with another name" 's/^\([0-9a-f]* <_*\)chain>:$/\1chains>:/'
    changed '^the function larger is there twice$' "two functions with one name" 's/^\([0-9a-f]* <_*\)mix>:$/\1larger>:/'
    changed '^a line that is not understood' "lines of another form" "s/:[ ]*$tab/: /"
    changed '^yes [48] [?] ' "another instruction for the larger of two" 's/pmaxud/other/; s/umax/other/'
    changed '^the work of larger is not found' "no known instruction at all" 's/pmaxud/other/; s/umax/other/; s/cmov/other/; s/csel/other/; s/movd/other/; s/movup/other/; s/ldp/other/; s/ldr/other/; s/ldur/other/; s/stp/other/; s/str/other/; s/stur/other/'
    changed '^yes [48] [48] [?] ' "no subtraction" 's/subp*s*/other/'
    changed '^(no|some) ' "one instruction of the processor is missing" 's/shrx/shr/; s/eor3/eor/'
    changed ' yes (yes|no)$' "a register of AVX-512 or SVE" "s/%ymm0/%zmm0/g; s/v0\.4s/z0.s/g; s/\.4s${tab}v0,/${tab}z0.s,/g"
fi

echo "$(uname -sm): how many elements the widest instructions do at once (the widest possible: $wide)"
echo
echo "| Program | knows the processor | a loop over f32 | a loop over u32 | the type with eight f32 |"
echo "| --- | --- | --- | --- | --- |"
while read -r n processor f32 u32 lanes above _; do
    echo "| $n | $processor | $f32 | $u32 | $lanes |"
    [ "$processor" = yes ] || fail "$n: instructions of the processor are missing"
    case "$f32$u32$lanes" in *\?*) fail "$n: the work is done in a form that is not known" ;; esac
    [ "$above" = no ] || fail "$n: instructions that the option does not permit"
done <"$T/instructions.sorted"
while read -r n processor f32 u32 lanes above avx; do
    [ "$processor$above$avx" = nonono ] || fail "instructions_base, $n: instructions of newer processors"
done <"$T/instructions_base.sorted"
echo
for w in instructions instructions_base; do
    echo "The commands of $w:"
    cat "$T/$w.options" || bad=1
done
rm -f "$T/asm" "$T/example" "$T/changed"
[ $bad = 0 ] || exit 1
echo
echo "each compiler knew the processor, and in instructions_base none did"
