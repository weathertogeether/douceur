#!/bin/bash
# Печатает -only-testing для одной части прогона. Использование: ci-shard.sh <номер с 0> <всего частей>
# Список собирается из исходников, поэтому новый тест сам попадает в одну из частей.
set -euo pipefail
SHARD="$1"; TOTAL="$2"
python3 - "$SHARD" "$TOTAL" <<'PY'
import re, sys, glob
shard, total = int(sys.argv[1]), int(sys.argv[2])
tests = []
for path in sorted(glob.glob("DouceurUITests/*.swift")):
    cls = None
    for line in open(path, encoding="utf-8"):
        m = re.search(r"class (\w+)\s*:\s*XCTestCase", line)
        if m: cls = m.group(1)
        m = re.match(r"\s*func (test\w+)\(", line)
        if m and cls and cls != "ScreenshotTests": tests.append(f"DouceurUITests/{cls}/{m.group(1)}")
if shard == 0: print("-only-testing:DouceurTests")
for i, t in enumerate(tests):
    if i % total == shard: print(f"-only-testing:{t}")
PY
