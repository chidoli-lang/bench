# Reads the output of objdump for programs/instructions.sh, with language=... and machine=linux or
# mac. Prints one line:
#   processor  "yes" if the instructions are there that came with the option, else "no", or
#              "some" if only one of the two is
#   f32, u32, lanes  how many elements the two loops and the type with eight f32 do at once: 8, 4
#              or 1, or "?" if several are moved at once and no known instruction does the
#              work, or if it is not clear which it is. For 8 and 4 the instruction for the work must be there, and for 4 one that
#              moves as many elements too: compilers also use the registers of 128 bits for one.
#   above      "yes" if there is an instruction or a register that came with AVX-512, or SVE
#   newer      "yes" if anywhere there is one of the two for the processor, or on Linux one of
#              the form that came with AVX
# Only the five functions of the work are read. Each must be there once, and each line must be
# understood; what is in none of these forms is an error.
BEGIN {
    count = split("advance back larger mix chain", names, " ")
    for (i = 1; i <= count; i++) known[names[i]] = 1
    prefix = language == "chidoli" ? "chdu_" : language == "zig" ? "main." : language == "odin" ? "main::" : ""
}
function stop(why) { print why; failed = 1; exit 1 }
/^[0-9a-f]+ <.*>:$/ {
    f = $0
    sub(/^[0-9a-f]+ </, "", f)
    sub(/>:$/, "", f)
    if (machine == "mac") sub(/^_/, "", f)
    now = ""
    if (substr(f, 1, length(prefix)) != prefix) next
    f = substr(f, length(prefix) + 1)
    # GCC names a copy for known arguments so.
    while (sub(/\.(constprop|isra|part)\.[0-9]+$/, "", f)) {}
    # The part for errors that a compiler put elsewhere. It does no work, but nothing newer
    # may be in it.
    if (sub(/\.cold(\.[0-9]+)?$/, "", f) && f in known) {
        now = "cold"
        next
    }
    name = f
    sub(/[^a-z].*/, "", name)
    if (name in known && name != f) stop("a part of a function that is not understood: " f)
    if (!(f in known)) next
    if (seen[f]++) stop("the function " f " is there twice")
    now = f
    next
}
/^Disassembly of section/ { now = "" }
now == "" || /^[ \t]*$/ || /^[ \t]*\.\.\.$/ { next }
{
    if ($0 !~ /^[ \t]*[0-9a-f]+:[ \t]*\t[ \t]*[a-z]/) stop("a line that is not understood: " $0)
    m = $0
    sub(/^[ \t]*[0-9a-f]+:[ \t]*/, "", m)
    op = m
    sub(/[ \t].*/, "", op)
    lines[now]++
    if (m ~ /OUTLINED/) stop("a part of " now " is elsewhere: " m)
}
machine == "linux" {
    sub(/^(data16|rep|repz|lock|cs)$/, "", op)
    if (m ~ /%zmm|%k[0-7]|%[xyz]mm(1[6-9]|2[0-9]|3[01])/ || op ~ /^v(p?ternlog|pro[lr]|pmovm2|pmov[a-z]2m|.*(32|64)x[248]$)/) above = 1
    if (m ~ /%ymm/ || op ~ /^(v|shrx|andn)/) newer = 1
    if (now == "chain" && op ~ /^shrx[lq]?$/) shift = 1
    if (now == "chain" && op ~ /^andn[lq]?$/) andn = 1
    width = m ~ /%ymm/ ? 8 : m ~ /%xmm/ ? 4 : 1
    base = op
    sub(/^v/, "", base)
    # Not the stack, where a register is only kept.
    memory = m ~ /\(/ && m !~ /\(%r[sb]p\)|\(%rip\)/
    if (memory && width > 1 && base ~ /^(mov[au]p[sd]|movdq[au]|lddqu|mulps|addps|subps|pmaxud)$/) moved[now] = 1
    # Two at once.
    if (memory && width == 4 && base ~ /^mov(q|[lh]p[sd])$/) moved[now] = 1
    if (width > 1 && base ~ /^p(cmp|max|min|blend)/ && base != "pmaxud") moved[now] = 1
    if (base ~ /^(mul|add|sub)ps$/ || base == "pmaxud") did[now, substr(base, 1, 3), width] = 1
    if (base ~ /^(mul|add|sub)ss$/) did[now, substr(base, 1, 3), 1] = 1
    if (base ~ /^cmov(a|ae|b|be|nb|nbe)l?$/) did[now, "pma", 1] = 1
    # The larger of one u32, in a wide register: loaded alone.
    if (now == "larger" && base == "movd" && memory) alone = 1
}
machine == "mac" {
    if (m ~ /(^|[ \t,{])z[0-9]+\.|(^|[ \t,])p[0-9]+\/[mz]/) above = 1
    if (now == "mix" && op ~ /^eor3(\.16b)?$/) shift = andn = 1
    if (op ~ /^eor3/) newer = 1
    packed = m ~ /\.4s/
    if (m ~ /\.2s/) two[now] = 1
    stack = m ~ /\[(sp|x29|fp)[],]/
    if (op ~ /^(ldr|ldp|ldur|str|stp|stur)$/ && m ~ /[ \t,]d[0-9]+/ && !stack) two[now] = 1
    base = op
    sub(/\.4s$/, "", base)
    if (op ~ /^(ldr|ldp|ldur|str|stp|stur)$/ && m ~ /[ \t,]q[0-9]+/ && !stack) moved[now] = 1
    if (op ~ /^(ld1|st1)/ && packed) moved[now] = 1
    if (base ~ /^f(mul|add|sub)$/) did[now, substr(base, 2, 3), packed ? 4 : 1] = 1
    if (base == "umax") did[now, "pma", packed ? 4 : 1] = 1
    if (op ~ /^csel$/) did[now, "pma", 1] = 1
}
function at_once(f, a, b,  w) {
    if (did[f, a, 8] && did[f, b, 8]) return 8
    # Moves of four and of one, and the same instruction for both.
    if (f == "larger" && moved[f] && alone) return "?"
    if (did[f, a, 4] && did[f, b, 4] && moved[f]) return 4
    if (moved[f] || two[f]) return "?"
    if (did[f, a, 1] && did[f, b, 1]) return 1
    if (f == "larger" && did[f, a, 4] && alone) return 1
    stop("the work of " f " is not found in a known form")
}
END {
    if (failed) exit 1
    for (i = 1; i <= count; i++) if (lines[names[i]] < 4) stop("the function " names[i] " is not there")
    a = at_once("advance", "mul", "add")
    b = at_once("larger", "pma", "pma")
    c = at_once("back", "sub", "sub")
    print shift && andn ? "yes" : shift || andn ? "some" : "no", a, b, c, above ? "yes" : "no", newer ? "yes" : "no"
}
