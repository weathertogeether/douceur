import re
"""Собирает .lproj/Localizable.strings из переводов tr/<lang>/chunk*.json."""
import json, os, sys, re, glob
here = os.path.dirname(os.path.abspath(__file__))
proj = sys.argv[1]
ids = json.load(open(os.path.join(here, "ids.json")))
CURRENT = set(json.load(open(os.path.join(here, "keys.json"))))
ids = {i: v for i, v in ids.items() if v in CURRENT}
EMO = re.compile("[\U0001F000-\U0001FAFF\u2600-\u27BF\u2B50\u2728\uFE0F\u200D]+")
LANGS = ["en", "es", "de", "fr", "pt-BR", "it", "ko", "ja", "pl"]
def esc(t): return t.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")
def write(lang, table):
    d = os.path.join(proj, "Douceur/Resources/L10n", f"{lang}.lproj"); os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "Localizable.strings"), "w") as f:
        f.write("/* Собрано сценарием из переводов. Ключ – русская фраза из кода. */\n")
        for k in sorted(table): f.write(f'"{esc(k)}" = "{esc(table[k])}";\n')
write("ru", {v: v.split("##")[0] for v in ids.values()})
report = {}
for lang in LANGS:
    tr = {}
    for p in sorted(glob.glob(os.path.join(here, "tr", lang, "chunk*.json")) + glob.glob(os.path.join(here, "tr", lang, "delta*.json"))): tr.update(json.load(open(p)))
    extra = os.path.join(here, "tr", lang, "extra.json")
    if os.path.exists(extra): tr.update(json.load(open(extra)))
    fixes = os.path.join(here, "tr", lang, "fixes.json")
    if os.path.exists(fixes): tr.update(json.load(open(fixes)))
    table = {}; bad = []
    for i, ru in ids.items():
        t = tr.get(i)
        if not isinstance(t, str) or not t.strip(): bad.append(("missing", ru)); continue
        n_src = len(re.findall(r'%(?:\d+\$)?@', ru)); n_tr = len(re.findall(r'%(?:\d+\$)?@', t))
        if n_src != n_tr: bad.append(("placeholders", ru, t)); continue
        if n_src and re.search(r'%(?![@]|\d+\$@)', t.replace('%%', '')): bad.append(("percent", ru, t)); continue
        if "|" in ru and "%@" not in ru:
            want = 3 if lang == "pl" else 1 if lang in ("ja", "ko") else 2
            if len(t.split("|")) != want: bad.append(("plural", ru, t)); continue
        if "—" in t: t = t.replace("—", "–")
        if lang == "fr":
            t = re.sub(r" ([?!:;»])", "\u00a0\\1", t); t = t.replace("« ", "«\u00a0")
        # Эмодзи разрешены только в словах Спуна: возвращаем те, что были в русской фразе.
        src_e = EMO.findall(ru)
        if src_e and not EMO.search(t):
            if EMO.search(ru.rstrip()[-3:]): t = t.rstrip() + "\u00a0" + "".join(src_e)
            elif EMO.match(ru): t = "".join(src_e) + " " + t
            else: bad.append(("emoji-mid", ru, t))
        table[ru] = t
    if table: write(lang, table)
    report[lang] = (len(table), bad)
    print(lang, len(table), "ok;", len(bad), "bad", bad[:6])
