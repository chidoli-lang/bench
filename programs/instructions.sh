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
# - one of these is anywhere in instructions_base, the same programs for the oldest processors, or
#   on Linux an instruction in the form of AVX. So this script can tell the difference. How the
#   work is done there is not asked;
# - the work of a function is not found in a known form.
# How many elements a compiler does at once is a result and no error.
cd "$(dirname "$0")/.." || exit 1
case $(uname -s) in Linux) system=linux wide=8 ;; *) system=mac wide=4 ;; esac
O=out/programs/instructions
T=$O/read
# Clang changes its options by it, and the command would not show it.
[ -z "${CCC_OVERRIDE_OPTIONS:-}" ] || { echo "CCC_OVERRIDE_OPTIONS is set" >&2; exit 1; }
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
        # A second one could change what the first says.
        [ "$(echo "$line" | grep -Eo -- "[ '](-m(arch|cpu|tune|avx|no-avx|sse|bmi|fma)[a-z0-9]*|-microarch|-target-features|-mattr|--?target|target-(cpu|feature))[=: ]" | wc -l)" -eq 1 ] ||
            fail "$1, $2: more than one option for the processor: $line"
    done <"$T/commands"
    sed "s|$PWD/||g" "$T/commands" >>"$T/$1.options" || fail "$1, $2: the commands were not written"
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
        changed_file "$1" "$2"
    }
    changed_file() {
        ! cmp -s "$T/example" "$T/changed" || fail "the reader: nothing changed: $2"
        got=$(look "$T/changed" c)
        status=$?
        case $got in yes\ * | no\ * | some\ *) want=0 ;; *) want=1 ;; esac
        [ $status = $want ] || fail "the reader: $2: status $status"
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
    # Puts lines behind the header of a function, or a function at the end.
    added() { # what the answer must match, what is done, function, instructions with | between
        awk -v f="$3" -v text="$4" '
            function put(  i, n, a) { n = split(text, a, "|"); for (i = 1; i <= n; i++) print "    1000:\t" a[i] }
            { print }
            $0 ~ "^[0-9a-f]+ <_?" f ">:$" { put(); done = 1 }
            END { if (!done) { print ""; print "0000000000001000 <" f ">:"; put() } }' "$T/example" >"$T/changed" || exit 1
        changed_file "$1" "$2"
    }
    # A function alone: the example without it, and then these instructions.
    alone() { # what the answer must match, what is done, function, instructions with | between
        awk -v f="$3" -v text="$4" '
            /^[0-9a-f]+ <.*>:$/ { off = $0 ~ "<_?" f ">:$"; if (off) { print; n = split(text, a, "|"); for (i = 1; i <= n; i++) print "    1000:\t" a[i] } }
            !off { print }' "$T/example" >"$T/changed" || exit 1
        changed_file "$1" "$2"
    }
    added '^a part of a function that is not understood' "a part with another name" chain.other nop
    if [ $system = linux ]; then
        added ' yes yes$' "AVX-512 in the part for errors" chain.cold 'vaddps %zmm1,%zmm2,%zmm3'
        one='vmovd (%rdi,%rax,4),%xmm0|vmovd (%rsi,%rax,4),%xmm1|vpmaxud %xmm1,%xmm0,%xmm0|vmovd %xmm0,(%rdi,%rax,4)'
        alone '^yes 8 1 8 ' "one in a wide register" larger "$one"
        alone '^yes 8 1 8 ' "one, and a register kept on the stack" larger "$one|vmovdqu %xmm3,(%rbp)|vmovdqu %xmm3,0x10(%rsp)"
        alone '^yes 8 [?] 8 ' "two at once" larger "$one|vmovq (%rdi,%rax,4),%xmm0"
        alone '^yes 8 4 8 ' "four at once" larger 'vmovdqu (%rdi,%rax,4),%xmm0|vpmaxud (%rsi,%rax,4),%xmm0,%xmm0|vmovdqu %xmm0,(%rdi,%rax,4)|cmp %eax,%ecx'
        alone '^yes 1 8 8 ' "one f32 at a time" advance 'vmovss (%rdi),%xmm0|vmulss %xmm0,%xmm1,%xmm0|vaddss (%rsi),%xmm0,%xmm0|vmovss %xmm0,(%rsi)'
    else
        added ' yes yes$' "SVE in the part for errors" chain.cold 'fadd z0.s, p0/m, z0.s, z1.s'
        alone '^yes [?] 4 4 ' "two at once" advance 'ldr d0, [x0]|fmul.2s v0, v0, v1|fadd.2s v0, v0, v2|str d0, [x0]|fmul s0, s0, s1|fadd s0, s0, s2'
        alone '^yes 1 4 4 ' "one f32 at a time" advance 'ldr s0, [x0]|fmul s0, s0, s1|fadd s0, s0, s2|str s0, [x0]|str q8, [sp, #16]'
    fi
    # One such instruction in any function counts in a program for the oldest processors.
    [ $system = linux ] && newer='shrx %rax,%rbx,%rcx' || newer='eor3.16b v0, v1, v2, v3'
    awk -v newer="$newer" '/^[0-9a-f]+ <_?(chain|mix)>:$/ { print; for (i = 0; i < 5; i++) print "    1000:\tnop"; off = 1; next } /^[0-9a-f]+ </ { off = 0 } !off { print } /^[0-9a-f]+ <_?advance>:$/ { print "    1000:\t" newer }' "$T/example" >"$T/changed"
    changed_file '^no .* yes$' "an instruction of the processor outside its function"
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
