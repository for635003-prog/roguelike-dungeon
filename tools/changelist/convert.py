# Converts the original's changelog classes (ui/changelist/v*_Changes.java and
# Pixel_Dungeon_Changes.java) into Luau modules, statement for statement. Those classes are data
# written as code: ChangeInfo headers, ChangeButtons with an icon, a title and the text, string
# concatenations, and one platform check. Their text is the original's, word for word.
#   python tools/changelist/convert.py ../spd-reference src/shared/spd/ui/changelist
import os
import re
import sys

ref, out = sys.argv[1], sys.argv[2]
SRC = os.path.join(ref, "core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/changelist")

TOKEN = re.compile(
    r'(?P<ws>\s+)|(?P<lc>//[^\n]*)|(?P<bc>/\*.*?\*/)|(?P<str>"(?:\\.|[^"\\])*")'
    r"|(?P<num>0x[0-9A-Fa-f]+|\d+(?:\.\d+)?[fFL]?)|(?P<id>[A-Za-z_][A-Za-z_0-9]*)"
    r"|(?P<op>&&|\|\||==|!=|<=|>=|[-+*/<>!=(){}\[\];,.])",
    re.S,
)


def tokens(src):
    pos = 0
    out = []
    while pos < len(src):
        m = TOKEN.match(src, pos)
        if not m:
            raise SystemExit("cannot read at " + src[pos : pos + 40])
        pos = m.end()
        kind = m.lastgroup
        if kind in ("ws",):
            if "\n" in m.group():
                out.append(("nl", m.group().count("\n")))
            continue
        out.append((kind, m.group()))
    return out


def lua_string(java):
    body = java[1:-1]
    body = re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: "\\u{" + m.group(1) + "}", body)
    return '"' + body + '"'


LOCALS = {"changes", "changeInfos"}


def convert(name, src):
    toks = tokens(src)
    # the class body: from the class's opening brace to its closing one
    i = next(k for k, t in enumerate(toks) if t == ("id", "class"))
    while toks[i] != ("op", "{"):
        i += 1
    body = toks[i + 1 :]
    while body and body[-1][0] == "nl":
        body.pop()
    assert body[-1] == ("op", "}")
    body = body[:-1]

    lines = []
    cur = []
    blocks = []  # what each open brace closes with
    k = 0
    pending_if = False

    def emit(text):
        cur.append(text)

    def flush():
        line = "".join(cur).rstrip()
        cur.clear()
        lines.append(line)

    while k < len(body):
        kind, v = body[k]
        nxt = body[k + 1] if k + 1 < len(body) else (None, None)
        if kind == "nl":
            if cur and "".join(cur).strip():
                flush()
            elif v > 1:
                lines.append("")
            k += 1
            continue
        if kind == "lc":
            emit("--" + v[2:])
            k += 1
            continue
        if kind == "bc":
            for part in v[2:-2].split("\n"):
                lines.append("-- " + part.strip().lstrip("*").strip())
            k += 1
            continue
        if kind == "id" and v in ("public", "static", "private"):
            k += 1
            continue
        if kind == "id" and v == "void":
            # public static void NAME( ArrayList<ChangeInfo> changeInfos ){
            fname = body[k + 1][1]
            j = k + 2
            while body[j] != ("op", "{"):
                j += 1
            emit("function M." + fname + "(changeInfos: any)")
            blocks.append("end")
            k = j + 1
            continue
        if kind == "id" and v == "ChangeInfo" and nxt[0] == "id":
            emit("local ")
            k += 1
            continue
        if kind == "id" and v == "if":
            emit("if ")
            pending_if = True
            k += 2  # skip the "("
            depth = 1
            while True:
                kk, vv = body[k]
                if vv == "(":
                    depth += 1
                elif vv == ")":
                    depth -= 1
                    if depth == 0:
                        break
                emit(expr_token(body, k))
                k += 1
            k += 1
            continue
        if v == "{" and pending_if:
            emit(" then")
            blocks.append("end")
            pending_if = False
            k += 1
            continue
        if v == "}":
            if cur and "".join(cur).strip():
                flush()
            lines.append(blocks.pop())
            k += 1
            continue
        if v == ";":
            k += 1
            continue
        emit(expr_token(body, k))
        k += 1
    if cur:
        flush()
    assert not blocks, name

    # indentation from the block structure
    res = []
    depth = 0
    for line in lines:
        s = line.strip()
        if s in ("end",):
            depth -= 1
        res.append(("\t" * depth + s) if s else "")
        if s.startswith("function ") or (s.startswith("if ") and s.endswith(" then")):
            depth += 1
    text = "\n".join(res)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text


def expr_token(body, k):
    kind, v = body[k]
    prev = body[k - 1] if k > 0 else (None, None)
    j = k - 1
    while j >= 0 and body[j][0] == "nl":
        j -= 1
    prev = body[j] if j >= 0 else (None, None)
    j = k + 1
    while j < len(body) and body[j][0] == "nl":
        j += 1
    nxt = body[j] if j < len(body) else (None, None)
    if kind == "str":
        return lua_string(v)
    if kind == "num":
        return v.rstrip("fFL")
    if kind == "op":
        return {
            "+": " .. ",
            "&&": " and ",
            "||": " or ",
            "!=": " ~= ",
            "!": "not ",
            ",": ", ",
            "<=": " <= ",
            ">=": " >= ",
            "<": " < ",
            ">": " > ",
            "==": " == ",
        }.get(v, v)
    if kind == "id":
        if v == "new":
            return ""
        if v == "null":
            return "nil"
        if v in ("true", "false"):
            return v
        if v == "class" and prev == ("op", "."):
            return ""
        # a call on a local or on an enum constant is a method call
        if nxt == ("op", ".") and (v in LOCALS or re.fullmatch(r"[A-Z][A-Z_0-9]+", v)):
            after = body[j + 2] if j + 2 < len(body) else (None, None)
            if after == ("op", "("):
                return v + "\x00"
        if prev == ("op", "."):
            return v
        if v in LOCALS:
            return v
        if re.match(r"add_", v):
            return "M." + v
        if body[k - 1] == ("id", "new") or (j0(body, k) == ("id", "new")):
            return "Class.make(J." + v + "\x01"
        return "J." + v
    return v


def j0(body, k):
    j = k - 1
    while j >= 0 and body[j][0] == "nl":
        j -= 1
    return body[j] if j >= 0 else (None, None)


def finish(text):
    # "X\x00." is a method call: X:
    text = text.replace("\x00.", ":")
    # Class.make(J.Name\x01( args ) -> Class.make(J.Name, args)
    text = re.sub(r"\x01\(\s*\)", ")", text)
    text = re.sub(r"\x01\(\s*", ", ", text)
    # .class removed leaves "J.Name." before nothing
    text = re.sub(r"\.(?=[,)])", "", text)
    text = text.replace(" .. \n", " ..\n")
    return text


HEADER = """-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/changelist/{name}.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Generated by tools/changelist/convert.py from the original, statement for statement: the
-- changelog's text is the original's own, written into its source.
-- selene: allow(unused_variable)

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local M = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.changelist.{name}")

"""

os.makedirs(out, exist_ok=True)
names = sorted(f[:-5] for f in os.listdir(SRC) if re.match(r"(v\d.*_Changes|Pixel_Dungeon_Changes)\.java$", f))
for name in names:
    src = open(os.path.join(SRC, name + ".java"), encoding="utf-8").read()
    lua = finish(convert(name, src))
    with open(os.path.join(out, name + ".luau"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(HEADER.replace("{name}", name) + lua.strip() + "\n\nreturn M\n")
print(len(names), "files")
