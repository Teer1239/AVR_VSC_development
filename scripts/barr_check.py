#!/usr/bin/env python3
"""BARR-C:2018 checks that clang-format and clang-tidy cannot do.

Rule numbers refer to the Barr Group "Embedded C Coding Standard" (BARR-C:2018).
clang-format handles layout (1.2, 1.3, 3.1, 3.2, 3.4, 3.5 in code) and clang-tidy
handles naming case, g_/p_ prefixes, name length >= 3, magic numbers, braces,
switch/default, comma declarations and assignments in if (see .clang-tidy).

This is a text-based checker, not a compiler: it can miss cases and may sometimes
flag correct code. Silence one line with a trailing comment containing  barr-ignore
(for example  // NOTE: barr-ignore, value is range-checked above).

Usage: barr_check.py FILE...      exit code 1 when anything is found
"""

import os
import re
import sys

MAX_NAME = 31

C_KEYWORDS = set("""
auto break case char const continue default do double else enum extern float for
goto if inline int long register restrict return short signed sizeof static struct
switch typedef union unsigned void volatile while _Bool _Complex _Imaginary
alignas alignof and asm bool catch class compl constexpr delete explicit export false
friend interrupt mutable namespace new noexcept not nullptr operator or private
protected public reinterpret_cast static_assert template this throw true try typeid
typename using virtual xor
""".split())

STDLIB_NAMES = set("""
abort abs assert atexit atof atoi atol bsearch calloc ceil clock cos div errno exit
exp fabs fclose feof ferror fflush fgetc fgets floor fmod fopen fprintf fputc fputs
fread free freopen frexp fscanf fseek ftell fwrite getc getchar getenv gets isalnum
isalpha iscntrl isdigit isgraph islower isprint ispunct isspace isupper isxdigit
labs ldexp ldiv log log10 longjmp malloc memchr memcmp memcpy memmove memset modf
perror pow printf putc putchar puts qsort raise rand realloc remove rename rewind
scanf setbuf setjmp setvbuf signal sin sinh snprintf sprintf sqrt srand sscanf
strcat strchr strcmp strcoll strcpy strcspn strerror strlen strncat strncmp strncpy
strpbrk strrchr strspn strstr strtod strtok strtol strtoul system tan tanh time
tmpfile tmpnam tolower toupper ungetc vfprintf vprintf vsprintf
""".split())

STD_HEADERS = set("""
assert complex ctype errno fenv float inttypes iso646 limits locale math setjmp
signal stdalign stdarg stdatomic stdbool stddef stdint stdio stdlib stdnoreturn
string tgmath threads time uchar wchar wctype algorithm array bitset chrono
functional iostream list map memory queue set stack utility vector
""".split())

C_TYPE_WORDS = (r"(?:const\s+|volatile\s+|unsigned\s+|signed\s+)*"
                r"(?:void|char|short|int|long|float|double|bool|_Bool|[a-z_][a-z0-9_]*_t)\b"
                r"[\s\*]*(?:const\s*)?")

findings = []


def strip(text):
    """Blank out comments and string/char literals, keeping line/column positions.

    Returns (code, comments): comments is a list of (start, end, kind, body)."""
    out = list(text)
    comments = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if text.startswith("/*", i):
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
            comments.append((i, j, "block", text[i + 2:j - 2]))
            for k in range(i, j):
                if out[k] != "\n":
                    out[k] = " "
            i = j
        elif text.startswith("//", i):
            j = text.find("\n", i)
            j = n if j < 0 else j
            comments.append((i, j, "line", text[i + 2:j]))
            for k in range(i, j):
                out[k] = " "
            i = j
        elif c in "\"'":
            j = i + 1
            while j < n and text[j] != c and text[j] != "\n":
                j += 2 if text[j] == "\\" else 1
            for k in range(i + 1, min(j, n)):
                out[k] = " "
            i = j + 1
        else:
            i += 1
    return "".join(out), comments


