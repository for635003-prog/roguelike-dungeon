# Writes a .properties file with every part of the syntax the English bundles happen not to use
# (other separators, comments, escapes, \u, continuations, CR and CRLF line ends, duplicate keys,
# a BOM, a backslash at the end of the file), so the converter can be checked against libGDX on
# all of it. The file itself is not committed (git would turn its CRLF into LF), only what the
# two make of it:
#   python tools/messages/edge.py "$TEMP/messages_edge.properties"
#   tools/oracle/run-messages.sh props "$TEMP/messages_edge.properties" > tests/fixtures/messages_edge.txt
#   python tools/messages/convert.py --one "$TEMP/messages_edge.properties" tests/fixtures/messages_edge.luau
import sys

LF, CR, CRLF = "\n", "\r", "\r\n"
lines = [
    ("\ufeffbom.key=the byte order mark stays in the key", LF),
    ("# a comment = not a key", LF),
    ("! another comment: not a key either", CRLF),
    ("   # an indented comment", LF),
    ("   leading.spaces =   value after trimmed spaces", LF),
    ("colon.sep:colon value", LF),
    ("space.sep value after a space", LF),
    ("tab.sep\tvalue after a tab", LF),
    ("formfeed.sep\fvalue after a form feed", LF),
    ("mixed.sep \t : value after spaces and a colon", LF),
    ("key.with\\ space = escaped space in the key", LF),
    ("key\\:with\\=separators = escaped separators", LF),
    ("hash#in.key = a # after the start is text", LF),
    ("escapes = tab\\t nl\\n cr\\r ff\\f bs\\b back\\\\slash quote\\\" apostrophe\\' other\\q", LF),
    ("unicode = caf\\u00e9 \\u2019 \\uD83D\\uDE00 \\u0041BC \\uFF21", LF),
    # Character.digit takes any Unicode digit and fullwidth letters: these are U+00A9 and U+0041
    ("other.digits = \\u00\uff21\uff19 \\u00\u0664\u0661", LF),
    ("continued = first part \\", LF),
    ("    second part, indentation dropped \\", LF),
    ("\tthird", LF),
    ("crlf.continued = one \\", CRLF),
    ("   two", CRLF),
    ("cr.only = a line ended by CR alone", CR),
    ("after.cr = the next line", LF),
    ("empty.value =", LF),
    ("key.only", LF),
    ("=no key", LF),
    ("dup = first", LF),
    ("trailing.spaces = kept   ", LF),
    ("multi==equals", LF),
    ("percent = 100%% and %s and %1$d", LF),
    ("   \t  ", LF),
    ("lone.backslash = a\\", LF),
    ("", LF),
    ("dup = last wins", LF),
    ("\\u0020lead = a unicode space starts this key", LF),
    ("eof.backslash = x\\", ""),
]


def main():
    text = "".join(body + end for body, end in lines)
    with open(sys.argv[1], "w", encoding="utf-8", newline="") as fh:
        fh.write(text)


if __name__ == "__main__":
    main()
