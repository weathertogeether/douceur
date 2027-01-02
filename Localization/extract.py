"""Собирает ключи перевода из кода: L("…"), формы plural("a|b|c") и LD("…")."""
import sys, os, re, json
sys.path.insert(0, os.path.dirname(__file__))
from swlex import lex, CYR
def unescape(t):
    t = re.sub(r'\\u\{([0-9A-Fa-f]+)\}', lambda m: chr(int(m.group(1), 16)), t)
    return t.replace('\\n', '\n').replace('\\t', '\t').replace('\\"', '"').replace("\\'", "'").replace('\\\\', '\\')
EXTRA = ["мл", "г", "шт", "Уход", "Косметичка", "Свои категории"]
def collect(roots):
    keys = {}
    for root in roots:
        for dp, _, fs in os.walk(root):
            for f in sorted(fs):
                if not f.endswith(".swift"): continue
                p = os.path.join(dp, f); src = open(p).read()
                for lit in lex(src):
                    pre = src[max(0, lit.start - 3):lit.start]
                    isL = pre.endswith("L(") and not pre.endswith("LD(") and not pre[-3:-2].isalnum()
                    isLD = pre.endswith("LD(")
                    isPl = re.search(r'(?:plural|counted)\([^()"]*,\s*$', src[max(0, lit.start - 80):lit.start]) is not None
                    if not (isL or isLD or isPl): continue
                    has = any(p_[0] == "i" for p_ in lit.parts)
                    if isL:
                        k = "".join((unescape(x[1]).replace("%", "%%") if has else unescape(x[1])) if x[0] == "t" else "%@" for x in lit.parts)
                    else:
                        if has: print("DYNAMIC", p, src[lit.start:lit.end][:90], file=sys.stderr); continue
                        k = unescape(lit.own_text())
                    if not k.strip(): continue
                    ln = src.count("\n", 0, lit.start) + 1
                    keys.setdefault(k, []).append(f"{p}:{ln}")
    for k in EXTRA: keys.setdefault(k, []).append("extra")
    return keys
if __name__ == "__main__":
    keys = collect(sys.argv[2:])
    json.dump(keys, open(sys.argv[1], "w"), ensure_ascii=False, indent=0)
    print(len(keys), "keys;", sum(len(k) for k in keys), "chars;", sum(1 for k in keys if "%@" in k), "with args;", sum(1 for k in keys if "|" in k), "plural")
