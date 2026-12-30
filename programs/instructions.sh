#!/bin/sh
# Shows which instructions each compiler really used with the options of the measured programs
# (rule 7 of METHOD.md), and fails if one of them did not know the processor:
#   programs/build.sh instructions && programs/build.sh instructions_base && programs/instructions.sh
# It reads the machine code of programs/instructions/main.*, and of that only the functions of
# the program: the libraries that come ready built keep the target they were built for.
# "yes" stands for an instruction that only the named work can give:
#   processor  Linux: shrx and andn, which are new in x86-64-v3; Mac: eor3, which came with apple-m1
#   f32 loop   a plain loop over f32 multiplies and adds with the widest registers
#   u32 loop   a plain loop takes the larger of two u32 with them
#   f32 lanes  the type with eight f32 of the program subtracts with them
# The widest are 256 bits on Linux and 128 on the Mac. A "no" is no error but a result, except
# under "processor". Beyond the option nothing may be used, which is also tested.
# instructions_base is the same without the option and must show none of the instructions
# that came with it. So a "yes" comes from the option.
cd "$(dirname "$0")/.." || exit 1
case $(uname -s) in Linux) system=linux wide=256 ;; *) system=mac wide=128 ;; esac
O=out/programs/instructions
bad=0
fail() { echo "$1" >&2; bad=1; }
# What each program prints for 997 elements and the number 3, computed apart from them.
WANT="2666849 517665 35806689726998 " WANT_NONE="2509500 499500 0 " # without any work

# Prints the four answers, whether there is an instruction beyond the option, and whether
# there is one of the two for "processor".
look() { # executable, language
    objdump -d --no-show-raw-insn "$1" >"$1.asm" || return 1
    LC_ALL=C awk -v language="$2" -v machine="$system" '
        /^[0-9a-f]+ <.*>:$/ {
            f = $0
            sub(/^[0-9a-f]+ <_?/, "", f)
            sub(/>:$/, "", f)
            # Rust writes the names of module and function with their lengths.
            if (language == "chidoli") mine = f ~ /^chdu_/
            else if (language == "rust") mine = f ~ /4main(4main|4back|7advance|6larger|3mix|5chain)/
            else mine = f ~ /^((start|main)(\.|::))?(main|advance|back|larger|mix|chain)[^a-z]*$/ || f ~ /^_?Z[A-Z]*[0-9]*(advance|back|larger|mix|chain)/
            functions += mine
            next
        }
        !mine { next }
        {
            i = index($0, "\t")
            if (!i) next
            m = substr($0, i + 1)
            sub(/^[ \t]+/, "", m)
            lines++
            split(m, w, /[ \t]+/)
            op = w[1]
        }
        machine == "linux" {
            if (op ~ /^shrx[lq]?$/) shift = 1
            if (op ~ /^andn[lq]?$/) andn = 1
            if (m ~ /%zmm|%k[0-7]|%[xy]mm(1[6-9]|2[0-9]|3[01])/) beyond = 1
            if (m ~ /%ymm/) {
                if (op == "vmulps") mul = 1
                if (op == "vaddps") add = 1
                if (op == "vpmaxud") larger = 1
                if (op == "vsubps") lanes = 1
            }
        }
        machine == "mac" {
            if (op ~ /^eor3/) shift = andn = 1
            if (m ~ /(^|[ \t,{])z[0-9]+\.|(^|[ \t,])p[0-9]+\/[mz]/) beyond = 1
            if (m ~ /\.4s/) {
                if (op ~ /^fmul/) mul = 1
                if (op ~ /^fadd/) add = 1
                if (op ~ /^umax/) larger = 1
                if (op ~ /^fsub/) lanes = 1
            }
        }
        function say(x) { return x ? "yes" : "no" }
        END {
            if (!functions || lines < 50) { print "no machine code of the program read"; exit 1 }
            print say(shift && andn), say(mul && add), say(larger), say(lanes), say(beyond), say(shift || andn)
        }' "$1.asm"
    status=$?
    rm -f "$1.asm"
    return $status
}

for w in instructions instructions_base; do
    programs/names.sh $w || exit 1
    while read -r n; do
        for count in 997 0; do
            want=$WANT
            [ $count != 0 ] || want=$WANT_NONE
            got=$(GUARANTEE_CASE=$count GUARANTEE_VALUE=3 programs/limited.sh "out/programs/$w/$n" 2>&1 | tr '\n' ' ')
            [ "$got" = "$want" ] || fail "$w, $n: gives '$got' and must give '$want'"
        done
        answer=$(look "out/programs/$w/$n" "${n%%[-_]*}") || { fail "$w, $n: $answer"; continue; }
        echo "$n $answer"
    done <"out/programs/$w/names.txt" >"out/programs/$w/table.txt"
done

echo "The instructions of $(uname -sm), registers of $wide bits:"
echo
echo "| Program | processor | f32 loop | u32 loop | f32 lanes |"
echo "| --- | --- | --- | --- | --- |"
LC_ALL=C sort $O/table.txt | sed 's/ [a-z]* [a-z]*$//; s/ / | /g; s/^/| /; s/$/ |/'
echo
echo "The options:"
LC_ALL=C sort $O/names.txt | while read -r n; do
    grep -h -v '^#' "$O/log/$n.main.commands" | sed "s|$PWD/||g"
done
while read -r n processor _ _ _ beyond _; do
    [ "$processor" = yes ] || fail "$n: the compiler did not know the processor"
    [ "$beyond" = no ] || fail "$n: instructions beyond the option"
done <$O/table.txt
while read -r n _ loop larger lanes beyond any; do
    [ "$any$beyond" = nono ] || fail "$n without the option: it has instructions of the option"
    # On a Mac the oldest processors have the registers of 128 bits too.
    [ $system = mac ] || [ "$loop$larger$lanes" = nonono ] || fail "$n without the option: it has registers of 256 bits"
done <out/programs/instructions_base/table.txt
[ $bad = 0 ] || exit 1
echo
echo "each compiler knew the processor, and without the option none did"