def pos(text, index):
    line = text.count("\n", 0, index) + 1
    col = index - (text.rfind("\n", 0, index) + 1) + 1
    return line, col


def brace_depths(code):
    depth, depths = 0, []
    for ch in code:
        depths.append(depth)
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth = max(0, depth - 1)
    depths.append(depth)
    return depths


def matching_brace(code, open_idx):
    depth = 0
    for k in range(open_idx, len(code)):
        if code[k] == "{":
            depth += 1
        elif code[k] == "}":
            depth -= 1
            if depth == 0:
                return k
    return len(code) - 1


class File:
    def __init__(self, path):
        self.path = path
        with open(path, encoding="utf-8", errors="replace", newline="") as fh:
            self.raw = fh.read()
        self.text = self.raw.replace("\r\n", "\n")
        self.code, self.comments = strip(self.text)
        self.lines = self.text.split("\n")
        self.ignored = {i + 1 for i, l in enumerate(self.lines) if "barr-ignore" in l}
        self.depths = brace_depths(self.code)
        self.base = os.path.basename(path)
        self.root, self.ext = os.path.splitext(self.base)
        self.is_header = self.ext in (".h", ".hpp")
        self.module = self.root.lower()
        self.pp_lines = {i + 1 for i, l in enumerate(self.code.split("\n"))
                         if re.match(r"\s*#", l)}

    def add(self, index, rule, msg, severity="warning"):
        line, col = pos(self.text, index)
        self.add_at(line, col, rule, msg, severity)

    def add_at(self, line, col, rule, msg, severity="warning"):
        if line not in self.ignored:
            findings.append(f"{self.path}:{line}:{col}: {severity}: "
                            f"BARR-C {rule}: {msg} [barr-{rule}]")

    def in_pp(self, index):
        return pos(self.text, index)[0] in self.pp_lines

    def line_has_comment(self, index):
        line = pos(self.text, index)[0]
        start = sum(len(l) + 1 for l in self.lines[:line - 1])
        end = start + len(self.lines[line - 1])
        return any(s < end and e > start for s, e, _k, _b in self.comments)


def check_name(f, idx, name, what):
    if name.startswith("_"):
        f.add(idx, "6.1.c/7.1.c", f"{what} '{name}' shall not begin with an underscore")
    if len(name) > MAX_NAME:
        f.add(idx, "6.1.d/7.1.d", f"{what} '{name}' is longer than {MAX_NAME} characters")
    if name in C_KEYWORDS:
        f.add(idx, "6.1.a/7.1.a", f"{what} '{name}' is a C/C++ keyword")
    if name in STDLIB_NAMES:
        f.add(idx, "6.1.b/7.1.b", f"{what} '{name}' overlaps a C Standard Library name")


