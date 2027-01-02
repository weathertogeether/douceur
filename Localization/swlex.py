"""Мини-лексер Swift: находит строковые литералы (с вложенными интерполяциями)."""
import re
CYR = re.compile('[А-Яа-яЁё]')

class Lit:
    __slots__ = ("start", "end", "parts", "multiline", "depth", "hashes")
    # parts: список ("t", text) | ("i", start, end)  (позиции кода интерполяции, без скобок)
    def own_text(self):
        return "".join(p[1] for p in self.parts if p[0] == "t")
    def key(self, src):
        return "".join(p[1] if p[0] == "t" else "%@" for p in self.parts)

def lex(src):
    """Возвращает список Lit во всём файле (включая вложенные), в порядке начала."""
    out = []
    n = len(src)
    def code(i, depth, stop_paren):
        # читает код до конца файла или до закрывающей ')' уровня интерполяции
        par = 0
        while i < n:
            c = src[i]
            if src.startswith("//", i):
                j = src.find("\n", i); i = n if j < 0 else j; continue
            if src.startswith("/*", i):
                d = 1; i += 2
                while i < n and d:
                    if src.startswith("/*", i): d += 1; i += 2
                    elif src.startswith("*/", i): d -= 1; i += 2
                    else: i += 1
                continue
            if c == '#' and re.match(r'#+"', src[i:]):
                h = len(re.match(r'#+', src[i:]).group(0))
                i = string(i, depth, h); continue
            if c == '"':
                i = string(i, depth, 0); continue
            if c == '(':
                par += 1
            elif c == ')':
                if stop_paren and par == 0: return i
                par -= 1
            i += 1
        return i
    def string(i, depth, h):
        lit = Lit(); lit.start = i; lit.depth = depth; lit.hashes = h; lit.parts = []
        i += h
        multi = src.startswith('"""', i)
        lit.multiline = multi
        q = '"""' if multi else '"'
        i += len(q)
        close = q + "#" * h
        esc = "\\" + "#" * h
        buf = []
        while i < n:
            if src.startswith(close, i):
                i += len(close); break
            if src.startswith(esc, i):
                j = i + len(esc)
                if j < n and src[j] == '(':
                    if buf: lit.parts.append(("t", "".join(buf))); buf = []
                    e = code(j + 1, depth + 1, True)
                    lit.parts.append(("i", j + 1, e))
                    i = e + 1; continue
                buf.append(src[i:j + 1]); i = j + 1; continue
            buf.append(src[i]); i += 1
        if buf: lit.parts.append(("t", "".join(buf)))
        lit.end = i
        out.append(lit)
        return i
    code(0, 0, False)
    out.sort(key=lambda l: l.start)
    return out
