# Counts the tokens of one program (METHOD.md, rule 6):
#   awk -v processor=x86_64 -f measure/code.awk FILE...
# Prints four numbers: those of the parts shared by all, of the checks written by hand, of the pools and maps
# written by hand, and of the task. measure/README.md says what counts. The parts shared by all are the C files
# in shared/ and programs/common/. In every other file a comment "Counted as: GROUP" holds until the next
# one; before the first the group is the task. "GROUP, on PROCESSOR" is counted for that processor only.
# With -v show=1 it prints each token that counts, with its group, instead.
function bad(why) { print FILENAME ": line " FNR ": " why; wrong = 1; exit 1 }
# One token. Texts that only follow each other, or that + or ++ joins, are one text.
function token(text, kind) {
    if (kind == "text") {
        if (last == "joined" && tokens > 0) tokens--
        if (last == "text" || last == "joined") { last = "text"; return }
    }
    last = last == "text" && (text == "+" || text == "++") ? "joined" : kind
    word[++tokens] = text
    group[tokens] = now != "shared" && inside_check() ? "checks" : now
    item[tokens] = part
}
# In C and C++ at(i, n) stands for the index i: all but the index is the check.
function inside_check(    k) {
    for (k = 1; k <= calls; k++) if (rest[k]) return 1
    return 0
}
# A function in a file that programs of several workloads use counts only if this program uses it.
function begins_part(line,    name) {
    if (!common || line !~ /[A-Za-z_]/) return
    name = line
    if (language == "c" && line ~ /^(template |__attribute__|static |[a-z])[^#="]*[ *][a-z_0-9]+\(/ && line !~ /^(typedef|extern|enum|struct [A-Za-z]+ [{])/) {
        sub(/^__attribute__\(\([^)]*\)\) /, "", name)
        sub(/\(.*/, "", name)
        sub(/.*[ *]/, "", name)
    } else if (language ~ /^(rs|zig)$/ && line ~ /^ *pub (safe fn|extern fn) /) {
        sub(/\(.*/, "", name)
        sub(/.* /, "", name)
    } else if (language == "odin" && line ~ /^\t?[a-z_0-9]+ :: (#force_inline )?proc/) {
        sub(/ ::.*/, "", name)
        sub(/^\t/, "", name)
    } else return
    part = ++parts
    of[part] = name
    open_body = 0
}
function ends_part(line) {
    if (line ~ /[{]/) open_body = 1
    if (line ~ /^[}]/ || line ~ /(;|---) *(\/\/.*)?$/ && !open_body || line ~ /^[^ \t].*[}]$/) part = 0
}

FNR == 1 {
    language = FILENAME
    sub(/.*[.]/, "", language)
    if (language !~ /^(c|h|cpp|hpp|rs|zig|odin|chi)$/) bad("no language for this file")
    all_shared = FILENAME ~ /[.]c$/ && FILENAME ~ /(^|\/)(shared|programs\/common)\//
    common = !all_shared && FILENAME ~ /(^|\/)(shared|programs\/common)\//
    if (language ~ /^(h|hpp|cpp)$/) language = "c"
    now = all_shared ? "shared" : "task"
    skip = part = calls = depth = joining = 0
    last = ""
}
{
    s = $0
    if (match(s, /\/\/ Counted as: /)) {
        g = substr(s, RSTART + RLENGTH)
        on = ""
        if (match(g, /, on /)) { on = substr(g, RSTART + RLENGTH); g = substr(g, 1, RSTART - 1) }
        if (g !~ /^(task|checks|pools and maps)$/ || on !~ /^(x86_64|aarch64)?$/ || all_shared) bad("no such group: " s)
        now = g == "pools and maps" ? "pools" : g
        skip = on != "" && on != processor
        next
    }
    if (skip) next
    if (!part) begins_part(s)
    before = " "
    while (s != "") {
        c = substr(s, 1, 1)
        if (c ~ /[ \t\r]/) { before = " "; s = substr(s, 2); continue }
        if (s ~ /^\/\//) break
        if (s ~ /^\/\*/) bad("a comment of this form is not known")
        n = 0
        if (match(s, /^b?"([^"\\]|\\.)*"/)) { token("\"", "text"); n = RLENGTH }
        else if (match(s, /^b?'([^'\\]|\\[^u']|\\'|\\x[0-9a-fA-F]+|\\u[{][0-9a-fA-F]+[}])'/)) { token(substr(s, 1, RLENGTH), "number"); n = RLENGTH }
        else if (language == "rs" && match(s, /^'[a-z_]+/)) { token(substr(s, 1, RLENGTH), "name"); n = RLENGTH }
        else if (c ~ /["'`]/) bad("a text without an end")
        else if (language == "c" && match(s, /^#include *<[^>]*>/)) { token("#include", "name"); token("\"", "text"); n = RLENGTH }
        else if (match(s, /^0[xX][0-9a-fA-F_]+[a-zA-Z0-9_]*/) || match(s, /^[0-9][0-9A-Za-z_]*('[0-9]+)*([.][0-9][0-9A-Za-z_]*)?/)) { token(substr(s, 1, RLENGTH), "number"); n = RLENGTH }
        else if (match(s, /^[@#$]?[A-Za-z_][A-Za-z_0-9]*/)) {
            n = RLENGTH
            name = substr(s, 1, n)
            if (language == "rs" && substr(s, n + 1) ~ /^![(\[{]/) { n++; name = name "!"; joining = name == "concat!" }
            if (language == "c" && (name == "at" || name == "at_lanes") && substr(s, n + 1, 1) == "(" && word[tokens] !~ /^([.]|->)$/) {
                kept = now
                now = now == "shared" ? now : "checks"
                token(name, "name")
                now = kept
                calls++
                level[calls] = depth + 1
                rest[calls] = 0
            } else token(name, "name")
        }
        else if (s ~ /^(#!?\[|@\()/) { n = index(s, c == "@" ? "(" : "[") - 1; last = "" }
        else if (c ~ /[(\[{]/) { depth++; n = 1; if (!joining) last = "" }
        else if (c ~ /[])}]/) {
            if (calls && depth == level[calls]) calls--
            if (--depth < 0) bad("a bracket too many")
            joining = 0
            last = ""
            n = 1
        }
        else if (c == ",") {
            if (calls && depth == level[calls]) rest[calls] = 1
            n = 1
            if (!joining) last = ""
        }
        else if (c == ";" || c == "\\" && s ~ /^\\$/) { n = 1; last = "" }
        else if (match(s, /^(::|:=)/)) { token(substr(s, 1, 2), "operator"); n = 2 }
        else if (c == ":") { n = 1; last = "" }
        # The brackets of a type: a comparison and a shift have a space on both sides.
        else if (language ~ /^(c|rs)$/ && FILENAME !~ /[.][ch]$/ && (c == "<" && s ~ /^<[^ =<]/ || c == ">" && before != " ")) { n = 1; last = "" }
        else if (language == "zig" && match(s, /^([.][*?]|[*+-]%=?)/)) { token(substr(s, 1, RLENGTH), "operator"); n = RLENGTH }
        else if (match(s, /^(---|<<=|>>=|[.][.][.=<]|->|=>|[=!<>+*\/%&|^~-]=|&&|[|][|]|<<|>>|[+][+]|--|[.][.]|[]=<>+*\/%&|^~!?.@$#-])/)) { token(substr(s, 1, RLENGTH), "operator"); n = RLENGTH }
        else bad("not known: " s)
        before = substr(s, n, 1)
        s = substr(s, n + 1)
    }
    if (part) ends_part($0)
}
END {
    if (wrong) exit 1
    if (depth) { print "a bracket is not closed"; exit 1 }
    # A function is used if its name is in a part that counts, as a call or behind &.
    do {
        more = 0
        for (t = 1; t <= tokens; t++) if (!item[t] || used[item[t]]) seen[word[t]] = 1
        for (p = 1; p <= parts; p++) if (!used[p] && of[p] in seen) more = used[p] = 1
    } while (more)
    for (t = 1; t <= tokens; t++) if (!item[t] || used[item[t]]) {
        count[group[t]]++
        if (show) print group[t], word[t]
    }
    if (!show) print count["shared"] + 0, count["checks"] + 0, count["pools"] + 0, count["task"] + 0
}