def check_file(f, all_files):
    code, text = f.code, f.text

    # 3.5 tabs, 3.6 CR-LF and non-printing characters
    k = text.find("\t")
    if k >= 0:
        f.add(k, "3.5.a", "tab character in source file")
    if "\r" in f.raw:
        f.add_at(1, 1, "3.6.a", "file uses CR-LF line endings; use LF only")
    m = re.search(r"[\x00-\x08\x0b\x0e-\x1f\x7f]", text)
    if m:
        f.add(m.start(), "3.6.b", "non-printing character (only form feed is allowed)")

    # 1.7 keywords to avoid
    for m in re.finditer(r"\b(auto|register)\b", code):
        f.add(m.start(), "1.7.a/b", f"the '{m.group(1)}' keyword shall not be used", "error")
    for m in re.finditer(r"\bgoto\b", code):
        f.add(m.start(), "1.7.c", "avoid 'goto'")
    for m in re.finditer(r"\bcontinue\b", code):
        f.add(m.start(), "1.7.d", "avoid 'continue'")

    # 1.6 casts need a comment on the same line (macros and (void) casts skipped)
    for m in re.finditer(r"\(\s*" + C_TYPE_WORDS + r"\)\s*(?=[\w(&*~!-])", code):
        if re.match(r"\(\s*void\s*\)", m.group(0)) or f.in_pp(m.start()):
            continue
        before = code[:m.start()].rstrip()
        if re.search(r"(\bsizeof|\w)$", before):
            continue  # function call or sizeof(type), not a cast
        if not f.line_has_comment(m.start()):
            f.add(m.start(), "1.6.a", "cast without a comment explaining why it is safe")

    # 2.1 comment content
    for start, _end, _kind, body in f.comments:
        for tok in ("/*", "//", "\\"):
            k = body.find(tok)
            if k >= 0:
                f.add(start + 2 + k, "2.1.b", f"comment shall not contain '{tok}'")
                break
        for k, cl in enumerate(body.split("\n")):
            s = cl.strip().lstrip("*").strip()
            if (re.search(r";\s*$", s)
                    or re.match(r"(if|for|while|switch)\s*\(.*\)\s*\{?$", s)
                    or re.match(r"[a-z_]\w*\s*\(.*\)\s*;?$", s)):
                f.add_at(pos(text, start)[0] + k, 1, "2.1.c",
                         "looks like commented-out code; use #if 0 ... #endif instead")
                break

    # 2.2.h: Doxygen @file block first (project template)
    first = text.lstrip()
    if not (first.startswith("/*") and "@file" in first[: first.find("*/") + 2]):
        f.add_at(1, 1, "2.2.h", "file shall start with a Doxygen '@file' comment block")

    # 3.3.c end-of-file comment
    if not re.search(r"/\*\*\* end of file \*\*\*/[ \t]*\n?\s*\Z", text):
        f.add_at(len(f.lines), 1, "3.3.c",
                 "file shall end with the comment '/*** end of file ***/'")

    # 4.1 module (file) names
    if not re.fullmatch(r"[a-z0-9_]+", f.root):
        f.add_at(1, 1, "4.1.a",
                 f"module name '{f.root}' shall be lowercase letters, digits and '_'")
    if f.root in STD_HEADERS:
        f.add_at(1, 1, "4.1.c",
                 f"module name '{f.root}' clashes with a standard library header")
    has_main = bool(re.search(r"\bmain\s*\(", code)) and not f.is_header
    if has_main and "main" not in f.root:
        f.add_at(1, 1, "4.1.d",
                 "the module containing main() shall have 'main' in its file name")

    # 4.3 includes
    includes = [(m.start(), m.group(2)) for m in
                re.finditer(r'^\s*#\s*include\s*([<"])([^>"]+)[>"]', text, re.M)]
    for idx, name in includes:
        if name.startswith("/") or re.match(r"[A-Za-z]:[\\/]", name):
            f.add(idx, "4.3.d", f"absolute path in #include \"{name}\"")
        if name.endswith(".c"):
            f.add(idx, "4.3.f", f"source file \"{name}\" shall not be #included")

    if f.is_header:
        check_header(f)
    elif not has_main:
        own = f.root + ".h"
        if not any(name.endswith(own) for _i, name in includes):
            f.add_at(1, 1, "4.3.c", f"{f.base} shall #include its own header \"{own}\"")
        if own not in all_files:
            f.add_at(1, 1, "4.2.a", f"no header file \"{own}\" for this module")

    # 5.1.b struct/union/enum must be named via typedef
    for m in re.finditer(r"\b(struct|union|enum)\s*(\w+)?\s*\{", code):
        if f.depths[m.start()] == 0 and not re.search(r"\btypedef\s*$", code[:m.start()]):
            f.add(m.start(), "5.1.b", f"{m.group(1)} type shall be named via a typedef")

    # 5.2 fixed-width integers
    for m in re.finditer(r"\b(short|long)\b", code):
        if not f.in_pp(m.start()):
            f.add(m.start(), "5.2.b", f"the keyword '{m.group(1)}' shall not be used")
    for m in re.finditer(r"\b(unsigned|signed|int)\b", code):
        if f.in_pp(m.start()) or re.match(r"int\s+main\s*\(", code[m.start():]):
            continue
        if re.search(r"\b(short|long|unsigned|signed)\s+$", code[:m.start()]):
            continue
        f.add(m.start(), "5.2.a",
              f"use a fixed-width type from <stdint.h> instead of '{m.group(1)}'")

    # 5.4 floating point
    for m in re.finditer(r"\b(float|double)\b", code):
        f.add(m.start(), "5.4.a",
              f"avoid floating point ('{m.group(1)}'); if needed use float32_t/float64_t")
    for m in re.finditer(r"(?<![\w.])(\d+\.\d*|\.\d+)([eE][+-]?\d+)?([fFlL]?)\b", code):
        if m.group(3).lower() != "f":
            f.add(m.start(), "5.4",
                  "floating-point constant: avoid floats, or append 'f' for single precision")

    # Functions: names, module prefix, single exit
    func_re = re.compile(
        r"^(?P<pre>(?:[A-Za-z_][\w \t\*]*?[\s\*]+)?)(?P<name>[A-Za-z_]\w*)\s*\([^;{}]*\)\s*\{",
        re.M)
    for m in func_re.finditer(code):
        if f.depths[m.start()] != 0 or f.in_pp(m.start()):
            continue
        name, pre = m.group("name"), m.group("pre")
        if re.search(r"\b(if|for|while|switch|return|else)\b", pre) or name in ("ISR", "SIGNAL"):
            continue  # avr-libc ISR(vector): project adaptation A2 to rule 6.5.b
        idx = m.start("name")
        check_name(f, idx, name, "function")
        is_static = re.search(r"\bstatic\b", pre)
        if name != "main" and not is_static and not name.startswith(f.module + "_"):
            f.add(idx, "6.1.i",
                  f"public function '{name}' shall start with the module name '{f.module}_'")
        body_end = matching_brace(code, m.end() - 1)
        returns = len(re.findall(r"\breturn\b", code[m.end():body_end]))
        if returns > 1:
            f.add(idx, "6.2.c", f"function '{name}' has {returns} return statements; "
                                "prefer one exit point at the bottom")

    # 7.1.m bool variables: prefix b_ (gb_ for globals)
    for m in re.finditer(r"\bbool\b(\s+const)?\s*(\**)\s*(?:const\s+)?([A-Za-z_]\w*)\s*(\(?)", code):
        name, ptr, is_func = m.group(3), m.group(2), m.group(4)
        if is_func or name in ("const", "volatile") or ptr:
            continue
        if not re.match(r"^g?b_", name):
            f.add(m.start(3), "7.1.m",
                  f"boolean variable '{name}' shall be named b_... (gb_... if global)")

    # Macro and type names
    for m in re.finditer(r"^\s*#\s*define\s+([A-Za-z_]\w*)", code, re.M):
        name = m.group(1)
        check_name(f, m.start(1), name, "macro")
        if re.search(r"[a-z]", name):
            f.add(m.start(1), "6.1.f", f"macro name '{name}' shall not contain lowercase letters")
    for pos, name in typedef_names(f):
        check_name(f, pos, name, "type")

    # 8.4.c infinite loops via for (;;)
    for m in re.finditer(r"\bwhile\s*\(\s*(1|true|TRUE|1U|1u)\s*\)", code):
        f.add(m.start(), "8.4.c", "infinite loops shall be written as 'for (;;)'")

    # 8.5.b forbidden library functions
    for m in re.finditer(r"\b(abort|exit|setjmp|longjmp)\s*\(", code):
        f.add(m.start(), "8.5.b", f"'{m.group(1)}()' shall not be used", "error")

    # 8.6.a constant on the left of ==
    for m in re.finditer(
            r"(?<![\w)\]])([a-z_][a-z0-9_]*(?:\s*(?:->|\.)\s*\w+|\[[^\]]*\])*)\s*==\s*"
            r"(NULL|true|false|[A-Z][A-Z0-9_]*|\d[\w.]*)\b", code):
        f.add(m.start(), "8.6.a",
              f"put the constant on the left: '{m.group(2)} == {m.group(1).strip()}'")



