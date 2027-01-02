import sys, os, re, json, collections
sys.path.insert(0, os.path.dirname(__file__))
from swlex import lex, CYR
SKIP_FILES = {"Douceur/Models/BrandSearch.swift", "Douceur/Models/DemoData.swift", "Shared/L10n.swift"}
def line_of(src, lit):
    ls = src.rfind("\n", 0, lit.start) + 1
    le = src.find("\n", lit.end); le = len(src) if le < 0 else le
    return ls, le
def classify(src, lit):
    ls, le = line_of(src, lit)
    before = src[ls:lit.start]; after = src[lit.end:le]; b = before.strip(); line = src[ls:le]
    if lit.multiline: return "multiline"
    if before.endswith("L(") or before.endswith("LD("): return "done"
    if re.match(r'case\s+\w+\s*=\s*$', b): return "rawvalue"
    if re.search(r'(==|!=)\s*$', b) or re.match(r'\s*(==|!=)', after): return "compare"
    if re.search(r'\.(contains|hasPrefix|hasSuffix|range|replacingOccurrences|components|firstIndex|split)\((\w+:\s*)?$', b): return "strop"
    if re.search(r'(#Preview|fatalError|print|assert|precondition|assertionFailure|accessibilityIdentifier|Locale|NSPredicate|forKey:|AppStorage|identifier:)\s*\(?\s*$', b): return "tech"
    if "fatalError(" in before or "assertionFailure(" in before or "print(" in before: return "tech"
    if re.search(r'[\w\]\)]\[\s*$', before) and after.lstrip().startswith("]"): return "subscript"
    if re.search(r'plural\([^()"]*,\s*("[^"]*",\s*){0,2}$', before): return "plural"
    if b.startswith("([") and "TypeGuess" in CUR: return "keywords"
    return "wrap"
mode = sys.argv[1]; roots = sys.argv[2:]
stats = collections.Counter(); skipped = []
for root in roots:
    for dp, _, fs in os.walk(root):
        for f in sorted(fs):
            if not f.endswith(".swift"): continue
            p = os.path.join(dp, f)
            if p in SKIP_FILES: continue
            CUR = p
            src = open(p).read(); ins = []
            for lit in lex(src):
                if not CYR.search(lit.own_text()): continue
                c = classify(src, lit); stats[c] += 1
                if c == "wrap":
                    ins.append((lit.start, "L(")); ins.append((lit.end, ")"))
                elif c not in ("done", "plural"):
                    ln = src.count("\n", 0, lit.start) + 1
                    ls, le = line_of(src, lit); skipped.append(f"{c}\t{p}:{ln}: {src[ls:le].strip()[:140]}")
            if mode == "apply" and ins:
                for pos, t in sorted(ins, key=lambda x: -x[0]):
                    src = src[:pos] + t + src[pos:]
                # plural(n, "a", "b", "c") -> plural(n, "a|b|c")
                src = re.sub(r'plural\(([^()"]*),\s*"([^"|]*)",\s*"([^"|]*)",\s*"([^"|]*)"\)', r'plural(\1, "\2|\3|\4")', src)
                open(p, "w").write(src)
print(stats)
print("\n".join(skipped))