def typedef_names(f):
    """Yield (offset, name) of each file-scope typedef'd name.

    Skips over a struct/union/enum body, so member declarations are not mistaken
    for the type name, and handles function-pointer typedefs '(*name)(...)'.
    """
    code = f.code
    for m in re.finditer(r"\btypedef\b", code):
        if f.depths[m.start()] != 0:
            continue
        depth, pos = 0, m.end()
        while pos < len(code):
            ch = code[pos]
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
            elif ch == ";" and depth == 0:
                break
            pos += 1
        decl = code[m.end():pos]
        tail = decl[decl.rfind("}") + 1:] if "}" in decl else decl
        fp = re.search(r"\(\s*\*\s*([A-Za-z_]\w*)\s*\)\s*\(", tail)
        if fp:
            yield m.end() + (len(decl) - len(tail)) + fp.start(1), fp.group(1)
            continue
        nm = re.search(r"\b([A-Za-z_]\w*)\s*(?:\[[^\]]*\]\s*)*$", tail)
        if nm:
            yield m.end() + (len(decl) - len(tail)) + nm.start(1), nm.group(1)


def check_header(f):
    code = f.code
    g = re.match(r"\s*#\s*ifndef\s+(\w+)\s*\n\s*#\s*define\s+(\w+)", code)
    if not (re.match(r"\s*#\s*pragma\s+once\b", code) or (g and g.group(1) == g.group(2))):
        f.add_at(1, 1, "4.2.b", "header shall start with a guard (#ifndef X_H / #define X_H)")
    for m in re.finditer(r"\bextern\b(?!\s*\"C\")", code):
        f.add(m.start(), "4.2.c.i", "avoid declaring variables (extern) in a header")
    # storage allocated in a header: file-scope declaration that is not extern,
    # typedef, prototype or forward declaration
    for m in re.finditer(r"^[ \t]*([A-Za-z_][\w \t\*]*?\b([A-Za-z_]\w*)\s*(\[[^\]]*\])?\s*(=[^;]*)?;)",
                         code, re.M):
        stmt = m.group(1)
        if f.depths[m.start()] != 0 or f.in_pp(m.start()):
            continue
        if (re.match(r"(typedef|extern)\b", stmt) or "(" in stmt
                or re.match(r"(struct|union|enum)\s+\w+\s*;", stmt)):
            continue
        f.add(m.start(2), "4.2.c.ii", f"variable '{m.group(2)}' allocates storage in a header")
    # 5.1.c public types prefixed with the module name
    for pos, name in typedef_names(f):
        if not name.startswith(f.module + "_"):
            f.add(pos, "5.1.c",
                  f"public type '{name}' shall start with the module name '{f.module}_'")
    # 6.1.i public function prototypes
    for m in re.finditer(r"^[A-Za-z_][\w \t\*]*?\b([A-Za-z_]\w*)\s*\([^;{}]*\)\s*;", code, re.M):
        name = m.group(1)
        if f.depths[m.start()] == 0 and not re.match(r"\s*(typedef|static)\b", m.group(0)):
            check_name(f, m.start(1), name, "function")
            if not name.startswith(f.module + "_"):
                f.add(m.start(1), "6.1.i",
                      f"public function '{name}' shall start with the module name '{f.module}_'")


def main(argv):
    files = [File(p) for p in argv]
    names = {fl.base for fl in files}
    for fl in files:
        check_file(fl, names)
    # 4.1.b module names unique in their first 8 characters
    seen = {}
    for fl in files:
        other = seen.setdefault(fl.root[:8], fl.root)
        if other != fl.root:
            fl.add_at(1, 1, "4.1.b", f"module names '{other}' and '{fl.root}' are not "
                                     "unique in their first 8 characters")
    for line in findings:
        print(line)
    if findings:
        print(f"{len(findings)} BARR-C finding(s).", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
