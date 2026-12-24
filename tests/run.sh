#!/usr/bin/env bash
# Tests for the brain-mesh tooling. Run from the repository root:  bash tests/run.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; MESH="$ROOT/tools/mesh.py"; T="$(mktemp -d)"
export PYTHONUTF8=1  # the inline Python below opens files without an encoding; on Windows that would mean cp1252 (issue #10)
export BRAIN_MESH_NO_VERSION_CHECK=1  # sync asks GitHub whether the tooling is behind (1.49.0); the tests do not use the network
export BRAIN_MESH_NO_RESOLVE=1  # build makes connections by itself (1.34.0); section 58 tests that, the other sections test their own feature without it
pass() { echo "ok   $1"; }; fail() { echo "FAIL $1"; exit 1; }
BEFORE_FORMAT2=25e86c5f665b2dc98332d9bfb730fe4ee64a80c5  # release 1.50.1, the last tool with no format-2 code: the tests that show a format-1 vault is unchanged run it beside the present tool

# 1. versions agree
[ "$(python3 "$MESH" version)" = "$(tr -d '[:space:]' < "$ROOT/VERSION")" ] && pass "VERSION file matches tools/mesh.py" || fail "VERSION file and tools/mesh.py disagree"
# Python before 3.12 rejects a backslash inside an f-string's {expression}; vaults run on 3.10 and 3.11 too (issue #10)
bad=$(python3 - "$MESH" <<'PY'
import re, sys
for n, line in enumerate(open(sys.argv[1], encoding="utf-8"), 1):
    for m in re.finditer(r"""\bf(['"])(.*?)(?<!\\)\1""", line):
        s, i, depth, start = m.group(2), 0, 0, 0
        while i < len(s):
            if depth == 0 and s[i:i + 2] in ("{{", "}}"): i += 2; continue  # escaped braces are literal text
            if s[i] == "{":
                depth += 1
                if depth == 1: start = i
            elif s[i] == "}" and depth:
                depth -= 1
                if depth == 0 and "\\" in s[start:i]: print(n)
            i += 1
PY
)
[ -z "$bad" ] && pass "no backslash inside an f-string expression (runs on Python 3.10 and 3.11)" || fail "f-string expression with a backslash at lines: $bad"

# 2. smoke test: a three-card vault from scratch
python3 "$MESH" init "$T/v" "Smoke test" "tooling check" > /dev/null
cd "$T/v"
echo 'The response was 4.2 units at 25 degrees.' > note.txt
python3 tools/mesh.py anchor P001 note.txt > /dev/null
cat > batch.md <<'CARDS'
=== response
---
type: concept
aliases: ["Response"]
updated: 2026-01-01
---
# Response

**Definition.** The measured signal in the smoke test.

## Where it appears
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- kind:: variable
- unit:: 1

=== P001-smoke-test-note
---
type: source
status: extracted
updated: 2026-01-01
---
# Smoke test note

**What it is.** A one-line note used to check that the tooling works.

## Cards from this source
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- kind:: other
- authors:: none
- year:: 2026
- coverage:: all | full | one sentence

=== P001-001-response-is-4-2
---
type: observation
status: measured
updated: 2026-01-01
---
# The response was 4.2 units

The [[response]] was 4.2 units at 25 degrees.

## Codes
- value:: [[response]] = 4.2
- missing:: method — the note does not say how the response was measured
- anchor:: [[P001_text#^b0001]]
- loc:: "response was 4.2 units"
CARDS
python3 tools/mesh.py split batch.md | grep -q "3 cards written" && pass "split wrote 3 cards" || fail "split"
python3 tools/mesh.py build | grep -q "check: 0 errors, 0 warnings" && pass "smoke vault builds clean" || fail "smoke vault build"
[ -d sources/P001-smoke-test-note ] && [ ! -d sources/P001 ] && pass "a source folder is named after its source card" || fail "source folder name"
[ -f .brain-mesh/skills/brain-mesh/SKILL.md ] && pass "init copied the instructions into the vault" || fail "instructions not copied"
[ -f .gitignore ] && pass "init wrote a .gitignore" || fail "no .gitignore"
cp MAP.md /tmp/map1 && python3 tools/mesh.py build > /dev/null && cmp -s MAP.md /tmp/map1 && pass "a second build leaves MAP.md unchanged" || fail "MAP.md changes between builds"

# 3. checks must catch planted faults
S1=$(ls -d sources/P001*)
sed -i.bak 's/= 4.2/= 4.7/' $S1/P001-001-response-is-4-2.md
python3 tools/mesh.py check | grep -q "value 4.7 not found" && pass "a mistyped value is caught" || fail "mistyped value not caught"
mv $S1/P001-001-response-is-4-2.md.bak $S1/P001-001-response-is-4-2.md
echo "tampered" >> $S1/P001_original.txt
out="$(python3 tools/mesh.py check || true)"   # check exits non-zero when it finds errors, which is what we want here
echo "$out" | grep -q "has changed since it was registered" && pass "a changed source file is caught" || fail "changed source not caught"

# 4. the demo vault rebuilds clean, and upgrade works on it
cp -r "$ROOT/demo-vault" "$T/demo-vault"; cd "$T/demo-vault"
python3 "$MESH" upgrade . > /dev/null
python3 tools/mesh.py build | grep -q "check: 0 errors, 0 warnings" && pass "demo vault builds clean" || fail "demo vault build"
mkdir -p sources/P001 sources/P002-old-name; python3 tools/mesh.py build | grep -q "check: 0 errors, 0 warnings" && pass "empty leftover source folders are ignored" || fail "empty source folders break build"; rmdir sources/P001 sources/P002-old-name
python3 tools/mesh.py build | grep -q "0 links expanded" && pass "build is repeatable" || fail "second build changed links"
sums() { find . -type f \( -name '*.md' -o -name '*.tsv' -o -name '*.json' -o -name '*.pdf' \) | sort | xargs cksum; }
PYTHONHASHSEED=1 python3 tools/mesh.py build > /dev/null; sums > "$T/s1"
PYTHONHASHSEED=2 python3 tools/mesh.py build > /dev/null; sums > "$T/s2"
cmp -s "$T/s1" "$T/s2" && pass "builds are identical whatever the hash seed" || fail "build output depends on the run"
python3 tools/mesh.py unread P001 1 | tail -1 | grep -q "^P001: [0-9]* paragraphs, [0-9]* with a card anchored" && pass "unread reports paragraphs without a card" || fail "unread"
if python3 -c "import pymupdf" 2>/dev/null || python3 -c "import fitz" 2>/dev/null; then
  [ -f sources/P001*/P001_marked.pdf ] && pass "marked PDFs present" || fail "marked PDF missing"
else echo "skip marked-PDF check: PyMuPDF not installed"; fi
# 5. supplementary material, figure reading, uncoded numbers, missing evidence, staged concepts (1.1.0)
if python3 -c "import pymupdf" 2>/dev/null || python3 -c "import fitz" 2>/dev/null; then
python3 "$MESH" init "$T/f" "Features" "feature tests" > /dev/null; cd "$T/f"
python3 - <<'PY'
try: import pymupdf as fitz
except ImportError: import fitz
# a page with one sentence and a bar chart drawn as vectors: bars at 0.30 and 0.55 on an axis from 0 to 0.8, error bars up to 0.35 and 0.62
doc = fitz.open(); p = doc.new_page(width=400, height=400)
p.insert_text((40, 40), "The response was 0.30 for A and 0.55 for B in this test.", fontsize=9)
x0, base, top = 80, 300, 140
y = lambda v: base - (base - top) * v / 0.8
p.draw_line((x0, base), (x0, top), color=(0, 0, 0), width=0.5)
for k in range(5):
    p.draw_line((x0 - 4, y(0.2 * k)), (x0, y(0.2 * k)), color=(0, 0, 0), width=0.5)
    p.insert_text((x0 - 22, y(0.2 * k) + 2.5), f"{0.2 * k:.1f}", fontsize=7)
for i, (v, e, col) in enumerate(((0.30, 0.35, (0.2, 0.4, 0.9)), (0.55, 0.62, (0.9, 0.3, 0.2)))):
    bx = 110 + 60 * i
    p.draw_rect(fitz.Rect(bx, y(v), bx + 30, base), color=None, fill=col)
    p.draw_line((bx + 15, y(e)), (bx + 15, y(v)), color=(0, 0, 0), width=0.6)
    p.insert_text((bx + 12, base + 12), "AB"[i], fontsize=7)
p.insert_text((40, 340), "Figure 1 | Two bars.", fontsize=8)
doc.save("chart.pdf")
pix = p.get_pixmap(dpi=200, clip=fitz.Rect(50, 130, 230, 320))  # the same chart as a picture, for the pixel reader
d2 = fitz.open(); q = d2.new_page(width=400, height=400); q.insert_image(fitz.Rect(50, 130, 230, 320), pixmap=pix)
q.insert_text((40, 340), "Figure 1 | The same bars as a picture.", fontsize=8); d2.save("picture.pdf")
PY
python3 tools/mesh.py anchor P001 chart.pdf > /dev/null
printf 'dataset,value\nA,0.30\n' > values.csv
python3 tools/mesh.py anchor P001 --si values.csv | grep -q "stored P001_SI-values.csv" && grep -q "^P001_SI-values.csv " ledger/checksums.txt && pass "supplementary data file stored and sealed" || fail "supplementary data file"
python3 tools/mesh.py figure P001 1 | grep -q "grid image" && pass "figure page grid and inventory" || fail "figure grid"
python3 tools/mesh.py figure P001 1 40,120,250,330 F1 > /dev/null
python3 - <<'PY' && pass "vector figure: bars and error bars read within their reading error" || fail "vector figure reading"
import csv
rows = [r for r in csv.DictReader(l for l in open("sources/P001/P001-F1.csv") if not l.startswith("#")) if r["kind"] == "bar"]
ys, hs, e = sorted(float(r["y"]) for r in rows), sorted(float(r["y_high"]) for r in rows if r["y_high"]), max(float(r["read_error"]) for r in rows)
assert len(rows) == 2 and abs(ys[0] - 0.30) <= e + 0.002 and abs(ys[1] - 0.55) <= e + 0.002, (ys, e)
assert len(hs) == 2 and abs(hs[0] - 0.35) <= e + 0.002 and abs(hs[1] - 0.62) <= e + 0.002, (hs, e)
PY
python3 tools/mesh.py anchor P002 picture.pdf > /dev/null
python3 tools/mesh.py figure P002 1 45,125,235,325 F1 --yticks 0,0.2,0.4,0.6,0.8 > /dev/null
python3 - <<'PY' && pass "picture figure: bars read from the pixels within their reading error" || fail "picture figure reading"
import csv
rows = [r for r in csv.DictReader(l for l in open("sources/P002/P002-F1.csv") if not l.startswith("#"))]
ys, e = sorted(float(r["y"]) for r in rows), max(float(r["read_error"]) for r in rows)
assert len(rows) == 2 and abs(ys[0] - 0.30) <= 2 * e + 0.003 and abs(ys[1] - 0.55) <= 2 * e + 0.003, (ys, e)
PY
cat > batch.md <<'CARDS'
=== response
---
type: concept
aliases: ["Response"]
updated: 2026-01-01
---
# Response

**Definition.** The measured signal in the feature test.

## Where it appears
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- kind:: variable
- unit:: 1

=== P001-feature-test-chart
---
type: source
status: extracted
updated: 2026-01-01
---
# Feature test chart

**What it is.** A one-page chart used to test the tooling.

## Cards from this source
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- kind:: other
- authors:: none
- year:: 2026
- coverage:: all | full | one sentence and one figure
- coverage:: Supplementary material | full | one data file

=== P001-001-response-a-0-30
---
type: observation
status: measured
updated: 2026-01-01
---
# The response for A was 0.30

The [[response]] for A was 0.30. **Source:** test, p. 1 · [[P001.pdf#page=1|open page]]

## Codes
- value:: [[response]] = 0.30 (A)
- missing:: method — the test page does not say how the response was measured
- anchor:: [[P001_text#^b0001]]
- loc:: "The response was 0.30 for A"

=== P001-002-response-b-from-figure
---
type: observation
status: measured
updated: 2026-01-01
---
# In Figure 1 the response for B is 0.55

Read from Figure 1, the [[response]] for B is 0.55 ± 0.01. **Source:** test, p. 1 · [[P001.pdf#page=1|open page]]

## Codes
- value:: [[response]] = 0.55 ± 0.01 (B, Fig. 1, read from the vector drawing)
- via:: figure
- missing:: method — the test page does not say how the response was measured
- anchor:: F1, p1
- loc:: "Two bars"

=== P001-003-uncoded-number
---
type: observation
status: measured
updated: 2026-01-01
---
# A second reading gave 0.31

A second reading of the [[response]] for A gave 0.31, and links a [[novel-thing]]. **Source:** test, p. 1 · [[P001.pdf#page=1|open page]]

## Codes
- concepts:: [[response]], [[novel-thing]]
- missing:: method — the test page does not say how the response was measured
- anchor:: [[P001_text#^b0001]]
- loc:: "The response was 0.30 for A"

=== P001-004-unsupported-claim
---
type: claim
status: asserted
updated: 2026-01-01
---
# B responds more than A

The authors say B responds more than A, with the [[response]] as the measure. **Source:** test, p. 1 · [[P001.pdf#page=1|open page]]

## Codes
- concepts:: [[response]]
- anchor:: [[P001_text#^b0001]]
- loc:: "for B in this test"

=== P001-005-response-a-in-the-data-file
---
type: observation
status: measured
updated: 2026-01-01
---
# The supplementary data give 0.30 for A

The supplementary data file gives a [[response]] of 0.30 for A. **Source:** test, supplementary data · [[P001.pdf#page=1|open page]]

## Codes
- value:: [[response]] = 0.30 (A)
- via:: si
- missing:: method — the data file does not say how the response was measured
- anchor:: SI-values
CARDS
printf '=== novel-thing\n---\ntype: concept\naliases: ["Novel thing"]\nupdated: 2026-01-01\n---\n# Novel thing\n\n**Definition.** A concept an extraction agent proposed.\n\n## Codes\n- kind:: concept\n' > sources/P001/P001_concepts.md
python3 tools/mesh.py split batch.md > /dev/null
out="$(python3 tools/mesh.py check P001 || true)"
echo "$out" | grep -q "P001-003: the prose states result numbers" && pass "an observation with an uncoded number is flagged" || fail "uncoded number not flagged"
echo "$out" | grep -q "P001-004: claim has no '- based_on::'" && pass "a claim without its basis is flagged on the card" || fail "missing basis not flagged"
echo "$out" | grep -q "P001-001: observation has no" && fail "a recorded missing:: method was still flagged" || pass "missing:: method satisfies the check"
echo "$out" | grep -q "\[\[novel-thing\]\] is a proposed concept (P001), not yet a card" && pass "a proposed concept is a warning when checking its own source" || { echo "$out"; fail "staged concept"; }
echo "$out" | grep -q "P001-002.*matches no row" && fail "a correct figure value was flagged" || pass "a figure value within its reading error passes"
echo "$out" | grep -q "P001-005: value" && fail "a value in a supplementary data file was not found" || pass "a value is checked against a supplementary data file"
(python3 tools/mesh.py check || true) > full.txt; grep -q "\[\[novel-thing\]\] is a proposed concept" full.txt && ! grep -q "broken link \[\[novel-thing\]\]" full.txt && pass "a proposed concept is a warning, not an error, in a full check: it waits for the user" || { cat full.txt; fail "staged concept in full check"; }
python3 tools/mesh.py staged > stg.txt; grep -qE '^[0-9]+\. `novel-thing` · ' stg.txt && grep -q "P001)" stg.txt && pass "staged lists proposed concepts" || { cat stg.txt; fail "staged"; }
python3 tools/mesh.py progress P001 > prog.txt; grep -q "supplementary material: anchored" prog.txt && pass "progress reports a source's state" || fail "progress"
sed -i.bak 's/= 0.55 ± 0.01/= 0.70 ± 0.01/; s/is 0.55 ± 0.01/is 0.70 ± 0.01/' sources/P001/P001-002-response-b-from-figure.md
(python3 tools/mesh.py check P001 || true) | grep -q "P001-002: value 0.70 matches no row of P001-F1.csv" && pass "a figure value that is not in the figure is caught" || fail "wrong figure value not caught"
python3 tools/mesh.py neighbours P001 | tail -1 | grep -q "candidate links to judge" && pass "neighbours runs" || fail "neighbours"
else echo "skip feature tests: PyMuPDF not installed"; fi
# 6. housekeeping: health, impact, merge, retraction, correction, renamed cards (1.2.0)
cp -r "$ROOT/demo-vault" "$T/h"; cd "$T/h"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py health > health.txt; grep -q "^## Findings whose status no longer matches their evidence" health.txt && pass "health report" || fail "health"
python3 tools/mesh.py impact P001-003 > impact.txt; grep -q "K001" impact.txt && pass "impact finds the finding that rests on a card" || fail "impact"
S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*)
sed 's/^- id:: P001-003$/- id:: P001-012/' $S1/P001-003-*.md > $S1/P001-012-capacity-again.md
python3 tools/mesh.py merge P001-003 P001-012 > /dev/null && grep -q "^- retired:: merged into \[\[P001-003" $S1/P001-012-capacity-again.md && pass "merge retires the dropped card as a pointer" || fail "merge"
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && pass "vault builds clean after a merge" || fail "build after merge"
sed -i.bak 's/^- kind:: paper$/- kind:: paper\n- retracted:: 2026-11-21 test retraction/' $S2/P002-garcia-*.md
out="$(python3 tools/mesh.py check || true)"
echo "$out" | grep -q "X001: rests on P002, which is retracted" && pass "a card resting on a retracted source is flagged" || fail "retraction dependant"
echo "$out" | grep -q "P002: retracted, but the prose does not say so" && pass "an unannounced retraction is flagged" || fail "retraction prose"
python3 tools/mesh.py health > health.txt; grep -q "^  P002 .*dependants to review" health.txt && pass "health lists the retraction" || fail "health retraction"
for c in $(echo "$out" | sed -n 's/^warn  \([A-Za-z0-9-]*\): rests on P002.*/\1/p'); do f=$(find . \( -name "$c-*.md" -o -name "$c.md" \) -not -path "./.brain-mesh/*" | head -1); sed -i.bak 's/^## Codes$/## Codes\n- retraction_checked:: P002 — reviewed in the test/' "$f"; done
sed -i.bak '0,/^# /s/^# .*$/&\n\n**Retracted** in this test./' $S2/P002-garcia-*.md
(python3 tools/mesh.py check || true) | grep -q "retract" && fail "retraction warnings remain after review" || pass "retraction_checked clears the warnings"
python3 - <<'PY'
try: import pymupdf as fitz
except ImportError: import fitz
for k, txt in ((1, "Correction: the binding capacity at 45 degrees in water was 1.4, not 1.3 as printed."), (2, "Second correction: the film thickness rose by 17 percent, not 18 percent.")):
    d = fitz.open(); d.new_page().insert_text((72, 72), txt, fontsize=10); d.save(f"corr{k}.pdf")
PY
python3 tools/mesh.py anchor P001 --correction corr1.pdf > /dev/null && grep -q "1.4, not 1.3 as printed. ^c0001" $S1/P001_correction_text.md && grep -q "^P001_correction.pdf " ledger/checksums.txt && pass "a correction is registered, sealed and anchored" || fail "correction"
python3 tools/mesh.py anchor P001 --correction corr2.pdf > /dev/null && grep -q "1.4, not 1.3 as printed. ^c0001" $S1/P001_correction_text.md && grep -q "17 percent, not 18 percent. ^c0002" $S1/P001_correction_text.md && pass "a second correction is appended without moving earlier anchors" || fail "second correction"
f=$(ls $S1/P001-004-*.md); sed -i.bak 's/^## Codes$/## Codes\n- corrected:: 2026-11-21 — the value was misprinted in the paper/' "$f"
(python3 tools/mesh.py check || true) | grep -q "P001-004: corrected, but no anchor points into" && pass "a corrected card must cite the correction" || fail "corrected without anchor"
sed -i.bak 's/^- anchor:: \(.*\)$/- anchor:: \1, [[P001_correction_text#^c0001]]/' "$f"
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && [ -f $S1/P001_correction_marked.pdf ] && pass "the correction is marked and the vault builds clean" || fail "correction build"
old=$(basename $S1/P001-005-*.md .md); mv $S1/$old.md $S1/thickness-note.md
grep -rl "\[\[$old" --include=*.md . | grep -v "_text.md" | xargs sed -i.bak "s/\[\[$old/[[thickness-note/g"
mv concepts/water.md "concepts/Water solvent.md"; grep -rl "\[\[water[]|#]" --include=*.md . | grep -v "_text.md" | xargs sed -i.bak 's/\[\[water\([]|#]\)/[[Water solvent\1/g'
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && [ -f $S1/P001-005-thickness-note.md ] && [ -f concepts/water.md ] && grep -qi '"water solvent"' concepts/water.md && ! grep -rq "\[\[thickness-note\|\[\[Water solvent" --include=*.md concepts sources gaps findings && pass "renamed cards get their ids back and links follow" || fail "rename repair"
# 7. equations in LaTeX (1.3.0)
if python3 -c "import pymupdf" 2>/dev/null || python3 -c "import fitz" 2>/dev/null; then
python3 "$MESH" init "$T/e" "Equations" "equation tests" > /dev/null; cd "$T/e"
python3 - <<'PY'
try: import pymupdf as fitz
except ImportError: import fitz
d = fitz.open(); p = d.new_page(width=400, height=300)
p.insert_text((40, 50), "The distance between two odorants is the Euclidean distance in descriptor space.", fontsize=9)
p.insert_text((120, 90), "d = sqrt( sum (x_i - y_i)^2 )", fontsize=11)
p.insert_text((330, 90), "(1)", fontsize=11)
p.insert_text((40, 130), "Here x and y are the descriptor vectors of the two odorants.", fontsize=9)
d.save("eq.pdf")
PY
python3 tools/mesh.py anchor P001 eq.pdf > /dev/null
python3 tools/mesh.py equations P001 > eqs.txt; grep -q "numbered (1)" eqs.txt && pass "equations finds a numbered equation" || fail "equations"
python3 tools/mesh.py figure P001 1 110,74,360,98 eq1 > /dev/null; { [ -f sources/P001/P001-eq1.webp ] || [ -f sources/P001/P001-eq1.png ]; } && pass "an equation is cropped as an image" || fail "equation crop"
cat > batch.md <<'CARDS'
=== odorant-distance
---
type: concept
aliases: ["Odorant distance"]
updated: 2026-01-01
---
# Odorant distance

**Definition.** Distance between two odorants in a descriptor space.

## Where it appears
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- kind:: variable
- unit:: 1

=== P001-equation-test
---
type: source
status: extracted
updated: 2026-01-01
---
# Equation test

**What it is.** A one-page note with one equation.

## Cards from this source
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- kind:: other
- authors:: none
- year:: 2026
- coverage:: all | full | one equation
- coverage:: Supplementary material | none | none

=== P001-001-euclidean-distance
---
type: model
status: reported
updated: 2026-01-01
---
# The distance between two odorants is Euclidean distance in descriptor space

The [[odorant-distance]] between odorants with descriptor vectors $x$ and $y$ is

$$d = \sqrt{\sum_i (x_i - y_i)^2}$$

![[P001-eq1.png]]

**Source:** test, p. 1 · [[P001.pdf#page=1|open page]]

## Codes
- equation:: d = \sqrt{\sum_i (x_i - y_i)^2} (eq. 1)
- concepts:: [[odorant-distance]]
- anchor:: eq1, p1
- loc:: "the Euclidean distance in descriptor space"
CARDS
python3 tools/mesh.py split batch.md > /dev/null
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && pass "a card with an equation builds clean" || { cat build.txt; fail "equation card"; }
f=$(ls sources/P001*/P001-001-*.md); sed -i.bak 's/^\$\$d = .*\$\$$/$$d = \\sqrt{\\sum_i (x_i + y_i)^2}$$/' "$f"
(python3 tools/mesh.py check || true) | grep -q "P001-001: the equation in Codes is not displayed in the prose" && pass "prose and Codes disagreeing on an equation is caught" || fail "equation mismatch"
if python3 -c "import matplotlib" 2>/dev/null; then
  mv "$f.bak" "$f"; python3 tools/mesh.py latex P001-001 | grep -q "compare the transcription" && pass "latex renders an equation beside the original" || fail "latex render"
fi
else echo "skip equation tests: PyMuPDF not installed"; fi
# 8. where new evidence goes: scoped findings, disagreements, placement, grading history (1.4.0)
cp -r "$ROOT/demo-vault" "$T/k"; cd "$T/k"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*); S3=$(ls -d sources/P003*)
grep -q "^- graded:: .* probable — " findings/K001-*.md && pass "findings carry a grading history" || fail "grading history"
python3 tools/mesh.py place P003-004 > place.txt; grep -q "OUTSIDE the finding's scope (solvent = acetonitrile" place.txt && pass "place sends out-of-scope evidence to a sibling finding" || fail "place outside scope"
python3 tools/mesh.py place P003-001 > place.txt; grep -q "already cited here" place.txt && pass "place knows what a finding already cites" || fail "place cited"
sed -i.bak 's/^- support:: \(.*\)$/- support:: \1, [[P002-002]]/' findings/K001-*.md
(python3 tools/mesh.py check || true) | grep -q "K001: cites P002-002, which lies outside the finding's scope" && pass "a finding citing evidence outside its scope is flagged" || fail "scope check"
mv findings/K001-*.md.bak /tmp/k001.bak; f=$(ls findings/K001-*.md); cp /tmp/k001.bak "$f"
g=$(ls $S3/P003-001-*.md); sed -i.bak 's/= 4.0 ± 0.3/= 2.0 ± 0.3/; s/was 4.0 ± 0.3/was 2.0 ± 0.3/' "$g"
(python3 tools/mesh.py check || true) | grep -q "K001: cites P00[13]-00[13] (.*) and P00[13]-00[13] (.*) as support, but they measure the same quantity" && pass "supporting evidence that disagrees beyond error is flagged" || fail "disagreement check"
mv "$g.bak" "$g"
sed -i.bak 's/^status: probable$/status: established/' "$f"
(python3 tools/mesh.py check || true) | grep -q "K001: status is established but its last 'graded::' line says probable" && pass "a status change without a graded:: line is flagged" || fail "graded check"
sed -i.bak 's/^\(- graded:: .* probable — .*\)$/\1\n- graded:: 2026-11-21 established — a third independent source replicates it/' "$f"
(python3 tools/mesh.py check || true) | grep -q "K001: status is" && fail "graded:: line not accepted" || pass "a graded:: line records the change"
# 9. references: extraction in two styles, shared reference cards, works in the brain, BibTeX, reading queue (1.5.0)
cp -r "$ROOT/demo-vault" "$T/r"; cd "$T/r"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*)
sed -i.bak 's/which we could not explain\. ^b0004$/which we could not explain (3). ^b0004/' $S1/P001_text.md
cat >> $S1/P001_text.md <<'TXT'

Hydrogels swell when heated (1, 2). ^b0006

References ^b0007

1. Lee, K. & Park, J. Hydrogel swelling scales with temperature. J. Appl. Polym. Sci. 98, 101–109 (2015). ^b0008

2. Garcia, C. & Chen, D. Binding retained in acetonitrile. Polymer Sensing Letters 4, 55–60 (2023). ^b0009

3. Novak, P. Thermal ageing of imprinted polymers. Eur. Polym. J. 41, 230–238 (2005). ^b0010

4. de Vries, M. et al. Cavity collapse in imprinted films. Macromolecules 50, 1–9 (2017). ^b0011
TXT
cat >> $S2/P002_text.md <<'TXT'

Thermal ageing of imprinted films is known (1) and hydrogels swell (2). We tested 3 films (3). ^b0006

REFERENCES AND NOTES ^b0007

1. P. Novak, Eur. Polym. J. 41, 230–238 (2005). ^b0008

2. K. Lee, J. Park, J. Appl. Polym. Sci. 98, 101–109 (2015). ^b0009

3. G. Branwen, The scaling hypothesis (2020); https://gwern. net/scaling-hypothesis. ^b0010
TXT
python3 tools/mesh.py refs P001 > refs.txt; grep -q "P001: 4 references" refs.txt && pass "refs splits a Nature-style list" || { cat refs.txt; fail "refs P001"; }
grep -q "^- authors:: de Vries, M.; others$" $S1/P001_refs.md && grep -q "^- journal:: J. Appl. Polym. Sci.$" $S1/P001_refs.md && grep -q "^- pages:: 101--109$" $S1/P001_refs.md && pass "Nature-style fields: particles, et al., abbreviated journals, page ranges" || { cat $S1/P001_refs.md; fail "Nature fields"; }
grep -A9 "^## 3$" $S1/P001_refs.md | grep -q "^- cited_at:: b0004$" && pass "refs finds the paragraph that cites a reference" || fail "cited_at"
python3 tools/mesh.py refs P002 > refs.txt; grep -q "P002: 3 references" refs.txt && pass "refs splits a Science-style list" || { cat refs.txt; fail "refs P002"; }
grep -q "^- authors:: Novak, P.$" $S2/P002_refs.md && grep -q "^- url:: https://gwern.net/scaling-hypothesis$" $S2/P002_refs.md && pass "Science-style fields, and a link broken across lines rejoined" || { cat $S2/P002_refs.md; fail "Science fields"; }
(python3 tools/mesh.py check || true) | grep -q "P001: its references are extracted (P001_refs.md) but not yet turned into reference cards" && pass "check asks for cite after refs" || fail "refs not cited"
python3 tools/mesh.py refs P001 > /dev/null 2>&1 && fail "refs overwrote a checked list without --force" || pass "refs keeps a checked list unless --force"
python3 tools/mesh.py cite P001 | grep -q "4 new reference cards" && python3 tools/mesh.py cite P002 | grep -q "1 new reference cards, 2 references matched" && pass "a work cited by two sources gets one reference card" || fail "cite dedupe"
python3 tools/mesh.py cite P002 | grep -q "0 new reference cards, 3 references matched" && [ "$(ls references/R*-branwen-* | wc -l)" -eq 1 ] && pass "cite run again finds the card it made for a work with no DOI, volume or long title" || { ls references; fail "cite rerun duplicates (issue #20)"; }
grep -q "^status: held" references/R0002-garcia-2023-*.md && grep -q "^- held:: \[\[P002\]\]" references/R0002-*.md && pass "a cited work already in the brain is marked held" || fail "held"
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && pass "a vault with reference cards builds clean" || { cat build.txt; fail "build refs"; }
python3 tools/mesh.py find novak > f.txt 2>&1 && grep -q "^R0003" f.txt && pass "find lists reference cards among its hits" || { cat f.txt; fail "find references"; }
grep -q "^@article{novak2005thermal," references/library.bib && grep -q "^@article{P001," references/library.bib && grep -q "^@misc{branwen2020scaling," $S2/P002_refs.bib && pass "BibTeX for each source and for the library" || fail "bibtex"
grep -q "pages = {230--238}" $S2/P002_refs.bib && grep -q "author = {Smith, A. and Jones, B.}" references/library.bib && pass "BibTeX names and page ranges are well formed" || fail "bibtex fields"
grep -q '^```bibtex$' references/R0003-novak-*.md && grep -q "as ref 3, cited at \[\[P001_text#^b0004|b0004\]\]" references/R0003-novak-*.md && pass "a reference card shows its BibTeX and where it is cited" || fail "reference card"
grep -q "^\*\*References (4)\*\* \[\[R0001-" $S1/P001-smith-*.md && pass "a source card lists its references" || fail "source references"
q=ledger/reading-queue.md
sed -n '/^### ★/,/^### Cited where/p' $q | grep -q "★ \[\[R0003-novak.*research gap \[\[G002-" && pass "the queue stars a work cited where a research gap rests" || { cat $q; fail "queue star"; }
sed -n '/^### Cited by more than one/,$p' $q | grep -q "R0001-lee-2015.*cited by P001 ref 1 (1×), P002 ref 2 (1×)" && pass "the queue lists works cited by more than one source" || { cat $q; fail "queue multi"; }
grep -q "R0002-garcia" $q && fail "a work already in the brain is still queued" || pass "works in the brain are left out of the queue"
for y in 1985 2023; do printf -- '---\ntype: reference\nstatus: not-held\nupdated: 2026-11-21\n---\n# Aged (%s) A work cited where a research gap rests\n\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: R009%s\n- authors:: Aged, A.\n- year:: %s\n- title:: A work from %s\n- journal:: J. Test.\n- kind:: article\n- cited_by:: [[P001]] ref 9%s — b0004\n' "$y" "${y: -1}" "$y" "$y" "${y: -1}" > "references/R009${y: -1}-aged-$y-work.md"; done
python3 tools/mesh.py build > /dev/null; s=$(sed -n '/^### ★/,/^### Cited where/p' $q); n3=$(echo "$s" | grep -n "R0093-" | cut -d: -f1); n5=$(echo "$s" | grep -n "R0095-" | cut -d: -f1)
[ -n "$n3" ] && [ -n "$n5" ] && [ "$n3" -lt "$n5" ] && echo "$s" | grep -q "R0093-.*(2023)" && pass "the queue ranks a recent work above an old one cited the same way, and shows years" || { echo "$s"; fail "queue recency"; }
sed -i 's/^- kind:: article$/- kind:: article\n- foundational:: the classic statement of the method/' references/R0095-*.md; python3 tools/mesh.py build > /dev/null
s=$(sed -n '/^### ★/,/^### Cited where/p' $q); n3=$(echo "$s" | grep -n "R0093-" | cut -d: -f1); n5=$(echo "$s" | grep -n "R0095-" | cut -d: -f1)
[ "$n5" -lt "$n3" ] && echo "$s" | grep -q "R0095-.*⌛ foundational" && pass "an old work marked foundational keeps full weight and is marked ⌛" || { echo "$s"; fail "queue foundational"; }
rm references/R0093-*.md references/R0095-*.md; python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py discover genealogy > g.txt; grep -q "R0001 .* is cited by P001, P002 and is not in the brain" g.txt && pass "discover genealogy finds a work two sources lean on that is not in the brain" || { cat g.txt; fail "genealogy"; }
python3 tools/mesh.py build > /dev/null; cp -r . ../r2; python3 tools/mesh.py build > /dev/null; diff -r -q . ../r2 -x index > /dev/null && pass "building twice changes nothing" || { diff -r -q . ../r2 | head; fail "build not idempotent"; }
sed -i.bak 's/^status: not-held$/status: skip/' references/R0003-novak-*.md; python3 tools/mesh.py build > /dev/null
grep -q "R0003-novak" $q && fail "a skipped work is still queued" || pass "status skip drops a work from the queue"
S3=$(ls -d sources/P003*)  # P003 cites none of these works: a source is never taken for a work it cites (issue #147)
sed -i.bak 's/^- authors:: own group$/- authors:: Lee K; Park J/; s/^- year:: 2026$/- year:: 2015\n- venue:: J. Appl. Polym. Sci. 98, 101-109/' $S3/P003-own-*.md
python3 tools/mesh.py build > build.txt; grep -q "R0001 is now a source in the brain (P003): marked held" build.txt && grep -q "^status: held" references/R0001-*.md && pass "a queued work that becomes a source is marked held at the next build" || fail "auto held"
cp references/R0004-*.md references/R0099-devries-copy.md; sed -i 's/^- id:: R0004$/- id:: R0099/' references/R0099-devries-copy.md
(python3 tools/mesh.py check || true) | grep -q "R0099 and R0004 look like the same work\|R0004 and R0099 look like the same work" && pass "check spots two reference cards for one work" || fail "reference dupes"
python3 tools/mesh.py merge R0004 R0099 > /dev/null && grep -q "^- retired:: merged into" references/R0099-*.md && python3 tools/mesh.py build > build.txt && grep -q "check: 0 errors" build.txt && pass "merge retires a duplicate reference card" || { cat build.txt; fail "reference merge"; }
cp references/R0004-*.md references/R0098-devries-again.md; sed -i 's/^- id:: R0004$/- id:: R0098/' references/R0098-devries-again.md
f123=$(ls $S1/P001-0*.md | head -1); cp "$f123" ../f123.bak
sed -i "0,/^- id:: \(P001-[0-9]*\)$/s//- id:: \1\n- cites:: [[R0098]] — the same work as [[R0098|De Vries]]/" "$f123"
python3 tools/mesh.py merge R0004 R0098 > /dev/null && grep -q "^- cites:: \[\[R0004-[^]|]*\]\] — the same work as \[\[R0004-[^]|]*|De Vries\]\]$" "$f123" && pass "merge redirects links by bare id, with or without an alias (issue #123)" || { grep -n "R009" "$f123"; fail "merge bare ids"; }
cp ../f123.bak "$f123"; rm references/R0098-*.md; python3 tools/mesh.py build > /dev/null
cp references/R0004-*.md references/R0097-devries-late.md; sed -i 's/^- id:: R0004$/- id:: R0097/' references/R0097-devries-late.md
python3 tools/mesh.py merge R0004 R0097 > /dev/null; cp "$f123" ../f140.bak
sed -i "0,/^- id:: \(P001-[0-9]*\)$/s//- id:: \1\n- cites:: [[R0097-devries-late]] — written after the merge/" "$f123"
(python3 tools/mesh.py check || true) | grep -q "links R0097, a reference card retired by merge into R0004" && pass "check warns about a link to a reference card that merge retired (issue #140)" || fail "check: link to a merged-away reference"
python3 tools/mesh.py build > build.txt; grep -q "^- cites:: \[\[R0004-[^]|]*\]\] — written after the merge$" "$f123" && ! grep -q "R0097" "$f123" && grep -q "^1 links to 1 reference cards retired by merge redirected" build.txt && pass "build redirects a link written after a merge to the kept reference card (issue #140)" || { grep -n "R00" "$f123"; head build.txt; fail "build: redirect a merged-away reference"; }
(python3 tools/mesh.py check || true) | grep -q "links R0097" && fail "check still warns after the redirect" || pass "after the redirect, check no longer warns (issue #140)"
cp ../f140.bak "$f123"; rm references/R0097-*.md; python3 tools/mesh.py build > /dev/null
# 10. claims cards, review of gaps and tensions, data sets and code, citations in cards, remove, sync, CLAUDE.md (1.6.0)
cp -r "$ROOT/demo-vault" "$T/c"; cd "$T/c"; cp "$MESH" tools/mesh.py; rm -f data-sets/D050-*; sed -i "/^- needs_of_data::/d" hypotheses/H001-*.md; sed -i "/^- tested_on::/d" sources/P003-*/P003-040-*.md  # 2.2.0: the demo's data set; this section numbers data sets from D001
S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*)
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && pass "the demo vault, with claims cards and review decisions, builds clean" || { cat build.txt; fail "demo 1.6.0"; }
grep -q "^\*\*Claims\*\* (1 main, 2 sub): \[\[P001-claims|" $S1/P001-smith-*.md && pass "a source card links its claims card" || fail "source claims link"
grep -q "^- main_claim_of:: \[\[P001-claims|" findings/K001-*.md && grep -q "^- sub_claim_of:: \[\[P001-claims|" $S1/P001-003-*.md && pass "claims are mirrored on the findings and evidence they link" || fail "claims mirror"
cp $S1/P001-claims.md /tmp/claims.bak
for k in 3 4 5 6; do echo "- sub_claim:: Another sub-claim of this paper number $k — [[P001-003]]; no finding yet" >> $S1/P001-claims.md; done
(python3 tools/mesh.py check || true) > chk.txt; grep -q "P001-claims: at most five sub-claims (has 6)" chk.txt && pass "more than five sub-claims is an error" || fail "sub-claim limit"
cp /tmp/claims.bak $S1/P001-claims.md
sed -i 's/^\(- sub_claim:: Binding capacity falls .*\) — \[\[\(P001-003[^]]*\)\]\]/\1 — [[P002-002]], [[\2]]/' $S1/P001-claims.md
(python3 tools/mesh.py check || true) > chk.txt; grep -q "P001-claims: sub-claim 1 links evidence of another source (P002-002)" chk.txt && pass "a claims card may only link its own source's evidence" || { cat chk.txt; fail "claims own source"; }
cp /tmp/claims.bak $S1/P001-claims.md
sed -i 's/feeds \[\[G002\([^]]*\)\]\]$/feeds [[K001]]/' $S1/P001-claims.md
(python3 tools/mesh.py check || true) > chk.txt; grep -q "P001-claims: sub-claim 2 links K001, which cites none of the evidence the claim links (P001-005)" chk.txt && pass "a claim linked to a finding that does not cite its evidence is flagged" || { cat chk.txt; fail "claims cross-link"; }
cp /tmp/claims.bak $S1/P001-claims.md
mv $S2/P002-claims.md /tmp/p2claims.md; (python3 tools/mesh.py check || true) > chk.txt; grep -q "P002: no claims card" chk.txt && pass "an integrated paper without a claims card is flagged" || fail "claims required"; mv /tmp/p2claims.md $S2/P002-claims.md
g=$(ls gaps/G002-*.md); sed -i.bak '/^- reviewed:: .* P002 — /d' "$g"
(python3 tools/mesh.py check || true) > chk.txt; grep -q "G002: P002 bears on this gap (P002-0[0-9][0-9] shares its concepts" chk.txt && pass "a gap a new paper bears on needs a recorded decision" || { cat chk.txt; fail "review due"; }
python3 tools/mesh.py place P002 > place.txt; grep -q "^  G002 " place.txt && grep -q "Decisions to record (1)" place.txt && pass "place lists the decisions to record" || { cat place.txt; fail "place decisions"; }
mv "$g.bak" "$g"
x=$(ls tensions/X001-*.md); sed -i.bak 's/^status: explained$/status: resolved/; s/^\(- graded:: .* explained — .*\)$/\1\n- graded:: 2026-11-21 resolved — settled by the own results/' "$x"
(python3 tools/mesh.py check || true) > chk.txt; grep -q "X001: resolved, but no '- resolved_by::'" chk.txt && grep -q "H001: explains X001, which is now resolved" chk.txt && pass "resolving a tension needs resolved_by and flags the hypotheses explaining it" || { grep X001 chk.txt; grep H001 chk.txt; fail "tension resolution"; }
mv "$x.bak" "$x"
python3 tools/mesh.py id D | grep -q "^D001$" && python3 tools/mesh.py id C | grep -q "^C001$" && pass "id gives data-set and code ids" || fail "id D C"
python3 tools/mesh.py id P | grep -q "^P004$" && pass "id P counts source folders named after their cards" || fail "id P with renamed source folders"
cat > data-sets/D001-batch-rebinding-results.md <<'CARD'
---
type: dataset
status: on-request
updated: 2026-11-21
---
# Batch rebinding capacities of imprinted films in water at three temperatures

**What it is.** Binding capacities for [[analyte-x]] measured by batch rebinding on imprinted films in [[water]] at 25, 35 and 45 °C, three films each.

## Codes
- id:: D001
- name:: Smith batch rebinding data
- size:: 9 films, 3 temperatures
- access:: from the authors on request
- concepts:: [[binding-capacity]], [[temperature]]
- used_by:: [[P001]] — the measurements behind its capacity results
CARD
cat > code/C001-rebind-fit.md <<'CARD'
---
type: code
status: open
updated: 2026-11-21
---
# rebind-fit fits binding isotherms to batch rebinding data

**What it does.** Short.

## Codes
- id:: C001
- name:: rebind-fit
- repo:: https://github.com/example/rebind-fit
- concepts:: [[binding-capacity]]
- used_by:: [[P001]] — fitted the capacities
- uses_data:: [[D001]] — its input
CARD
sed -i 's/^- anchor:: \(.*\)$/- anchor:: \1\n- uses_data:: [[D001]] — the measurements/' $S1/P001-004-*.md
python3 tools/mesh.py build > build.txt
grep -q "^\*\*Data sets (1)\*\*" $S1/P001-smith-*.md && grep -q "^\*\*Code (1)\*\*" $S1/P001-smith-*.md && pass "a source card lists the data sets and code it uses" || fail "source data and code"
grep -q "^- data_for:: \[\[P001-004-" data-sets/D001-*.md && grep -q "^- data_for:: \[\[C001-" data-sets/D001-*.md && pass "a data-set card shows what uses it" || fail "dataset linked from"
grep -q "C001: the summary is too thin" build.txt && pass "a code card needs a README-like summary" || fail "code summary"
sed -i 's/^\*\*What it does\.\*\* Short\.$/**What it does.** rebind-fit reads a table of batch rebinding measurements, one row per film, temperature and analyte concentration, fits Langmuir and Freundlich isotherms to each film, and writes the fitted binding capacities with their standard errors to a CSV file and a plot per film. It is a small Python package with a command-line entry point and no other dependencies than NumPy and SciPy. The study used it to turn its raw rebinding curves into the capacities it reports./' code/C001-*.md
sed -i 's/^- used_by:: \[\[P001[^]]*\]\]/- used_by:: [[K001]]/' data-sets/D001-*.md; (python3 tools/mesh.py check || true) > chk.txt
grep -q "D001: 'used_by::' links studies" chk.txt && pass "used_by:: must link a study" || fail "used_by target"
sed -i 's/^- used_by:: \[\[K001[^]]*\]\]/- used_by:: [[P001]]/' data-sets/D001-*.md
cp data-sets/D001-*.md data-sets/D002-copy.md; sed -i 's/^- id:: D001$/- id:: D002/' data-sets/D002-copy.md
(python3 tools/mesh.py check || true) | grep -q "D002 and D001 look like the same data set\|D001 and D002 look like the same data set" && pass "two cards for one data set are flagged" || fail "dataset dupes"
rm data-sets/D002-copy.md
c=concepts/swelling.md; sed -i 's/^\(\*\*Definition\.\*\*.*\)$/\1 Hydrogels are the classic case ([[R0001|Lee \& Park 2015]])./' $c
echo '---
type: reference
status: not-held
updated: 2026-11-21
---
# Lee & Park (2015) Hydrogel swelling scales with temperature

<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- id:: R0001
- authors:: Lee, K.; Park, J.
- year:: 2015
- title:: Hydrogel swelling scales with temperature
- journal:: J. Appl. Polym. Sci.
- volume:: 98
- pages:: 101--109
- kind:: article
- cited_by:: [[P001]] ref 1 — b0005' > references/R0001-lee-2015-hydrogel-swelling.md
(python3 tools/mesh.py check || true) | grep -q "swelling: cites R0001 in the prose but not in Codes" && pass "a citation in the prose needs a cites:: line" || fail "prose cites"
sed -i 's/^- id:: swelling$/- id:: swelling\n- cites:: [[R0001]] — swelling scales with temperature in hydrogels/' $c
grep -q "^- id:: swelling" $c || sed -i 's/^## Codes$/## Codes\n- cites:: [[R0001]] — swelling scales with temperature in hydrogels/' $c
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && grep -q "^\*\*Cited in the brain's cards\*\*" references/R0001-*.md && grep -q "\[\[swelling|" references/R0001-*.md && pass "a reference card lists the cards that cite it" || { cat build.txt; fail "cited in"; }
grep -q "^\*\*Key references\*\*" concepts/swelling.md && grep -q "R0001-lee-2015-hydrogel-swelling|.*cited in this card" concepts/swelling.md && pass "a concept card lists its key references" || { sed -n '/AUTO:START/,/AUTO:END/p' concepts/swelling.md; fail "key references"; }
sed -i 's/^- cites:: \[\[R0001[^]]*\]\]/- cites:: [[water]]/' $c; (python3 tools/mesh.py check || true) | grep -q "swelling: 'cites::' links a reference card" && pass "cites:: must link a reference or a source" || fail "cites target"
sed -i 's/^- cites:: \[\[water\]\]/- cites:: [[R0001]]/' $c
python3 tools/mesh.py remove C001 > rm.txt 2>&1 && fail "remove deleted a card that others link to" || grep -q "Retire it instead" rm.txt && pass "remove refuses while other cards link to a card" || { cat rm.txt; fail "remove refuse"; }
python3 tools/mesh.py remove D001 --force --why "test" > rm.txt && [ ! -e data-sets/D001-batch-rebinding-results.md ] && ! grep -q "D001" $S1/P001-004-*.md && grep -q "^- 2026-.* D001 D001-batch-rebinding-results — test" ledger/removed.md && pass "remove --force deletes a card and unlinks it everywhere" || { cat rm.txt; fail "remove force"; }
python3 tools/mesh.py id D | grep -q "^D002$" && pass "a removed id is never reused" || fail "removed id reused"
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && pass "the vault builds clean after a removal" || { cat build.txt; fail "build after remove"; }
grep -q "brain-mesh-access/SKILL.md" CLAUDE.md && pass "the vault has a CLAUDE.md for local agents" || fail "CLAUDE.md"
echo "My own note for agents." >> CLAUDE.md; python3 "$MESH" upgrade . > /dev/null; grep -q "My own note for agents." CLAUDE.md && [ "$(grep -c 'brain-mesh:start' CLAUDE.md)" = 1 ] && pass "upgrade refreshes CLAUDE.md and keeps the user's own text" || fail "CLAUDE.md upgrade"
python3 tools/mesh.py mentions P002 > men.txt; grep -q "^## Data sets" men.txt && grep -q "^## Code and software" men.txt && pass "mentions lists where a paper names data and code" || { cat men.txt; fail "mentions"; }
# 108. mentions matches a name as whole words, so a one-letter alias no longer matches every paragraph
OUT=$(MESH_DIR="$ROOT/tools" python3 - <<'PY'
import os, sys
sys.path.insert(0, os.environ["MESH_DIR"])
import mesh
print("one letter", mesh.mention_name_rx("R"))
print("acronym own case", bool(mesh.mention_name_rx("PAST").search("the analyses were run in PAST 3.0")))
print("acronym other case", bool(mesh.mention_name_rx("PAST").search("as in the past, the curves were fitted by eye")))
print("whole words", bool(mesh.mention_name_rx("Prism").search("plotted in Prismatic colours")))
print("any case", bool(mesh.mention_name_rx("RStudio").search("run from rstudio on a laptop")))
print("hyphen kept", bool(mesh.mention_name_rx("rebind-fit").search("fitted with rebind-fit, version 2")))
PY
)
echo "$OUT" | grep -q "^one letter None$" && echo "$OUT" | grep -q "^acronym own case True$" && echo "$OUT" | grep -q "^acronym other case False$" && echo "$OUT" | grep -q "^whole words False$" && echo "$OUT" | grep -q "^any case True$" && echo "$OUT" | grep -q "^hyphen kept True$" && pass "mentions: a name matches as whole words, an acronym only in its own case, a one-letter alias not at all" || { echo "$OUT"; fail "mention_name_rx"; }
sed -i '2i aliases: ["R", "PAST"]' code/C001-rebind-fit.md
python3 tools/mesh.py mentions P002 > men2.txt; ! grep -q "already in the brain: C001" men2.txt && pass "mentions no longer answers every paragraph with the card whose alias is one letter" || { cat men2.txt; fail "mentions one-letter alias"; }
sed -i '2d' code/C001-rebind-fit.md
# 112. the scan's word-stem rule never cuts a name below seven letters
OUT=$(MESH_DIR="$ROOT/tools" python3 - <<'PY'
import os, sys
sys.path.insert(0, os.environ["MESH_DIR"])
import mesh
class C:
    def __init__(self, cid, title): self.id, self.title, self.fm = cid, title, {}
    def get(self, k, d=None): return None
rx = lambda cid, title: mesh.concept_rx(C(cid, title), deep=True)[0]
b = rx("biophase", "Biophase")
print("own plural", bool(b.search("two biophases were fitted")))
print("other word", bool(b.search("Biophysical Journal 88, 507")))
print("other word 2", bool(b.search("Department of Medical Biophysics")))
g = rx("glomerulus", "Glomerulus")
print("long name still stems", bool(g.search("the glomerular layer")))
PY
)
echo "$OUT" | grep -q "^own plural True$" && echo "$OUT" | grep -q "^other word False$" && echo "$OUT" | grep -q "^other word 2 False$" && echo "$OUT" | grep -q "^long name still stems True$" && pass "scan: a word stem keeps seven letters, so biophase does not find Biophysical" || { echo "$OUT"; fail "scan stem floor"; }
# 114. an embedded figure's filename is not read for result numbers
OUT=$(MESH_DIR="$ROOT/tools" python3 - <<'PY'
import os, sys
sys.path.insert(0, os.environ["MESH_DIR"])
import mesh
print("embed alone", mesh.result_numbers("The cell fired. ![[P092-F3.webp]]"))
print("embed beside a result", mesh.result_numbers("The cell fired at 42 Hz. ![[P092-F3.webp]]"))
print("equation still dropped", mesh.result_numbers("Threshold was 2.5 ppb. $E = h\\nu$ ![[P012-F1.webp]]"))
print("figure reference still dropped", mesh.result_numbers("Fig. 3 shows 17 of the 20 receptors."))
PY
)
echo "$OUT" | grep -q "^embed alone \[\]$" && echo "$OUT" | grep -q "^embed beside a result \['42'\]$" && echo "$OUT" | grep -q "^equation still dropped \['2.5'\]$" && echo "$OUT" | grep -q "^figure reference still dropped \['17', '20'\]$" && pass "result numbers: an embedded figure's filename digits are not a result" || { echo "$OUT"; fail "figure embed in result_numbers"; }
# 116. an 'updated:' that is not a date is caught, not read as one
u=$(ls sources/P002*/P002-0*.md | head -1)
sed -i.bak 's/^updated: .*/updated: 2026-12-064/' "$u"
(python3 tools/mesh.py check || true) | grep -q "'updated: 2026-12-064' is not a date" && pass "check sees an 'updated:' that is not a date" || { grep -n '^updated' "$u"; fail "updated date not checked"; }
mv "$u.bak" "$u"
(python3 tools/mesh.py check || true) | grep -q "is not a date" && fail "a well-formed date is reported as bad" || pass "a well-formed date is left alone"
if command -v git > /dev/null; then
  git init -q --bare "$T/remote.git"; git init -q -b main . ; git config user.email t@t; git config user.name t; git remote add origin "$T/remote.git"
  git add -A > /dev/null; git commit -qm init; git push -q -u origin main 2> /dev/null
  echo "- [stated] a note" > notes.md; python3 tools/mesh.py sync "test sync" > sync.txt && grep -q "and pushed" sync.txt && [ "$(git -C "$T/remote.git" log main -1 --format=%s)" = "test sync" ] && pass "sync builds, commits and pushes" || { cat sync.txt; fail "sync"; }
  python3 tools/mesh.py sync > sync.txt; grep -q "up to date" sync.txt && pass "sync with nothing new does nothing" || { cat sync.txt; fail "sync idle"; }
  echo "- [stated] another note" >> notes.md; python3 tools/mesh.py build > /dev/null; git add -A; git commit -qm "committed by hand"
  python3 tools/mesh.py sync > "$T/sync4.txt" 2>&1; grep -q "pushed 1 local commit" "$T/sync4.txt" && [ "$(git -C "$T/remote.git" log main -1 --format=%s)" = "committed by hand" ] && pass "sync pushes a local commit when there is nothing new to commit (issue #21)" || { cat "$T/sync4.txt"; git status -sb | head -1; git -C "$T/remote.git" log main -2 --format=%s; fail "sync unpushed commit"; }
  git clone -q -b main "$T/remote.git" "$T/other" && (cd "$T/other" && git config user.email o@o && git config user.name o && sed -i 's/^\*\*Definition\.\*\*/**Definition (revised).**/' concepts/water.md && git commit -qam "edit elsewhere" && git push -q)
  sed -i 's/^\*\*Definition\.\*\*/**Definition (local).**/' concepts/water.md; echo '{"stale": true}' > index/stats.json
  python3 tools/mesh.py sync "after a clash" > "$T/sync2.txt" 2>&1; grep -q "Definition (revised)" concepts/water.md && ! grep -q "<<<<<<<" concepts/water.md && grep -q "clashed with newer versions from GitHub (concepts/water.md)" "$T/sync2.txt" && git stash list | grep -q autostash && pass "sync keeps GitHub's version of a clashing file and parks the local edit in the stash" || { echo "--sync.txt:"; cat sync.txt; grep -n Definition concepts/water.md; git stash list; git status --short | head; fail "sync clash"; }
  (cd "$T/other" && git pull -q --rebase && sed -i 's/^VERSION = "[^"]*"/VERSION = "9.9.9"/' tools/mesh.py && git commit -qam "newer tooling elsewhere" && git push -q)
  python3 tools/mesh.py sync "after newer tooling" > "$T/sync3.txt" 2>&1; grep -q "the pull brought tooling 9.9.9" "$T/sync3.txt" && [ "$(python3 tools/mesh.py version)" = "9.9.9" ] && grep -q "and pushed\|up to date" "$T/sync3.txt" && pass "sync finishes with the newer tooling a pull brings" || { cat "$T/sync3.txt"; fail "sync new tooling"; }
fi
# 11. priority: high, normal, low; history; spreading; the reading queue; concepts (1.7.0)
cp -r "$ROOT/demo-vault" "$T/q"; cd "$T/q"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*)
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && pass "the demo vault builds clean under 1.7.0" || { cat build.txt; fail "demo 1.7.0"; }
g1=$(ls gaps/G001-*.md); g2=$(ls gaps/G002-*.md)
grep -q "^priority: high$" $g1 && grep -q "^- prioritised:: .* high — converted from gap priority 1" $g1 && ! grep -q "^- priority::" $g1 && ! grep -q "^priority:" $g2 && grep -q "^- prioritised:: .* normal — converted from gap priority 2" $g2 && pass "gap priorities 1 and 2 become high and normal" || fail "gap migration"
python3 tools/mesh.py priority P001 high > p.txt 2>&1 && fail "priority without a reason was accepted" || pass "priority needs a reason"
python3 tools/mesh.py priority P001 high "the founding study of this brain" > p.txt && grep -q "^priority: high$" $S1/P001-smith-*.md && grep -q "^- prioritised:: .* high (you) — the founding study of this brain" $S1/P001-smith-*.md && pass "priority sets the property and records why" || { cat p.txt; fail "priority set"; }
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && pass "a vault with priorities builds clean" || { cat build.txt; fail "build priority"; }
grep -q "^P001-003	normal	elevated	P001$" index/priority.tsv && grep -q "^P001-claims	normal	elevated	P001$" index/priority.tsv && pass "a high paper lifts its own cards to elevated" || { cat index/priority.tsv; fail "elevated"; }
grep -q "^\*\*Focus\*\* (high priority, set by you): .*P001" MAP.md && pass "MAP.md shows the focus" || fail "MAP focus"
python3 tools/mesh.py priority > p.txt; grep -q "^## high (2)" p.txt && grep -q "P001 .* lifts [0-9]* cards" p.txt && pass "priority lists the high cards and what they lift" || { cat p.txt; fail "priority list"; }
k=$(ls findings/K001-*.md); sed -i 's/^status: probable$/status: probable\npriority: low/' $k
python3 tools/mesh.py build > build.txt; grep -q "^- prioritised:: .* low — set without a reason" $k && grep -q "K001: priority low needs a reason" build.txt && pass "a priority set by hand is recorded, and its reason asked for" || { cat build.txt; fail "hand priority"; }
sed -i 's/^priority: low$/priority: urgent/' $k; (python3 tools/mesh.py check || true) | grep -q "K001: priority 'urgent' not in" && pass "an unknown priority is an error" || fail "bad priority"
sed -i 's/^priority: urgent$/priority: low/' $k
cat >> $S1/P001_text.md <<'TXT'

Swelling of such films was described before (1). ^b0006

Others reported the same effect (1, 2). ^b0007

References ^b0008

1. Lee, K. & Park, J. Hydrogel swelling scales with temperature. J. Appl. Polym. Sci. 98, 101–109 (2015). ^b0009

2. Novak, P. Thermal ageing of imprinted polymers. Eur. Polym. J. 41, 230–238 (2005). ^b0010
TXT
python3 tools/mesh.py refs P001 > /dev/null && python3 tools/mesh.py cite P001 > /dev/null && python3 tools/mesh.py build > /dev/null
q=ledger/reading-queue.md
sed -n '/^### ◆ From high-priority sources/,/^### Cited where/p' $q | grep -q "R0001-lee-2015.* ◆ P001 (score" && pass "a high paper queues a work it cites in two paragraphs" || { cat $q; fail "queue high source"; }
sed -n '/^### ◆ From high-priority sources/,/^### Cited where/p' $q | grep -q "R0002-novak" && fail "a work cited once in passing was queued from the high paper" || pass "a work cited once in passing is not lifted by the high paper"
python3 tools/mesh.py priority R0002 high "the user wants this read first" > /dev/null && python3 tools/mesh.py build > /dev/null
sed -n '/^### Marked high by you/,/^### ★/p' $q | grep -q "R0002-novak.* · high by you: the user wants this read first" && pass "a reference card marked high goes to the top of the queue, with its reason" || { cat $q; fail "queue mine"; }
python3 tools/mesh.py priority R0002 low "not relevant after all" > /dev/null && python3 tools/mesh.py build > /dev/null
grep -q "R0002-novak" $q && fail "a low reference bearing on nothing high is still queued" || pass "a low reference that bears on nothing high leaves the queue"
python3 tools/mesh.py priority swelling high "the mechanism the brain is about" > /dev/null; python3 tools/mesh.py build > build.txt
grep -q "swelling: a high-priority hub cites no work in its text" build.txt && pass "a high hub must cite its key works" || { cat build.txt; fail "high hub"; }
python3 tools/mesh.py gaps > gaps.txt; grep -q "^# High-priority concepts: swelling" gaps.txt && grep -q "Open questions on high-priority hubs" gaps.txt && pass "the gap scan reaches further for high concepts" || { cat gaps.txt | tail -20; fail "gaps high"; }
python3 tools/mesh.py health > health.txt; grep -q "^## Focus: cards you set to high priority (3)" health.txt && pass "health opens with the focus list" || { head -20 health.txt; fail "health focus"; }
sed -i 's/^\(- prioritised:: \)[0-9-]*\( high (you) — the founding study\)/\12025-01-01\2/; s/^updated: .*/updated: 2025-01-01/' $S1/P001-smith-*.md
(python3 tools/mesh.py check || true) | grep -q "P001: high priority since 2025-01-01 with no change since" && pass "a long-unchanged high priority is flagged for review" || fail "priority hygiene"
# 12. discovery: miners, theory, analogy and seed cards, stamps, rejections and rechecks (1.6.0)
rm -rf "$T/d"; cp -r "$ROOT/demo-vault" "$T/d"; cd "$T/d"; python3 "$MESH" upgrade . > /dev/null; python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py discover --full --top 30 > disc.txt
grep -q "acetonitrile and swelling related? No evidence card or finding holds both" disc.txt && grep -A2 "acetonitrile and swelling" disc.txt | grep -q "touched by X001, G002" && pass "bridges finds an unjoined concept pair and names the gap that already touches it" || { cat disc.txt; fail "bridges"; }
grep -q "acetonitrile and water related" disc.txt && fail "bridges proposed two values of one categorical variable" || pass "bridges skips sibling values of one variable"
sed -n '/^## moderators/,/^## transfer/p' disc.txt | grep -q "solvent = water on one side, acetonitrile on the other" && sed -n '/^## moderators/,/^## transfer/p' disc.txt | grep -q "methods differ: batch-rebinding-assay against quartz-crystal-microbalance" && pass "moderators names the condition and the method that differ between the sides of a tension" || fail "moderators"
grep -q "Does finding K001 hold with solvent = acetonitrile" disc.txt && grep -q "quartz-crystal-microbalance has been used with solvent = acetonitrile (3), never with solvent = water (method transfer)" disc.txt && pass "transfer finds an untried value for a finding and a method" || fail "transfer"
grep -q "binding-capacity: 8 values from 3 sources under 5 sets of conditions" disc.txt && ! grep -q "0.41 P002-004" disc.txt && pass "constraints pools numeric values by conditions and skips word outcomes" || fail "constraints"
# 2.2.0: a pool of values in mixed units is housekeeping: health lists it, and discovery leaves it out
! grep -q "spans ×11.1" disc.txt && python3 tools/mesh.py health | grep -q "\`constraints:film-thickness\` · pools values of film-thickness given in mixed units" && pass "constraints flags a spread that suggests mixed units" || fail "constraint units"
grep -q "P001-009 The assay assumes binding reaches equilibrium within 60 minutes: 13 cards rest on it; nothing tests it" disc.txt && pass "assumptions ranks a load-bearing untested assumption" || fail "assumptions"
grep -q "observations show solvent changing binding-capacity" disc.txt && grep -A2 "observations show solvent" disc.txt | grep -q "housekeeping" && pass "implied finds an effect in the data that no concept card records, marked as housekeeping" || fail "implied data"
grep -q "No theory cards yet" disc.txt && pass "theories explains what it needs when there are no theory cards" || fail "theories note"
mkdir -p theories analogies seeds
cat > theories/T001-solvent-uptake-swelling-account.md <<'CARD'
---
type: theory
status: active
updated: 2026-11-21
---
# Capacity loss on heating is solvent uptake swelling the network

**Core claim.** Heating raises [[water]] uptake, the film swells and the cavities distort, so [[binding-capacity]] falls; a solvent that does not swell the film shows no loss.

## Mathematical statement

E1: $Q(T) = Q_0 (1 - \alpha s(T))$ — formalised here

Symbols:
- $Q$: binding capacity, in mg per g of dry film
- $s$: fractional thickening of the film (dimensionless)

Parameters:
- $\alpha$: fitted

## Codes
- id:: T001
- explains:: [[K001]], [[X001]]
- rivals:: [[T002]]
- concepts:: [[binding-capacity]], [[swelling]], [[water]], [[temperature]]
CARD
cat > theories/T002-thermal-cavity-damage-account.md <<'CARD'
---
type: theory
status: active
updated: 2026-11-21
---
# Capacity loss on heating is thermal damage to the cavities

**Core claim.** Heat itself deforms the imprinted cavities permanently, so [[binding-capacity]] falls whatever the solvent.

## Mathematical statement

E1: $Q(T) = Q_0 e^{-k (T - T_0)}$ — formalised here

Symbols:
- $Q$: binding capacity, in mg per g of dry film
- $T$, $T_0$: the temperature and the reference temperature, in degC

Parameters:
- $k$: fitted

## Codes
- id:: T002
- explains:: [[K001]]
- rivals:: [[T001]]
- concepts:: [[binding-capacity]], [[temperature]]
CARD
cat > analogies/A001-film-swelling-like-hydrogel.md <<'CARD'
---
type: analogy
status: proposed
updated: 2026-11-21
---
# Imprinted films swell on heating as hydrogels do

**The mapping.** Temperature drives both; film thickness on one side plays the part of equilibration time on the other (a test mapping).

## Codes
- id:: A001
- maps:: [[temperature]] = [[temperature]] — the driver on both sides
- maps:: [[film-thickness]] = [[equilibration-time]] — what swelling changes
- from:: [[P001-010]] — cited hydrogel behaviour
- concepts:: [[imprinted-polymer-film]], [[swelling]]
CARD
cat > seeds/S001-does-capacity-track-thickness.md <<'CARD'
---
type: seed
status: new
updated: 2026-11-21
---
# Binding capacity may fall in step with film thickness, film by film

**Idea.** If swelling drives the loss, films that thicken more should lose more [[binding-capacity]]; no card holds both [[film-thickness]] and capacity.

## Codes
- id:: S001
- miner:: bridges
- mined:: bridges:binding-capacity~film-thickness | 2026-11-20 | 3.37 | P001 P002 P003
- from:: [[P001-005]] — thickness rises 18% in water
- concepts:: [[binding-capacity]], [[film-thickness]], [[swelling]]
CARD
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && pass "theory, analogy and seed cards build clean" || { cat build.txt; fail "discovery cards build"; }
grep -q "^\*\*Theories\*\*" MAP.md && grep -q "^\*\*Seeds to judge" MAP.md && grep -q "^\*\*Theories, analogies and seeds (" concepts/binding-capacity.md && pass "MAP and the concept hubs list theories, analogies and seeds" || fail "discovery cards listed"
grep -q "in_conflict_with\|explained_by:: \[\[T001-" findings/K001-*.md && pass "a theory's links are mirrored onto the finding" || fail "theory mirror"
python3 tools/mesh.py theories > th.txt; grep -q "^K001        E     E" th.txt && grep -q "^X001        E     \." th.txt && pass "theories prints the theory × finding matrix" || { cat th.txt; fail "theories matrix"; }
python3 tools/mesh.py discover theories analogies > disc.txt
grep -q "Nothing in the brain decides between T001 and T002" disc.txt && pass "theories finds two theories nothing separates" || { cat disc.txt; fail "unseparated"; }
grep -q "on the base side temperature affects film-thickness; does temperature affect equilibration-time on the target side" disc.txt && pass "analogies carries a relation across the mapping as a prediction" || { cat disc.txt; fail "analogy prediction"; }
python3 tools/mesh.py discover bridges --top 40 > disc.txt; grep -A3 "binding-capacity affect film-thickness" disc.txt | grep -q "already carded as S001" && pass "a signal already carded says so" || fail "carded"
sed -i.bak 's/^- maps:: \[\[film-thickness\]\] = \[\[equilibration-time\]\] — what swelling changes$/- maps:: [[film-thickness]] — what swelling changes/' analogies/A001-*.md
(python3 tools/mesh.py check || true) | grep -q "A001: each 'maps::' line reads" && pass "an analogy mapping needs two concepts" || fail "maps check"
mv analogies/A001-*.md.bak analogies/A001-film-swelling-like-hydrogel.md
sed -i.bak '/^- mined:: /d' seeds/S001-*.md; (python3 tools/mesh.py check || true) | grep -q "S001: came from the bridges miner but has no '- mined::' stamp" && pass "a mined seed needs its stamp" || fail "stamp missing"
mv seeds/S001-*.md.bak seeds/S001-does-capacity-track-thickness.md
python3 tools/mesh.py dismiss bridges:analyte-x~film-thickness "too vague" > /dev/null 2>&1 && fail "dismiss took a two-word reason" || pass "dismiss wants the reason in a few words"
python3 tools/mesh.py dismiss bridges:analyte-x~film-thickness "analyte identity cannot change thickness here" > /dev/null
grep -q "^- [0-9-]* | bridges:analyte-x~film-thickness | [0-9.]* | P001 P002 P003 | analyte identity" ledger/signals.md && pass "a rejection is recorded with its basis and reason" || fail "dismiss ledger"
python3 tools/mesh.py discover bridges --top 40 > disc.txt; ! grep -q "analyte-x and film-thickness" disc.txt && grep -q "1 hidden because they were rejected" disc.txt && pass "a rejected signal is hidden" || fail "rejection hidden"
python3 tools/mesh.py discover --recheck > re.txt; grep -q "Standing: nothing changed (1)" re.txt && pass "recheck: a stamped card with nothing new is standing" || { cat re.txt; fail "standing"; }
printf 'Thickness and capacity were measured on the same six films at 25 and 45 C in water.\n\nFilms that thickened more lost more binding capacity, r = 0.91.\n\nSwelling in water raised film thickness by 21 percent at 45 C.\n' > p4.txt
python3 tools/mesh.py anchor P004 p4.txt > /dev/null
cat > batch.md <<'CARD'
=== P004-lee-2026-thickness-and-capacity
---
type: source
status: extracted
updated: 2026-11-22
---
# Lee (2026) Thickness and capacity on the same films

**What they did.** Measured thickness and capacity on the same films (an invented test source).

## Cards from this source
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- kind:: other
- authors:: Lee, A.
- year:: 2026
- coverage:: all | full | three paragraphs
- coverage:: Supplementary material | none | none

=== P004-001-capacity-loss-tracks-thickening
---
type: observation
status: measured
updated: 2026-11-22
---
# Films that thicken more lose more binding capacity in water

Across six films heated from 25 to 45 °C in [[water]], the loss of [[binding-capacity]] correlated with the rise in [[film-thickness]], r = 0.91.

**Source:** Lee 2026, para 2.

## Codes
- stat:: r = 0.91 (capacity loss against thickening, six films)
- concepts:: [[binding-capacity]], [[film-thickness]], [[water]]
- missing:: method — the test source gives none
- anchor:: [[P004_text#^b0002]]
- loc:: "Films that thickened more lost more binding capacity"

=== P004-002-swelling-thickens-film-21-percent
---
type: observation
status: measured
updated: 2026-11-22
---
# Swelling in water thickens the film by 21% at 45 °C

[[swelling|Swelling]] in [[water]] raised [[film-thickness]] by 21% at 45 °C.

**Source:** Lee 2026, para 3.

## Codes
- value:: [[film-thickness]] = 21
- when:: [[temperature]] = 45 degC
- when:: [[solvent]] = [[water]]
- concepts:: [[swelling]]
- missing:: method — the test source gives none
- anchor:: [[P004_text#^b0003]]
- loc:: "Swelling in water raised film thickness by 21 percent"
CARD
python3 tools/mesh.py split batch.md > /dev/null; python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py discover --recheck > re.txt
sed -n '/^## Dissolved/,/^## Weakened/p' re.txt | grep -q "S001" && grep -q "no longer produced; now held together by P004-001" re.txt && pass "recheck: a new source dissolves a seed's signal and names the card that did it" || { cat re.txt; fail "dissolved"; }
sed -n '/^## Rejected signals with new evidence/,/^## Standing/p' re.txt | grep -q "bridges:analyte-x~film-thickness: rejected .*new sources since: P004" && pass "recheck: a rejection that a new source bears on is re-opened" || { cat re.txt; fail "reopened"; }
python3 tools/mesh.py discover bridges --top 40 > disc.txt; grep -q "REOPENED: judged before on" disc.txt && pass "discover shows the re-opened signal again, saying why" || fail "reopened in discover"
python3 tools/mesh.py health > h.txt; grep -q "S001 bridges:binding-capacity~film-thickness \[stamped 2026-11-20, newer evidence 2026-11-22\]" h.txt && pass "health lists mined cards with newer evidence" || fail "health stamps"
sed -i.bak 's/^status: new$/status: answered/; s/^- miner:: bridges$/- miner:: bridges\n- answered_by:: [[P004-001]] — thickening and loss correlate film by film/' seeds/S001-*.md; rm seeds/*.bak
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && ! grep -q "S001" build.txt && grep -q "answers:: \[\[S001-" sources/P004-*/P004-001-*.md && pass "an answered seed builds clean and the evidence shows what it answers" || { cat build.txt; fail "answered"; }
python3 tools/mesh.py discover --recheck > re.txt; grep -q "0 stamped cards" re.txt && pass "a closed seed is no longer followed" || fail "closed seed followed"
# 13. proposals from extraction agents: seen by the others, settled with adopt (1.9.0)
cp -r "$ROOT/demo-vault" "$T/a"; cd "$T/a"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*)
cat > $S1/P001_concepts.md <<'TXT'
=== cavity-distortion
---
type: concept
aliases: ["cavity distortion", "distorted cavities"]
updated: 2026-11-21
---
# Cavity distortion

**Definition.** A change in the shape of the imprinted cavities that lowers how well they bind the template.

## Where it appears
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- kind:: concept
TXT
sed -i 's/^\(- concepts:: .*\)$/\1, [[cavity-distortion]]/' $S1/P001-007-*.md
python3 tools/mesh.py concept "distorted cavities" > c.txt; grep -q "^\[\[cavity-distortion\]\].*PROPOSED by P001" c.txt && pass "concept shows another agent's proposal" || { cat c.txt; fail "concept sees proposals"; }
cat > $S2/P002_concepts.md <<'TXT'
=== cavity-deformation
---
type: concept
aliases: ["deformed cavities"]
updated: 2026-11-21
---
# Cavity deformation

**Definition.** Deformation of the imprinted cavities.

## Codes
- kind:: concept

=== fitted-isotherm
---
type: concept
priority: low
aliases: ["isotherm fit"]
updated: 2026-11-21
---
# Fitted isotherm

**Definition.** A binding isotherm fitted to rebinding data; a generic analysis term.

## Where it appears
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- kind:: technique
TXT
sed -i 's/^\(- concepts:: .*\)$/\1, [[cavity-deformation]]/' $S2/P002-005-*.md
python3 - "$S2" <<'PY'
import glob, sys
f = glob.glob(sys.argv[1] + "/P002-005-*.md")[0]; t = open(f).read()
t = t.replace("\n## Codes", "\nNo [[cavity-deformation]] is seen on heating in acetonitrile.\n\n## Codes", 1); open(f, "w").write(t)
PY
python3 tools/mesh.py staged > st.txt; grep -qE '^[0-9]+\. `cavity-deformation` · ' st.txt && grep -qE 'looks like no\. [0-9]+ `cavity-distortion`' st.txt && pass "staged pairs twin proposals from two agents" || { cat st.txt; fail "staged twins"; }
python3 tools/mesh.py adopt cavity-distortion --top "a test vault with no hierarchy" > ad.txt && [ -f concepts/cavity-distortion.md ] && [ ! -f $S1/P001_concepts.md ] && pass "adopt creates a proposed concept and clears the proposal" || { cat ad.txt; fail "adopt create"; }
python3 tools/mesh.py adopt cavity-deformation into cavity-distortion > ad.txt && grep -q "^- concepts:: .*\[\[cavity-distortion\]\]" $S2/P002-005-*.md && grep -q "No \[\[cavity-distortion|cavity deformation\]\] is seen" $S2/P002-005-*.md && grep -q '"cavity deformation"' concepts/cavity-distortion.md && grep -q '"deformed cavities"' concepts/cavity-distortion.md && ! grep -q "cavity-deformation" $S2/P002_concepts.md && pass "adopt into folds a twin into a concept, adds its names as aliases and rewrites every link" || { cat ad.txt; grep -n "cavity" $S2/P002-005-*.md concepts/cavity-distortion.md; fail "adopt into"; }
python3 tools/mesh.py adopt fitted-isotherm --top "a test vault with no hierarchy" > ad.txt && grep -q "^priority: low$" concepts/fitted-isotherm.md && [ ! -f $S2/P002_concepts.md ] && pass "a proposal marked low keeps its priority when adopted" || { cat ad.txt; fail "adopt low"; }
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && grep -q "^- prioritised:: .* low — " concepts/fitted-isotherm.md && pass "the vault builds clean after adoption" || { cat build.txt; fail "build after adopt"; }
grep -q "exception: an extraction agent in a batch" CLAUDE.md && pass "CLAUDE.md exempts extraction agents from syncing" || fail "CLAUDE.md exception"
# 14. concept scan, proposals for the user to adopt, concepts made by hand, the citations behind facts (1.11.0)
cp -r "$ROOT/demo-vault" "$T/sc"; cd "$T/sc"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*)
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && pass "a vault whose concepts are all carded needs no scan decisions" || { cat build.txt; fail "scan clean"; }
printf 'A cavity left in the polymer by the template molecule.\n' > "concepts/Imprinted cavity.md"
python3 tools/mesh.py build > build.txt
[ -f concepts/imprinted-cavity.md ] && [ ! -f "concepts/Imprinted cavity.md" ] && grep -q "^- id:: imprinted-cavity$" concepts/imprinted-cavity.md && grep -q "^- kind:: concept$" concepts/imprinted-cavity.md && grep -q "^\*\*Definition\.\*\* A cavity left" concepts/imprinted-cavity.md && grep -q '"Imprinted cavity"' concepts/imprinted-cavity.md && grep -q "^- origin:: made by the user" concepts/imprinted-cavity.md && pass "a concept note made by hand becomes a concept card" || { cat build.txt; cat concepts/imprinted-cavity.md; fail "hand-made concept"; }
grep -q "check: 0 errors" build.txt && grep -q "P001: 1 concept is named in passages no card of P001 covers, with no decision: imprinted-cavity (1)" build.txt && pass "check finds a new concept named in a paper already in the brain" || { cat build.txt; fail "scan warning"; }
python3 tools/mesh.py scan P001 > scan.txt
grep -q "^\[\[imprinted-cavity\]\] — 1 passage with no card about it" scan.txt && grep -q "b0005 p2: .*distorts the «imprinted cavities»" scan.txt && grep -q "^### \[\[imprinted-cavity|Imprinted cavity\]\] — 1 passage not covered" $S1/P001_scan.md && pass "scan lists the passage and writes the worklist" || { cat scan.txt; cat $S1/P001_scan.md; fail "scan P001"; }
S2=$(ls -d sources/P002*)
python3 tools/mesh.py scan imprinted-cavity > scan.txt; grep -q "^P002: .*named in passages no card of P002 covers (showing imprinted-cavity)" scan.txt && [ -f $S2/P002_scan.md ] && pass "scan <concept> looks across every source and writes their worklists" || { cat scan.txt; fail "scan concept"; }
sed -i 's/^- decided:: $/- decided:: nothing new — the passage restates a claim already carded/' $S1/P001_scan.md $S2/P002_scan.md
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && python3 tools/mesh.py scan P001 > /dev/null && grep -q "^- decided:: nothing new — the passage restates" $S1/P001_scan.md && grep -q "^## Decided (1)" $S1/P001_scan.md && pass "a decision clears the warning and survives a new scan" || { cat build.txt; fail "scan decision"; }
cat > $S1/P001_refs.md <<'TXT'
# P001 references

## 1
- authors:: Lee, K.; Park, J.
- year:: 2015
- title:: Hydrogel swelling scales with temperature
- journal:: J. Appl. Polym. Sci.
- volume:: 98
- pages:: 101--109
- kind:: article
- cited_at:: b0005
TXT
python3 tools/mesh.py cite P001 > /dev/null; python3 tools/mesh.py build > build.txt
grep -q "P001-010: its passage cites R0001 Lee & Park (2015); add '- cites::" build.txt && pass "check asks a cited card for the work behind it" || { cat build.txt; fail "cites warning"; }
grep -q "P001-003: its passage cites" build.txt && fail "a measured result was asked for citations" || pass "a measured result needs no citation"
python3 tools/mesh.py scan P001 > scan.txt
grep -A1 "^  P001-010 " scan.txt | grep -q "its sentence cites: R0001 Lee & Park (2015)" && grep -A1 "^  P001-008 " scan.txt | grep -q "in the paragraph: R0001" && grep -q "^## Citations to add" $S1/P001_scan.md && pass "scan finds the work cited in the card's own sentence (author-year)" || { cat scan.txt; fail "sentence citations"; }
for f in $S1/P001-008-*.md $S1/P001-009-*.md $S1/P001-011-*.md; do grep -q "b0005" $f && sed -i 's/^## Codes$/## Codes\n- cites:: none — the citation in this paragraph supports another sentence/' $f; done
sed -i 's/^## Codes$/## Codes\n- cites:: [[R0001]] — swelling scales with temperature in hydrogels/' $S1/P001-010-*.md
sed -i 's/^## Codes$/## Codes\n- cites:: [[R0001]] — hydrogels swell more as they warm, the mechanism proposed/' $S1/P001-007-*.md
python3 tools/mesh.py build > build.txt
! grep -q "its passage cites" build.txt && grep -q "check: 0 errors" build.txt && pass "cites:: none — <why> and a cites:: line both answer the check" || { cat build.txt; fail "cites answered"; }
grep -q "swelling: 1 line states facts from evidence without the works that evidence cites: P001-007 → R0001" build.txt && pass "a hub line resting on cited evidence must cite the work too" || { cat build.txt; fail "hub line citation"; }
grep -q "P001-010-.*· cited · cites \[\[R0001-lee-2015-[a-z-]*|Lee & Park (2015)\]\]" concepts/swelling.md && pass "the hub's evidence list shows the works each card cites" || { grep "P001-010" concepts/swelling.md; fail "hub cites list"; }
python3 - <<'PY'
import glob, os
r = os.path.basename(glob.glob("references/R0001-*.md")[0])[:-3]  # basename: glob gives backslashes on Windows
for f in ("concepts/swelling.md", "concepts/binding-capacity.md"):
    head, sep, tail = open(f).read().partition("<!--AUTO:START")
    head = "\n".join(l + f" Hydrogels are known to swell more when warmer ([[{r}|Lee & Park 2015]])." if "P001-007" in l else l for l in head.split("\n"))
    t = (head + sep + tail).replace("\n## Codes\n", f"\n## Codes\n- cites:: [[{r}]] — hydrogel swelling rises with temperature\n", 1)
    open(f, "w").write(t)
PY
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && pass "citing the work in the hub line clears it" || { cat build.txt; fail "hub line cleared"; }
python3 tools/mesh.py propose cavity-collapse "Loss of the imprinted cavities' shape on heating." --from P001 --alias "collapsed cavities" > p.txt && grep -q "^=== cavity-collapse$" $S1/P001_concepts.md && grep -q '^aliases: \["collapsed cavities"\]$' $S1/P001_concepts.md && grep -q "^- proposed:: P001 " $S1/P001_concepts.md && pass "propose writes a concept proposal in the paper's own folder" || { cat p.txt; fail "propose"; }
python3 tools/mesh.py propose wet-swelling "dup" --alias "Swelling" > p.txt 2>&1 && fail "propose accepted an existing concept's name" || grep -q "already the concept \[\[swelling\]\]" p.txt && pass "propose refuses a name an existing concept has" || fail "propose existing"
python3 tools/mesh.py propose cavity-shape-loss "Cavities lose their shape." > /dev/null && grep -q "^=== cavity-shape-loss" ledger/concept-proposals.md && pass "a proposal with no source goes to the ledger" || fail "ledger proposal"
python3 tools/mesh.py adopt cavity-shape-loss into cavity-collapse > a.txt && grep -q "folded into the proposal 'cavity-collapse', which stays a proposal" a.txt && [ ! -f concepts/cavity-collapse.md ] && [ ! -f ledger/concept-proposals.md ] && grep -q '"cavity shape loss"' $S1/P001_concepts.md && pass "adopt into another proposal folds it without making a card" || { cat a.txt; fail "fold into proposal"; }
sed -i 's/^\(- concepts:: .*\)$/\1, [[cavity-collapse]]/' $S1/P001-007-*.md
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && grep -q "\[\[cavity-collapse\]\] is a proposed concept (P001), not yet a card, linked by 1 card (P001-007)" build.txt && pass "a card may link a proposal while it waits for the user" || { cat build.txt; fail "proposal pending"; }
python3 tools/mesh.py propose heat-ageing "Slow loss of binding with time at temperature." --from P001 > /dev/null
python3 - "$S1" <<'PY'
import glob, sys
f = glob.glob(sys.argv[1] + "/P001-011-*.md")[0]; t = open(f).read()
t = t.replace("\n## Codes", "\nIt may also be [[heat-ageing]].\n\n## Codes", 1).replace("- concepts:: ", "- concepts:: [[heat-ageing]], ", 1); open(f, "w").write(t)
PY
python3 tools/mesh.py reject heat-ageing "outside this vault's scope" > r.txt && ! grep -q "heat-ageing" $S1/P001-011-*.md && grep -q "It may also be heat ageing\." $S1/P001-011-*.md && grep -q "^- heat-ageing — .*outside this vault's scope" ledger/rejected-concepts.md && pass "reject turns the links into plain words and records the name" || { cat r.txt; cat $S1/P001-011-*.md; fail "reject"; }
python3 tools/mesh.py propose heat-ageing "again" > p.txt 2>&1 && fail "a rejected name was proposed again" || grep -q "the user turned 'heat-ageing' down" p.txt && pass "propose refuses a name the user turned down" || fail "propose rejected"
python3 tools/mesh.py adopt --all --top "a test vault with no hierarchy" > a.txt && [ -f concepts/cavity-collapse.md ] && grep -q "^- adopted:: " concepts/cavity-collapse.md && grep -q '"collapsed cavities"' concepts/cavity-collapse.md && pass "adopt --all makes cards of proposals that match nothing" || { cat a.txt; fail "adopt --all"; }
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && pass "the vault builds after adoption" || { cat build.txt; fail "build after 1.11.0"; }
grep -q "New concepts are the user's call" CLAUDE.md && pass "CLAUDE.md says new concepts are the user's call" || fail "CLAUDE.md concepts"
c7=$(ls $S1/P001-007-*.md); cp "$c7" "$T/c7.bak"
python3 - "$c7" <<'PY'
import sys
f = sys.argv[1]; t = open(f).read()
t = t.replace("\n## Codes", "\n$$S = 1.2 T$$\n\n![[P001-eq1.png]]\n\n## Codes", 1).replace("- anchor:: ", "- equation:: S = 1.2 T (eq. 1)\n- anchor:: eq1, p1, ", 1)
open(f, "w").write(t)
PY
printf 'png' > $S1/P001-eq1.png
python3 tools/mesh.py scan P001 > scan.txt
grep -q "^  \[\[swelling\]\] P001-eq1.png — P001-007" scan.txt && grep -q "^## Equations and figures for the hubs (5 to add)" $S1/P001_scan.md && pass "scan lists a source's equations for the hubs of the concepts their cards name" || { cat scan.txt; cat $S1/P001_scan.md; fail "scan equations"; }
sed -i 's/^## Where it appears$/## Key equations and figures\n- **Swelling law** ([[P001-007]]): ![[P001-eq1.png]]\n\n## Where it appears/' concepts/swelling.md
printf -- '- not_key:: [[binding-capacity]] P001-eq1.png — about swelling, not capacity\n- not_key:: [[temperature]] P001-eq1.png — temperature only enters as a variable\n- not_key:: [[imprinted-polymer-film]] P001-eq1.png — not about the film as such\n- not_key:: [[cavity-collapse]] P001-eq1.png — the law is for swelling, not collapse\n' >> $S1/P001_scan.md
python3 tools/mesh.py scan P001 > scan.txt
! grep -q "P001-eq1.png — P001-007" scan.txt && grep -q "^## Equations and figures for the hubs (0 to add)" $S1/P001_scan.md && grep -q "^- not_key:: \[\[temperature\]\] P001-eq1.png — temperature only" $S1/P001_scan.md && pass "an equation on the hub, or decided not key, leaves the list, and the decisions are kept" || { cat scan.txt; cat $S1/P001_scan.md; fail "scan equations done"; }
mv $S1/P001-eq1.png $S1/P001-eq1.webp; python3 tools/mesh.py scan P001 > scan.txt
grep -q "^## Equations and figures for the hubs (0 to add)" $S1/P001_scan.md && pass "a crop converted to WebP still counts as embedded and decided where the hub and the scan file name its PNG" || { cat scan.txt; fail "crop matched by name without its extension"; }
cp "$T/c7.bak" "$c7"; rm $S1/P001-eq1.webp
# 15. every link can be followed both ways (1.12.0)
cp -r "$ROOT/demo-vault" "$T/bl"; cd "$T/bl"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*)
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && pass "the demo vault has no one-way links" || { cat build.txt; fail "one-way links"; }
grep -q "^- in_source:: \[\[P001-smith-2021-" $S1/P001-003-*.md && grep -q "^- in_source:: \[\[P001-smith-2021-" $S1/P001-claims.md && pass "evidence and claims cards link back to their source card" || fail "in_source"
python3 - <<'PY'
import glob
f = glob.glob("findings/K001-*.md")[0]; t = open(f).read()
t = t.replace("\n## Codes", "\nSee also the oddity [[P001-006]].\n\n## Codes", 1); open(f, "w").write(t)
PY
(python3 tools/mesh.py check || true) | grep -q "1 link has no link back, e.g. K001 → P001-006" && pass "check finds a link with no way back" || fail "check one-way"
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && grep -q "^- mentioned_in:: \[\[K001-" $S1/P001-006-*.md && pass "build mirrors a link written in the prose" || { cat build.txt; fail "prose mirror"; }
printf -- '- see_also_note:: written at the very end\n- cites:: none — no work behind it\n' >> $S1/P001-006-*.md
python3 tools/mesh.py build > build.txt; sed -n '/^## Codes/,/^## Linked from/p' $S1/P001-006-*.md | grep -q "^- cites:: none — no work behind it" && grep -q "moved 2 Codes lines" build.txt && pass "Codes lines written below the back-links are moved up, not lost" || { cat $S1/P001-006-*.md; fail "stray codes"; }
grep -q "^- key_reference_for::\|^- mentioned_in::\|^- in_source::" concepts/*.md references/*.md 2>/dev/null; python3 tools/mesh.py build > /dev/null; cp -r . ../bl2; python3 tools/mesh.py build > /dev/null; diff -r -q . ../bl2 -x index > /dev/null && pass "back-links are stable from one build to the next" || { diff -r -q . ../bl2 | head; fail "back-links not idempotent"; }
! grep -rq "^- key_reference_for::" concepts references sources 2>/dev/null && pass "a work in a hub's generated lists is not labelled a key reference of the concept (2.3.6)" || { grep -rn "^- key_reference_for::" concepts references | head -3; fail "key_reference_for label"; }
# 16. the contradictions register; discovery respects the evidence (1.13.0)
python3.11 -c "import ast; ast.parse(open('$MESH').read())" 2>/dev/null && pass "the tooling parses on Python 3.11" || { command -v python3.11 > /dev/null && fail "the tooling does not parse on Python 3.11" || echo "skip Python 3.11 check: not installed"; }
cp -r "$ROOT/demo-vault" "$T/cx"; cd "$T/cx"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*); S3=$(ls -d sources/P003*)
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && [ ! -f ledger/contradictions.md ] && pass "a vault with no contradictions needs no register" || { cat build.txt; fail "register empty"; }
sed -i 's/^- when:: \[\[temperature\]\] = 25 degC$/- when:: [[temperature]] = 45 degC/' $S3/P003-001-*.md
python3 tools/mesh.py build > build.txt
grep -q "check: 0 errors" build.txt && ! grep -q "values:P001-004~P003-001" build.txt && { [ ! -f ledger/contradictions.md ] || ! grep -q "values:" ledger/contradictions.md; } && pass "values that clash under the same conditions are not raised as a contradiction by check or the register (2.1.0)" || { cat build.txt; fail "values clash"; }
python3 tools/mesh.py contradictions values > cv.txt; grep -q "^  values:P001-004~P003-001$" cv.txt && grep -q "^On a working vault this comparison raised several hundred pairs of which about one was a real conflict" cv.txt && pass "contradictions values still lists them, headed by what the comparison is worth" || { cat cv.txt; fail "values listed"; }
python3 tools/mesh.py discover contradictions > d.txt; ! grep -q "log:values:" d.txt && pass "the contradictions miner does not raise a values pair" || { cat d.txt; fail "miner log"; }
python3 tools/mesh.py contradictions add values:P001-004~P003-001 --by "import P003" > a.txt && V=$(ls contradictions/V001-*.md) && grep -q "^- sides:: \[\[P001-004-" $V && grep -q "^- sides:: \[\[P003-001-" $V && grep -q "^- kind:: values$" $V && grep -q "^- logged_by:: import P003$" $V && grep -q "^\*\*Why both cannot hold\.\*\* Both measure binding-capacity" $V && pass "contradictions add logs a V card with its sides, kind and who found it" || { cat a.txt; cat $V; fail "log contradiction"; }
python3 tools/mesh.py build > build.txt; grep -q "V001: write why both sides cannot hold and the ways out" build.txt && ! grep -q "not on the register" build.txt && pass "a logged contradiction leaves the candidates; its card asks for the ways out" || { cat build.txt; fail "logged"; }
sed -i 's/^\*\*Ways out\.\*\* (to write.*$/**Ways out.** The own films may have been heated for longer, or the 45 °C reading mislabelled; heating time is not recorded on either card./' $V
python3 tools/mesh.py contradictions confirm V001 conflict "both films measured at 45 degC in water, far apart" --by "second reader" > /dev/null
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && ! grep -q "V001: write why" build.txt && grep -q "V001: P002 bears on this contradiction" build.txt && grep -q "nothing works on it yet: a source of theories, hypotheses and experiments" ledger/contradictions.md && grep -q "^- side_of:: \[\[V001-" $S1/P001-004-*.md && pass "the register shows an open contradiction nothing works on, its sides link back, and later papers owe it a decision" || { cat build.txt; cat ledger/contradictions.md; fail "register open"; }
python3 tools/mesh.py discover contradictions > d.txt; grep -q "contradictions:seed:V001" d.txt && pass "the miner proposes theories and experiments for an open contradiction" || { cat d.txt; fail "miner seed"; }
mkdir -p seeds
printf -- '---\ntype: seed\nstatus: new\nupdated: 2026-11-21\n---\n# Heating time may decide how much binding capacity is lost\n\n**Idea.** The two films lost different amounts of [[binding-capacity]] at the same [[temperature]]; if the loss grows with time at temperature, heating time would reconcile them.\n\n## Codes\n- id:: S001\n- miner:: contradictions\n- from:: [[V001]] — the clash this would explain\n- concepts:: [[binding-capacity]], [[temperature]]\n' > seeds/S001-heating-time-decides-the-loss.md
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && grep -q "working on it: \[\[S001-" ledger/contradictions.md && ! python3 tools/mesh.py discover contradictions | grep -q "contradictions:seed:V001" && pass "a seed working on a contradiction shows on the register and quiets the miner" || { cat build.txt; cat ledger/contradictions.md; fail "seeded"; }
sed -i 's/^\(- replicates:: .*\)$/\1\n- contradicts:: [[P001-004-capacity-1-3-at-45c-water]] — test link/' $S3/P003-002-*.md
python3 tools/mesh.py build > /dev/null; python3 tools/mesh.py contradictions dismiss link:P001-004~P003-002 "a test link, not a real clash" > /dev/null && python3 tools/mesh.py build > build.txt && ! grep -q "not on the register" build.txt && grep -q "^- link:P001-004~P003-002 — .*a test link" ledger/contradictions.md && pass "a dismissed candidate is recorded with its reason and not raised again" || { cat build.txt; fail "dismiss"; }
for c in alpha beta gamma; do printf -- '---\ntype: concept\naliases: ["%s"]\nupdated: 2026-11-21\n---\n# %s\n\n**Definition.** A test variable called %s.\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: %s\n- kind:: variable\n- unit:: 1\n' $c $c $c $c > concepts/$c.md; done
sed -i 's/^- unit:: 1$/- unit:: 1\n- affects:: [[beta]] — raises it, [[P001-005]]/' concepts/alpha.md
sed -i 's/^- unit:: 1$/- unit:: 1\n- affects:: [[gamma]] — raises it, [[P001-005]]/' concepts/beta.md
python3 tools/mesh.py discover implied > d.txt; grep -q "does alpha affect gamma (+)? Nothing in the brain measures it" d.txt && pass "implied predicts an effect nothing measures" || { cat d.txt; fail "implied base"; }
printf -- '---\ntype: observation\nstatus: measured\nupdated: 2026-11-21\n---\n# Gamma did not change with alpha\n\nNo change in [[gamma]] was seen as [[alpha]] went from 1 to 2. **Source:** own test.\n\n## Codes\n- id:: P003-009\n- value:: [[gamma]] = no change\n- when:: [[alpha]] = 1 to 2\n- null:: true\n- anchor:: [[P003_text#^b0002]]\n' > $S3/P003-009-gamma-unchanged-with-alpha.md
python3 tools/mesh.py discover implied > d.txt; ! grep -q "does alpha affect gamma" d.txt && grep -q "1 signal withheld: they predict an effect that evidence in the brain looked for and did not find" d.txt && pass "a miner withholds a prediction the evidence rules out" || { cat d.txt; fail "veto"; }
python3 tools/mesh.py contradictions add P003-009 alpha "The test null result clashes with the recorded alpha effect chain" --kind null > /dev/null
python3 tools/mesh.py discover implied > d.txt; ! grep -q "does alpha affect gamma (+)?" d.txt && pass "a contradiction awaiting its second reader frees nothing (2.1.0)" || { cat d.txt; fail "unconfirmed freed"; }
python3 tools/mesh.py contradictions confirm V002 conflict "the null result and the chain are on the same variables" --by "second reader" > /dev/null
grep -q "^- sides:: \[\[P003-009-" contradictions/V002-*.md && ! grep -q "^- sides:: \[\[P003-009\]\]" contradictions/V002-*.md && pass "a logged contradiction links its sides by card name, which Obsidian can open (1.14.8)" || { cat contradictions/V002-*.md; fail "sides names"; }
python3 tools/mesh.py discover implied > d.txt; grep -q "does alpha affect gamma (+)?" d.txt && grep -q "against it: P003-009 found no effect, but V002 logs that contradiction: offer this as a way out of it" d.txt && pass "a logged contradiction frees the miner to propose against its side" || { cat d.txt; fail "freed"; }
python3 tools/mesh.py facts binding-capacity temperature > f.txt; grep -q "^\[\[binding-capacity\]\] Binding capacity: " f.txt && grep -q "^finding: K001 " f.txt && grep -q "^logged contradiction: V001 \[open\]" f.txt && grep -q "^A proposal must agree with all of these" f.txt && pass "facts lists what a proposal must respect, and the contradictions that free a side" || { cat f.txt; fail "facts"; }
# 17. a locator broken by a hyphenated line end still gets a highlight on its page (1.14.2)
if python3 -c "import pymupdf" 2>/dev/null || python3 -c "import fitz" 2>/dev/null; then
python3 "$MESH" init "$T/hy" "Hyphen" "marking test" > /dev/null; cd "$T/hy"
python3 - <<'PY'
try: import pymupdf as fitz
except ImportError: import fitz
doc = fitz.open(); p = doc.new_page(width=400, height=400)
p.insert_text((40, 60), "The panel ratings were more consistent than the DREAM Ol-", fontsize=9)
p.insert_text((40, 72), "faction Prediction Consortium cohort ratings in this test.", fontsize=9)
p.insert_text((40, 84), "The model correctly pre-", fontsize=9)
p.insert_text((40, 96), "dicted this counterintuitive pattern of ratings.", fontsize=9)
doc.save("hy.pdf")
PY
python3 tools/mesh.py anchor P001 hy.pdf > /dev/null
b=$(grep -o "\^b[0-9]*" sources/P001/P001_text.md | head -1 | tr -d '^')
printf -- '=== response\n---\ntype: concept\naliases: ["Response"]\nupdated: 2026-01-01\n---\n# Response\n\n**Definition.** A rating.\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- kind:: concept\n\n=== P001-hyphen-test\n---\ntype: source\nstatus: extracted\nupdated: 2026-01-01\n---\n# Hyphen test\n\n## Cards from this source\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- kind:: other\n- authors:: none\n- year:: 2026\n- coverage:: all | full | two lines\n\n=== P001-001-panel-more-consistent\n---\ntype: claim\nstatus: asserted\nupdated: 2026-01-01\n---\n# The panel was more consistent\n\nThe [[response]] ratings were more consistent than another cohort.\n\n## Codes\n- missing:: basis — none\n- anchor:: [[P001_text#^%s]]\n- loc:: "more consistent than the DREAM Olfaction Prediction Consortium"\n\n=== P001-002-model-predicted-it\n---\ntype: claim\nstatus: asserted\nupdated: 2026-01-01\n---\n# The model predicted the pattern\n\nThe model predicted the [[response]] pattern.\n\n## Codes\n- missing:: basis — none\n- anchor:: [[P001_text#^%s]]\n- loc:: "The model correctly predicted this counterintuitive"\n' "$b" "$b" > hy.md
python3 tools/mesh.py split hy.md > /dev/null; python3 tools/mesh.py build > /dev/null
grep -A4 '"P001-001"' index/marks.json | grep -q '"how": "highlight"' && pass "a locator broken by a hyphenated line end is still highlighted" || { grep -A4 '"P001-001"' index/marks.json; fail "hyphen highlight"; }
grep -A4 '"P001-002"' index/marks.json | grep -q '"how": "highlight"' && pass "a locator whose own word is hyphenated across lines is highlighted word by word" || { grep -A4 '"P001-002"' index/marks.json; fail "hyphenated word highlight"; }
fi
# 18. a name inside another concept's longer name is not a mention of it (1.14.4)
python3 "$MESH" init "$T/ov" "Overlap" "matching test" > /dev/null; cd "$T/ov"
echo 'The olfactory receptor neuron fired. Each olfactory receptor binds odorants.' > note.txt
python3 tools/mesh.py anchor P001 note.txt > /dev/null
printf -- '=== olfactory-receptor\n---\ntype: concept\naliases: ["Olfactory receptor"]\nupdated: 2026-01-01\n---\n# Olfactory receptor\n\n**Definition.** The odorant-binding protein.\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- kind:: entity\n\n=== olfactory-sensory-neuron\n---\ntype: concept\naliases: ["Olfactory sensory neuron", "olfactory receptor neuron"]\nupdated: 2026-01-01\n---\n# Olfactory sensory neuron\n\n**Definition.** The cell.\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- kind:: entity\n\n=== P001-overlap-note\n---\ntype: source\nstatus: extracted\nupdated: 2026-01-01\n---\n# Overlap note\n\n## Cards from this source\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- kind:: other\n- authors:: none\n- year:: 2026\n- coverage:: all | full | two sentences\n' > ov.md
python3 tools/mesh.py split ov.md > /dev/null; python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py scan P001 > s.txt; [ "$(grep -c '«olfactory receptor»' s.txt)" = 1 ] && ! grep -q '«olfactory receptor» neuron' s.txt && grep -q '«olfactory receptor neuron»' s.txt && pass "a name inside another concept's longer name is not counted as a mention" || { cat s.txt; fail "overlapping names"; }
printf 'x,y\n1,2\n' > d1.csv; python3 tools/mesh.py anchor P001 --si d1.csv > /dev/null
sed -i 's/^- coverage:: all | full | two sentences$/- coverage:: all | full | two sentences\n- coverage:: Supplementary text | missing | figures and methods not supplied/' sources/P001*/P001-overlap-note.md
(python3 tools/mesh.py check || true) > c.txt; grep -q "supplementary material is partly in the vault; still missing: Supplementary text" c.txt && ! grep -q "still says missing" c.txt && pass "partly supplied supplementary material is reported as what is still missing" || { cat c.txt; fail "partial SI"; }
# 19. a supplement's "Supplementary Figure 2" is found, and a card anchored in both PDFs is highlighted in each (1.14.6)
if python3 -c "import pymupdf" 2>/dev/null || python3 -c "import fitz" 2>/dev/null; then
python3 "$MESH" init "$T/si" "Supplement" "marking test" > /dev/null; cd "$T/si"
python3 - <<'PY'
try: import pymupdf as fitz
except ImportError: import fitz
for name, lines in (("main.pdf", ["We tested the metric on four more datasets (Supplementary Fig. 2 online)."]),
                    ("si.pdf", ["Supplementary Figure 2: Correlation plots of four unrelated datasets.", "Each point is a pair of odorants."])):
    doc = fitz.open(); p = doc.new_page(width=400, height=400)
    for k, t in enumerate(lines): p.insert_text((40, 60 + 40 * k), t, fontsize=9)
    doc.save(name)
PY
python3 tools/mesh.py anchor P001 main.pdf > /dev/null; python3 tools/mesh.py anchor P001 --si si.pdf > /dev/null
b=$(grep -o "\^b[0-9]*" sources/P001/P001_text.md | head -1 | tr -d '^'); s=$(grep "Correlation plots" sources/P001/P001_SI_text.md | grep -o "\^s[0-9]*" | head -1 | tr -d '^')
printf -- '=== response\n---\ntype: concept\naliases: ["Response"]\nupdated: 2026-01-01\n---\n# Response\n\n**Definition.** A rating.\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- kind:: concept\n\n=== P001-si-test\n---\ntype: source\nstatus: extracted\nupdated: 2026-01-01\n---\n# Supplement test\n\n## Cards from this source\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- kind:: other\n- authors:: none\n- year:: 2026\n- coverage:: all | full | one line\n- coverage:: Supplementary Figure 2 | anchored | the figure\n\n=== P001-001-four-datasets\n---\ntype: observation\nstatus: reported\nupdated: 2026-01-01\n---\n# Four more datasets\n\nThe [[response]] was plotted for four more datasets.\n\n## Codes\n- missing:: basis — none\n- anchor:: SI-F2, SI-p1, [[P001_SI_text#^%s]], [[P001_text#^%s]]\n- loc:: "Correlation plots of four unrelated datasets"\n\n=== P001-002-figure-only\n---\ntype: observation\nstatus: reported\nupdated: 2026-01-01\n---\n# The figure\n\nThe [[response]] figure.\n\n## Codes\n- missing:: basis — none\n- anchor:: SI-F2, SI-p1\n\n=== P001-003-figure-paragraph\n---\ntype: observation\nstatus: reported\nupdated: 2026-01-01\n---\n# The figure and its caption\n\nThe [[response]] figure, with its caption.\n\n## Codes\n- missing:: basis — none\n- anchor:: SI-F2, SI-p1, [[P001_SI_text#^%s]]\n' "$s" "$b" "$s" > si.md
python3 tools/mesh.py split si.md > /dev/null; python3 tools/mesh.py build > /dev/null
how() { python3 -c "import json,sys; print(json.load(open('index/marks.json'))[sys.argv[1]]['cards'][sys.argv[2]]['how'])" "$1" "$2"; }
[ "$(how P001_SI P001-001)" = highlight ] && [ "$(how P001 P001-001)" = paragraph ] && pass "a card anchored in the main text and the supplement is highlighted in each, at its loc and at its paragraph" || { cat index/marks.json; fail "two-part marks"; }
[ "$(how P001_SI P001-002)" = label ] && pass "a supplement's 'Supplementary Figure 2' is found for an SI-F2 anchor" || { cat index/marks.json; fail "supplementary label"; }
(python3 tools/mesh.py check || true) > c.txt; ! grep -q "P001-001: its loc phrase could not be found" c.txt && pass "a loc highlighted in one of a source's PDFs is not reported missing" || { cat c.txt; fail "two-part check"; }
! grep -q "P001-003: its loc phrase could not be found" c.txt && pass "a card with no loc phrase is not told its loc phrase is missing (1.14.7)" || { cat c.txt; fail "no-loc check"; }
fi
# 20. study profiles, independence of sources, the basis of relations, tables, the definitions miner, draft audit (1.15.0)
cp -r "$ROOT/demo-vault" "$T/sx"; cd "$T/sx"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*); S3=$(ls -d sources/P003*)
SRC1=$(ls $S1/P001-smith-*.md); SRC2=$(ls $S2/P002-garcia-*.md); SRC3=$(ls $S3/P003-own-*.md); K=$(ls findings/K001-*.md)
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && pass "a vault whose sources carry study profiles and whose relations state a basis is clean" || { cat build.txt; fail "1.15 clean"; }
sed -i '/^- design::/d;/^- sample::/d' $SRC2
(python3 tools/mesh.py check || true) > c.txt; grep -q "P002: study profile incomplete: add '- design::', '- sample::'" c.txt && pass "check asks an extracted paper for its study profile" || { cat c.txt; fail "study profile"; }
sed -i 's/^- doi:: \(.*\)$/- doi:: \1\n- design:: trial — capacity by microbalance\n- sample:: films of one thickness/' $SRC2
(python3 tools/mesh.py check || true) > c.txt; grep -q "P002: design 'trial' is not one of experiment, observational, reanalysis" c.txt && pass "check names the designs when one is not in the list" || { cat c.txt; fail "design vocabulary"; }
sed -i 's/^- design:: trial/- design:: experiment/' $SRC2
python3 tools/mesh.py schema | grep -q '"study_designs (what each can establish)"' && pass "schema lists the study designs and what each can establish" || fail "schema designs"
python3 tools/mesh.py independence K001 > i.txt; grep -q "2 sources, 2 independent groups: P001 | P003" i.txt && pass "independence counts the groups behind a finding" || { cat i.txt; fail "independence"; }
sed -i 's/^- authors:: own group$/- authors:: Smith A; Jones B/' $SRC3
(python3 tools/mesh.py check || true) > c.txt; grep -q "K001: graded probable, but its 2 supporting sources are not independent (P001 and P003 share authors Smith A, Jones B), so they count once" c.txt && pass "a finding above tentative whose sources share authors is flagged" || { cat c.txt; fail "shared authors"; }
python3 tools/mesh.py independence P001 P002 P003 | grep -q "^P001 + P003  (P001 and P003 share authors Smith A, Jones B)$" && pass "independence groups a set of sources" || { python3 tools/mesh.py independence P001 P002 P003; fail "independence sources"; }
python3 tools/mesh.py health > h.txt; grep -q "K001 .*probable, but its 2 sources are not independent" h.txt && pass "health lists the finding for regrading" || { grep -n "K001" h.txt; fail "health independence"; }
sed -i 's/^- authors:: Smith A; Jones B$/- authors:: own group/' $SRC3
mkdir -p data-sets; cat > data-sets/D001-batch-rebinding-results.md <<'CARD'
---
type: dataset
status: on-request
updated: 2026-11-22
---
# Batch rebinding capacities of imprinted films in water

**What it is.** Binding capacities for [[analyte-x]] measured by batch rebinding on imprinted films in [[water]], used by both studies.

## Codes
- id:: D001
- name:: Shared rebinding data
- size:: 9 films
- access:: from the authors on request
- concepts:: [[binding-capacity]], [[temperature]]
- used_by:: [[P001]] — the measurements behind its capacity results
- used_by:: [[P003]] — reanalysed
CARD
(python3 tools/mesh.py check || true) > c.txt; grep -q "K001: graded probable, but its 2 supporting sources are not independent (P001 and P003 both use the data set D001 (Shared rebinding data))" c.txt && pass "sources that share a data-set card count once" || { cat c.txt; fail "shared data"; }
grep -q "P003-002: 'replicates:: P001-004', but P001 and P003 both use the data set D001 (Shared rebinding data): a result from the same data is not an independent replication" c.txt && pass "a replication from the same data is questioned" || { cat c.txt; fail "replicates same data"; }
sed -i 's/^- against::$/- against::\n- independent:: [[P001]], [[P003]] — separate films measured in separate runs; the shared file only pools them/' $K
(python3 tools/mesh.py check || true) > c.txt; ! grep -q "K001: graded probable, but" c.txt && python3 tools/mesh.py independence K001 | grep -q "2 independent groups: P001 | P003" && pass "a finding can declare two sources independent, with the reason" || { cat c.txt; fail "independent waiver"; }
rm data-sets/D001-*.md; sed -i '/^- independent::/d' $K
sed -i 's/^- affects:: \[\[film-thickness\]\] — tested: /- affects:: [[film-thickness]] — /' concepts/temperature.md
(python3 tools/mesh.py check || true) > c.txt; grep -q "temperature: 'affects::' film-thickness states no basis: start the reason with tested, correlational, proposed or inferred" c.txt && pass "a relation with no stated basis is flagged" || { cat c.txt; fail "relation basis"; }
sed -i 's/^- affects:: \[\[film-thickness\]\] — /- affects:: [[film-thickness]] — tested: /' concepts/temperature.md
sed -i 's/^- design:: experiment/- design:: observational/' $SRC1
(python3 tools/mesh.py check || true) > c.txt; grep -q "temperature: 'affects::' film-thickness says tested, but no source it cites is recorded as an experiment (P001 observational)" c.txt && pass "'tested' needs a source that is an experiment" || { cat c.txt; fail "tested needs experiment"; }
sed -i 's/^- design:: observational/- design:: experiment/' $SRC1
python3 tools/mesh.py facts temperature | grep -q "^effect: temperature → film-thickness (.*basis tested) P001-005" && python3 tools/mesh.py facts swelling | grep -q "^effect: swelling → binding-capacity (.*basis proposed)" && pass "facts shows the basis of each relation" || { python3 tools/mesh.py facts temperature swelling | grep effect; fail "facts basis"; }
case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) ;; *)  # a pipe whose reading end is already closed: every write fails at once
python3 -c 'import os, subprocess, sys; r, w = os.pipe(); os.close(r); p = subprocess.run([sys.executable, "tools/mesh.py", "help"], stdout=w, stderr=subprocess.PIPE); sys.stderr.write(p.stderr.decode()); sys.exit(p.returncode or bool(p.stderr))' 2> pipe.txt && pass "a reader that stops early does not make the tooling fail" || { cat pipe.txt; fail "broken pipe"; } ;;
esac
python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py table K001 > t.txt
grep -q "^# Evidence table: K001 " t.txt && grep -q "^| Smith & Jones (2021) P001 | experiment | imprinted polymer films, three per condition | P001-003 | for | .* | binding-capacity = 4.2 ± 0.3 (± unspecified, n = 3) | temperature = 25 degC; solvent = water | P001-002 | .* | p. 1 |$" t.txt && pass "table gives one row per evidence card with study, design, sample, result, conditions, method and page" || { cat t.txt; fail "evidence table"; }
grep -q "^\*\*Independence.\*\* 2 sources in 2 independent groups: P001 | P003\.$" t.txt && grep -q "^- experiment: the investigators set the conditions" t.txt && pass "the evidence table states independence and what each design can establish" || { cat t.txt; fail "table footer"; }
python3 tools/mesh.py table binding-capacity relations > t.txt
grep -q "^| temperature | binding-capacity | .* | tested | " t.txt && grep -q "^| swelling | binding-capacity | .* | proposed | P001-007 | P001 experiment | " t.txt && grep -q "^- X001 \[explained\]" t.txt && pass "the relations table gives direction, basis, evidence and designs, and what is unresolved" || { cat t.txt; fail "relations table"; }
python3 tools/mesh.py table binding-capacity definitions --out notes/tables/binding-capacity.md > /dev/null
grep -q "^| Garcia & Chen (2023) \[\[P002-garcia-2023-binding-retained-acetonitrile\\\\|P002\]\] | none carded | \[\[P002-001-capacity-measured-by-qcm\\\\|P002-001\]\]: .* | quartz-crystal-microbalance | " notes/tables/binding-capacity.md && pass "the definitions table says how each source measures a concept, and --out writes it with links" || { cat notes/tables/binding-capacity.md; fail "definitions table"; }
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors, 0 warnings" build.txt && pass "a saved table in notes/ leaves the vault clean" || { cat build.txt; fail "table in notes"; }
python3 tools/mesh.py discover definitions > d.txt
grep -q "binding-capacity is measured differently in P001 (batch-rebinding-assay) and P002 (quartz-crystal-microbalance): their values compare only if the two measures agree" d.txt && pass "the definitions miner finds a quantity measured differently across sources" || { cat d.txt; fail "definitions measure"; }
grep -q "Tension X001 sets sources against each other on binding-capacity, which they do not define or measure alike (measured differently in P001 and P002)" d.txt && pass "it points a tension at the difference in measure between its sides" || { cat d.txt; fail "definitions clash"; }
printf -- '---\ntype: definition\nstatus: reported\nupdated: 2026-11-22\n---\n# Binding capacity is defined as mass uptake per unit area of film\n\n[[binding-capacity|Binding capacity]] is taken as the mass of analyte taken up per unit area. **Source:** Garcia & Chen 2023, p. 1.\n\n## Codes\n- id:: P002-009\n- concepts:: [[binding-capacity]]\n- anchor:: [[P002_text#^b0002]]\n' > $S2/P002-009-capacity-defined-per-area.md
printf -- '---\ntype: definition\nstatus: reported\nupdated: 2026-11-22\n---\n# Binding capacity is defined as analyte removed from solution per gram of film\n\n[[binding-capacity|Binding capacity]] is taken as the amount removed from solution per gram. **Source:** Smith & Jones 2021, p. 1.\n\n## Codes\n- id:: P001-012\n- concepts:: [[binding-capacity]]\n- anchor:: [[P001_text#^b0003]]\n' > $S1/P001-012-capacity-defined-per-gram.md
for c in film-swelling-ratio:"The fractional increase in film thickness on taking up solvent." swelling-degree:"The fractional increase in film thickness when solvent is taken up."; do n=${c%%:*}; printf -- '---\ntype: concept\naliases: ["%s"]\nupdated: 2026-11-22\n---\n# %s\n\n**Definition.** %s\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: %s\n- kind:: variable\n- unit:: 1\n' "$n" "$n" "${c#*:}" "$n" > concepts/$n.md; done
sed -i 's/^\(- concepts:: .*\)$/\1, [[film-swelling-ratio]]/' $S1/P001-005-*.md; sed -i 's/^\(- concepts:: .*\)$/\1, [[swelling-degree]]/' $S2/P002-007-*.md
python3 tools/mesh.py discover definitions > d.txt; python3 tools/mesh.py health > dh.txt
# 2.2.0: a term defined differently, and two names for one thing, are housekeeping: health lists them, discovery does not
! grep -q "definitions:term:" d.txt && grep -q "\`definitions:term:binding-capacity\` · asks for a definition" dh.txt && pass "it finds one term defined differently by two sources" || { cat dh.txt; fail "definitions term"; }
! grep -q "definitions:names:" d.txt && grep -q "\`definitions:names:film-swelling-ratio~swelling-degree\` · asks for a definition" dh.txt && pass "it finds two names that may be one thing" || { cat dh.txt; fail "definitions names"; }
python3 tools/mesh.py table binding-capacity definitions | grep -q "| P002-009: Binding capacity is defined as mass uptake per unit area of film | " && pass "the definitions table lists each source's definition cards" || fail "definitions table defs"
cat > $S1/P001_refs.md <<'TXT'
# P001 references

## 1
- authors:: Lee, K.; Park, J.
- year:: 2015
- title:: Hydrogel swelling scales with temperature
- journal:: J. Appl. Polym. Sci.
- volume:: 98
- pages:: 101--109
- kind:: article
- cited_at:: b0005
TXT
python3 tools/mesh.py cite P001 > /dev/null; python3 tools/mesh.py build > /dev/null
cat > "$T/draft.md" <<'TXT'
# Background

Smith and Jones (2021) reported a binding capacity of 4.2 at 25 °C in water. Garcia and Chen (2023) found a capacity of 2.9 in acetonitrile. Swelling causes the loss of binding capacity (Smith and Jones, 2021).

Hydrogels swell more when warm (Lee and Park, 2015). Others disagree (Nobody et al., 2019). The capacity in water was confirmed later [1].

## References

1. Smith, A. & Jones, B. Temperature dependence of analyte X binding by an imprinted polymer film. J. Test Mater. 12, 100-108 (2021).
TXT
python3 tools/mesh.py draft "$T/draft.md" > a.txt
grep -q "^§2.1  Smith and Jones (2021) reported a binding capacity of 4.2 at 25 °C in water\.$" a.txt && grep -A3 "^§2.1 " a.txt | grep -q "cites: P001 Smith & Jones (2021): in the brain" && grep -A4 "^§2.1 " a.txt | grep -q "numbers: 4.2 on P001-003" && pass "draft finds the cited source, the concepts and the card that holds a number" || { cat a.txt; fail "draft supported"; }
grep -A8 "^§2.2 " a.txt | grep -q "number 2.9 is on no card: check it on the page or mark it unverified" && pass "draft flags a number that is on no card" || { cat a.txt; fail "draft number"; }
grep -A8 "^§2.3 " a.txt | grep -q "causal wording ('causes'): the brain records swelling → binding-capacity as proposed, not tested" && pass "draft flags causal wording beyond the recorded basis" || { cat a.txt; fail "draft causal"; }
grep -A3 "^§3.1 " a.txt | grep -q "R0001 Lee & Park (2015): NOT in the brain, known only through P001" && grep -q "^Cited second-hand .*R0001 Lee & Park (2015)" a.txt && pass "draft flags a work the brain knows only second-hand" || { cat a.txt; fail "draft second-hand"; }
grep -A3 "^§3.2 " a.txt | grep -q "cites Nobody et al. (2019): not in the brain, so it cannot be checked here" && pass "draft flags a citation that is not in the brain" || { cat a.txt; fail "draft unknown"; }
grep -A3 "^§3.3 " a.txt | grep -q "cites: P001 Smith & Jones (2021): in the brain" && pass "draft resolves a numbered citation through the draft's own reference list" || { cat a.txt; fail "draft numbered"; }
# 21. reports: each assembled from the cards into one dated document (1.16.0)
cp -r "$ROOT/demo-vault" "$T/rp"; cd "$T/rp"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*); S3=$(ls -d sources/P003*); D=$(date +%F)
python3 tools/mesh.py report > r.txt; grep -q "^  frontier  *Frontier map: Where is a discovery most likely?" r.txt && grep -q "^0 written so far" r.txt && pass "report lists the kinds and what has been written" || { cat r.txt; fail "report list"; }
python3 tools/mesh.py report frontier > r.txt; F=reports/$D-frontier.md
grep -q "written: reports/$D-frontier.md" r.txt && grep -q "^| 1 | \[\[G002-no-thickness-data-in-acetonitrile\\\\|G002\]\] Film thickness has never been measured in acetonitrile.* | research gap (a logged search found no answer) | normal | .* | Ellipsometry" $F && grep -q "^(to write: three to six sentences" $F && pass "the frontier map ranks what is open, with what would settle each" || { cat r.txt; cat $F; fail "frontier"; }
grep -q "^| [0-9]* | \[\[P001-009-equilibrium-assumed-within-60-min\\\\|P001-009\]\] .*(\`assumptions:P001-009\`) | signal: assumptions | " $F && pass "discovery signals in a report link their cards" || { cat $F; fail "frontier signals"; }
sed -i 's/^(to write: three to six sentences.*$/G002 is the place to work: nothing else is open./' $F
python3 tools/mesh.py report frontier > r.txt; grep -q "Reading kept" r.txt && grep -q "^G002 is the place to work: nothing else is open\.$" $F && pass "a report run again the same day keeps the Reading already written" || { cat r.txt; fail "reading kept"; }
sed -i 's/^- when:: \[\[temperature\]\] = 25 degC$/- when:: [[temperature]] = 45 degC/' $S3/P003-001-*.md
python3 tools/mesh.py contradictions add values:P001-004~P003-001 --by "import P003" > /dev/null; V=$(ls contradictions/V001-*.md)
python3 tools/mesh.py contradictions confirm V001 conflict "both at 45 degC in water" --by "second reader" > /dev/null
sed -i 's/^\*\*Ways out\.\*\* (to write.*$/**Ways out.** The own films may have been heated for longer; heating time is on neither card./' $V
python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py report contradictions > r.txt; F=reports/$D-contradictions.md
grep -q "^## V001 " $F && grep -q "^## X001 " $F && grep -q "^| Smith & Jones (2021) \[\[P001-smith-2021-temperature-binding-water\\\\|P001\]\] | experiment | .* | \[\[P001-004-capacity-1-3-at-45c-water\\\\|P001-004\]\] | " $F && pass "the dossier lays out the sides of each contradiction and tension" || { cat $F; fail "dossier sides"; }
grep -q "^- \*\*Independence:\*\* the sides come from 2 independent groups of sources$" $F && grep -q "^- \*\*How obtained" $F && grep -q "^The own films may have been heated for longer" $F && grep -q "^Nothing yet: no hypothesis, theory, seed or experiment links it\.$" $F && pass "it says what differs between the sides, the ways out and what works on it" || { cat $F; fail "dossier differences"; }
python3 tools/mesh.py report contradictions V001 > /dev/null; [ -f reports/$D-contradictions-V001.md ] && ! grep -q "^## X001 " reports/$D-contradictions-V001.md && pass "a dossier can be made for one contradiction" || fail "dossier one"
python3 tools/mesh.py report frontier > /dev/null; grep -q "^| 1 | \[\[V001-.*\\\\|V001\]\] .* | open contradiction | " reports/$D-frontier.md && pass "an open contradiction tops the frontier map" || { cat reports/$D-frontier.md; fail "frontier contradiction"; }
python3 tools/mesh.py report theories > /dev/null; F=reports/$D-theories.md
grep -q "^No theory cards yet" $F && grep -q "^| \[\[P001-007-swelling-distorts-cavities\\\\|P001-007\]\] | Smith & Jones (2021) | " $F && pass "with no theories, the scorecard lists the claims a theory pass would start from" || { cat $F; fail "theories none"; }
mkdir -p theories
printf -- '---\ntype: theory\nstatus: active\nupdated: 2026-11-21\n---\n# Capacity loss on heating is solvent uptake swelling the network\n\n**Core claim.** Heating raises [[water]] uptake, the film swells and the cavities distort, so [[binding-capacity]] falls.\n\n## Discriminating predictions\nNo loss in a solvent that does not swell the film.\n\n## Codes\n- id:: T001\n- explains:: [[K001]], [[X001]]\n- rivals:: [[T002]]\n- concepts:: [[binding-capacity]], [[swelling]], [[water]], [[temperature]]\n' > theories/T001-solvent-uptake-swelling-account.md
printf -- '---\ntype: theory\nstatus: active\nupdated: 2026-11-21\n---\n# Capacity loss on heating is thermal damage to the cavities\n\n**Core claim.** Heat itself deforms the imprinted cavities permanently, so [[binding-capacity]] falls whatever the solvent.\n\n## Codes\n- id:: T002\n- explains:: [[K001]]\n- conflicts_with:: [[X001]] — capacity is unchanged on heating in acetonitrile\n- rivals:: [[T001]]\n- concepts:: [[binding-capacity]], [[temperature]]\n' > theories/T002-thermal-cavity-damage-account.md
python3 tools/mesh.py build > /dev/null; python3 tools/mesh.py report theories > /dev/null
grep -q "^| \[\[X001-does-heat-or-solvent-uptake-lower-capacity\\\\|X001\]\] | explained | E | C | " $F && grep -q "^- \[\[X001-.*|X001\]\] .*: T001 explains, T002 conflicts$" $F && grep -q "^Every pair of theories is separated by at least one card\.$" $F && grep -q "^- \[\[T001-.*|T001\]\]: No loss in a solvent that does not swell the film\.$" $F && pass "the scorecard sets each theory against each finding and shows what separates them" || { cat $F; fail "theories scorecard"; }
python3 tools/mesh.py report causal > /dev/null; F=reports/$D-causal.md
grep -q "^4 directed relations: 2 tested, 1 data, 1 proposed\.$" $F && grep -q "^flowchart LR$" $F && grep -q "^    n[0-9]* -->|tested.*| n[0-9]*$" $F && grep -q "^    n[0-9]* -\.->|proposed| n[0-9]*$" $F && pass "the causal map counts relations by basis and draws them" || { cat $F; fail "causal map"; }
grep -q "^| \[\[swelling\\\\|Swelling\]\] → \[\[binding-capacity\\\\|Binding capacity\]\] | proposed | — | H001.* | — | an experiment that sets Swelling and measures Binding capacity |$" $F && grep -q "→ \[\[binding-capacity|Binding capacity\]\]: no effect found in \[\[P002-004" $F && pass "it lists relations that carry weight without a test, and effects looked for and not found" || { cat $F; fail "causal weight"; }
python3 tools/mesh.py report causal --focus swelling > /dev/null; grep -q "^1 directed relations involving swelling: 1 proposed\.$" reports/$D-causal-swelling.md && pass "a report can be focused on one concept" || { cat reports/$D-causal-swelling.md; fail "causal focus"; }
python3 tools/mesh.py report robustness > /dev/null; F=reports/$D-robustness.md
grep -q "^| \[\[K001-capacity-falls-on-heating-in-water\\\\|K001\]\] | .* | probable | 2: P001 P003 | 2 | experiment | 4 for, 0 against | .*one kind of design" $F && grep -q "^## Claims the brain knows only second-hand$" $F && grep -q "^| \[\[P002-garcia-2023-binding-retained-acetonitrile\\\\|P002\]\] | Garcia & Chen (2023) | paper | integrated | experiment | " $F && pass "the robustness audit lists each finding's sources, groups, designs and weak points" || { cat $F; fail "robustness"; }
mkdir -p data-sets; printf -- '---\ntype: dataset\nstatus: open\nupdated: 2026-11-22\n---\n# Film thickness and capacity of imprinted films in two solvents\n\n**What it is.** Ellipsometry and rebinding measurements on imprinted films, released by the authors.\n\n## Codes\n- id:: D001\n- name:: Film thickness data\n- size:: 12 films\n- access:: public repository\n- concepts:: [[film-thickness]], [[acetonitrile]], [[swelling]], [[binding-capacity]]\n- used_by:: [[P001]] — its thickness measurements\n' > data-sets/D001-film-thickness-data.md
python3 tools/mesh.py build > /dev/null; python3 tools/mesh.py report methods > /dev/null; F=reports/$D-methods.md
grep -q "^| \[\[batch-rebinding-assay\\\\|Batch rebinding assay\]\] | 2: P001 P003 | binding-capacity | " $F && grep -q "^\*\*Used by one source only\*\*.*Quartz crystal microbalance\]\] (P002)" $F && grep -q "is measured differently in" $F && pass "the methods landscape lists techniques, who uses them and what is not measured alike" || { cat $F; fail "methods"; }
grep -q "^\*\*\[\[G002-no-thickness-data-in-acetonitrile|G002\]\] \[gap, confirmed, priority normal\]" $F && grep -A1 "^\*\*\[\[G002-" $F | grep -q "^- \[\[D001-film-thickness-data|D001\]\] Film thickness data (open) · shares acetonitrile, film-thickness, swelling$" && pass "it matches accessible data sets to the open questions they might answer" || { cat $F; fail "methods data"; }
v=$(ls contradictions/V001-*.md); e=$(grep -o "P00[0-9]-[0-9][0-9][0-9]-[a-z0-9-]*" "$v" | head -1); ef=$(ls sources/*/$e.md)
sed -i.bak "s/^## Codes$/## Codes\n- uses_data:: [[D001-film-thickness-data]] — its films are in this data set/" "$ef"; rm -f "$ef.bak"
python3 tools/mesh.py build > /dev/null; python3 tools/mesh.py report methods > /dev/null
grep -A1 "^\*\*\[\[V001-" $F | grep -q "^- \[\[D001-film-thickness-data|D001\]\] Film thickness data (open) · used by its evidence: \[\[$e|${e:0:8}\]\]$" && pass "it lists first the data sets an open question's own evidence uses" || { cat $F; fail "methods named data"; }
python3 tools/mesh.py report novelty "Does film thickness change binding capacity in acetonitrile?" > r.txt; F=$(ls reports/$D-novelty-does-film-*.md)
grep -q "Concepts the brain recognises in it:\*\* \[\[acetonitrile|Acetonitrile\]\], \[\[binding-capacity|Binding capacity\]\], \[\[film-thickness|Film thickness\]\]\.$" $F && grep -q "^- \[\[G002-no-thickness-data-in-acetonitrile|G002\]\] \[gap, confirmed\]" $F && grep -q '("Acetonitrile".*) AND ("Binding capacity".*) AND ("Film thickness"' $F && grep -q "^## Rung 1: in papers you already hold" $F && pass "the novelty check finds the concepts, what already answers or asks it, and a query for the literature" || { cat r.txt; cat $F; fail "novelty"; }
python3 tools/mesh.py report novelty H001 > /dev/null && [ -f reports/$D-novelty-H001.md ] && pass "a novelty check takes a hypothesis or seed card" || fail "novelty card"
python3 tools/mesh.py report changes --since 2020-01-01 > /dev/null; F=reports/$D-changes.md
grep -q "^Changes from 2020-01-01 to $D\.$" $F && grep -q "^\*\*Contradictions (1)\*\*$" $F && grep -q "K001\]\] .*: new, probable (2026-11-20)" $F && grep -q "^- \[\[G002-.*|G002\]\]: 2026-11-21 P002 — untouched" $F && grep -q "^- 2026-11-20 brain mesh created$" $F && grep -q "open contradiction nothing works on: \[\[V001-" $F && pass "the digest lists new cards, status changes, decisions, the log and what waits for the user" || { cat $F; fail "changes"; }
python3 tools/mesh.py report changes --since P003 > r.txt 2>&1 && grep -q "^Changes from 2026-11-2[0-9] to $D\.$" $F && pass "the digest can start from when a source was added" || { cat r.txt; fail "changes since source"; }
rm -rf reports; python3 tools/mesh.py report all > r.txt; [ "$(ls reports/*.md | wc -l)" = 8 ] && pass "report all writes the eight reports that need no argument" || { cat r.txt; fail "report all"; }
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && grep -q "^\*\*Reports\*\* .*\[\[$D-frontier|Frontier map, $D\]\]" MAP.md && pass "MAP links the latest report of each kind, and the vault builds with reports in it" || { cat build.txt; grep -n Reports MAP.md; fail "reports in MAP"; }
python3 tools/mesh.py report weather > r.txt 2>&1 && fail "an unknown report kind was accepted" || grep -q "kind 'weather' is not one of frontier, contradictions" r.txt && pass "an unknown report kind is refused" || fail "report kind"
# 22. large files are linked, not committed; ingest/ is a drop folder git ignores (1.17.0)
if command -v git > /dev/null; then
  cp -r "$ROOT/demo-vault" "$T/lg"; cd "$T/lg"; cp "$MESH" tools/mesh.py
  printf '__pycache__/\n' > .gitignore; python3 "$MESH" upgrade . > /dev/null
  grep -q "^ingest/$" .gitignore && pass "upgrade adds the ingest/ drop folder to .gitignore" || { cat .gitignore; fail "ingest ignored"; }
  git init -q --bare "$T/lg.git"; git init -q -b main .; git config user.email t@t; git config user.name t; git remote add origin "$T/lg.git"
  git add -A > /dev/null; git commit -qm init; git push -q -u origin main 2> /dev/null
  git clone -q -b main "$T/lg.git" "$T/lg2"; git -C "$T/lg2" config user.email u@u; git -C "$T/lg2" config user.name u
  python3 -c "import json; c = json.load(open('MESH.json')); c['large_file_mb'] = 0.002; json.dump(c, open('MESH.json', 'w'), indent=1)"
  python3 tools/mesh.py linked --all > lk.txt; grep -q "^linked: 2 file(s) newly linked" lk.txt && grep -q "^| P001.pdf | 0.0 | [0-9a-f]\{64\} | " ledger/linked-files.md && ! grep -q "P001_marked" ledger/linked-files.md && grep -q "^sources/\*/P\*_marked.pdf$" .gitignore && grep -q "^sources/P001\*/P001.pdf$" .gitignore && pass "linked --all links the originals over the limit and lists them in .gitignore; marked copies are ignored as a kind" || { cat lk.txt ledger/linked-files.md .gitignore; fail "linked --all"; }
  python3 tools/mesh.py sync "link large files" > "$T/lg-s.txt" 2>&1; [ -z "$(git ls-files sources | grep '\.pdf$')" ] && [ -z "$(git -C "$T/lg.git" ls-tree -r --name-only main sources | grep '\.pdf$')" ] && [ -f "$(ls -d sources/P001*)/P001.pdf" ] && pass "sync stops tracking linked files but keeps them in the folder" || { cat "$T/lg-s.txt"; git ls-files sources | grep pdf; fail "linked untracked"; }
  (cd "$T/lg2" && python3 tools/mesh.py sync > "$T/lg2-s.txt" 2>&1); S2=$(ls -d "$T"/lg2/sources/P001*)
  [ -f "$S2/P001.pdf" ] && [ -f "$S2/P001_marked.pdf" ] && grep -q "^linked: restored 2 linked file(s) from git history" "$T/lg2-s.txt" && [ -z "$(git -C "$T/lg2" status --porcelain)" ] && pass "another copy of the vault gets back from history the originals a pull stopped tracking, and builds its own marked copies" || { cat "$T/lg2-s.txt"; ls "$S2"; git -C "$T/lg2" status --porcelain; fail "linked restore on pull"; }
  rm "$S2/P001.pdf"; (cd "$T/lg2" && python3 tools/mesh.py linked --restore) | grep -q "^linked --restore: 1 restored from git history$" && [ -f "$S2/P001.pdf" ] && pass "linked --restore brings back a linked file from history" || fail "linked --restore"
  S1=$(ls -d sources/P001*); mv "$S1/P001.pdf" "$T/p1.pdf"
  (python3 tools/mesh.py check || true) > "$T/lg-c.txt"; grep -q "^note  P001: P001.pdf is a linked file (kept out of git) and is not in this copy of the vault; .* otherwise get it from " "$T/lg-c.txt" && ! grep -q "^warn .*P001.pdf is a linked file" "$T/lg-c.txt" && pass "check notes an absent linked original and where to get it, without counting it as a warning" || { cat "$T/lg-c.txt"; fail "check linked absent"; }
  python3 tools/mesh.py linked --verify > "$T/lg-v.txt" 2>&1 && fail "linked --verify passed with a file missing" || { grep -q "^missing  P001.pdf" "$T/lg-v.txt" && pass "linked --verify reports a missing original" || { cat "$T/lg-v.txt"; fail "verify missing"; }; }
  cp "$T/p1.pdf" "$S1/P001.pdf"; python3 tools/mesh.py linked --verify > "$T/lg-v.txt" 2>&1 && grep -q "2 of 2 linked files present and unchanged" "$T/lg-v.txt" && pass "linked --verify passes once the original is back" || { cat "$T/lg-v.txt"; fail "verify ok"; }
  head -c 50000 /dev/urandom > big.bin; python3 tools/mesh.py sync "a stray large file" > "$T/lg-s.txt" 2>&1 && fail "sync committed a large file outside the sources" || { grep -q "would be committed: big.bin" "$T/lg-s.txt" && [ -z "$(git ls-files big.bin)" ] && pass "sync refuses a large file outside the source folders" || { cat "$T/lg-s.txt"; fail "sync large stray"; }; }
  mkdir -p ingest; mv big.bin ingest/; python3 tools/mesh.py sync "papers waiting in ingest" > "$T/lg-s.txt" 2>&1; [ -z "$(git ls-files ingest)" ] && grep -q "sync: committed\|up to date" "$T/lg-s.txt" && pass "papers in ingest/ are never committed" || { cat "$T/lg-s.txt"; fail "ingest committed"; }
  python3 -c "
import fitz, os
d = fitz.open(); p = d.new_page(); p.insert_text((50, 72), 'A long paper about binding in water.', fontsize=11); d.embfile_add('blob.bin', os.urandom(20000)); d.save('ingest/big.pdf')"
  python3 tools/mesh.py anchor P004 ingest/big.pdf > "$T/lg-a.txt" 2>&1; grep -q "^linked P004.pdf (0.0 MB, over the 0.002 MB limit)" "$T/lg-a.txt" && grep -q "^| P004.pdf | " ledger/linked-files.md && grep -q "^sources/P004\*/P004.pdf$" .gitignore && pass "anchor links a source file over the limit" || { cat "$T/lg-a.txt"; fail "anchor links"; }
fi
# 23. a small context: a question command, ranked search, short views (1.18.0)
cp -r "$ROOT/demo-vault" "$T/ak"; cd "$T/ak"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py ask "Does heating lower the binding capacity of imprinted films in water?" > a.txt
grep -q "^Concepts: Binding capacity \[binding-capacity\] (19 evidence cards)" a.txt && grep -q "^K001 \[finding, probable\] In water" a.txt && grep -q "^temperature → binding-capacity: lowers, basis tested" a.txt && grep -q "^P001-004 \[observation, measured\] Smith & Jones (2021) · " a.txt && grep -q "^  - In water it falls from 4.2 to 1.3" a.txt && pass "ask finds a question's concepts and returns conclusions, hub facts, relations and ranked evidence" || { cat a.txt; fail "ask"; }
python3 tools/mesh.py ask "What sets binding capacities?" | grep -q "^Concepts: Binding capacity \[binding-capacity\]" && pass "ask recognises a concept in the plural" || fail "ask plural"
python3 tools/mesh.py ask "binding capacity" --budget 600 > a.txt; [ "$(wc -c < a.txt)" -le 2600 ] && grep -q "^## Evidence, most relevant first: .* ([0-9]* of [0-9]*)$" a.txt && pass "ask keeps to its budget and says how much it left out" || { wc -c a.txt; cat a.txt; fail "ask budget"; }
python3 tools/mesh.py ask "What does X001 say?" --budget 800 > a.txt; grep -q "^Named: X001 \[tension, explained\]" a.txt && grep -A2 "^## Evidence" a.txt | tail -2 | grep -q "^P002-005 \|^P001-007 " && pass "a card the question names is shown, and its own sides come first" || { cat a.txt; fail "ask named"; }
python3 tools/mesh.py ask --concepts swelling | grep -q "^Concepts: Swelling \[swelling\]" && pass "ask takes concepts by name" || fail "ask concepts"
python3 tools/mesh.py ask "zebra quantum" > a.txt 2>&1 && fail "a question nothing matches gave an answer" || grep -q "nothing in the brain matches" a.txt && pass "ask says when nothing in the brain matches" || { cat a.txt; fail "ask nothing"; }
python3 tools/mesh.py find "binding capacity" | head -1 | grep -q "^binding-capacity	concept" && python3 tools/mesh.py find swelling | head -1 | grep -q "^swelling	concept" && pass "find puts the concept named first, then the most relevant cards" || { python3 tools/mesh.py find "binding capacity" | head -5; fail "find ranked"; }
python3 tools/mesh.py show binding-capacity > s.txt; python3 tools/mesh.py show binding-capacity --all > sa.txt
grep -q "^(generated list of [0-9]* lines, every card that uses this concept" s.txt && grep -q "^USED BY 24 cards (15 shown: " s.txt && [ "$(grep -c "^  [A-Z][0-9]*	\|^  P00" s.txt)" = 15 ] && ! grep -q "generated list of" sa.txt && grep -q "^\*\*Evidence: " sa.txt && [ "$(wc -c < s.txt)" -lt "$(wc -c < sa.txt)" ] && pass "show cuts a hub's generated list and ranks what uses it; --all prints everything" || { head -40 s.txt; fail "show short"; }
python3 tools/mesh.py table binding-capacity --limit 3 > t.txt; grep -q "^Showing 3 of 14 rows: the most relevant from each source in turn" t.txt && [ "$(grep -c "^| .* (20[0-9][0-9]) P00" t.txt)" = 3 ] && [ "$(python3 tools/mesh.py table binding-capacity --limit 0 | grep -c "^| .* (20[0-9][0-9]) P00")" = 14 ] && pass "table shows the most relevant rows from each source, and every row with --limit 0" || { cat t.txt; fail "table limit"; }
python3 tools/mesh.py place P003 > p.txt; grep -q "^Where P003's evidence goes, by the card it bears on" p.txt && grep -q "^K001 \[finding/probable\] .* — 5 cards$" p.txt && grep -q "^   P003-004 (0\.[0-9]*) -> OUTSIDE the finding's scope" p.txt && python3 tools/mesh.py place P003 --by-card | grep -q "^P003-001 \[observation\]" && pass "place groups a source's evidence by the card it bears on; --by-card lists it card by card" || { cat p.txt; fail "place grouped"; }
# 24. extraction agents split their batches at the same moment (issue #25)
cp -r "$ROOT/demo-vault" "$T/ps"; cd "$T/ps"; cp "$MESH" tools/mesh.py
python3 -c "
for pid in ('P001', 'P002'):
    out = []
    for k in range(101, 141):
        out.append(f'=== {pid}-{k:03d}-parallel-card-{k}\n---\ntype: observation\nstatus: measured\nupdated: 2026-01-01\n---\n# Parallel card {k} of {pid}\n\nA statement numbered {k} about {pid}.\n\n## Codes\n- missing:: method — a test card\n- anchor:: [[{pid}_text#^b0001]]\n- loc:: \"test\"\n')
    open(f'b-{pid}.md', 'w', encoding='utf-8').write('\n'.join(out))"
python3 tools/mesh.py split b-P001.md > s1.txt 2>&1 & python3 tools/mesh.py split b-P002.md > s2.txt 2>&1 & wait
[ "$(ls $(ls -d sources/P001*)/P001-1[0-4][0-9]-parallel-card-*.md | wc -l)" = 40 ] && [ "$(ls $(ls -d sources/P002*)/P002-1[0-4][0-9]-parallel-card-*.md | wc -l)" = 40 ] && grep -q "40 cards written" s1.txt && grep -q "40 cards written" s2.txt && [ -z "$(ls index/.new* 2> /dev/null)" ] && pass "two split runs at once each write all their cards and leave no temporary file" || { cat s1.txt s2.txt; ls index/.new* 2> /dev/null; fail "parallel split"; }
# 25. zoom: the brain as a hierarchy, disclosed on a need-to-know basis (1.19.0)
cp -r "$ROOT/demo-vault" "$T/zm"; cd "$T/zm"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null; D=$(date +%F)
python3 tools/mesh.py zoom > z.txt; grep -q "^The brain: .* · 12 concepts in 2 topics$" z.txt && grep -q "^1\. topic:binding-capacity — Binding capacity · " z.txt && grep -q "^   9 concepts · 24 evidence · findings K001 probable · open G002 · [0-9]* signals · heat [0-9.]* · explored never$" z.txt && grep -q "^topic:binding-capacity × topic:solvent: [0-9]* cards hold concepts of both$" z.txt && pass "zoom shows the topics, hottest first, and where they meet" || { cat z.txt; fail "zoom brain"; }
python3 tools/mesh.py zoom topic:solvent > z.txt; grep -q "^Topic: solvent · 3 concepts · " z.txt && grep -q "^## Concepts, most need to know first" z.txt && grep -q "^water (Water) · [0-9]* evidence" z.txt && grep -q "^topic:binding-capacity: [0-9]* cards, most through " z.txt && pass "zoom into a topic ranks its concepts and shows its joins" || { cat z.txt; fail "zoom topic"; }
python3 tools/mesh.py zoom topic:nosuch > z.txt 2>&1 && fail "zoom accepted an unknown topic" || grep -q "no topic 'nosuch'.*binding-capacity, solvent" z.txt && pass "zoom names the topics when one is unknown" || { cat z.txt; fail "zoom unknown"; }
python3 tools/mesh.py zoom binding-capacity > z.txt; grep -q "^Concept: Binding capacity \[binding-capacity\] · topic:binding-capacity · variable" z.txt && grep -q "^temperature → binding-capacity: lowers, basis tested" z.txt && grep -q "^K001 \[finding, probable\]" z.txt && grep -q "^## Evidence, most relied on first" z.txt && pass "zoom into a concept gives its hub, relations, conclusions, signals and evidence" || { cat z.txt; fail "zoom concept"; }
python3 tools/mesh.py zoom X001 > z.txt; grep -q "^X001 \[tension, explained\] Does heating itself lower binding capacity" z.txt && grep -q "^sides: P001-007 \[claim, inferred\] Smith & Jones (2021) · " z.txt && grep -q "^Possible explanations: 1\. Water uptake" z.txt && grep -q "working on it: E001, G002, H001" z.txt && pass "zoom into a tension gives its sides, ways out and what works on it" || { cat z.txt; fail "zoom card"; }
python3 tools/mesh.py zoom P001-004 > z.txt; grep -q "^## On the page" z.txt && grep -q "^value: binding-capacity = 1.3" z.txt && python3 tools/mesh.py zoom P001 | grep -q "^## Study" && pass "zoom reaches an evidence card's page, and a source's study" || { cat z.txt; fail "zoom evidence"; }
[ "$(python3 tools/mesh.py zoom --budget 300 | wc -c)" -le 1600 ] && pass "zoom keeps to its budget" || fail "zoom budget"
h0=$(python3 tools/mesh.py zoom | grep -A1 "topic:solvent —" | tail -1 | sed 's/.*heat \([0-9.]*\).*/\1/')
python3 tools/mesh.py zoom topic:solvent --explored "checked water and acetonitrile; nothing new" | grep -q "^explored: topic:solvent" && grep -q "^- $D topic:solvent — checked water and acetonitrile; nothing new$" ledger/explored.md && pass "zoom --explored records the branch worked" || fail "zoom explored"
python3 tools/mesh.py zoom > z.txt; h1=$(grep -A1 "topic:solvent —" z.txt | tail -1 | sed 's/.*heat \([0-9.]*\).*/\1/')
grep -A1 "topic:solvent —" z.txt | tail -1 | grep -q "explored $D$" && python3 -c "import sys; sys.exit(0 if float('$h1') < float('$h0') else 1)" && pass "a branch explored with nothing changed since counts for less" || { cat z.txt; echo "$h0 -> $h1"; fail "zoom stale"; }
python3 tools/mesh.py build | grep -q "check: 0 errors" && pass "the vault builds with the explored log in it" || fail "build explored"
sed -i "s/^- kind:: entity$/- kind:: entity\n- broader:: [[solvent]] — a solvent/" concepts/acetonitrile.md; python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py zoom acetonitrile | head -1 | grep -q "· topic:solvent ·" && pass "a broader:: link keeps a concept in its parent's topic" || { python3 tools/mesh.py zoom acetonitrile | head -2; fail "zoom broader"; }
# 25. page furniture is stripped from references; cite --update applies the checked list; cites:: ref N is linked (issues #26, #27)
cp -r "$ROOT/demo-vault" "$T/cu"; cd "$T/cu"; cp "$MESH" tools/mesh.py
S2=$(ls -d sources/P002*); S1=$(ls -d sources/P001*)
printf '\nREFERENCES AND NOTES ^b0090\n\n1. K. Lee, J. Park, J. Appl. Polym. Sci. 98, 101–109 (2015). 6 of 6 https://doi.org/10.0000/psl.2023.014 pnas.org Downloaded from https://www.pnas.org by 1.2.3.4 on April 5, 2024 from IP address 1.2.3.4. ^b0091\n' >> $S2/P002_text.md
python3 tools/mesh.py refs P002 > r.txt 2>&1; grep -A2 "^## 1$" $S2/P002_refs.md | grep -q "^- raw:: K. Lee, J. Park, J. Appl. Polym. Sci. 98, 101–109 (2015).$" && ! grep -q "doi:: 10.0000/psl.2023.014" $S2/P002_refs.md && pass "refs strips a page counter, a download stamp and the paper's own DOI from a reference" || { cat r.txt; cat $S2/P002_refs.md; fail "refs furniture"; }
cat > $S1/P001_refs.md <<'REFS'
# P001 reference list

## 1
- raw:: K. Lee, J. Park, J. Appl. Polym. Sci. 98, 101–109 (2015).
- authors:: Lee, K.; Park, J.
- year:: 2015
- title:: Hydrogel swelling scales with temperature
- journal:: J. Appl. Polym. Sci.
- volume:: 98
- pages:: 101--109
- doi:: 10.1000/lee.2015
- kind:: article
- cited_at:: b0001
REFS
cat > $S2/P002_refs.md <<'REFS'
# P002 reference list

## 1
- raw:: K. Lee, Hydrogel swelling scales with temperature J. Appl. Polym. Sci. (2015)
- authors:: Lee, K.
- year:: 2015
- title:: Hydrogel swelling scales with temperature J. Appl. Polym.
- kind:: book
- cited_at:: b0004

## 2
- raw:: P. Novak, Eur. Polym. J. 41, 230–238 (2005). https://doi.org/10.0000/psl.2023.014
- authors:: Novak, P.
- year:: 2005
- journal:: Eur. Polym. J.
- volume:: 41
- pages:: 230--238
- doi:: 10.0000/psl.2023.014
- kind:: article
- cited_at:: b0004

## 3
- raw:: D. Chen, Binding retainedx. Polymer Sensing Letters 4, 55–60 (2023).
- authors:: Chen, D.
- year:: 2023
- title:: Binding retainedx
- journal:: Polymer Sensing Letters
- volume:: 4
- pages:: 55--60
- kind:: article
- cited_at:: b0004
REFS
python3 tools/mesh.py cite P001 > /dev/null; python3 tools/mesh.py cite P002 > c.txt 2>&1
grep -q "refs 2 carry P002's own identifiers" c.txt && ! grep -lq "cited_by:: \[\[P002\]\] ref 2" references/*.md && pass "cite refuses a reference that carries the citing paper's own DOI" || { cat c.txt; grep -l "P002\]\] ref 2" references/*.md; fail "self citation"; }
DUP=$(grep -l "cited_by:: \[\[P002\]\] ref 1" references/*.md); [ "$(ls references/R*-lee-2015-* | wc -l)" = 2 ] && pass "an unchecked entry makes a duplicate card (the case --update repairs)" || { ls references; fail "duplicate setup"; }
E=$(ls $S2/P002-007-*.md); sed -i 's/^- id:: P002-007$/- id:: P002-007\n- cites:: ref 3 — a test of linking by number/' $E
python3 - <<'PY'
import re, glob
f = glob.glob("sources/P002*/P002_refs.md")[0]; t = open(f, encoding="utf-8").read()
t = t.replace("- raw:: K. Lee, Hydrogel swelling scales with temperature J. Appl. Polym. Sci. (2015)\n- authors:: Lee, K.\n- year:: 2015\n- title:: Hydrogel swelling scales with temperature J. Appl. Polym.\n- kind:: book",
              "- raw:: K. Lee, J. Park, J. Appl. Polym. Sci. 98, 101–109 (2015).\n- authors:: Lee, K.; Park, J.\n- year:: 2015\n- title:: Hydrogel swelling scales with temperature\n- journal:: J. Appl. Polym. Sci.\n- volume:: 98\n- pages:: 101--109\n- doi:: 10.1000/lee.2015\n- kind:: article")
t = t.replace("https://doi.org/10.0000/psl.2023.014\n", "\n").replace("- doi:: 10.0000/psl.2023.014\n", "").replace("- title:: Binding retainedx", "- title:: Binding retained in acetonitrile")
open(f, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py cite P002 --update > c.txt 2>&1
grep -q "retired:: merged into \[\[R0001-lee-2015" $DUP && grep -q "cited_by:: \[\[P002\]\] ref 1" references/R0001-lee-2015-*.md && pass "cite --update merges a card that turns out to be another card's work" || { cat c.txt; cat $DUP; fail "update merge"; }
C=$(ls references/R*-chen-2023-*.md); grep -q "^- title:: Binding retained in acetonitrile$" $C && grep -q "^# Chen (2023) Binding retained in acetonitrile$" $C && ! grep -q "retainedx" $C && pass "cite --update rewrites the fields and heading of a card only this source cites" || { cat c.txt; cat $C; fail "update fields"; }
grep -q "^- cited_by:: \[\[P002\]\] ref 2" references/R*-novak-2005-*.md && pass "cite --update cites the corrected entry once its own DOI is gone" || { cat c.txt; ls references; fail "update self fixed"; }
grep -q "^- cites:: \[\[$(basename $C .md)\]\] — a test of linking by number$" $E && grep -q "1 'cites:: ref N' lines linked" c.txt && pass "cite links cites:: ref N lines to the reference cards" || { cat c.txt; grep cites $E; fail "ref N linked"; }
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && pass "the vault builds clean after cite --update" || { grep -E "^error" b.txt | head; fail "build after update"; }
# 26. two false alarms of check: a reanalysis that bears out the paper's number, and near-identical concept names told apart in their definitions (issue #34)
cp -r "$ROOT/demo-vault" "$T/fa"; cd "$T/fa"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
cat > $S1/P001-012-capacity-recomputed-from-replicates.md <<'CARD'
---
type: observation
status: derived
updated: 2026-11-22
---
# Recomputed from the three replicate films, the capacity at 45 °C in water is 1.3, as printed

Recomputed by Claude from the replicate values: the mean [[binding-capacity|binding capacity]] at 45 °C in [[water]] is 1.3, the value the paper prints.

## Codes
- id:: P001-012
- value:: [[binding-capacity]] = 1.3 (recomputed from the replicates)
- when:: [[temperature]] = 45 degC
- when:: [[solvent]] = [[water]]
- supports:: [[P001-004-capacity-1-3-at-45c-water]] — the printed value is reproduced
- origin:: claude
- anchor:: [[P001_text#^b0004]]
- loc:: "At 45 °C it decreased to 1.3"
CARD
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && ! grep -q "P001-0[01][0-9]: duplicates P001-0[01][0-9]" b.txt && pass "a reanalysis (origin:: claude) that supports the card it reproduces is not that card's duplicate" || { grep -E "^ERROR" b.txt | head; fail "reanalysis duplicate"; }
sed -i '/^- origin:: claude$/d' $S1/P001-012-*.md; python3 tools/mesh.py build > b.txt 2>&1
grep -E -q "P001-012: duplicates P001-004|P001-004: duplicates P001-012" b.txt && pass "the same card in the authors' voice is still a duplicate" || { grep -E "^ERROR" b.txt | head; fail "duplicate still caught"; }
rm $S1/P001-012-*.md
for k in 12 13; do
  case $k in 12) V="unchanged relative to film A1 after one wash";; 13) V="lost after a second wash, relative to film A1";; esac
  printf -- "---\ntype: observation\nstatus: measured\nupdated: 2026-11-22\n---\n# Wash test %s\n\nAt 60 °C in [[water]] the [[binding-capacity|binding capacity]] was %s.\n\n## Codes\n- id:: P001-0%s\n- value:: [[binding-capacity]] = %s\n- when:: [[temperature]] = 60 degC\n- when:: [[solvent]] = [[water]]\n- anchor:: [[P001_text#^b0004]]\n- loc:: \"At 45 °C it decreased to 1.3\"\n" $k "$V" $k "$V" > $S1/P001-0$k-wash-test-$k.md
done
python3 tools/mesh.py build > b.txt 2>&1; ! grep -q "P001-013: duplicates P001-012" b.txt && pass "two values with no number and different words are not duplicates (issue #34)" || { grep -E "^ERROR" b.txt | head; fail "no-number values"; }
sed -i 's/^- value:: \[\[binding-capacity\]\] = lost after a second wash, relative to film A1$/- value:: [[binding-capacity]] = Unchanged relative to film A1  after one wash/' $S1/P001-013-*.md; python3 tools/mesh.py build > b.txt 2>&1
grep -q "P001-013: duplicates P001-012" b.txt && pass "two values with no number and the same words are" || { grep -E "^ERROR" b.txt | head; fail "same words"; }
sed -i 's/^- value:: .*/- value:: [[binding-capacity]] = unchanged relative to filmA1, 2 washes/' $S1/P001-012-*.md; sed -i 's/^- value:: .*/- value:: [[binding-capacity]] = lost relative to filmA1, 3 washes/' $S1/P001-013-*.md; python3 tools/mesh.py build > b.txt 2>&1
! grep -q "P001-013: duplicates P001-012" b.txt && pass "a digit inside a name (filmA1) is not read as the value" || { grep -E "^ERROR" b.txt | head; fail "digit in a name"; }
rm $S1/P001-012-*.md $S1/P001-013-*.md
for k in i ii; do cat > concepts/class-$k-film.md <<CON
---
type: concept
aliases: ["Class $k film"]
updated: 2026-11-22
---
# Class $k film

**Definition.** An imprinted film of class $k.

## Where it appears
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- id:: class-$k-film
- kind:: entity
CON
done
python3 tools/mesh.py build > b.txt 2>&1; grep -q "concepts class-i-film and class-ii-film have near-identical names" b.txt && pass "check warns of two concepts with near-identical names" || { grep near-identical b.txt; fail "near-identical warned"; }
sed -i 's/^\*\*Definition\.\*\* An .*imprinted film.* of class i\.$/**Definition.** An imprinted film of class i, cured at room temperature, unlike a [[class-ii-film]]./' concepts/class-i-film.md
python3 tools/mesh.py build > b.txt 2>&1; grep -q "concepts class-i-film and class-ii-film have near-identical names" b.txt && pass "one definition naming the other is not enough" || { grep -c near-identical b.txt; fail "near-identical one side"; }
sed -i 's/^\*\*Definition\.\*\* An .*imprinted film.* of class ii\.$/**Definition.** An imprinted film of class ii, cured at 80 °C, unlike a [[class-i-film]]./' concepts/class-ii-film.md
python3 tools/mesh.py build > b.txt 2>&1; ! grep -q "class-i-film and class-ii-film" b.txt && grep -q "check: 0 errors" b.txt && pass "two concepts whose definitions each link the other are told apart" || { grep near-identical b.txt; fail "near-identical told apart"; }
# 27. routes to a contribution, the research profile, the lens, outside checks, and what new sources move (1.21.0)
cp -r "$ROOT/demo-vault" "$T/rt"; cd "$T/rt"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null
S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*); S3=$(ls -d sources/P003*); D=$(date +%F)
card() { printf -- '---\ntype: %s\nstatus: %s\nupdated: 2026-11-23\n---\n# %s\n\n%s\n\n## Codes\n%s\n' "$2" "$3" "$4" "$5" "$6" > "$1"; }
sed -i 's/^- when:: \[\[temperature\]\] = 25 degC$/- when:: [[temperature]] = 45 degC/' $S3/P003-001-*.md
python3 tools/mesh.py discover > d.txt 2>&1 && grep -q "^## contradictions: " d.txt && grep -q "^## bridges: " d.txt && grep -q "^## limits: " d.txt && pass "discover runs every miner when two values clash" || { tail -5 d.txt; fail "discover with values that clash"; }
python3 tools/mesh.py contradictions add values:P001-004~P003-001 --by "test" > /dev/null
python3 tools/mesh.py contradictions confirm V001 conflict "both at 45 degC in water" --by "second reader" > /dev/null
python3 tools/mesh.py profile > p.txt; grep -q "^No research profile yet" p.txt && grep -q "batch-rebinding-assay (9 obs, 2 src); quartz-crystal-microbalance (4 obs, 1 src)" p.txt && pass "with no profile, profile lists the techniques to ask the user about" || { cat p.txt; fail "profile empty"; }
python3 tools/mesh.py profile init > /dev/null; python3 tools/mesh.py profile have batch-rebinding-assay --note "our lab" > /dev/null; python3 tools/mesh.py profile out quartz-crystal-microbalance --note "no instrument" > /dev/null
python3 tools/mesh.py profile designs experiment reanalysis > /dev/null; python3 tools/mesh.py profile brings "impedance spectroscopy" "from our sensor work" > /dev/null
grep -q "^- have:: \[\[batch-rebinding-assay\]\] — our lab$" PROFILE.md && grep -q "^- out:: \[\[quartz-crystal-microbalance\]\] — no instrument$" PROFILE.md && grep -q "^- designs:: experiment, reanalysis$" PROFILE.md && grep -q "^- brings:: impedance spectroscopy — from our sensor work$" PROFILE.md && python3 tools/mesh.py profile | grep -q "^Research profile: 2 of 2 techniques" && pass "the profile records what the user has, lacks and brings" || { cat PROFILE.md; fail "profile set"; }
python3 tools/mesh.py profile have nosuch > p.txt 2>&1 && fail "profile took a name that is not a concept" || grep -q "'nosuch' is not a concept" p.txt && pass "profile refuses a name that is not a concept" || fail "profile bad concept"
python3 tools/mesh.py profile designs bogus > p.txt 2>&1 && fail "profile took an unknown design" || pass "profile refuses an unknown design"
python3 tools/mesh.py build | grep -q "check: 0 errors" && pass "the vault builds with a profile in it" || fail "build with profile"
card $S1/P001-020-thickness-cannot-be-measured-in-situ.md limitation asserted "Film thickness cannot be measured in situ with the quartz crystal microbalance" "The crystal reports mass, so thickness in [[acetonitrile]] cannot be read from it." "- concepts:: [[film-thickness]], [[quartz-crystal-microbalance]], [[acetonitrile]]"
card $S2/P002-020-microbalance-cannot-separate-swelling.md limitation asserted "The quartz crystal microbalance cannot separate swelling from mass uptake" "In [[acetonitrile]] the two are confounded." "- concepts:: [[film-thickness]], [[quartz-crystal-microbalance]], [[acetonitrile]]"
printf -- '---\ntype: concept\naliases: ["Assay"]\nupdated: 2026-11-23\n---\n# Assay\n\n**Definition.** The assay a capacity was measured with.\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- kind:: variable\n- unit:: categorical\n' > concepts/assay.md
card $S1/P001-021-capacity-4-1-by-rebinding.md observation measured "Capacity was 4.1 by the rebinding assay" "x" "- value:: [[binding-capacity]] = 4.1
- when:: [[assay]] = [[batch-rebinding-assay]]"
card $S2/P002-021-capacity-3-8-by-microbalance.md observation measured "Capacity was 3.8 by the microbalance" "x" "- value:: [[binding-capacity]] = 3.8
- when:: [[assay]] = [[quartz-crystal-microbalance]]"
mkdir -p data-sets; printf -- '---\ntype: dataset\nstatus: open\nupdated: 2026-11-22\n---\n# Film thickness and capacity of imprinted films in two solvents\n\n**What it is.** Ellipsometry and rebinding measurements.\n\n## Codes\n- name:: Film thickness data\n- access:: open\n- concepts:: [[film-thickness]], [[acetonitrile]], [[binding-capacity]]\n' > data-sets/D001-film-thickness-data.md
sed -i 's/^- kind:: variable$/- kind:: variable\n- affects:: [[swelling]] — proposed: heating swells the film/' concepts/temperature.md
sed -i 's/^status: probable$/status: tentative/' findings/K001-*.md
python3 tools/mesh.py discover unify tools mechanism recognised cornerstones bottlenecks ceilings data limits --top 3 > n.txt
# 2.2.0: temperature is a condition variable in this vault (its cards use it mostly in when:: lines), so "one account
# for temperature" is not put forward
! grep -q "key unify:driver:temperature " n.txt && pass "the unify miner leaves out one account for a condition variable" || fail "unify condition variable"
for k in "tools:V001:quartz-crystal-microbalance>binding-capacity" "mechanism:swelling>binding-capacity" "recognised:acetonitrile~film-thickness" "cornerstones:K001" "bottlenecks:tech:quartz-crystal-microbalance" "ceilings:binding-capacity@assay" "data:unused:D001" "limits:P001-020"; do
  grep -q "key $k " n.txt && pass "the ${k%%:*} miner raises $k" || { cat n.txt; fail "miner ${k%%:*}"; }
done
grep -q "2 independent groups state an open question or a limit on acetonitrile and film-thickness (gap G002 holds it)" n.txt && grep -q "quartz-crystal-microbalance measures binding-capacity in P002 (4 observations) and none of V001's evidence used it" n.txt && pass "the new miners read techniques, groups and gaps from the lens" || fail "miners lens"
python3 tools/mesh.py routes --budget 6000 > r.txt
grep -q "^Routes to a contribution: the whole brain · [0-9]* opportunities ([0-9]* in reach, [0-9]* unclear, [0-9]* out of reach)$" r.txt && grep -q "out of reach are not listed (\`--reach out\`): they stay true" r.txt && grep -q "^You bring impedance spectroscopy: the import pass" r.txt && pass "routes counts the opportunities by reach and hides nothing for good" || { head -6 r.txt; fail "routes head"; }
grep -A5 "^[0-9]*\. resolve-contradiction: V001 \[contradiction, open\]" r.txt > o.txt; grep -q "^   has: measured or derived on 2 of 2 cards · conditions recorded on 2 of 2 observations" o.txt && grep -q "^   missing: binding-capacity is defined or measured differently across sources .* · nothing works on it$" o.txt && grep -q "^   not coded: not checked outside the brain (\`mesh.py outside V001\`)$" o.txt && grep -q "^   reach: in reach (techniques and systems you have)$" o.txt && grep -q "^   next: \`table <concept> definitions\`" o.txt && pass "an opportunity shows the ingredients present, missing and not coded, its reach and the next step" || { cat o.txt; fail "routes opportunity"; }
python3 tools/mesh.py routes --reach out > o.txt; grep -q "tool-transfer: quartz-crystal-microbalance measures binding-capacity in P002" o.txt && grep -q "^   reach: out of reach (quartz-crystal-microbalance (out))$" o.txt && pass "a need that names a technique the profile lacks is out of reach, and still listed on request" || { cat o.txt; fail "routes out"; }
python3 tools/mesh.py routes G002 | grep "^1\. " | grep -q "^1\. fill-gap: G002 \[gap, confirmed\]" && python3 tools/mesh.py routes --route fill-gap | grep -c "^[0-9]*\. fill-gap: " | grep -q "^2$" && python3 tools/mesh.py routes topic:acetonitrile | grep -q "^Routes to a contribution: topic:acetonitrile · " && pass "routes can be kept to a card, a route or a topic" || fail "routes scope"
python3 tools/mesh.py routes --route nosuch > o.txt 2>&1 && fail "routes took an unknown route" || grep -q "no route 'nosuch'; routes are resolve-contradiction, unification" o.txt && pass "routes names the routes when one is unknown" || fail "routes unknown"
[ "$(python3 tools/mesh.py routes --list | grep -c "^- ")" = 20 ] && python3 tools/mesh.py routes --list | grep -A3 "^- unification: " | grep -q "ingredients: groups, alike, basis, data, prediction" && pass "routes --list describes the twenty routes and their ingredients" || fail "routes list"
python3 tools/mesh.py routes --readiness > o.txt; grep -q "^- observations whose method names a technique: 11 of 12 (92%) · limits: every reach verdict" o.txt && grep -q "^- techniques marked in the research profile: 2 of 2 (100%)" o.txt && pass "routes --readiness says how much of each dimension is coded" || { cat o.txt; fail "readiness"; }
python3 tools/mesh.py zoom | grep -q " · [0-9]* routes in reach · heat " && pass "zoom shows the routes in reach for each topic" || fail "zoom routes"
python3 tools/mesh.py outside V001 > o.txt; grep -q "^Outside check: V001 \[contradiction, open\]" o.txt && grep -q "^  P001 Smith & Jones (2021) doi:" o.txt && grep -q "^1\. Has this already been answered, explained or disputed? Look at the papers that cite Smith & Jones (2021)" o.txt && grep -q "^[0-9]\. Is there an open data set of " o.txt && grep -q "What you know without a source is a \`lead\`" o.txt && pass "outside gives the brief for a check: sources, terms and a question for each missing ingredient" || { cat o.txt; fail "outside brief"; }
python3 tools/mesh.py outside add V001 nothing --where "PubMed; web search" --query "imprinted film heating capacity" > /dev/null
grep -q "^- $D | V001 | nothing | where: PubMed; web search | query: imprinted film heating capacity$" ledger/outside.md && python3 tools/mesh.py routes V001 | grep -q "an outside search on $D found nothing that answers it" && pass "an outside check is recorded, and routes counts it as an ingredient" || { cat ledger/outside.md; fail "outside add"; }
python3 tools/mesh.py outside add V001 lead > o.txt 2>&1 && fail "a lead with no note was taken" || python3 tools/mesh.py outside add V001 answered --where x > o.txt 2>&1 && fail "an answer with nothing found was taken" || python3 tools/mesh.py outside add V001 nothing > o.txt 2>&1 && fail "a verdict with no search was taken" || pass "outside refuses a lead with no note, an answer with nothing found and a verdict with no search"
python3 tools/mesh.py outside add "mechanism:swelling>binding-capacity" lead --note "hydrogel work reports swelling lowering imprint fidelity; find the paper" | grep -q "A lead is not evidence" && python3 tools/mesh.py routes --route mechanism | grep -q "not coded: a lead from Claude's own knowledge, not yet checked against a source ($D)" && pass "what Claude knows without a source is kept as a lead, never as an ingredient" || fail "outside lead"
python3 tools/mesh.py routes --record > o.txt; grep -q "^Recorded $D with sources: P001 P002 P003$" ledger/routes.md && grep -q "^- resolve-contradiction | V001 | in reach | has: strength conditions prediction outside read | missing: alike data works | not coded:  | P001 P003$" ledger/routes.md && python3 tools/mesh.py routes --changes | grep -q "^Nothing moved\.$" && pass "routes --record keeps what the routes show, and nothing has moved straight after" || { cat ledger/routes.md; fail "routes record"; }
python3 tools/mesh.py profile have quartz-crystal-microbalance > /dev/null
mkdir -p hypotheses; printf -- '---\ntype: hypothesis\nstatus: open\nupdated: 2026-11-23\n---\n# Films swell in acetonitrile too, by less than the assay can see\n\n**Claim.** [[film-thickness]] rises on heating in [[acetonitrile]].\n\n## Codes\n- explains:: [[G002-no-thickness-data-in-acetonitrile]]\n- concepts:: [[film-thickness]], [[acetonitrile]]\n' > hypotheses/H002-films-swell-in-acetonitrile.md
python3 tools/mesh.py dismiss "limits:P001-020" "not a real limit" > /dev/null
mkdir -p sources/P004-lee-2026-swelling; printf -- '---\ntype: source\nstatus: extracted\nupdated: 2026-11-23\n---\n# Swelling of imprinted films\n\n**What it is.** A fourth paper.\n\n## Codes\n- kind:: paper\n- authors:: Lee, K.\n- year:: 2026\n' > sources/P004-lee-2026-swelling/P004-lee-2026-swelling.md
card sources/P004-lee-2026-swelling/P004-001-uptake-cannot-be-told-from-swelling.md limitation asserted "Mass uptake cannot be told from swelling by weighing alone" "x" "- concepts:: [[swelling]], [[binding-capacity]], [[water]]"
python3 tools/mesh.py routes --changes > c.txt
grep -q "^Routes since the record of $D: sources added P004\." c.txt && grep -A3 "^## New (" c.txt | grep -q "existence-proof: P004-001 states a limit .* — from P004 · unclear$" && pass "after a new source, routes --changes shows the opportunities it brought" || { cat c.txt; fail "changes new"; }
grep -A3 "^## An ingredient arrived" c.txt | grep -q "(\`recognised:acetonitrile~film-thickness\`) — now has a prediction is stated: H002 (open)$" && grep -A5 "^## Reach changed" c.txt | grep -q "(\`tools:V001:quartz-crystal-microbalance>binding-capacity\`) — out of reach → in reach" && grep -A2 "^## Gone" c.txt | grep -q "^- existence-proof: limits:P001-020 — set aside: not a real limit$" && pass "it shows the ingredients that arrived, the reach that changed and what is gone" || { cat c.txt; fail "changes moved"; }
python3 tools/mesh.py discover --recheck | grep -q "^Routes since the record of $D: sources added P004\." && pass "the recheck after new sources reports what moved among the routes" || fail "recheck routes"
python3 tools/mesh.py routes --record > /dev/null; python3 tools/mesh.py dismiss "mechanism:swelling>binding-capacity" "tested by E001" > /dev/null
python3 tools/mesh.py routes --route mechanism | grep -q "swelling → binding-capacity" && fail "a signal set aside is still an opportunity" || pass "a signal the user set aside leaves the routes"
sed -i 's/^\(- affects:: \[\[binding-capacity\]\] — proposed.*\)$/\1, [[P004-001-uptake-cannot-be-told-from-swelling]]/' concepts/swelling.md
python3 tools/mesh.py routes --route mechanism | grep -q "swelling → binding-capacity" && python3 tools/mesh.py routes --changes | grep -A1 "^## Set aside before, reopened by a new source" | grep -q "set aside $D (tested by E001); new: P004$" && pass "it comes back when a source added since bears on it" || { python3 tools/mesh.py routes --changes; fail "reopened"; }
printf -- '---\ntype: concept\naliases: ["Acoustic sensing"]\nupdated: 2026-11-23\n---\n# Acoustic sensing\n\n**Definition.** Sensing by the resonance of a crystal.\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- kind:: technique\n' > concepts/acoustic-sensing.md
sed -i 's/^- kind:: technique$/- kind:: technique\n- broader:: [[acoustic-sensing]] — a kind of acoustic sensing/' concepts/quartz-crystal-microbalance.md
python3 tools/mesh.py profile drop quartz-crystal-microbalance > /dev/null; python3 tools/mesh.py profile out acoustic-sensing --note "no instrument" > /dev/null
python3 tools/mesh.py profile | grep -q "^Marked through a broader concept: quartz-crystal-microbalance (out via acoustic-sensing)$" && python3 tools/mesh.py routes --reach out | grep -q "reach: out of reach (quartz-crystal-microbalance (out))" && pass "a mark on a broader concept covers the techniques that are a kind of it" || { python3 tools/mesh.py profile; fail "profile broader"; }

# 28. beyond the ontology: terms with no concept, pointers, probes of outside maps, Wikipedia, works, and what new sources move (1.22.0)
cp -r "$ROOT/demo-vault" "$T/by"; cd "$T/by"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null
src() { python3 tools/mesh.py anchor "$1" "$5" > /dev/null
  printf -- '=== %s-%s\n---\ntype: source\nstatus: extracted\nupdated: 2026-11-23\n---\n# %s\n\n**What they did.** An invented test source.\n\n## Cards from this source\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- kind:: article\n- authors:: %s\n- year:: 2026\n- coverage:: all | full | a few paragraphs\n- coverage:: Supplementary material | none | none\n' "$1" "$2" "$4" "$3" > b.md
  python3 tools/mesh.py split b.md > /dev/null; }
printf 'Binding to imprinted polymer films was followed by surface plasmon resonance (SPR) in water at 25 C.\n\nThe SPR signal rose with analyte X concentration, and surface plasmon resonance gave the same binding capacity as the batch rebinding assay.\n\nBy analogy with vision, where a colour space maps wavelength onto percept, a binding map could place every analyte by the cavities it fits.\n\nFuture work could use neutron reflectometry to resolve where water sits in the swollen film, which SPR cannot do.\n\nIsothermal titration calorimetry was not available to us.\n' > p4.txt
printf 'We measured swelling of imprinted polymer films by surface plasmon resonance, using an SPR instrument with a gold chip.\n\nSurface plasmon resonance showed that swelling in water starts within seconds; the SPR angle shifted before binding capacity fell.\n\nThe polymer film thickened in water, and surface plasmon resonance followed the thickening.\n\nCompeting interests The authors declare no competing interests and thank the surface plasmon resonance facility.\n' > p5.txt
src P004 nakamura-2026-spr-binding "Nakamura, H." "Nakamura (2026) Binding followed by surface plasmon resonance" p4.txt
src P005 okafor-2026-spr-swelling "Okafor, C." "Okafor (2026) Swelling followed by surface plasmon resonance" p5.txt
mkdir -p references
ref() { card "references/$1-$2.md" reference not-held "$3" "x" "- id:: $1
- authors:: $4
- year:: $5
- title:: $6
- journal:: J. Test
- kind:: article
$7"; }
ref R0001 wulff-1995-molecular-imprinting-polymers "Wulff (1995) Molecular imprinting in cross-linked polymers" "Wulff, G." 1995 "Molecular imprinting in cross-linked polymers" "- doi:: 10.0000/wulff.1995
- cited_by:: [[P001-smith-2021-temperature-binding-water]] ref 1 — b0005"
ref R0002 haupt-2000-molecular-imprinting-sensors "Haupt (2000) Molecular imprinting for sensors" "Haupt, K." 2000 "Molecular imprinting for sensors" "- cited_by:: [[P002-garcia-2023-binding-retained-acetonitrile]] ref 1 — b0004"
ref R0003 sellergren-2001-imprinting-ellipsometry "Sellergren (2001) Molecular imprinting studied by ellipsometry" "Sellergren, B." 2001 "Molecular imprinting studied by ellipsometry" "- cited_by:: [[P001-smith-2021-temperature-binding-water]] ref 2 — b0005
- cited_by:: [[P002-garcia-2023-binding-retained-acetonitrile]] ref 2 — b0004"
B="python3 tools/mesh.py beyond"
$B > by.txt; grep -q "^Beyond the ontology: 0 comparisons recorded, 0 terms judged" by.txt && grep -q "^Topics never compared with an outside map (2 of 2)" by.txt && grep -q "Start with .mesh.py beyond terms." by.txt && pass "beyond with no record says where to start and which topics were never compared" || { cat by.txt; fail "beyond empty"; }
$B terms > bt.txt; grep -q "^surface plasmon resonance — 5 mentions in 2 sources (P004, P005) .* e.g. P004 ^b0001" bt.txt && grep -q "^SPR \[acronym\] — 5 mentions in 2 sources" bt.txt && pass "terms: a phrase and an acronym two sources share with no concept are raised, with a paragraph to read" || { cat bt.txt; fail "beyond terms"; }
! grep -q "^polymer film\|^competing interest\|^imprinted polymer" bt.txt && pass "terms: a piece of a concept's name and the words of a paper's furniture are not raised" || { cat bt.txt; fail "beyond terms noise"; }
grep -q "^molecular imprinting — in 3 cited works, cited by P001, P002 (R0001, R0002, R0003)" bt.txt && pass "terms: a phrase in the works two sources cite is raised" || { cat bt.txt; fail "beyond cited terms"; }
$B terms binding-capacity | grep -q "^SPR \[acronym\] — 2 mentions in 2 sources" && ($B terms topic:nosuch 2>&1 || true) | grep -q "no topic 'nosuch'" && pass "terms: a concept or topic narrows it to the paragraphs that name it" || fail "beyond terms scope"
$B pointers > bp.txt; grep -q "^P004 ^b0003 — By analogy with vision" bp.txt && grep -q "^P004 ^b0004 — Future work could use neutron reflectometry" bp.txt && grep -q "^## Points to another field" bp.txt && grep -q "^## Says what it would take" bp.txt && pass "pointers: a paragraph that points to another field, and one that says what a question would take" || { cat bp.txt; fail "beyond pointers"; }
$B probe "Quartz crystal microbalance" "Swelling" "binding capacities" "Isothermal titration calorimetry" "Ellipsometry" "Atomic force microscopy" --frame "Claude's map of film sensing" --scope binding-capacity > pr.txt
grep -q "Concepts already: 3; in the sources' text with no concept: 1; only in cited titles: 1; nowhere in the brain: 1\.$" pr.txt && grep -q "^The concepts: binding-capacity, quartz-crystal-microbalance, swelling$" pr.txt && pass "probe: names are matched to concepts across plurals and case" || { cat pr.txt; fail "beyond probe concepts"; }
grep -q "^Isothermal titration calorimetry — 1 mention in 1 source (P004) · e.g. P004 ^b0005" pr.txt && grep -q "^Ellipsometry — in the title of 1 cited work (R0003)" pr.txt && sed -n '/^## Nowhere in the brain/,$p' pr.txt | grep -q "^Atomic force microscopy$" && pass "probe: a name in the text with no concept, one only in a cited title, and one nowhere in the brain" || { cat pr.txt; fail "beyond probe classes"; }
grep -q "^- [0-9-]* | Claude's map of film sensing | probe | binding-capacity | 6 names: 3 concepts, 1 in the text, 1 cited, 1 absent$" ledger/beyond.md && $B | grep -q "^Topics never compared with an outside map (1 of 2), most in need first: solvent$" && pass "probe: a comparison with a frame is recorded, and its topic counts as compared" || { cat ledger/beyond.md; fail "beyond probe record"; }
($B probe "Swelling" --scope topic:nosuch 2>&1 || true) | grep -q "scope takes topic:<slug> or concepts" && ($B probe 2>&1 || true) | grep -q "give names in quotes" && pass "probe: a scope that is no topic, and a probe of nothing, are refused" || fail "beyond probe refusals"
$B judge "Ellipsometry" lead > /dev/null 2>&1 && fail "judge took a lead with no note" || pass "judge: a lead needs a note"
$B judge "SPR" alias > /dev/null 2>&1 && fail "judge took an alias with no concept" || pass "judge: an alias names its concept"
$B judge "Ellipsometry" lead "thickness of the swollen film without contact; asked of G001" > /dev/null; $B judge "Atomic force microscopy" tool "G001: maps cavity distortion on the film surface; from surface science" > /dev/null
$B judge "surface plasmon resonance" skip "not a method we follow" > /dev/null; $B judge "P004 b0003" lead "the colour-space analogy: a binding map" > /dev/null
grep -q "| Ellipsometry | lead | thickness of the swollen film without contact; asked of G001 | was cited:1$" ledger/beyond.md && grep -q "| surface plasmon resonance | skip | not a method we follow | was text:2$" ledger/beyond.md && grep -q "| Atomic force microscopy | tool | .* | was absent$" ledger/beyond.md && pass "judge: a verdict is recorded with where the term stood then" || { cat ledger/beyond.md; fail "beyond judge record"; }
$B terms > bt2.txt; ! grep -q "^surface plasmon resonance" bt2.txt && grep -q "^SPR \[acronym\]" bt2.txt && ! $B pointers | grep -q "b0003" && $B probe "Ellipsometry" "Atomic force microscopy" | grep -q "judged before: 2" && pass "a judged term, paragraph or name is not raised again" || { cat bt2.txt; fail "beyond judged hidden"; }
python3 tools/mesh.py routes | grep -q "^From outside the brain, kept for the import pass (.mesh.py beyond.): Atomic force microscopy\.$" && pass "routes names the outside tools kept for the import pass" || { python3 tools/mesh.py routes | head -5; fail "routes kept tools"; }
python3 tools/mesh.py outside G001 > og.txt; grep -q "^Tools from outside kept for this: Atomic force microscopy (G001: maps cavity distortion" og.txt && grep -q "Said without this field's own words, what kind of problem is this? Which other fields have it" og.txt && pass "outside: the brief asks the cross-field question and shows the tools kept for the need" || { cat og.txt; fail "outside kept tools"; }
python3 tools/mesh.py routes --readiness | grep -q "topics compared with a map from outside the brain (.beyond.).* 1 of 2" && pass "readiness counts the topics compared with an outside map" || { python3 tools/mesh.py routes --readiness; fail "readiness beyond"; }
printf 'Film thickness was read by ellipsometry before and after swelling, and by surface plasmon resonance on the same chip.\n\nEllipsometry and surface plasmon resonance agreed to within two percent on every film we made.\n' > p6.txt
printf 'A surface plasmon resonance chip coated with the imprinted polymer film gave the binding capacity directly in water.\n' > p7.txt
src P006 ito-2026-ellipsometry "Ito, K." "Ito (2026) Ellipsometry of swollen films" p6.txt
src P007 baker-2026-spr-chip "Baker, L." "Baker (2026) A surface plasmon resonance chip" p7.txt
$B > mv.txt; grep -q "^- Ellipsometry: kept as a lead on [0-9-]* when it was only in the titles of cited works; now in the text of P006" mv.txt && grep -q "^- surface plasmon resonance: set aside on [0-9-]* when 2 sources used it; now 4 do (P004, P005, P006, P007)" mv.txt && pass "a new source moves a lead into the text, and brings back a term set aside when twice the sources use it" || { cat mv.txt; fail "beyond moves"; }
! grep -q "Atomic force microscopy: kept" mv.txt && python3 tools/mesh.py discover --recheck | grep -q "^## Beyond the ontology: moved by what was added (2)" && pass "recheck reports what moved beyond the ontology, and leaves what did not" || fail "beyond recheck"
$B works "10.0000/wulff.1995" "Haupt 2000 Molecular imprinting for sensors" "Haupt 1987 Molecular imprinting for sensors" "doi:10.0000/psl.2023.014" "10.9999/unknown.2024 A wholly unknown paper on film sensors" --frame "a review's reference list" > wk.txt
grep -q "Sources in the brain: 1; cited and held: 0; cited, not held: 2; unknown to the brain: 2\.$" wk.txt && grep -q "^R0001 Wulff (1995).* — cited by P001$" wk.txt && grep -q "^R0002 Haupt (2000)" wk.txt && grep -q "^P002 Garcia" wk.txt && sed -n '/^## Unknown/,/^## Cited/p' wk.txt | grep -q "^Haupt 1987" && pass "works: a list from outside is sorted by DOI and by title into sources, cited works and works unknown to the brain; a wrong year is not a match" || { cat wk.txt; fail "beyond works"; }
mkdir -p ledger/beyond/wiki
fx() { printf '{"asked": "%s", "title": "%s", "fetched": "2026-11-23", "missing": false, "disambiguation": %s, "links": [%s], "lead": [%s], "categories": [%s], "members": [%s]}\n' "$2" "$2" "$3" "$4" "$5" "$6" "$7" > "ledger/beyond/wiki/en__$1.json"; }
fx Swelling "Swelling" false '"Hydrogel", "Temperature", "Quartz crystal microbalance", "Flory–Huggins solution theory", "Ellipsometry", "List of polymers", "Isothermal titration calorimetry", "Solvent"' '"Hydrogel", "Solvent"' '"Polymer physics"' ''
fx Quartz_crystal_microbalance "Quartz crystal microbalance" false '"Sauerbrey equation", "Surface plasmon resonance", "Piezoelectricity", "Hydrogel"' '"Piezoelectricity"' '' ''
fx Binding_capacity "Binding capacity" false '"Adsorption", "Langmuir adsorption model", "Hydrogel"' '"Adsorption"' '' ''
fx Category_Polymer_physics "Polymer physics" false '' '' '' '"Swelling", "Reptation", "Flory–Huggins solution theory", "Glass transition"'
fx Solvent "Solvent" true '"Solvent (chemistry)", "Solvent (album)"' '' '' ''
sed -i 's/^- kind:: entity$/- kind:: entity\n- wikipedia:: none/' concepts/water.md
export BRAIN_MESH_OFFLINE=1
$B wiki swelling --family > wi.txt; grep -q "^Wikipedia against the brain: 1 article read: swelling → Swelling \[6 of 8 links known to the brain\]\.$" wi.txt && grep -q "^Hydrogel — 2 mentions in 2 sources (P001, P002) · opening section" wi.txt && sed -n '/^## Nowhere in the brain/,/^## The same family/p' wi.txt | grep -q "^Flory–Huggins solution theory$" && ! grep -q "List of polymers" wi.txt && pass "wiki: an article's links are sorted by where they stand in the brain, its opening section first, list pages dropped" || { cat wi.txt; fail "beyond wiki"; }
grep -q "^swelling — quartz-crystal-microbalance: Wikipedia's article Swelling links Quartz crystal microbalance; no card holds both and their concept cards do not link$" wi.txt && ! grep -q "^swelling — temperature" wi.txt && pass "wiki: a link Wikipedia makes between two concepts the brain does not connect is raised; one the brain makes is not" || { cat wi.txt; fail "beyond wiki linkage"; }
grep -q "^swelling, Category:Polymer physics (4 articles, 3 not concepts): Reptation; Flory–Huggins solution theory; Glass transition$" wi.txt && pass "wiki --family: the other members of the article's categories that the brain has no concept for" || { cat wi.txt; fail "beyond wiki family"; }
$B wiki swelling quartz-crystal-microbalance binding-capacity solvent water temperature > wj.txt
grep -q "^binding-capacity — swelling: 3 cards hold both; neither article (Binding capacity, Swelling) links the other$" wj.txt && grep -q "^Hydrogel — .* on 3 of the pages" wj.txt && ! grep -q "^Sauerbrey equation" wj.txt && pass "wiki: with several articles, what they share comes first, and a tie the brain makes that neither article does is shown" || { cat wj.txt; fail "beyond wiki several"; }
grep -q "^No article for solvent (several articles share the name: Solvent (chemistry); Solvent (album))" wj.txt && grep -q "^Not read, no network and not in the cache: temperature\.$" wj.txt && ! grep -q "water" wj.txt && pass "wiki: a name several articles share, a concept marked as having none, and a page out of reach are each said" || { cat wj.txt; fail "beyond wiki missing"; }
$B wiki temperature > wn.txt 2>&1 && fail "wiki with no network and no cache did not stop" || { grep -q "Wikipedia cannot be reached from here" wn.txt && grep -q "beyond probe --from <file> --frame" wn.txt && pass "wiki: with no network and no cache it stops and gives the two ways round"; } || { cat wn.txt; fail "beyond wiki offline"; }
unset BRAIN_MESH_OFFLINE
grep -c "| Wikipedia (en) | probe | " ledger/beyond.md | grep -q "^2$" && pass "wiki: each comparison is recorded" || fail "beyond wiki record"
cat > fake.py <<'PY'
import sys, os, importlib.util
spec = importlib.util.spec_from_file_location("mesh", "tools/mesh.py"); mesh = importlib.util.module_from_spec(spec); spec.loader.exec_module(mesh)
calls = []
def page(pid, title, links, **more): return {"batchcomplete": "", "query": {"pages": {str(pid): dict({"pageid": pid, "ns": 0, "title": title, "links": [{"ns": 0, "title": x} for x in links]}, **more)}}}
def fake(lang, query):
    calls.append(query)
    if "list=categorymembers" in query: return {"batchcomplete": "", "query": {"categorymembers": [{"pageid": 1, "ns": 0, "title": "Reptation"}, {"pageid": 2, "ns": 0, "title": "Gel"}]}}
    if "list=search" in query: return {"query": {"search": [{"ns": 0, "title": "Film"}, {"ns": 0, "title": "Imprinted polymer"}]}}
    if "action=parse" in query: return {"parse": {"title": "Gel", "pageid": 9, "links": [{"ns": 0, "exists": "", "*": "Hydrogel"}, {"ns": 10, "exists": "", "*": "Template:Polymers"}, {"ns": 0, "*": "Solvent"}]}}
    if "titles=Mercury" in query: return page(5, "Mercury", ["Mercury (element)", "Mercury (planet)"], pageprops={"disambiguation": ""})
    if "titles=Imprinted%20polymer&" in query + "&": return page(7, "Imprinted polymer", ["Template", "Cavity"])
    if "titles=Gel&" in query + "&" and "plcontinue" not in query:
        d = page(9, "Gel (polymer)", ["Hydrogel", "Flory–Huggins solution theory"], categories=[{"ns": 14, "title": "Category:Polymer physics"}])
        d["continue"] = {"plcontinue": "9|0|Quartz", "continue": "||categories|pageprops"}; del d["batchcomplete"]; d["query"]["redirects"] = [{"from": "Gel", "to": "Gel (polymer)"}]
        return d
    if "titles=Gel&" in query + "&": return page(9, "Gel (polymer)", ["Quartz crystal microbalance", "Solvent"])
    return {"batchcomplete": "", "query": {"pages": {"-1": {"ns": 0, "title": "x", "missing": ""}}}}
mesh.wiki_api = fake
m = mesh.Mesh(".")
d = mesh.wiki_get(m, "Gel")
assert d["title"] == "Gel (polymer)" and d["links"] == ["Flory–Huggins solution theory", "Hydrogel", "Quartz crystal microbalance", "Solvent"], d
assert d["lead"] == ["Hydrogel", "Solvent"] and d["categories"] == ["Polymer physics"] and not d["missing"], d
assert any("plcontinue=9%7C0%7CQuartz" in c for c in calls), calls
n = len(calls); mesh.wiki_get(m, "Gel"); assert len(calls) == n, "a cached article was fetched again"
assert mesh.wiki_get(m, "Gels", category=True)["members"] == ["Gel", "Reptation"]
assert mesh.wiki_get(m, "Nothing here")["missing"] and mesh.wiki_get(m, "Mercury")["disambiguation"]
d, how = mesh.wiki_article(m, m.cards["imprinted-polymer-film"], "en")
assert how == "search" and d["title"] == "Imprinted polymer", (how, d)
print("wiki parsing ok")
PY
python3 fake.py > fk.txt 2>&1 && grep -q "^wiki parsing ok$" fk.txt && [ -f ledger/beyond/wiki/en__Gel.json ] && pass "wiki: the API's pages, continuation, opening-section links, categories, redirects, missing and shared names are read and cached; a search finds the nearest article" || { cat fk.txt; fail "beyond wiki parsing"; }
$B nosuch > /dev/null 2>&1 && fail "beyond took an unknown command" || pass "beyond refuses an unknown command"
python3 tools/mesh.py help | grep -q "^beyond \[terms" && pass "help lists beyond" || fail "help beyond"

# 29. check reads a source-data workbook: its text for loc:: phrases, its cells for values, rounded as the card prints them (issue #37)
if python3 -c "import openpyxl" 2>/dev/null; then
cp -r "$ROOT/demo-vault" "$T/xl"; cd "$T/xl"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
python3 - "$S1/P001_SI-source-data.xlsx" <<'PY'
import sys, openpyxl
wb = openpyxl.Workbook(); ws = wb.active; ws.title = "Fig S2"
ws.append(["Film", "Capacity after washing (normalised)"]); ws.append(["A", 0.8230456]); ws.append(["B", 0.6011]); wb.save(sys.argv[1])
PY
cat > $S1/P001-012-capacity-after-washing.md <<'CARD'
---
type: observation
status: measured
updated: 2026-11-23
---
# After washing, film A kept 0.82 of its binding capacity

In the source data, film A kept 0.82 of its [[binding-capacity|binding capacity]] after washing in [[water]] at 60 °C.

## Codes
- id:: P001-012
- value:: [[binding-capacity]] = 0.82 of the unwashed film (source data)
- when:: [[temperature]] = 60 degC
- when:: [[solvent]] = [[water]]
- anchor:: SI-source-data
- loc:: "Capacity after washing (normalised)"
- via:: si
CARD
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && ! grep -q "P001-012: value" b.txt && ! grep -q "P001-012: loc phrase" b.txt && pass "a value rounded from a workbook cell, and a loc phrase in its header, are found" || { grep "P001-012" b.txt; fail "workbook read"; }
sed -i 's/^- value:: \[\[binding-capacity\]\] = 0.82 /- value:: [[binding-capacity]] = 0.83 /' $S1/P001-012-*.md; python3 tools/mesh.py build > b.txt 2>&1
grep -q "P001-012: value 0.83 not found in the anchored source" b.txt && pass "a value the workbook does not hold still warns" || { grep "P001-012" b.txt; fail "workbook value missing"; }
else echo "skip workbook tests: openpyxl not installed"; fi

# 30. four false alarms and a title (1.22.1): issues #31, #36, #39, #40
cp -r "$ROOT/demo-vault" "$T/fx"; cd "$T/fx"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*)
obs() { printf -- '---\ntype: observation\nstatus: measured\nupdated: 2026-11-23\n---\n# %s\n\nThe [[binding-capacity]] was as stated, %s. **Source:** p. 1, [[%s.pdf#page=1|open page]].\n\n## Codes\n- id:: %s\n- value:: [[binding-capacity]] = %s\n- when:: [[temperature]] = %s degC\n- anchor:: [[%s_text#^%s]]\n- loc:: "%s"\n- concepts:: [[binding-capacity]]\n- missing:: method — a test card with no method card\n' "$3" "$4" "${2:0:4}" "$2" "$4" "$5" "${2:0:4}" "$6" "$7" > "$1/$2-a-test-card-for-an-issue.md"; }
obs $S1 P001-030 "A number first, digits in the note" "4.2 (pEC50 of analyte X at OR1A1, GCaMP6f, TM5, C6–C25)" 31 b0004 "binding capacity was 4.2"
obs $S1 P001-031 "A word first, digits in the note" "unchanged (pEC50 of analyte X at OR1A1)" 32 b0004 "binding capacity was 4.2"
obs $S1 P001-032 "A label first, then the number" "pEC50 4.2" 33 b0004 "binding capacity was 4.2"
obs $S1 P001-033 "A number the source does not hold" "6.29 (pEC50 of analyte X at OR1A1)" 34 b0004 "binding capacity was 4.2"
(python3 tools/mesh.py check || true) > c31.txt 2>&1
! grep -q "P001-03[012]: value" c31.txt && ! grep -q "P001-03[012]: the value" c31.txt && pass "check reads a value's number before its note: digits in pEC50, OR1A1, GCaMP6f are not values (issue #31)" || { grep "P001-03" c31.txt; fail "value note digits"; }
grep -q "P001-033: value 6.29 not found in the anchored source" c31.txt && ! grep -q "P001-033: value 50" c31.txt && pass "a wrong value still warns, by its own number" || { grep "P001-033" c31.txt; fail "wrong value"; }
python3 tools/mesh.py propose gnrh-neuron "A neuron that releases gonadotropin-releasing hormone, invented for this test." --alias "GnRH neuron" > /dev/null
python3 tools/mesh.py propose class-i-film "A film of the first class, invented for this test of titles." --alias "class I films" > /dev/null
python3 tools/mesh.py propose camp-reporter-assay "An assay that reads cyclic AMP, invented for this test of titles." --alias "cAMP reporter assay; the Hill readout" > /dev/null
python3 tools/mesh.py propose swollen-film "A film that has taken up solvent, invented for this test of titles." --alias "Swollen films" > /dev/null
grep -q "^# GnRH neuron$" ledger/concept-proposals.md && grep -q "^# Class I film$" ledger/concept-proposals.md && grep -q "^# cAMP reporter assay$" ledger/concept-proposals.md && grep -q "^# Swollen film$" ledger/concept-proposals.md && pass "propose keeps the capitals an alias spells, and lowers nothing (issue #36)" || { grep "^# " ledger/concept-proposals.md; fail "propose title"; }
python3 tools/mesh.py propose test-title "A concept whose title is given outright, invented for this test." --title "Test TITLE given" > /dev/null; grep -q "^# Test TITLE given$" ledger/concept-proposals.md && pass "propose --title still decides the title" || fail "propose --title"
rm $S1/P001-03[123]-*.md
obs $S2 P002-030 "The other paper at 31 degrees" "1.1" 31 b0003 "binding capacity was 3.9"
(python3 tools/mesh.py check || true) | grep -q "P002-030 and P001-030: parallel results from different sources" && pass "parallel results in two sources are asked to be linked" || fail "parallel warning"
K=$(python3 tools/mesh.py contradictions values | grep -o "values:P00[12]-030~P00[12]-030" | head -1)
[ "$K" = "values:P001-030~P002-030" ] && python3 tools/mesh.py contradictions dismiss "$K" "different assays on different films, not one quantity" | grep -q "also settles .check.'s parallel-results warning" && ! (python3 tools/mesh.py check || true) | grep -q "parallel results" && pass "a pair dismissed on the register no longer warns as unlinked parallel results (issue #39)" || { (python3 tools/mesh.py check || true) | grep "parallel"; fail "dismissed pair still warns"; }
obs $S1 P001-034 "Capacity at 36 degrees here" "4.2" 36 b0004 "binding capacity was 4.2"; obs $S2 P002-034 "Capacity at 36 degrees there" "4.2" 36 b0003 "binding capacity was 3.9"
(python3 tools/mesh.py check || true) | grep -q "P002-034 and P001-034: parallel results" && ! python3 tools/mesh.py contradictions values | grep -q "values:P001-034~P002-034" && python3 tools/mesh.py contradictions dismiss values:P002-034~P001-034 "not one quantity: two films of different make" | grep -q "^dismissed values:P001-034~P002-034" && ! (python3 tools/mesh.py check || true) | grep -q "parallel results" && pass "a parallel pair whose values agree can be dismissed too, in either order" || fail "dismiss agreeing pair"
python3 tools/mesh.py contradictions dismiss values:P001-034~P002-002 "not a pair of anything at all" > d39.txt 2>&1 && fail "dismiss took a pair that is not parallel" || { grep -q "not a pair of parallel results" d39.txt && pass "dismiss refuses a pair that is neither a candidate nor parallel"; }
mkdir -p data-sets
card data-sets/D001-a-chemical-lookup-database.md dataset open "A public database of chemical structures" "**What it is.** A database both studies looked structures up in." "- id:: D001
- name:: ChemLookup
- url:: https://example.org/chemlookup
- used_by:: [[P001-smith-2021-temperature-binding-water]] — looked up the structure of analyte X
- used_by:: [[P002-garcia-2023-binding-retained-acetonitrile]] — looked up the structure of analyte X"
python3 tools/mesh.py independence P001 P002 | grep -q "^P001 + P002  (P001 and P002 both use the data set D001 (ChemLookup))$" && pass "two sources that share a data-set card count once" || { python3 tools/mesh.py independence P001 P002; fail "shared data set groups"; }
card data-sets/D002-a-shared-panel-data-set.md dataset open "A panel data set" "**What it is.** Ratings one study collected and another reanalysed." "- id:: D002
- name:: PanelSet
- used_by:: [[P001-smith-2021-temperature-binding-water]] — collected the ratings"
f124=$(ls sources/P003*/P003-0*.md | head -1); cp "$f124" ../f124.bak
sed -i "0,/^- id:: \(P003-[0-9]*\)$/s//- id:: \1\n- uses_data:: [[D002-a-shared-panel-data-set]] — reanalysed the ratings/" "$f124"
python3 tools/mesh.py independence P001 P003 | grep -q "^P001 + P003  (P001 and P003 both use the data set D002 (PanelSet))$" && pass "a source that links a data set by uses_data:: counts with its users, though the data-set card does not list it (issue #124)" || { python3 tools/mesh.py independence P001 P003; fail "uses_data groups"; }
cp ../f124.bak "$f124"; rm data-sets/D002-*.md
sed -i 's/^- name:: ChemLookup$/- name:: ChemLookup\n- role:: lookup/' data-sets/D001-*.md
python3 tools/mesh.py independence P001 P002 > i40.txt; grep -q "^P001$" i40.txt && grep -q "^P002$" i40.txt && grep -q "^not counted, lookup resources: D001 (ChemLookup; used by P001, P002)$" i40.txt && pass "a data set marked as a lookup resource groups nobody, and independence names it (issue #40)" || { cat i40.txt; fail "lookup role"; }
printf -- '- used_by:: [[P003-own-2026-heat-cool-cycle-results]] — looked up the structure of analyte X\n' >> data-sets/D001-*.md
python3 tools/mesh.py independence K001 > k40.txt; grep -q "2 sources, 2 independent groups: P001 | P003" k40.txt && grep -q "^   not counted, lookup resources: D001 (ChemLookup; used by P001, P003)$" k40.txt && pass "a finding's groups name the lookup resources left out, and stay apart" || { cat k40.txt; fail "lookup role on findings"; }
sed -i 's/^- role:: lookup$/- role:: reference/' data-sets/D001-*.md; (python3 tools/mesh.py check || true) | grep -q "D001: role 'reference' is not data or lookup" && pass "check questions a role it does not know" || fail "role value"
# 31. a summary the authors computed from a deposited data file is recomputed from its rows (issue #30)
cp -r "$ROOT/demo-vault" "$T/cv"; cd "$T/cv"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
cat > $S1/P001_SI-source-data.csv <<'CSV'
# Fig S4 source data, one row per film
Film,Group,Capacity after washing
A,washed,0.8230456
B,washed,0.6011
C,washed,0.9158
D,control,4.2
CSV
cat > $S1/P001-012-mean-capacity-after-washing.md <<'CARD'
---
type: observation
status: measured
updated: 2026-11-23
---
# Averaged over the three washed films, binding capacity after washing is 0.78 of the unwashed film

The three washed films kept a mean 0.78 of their [[binding-capacity|binding capacity]] in [[water]] at 60 degC.

## Codes
- id:: P001-012
- value:: [[binding-capacity]] = 0.78 of the unwashed film (mean of three films, source data)
- when:: [[temperature]] = 60 degC
- when:: [[solvent]] = [[water]]
- computed:: mean of Capacity after washing where Group = washed
- anchor:: SI-source-data
- loc:: "Capacity after washing"
- via:: si
CARD
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && ! grep -q "P001-012: value" b.txt && pass "a mean the data file does not hold is recomputed from the rows a computed:: line names" || { grep "P001-012" b.txt; fail "computed mean"; }
sed -i 's/= 0.78 of the unwashed film/= 0.55 of the unwashed film/' $S1/P001-012-*.md; python3 tools/mesh.py build > b.txt 2>&1
grep -q "P001-012: value 0.55 does not match what '- computed::' recomputes from the anchored data (0.779982)" b.txt && pass "a value that disagrees with the recomputation is named with both numbers" || { grep "P001-012" b.txt; fail "computed mismatch"; }
sed -i 's/= 0.55 of the unwashed film/= 0.78 of the unwashed film/; s/^- computed:: mean of Capacity after washing where Group = washed$/- computed:: the mean of the washed films/' $S1/P001-012-*.md; python3 tools/mesh.py build > b.txt 2>&1
grep -q "P001-012: value 0.78 rests on '- computed::' but it could not be recomputed (not in the form" b.txt && pass "a computed:: line check cannot read leaves the value unchecked, and says so" || { grep "P001-012" b.txt; fail "computed unparsed"; }
sed -i "s/^- computed:: the mean of the washed films$/- computed:: sd of Capacity after washing where Group = washed/" $S1/P001-012-*.md
sed -i 's/= 0.78 of the unwashed film/= 0.16 of the unwashed film/' $S1/P001-012-*.md; python3 tools/mesh.py build > b.txt 2>&1
grep -q "check: 0 errors" b.txt && ! grep -q "P001-012: value" b.txt && pass "sd and sem are recomputed the same way" || { grep "P001-012" b.txt; fail "computed sd"; }
sed -i 's/^- computed:: .*$/- computed:: mean of Capacity after washing where Group = washed/; s/= 0.16 of the unwashed film/= 0.7799 of the unwashed film/' $S1/P001-012-*.md
sed -i 's/^- anchor:: SI-source-data$/- anchor:: [[P001_text#^b0004]]/' $S1/P001-012-*.md; python3 tools/mesh.py build > b.txt 2>&1
grep -q "P001-012: value 0.7799 rests on '- computed::' but it could not be recomputed (no data file is anchored" b.txt && pass "a computed:: line with no data file anchored says the value is unchecked" || { grep "P001-012" b.txt; fail "computed no file"; }
cat > cv.py <<'PYEOF'
import sys
sys.path.insert(0, sys.argv[2])
import mesh
tabs = mesh.data_tables(sys.argv[1])
for spec in ["count of Film where Group = washed", "count of Film", "max of Capacity after washing", "mean of Film", "mean of Capacity after washing", "mean of Capacity after washing where Group = washed in P001_SI-source-data"]:
    v, why = mesh.computed_value(tabs, spec)
    print(spec, "->", "None" if v is None else format(v, ".6g"), "|", why)
PYEOF
python3 cv.py "$S1/P001_SI-source-data.csv" "$ROOT/tools" > cv.txt 2>&1
grep -q "^count of Film where Group = washed -> 3 | $" cv.txt && grep -q "^count of Film -> 4 | $" cv.txt && grep -q "^max of Capacity after washing -> 4.2 | $" cv.txt && grep -q "^mean of Film -> None | no numbers in a column matching 'Film'$" cv.txt && grep -q "^mean of Capacity after washing -> 1.63499 | $" cv.txt && grep -q "^mean of Capacity after washing where Group = washed in P001_SI-source-data -> 0.779982 | $" cv.txt && pass "count works on a column of names, where and in filter the rows and the file, and a column with no numbers says so" || { cat cv.txt; fail "computed count"; }

# 32. a panel with a second (right) y axis is flagged, not read silently through the left one (issue #15)
if python3 -c "import openpyxl" 2>/dev/null; then :; fi
if python3 -c "import pymupdf" 2>/dev/null || python3 -c "import fitz" 2>/dev/null; then
cp -r "$ROOT/demo-vault" "$T/ax"; cd "$T/ax"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
python3 - <<'PYEOF'
try: import pymupdf as fitz
except ImportError: import fitz
doc = fitz.open(); p = doc.new_page(width=400, height=400)
x0, x1, base, top = 110.0, 300.0, 300.0, 120.0
yL = lambda v: base - (v / 100.0) * (base - top)          # left axis 0 to 100 (per cent)
yR = lambda v: base - (v / 0.8) * (base - top)            # right axis 0 to 0.8 (distance)
p.draw_line((x0, base), (x0, top), color=(0, 0, 0), width=0.5)
p.draw_line((x1, base), (x1, top), color=(0, 0, 0), width=0.5)
for k in range(6):
    v = 20.0 * k
    p.draw_line((x0 - 4, yL(v)), (x0, yL(v)), color=(0, 0, 0), width=0.5)
    p.insert_text((x0 - 24, yL(v) + 2.5), f"{v:.0f}", fontsize=7)
for k in range(5):
    v = 0.2 * k
    p.draw_line((x1, yR(v)), (x1 + 4, yR(v)), color=(0, 0, 0), width=0.5)
    p.insert_text((x1 + 7, yR(v) + 2.5), f"{v:.1f}", fontsize=7)
for i, v in enumerate([40.0, 70.0]):            # bars on the left axis
    bx = x0 + 25 + i * 60
    p.draw_rect(fitz.Rect(bx, yL(v), bx + 28, base), color=(0, 0, 0), fill=(0.7, 0.7, 0.7), width=0.4)
for i, v in enumerate([0.25, 0.60]):            # markers on the right axis
    p.draw_circle(fitz.Point(x0 + 54 + i * 60, yR(v)), 2.4, color=(0, 0, 0), fill=(0, 0, 0), width=0.3)
p.insert_text((40, 345), "Figure 1 | Discriminating neurons (bars, left) and metric distance (markers, right).", fontsize=7)
doc.save("twoaxis.pdf")
PYEOF
cp twoaxis.pdf $S1/P001.pdf
python3 tools/mesh.py figure P001 1 "70,100,340,320" F9 > ax.txt 2>&1
grep -q "check: SECOND Y AXIS on the right (0 to 0.8) beside the left one (0 to 100)" ax.txt && pass "figure reports a panel with numeric tick labels on both sides" || { cat ax.txt; fail "second axis reported"; }
grep -q "^# SECOND Y AXIS: numeric tick labels on both sides, 0 to 100 on the left and 0 to 0.8 on the right" $S1/P001-F9.csv && [ "$(grep -c "second y axis: verify this series' scaling" $S1/P001-F9.csv)" -ge 4 ] && pass "every row with a y value is flagged in the csv, and the header says why" || { cat $S1/P001-F9.csv; fail "second axis flagged"; }
python3 tools/mesh.py figure P001 1 "70,100,340,320" F9 --force --ycal "0@300,100@120" > ax2.txt 2>&1
! grep -q "SECOND Y AXIS" ax2.txt && ! grep -q "second y axis" $S1/P001-F9.csv && pass "a calibration given by hand is trusted, and the flag goes" || { cat ax2.txt; fail "second axis manual"; }
python3 tools/mesh.py figure P001 1 "70,100,302,320" F10 > ax3.txt 2>&1
! grep -q "SECOND Y AXIS" ax3.txt && pass "a box holding one axis is read as before" || { cat ax3.txt; fail "one axis unchanged"; }
else echo "skip second y axis tests: PyMuPDF not installed"; fi

# 33. reference lists: run together in one paragraph, author-year, and a supplement's own list (issues #23, #5, #28)
cp -r "$ROOT/demo-vault" "$T/rf"; cd "$T/rf"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*); S3=$(ls -d sources/P003*)
# issue #23: the heading and the numbered list in one block, and the list split in two by the Methods
rm -f $S1/P001_refs.md
printf '\nReferences 1. Dulac, C. & Torello, A. T. Molecular detection of pheromone signals. Nat. Rev. Neurosci. 4, 551-562 (2003). 2. Belluscio, L. & Katz, L. C. Symmetry of odorant maps. J. Neurosci. 19, 1-10 (1999). ^b0200\n' >> $S1/P001_text.md
printf '\nMETHODS ^b0201\n' >> $S1/P001_text.md
printf '\nReferences 3. Mayer, C. et al. Developmental diversification of interneurons. Nature 555, 457-462 (2018). ^b0202\n' >> $S1/P001_text.md
python3 tools/mesh.py refs P001 --force > r1.txt 2>&1
grep -q "^## 3$" $S1/P001_refs.md && grep -q "Developmental diversification of interneurons" $S1/P001_refs.md && grep -q "P001: 3 references (numbered list)" r1.txt && pass "refs reads a numbered list run on after its heading, in two parts split by the Methods (issue #23)" || { cat r1.txt; grep -c "^## " $S1/P001_refs.md; fail "run-on refs"; }
# issue #5: an author-year list, with the citing paragraphs found by surname and year
rm -f $S2/P002_refs.md
printf '\nWe followed the published metric (Snitz et al. 2013) and the earlier account (Haddad and Sobel, 2008). Laska et al. (1999a) disagree. ^b0300\n' >> $S2/P002_text.md
printf '\nREFERENCES ^b0301\n' >> $S2/P002_text.md
printf '\nHaddad, R., and Sobel, N. (2008). A metric for odorant comparison. Nature Methods 5, 425-429. https://doi.org/10.1038/nmeth.1197 Laska, M., Teubner, P. (1999a). Olfactory discrimination ability for homologous series. Chemical Senses 24, 263-270. Snitz, K., Yablonka, A., Weiss, T. (2013). Predicting odor perceptual similarity from odor structure. PLoS Computational Biology 9, e1003184. ^b0302\n' >> $S2/P002_text.md
python3 tools/mesh.py refs P002 --force > r2.txt 2>&1
grep -q "P002: 3 references (author-year list)" r2.txt && grep -q "^- title:: A metric for odorant comparison$" $S2/P002_refs.md && grep -q "^- doi:: 10.1038/nmeth.1197$" $S2/P002_refs.md && pass "refs parses an author-year reference list (issue #5)" || { cat r2.txt; cat $S2/P002_refs.md; fail "author-year refs"; }
grep -A12 "^## 3$" $S2/P002_refs.md | grep -q "^- cited_at:: b0300$" && grep -A12 "^## 1$" $S2/P002_refs.md | grep -q "^- cited_at:: b0300$" && pass "an author-year citation is traced to its paragraph by surname and year, 1999a included" || { grep -A12 "^## " $S2/P002_refs.md | grep -E "^## |cited_at"; fail "author-year tracing"; }
# issue #28: a supplement with its own numbered list
rm -f $S3/P003_refs.md
printf '\nREFERENCES ^b0400\n' >> $S3/P003_text.md
printf '\n1. Main, A. The main list only work. J. Main 1, 1-9 (2001). ^b0401\n' >> $S3/P003_text.md
printf '\nThe supplementary method follows earlier work1. ^s0400\n' >> $S3/P003_SI_text.md
printf '\nReferences 1. Supp, B. A work only the supplement cites. J. Supp 2, 10-19 (2002). ^s0401\n' >> $S3/P003_SI_text.md
python3 tools/mesh.py refs P003 --force > r3.txt 2>&1
grep -q "^## S1$" $S3/P003_refs.md && grep -A12 "^## S1$" $S3/P003_refs.md | grep -q "A work only the supplement cites" && grep -q "the supplement's own list, S1 onwards" r3.txt && pass "refs writes a supplement's own reference list as S1 onwards (issue #28)" || { cat r3.txt; grep "^## " $S3/P003_refs.md; fail "SI refs block"; }
grep -A12 "^## 1$" $S3/P003_refs.md | grep -q "The main list only work" && ! grep -A12 "^## 1$" $S3/P003_refs.md | grep -q "s0400" && pass "a supplement paragraph's number is not read against the main text's list" || { grep -A12 "^## 1$" $S3/P003_refs.md; fail "SI refs not crossed"; }
python3 tools/mesh.py cite P003 > r4.txt 2>&1
grep -q "cited_by:: \[\[P003\]\] ref S1" references/R*-supp-2002-*.md && pass "cite makes a card for an S entry like any other" || { cat r4.txt; ls references; fail "cite S entry"; }
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && pass "the vault builds clean with a supplement's own references" || { grep -E "^ERROR" b.txt | head -3; fail "build after SI refs"; }
# 34. square-bracket citations and PLOS-style entries (issues #44, #45)
cp -r "$ROOT/demo-vault" "$T/pl"; cd "$T/pl"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
rm -f $S1/P001_refs.md
printf '\nEarlier work found this [2], and two groups disagreed [4,5]. A count of (13) animals is not a citation. ^b0500\n' >> $S1/P001_text.md
printf '\nReferences ^b0501\n' >> $S1/P001_text.md
printf '\n1. Alpha A (1990) First work. J One 1: 1-9. 2. Beta B, Gamma C, et al. (1991) Second work. J Two 2: 10-19. 3. Delta D (1992) Third work. J Three 3: 20-29. 4. Epsilon E (1993) Fourth work. J Four 4: 30-39. 5. Zeta Z (1994) Fifth work. J Five 5: 40-49. ^b0502\n' >> $S1/P001_text.md
python3 tools/mesh.py refs P001 --force > p1.txt 2>&1
grep -q "P001: 5 references (numbered list)" p1.txt && pass "refs reads a PLOS-style numbered list" || { cat p1.txt; fail "plos list"; }
grep -A12 "^## 2$" $S1/P001_refs.md | grep -q "^- authors:: Beta, B.; Gamma, C.; others$" && grep -A12 "^## 1$" $S1/P001_refs.md | grep -q "^- journal:: J One$" && grep -A12 "^## 1$" $S1/P001_refs.md | grep -q "^- pages:: 1--9$" && pass "a PLOS entry gives authors with et al., year, title, journal, volume and pages (issue #45)" || { grep -A12 "^## 1$" $S1/P001_refs.md; grep -A12 "^## 2$" $S1/P001_refs.md; fail "plos fields"; }
grep -A12 "^## 2$" $S1/P001_refs.md | grep -q "cited_at:: b0500" && grep -A12 "^## 4$" $S1/P001_refs.md | grep -q "cited_at:: b0500" && grep -A12 "^## 5$" $S1/P001_refs.md | grep -q "cited_at:: b0500" && pass "square-bracket citations [2] and [4,5] are traced to their paragraph (issue #44)" || { grep -E "^## |cited_at" $S1/P001_refs.md; fail "square brackets"; }
! grep -A12 "^## 3$" $S1/P001_refs.md | grep -q "cited_at:: b0500" && pass "a reference the paragraph does not cite is left alone" || { grep -A12 "^## 3$" $S1/P001_refs.md; fail "square brackets overreach"; }
# 35. an eLife-style list: the heading run on, a bare year, and soft hyphens inside names (issue #45)
cp -r "$ROOT/demo-vault" "$T/el"; cd "$T/el"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
rm -f $S1/P001_refs.md
printf '\nThe map was built earlier (Lee et al., 2023) and the distance measure before that (Alvarez-Melis and Fusi, 2020). ^b0600\n' >> $S1/P001_text.md
printf '\nReferences Alvarez-\xc2\xadMelis D, Fusi N. 2020. Geometric dataset distances via optimal transport. arXiv 2002.02923. Lee BK, Mayhew EJ, Sanchez-Lengeling B. 2023. A principal odor map unifies diverse tasks. Science 381:999-1006. ^b0601\n' >> $S1/P001_text.md
python3 tools/mesh.py refs P001 --force > e1.txt 2>&1
grep -q "P001: 2 references (author-year list)" e1.txt && pass "refs reads an eLife-style list whose heading runs on into the first entry" || { cat e1.txt; fail "elife list"; }
grep -A12 "^## 1$" $S1/P001_refs.md | grep -q "^- authors:: Alvarez-Melis, D.; Fusi, N.$" && grep -A12 "^## 2$" $S1/P001_refs.md | grep -q "^- authors:: Lee, B. K.; Mayhew, E. J.; Sanchez-Lengeling, B.$" && pass "a bare year and a soft hyphen inside a surname do not stop the authors parsing" || { grep -A12 "^## 1$" $S1/P001_refs.md; fail "elife authors"; }
grep -A12 "^## 1$" $S1/P001_refs.md | grep -q "cited_at:: b0600" && grep -A12 "^## 2$" $S1/P001_refs.md | grep -q "cited_at:: b0600" && pass "both are traced to the paragraph that cites them" || { grep -E "^## |cited_at" $S1/P001_refs.md; fail "elife tracing"; }

# 36. what the review of pull requests #41 and #43 found (1.23.6)
cp -r "$ROOT/demo-vault" "$T/rv"; cd "$T/rv"; cp "$MESH" tools/mesh.py; S2=$(ls -d sources/P002*); S3=$(ls -d sources/P003*)
rm -f $S3/P003_refs.md
printf '\nREFERENCES ^b0400\n' >> $S3/P003_text.md; printf '\n1. Main, A. The main list only work. J. Main 1, 1-9 (2001). ^b0401\n' >> $S3/P003_text.md
printf '\nThe supplementary method follows earlier work1. ^s0400\n' >> $S3/P003_SI_text.md; printf '\nReferences 1. Supp, B. A work only the supplement cites. J. Supp 2, 10-19 (2002). 2. Extra, C. Another work of the supplement. J. Supp 3, 20-29 (2003). ^s0401\n' >> $S3/P003_SI_text.md
python3 tools/mesh.py refs P003 --force > /dev/null; python3 tools/mesh.py cite P003 > /dev/null; python3 tools/mesh.py build > /dev/null
SC=$(ls $S3/P003-own-*.md | grep -v "P003-0" | head -1); R=$(grep -l "ref S1" references/R*.md | head -1)
[ -n "$R" ] && grep -q "$(basename "$R" .md | cut -c1-5)" "$SC" && pass "a work cited only by the supplement's list (ref S1) is read back as cited, and the paper's card lists it" || { grep -n "R000" "$SC"; ls references; fail "ref S1 read back"; }
python3 - > rc.txt 2>&1 <<'PY'
import importlib.util
spec = importlib.util.spec_from_file_location("mesh", "tools/mesh.py"); mesh = importlib.util.module_from_spec(spec); spec.loader.exec_module(mesh)
m = mesh.Mesh(".")
got = sorted(n for r in m.cards.values() if r.fam == "reference" for p, n, _b in mesh.ref_cites(r) if p == "P003")
assert got == ["1", "S1", "S2"], got
# an author-year list in APA style: a publisher's place is not an author, and 'Journal, 30(5), 342–361' gives its fields
text = ("Arctander, S. (1969). Perfume and flavor chemicals (aroma chemicals). Montclair, NJ: Author. "
        "Bushdid, C., Magnasco, M. O., & Keller, A. (2014). Humans can discriminate more than 1 trillion olfactory stimuli. Science, 343(6177), 1370–1372. https://doi.org/10.1126/science.1249168 "
        "Keller, A., & Vosshall, L. B. (2016). Olfactory perception of chemically diverse molecules. BMC Neuroscience, 17, 55.")
refs = mesh.split_refs_author_year(text)
assert len(refs) == 3 and refs[1][1].startswith("Bushdid, C.") and refs[0][1].endswith("Montclair, NJ: Author."), refs
f = mesh.parse_entry(refs[1][1], "author-year"); assert (f.get("journal"), f.get("volume"), f.get("pages"), f.get("year")) == ("Science", "343", "1370--1372", "2014"), f
f = mesh.parse_entry(refs[2][1], "author-year"); assert (f.get("journal"), f.get("volume"), f.get("pages")) == ("BMC Neuroscience", "17", "55"), f
# a number is looked up in sorted lists as it was by scanning
assert mesh.close_in(([1.0, 4.2, 100.0],), 4.2000001) and not mesh.close_in(([1.0, 4.2, 100.0],), 4.21) and mesh.close_in(([], [0.5]), 0.5) and not mesh.close_in(([],), 1.0)
assert mesh.within_in(([0.8349, 12.0],), 0.83, 0.005) and not mesh.within_in(([0.8349, 12.0],), 0.82, 0.005) and not mesh.within_in(([],), 1.0, 0.5)
print("review fixes ok")
PY
grep -q "^review fixes ok$" rc.txt && pass "author-year entries: a publisher's place starts no entry and APA volume(issue), pages are read; sorted number lookup agrees with a scan" || { cat rc.txt; fail "review fixes"; }
cp -r "$ROOT/demo-vault" "$T/rw"; cd "$T/rw"; cp "$MESH" tools/mesh.py; S3=$(ls -d sources/P003*); rm -f $S3/P003_refs.md
printf '\nREFERENCES ^b0400\n' >> $S3/P003_text.md; printf '\n1. Main, A. The main list only work. J. Main 1, 1-9 (2001). ^b0401\n' >> $S3/P003_text.md
printf '\nSupplementary protocol for the wash. ^s0500\n' >> $S3/P003_SI_text.md
printf '\nReferences 1. Weigh the dry film on the balance. 2. Rinse the film in water for ten minutes. 3. Dry the film at room temperature. 4. Weigh it again and record the loss. ^s0501\n' >> $S3/P003_SI_text.md
python3 tools/mesh.py refs P003 --force > r2.txt 2>&1 || true
grep -q "a numbered list of 4 entries in the supplement was not taken for references" r2.txt && grep -q "P003: 1 references (numbered list) ->" r2.txt && ! grep -q "^## S1$" $S3/P003_refs.md && pass "a numbered protocol in a supplement is not taken for a reference list, and refs says so" || { cat r2.txt; fail "protocol taken for references"; }
if python3 -c "import openpyxl" 2>/dev/null; then
python3 - > bk.txt 2>&1 <<'PY'
import importlib.util, openpyxl
spec = importlib.util.spec_from_file_location("mesh", "tools/mesh.py"); mesh = importlib.util.module_from_spec(spec); spec.loader.exec_module(mesh)
wb = openpyxl.Workbook(); ws = wb.active; ws.title = "Fig 1"; ws.append(["group", "value"]); ws.append(["a", 0.8349]); ws.append(["a", 0.9]); wb.save("book.xlsx")
calls = []; real = openpyxl.load_workbook
openpyxl.load_workbook = lambda *a, **k: (calls.append(1), real(*a, **k))[1]
text, nums = mesh.sheet_cells("book.xlsx"); tabs = mesh.data_tables("book.xlsx"); mesh.sheet_cells("book.xlsx")
assert len(calls) == 1, calls
assert sorted(nums) == [0.8349, 0.9] and "group" in text and tabs[0][0] == "Fig 1" and tabs[0][1] == ["group", "value"] and len(tabs[0][2]) == 2, (text, nums, tabs)
assert mesh.computed_value(tabs, "mean of value where group = a") is not None
print("one load ok")
PY
grep -q "^one load ok$" bk.txt && pass "a workbook is opened once for both the cell check and the recomputation" || { cat bk.txt; fail "workbook loads"; }
else echo "skip a workbook is opened once (no openpyxl)"; fi

# 37. a miner's scores do not depend on which miners ran before it, and pair scoring keeps its values (1.23.7)
cd "$T/rt"
python3 - > sc.txt 2>&1 <<'PY'
import importlib.util, math
spec = importlib.util.spec_from_file_location("mesh", "tools/mesh.py"); mesh = importlib.util.module_from_spec(spec); spec.loader.exec_module(mesh)
bad = []
for x in mesh.MINERS:
    if x == "links": continue
    a = mesh.mine(mesh.Mesh("."), {x})[0].get(x, []); b = mesh.mine(mesh.Mesh("."), {"links", x})[0].get(x, [])
    if [(round(r[0], 9), r[1]) for r in a] != [(round(r[0], 9), r[1]) for r in b]: bad.append(x)
assert not bad, bad
import inspect
src = inspect.getsource(mesh.mine); head = src.index("w = lambda t:")
assert "\n        df = " not in src[head:] and "; df = " not in src[head:] and "n_ = " not in src[head + 40:], "mine() reassigns a variable the shared weighting reads"
m = mesh.Mesh("."); w = mesh.rarity(m); ev = sorted(m.evidence(), key=lambda c: c.id)[:12]
def plain_score(a, b):
    sa, sb = m.terms(a), m.terms(b); den = math.sqrt(sum(w(t) for t in sa) * sum(w(t) for t in sb)) or 1.0
    return 0.75 * sum(w(t) for t in sa & sb) / den + 0.25 * mesh.jac(mesh.toks(a.title) - mesh.STOP, mesh.toks(b.title) - mesh.STOP)
for a in ev:
    for b in ev: assert abs(mesh.relevance(m, a, b, w) - plain_score(a, b)) < 1e-12, (a.id, b.id)
print("scores ok")
PY
grep -q "^scores ok$" sc.txt && pass "every miner scores the same whether or not links ran first; the cached pair score equals the plain one" || { cat sc.txt; fail "miner scores depend on order"; }
python3 tools/mesh.py routes > ra.txt 2>&1; PYTHONHASHSEED=7 python3 tools/mesh.py routes > rb.txt 2>&1; PYTHONHASHSEED=99 python3 tools/mesh.py routes > rc2.txt 2>&1; cmp -s rb.txt rc2.txt && cmp -s ra.txt rb.txt && pass "routes prints the same lines on every run" || { diff rb.txt rc2.txt | head -4; fail "routes varies between runs"; }

# 38. lists that grow with the vault are capped, and nothing is lost (1.24.0)
cp -r "$ROOT/demo-vault" "$T/cap"; cd "$T/cap"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
for i in $(seq 100 159); do printf -- '---\ntype: observation\nstatus: measured\nupdated: 2026-11-23\n---\n# Capacity %s at %s degrees in a test of long lists\n\nThe [[binding-capacity]] was %s at %s C. **Source:** p. 1, [[P001.pdf#page=1|open page]].\n\n## Codes\n- id:: P001-%s\n- value:: [[binding-capacity]] = %s\n- when:: [[temperature]] = %s degC\n- anchor:: [[P001_text#^b0004]]\n- loc:: "binding capacity was 4.2"\n- concepts:: [[binding-capacity]]\n- missing:: method — a test card with no method card\n' "$((i * 7))" "$i" "$((i * 7))" "$i" "$i" "$((i * 7))" "$i" > "$S1/P001-$i-capacity-at-$i-degrees.md"; done
python3 tools/mesh.py build > b1.txt 2>&1 || true
HUB=concepts/binding-capacity.md; PG=index/hubs/binding-capacity--all.md
grep -q "^- … and [0-9]* more (P001 [0-9]*.*): \[\[binding-capacity--all|every card that names Binding capacity\]\]$" $HUB && [ -f $PG ] && pass "a hub whose list has outgrown it links a generated page of every card, with a count for each source" || { grep -n "more" $HUB | cut -c1-200; ls index/hubs; fail "hub page"; }
python3 - > hp.txt 2>&1 <<'PY'
import re, glob, os
hub, page = open("concepts/binding-capacity.md", encoding="utf-8").read(), open("index/hubs/binding-capacity--all.md", encoding="utf-8").read()
cards = {os.path.basename(f)[:8] for f in glob.glob("sources/P00*/P00?-[0-9][0-9][0-9]-*.md") if "[[binding-capacity]]" in open(f, encoding="utf-8").read()}
on_page = set(re.findall(r"\|(P\d{3}-\d{3})\]\]", page))
assert len(cards) >= 60 and cards <= on_page, (len(cards), sorted(cards - on_page)[:5])
assert "when_of::" not in hub and "value_of::" not in hub and len(hub) < 12000, len(hub)
assert "**P001**" in page and "- observation: " in page and "[[binding-capacity]]" in page
print("hub page ok", len(cards), len(hub))
PY
grep -q "^hub page ok" hp.txt && pass "every card that names the concept is on the page, and the hub carries no second copy of the list" || { cat hp.txt; fail "hub page content"; }
! grep -q "broken link \[\[binding-capacity--all\]\]" b1.txt && cp $HUB hub1.md && cp $PG pg1.md && (python3 tools/mesh.py build > b2.txt 2>&1 || true) && cmp -s $HUB hub1.md && cmp -s $PG pg1.md && pass "the link to the page is no broken link, and a second build changes neither the hub nor the page" || { grep "broken" b1.txt | head -3; fail "hub page settles"; }
grep -q "^warn  [0-9]* warnings of [0-9]* kinds, counted here with an example of each. Every line: index/check.txt" b1.txt && grep -q "^warn  *6[0-9] x value … not found in the anchored source · e.g. P001-1[0-9][0-9]: value" b1.txt && [ "$(grep -c '^warn ' b1.txt)" -lt 20 ] && pass "past forty warnings, build counts them by kind with an example of each" || { grep "^warn" b1.txt | head -5 | cut -c1-160; fail "check summary"; }
[ "$(grep -c 'not found in the anchored source' index/check.txt)" -ge 60 ] && (python3 tools/mesh.py check --all > ca.txt 2>&1 || true) && [ "$(grep -c '^warn  P001-1[0-9][0-9]: value' ca.txt)" -ge 60 ] && (python3 tools/mesh.py check P002 > cp2.txt 2>&1 || true) && ! grep -q "kinds, counted here" cp2.txt && pass "every warning is in index/check.txt and under check --all; a short list is printed as before" || { wc -l index/check.txt ca.txt; fail "check full list"; }
python3 tools/mesh.py gaps > g1.txt; python3 tools/mesh.py gaps --all > g2.txt
grep -q "… [0-9]* more (.mesh.py gaps --all.)" g1.txt && ! grep -q "more (.mesh.py gaps --all.)" g2.txt && [ "$(wc -l < g2.txt)" -gt "$(( $(wc -l < g1.txt) + 40 ))" ] && pass "gaps shows the head of each section; --all shows every row" || { wc -l g1.txt g2.txt; fail "gaps cap"; }
python3 tools/mesh.py discover > d1.txt 2>&1; python3 tools/mesh.py discover --full > d2.txt 2>&1
grep -q "^This is the overview: the head of every miner" d1.txt && ! grep -q "stamp: " d1.txt && grep -q " · key [a-z]*:" d1.txt && grep -q "stamp: " d2.txt && ! grep -q "^This is the overview" d2.txt && [ "$(wc -c < d1.txt)" -lt "$(wc -c < d2.txt)" ] && pass "discover with no miner named is an overview; --full and a named miner give the details" || { head -12 d1.txt; fail "discover overview"; }
python3 tools/mesh.py discover moderators | grep -q "This is the overview" && fail "a named miner printed the overview" || pass "a named miner prints its details as before"
rm $S1/P001-1[0-9][0-9]-capacity-at-*.md; python3 tools/mesh.py build > b3.txt 2>&1 || true
[ ! -f $PG ] && ! grep -q "binding-capacity--all" $HUB && pass "when the list fits the hub again, the page is removed and the hub lists its cards itself" || { ls index/hubs; fail "hub page removed"; }
# 39. figure and equation crops are WebP, and a vault's PNG crops convert together with their embeds (1.24.1)
cp -r "$ROOT/demo-vault" "$T/cr"; cd "$T/cr"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
mkdir -p nopil/PIL; echo 'raise ImportError("no Pillow here")' > nopil/PIL/__init__.py
PYTHONPATH=nopil python3 tools/mesh.py figure P001 1 60,60,300,160 eq5 > f0.txt 2>&1
[ -f $S1/P001-eq5.png ] && [ ! -f $S1/P001-eq5.webp ] && grep -q '!\[\[P001-eq5.png\]\]' f0.txt && pass "without Pillow a crop is a PNG, as before" || { cat f0.txt; fail "png fallback"; }
(PYTHONPATH=nopil python3 tools/mesh.py crops 2>&1 || true) | grep -q "crops needs Pillow" && pass "crops says what it needs when Pillow is missing" || fail "crops without Pillow"
rm -f $S1/P001-eq5.png
if python3 -c "import PIL" 2>/dev/null; then
python3 tools/mesh.py figure P001 1 60,60,300,160 eq3 > f1.txt 2>&1
[ -f $S1/P001-eq3.webp ] && [ ! -f $S1/P001-eq3.png ] && grep -q '!\[\[P001-eq3.webp\]\]' f1.txt && pass "a new crop is written as WebP, and figure names that file for the embed" || { cat f1.txt; fail "webp crop"; }
python3 - <<'PY'
import glob
from PIL import Image, ImageDraw
try: import pymupdf as fitz
except ImportError: import fitz
d = glob.glob("sources/P001*")[0]
for n in ("F2a", "F3"): fitz.open(d + "/P001.pdf")[0].get_pixmap(dpi=300, clip=fitz.Rect(60, 60, 400, 300)).save(d + f"/P001-{n}.png")
im = Image.new("RGB", (600, 400), "white"); dr = ImageDraw.Draw(im)  # thin saturated lines, which lossy WebP fades
for k, col in enumerate([(255, 255, 0), (0, 255, 0), (255, 0, 0), (0, 0, 255), (0, 255, 255), (255, 0, 255)] * 8): dr.line([(10, 8 + 8 * k), (590, 12 + 8 * k)], fill=col, width=1)
im.save(d + "/P001-F2b-lines.png")
PY
python3 tools/mesh.py figure P001 1 60,60,300,160 F3 --force > f3.txt 2>&1 || true
[ -f $S1/P001-F3.png ] && [ ! -f $S1/P001-F3.webp ] && pass "a panel the vault holds as PNG is cut again as PNG, so its embeds stay right" || { cat f3.txt; fail "re-crop keeps the format"; }
rm $S1/P001-F3.png $S1/P001-F3.csv 2>/dev/null; cp $S1/P001-F2a.png ka.png; cp $S1/P001-F2b-lines.png kb.png; cp $S1/P001_text.md text.bak
sed -i 's/^## Where it appears$/## Key equations and figures\n- Panel A: ![[P001-F2a.png|400]] and [[P001-F2b-lines.png]]\n\n## Where it appears/' concepts/swelling.md
mkdir -p notes; printf 'My note embeds ![[P001-F2a.png|300]], and names P009-F1.png and xP001-F2a.png, which are not crops here.\n' > notes/mine.md
printf -- '- not_key:: [[temperature]] P001-F2a.png — a schematic\n' >> $S1/P001_scan.md
python3 tools/mesh.py crops > c0.txt 2>&1
grep -q "^crops: 2 PNG" c0.txt && grep -q "Nothing was changed" c0.txt && [ -f $S1/P001-F2a.png ] && [ ! -f $S1/P001-F2a.webp ] && grep -q "P001-F2a.png|400" concepts/swelling.md && pass "crops alone reports what converting would save and changes nothing" || { cat c0.txt; fail "crops dry run"; }
python3 tools/mesh.py crops --convert > c1.txt 2>&1
[ ! -f $S1/P001-F2a.png ] && [ ! -f $S1/P001-F2b-lines.png ] && [ -f $S1/P001-F2a.webp ] && [ -f $S1/P001-F2b-lines.webp ] && grep -q "^converted 2 crops" c1.txt && pass "crops --convert replaces each PNG crop with a WebP" || { cat c1.txt; fail "crops convert"; }
grep -q '!\[\[P001-F2a.webp|400\]\] and \[\[P001-F2b-lines.webp\]\]' concepts/swelling.md && grep -q '!\[\[P001-F2a.webp|300\]\], and names P009-F1.png and xP001-F2a.png' notes/mine.md && grep -q "^- not_key:: \[\[temperature\]\] P001-F2a.webp — a schematic" $S1/P001_scan.md && cmp -s $S1/P001_text.md text.bak && pass "every embed and mention of a converted crop is rewritten, in hubs, notes and the scan file, and nothing else is touched" || { cat concepts/swelling.md notes/mine.md; fail "embeds rewritten"; }
python3 - > cv.txt 2>&1 <<'PY'
import glob, os
from PIL import Image
d = glob.glob("sources/P001*")[0]
a, b = open(d + "/P001-F2a.webp", "rb").read(), open(d + "/P001-F2b-lines.webp", "rb").read()
ok = a[12:16] == b"VP8 " and Image.open(d + "/P001-F2a.webp").size == Image.open("ka.png").size and len(a) < os.path.getsize("ka.png")
same = b[12:16] == b"VP8L" and Image.open(d + "/P001-F2b-lines.webp").convert("RGB").tobytes() == Image.open("kb.png").convert("RGB").tobytes()
print("lossy ok" if ok else "lossy BAD", a[12:16], len(a), os.path.getsize("ka.png")); print("lossless ok" if same else "lossless BAD", b[12:16])
PY
grep -q "^lossy ok" cv.txt && grep -q "^lossless ok" cv.txt && grep -q "1 kept lossless" c1.txt && pass "a crop keeps its pixel size, and one whose thin coloured lines would fade is kept lossless, pixel for pixel" || { cat cv.txt c1.txt; fail "crop fidelity"; }
tail -1 ledger/CHANGELOG.md | grep -q "crops: 2 PNG crops converted to WebP" && (python3 tools/mesh.py build > b1.txt 2>&1 || true) && ! grep -q "broken link \[\[P001-F2" b1.txt && python3 tools/mesh.py crops --convert | grep -q "nothing to convert" && pass "the conversion is logged, the build finds every embed, and a second run has nothing to do" || { tail -5 b1.txt; fail "after converting"; }
python3 - <<'PY'
import json
c = json.load(open("MESH.json")); c["crop_quality"] = "lossless"; json.dump(c, open("MESH.json", "w"), indent=1)
PY
python3 tools/mesh.py figure P001 1 60,60,300,160 eq4 > /dev/null 2>&1; [ "$(head -c 16 $S1/P001-eq4.webp | tail -c 4)" = "VP8L" ] && pass 'MESH.json "crop_quality": "lossless" writes every new crop lossless' || fail "crop_quality lossless"
grep -q "^\*.webp binary" .gitattributes && pass "WebP files are binary to git" || fail "gitattributes webp"
else pass "(Pillow is not installed here, so the WebP checks are skipped)"; fi
# 40. marked PDFs are built on each computer, not kept in git; card links land on their highlights; the user's own annotations travel in a side file (1.25.0)
if python3 -c "import fitz" 2>/dev/null; then
cp -r "$ROOT/demo-vault" "$T/mk"; cd "$T/mk"; cp "$MESH" tools/mesh.py; rm -f sources/*/P*_marked.pdf; S1=$(ls -d sources/P001*)
cat > "$T/land.py" <<'PY'
import glob, re, os, sys, fitz
root, ok, bad, user = sys.argv[1], 0, 0, []
docs = {}
for f in sorted(glob.glob(root + "/sources/P*/P*_marked.pdf")):
    d = fitz.open(f); docs[os.path.basename(f)[:-11]] = {a.xref: (pno, a.info.get("subject")) for pno, pg in enumerate(d, 1) for a in pg.annots()}
    user += sorted((os.path.basename(f)[:4], pno, a.type[1], [round(v) for v in a.rect], a.info.get("content", ""), [round(c, 2) for c in (a.colors.get("stroke") or [])], a.info.get("title")) for pno, pg in enumerate(d, 1) for a in pg.annots() if a.info.get("title") != "brain-mesh")
for f in glob.glob(root + "/sources/P*/P*-[0-9][0-9][0-9]-*.md"):
    mo = re.search(r"\[\[(P\d{3}(?:_SI|_correction)?)_marked\.pdf#page=(\d+)&annotation=(\d+)R", open(f, encoding="utf-8").read())
    if not mo: continue
    hit = docs.get(mo.group(1), {}).get(int(mo.group(3)))
    if hit == (int(mo.group(2)), os.path.basename(f)[:8]): ok += 1
    else: bad += 1
print(f"land {ok} miss {bad}")
for u in user: print("user", u)
PY
cat > "$T/annot.py" <<'PY'
import glob, sys, fitz
d = fitz.open(glob.glob(sys.argv[1] + "/sources/P001*/P001_marked.pdf")[0]); p = d[0]
if sys.argv[2] == "add":
    a = p.add_highlight_annot(p.search_for("the", quads=True)[:2]); a.set_colors(stroke=(0, 1, 0)); a.set_info(title="Reader", content="my highlight"); a.set_opacity(0.6); a.update()
    a = p.add_text_annot((300, 100), "a sticky note", icon="Comment"); a.set_info(title="Reader"); a.update()
    a = p.add_freetext_annot(fitz.Rect(300, 150, 420, 180), "typed text", fontsize=9, text_color=(1, 0, 0), fill_color=(1, 1, 0.8)); a.set_info(title="Reader"); a.update()
    a = p.add_ink_annot([[(100, 300), (120, 310), (140, 300)]]); a.set_colors(stroke=(0, 0, 1)); a.set_border(width=2); a.set_info(title="Reader"); a.update()
    a = p.add_rect_annot(fitz.Rect(200, 300, 260, 340)); a.set_colors(stroke=(1, 0, 0), fill=(1, 0.9, 0.9)); a.set_info(title="Reader"); a.update()
    a = p.add_underline_annot(p.search_for("and", quads=True)[:1]); a.set_info(title="Reader"); a.update()
    a = p.add_line_annot((100, 400), (200, 420)); a.set_info(title="Reader"); a.update()
elif sys.argv[2] == "change":  # the sticky note goes, a new highlight comes
    for a in list(p.annots()):
        if a.type[1] == "Text": p.delete_annot(a)
    a = p.add_highlight_annot(p.search_for("was", quads=True)[:1]); a.set_info(title="Reader", content="added on the second computer"); a.update()
elif sys.argv[2] == "stamp": a = p.add_stamp_annot(fitz.Rect(400, 400, 480, 430), stamp=0); a.set_info(title="Reader"); a.update()
d.saveIncr()
PY
python3 tools/mesh.py build > b1.txt 2>&1 || true
python3 "$T/land.py" . > l1.txt; n=$(sed -n 's/^land \([0-9]*\) .*/\1/p' l1.txt)
[ "$n" -ge 18 ] && grep -q "^land $n miss 0$" l1.txt && pass "every card's link opens its own highlight: the annotation number in the link is the one in the marked copy" || { cat l1.txt; fail "card links land"; }
cp -r sources "$T/mk-src1"; cp index/marks.json "$T/mk-marks1.json"; rm -rf index/.scratch sources/*/P*_marked.pdf; python3 tools/mesh.py build > b2.txt 2>&1 || true
[ -z "$(diff -rq "$T/mk-src1" sources | grep -v '_marked.pdf')" ] && cmp -s index/marks.json "$T/mk-marks1.json" && ! grep -q '"sig"' index/marks.json && python3 "$T/land.py" . > "$T/land.out" && grep -q "^land $n miss 0$" "$T/land.out" && pass "a copy of the vault with no marked PDFs builds its own, and no card or index file changes" || { diff -rq "$T/mk-src1" sources; fail "marked copies rebuilt elsewhere"; }
python3 tools/mesh.py build | grep -q "marked PDFs rewritten for: none" && pass "a marked copy that is current is left alone" || fail "marked copy rebuilt needlessly"
python3 "$T/annot.py" . add; python3 "$T/land.py" . | grep "^user" > u0.txt; python3 tools/mesh.py build > b3.txt 2>&1 || true; python3 "$T/land.py" . > l3.txt
[ "$(wc -l < u0.txt)" = 7 ] && [ -f $S1/P001_annotations.json ] && [ "$(grep -c '"id"' $S1/P001_annotations.json)" = 7 ] && grep "^user" l3.txt | cmp -s - u0.txt && grep -q "^land $n miss 0$" l3.txt && pass "annotations a reader adds to a marked copy are saved to P001_annotations.json and drawn again on the rebuilt copy: kind, place, colour, text and author" || { cat b3.txt l3.txt; fail "user annotations kept"; }
python3 - "$ROOT/tools" <<'PY' && pass "a reader's rectangle or ellipse keeps its box when drawn again, at border widths of 0.5, 1 and 2 points, whatever the PyMuPDF release reports for a drawn shape" || fail "a redrawn shape moves"
import sys; sys.path.insert(0, sys.argv[1]); import warnings; warnings.simplefilter("ignore"); import mesh, fitz
for kind in ("Square", "Circle"):
    for w in (0.5, 1, 2):
        d = fitz.open(); p = d.new_page(); box = fitz.Rect(200, 300, 260, 340)
        a = p.add_rect_annot(box) if kind == "Square" else p.add_circle_annot(box); a.set_border(width=w); a.set_info(title="Reader"); a.update()
        first = rec = mesh.note_record(d, a, 1)
        for _ in range(3):
            d2 = fitz.open(); p2 = d2.new_page(); x = mesh.apply_note(fitz, p2, rec); rec = mesh.note_record(d2, [q for q in p2.annots() if q.xref == x][0], 1)
        assert rec["rect"] == first["rect"], (kind, w, first["rect"], rec["rect"])
PY
cp $S1/P001_annotations.json side1.json; python3 tools/mesh.py build | grep -q "marked PDFs rewritten for: none" && cmp -s $S1/P001_annotations.json side1.json && pass "the next build changes neither the marked copy nor the side file" || fail "annotations stable"
rm -rf "$T/mk2"; cp -r "$T/mk" "$T/mk2"; rm -rf "$T/mk2/index/.scratch" "$T"/mk2/sources/*/P*_marked.pdf; (cd "$T/mk2" && python3 tools/mesh.py build > b.txt 2>&1 || true)
python3 "$T/land.py" "$T/mk2" | grep "^user" | cmp -s - u0.txt && cmp -s "$T"/mk2/$S1/P001_annotations.json side1.json && pass "a second computer draws the same annotations from the side file" || { python3 "$T/land.py" "$T/mk2"; fail "annotations on a second computer"; }
python3 "$T/annot.py" "$T/mk2" change; (cd "$T/mk2" && python3 tools/mesh.py build > b.txt 2>&1 || true); cp "$T"/mk2/$S1/P001_annotations.json $S1/; python3 tools/mesh.py build > b4.txt 2>&1 || true
python3 "$T/land.py" . | grep "^user" > u4.txt; python3 "$T/land.py" "$T/mk2" | grep "^user" | cmp -s - u4.txt && [ "$(wc -l < u4.txt)" = 7 ] && ! grep -q "sticky note" u4.txt && grep -q "added on the second computer" u4.txt && pass "an annotation removed on one computer goes from the other, and one added there arrives, through the side file" || { cat u4.txt; fail "annotation changes travel"; }
python3 "$T/annot.py" . stamp; python3 tools/mesh.py build > bst.txt; python3 "$T/land.py" . > lst.txt; grep -q "marked PDFs rewritten for: none" bst.txt && grep -q "^user.*'Stamp'" lst.txt && pass "an annotation of a kind that cannot be redrawn stays in the marked copy while the copy is current" || fail "stamp kept in a current copy"
python3 tools/mesh.py mark --force > b5.txt 2>&1 || true
grep -q "^note: P001_marked.pdf holds 1 annotation(s) of a kind that cannot be drawn again on a rebuilt copy (Stamp x1); the copy with them is kept at index/.scratch/kept/P001_marked-" b5.txt && ls index/.scratch/kept/P001_marked-*.pdf > /dev/null && [ "$(python3 "$T/land.py" . | grep -c '^user')" = 7 ] && pass "when that copy is rebuilt, the one holding the annotation is kept and the build says where" || { cat b5.txt; fail "unsupported annotation"; }
python3 - > own.txt 2>&1 <<'PY'
import sys, fitz; sys.path.insert(0, "tools"); import mesh
d = fitz.open(); p = d.new_page(); p.insert_text((72, 100), "A publisher's page with a note of its own.", fontsize=11)
a = p.add_text_annot((300, 100), "the publisher's own note"); a.set_info(title="Publisher"); a.update(); d.save("own.pdf")
d = fitz.open("own.pdf"); pg = d[0]; a = pg.add_highlight_annot(pg.search_for("publisher", quads=True)[:1]); a.set_info(title="Reader", content="mine"); a.update(); d.save("own_marked.pdf")
notes, odd, stamp = mesh.merge_notes(fitz, "own.pdf", "own_marked.pdf", {}, None)
print("own ok" if [r.get("content") for r in notes.values()] == ["mine"] else f"own BAD {notes}")
PY
grep -q "^own ok" own.txt && pass "an annotation the publisher's PDF already carries is not taken for the reader's" || { cat own.txt; fail "publisher annotation"; }
BRAIN_MESH_NO_MARK=1 python3 tools/mesh.py build | grep -q "^marked PDFs not built (BRAIN_MESH_NO_MARK is set)" && pass "BRAIN_MESH_NO_MARK skips the marked copies, for a session that opens no PDF" || fail "no-mark"
if command -v git > /dev/null; then
  cp -r "$ROOT/demo-vault" "$T/mg"; cd "$T/mg"; cp "$MESH" tools/mesh.py; printf '__pycache__/\nindex/.scratch/\n' > .gitignore; S1=$(ls -d sources/P001*)
  git init -q --bare "$T/mg.git"; git init -q -b main .; git config user.email t@t; git config user.name t; git remote add origin "$T/mg.git"
  git add -A > /dev/null; git commit -qm "a vault that versions its marked PDFs"; git push -q -u origin main 2> /dev/null
  git clone -q -b main "$T/mg.git" "$T/mg2"; git -C "$T/mg2" config user.email u@u; git -C "$T/mg2" config user.name u
  [ -n "$(git ls-files 'sources/*/P*_marked.pdf')" ] && python3 tools/mesh.py sync "tooling 1.25" > "$T/mg-s.txt" 2>&1
  [ -z "$(git ls-files 'sources/*/P*_marked.pdf')" ] && [ -z "$(git -C "$T/mg.git" ls-tree -r --name-only main | grep '_marked.pdf$')" ] && [ -f $S1/P001_marked.pdf ] && grep -q "^sources/\*/P\*_marked.pdf$" .gitignore && grep -q "^sync: 2 marked PDFs are no longer kept in git" "$T/mg-s.txt" && [ -z "$(git status --porcelain)" ] && pass "sync stops versioning the marked copies of an older vault and leaves them on disk" || { cat "$T/mg-s.txt"; git status --porcelain; fail "marked untracked"; }
  python3 "$T/annot.py" . add; python3 tools/mesh.py sync "my highlights" > "$T/mg-s.txt" 2>&1; git ls-files > "$T/lsf.txt" && grep -q "P001_annotations.json" "$T/lsf.txt" && [ -z "$(git ls-files 'sources/*/P*_marked.pdf')" ] && pass "sync commits the side file with the reader's annotations, not the marked copy" || { cat "$T/mg-s.txt"; fail "side file committed"; }
  (cd "$T/mg2" && python3 tools/mesh.py sync > "$T/mg2-s.txt" 2>&1); python3 "$T/land.py" . | grep "^user" > "$T/mg-u1.txt"
  [ -f "$T"/mg2/$S1/P001_marked.pdf ] && python3 "$T/land.py" "$T/mg2" | grep "^user" | cmp -s - "$T/mg-u1.txt" && [ "$(wc -l < "$T/mg-u1.txt")" = 7 ] && python3 "$T/land.py" "$T/mg2" > "$T/land.out" && grep -q "^land [0-9]* miss 0$" "$T/land.out" && [ -z "$(git -C "$T/mg2" status --porcelain)" ] && pass "another copy pulls, builds its own marked copies with the reader's annotations, and has nothing to commit" || { cat "$T/mg2-s.txt"; git -C "$T/mg2" status --porcelain; fail "marked copies after a pull"; }
fi
else pass "(PyMuPDF is not installed here, so the marked-copy checks are skipped)"; fi
# 41. build and check do each piece of work once, keep what they work out from unchanged files, and give the same results (1.26.0)
cp -r "$ROOT/demo-vault" "$T/inc"; cd "$T/inc"; cp "$MESH" tools/mesh.py; rm -rf index/.scratch
python3 - > k.txt 2>&1 <<'PY'
import sys, os, json; sys.path.insert(0, "tools"); import mesh
m = mesh.Mesh("."); calls = []
open("data.csv", "w").write("a,b\n1.5,2.25\n3,1000\n")
make = lambda: (calls.append(1), sorted(mesh.csv_numbers("data.csv")))[1]
a = list(mesh.kept("data.csv", "t-numbers", make, floats=True)); mesh._KEPT["mem"].clear()
b = list(mesh.kept("data.csv", "t-numbers", make, floats=True)); mesh._KEPT["mem"].clear()
print("kept ok" if a == b == [1.5, 2.25, 3.0, 1000.0] and len(calls) == 1 else f"kept BAD {a} {b} {calls}")
open("data.csv", "w").write("a,b\n1.5,2.25\n3,1000\n7,8\n"); mesh._KEPT["mem"].clear(); mesh._CSVNUMS.clear()
c = list(mesh.kept("data.csv", "t-numbers", make, floats=True)); mesh._KEPT["mem"].clear()
print("changed ok" if c == [1.5, 2.25, 3.0, 7.0, 8.0, 1000.0] and len(calls) == 2 else f"changed BAD {c} {calls}")
mesh.VERSION = "0.0.0-other"; d = list(mesh.kept("data.csv", "t-numbers", make, floats=True))
print("version ok" if len(calls) == 3 and d == c else f"version BAD {calls}")
t = mesh.kept("data.csv", "t-text", lambda: ["x", [1, 2]]); mesh._KEPT["mem"].clear(); print("json ok" if mesh.kept("data.csv", "t-text", lambda: 1 / 0) == ["x", [1, 2]] else "json BAD")
PY
grep -q "^kept ok" k.txt && grep -q "^changed ok" k.txt && grep -q "^version ok" k.txt && grep -q "^json ok" k.txt && pass "what is worked out from a file is kept between runs, and worked out again when the file or the tooling version changes" || { cat k.txt; fail "kept values"; }
python3 - > h.txt 2>&1 <<'PY'
import sys, re; sys.path.insert(0, "tools"); import mesh
def hits(cache=True):
    m = mesh.Mesh(".")
    if not cache: mesh._KEPT["dir"] = None
    return {p: mesh.concept_hits(m, p) for p in ("P001", "P002")}
plain = hits(False); cold = hits(); warm = hits()
same = lambda a, b: a == b and all(list(a[p]) == list(b[p]) and all(type(x) is tuple for h in b[p].values() for v in h.values() for x in v) for p in a)
print("hits ok" if same(plain, cold) and same(plain, warm) and plain["P001"] else "hits BAD")
f = "concepts/water.md"; t = open(f, encoding="utf-8").read(); t2 = re.sub(r"^aliases: \[(.*)\]$", lambda mo: f'aliases: [{mo.group(1)}, "solvent"]', t, count=1, flags=re.M); assert t2 != t; open(f, "w", encoding="utf-8").write(t2)
after, afterplain = hits(), hits(False)
print("alias ok" if same(after, afterplain) and after != warm else f"alias BAD {after == warm}")
PY
grep -q "^hits ok" h.txt && grep -q "^alias ok" h.txt && pass "where concepts are named in a source is kept between runs, matches a search from scratch, and is searched again for a concept whose names change" || { cat h.txt; fail "concept hits kept"; }
cp "$ROOT/demo-vault/concepts/water.md" concepts/water.md; rm -rf index/.scratch; (python3 tools/mesh.py check --all > c1.txt 2>&1 || true); (python3 tools/mesh.py check --all > c2.txt 2>&1 || true); ls index/.scratch/cache/hits-P001.json.gz > /dev/null && cmp -s c1.txt c2.txt && pass "check prints the same from kept values as from scratch" || { diff c1.txt c2.txt; fail "check with kept values"; }
for seed in 1 2 3 4; do PYTHONHASHSEED=$seed python3 tools/mesh.py zoom binding-capacity > z$seed.txt 2>&1; done
cmp -s z1.txt z2.txt && cmp -s z1.txt z3.txt && cmp -s z1.txt z4.txt && pass "zoom prints the same on every run: ties between concepts are settled by name, not by chance" || { diff z1.txt z2.txt; fail "zoom repeatable"; }
# 42. the citation index: a cited work indexed from its abstract reaches the hubs and the literature view
cp -r "$ROOT/demo-vault" "$T/ci"; cd "$T/ci"; cp "$MESH" tools/mesh.py; mkdir -p references
cat > references/R0900-doe-2020-rebinding-in-acetonitrile.md <<'REF'
---
type: reference
status: not-held
updated: 2026-11-23
---
# Doe & Roe (2020) Rebinding of analyte X in acetonitrile

## Abstract

Imprinted polymer films were rebound in acetonitrile over a range of temperatures. Capacity fell by a third between 25 and 45 degrees, and the films swelled by 12 per cent.

## What it claims
- Binding capacity falls with temperature in acetonitrile as it does in water ([[binding-capacity]], [[acetonitrile]], [[temperature]])
- The films swell by 12 per cent over the same range ([[swelling]])

## Notes

## Codes
- id:: R0900
- authors:: Doe, J.; Roe, R.
- year:: 2020
- title:: Rebinding of analyte X in acetonitrile
- journal:: J. Test
- kind:: article
- concepts:: [[binding-capacity]], [[acetonitrile]], [[swelling]]
- indexed:: 2026-11-23 — abstract from the publisher's page
- cited_by:: [[P001]] ref 1 — b0004
REF
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && pass "a vault with an indexed citation builds clean" || { grep -E "^ERROR|^warn  R0900" b.txt | head -4; fail "indexed build"; }
grep -q "Cited works about this, read only as abstracts (1)" concepts/acetonitrile.md && grep -q "R0900-doe-2020-rebinding-in-acetonitrile" concepts/acetonitrile.md && grep -q "Binding capacity falls with temperature in acetonitrile" concepts/acetonitrile.md && pass "the concept hub lists the indexed work, with what it claims" || { grep -A4 "Cited works" concepts/acetonitrile.md; fail "hub indexed works"; }
! grep -q "Cited works about this" concepts/film-thickness.md && pass "a concept the work does not name gets no indexed-works section" || { grep -A3 "Cited works about this" concepts/film-thickness.md; fail "hub indexed overreach"; }
python3 tools/mesh.py literature > lit.txt 2>&1
grep -q "Citation index: 1 of 1 cited works indexed from their abstracts" lit.txt && grep -qE "^acetonitrile +[0-9]+ +1 " lit.txt && pass "literature counts sources read against cited works indexed" || { cat lit.txt; fail "literature view"; }
python3 tools/mesh.py literature binding-capacity | grep -qE "^binding-capacity " && pass "literature can be asked about one concept" || { python3 tools/mesh.py literature binding-capacity; fail "literature one concept"; }
sed -i 's/^- concepts:: \[\[binding-capacity\]\].*$//' references/R0900-*.md; python3 tools/mesh.py build > b.txt 2>&1
grep -q "R0900: indexed but names no concept" b.txt && pass "an indexed card with no concepts is flagged" || { grep "R0900" b.txt; fail "indexed no concepts"; }
sed -i 's/^- indexed:: .*$//' references/R0900-*.md; python3 tools/mesh.py build > b.txt 2>&1
grep -q "R0900: has an abstract but no '- indexed::" b.txt && pass "an abstract with no provenance line is flagged" || { grep "R0900" b.txt; fail "abstract no provenance"; }
sed -i 's/^- id:: R0900$/- id:: R0900\n- indexed:: 2026-11-23 — from the publisher/' references/R0900-*.md
sed -i 's/^- The films swell by 12 per cent over the same range (\[\[swelling\]\])$/- The films swell by 12 per cent over the same range/' references/R0900-*.md
python3 tools/mesh.py build > b.txt 2>&1
grep -q "R0900: 1 of 2 claims from the abstract name no concept" b.txt && pass "claims that name no concept are flagged, counted, one line a card" || { grep "R0900" b.txt; fail "claim no concept"; }
# 57. the synthesis pass: findings and gaps read against the indexed works that bear on them, the check dated, concept pairs the literature draws (issue #63)
cp -r "$ROOT/demo-vault" "$T/syn"; cd "$T/syn"; cp "$MESH" tools/mesh.py; mkdir -p references
mkref() { cat > "references/$1.md" <<REF
---
type: reference
status: not-held
updated: 2026-11-23
---
# $2

## Abstract

$3

## What it claims
$4

## Notes

## Codes
- id:: ${1%%-*}
- authors:: Doe, J.
- year:: 2021
- title:: $2
- journal:: J. Test
- kind:: article
- concepts:: $5
- indexed:: 2026-11-23 — abstract from the publisher's page
- cited_by:: [[P001]] ref 1 — b0004
REF
}
mkref R0901-doe-2021-capacity-water "Capacity of imprinted films in hot water" "Films lost a third of their capacity in water between 25 and 45 degrees." "- Binding capacity falls with temperature in water ([[binding-capacity]], [[temperature]], [[water]])" "[[binding-capacity]], [[temperature]], [[water]]"
mkref R0902-doe-2021-swelling-solvent "Swelling in acetonitrile" "Films swell in acetonitrile." "- Films swell in acetonitrile ([[swelling]], [[acetonitrile]])" "[[swelling]], [[acetonitrile]]"
mkref R0903-doe-2021-retired-twin "A retired twin" "Films lost capacity." "- Capacity falls ([[binding-capacity]], [[temperature]], [[water]])" "[[binding-capacity]], [[temperature]], [[water]]"
sed -i 's/^- id:: R0903$/- id:: R0903\n- retired:: merged into [[R0901-doe-2021-capacity-water]]/' references/R0903-*.md
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && pass "a vault with indexed works builds clean before the synthesis pass" || { grep -E "^ERROR" b.txt | head -4; fail "synthesis build"; }
python3 tools/mesh.py literature > lit.txt 2>&1
grep -q "Citation index: 2 of 2 cited works indexed" lit.txt && pass "a retired indexed work counts on neither side of the citation index" || { head -3 lit.txt; fail "literature count with retired"; }
grep -q "^Synthesis against the index: .* have bearing works never checked .*literature --against" lit.txt && pass "literature says how many synthesis cards have bearing works never checked" || { cat lit.txt; fail "literature synthesis line"; }
python3 tools/mesh.py literature --against > la.txt 2>&1
grep -qE "^K001 +1 +never" la.txt && pass "literature --against lists each synthesis card with its bearing works and when it was checked" || { cat la.txt; fail "against summary"; }
python3 tools/mesh.py literature --against K001 > lk.txt 2>&1
grep -q "^  R0901 " lk.txt && grep -q "shares: binding-capacity, temperature, water" lk.txt && grep -q "      - Binding capacity falls with temperature in water$" lk.txt && ! grep -q "R0903" lk.txt && [ "$(grep -o "^  R09[0-9]*" lk.txt | tr -d ' \n')" = R0901R0902 ] && pass "literature --against K001 lists the work sharing its concepts first, with its claim, and no retired twin" || { cat lk.txt; fail "against one card"; }
python3 tools/mesh.py literature --against R0901 > /dev/null 2>&1 && fail "against a reference" || pass "literature --against refuses a card that is not a synthesis card"
K=$(ls findings/K001-*.md); grep -q "^- id:: K001$" "$K" || fail "test setup: K001 has no id line"
sed -i 's/^- id:: K001$/- id:: K001\n- literature_checked:: 2026-11-01 — 1 indexed works read; agree [[R0901-doe-2021-capacity-water]]/' "$K"
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && pass "a literature_checked line builds clean" || { grep -E "^ERROR" b.txt | head -4; fail "literature_checked build"; }
python3 tools/mesh.py literature --against > la.txt 2>&1
grep -qE "^K001 +1 +2026-11-01 +1 " la.txt && pass "a work indexed after the check makes the card stale" || { cat la.txt; fail "against stale"; }
python3 tools/mesh.py literature --against K001 | grep -q "R0901 .*\[new since check\]" && pass "the work indexed since the check is marked" || { python3 tools/mesh.py literature --against K001; fail "new since check"; }
sed -i 's/^- literature_checked:: 2026-11-01/- literature_checked:: 2026-12-01/' "$K"; python3 tools/mesh.py build > /dev/null 2>&1
python3 tools/mesh.py literature --against | grep -qE "^K001 +1 +2026-12-01 +0 " && pass "a check after the last indexing leaves the card current" || { python3 tools/mesh.py literature --against; fail "against current"; }
python3 tools/mesh.py literature --pairs --min 1 > lp.txt 2>&1
grep -q "acetonitrile + swelling: 1 works — R0902" lp.txt && ! grep -q "R0903" lp.txt && pass "literature --pairs lists concept pairs the abstracts claim together and no evidence card names together" || { cat lp.txt; fail "pairs"; }
grep -q "binding-capacity + temperature" lp.txt && fail "pairs lists a pair the brain's evidence already names together" || pass "a pair the brain's evidence names together is not listed"
sed -i 's/^# Capacity of imprinted films in hot water$/# Capacity of imprinted films in hot water: α-phase → β/' references/R0901-*.md
sed -i 's/^- title:: Capacity of imprinted films in hot water$/- title:: Capacity of imprinted films in hot water: α-phase → β/' references/R0901-*.md
PYTHONIOENCODING=cp1252 PYTHONUTF8=0 python3 tools/mesh.py literature --against K001 > enc.txt 2>&1 && grep -q "hot water: ?-phase ? ?" enc.txt && pass "a console whose code page lacks a character prints it as ? and finishes (issue #64)" || { cat enc.txt | tail -3; fail "console encoding"; }
sed -i 's/^# Capacity of imprinted films in hot water: α-phase → β$/# Doe (2021) Capacity of imprinted films. J. Test 3, 1-9 (2021)/' references/R0901-*.md
python3 tools/mesh.py build > b.txt 2>&1; grep -q "R0901: heading does not end with its title:: line; set it to '# Doe (2021) Capacity of imprinted films in hot water" b.txt && pass "a reference heading left behind its corrected title is flagged, with the heading to use" || { grep R0901 b.txt; fail "heading check"; }
grep -q "R0902: heading does not end" b.txt && fail "a heading that ends with its title is flagged" || pass "a heading that matches its title is left alone"
sed -i 's/^- id:: R0902$/- id:: R0902\n- held:: [[P001]]/; s/^status: not-held$/status: held/' references/R0902-*.md
python3 tools/mesh.py build > b.txt 2>&1; grep -q "R0902: held as P001, which cites it" b.txt && pass "a work marked held by the very source that cites it is flagged" || { grep R0902 b.txt; fail "self-held check"; }

# 2.3.3: the list for one card ranks by wording as well as concepts; the indexed works as batch files for a full read
rm -rf "$T/lit3"; cp -r "$ROOT/demo-vault" "$T/lit3"; cd "$T/lit3"; cp "$MESH" tools/mesh.py; mkdir -p references; bad=0
mkref R0911-doe-2021-unrelated "Storage of dry powders" "Powders were kept in closed jars." "- Powders keep for a year in closed jars ([[acetonitrile]])" "[[acetonitrile]]"
mkref R0912-doe-2021-wording "Rebinding by heated films" "Batch rebinding to a polymer film fell threefold on heating." "- Heating an imprinted polymer from 25 to 45 degrees cuts batch rebinding threefold ([[swelling|swollen films]])" "[[swelling]]"
mkref R0913-doe-2021-concepts "Capacity in hot water" "Capacity fell." "- Capacity falls ([[binding-capacity]], [[temperature]], [[water]])" "[[binding-capacity]], [[temperature]], [[water]]"
mkref R0914-doe-2021-no-abstract "A note on films" "None." "- No abstract was found; the citing passage names a film ([[swelling]])" "[[swelling]]"
sed -i 's/^- indexed:: 2026-11-23/- indexed:: 2026-12-05/' references/R0912-*.md; python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt || { grep "^ERROR" b.txt; fail "2.3.3 build"; }
order() { grep -o "^  R09[0-9]*" "$1" | tr -d ' ' | tr '\n' ' '; }
python3 tools/mesh.py literature --against K001 > a1.txt; python3 tools/mesh.py literature --against K001 --all > a2.txt; python3 tools/mesh.py literature --against K001 --top 1 > a3.txt
order a1.txt | grep -q "R0912 .*R0911 " && grep -A1 "^  R0912 " a1.txt | grep -q "^      shares:$" && grep -A2 "^  R0912 " a1.txt | grep -q "^      - Heating an imprinted polymer" && pass "a work that shares the card's words and no concept is listed, above an unrelated one" || { cat a1.txt; fail "literature --against by wording"; }
head -1 a1.txt | grep -q "^A ranked list, not a complete one: .* top 125 works held about four fifths .*section 7a) is the complete check\.$" && [ "$(order a2.txt | wc -w)" = 4 ] && [ "$(order a3.txt | wc -w)" = 1 ] && grep -q "4 indexed works ranked by wording and shared concepts, 1 shown" a3.txt && grep -q "… 3 more" a3.txt && pass "literature --against <card> says it is not complete; --top 1 shows one work and --all shows all" || { cat a1.txt a2.txt a3.txt; fail "literature --against --top and --all"; }
cp MESH.json "$T/mesh3.json"; sed -i 's/^ "schema": 1,/ "schema": 1,\n "literature_against_top": 2,/' MESH.json; python3 tools/mesh.py literature --against K001 > a4.txt; python3 tools/mesh.py literature --against K001 --top 3 > a5.txt; cp "$T/mesh3.json" MESH.json
for h in 1 2 3; do PYTHONHASHSEED=$h python3 tools/mesh.py literature --against K001 | cmp -s - a1.txt || bad=1; done
for x in 0 x -1; do python3 tools/mesh.py literature --against K001 --top $x > /dev/null 2>&1 && bad=1; done
[ $bad = 0 ] && [ "$(order a4.txt | wc -w)" = 2 ] && [ "$(order a5.txt | wc -w)" = 3 ] && pass "literature_against_top sets how many works are shown, --top overrides it, and the order never changes between runs" || { cat a4.txt a5.txt; fail "literature_against_top"; }
python3 tools/mesh.py literature --against > a6.txt; head -1 a6.txt | grep -qF "(counts by shared concepts, which link under half of the bearing works; a full read checks every card)" && pass "the table of synthesis cards says what its counts miss" || { cat a6.txt; fail "literature --against heading"; }
B="$T/lit3-out"; rm -rf "$B"; bad=0; python3 tools/mesh.py literature --batch --out "$B" > b1.txt || bad=1
python3 - "$B/batch-01.txt" <<'PY' || bad=1
import sys
t = open(sys.argv[1], encoding="utf-8").read()
assert [w.split("\n")[0] for w in t.strip().split("\n\n")] == ["R0911 | Storage of dry powders", "R0912 | Rebinding by heated films", "R0913 | Capacity in hot water"], t
assert "R0912 | Rebinding by heated films\n- Heating an imprinted polymer from 25 to 45 degrees cuts batch rebinding threefold (swollen films)\n" in t and "[[" not in t, t
PY
grep -q "^3 indexed works in 1 batch file of at most 600, .*; 1 left out, whose claims say no abstract was found\.$" b1.txt && grep -q "^To use them: one agent for each block of 10 to 16 synthesis cards and each batch" b1.txt || bad=1
[ $bad = 0 ] && pass "literature --batch writes the works as batch files outside the vault" || { cat b1.txt "$B"/*; fail "literature --batch"; }
python3 tools/mesh.py literature --batch --out "$B-2" --size 2 > b2.txt || bad=1; [ "$(grep -hc "^R09" "$B-2/batch-01.txt" "$B-2/batch-02.txt" | tr '\n' ' ')" = "2 1 " ] || bad=1
python3 tools/mesh.py literature --batch --out "$B-2" --since 2026-12-05 > b3.txt || bad=1; [ "$(grep -h "^R09" "$B-2/batch-01.txt")" = "R0912 | Rebinding by heated films" ] && grep -q "still in the folder: batch-02.txt" b3.txt || bad=1
[ $bad = 0 ] && pass "literature --batch keeps to --size and --since, and names files left from an earlier run" || { cat b2.txt b3.txt; fail "literature --batch --size and --since"; }
ln -s "$PWD" "$T/lit3-link"
for x in "--out batches" "--out ." "--out $T/lit3-link/batches" "" "--out $B-3 --since 5-12-2026" "--out $B-3 --size 0" "--out $B-3 --nosuch"; do python3 tools/mesh.py literature --batch $x > b4.txt 2>&1 && { echo "taken: $x"; bad=1; }; done
python3 tools/mesh.py literature --batch --out batches > b5.txt 2>&1 || true; grep -q "is inside the vault; give a folder outside it" b5.txt || bad=1; [ ! -e batches ] && [ ! -e "$B-3" ] || bad=1
BRAIN_MESH_READ_ONLY=1 python3 tools/mesh.py literature --batch --out "$B-4" > /dev/null && [ -s "$B-4/batch-01.txt" ] || bad=1
[ $bad = 0 ] && pass "literature --batch refuses a folder inside the vault or a wrong option, and runs in a read-only session" || { cat b4.txt; fail "literature --batch refusals"; }

# 58. every concept across every source and indexed abstract, with a record; the batch handover applied by the tooling (1.34.0, issue #66)
cp -r "$ROOT/demo-vault" "$T/cov"; cd "$T/cov"; cp "$MESH" tools/mesh.py; mkdir -p references
mkidx() { cat > "references/$1.md" <<REF
---
type: reference
status: not-held
updated: 2026-11-23
---
# $2

## Abstract

$3

## What it claims
$4

## Notes

## Codes
- id:: ${1%%-*}
- authors:: Roe, A.
- year:: 2022
- title:: $2
- journal:: J. Test
- kind:: article
- concepts:: $5
- indexed:: 2026-11-23 — abstract from the publisher's page
- cited_by:: [[P001]] ref 1 — b0004
REF
}
mkidx R0911-roe-2022-swelling-films "Swelling of imprinted films in organic solvents" "Films were cast and tested." "- Films change size in organic media ([[acetonitrile]])" "[[acetonitrile]]"
mkidx R0912-roe-2022-uptake "Uptake of analyte by thin films" "Uptake was measured at several temperatures between 20 and 60 degrees." "- Uptake depends on film preparation ([[film-thickness]])" "[[film-thickness]]"
mkidx R0913-roe-2022-kinetics "Imprinting kinetics of thin films" "Kinetics were followed for an hour." "- Imprinting is slow ([[film-thickness]])" "[[film-thickness]]"
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && pass "a vault with abstracts that name unlinked concepts builds without errors" || { grep -E "^ERROR" b.txt | head -4; fail "coverage setup build"; }
[ -f ledger/concept-coverage.md ] && grep -q "^# Concept coverage" ledger/concept-coverage.md && pass "build writes ledger/concept-coverage.md, the record of which concepts are meshed where" || fail "no concept-coverage ledger"
grep -q "^- \[\[swelling\]\] .*to do R0911" ledger/concept-coverage.md && grep -q "^- \[\[temperature\]\] .*to do R0912" ledger/concept-coverage.md && pass "the record names each concept's abstracts still to mesh" || { cat ledger/concept-coverage.md; fail "coverage rows"; }
grep -q "Concepts: [0-9]* of [0-9]* meshed across every source and indexed abstract; [0-9]* still to do" ledger/concept-coverage.md && pass "the record carries the line sync ends with" || fail "coverage line"
python3 tools/mesh.py check > c.txt 2>&1 || true
grep -q "concept mentions in 2 indexed abstracts are neither linked" c.txt && pass "check counts abstract mentions neither linked nor decided" || { grep -i abstract c.txt | head -3; fail "check abstract todo"; }
python3 tools/mesh.py scan --abstracts > sa.txt 2>&1
grep -q "^- swelling (1): R0911" sa.txt && grep -q "^- temperature (1): R0912" sa.txt && pass "scan --abstracts lists the concepts each indexed abstract names without linking" || { cat sa.txt; fail "scan --abstracts list"; }
python3 tools/mesh.py scan --abstracts --apply > sp.txt 2>&1
grep -q "^- concepts:: \[\[acetonitrile\]\], .*\[\[swelling\]\]" references/R0911-*.md && ! grep -q "\[\[temperature\]\]" references/R0912-*.md && pass "--apply links a concept named in the title, and leaves one named only in the abstract for a decision" || { grep concepts references/R091*.md; cat sp.txt; fail "apply"; }
grep -q "^- temperature (1): R0912" sp.txt && pass "what --apply leaves is listed for a decision" || { cat sp.txt; fail "apply leftover"; }
sed -i 's/^- id:: R0912$/- id:: R0912\n- concept_decided:: [[temperature]] — the temperatures are the assay'"'"'s range, not its subject/' references/R0912-*.md
python3 tools/mesh.py scan --abstracts > sd.txt 2>&1
grep -q "every concept the indexed abstracts name is linked or decided" sd.txt && pass "a concept_decided:: line settles a mention" || { cat sd.txt; fail "decided"; }
python3 tools/mesh.py build > b2.txt 2>&1
grep -q "^- \[\[temperature\]\]" ledger/concept-coverage.md && fail "temperature still listed to do" || pass "the record moves a settled concept to meshed everywhere"
sed -i 's/^- concept_decided:: .*$//' references/R0912-*.md
C=concepts/temperature.md; sed -i 's/^## Codes$/## Codes\n- abstract_scan:: title — an everyday word in methods sections/' "$C"
python3 tools/mesh.py scan --abstracts temperature > st.txt 2>&1
grep -q "linked or decided for temperature" st.txt && pass "abstract_scan:: title counts a concept only where a title names it" || { cat st.txt; fail "abstract_scan scope"; }
python3 tools/mesh.py build > /dev/null 2>&1; grep -q "^- \[\[temperature\]\]: title — an everyday word" ledger/concept-coverage.md && pass "the record lists each concept whose abstract mentions count only in part" || fail "scoped list"
# a new concept is looked for at once in the abstracts and the sources
python3 tools/mesh.py propose imprinting-kinetics "How fast an imprinted film takes up its template while it forms." --kind concept > /dev/null 2>&1
python3 tools/mesh.py adopt imprinting-kinetics --top "a test vault with no hierarchy" > ad.txt 2>&1
grep -q "imprinting-kinetics: linked on 1 indexed abstract that name it in the title or a claim" ad.txt && grep -q "\[\[imprinting-kinetics\]\]" references/R0913-*.md && pass "adopt links a new concept on every indexed abstract whose title names it, and says which sources to scan" || { cat ad.txt; grep concepts references/R0913-*.md; fail "adopt backfill"; }
# the batch handover
P=$(ls -d sources/P001-*); E5=$(basename "$P"/P001-005-*.md .md); E3=$(basename "$P"/P001-003-*.md .md); E4=$(basename "$P"/P001-004-*.md .md)
Q=$(ls -d sources/P002-*); F2=$(basename "$Q"/P002-002-*.md .md); F3=$(basename "$Q"/P002-003-*.md .md)
python3 tools/mesh.py propose film-cracking "Cracks that open in a film as it swells and dries." --from P001 > /dev/null 2>&1
cat > "$P/P001_progress.md" <<NOTE
# P001 progress

## Hub facts
- [[swelling]] :: Films thicken by 18 percent in water at 45 degrees — [[$E5]]
- [[film-cracking]] :: Films crack after three cycles — [[$E5]]
- [[film-thickness]] :: Films thicken by a fifth after one cycle in hot water, a line long enough that the agent
  wrapped it — [[$E5]]

## Key figures
- none

## Links to papers in this batch
- [[$E3]] extends [[$F2]] — the same capacity measured in water rather than acetonitrile

## Contradictions
- [[$E4]] against [[$F3]]: Capacity collapses at 45 degrees in water but holds in acetonitrile
NOTE
python3 tools/mesh.py check > hc.txt 2>&1 || true
grep -q "P001: integrated, but 4 items of its extraction agent's handover are not yet in the shared files" hc.txt && pass "check will not take a source as integrated while its handover is unapplied" || { grep P001 hc.txt | head -3; fail "handover check"; }
python3 tools/mesh.py handover P001 > h1.txt 2>&1
grep -q "^P001: 4 ready, 1 waiting" h1.txt && grep -q "\[waiting\] Hub facts: .*film-cracking" h1.txt && pass "handover lists what is ready and what waits on a proposed concept" || { cat h1.txt; fail "handover dry"; }
python3 tools/mesh.py handover P001 --apply > h2.txt 2>&1
grep -q "^## What is known$" concepts/swelling.md && grep -q "^- Films thicken by 18 percent in water at 45 degrees (Smith .*\[\[$E5|P001-005\]\])$" concepts/swelling.md && pass "--apply writes a hub fact into What is known, citing its source and evidence card" || { cat h2.txt; sed -n 1,20p concepts/swelling.md; fail "hub fact"; }
grep -q "^- extends:: \[\[P002-002[^]]*\]\] — the same capacity measured in water rather than acetonitrile$" "$P/$E3.md" && pass "--apply writes a link to a paper in the same batch on the agent's card" || fail "batch link"
ls contradictions/ | grep -q "capacity-collapses" && pass "--apply logs a handed-over contradiction on the register" || { ls contradictions; cat h2.txt; fail "contradiction"; }
python3 tools/mesh.py handover P001 --apply > h3.txt 2>&1
grep -q "^P001: 4 applied, 1 waiting" h3.txt && grep -q "a line long enough that the agent wrapped it" concepts/film-thickness.md && [ "$(grep -c "Films thicken by 18 percent" concepts/swelling.md)" = 1 ] && pass "handover run again applies nothing twice" || { cat h3.txt; fail "idempotent"; }
python3 tools/mesh.py build > b3.txt 2>&1; grep -q "check: 0 errors" b3.txt && pass "the vault builds clean once the handover is applied" || { grep -E "^ERROR" b3.txt | head -4; fail "build after handover"; }
# build resolves connections by default: a finished handover and a concept in an abstract's title, with nothing run by hand
mkidx R0914-roe-2022-acetonitrile "Acetonitrile uptake by films" "Uptake was measured." "- Films take up solvent ([[film-thickness]])" "[[film-thickness]]"
Q=$(ls -d sources/P002-*); F1=$(basename "$Q"/P002-001-*.md .md)
printf '# P002 progress

## Hub facts
- [[swelling]] :: Capacity was read by microbalance rather than by assay — [[%s]]
' "$F1" > "$Q/P002_progress.md"
env -u BRAIN_MESH_NO_RESOLVE python3 tools/mesh.py resolve --dry > rd.txt 2>&1
grep -qE "^would resolve: 1 hub facts, [0-9]+ concepts linked on indexed abstracts" rd.txt && ! grep -q "\[\[acetonitrile\]\]" references/R0914-*.md && pass "resolve --dry says what build would connect, and changes nothing" || { cat rd.txt; fail "resolve dry"; }
env -u BRAIN_MESH_NO_RESOLVE python3 tools/mesh.py build > br.txt 2>&1
grep -qE "^resolved: 1 hub facts, [0-9]+ concepts linked on indexed abstracts" br.txt && grep -q "\[\[acetonitrile\]\]" references/R0914-*.md && grep -q "Capacity was read by microbalance" concepts/swelling.md && pass "build applies a finished handover and links a concept an abstract's title names, by default" || { head -5 br.txt; fail "build resolves"; }
grep -q "check: 0 errors" br.txt && pass "the vault builds clean after the connections are made" || { grep -E "^ERROR" br.txt | head -3; fail "build after resolve"; }
env -u BRAIN_MESH_NO_RESOLVE python3 tools/mesh.py resolve --dry > rd2.txt 2>&1
grep -q "^would resolve: nothing new" rd2.txt && pass "once resolved, nothing is made twice" || { cat rd2.txt; fail "resolve idempotent"; }
mkidx R0915-roe-2022-swelling-again "Swelling again" "Films swell." "- Films swell ([[film-thickness]])" "[[film-thickness]]"
python3 - <<PY
import json; p="MESH.json"; d=json.load(open(p)); d["auto_resolve"]=False; json.dump(d, open(p,"w"), indent=1)
PY
env -u BRAIN_MESH_NO_RESOLVE python3 tools/mesh.py build > bn.txt 2>&1
! grep -q "\[\[swelling\]\]" references/R0915-*.md && ! grep -q "^resolved:" bn.txt && pass "a vault with auto_resolve false in MESH.json builds without making connections" || fail "auto_resolve off"
# a proposed concept as a categorical condition value is a warning, like every link to a proposal (issue #72)
python3 tools/mesh.py propose ethanol "Ethanol as the solvent a film is tested in." --kind entity --from P001 > /dev/null 2>&1
E3F=$(ls sources/P001-*/P001-003-*.md); sed -i 's/^- when:: \[\[solvent\]\] = \[\[water\]\]/- when:: [[solvent]] = [[ethanol]]/' "$E3F"
python3 tools/mesh.py check P001 > cp.txt 2>&1 || true
grep -q "^- when:: \[\[solvent\]\] = \[\[ethanol\]\]" "$E3F" && ! grep -q "solvent is categorical, so its value must be a concept link" cp.txt && pass "a categorical condition value that links a proposed concept is not an error" || { grep -i categorical cp.txt; fail "proposed categorical value"; }
sed -i 's/^- when:: \[\[solvent\]\] = \[\[ethanol\]\]/- when:: [[solvent]] = ethanol/' "$E3F"
python3 tools/mesh.py check P001 > cp2.txt 2>&1 || true
grep -q "solvent is categorical, so its value must be a concept link (got 'ethanol')" cp2.txt && pass "a categorical condition value that is no link at all is still an error" || { grep -i categorical cp2.txt; fail "plain categorical value"; }
cd "$ROOT"

# 59. every adopted concept swept across the sources, mechanically: links where a card already names it, the rest owed until worked (1.35.0)
cp -r "$ROOT/demo-vault" "$T/sw"; cd "$T/sw"; cp "$MESH" tools/mesh.py
E1=$(ls sources/P001-*/P001-001-*.md)
python3 tools/mesh.py propose spin-coating "Casting a film by spinning the substrate while the solution spreads." --kind technique --alias "spin coated" > /dev/null 2>&1
python3 tools/mesh.py adopt spin-coating --top "a test vault with no hierarchy" > ad.txt 2>&1
grep -q "spin-coating: linked on 1 card whose own text already names it, in 1 source" ad.txt && grep -q "\[\[spin-coating\]\]" "$E1" && pass "adopt links a new concept on a card whose own text already names it at its passage" || { cat ad.txt; grep concepts "$E1"; fail "adopt links named"; }
grep -q "^- adopted:: [0-9-]*$" concepts/spin-coating.md && pass "adopt dates the concept, so the sweep owed for it can be counted" || fail "adopted date"
python3 tools/mesh.py propose unexpected-result "A result its authors did not expect and could not explain." --kind concept --alias "unexpectedly" > /dev/null 2>&1
python3 tools/mesh.py adopt unexpected-result --top "a test vault with no hierarchy" > ad2.txt 2>&1
grep -q "^Sweep owed: " ad2.txt && pass "adopt ends by saying what sweep is owed" || { cat ad2.txt; fail "adopt sweep line"; }
python3 tools/mesh.py sweep > sw.txt 2>&1
grep -q "^Batch 1 " sw.txt && grep -q "P001: .*unexpected-result (1)" sw.txt && pass "sweep lists the passages owed, in batches by source" || { cat sw.txt; fail "sweep list"; }
python3 tools/mesh.py check > c.txt 2>&1 || true
grep -q "unexpected-result: adopted .*still named in .*P001.*mesh.py sweep unexpected-result" c.txt && pass "check warns while an adopted concept is unswept" || { grep -i temperature c.txt; fail "check sweep warning"; }
SC="$(ls -d sources/P001-*)/P001_scan.md"
printf '\n### [[unexpected-result]]\n- decided:: [[unexpected-result]] — the oddity card P001-006 states the unexplained rise\n' >> "$SC"
python3 tools/mesh.py sweep unexpected-result > sw2.txt 2>&1
! grep -q "P001: .*unexpected-result" sw2.txt && pass "a decided:: line in the source's scan file settles what is owed" || { cat sw2.txt; fail "sweep decided"; }
sed -i 's/, \[\[spin-coating\]\]//' "$E1"
env -u BRAIN_MESH_NO_RESOLVE python3 tools/mesh.py build > b.txt 2>&1
grep -q "concept links on cards that already name them" b.txt && grep -q "\[\[spin-coating\]\]" "$E1" && pass "build links a concept on a card that names it at its passage, by default" || { grep -E "^resolved|check:" b.txt; fail "build links named"; }
grep -q "check: 0 errors" b.txt && pass "the vault builds clean with the sweep tooling" || { grep -E "^ERROR" b.txt | head -3; fail "build clean 59"; }
cd "$ROOT"

# 43. the citation index feeds discovery: abstracts raise terms the brain cannot name, and a high-priority work heads the reading list
cp -r "$ROOT/demo-vault" "$T/cid"; cd "$T/cid"; cp "$MESH" tools/mesh.py; mkdir -p references
cat > references/R0901-doe-2019-capacity-of-imprinted-films.md <<'REF'
---
type: reference
status: not-held
updated: 2026-11-23
---
# Doe & Roe (2019) Capacity of imprinted films

## Abstract

Rebinding was measured against cavity rigidity in a series of films. Stiffer cavities held more analyte.

## What it claims
- Capacity rises with stiffer cavities ([[binding-capacity]])

## Notes

## Codes
- id:: R0901
- authors:: Doe, J.; Roe, R.
- year:: 2019
- title:: Capacity of imprinted films
- journal:: J. Test
- kind:: article
- concepts:: [[binding-capacity]]
- indexed:: 2026-11-23 — abstract from the publisher's page
- cited_by:: [[P001]] ref 1 — b0004
REF
cat > references/R0902-doe-2020-films-cast-from-toluene.md <<'REF'
---
type: reference
status: not-held
updated: 2026-11-23
---
# Doe & Roe (2020) Films cast from toluene

## Abstract

Casting solvent set the cavity rigidity of the finished film, and with it the capacity.

## What it claims
- Casting solvent sets capacity ([[binding-capacity]])

## Notes

## Codes
- id:: R0902
- authors:: Doe, J.; Roe, R.
- year:: 2020
- title:: Films cast from toluene
- journal:: J. Test
- kind:: article
- concepts:: [[binding-capacity]]
- indexed:: 2026-11-23 — abstract from the publisher's page
- cited_by:: [[P002]] ref 2 — b0004
REF
cat > references/R0903-doe-2021-a-model-of-rebinding.md <<'REF'
---
type: reference
status: not-held
updated: 2026-11-23
---
# Doe & Roe (2021) A model of rebinding

## Abstract

A two-parameter model in which cavity rigidity and swelling together set the capacity.

## What it claims
- Two parameters account for capacity ([[binding-capacity]])

## Notes

## Codes
- id:: R0903
- authors:: Doe, J.; Roe, R.
- year:: 2021
- title:: A model of rebinding
- journal:: J. Test
- kind:: article
- concepts:: [[binding-capacity]]
- indexed:: 2026-11-23 — abstract from the publisher's page
- cited_by:: [[P001]] ref 3 — b0004
REF
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && pass "three indexed citations build clean" || { grep -E "^ERROR|^warn  R090" b.txt | head -4; fail "indexed trio build"; }
python3 tools/mesh.py beyond terms > bt.txt 2>&1
grep -q "cavity rigidity — in 3 cited works" bt.txt && pass "a term only the abstracts use is raised for the user to judge" || { grep -i "cavity\|cited works" bt.txt | head -5; fail "abstract term not raised"; }
grep -q "titles, and abstracts where indexed" bt.txt && pass "the cited section says it reads abstracts too" || { grep -n "they cite" bt.txt; fail "cited section heading"; }
sed -i 's/^- indexed:: .*$//' references/R090*.md; python3 tools/mesh.py beyond terms > bt2.txt 2>&1
! grep -q "cavity rigidity" bt2.txt && pass "with the cards unindexed the same term stays invisible: it comes from the abstracts" || { grep -i "cavity" bt2.txt; fail "term raised without the index"; }
sed -i 's/^- concepts:: /- indexed:: 2026-11-23 — from the publisher\n- concepts:: /' references/R090*.md
python3 tools/mesh.py priority R0901 high "the measurement every card here assumes and none rests on" --indexer > /dev/null 2>&1
python3 tools/mesh.py build > b.txt 2>&1; python3 tools/mesh.py literature > lit.txt 2>&1
grep -q "Cited works set high priority (1: 1 by the indexer)" lit.txt && grep -q "R0901 .*\[by the indexer\]" lit.txt && grep -q "the measurement every card here assumes" lit.txt && pass "a cited work set high while indexing heads the reading list, with its reason" || { cat lit.txt; fail "high-priority reading list"; }
cat > references/R0904-ruiz-2018-a-gradient-optimiser.md <<'REF'
---
type: reference
status: not-held
updated: 2026-11-23
---
# Ruiz (2018) A gradient optimiser

## Abstract

A first-order optimiser with per-parameter step sizes. It converges faster than plain gradient descent on the benchmarks tried.

## What it claims
- The optimiser converges faster than plain gradient descent

## Notes

## Codes
- id:: R0904
- authors:: Ruiz, A.
- year:: 2018
- title:: A gradient optimiser
- journal:: J. Test
- kind:: article
- concepts:: none — generic machine-learning method, outside what this vault is about
- indexed:: 2026-11-23 — abstract from the publisher's page
- cited_by:: [[P001]] ref 4 — b0004
REF
python3 tools/mesh.py build > b.txt 2>&1
! grep -qE "R0904: (indexed but names no concept|[0-9]+ of [0-9]+ claims)" b.txt && grep -q "check: 0 errors" b.txt && pass "a work the vault has no concept for is indexed for the record, with no complaint" || { grep "R0904" b.txt; fail "concepts none"; }
python3 tools/mesh.py literature --unindexed > lu.txt 2>&1
! grep -q "R0904" lu.txt && pass "a 'concepts:: none' work does not count as still to index" || { cat lu.txt; fail "concepts none unindexed"; }
sed -i 's/^- concepts:: none .*$/- concepts:: none/' references/R0904-*.md; python3 tools/mesh.py build > b.txt 2>&1
grep -q "R0904: '- concepts:: none' needs a reason" b.txt && pass "'none' with no reason is sent back for one" || { grep "R0904" b.txt; fail "concepts none reason"; }
# 44. the thin concepts a gap card does not cover yet (the citation index, section 5a)
cp -r "$ROOT/demo-vault" "$T/gc"; cd "$T/gc"; cp "$MESH" tools/mesh.py; mkdir -p references
python3 - <<'PY'
import json
c = json.load(open("MESH.json", encoding="utf-8"))
c["literature_gap_min"], c["literature_gap_ratio"] = 2, 1
json.dump(c, open("MESH.json", "w", encoding="utf-8"), indent=1)
PY
cat > references/R0911-roe-2016-how-long-to-equilibrate.md <<'REF'
---
type: reference
status: not-held
updated: 2026-11-24
---
# Roe (2016) How long to equilibrate

## Abstract

Films were followed to equilibrium over four days.

## What it claims
- Equilibrium takes four days ([[equilibration-time]])

## Notes

## Codes
- id:: R0911
- authors:: Roe, R.
- year:: 2016
- title:: How long to equilibrate
- journal:: J. Test
- kind:: article
- concepts:: [[equilibration-time]]
- indexed:: 2026-11-24 — abstract from the publisher's page
- cited_by:: [[P001]] ref 11 — b0004
REF
cat > references/R0912-roe-2017-equilibrium-in-thin-films.md <<'REF'
---
type: reference
status: not-held
updated: 2026-11-24
---
# Roe (2017) Equilibrium in thin films

## Abstract

Thin films reached equilibrium sooner than thick ones.

## What it claims
- Thinner films equilibrate sooner ([[equilibration-time]])

## Notes

## Codes
- id:: R0912
- authors:: Roe, R.
- year:: 2017
- title:: Equilibrium in thin films
- journal:: J. Test
- kind:: article
- concepts:: [[equilibration-time]]
- indexed:: 2026-11-24 — abstract from the publisher's page
- cited_by:: [[P001]] ref 12 — b0004
REF
cat > references/R0913-roe-2018-a-faster-equilibration-protocol.md <<'REF'
---
type: reference
status: not-held
updated: 2026-11-24
---
# Roe (2018) A faster equilibration protocol

## Abstract

Stirring shortened the time to equilibrium by half.

## What it claims
- Stirring halves the time to equilibrium ([[equilibration-time]])

## Notes

## Codes
- id:: R0913
- authors:: Roe, R.
- year:: 2018
- title:: A faster equilibration protocol
- journal:: J. Test
- kind:: article
- concepts:: [[equilibration-time]]
- indexed:: 2026-11-24 — abstract from the publisher's page
- cited_by:: [[P001]] ref 13 — b0004
REF
cat > references/R0914-roe-2019-capacity-of-a-washed-film.md <<'REF'
---
type: reference
status: not-held
updated: 2026-11-24
---
# Roe (2019) Capacity of a washed film

## Abstract

Washing lowered the capacity of every film tried.

## What it claims
- Washing lowers capacity ([[binding-capacity]])

## Notes

## Codes
- id:: R0914
- authors:: Roe, R.
- year:: 2019
- title:: Capacity of a washed film
- journal:: J. Test
- kind:: article
- concepts:: [[binding-capacity]]
- indexed:: 2026-11-24 — abstract from the publisher's page
- cited_by:: [[P001]] ref 14 — b0004
REF
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && pass "a vault whose cited works outrun its reading builds clean" || { grep -E "^ERROR|^warn  R091" b.txt | head -4; fail "gap candidates build"; }
python3 tools/mesh.py literature --gaps > lg.txt 2>&1
grep -q "equilibration-time: 3 cited works against" lg.txt && pass "a concept the cited works cover and no gap card names is raised as a gap candidate" || { cat lg.txt; fail "gap candidate not raised"; }
grep -A3 "equilibration-time: 3 cited works" lg.txt | grep -q "R0911" && pass "the works that carry the weight are named, to argue the candidate from" || { cat lg.txt; fail "gap candidate works"; }
! grep -q "^  binding-capacity:" lg.txt && pass "a concept a gap card already covers is not raised again" || { cat lg.txt; fail "gap candidate duplicates a gap card"; }
python3 tools/mesh.py literature > lit.txt 2>&1
! grep -q "cited works against" lit.txt && pass "the gap candidates stay behind --gaps, off the plain literature view" || { cat lit.txt; fail "gaps leaked into literature"; }
# 45. chronology: a claim with a shelf life, the sources read since, and progress that is not a contradiction
cp -r "$ROOT/demo-vault" "$T/ch"; cd "$T/ch"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*)
cat > $S1/P001-900-no-film-has-been-imaged-in-acetonitrile.md <<'CARD'
---
type: claim
status: asserted
updated: 2026-11-24
---
# No film has been imaged in acetonitrile, so the swelling is inferred rather than seen

No measurement of film swelling in acetonitrile has been reported, and the authors say the figure is inferred from capacity alone. ^b0004

## Codes
- id:: P001-900
- concepts:: [[swelling]], [[acetonitrile]]
- anchor:: [[P001_text#^b0004]]
- loc:: "imprinted polymer films"
CARD
cat > $S2/P002-900-films-imaged-in-acetonitrile.md <<'CARD'
---
type: observation
status: measured
updated: 2026-11-24
---
# Films were imaged in acetonitrile and swelled by 12 per cent

Direct imaging gave a swelling of 12 per cent in acetonitrile. ^b0004

## Codes
- id:: P002-900
- concepts:: [[swelling]], [[acetonitrile]]
- value:: [[swelling]] = 12 per cent in acetonitrile
- anchor:: [[P002_text#^b0004]]
- loc:: "imprinted polymer films"
CARD
python3 - <<'PY'
import json
c = json.load(open("MESH.json", encoding="utf-8")); c["chronology_stale_years"] = 1
json.dump(c, open("MESH.json", "w", encoding="utf-8"), indent=1)
PY
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && pass "a vault with a dated claim builds clean" || { grep -E "^ERROR" b.txt | head -3; fail "chronology build"; }
python3 tools/mesh.py chronology > ch.txt 2>&1
grep -q "P001-900" ch.txt && pass "a claim that no measurement exists is raised as having a shelf life" || { cat ch.txt; fail "perishable not raised"; }
grep -A1 "P001-900" ch.txt | grep -q "P002" && pass "the source read since, on the same concepts, is named beside it" || { cat ch.txt; fail "later source not named"; }
! grep -q "P002-900" ch.txt && pass "a measurement is not a dated claim: only the types that carry one are read" || { cat ch.txt; fail "observation raised"; }
sed -i 's|^- loc:: "imprinted polymer films"$|- loc:: "imprinted polymer films"\n- superseded_by:: [[P002-900]] — imaged directly in 2023|' $S1/P001-900-*.md
python3 tools/mesh.py build > b2.txt 2>&1; grep -q "check: 0 errors" b2.txt && pass "superseded_by is a link the tooling knows" || { grep -E "^ERROR|superseded" b2.txt | head -3; fail "superseded_by unknown"; }
python3 tools/mesh.py chronology > ch2.txt 2>&1
! grep -qE "P001-900 \([0-9]{4}, (absence|first)" ch2.txt && grep -q "Already settled as superseded" ch2.txt && pass "once settled, the claim leaves the list and is counted as superseded" || { cat ch2.txt; fail "superseded not settled"; }
grep -q "supersedes" $S2/P002-900-*.md && pass "the newer card gains the inverse link" || { grep -n "" $S2/P002-900-*.md | tail -5; fail "inverse link"; }
grep -q "Evidence published" concepts/swelling.md && pass "the hub says across what years its evidence was published" || { grep -A2 "Evidence:" concepts/swelling.md; fail "hub span"; }
# 46. campaigns: competing discovery agents, blind scores, pairwise ranking, registered proofs of concept, meetings, the report (1.28.0)
rm -rf "$T/cmp"; cp -r "$ROOT/demo-vault" "$T/cmp"; cd "$T/cmp"; python3 "$MESH" upgrade . > /dev/null; python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py campaign init "Heat and capacity" --scope topic:nonsense > out.txt 2>&1 && fail "campaign init took an unknown topic" || pass "campaign init refuses an unknown topic"
python3 tools/mesh.py campaign init "Heat and capacity" --scope topic:binding-capacity --rank composite --constraint "no field work" > out.txt
CD=$(ls -d campaigns/*-heat-and-capacity); [ -f $CD/agents/sceptic/BRIEF.md ] && [ -f $CD/referee-brief.md ] && [ -f $CD/verifier-brief.md ] && grep -q "^- constraint:: no field work$" $CD/CAMPAIGN.md && grep -q "proposals/SCE-NN-<slug>.md" $CD/agents/sceptic/BRIEF.md && pass "campaign init writes the campaign, one brief per lens, and the referee and verifier briefs" || fail "campaign init"
cat > $CD/proposals/REC-01-solvent-uptake-sets-the-loss.md <<'CARD'
# Capacity loss on heating scales with solvent uptake, not temperature as such

**Hypothesis.** The loss of [[binding-capacity]] on heating is proportional to the solvent the film takes up.
**Mechanism.** Uptake swells the network and distorts the cavities.
**Rests on.** [[K001]], [[X001]], [[P001-005]].
**Novelty search.** PubMed and bioRxiv, 2026-11-26: three phrasings, nothing found.
**Proof of concept.** Correlate capacity loss with reported uptake across the brain's films.
**Decisive experiment.** Heat films in solvents of graded uptake at one temperature.
**Impact if true.** Settles X001 and grades K001.
**How it could be killed.** Equal loss in a solvent the film does not take up.
**Prior and outcomes.** Expected to hold; a null would surprise.
**Nearest obvious entry.** O-01; differs in kind.
**Credibility checks.** No shared upstream data.

## Codes
- id:: REC-01
- owner:: recombiner
- round:: 1
- status:: active
- route:: resolve-contradiction
- rests_on:: [[K001]], [[X001]], [[P001-005]]
- novelty:: open — PubMed, bioRxiv, 2026-11-26
- poc:: passed
- reach:: in
CARD
cat > $CD/proposals/MEC-01-cavity-damage-needs-heat-alone.md <<'CARD'
# Thermal cavity damage would show in acetonitrile too

**Hypothesis.** If heat alone damages cavities, capacity falls in acetonitrile as in water.
**Mechanism.** Chain mobility above a transition deforms cavities.
**Rests on.** [[P002-005]].
**Novelty search.** Not yet.
**Proof of concept.** None yet.
**Decisive experiment.** Heat in acetonitrile and measure capacity.
**Impact if true.** Separates the two accounts of K001.
**How it could be killed.** No loss in acetonitrile.
**Prior and outcomes.** Expected to hold; a null would surprise.
**Nearest obvious entry.** O-01; differs in kind.
**Credibility checks.** No shared upstream data.

## Codes
- id:: MEC-01
- owner:: mechanist
- round:: 1
- status:: active
- route:: decisive-test
- rests_on:: [[P002-005]]
- builds_on:: REC-01 — uses its uptake framing
- novelty:: unchecked
- poc:: none
- reach:: in
CARD
cat > $CD/proposals/SCE-01-equilibrium-assumption.md <<'CARD'
# The 60-minute equilibrium assumption hides a slow binding phase

**Hypothesis.** Binding is not at equilibrium at 60 minutes.
**Mechanism.** Slow diffusion into thick films.
**Rests on.** [[P001-009]].
**Novelty search.** Not yet.
**Proof of concept.** None.
**Decisive experiment.** Time course to 24 hours.
**Impact if true.** Every capacity value in the brain would be an underestimate.
**How it could be killed.** A flat time course after 60 minutes.
**Prior and outcomes.** Expected to hold; a null would surprise.
**Nearest obvious entry.** O-01; differs in kind.
**Credibility checks.** No shared upstream data.

## Codes
- id:: SCE-01
- owner:: sceptic
- round:: 1
- status:: active
- route:: overturn-assumption
- rests_on:: [[P001-009]]
- novelty:: unchecked
- poc:: none
- reach:: in
CARD
python3 tools/mesh.py campaign check > chk.txt; grep -q "REC-01: poc:: passed, but it was never registered" chk.txt && pass "check: a reported proof of concept must be registered" || { cat chk.txt; fail "poc unregistered"; }
mkdir -p $CD/poc/REC-01; printf '**Prediction.** loss rises with uptake, r > 0.5.\n**Primary analysis.** Pearson r across films.\n**Threshold.** r > 0.5.\n' > $CD/poc/REC-01/PREREG.md
python3 tools/mesh.py campaign poc register REC-01 > out.txt 2>&1 && fail "a preregistration without data and controls was sealed" || grep -q "lacks \*\*Data.\*\*, \*\*Controls.\*\*" out.txt && pass "a preregistration needs prediction, analysis, threshold, data and controls" || { cat out.txt; fail "prereg sections"; }
printf '**Data.** the brain values.\n**Controls.** shuffled pairs.\n' >> $CD/poc/REC-01/PREREG.md
python3 tools/mesh.py campaign poc register REC-01 | grep -q "preregistration sealed" && pass "poc register seals the preregistration" || fail "poc register"
sleep 1; printf -- '- outcome:: passed\n\nr = 0.81 (n = 6), shuffled 95th percentile 0.42.\n' > $CD/poc/REC-01/result.md; printf 'From the cards P001-005 and P003-002.\n' > $CD/poc/REC-01/DATA.md
python3 tools/mesh.py campaign poc verify REC-01 | grep -q "registered before the result, preregistration unchanged, outcome stated" && pass "poc verify: registered before the result" || fail "poc verify"
python3 tools/mesh.py campaign check > chk.txt; grep -q "campaign check: 0 errors" chk.txt && pass "campaign check passes three well-formed proposals" || { cat chk.txt; fail "check clean"; }
sed -i.bak 's/^\*\*Threshold.\*\* r > 0.5./**Threshold.** r > 0.3./' $CD/poc/REC-01/PREREG.md; rm $CD/poc/REC-01/PREREG.md.bak
python3 tools/mesh.py campaign check | grep -q "REC-01: PREREG.md changed after registration" && pass "a preregistration edited after sealing is caught" || fail "prereg edit"
sed -i.bak 's/^\*\*Threshold.\*\* r > 0.3./**Threshold.** r > 0.5./' $CD/poc/REC-01/PREREG.md; rm $CD/poc/REC-01/PREREG.md.bak
python3 tools/mesh.py campaign score REC-01 --referee R1 --impact 6 --cogency 3 --realism 3 > out.txt 2>&1 && fail "a score of 6 was taken" || pass "scores run from 1 to 5"
python3 tools/mesh.py campaign score REC-01 --referee R1 --impact 4 --cogency 4 --realism 4 --note "solid" > /dev/null
python3 tools/mesh.py campaign score REC-01 --referee R2 --impact 5 --cogency 3 --realism 4 > /dev/null
python3 tools/mesh.py campaign score REC-01 --referee verifier --impact 4 --cogency 4 --realism 5 --novelty open --note "searched" > /dev/null
python3 tools/mesh.py campaign score MEC-01 --referee R1 --impact 3 --cogency 3 --realism 5 > /dev/null
python3 tools/mesh.py campaign score MEC-01 --referee R2 --impact 3 --cogency 4 --realism 5 --novelty partly --note "close to P002" > /dev/null
python3 tools/mesh.py campaign score SCE-01 --referee R1 --impact 2 --cogency 2 --realism 3 > /dev/null
python3 tools/mesh.py campaign score SCE-01 --referee R2 --impact 2 --cogency 3 --realism 2 --gate "no stated mechanism evidence" > /dev/null
python3 tools/mesh.py campaign compare REC-01 MEC-01 --winner REC-01 --referee R1 > /dev/null; python3 tools/mesh.py campaign compare REC-01 SCE-01 --winner REC-01 --referee R2 > /dev/null; python3 tools/mesh.py campaign compare MEC-01 SCE-01 --winner MEC-01 --referee R1 > /dev/null
python3 tools/mesh.py campaign status > st.txt
grep -q "| REC-01 .* | recombiner | active | 4 | 4 | 4 | – | open | passed | 1[0-9][0-9][0-9] | 3.6 | ok |" st.txt && pass "composite: medians, geometric mean, × 0.9 until the proof of concept is replicated" || { cat st.txt; fail "composite"; }
grep -q "| MEC-01 .* | 3 | 3.5 | 5 | – | partly | none | .* | 2.25 | ok |" st.txt && pass "without a verifier the most cautious novelty verdict counts" || { cat st.txt; fail "novelty"; }
grep -q "| SCE-01 .* | 0 | no stated mechanism evidence |" st.txt && pass "a failed gate makes the composite 0" || { cat st.txt; fail "gate"; }
grep -q "recombiner: 3.6 · 0.56 · 0 · 4.16" st.txt && pass "credit: own composites plus a quarter of those that build on yours" || { cat st.txt; fail "credit"; }
python3 tools/mesh.py campaign poc replicate REC-01 --ok --referee verifier --note "r = 0.80" > /dev/null; python3 tools/mesh.py campaign status | grep -q "| REC-01 .* | passed (replicated ok) | .* | 4 | ok |" && pass "a replicated proof of concept loses the 0.9" || fail "replicated"
cat > $CD/downloads/REC-DL01-uptake-isotherms.md <<'CARD'
# Swelling isotherms of the same film in five solvents

**What it would settle.** Gives the uptake values REC-01 needs for its decisive test; bears on X001.

## Codes
- id:: REC-DL01
- what:: doi:10.0000/example
- kind:: paper
- access:: open
- licence:: CC BY
- effort:: 2
- solves:: [[X001]] — which solvent swells the film
- for:: REC-01
- by:: recombiner
CARD
python3 tools/mesh.py campaign check | grep -q "campaign check: 0 errors" && python3 tools/mesh.py campaign status | grep -q "REC-DL01 \[2.25\]" && pass "a download request is ranked by the value of the proposals it serves over its effort" || { python3 tools/mesh.py campaign status; fail "downloads"; }
python3 tools/mesh.py campaign meeting 1 > mt.txt; grep -q "Cut: SCE-01. (proposed" mt.txt && [ -f $CD/meetings/round-1.md ] && pass "meeting 1 proposes cutting the bottom half" || { cat mt.txt; fail "meeting"; }
python3 tools/mesh.py campaign meeting 1 --cut > /dev/null; grep -q "^- status:: cut$" $CD/proposals/SCE-01-*.md && grep -q "^- history:: .* round 1 cut — bottom half at meeting 1" $CD/proposals/SCE-01-*.md && grep -q "^## Assignments for round 2" $CD/meetings/round-1.md && pass "meeting --cut applies the cut and keeps the chair's sections" || fail "meeting cut"
python3 tools/mesh.py campaign set MEC-01 killed --why "acetonitrile result already in P002" > /dev/null 2>&1 && fail "a kill without --by was taken" || pass "a kill must name the agent whose evidence killed it"
python3 tools/mesh.py campaign set MEC-01 killed --why "acetonitrile result already in P002" --by sceptic > /dev/null && grep -q "^- killed_by:: sceptic" $CD/proposals/MEC-01-*.md && python3 tools/mesh.py campaign status | grep -q "sceptic: 0 · 0 · 1 · 1" && pass "a kill earns the killer a point" || fail "kill credit"
python3 tools/mesh.py campaign close > out.txt; grep -q "^### 1. Capacity loss on heating scales with solvent uptake" $CD/REPORT.md && grep -q "REC-DL01" $CD/REPORT.md && grep -q "^- status:: closed$" $CD/CAMPAIGN.md && pass "close writes the slate with downloads and closes the campaign" || { cat $CD/REPORT.md; fail "close"; }
python3 tools/mesh.py build > build.txt; grep -q "check: 0 errors" build.txt && pass "a vault with a campaign folder builds clean" || { cat build.txt; fail "build with campaign"; }
# 1.29.0: the obvious list, follow-on campaigns, originality, ranking by impact, what would unlock most
python3 tools/mesh.py obvious sources:P001,P002 > ob.txt; grep -q "^# What is already obvious: papers P001, P002" ob.txt && grep -q "^## The standard moves" ob.txt && grep -q "Make the predicted molecules or mixtures and test them, for papers P001, P002" ob.txt && pass "obvious lists the standard moves for named papers" || { cat ob.txt; fail "obvious"; }
grep -q "^## Named by the papers themselves" ob.txt && grep -q "^## Open gaps, contradictions and tensions" ob.txt && pass "obvious reads the papers' own questions and limitations and the open gaps they touch" || { cat ob.txt; fail "obvious sections"; }
python3 tools/mesh.py obvious sources:P999 > out.txt 2>&1 && fail "obvious took a source that is not in the brain" || pass "obvious refuses a source not in the brain"
python3 tools/mesh.py campaign init "Follow on" --sources P001,P002 > out.txt; FD=$(ls -d campaigns/*-follow-on)
grep -q "^- scope:: sources:P001,P002$" $FD/CAMPAIGN.md && grep -q "^- agents:: sceptic, instrumentalist, transferer$" $FD/CAMPAIGN.md && grep -q "^- rank:: impact$" $FD/CAMPAIGN.md && grep -q "^- format:: 2$" $FD/CAMPAIGN.md && [ -f $FD/OBVIOUS.md ] && [ -f $FD/decisions.md ] && pass "a follow-on campaign: named papers, distant lenses, ranked by impact, with OBVIOUS.md and decisions.md" || { cat $FD/CAMPAIGN.md; fail "follow-on init"; }
grep -q "This is a follow-on campaign" $FD/agents/instrumentalist/BRIEF.md && grep -q "OBVIOUS.md" $FD/agents/instrumentalist/BRIEF.md && grep -q -- "--campaign $(basename $FD)" $FD/agents/instrumentalist/BRIEF.md && grep -q "originality n" $FD/referee-brief.md && grep -q "load-bearing citation" $FD/verifier-brief.md && pass "briefs carry the follow-on rule, the obvious list, --campaign, originality and the citation check" || fail "follow-on briefs"
python3 tools/mesh.py campaign init "Second" --scope topic:binding-capacity > /dev/null; python3 tools/mesh.py campaign status > out.txt 2>&1 && fail "status chose between two running campaigns" || grep -q "more than one campaign is running" out.txt && pass "with two campaigns running, --campaign is required" || { cat out.txt; fail "two running"; }
C2="--campaign $(basename $FD)"
cat > $FD/proposals/SCE-01-uptake-premise.md <<'CARD'
# The heating loss needs a swelling solvent

**Hypothesis.** No loss in a solvent the film does not take up.
**Mechanism.** Uptake swells the network.
**Rests on.** [[K001]], [[P001-005]].
**Novelty search.** PubMed, 2026-11-26, nothing.
**Proof of concept.** None yet.
**Decisive experiment.** Heat in a non-swelling solvent.
**Impact if true.** Settles X001.
**How it could be killed.** Loss without uptake.
**Prior and outcomes.** Expected to hold; a loss without uptake would surprise.
**Nearest obvious entry.** O-03; differs in kind: a premise, not a repeat.
**Credibility checks.** Shared upstream data: none.

## Codes
- id:: SCE-01
- owner:: sceptic
- round:: 1
- status:: active
- rests_on:: [[K001]], [[P001-005]]
- novelty:: open — PubMed 2026-11-26
- poc:: none
- reach:: partner
- needs:: [[quartz-crystal-microbalance]] — the uptake measurement
- first_result:: two weeks
- paper_months:: 6
CARD
python3 tools/mesh.py campaign check $C2 > chk.txt; grep -q "SCE-01: a follow-on proposal names in \*\*Follows on from.\*\* and - follows_on:: the result of P001, P002 it builds on" chk.txt && pass "a follow-on proposal must name the result it follows on from" || { cat chk.txt; fail "follows_on"; }
printf '**Follows on from.** The capacity loss in water.\n' >> $FD/proposals/SCE-01-uptake-premise.md; printf -- '- follows_on:: [[P001-004]] — the loss on heating\n' >> $FD/proposals/SCE-01-uptake-premise.md
sed 's/^- id:: SCE-01$/- id:: INS-01/; s/^- owner:: sceptic$/- owner:: instrumentalist/; s/^# The heating loss needs a swelling solvent$/# A thickness-normalised capacity is the right quantity/; /^- needs::/d; s/^- reach:: partner$/- reach:: in/' $FD/proposals/SCE-01-uptake-premise.md > $FD/proposals/INS-01-normalised-capacity.md
python3 tools/mesh.py campaign check $C2 | grep -q "campaign check: 0 errors" && pass "format-2 proposals with prior, nearest obvious entry, credibility checks and follows_on pass check" || { python3 tools/mesh.py campaign check $C2; fail "format 2 check"; }
python3 tools/mesh.py campaign score SCE-01 $C2 --referee R1 --impact 5 --cogency 4 --realism 2 --originality 4 > /dev/null; python3 tools/mesh.py campaign score INS-01 $C2 --referee R1 --impact 3 --cogency 4 --realism 5 --originality 1 > /dev/null
python3 tools/mesh.py campaign status $C2 > st.txt
grep -q "| SCE-01 .* | 5 | 4 | 2 | 4 | open |" st.txt && grep -q "| INS-01 .* | a baseline entry in disguise (originality 1) |" st.txt && pass "originality is scored, and below 2 it strikes a proposal" || { cat st.txt; fail "originality gate"; }
[ "$(grep -n '| SCE-01 ' st.txt | cut -d: -f1)" -lt "$(grep -n '| INS-01 ' st.txt | cut -d: -f1)" ] && pass "ranked by impact: low realism does not sink a high-impact idea" || { cat st.txt; fail "impact ranking"; }
grep -q "quartz-crystal-microbalance (.*): would unlock 1 proposal with impact 5 in all: SCE-01" st.txt && pass "what would unlock most: a needed capability the profile lacks, with the impact it holds back" || { cat st.txt; fail "unlocks"; }
python3 tools/mesh.py campaign close $C2 > /dev/null; grep -q "^## What would unlock most" $FD/REPORT.md && grep -q "^## Recommendation" $FD/REPORT.md && grep -q "^- \*\*Prior and outcomes.\*\*" $FD/REPORT.md && grep -q "^- \*\*Follows on from.\*\*" $FD/REPORT.md && ! grep -q "INS-01 .*###" $FD/REPORT.md && pass "the report: the slate with prior and follow-on lines, what would unlock most, and a recommendation to write" || { cat $FD/REPORT.md; fail "report 1.29"; }
# 1.30.0: computational studies — the ontology sweep, sealed analysis plans, sealed runs, cards anchored to the output
rm -rf "$T/xp"; cp -r "$ROOT/demo-vault" "$T/xp"; cd "$T/xp"; python3 "$MESH" upgrade . > /dev/null; python3 tools/mesh.py build > /dev/null
cat > hypotheses/H002-swelling-sets-the-loss.md <<'CARD'
---
type: hypothesis
status: open
updated: 2026-11-26
---
# Solvent uptake, not temperature as such, sets the capacity lost on heating

## Rationale
Heating raises uptake, the film swells and the cavities distort, so [[binding-capacity]] falls.

## Rival explanations
1. Heat alone deforms the cavities.

## Predictions
- Under this hypothesis: no loss in a solvent the film does not take up.

## Codes
- id:: H002
- explains:: [[K001]] — the loss on heating
- concepts:: [[binding-capacity]], [[temperature]], [[solvent]], [[swelling]]
CARD
python3 tools/mesh.py experiment sweep H002 > sw.txt
grep -q "^### Established facts the design must agree with" sw.txt && grep -q "^### Limitations and assumptions to control for" sw.txt && grep -q "^### The nearest already-obvious next steps" sw.txt && grep -q "18 of 18 dimensions\|of 18 dimensions have something" sw.txt && pass "experiment sweep brings every dimension of the ontology to a design" || { head -20 sw.txt; fail "sweep"; }
grep -q "K001" sw.txt && grep -q "P001-009\|limitation\|assumption" sw.txt && pass "the sweep finds the findings to agree with and the assumptions to control for" || { cat sw.txt; fail "sweep content"; }
python3 tools/mesh.py experiment new H002 > out.txt; EID=$(grep -o "E0[0-9][0-9]" out.txt | head -1); E=$(ls experiments/$EID-*.md)
grep -q "of 18 dimensions" out.txt && grep -q "^## What the brain brings" $E && grep -q "^- swept:: " $E && grep -q "^## Pipeline null" $E && grep -q "^## Leakage and circularity controls" $E && grep -q "^- tests:: \[\[H002\]\]" $E && pass "experiment new scaffolds a computational card with the sweep written into it" || { cat out.txt; fail "experiment new"; }
python3 tools/mesh.py experiment register $EID > out.txt 2>&1 && fail "an experiment with no analysis plan was sealed" || grep -q "fill ## Analysis plan\|## Registered predictions\|## Decision rule" out.txt && pass "registration needs an analysis plan, predictions and a decision rule" || { cat out.txt; fail "register empty"; }
python3 - "$E" <<'PY'
import re, sys
p = sys.argv[1]; t = open(p).read()
def setsec(name, body):
    global t
    t = re.sub(r"(^## " + re.escape(name) + r"\s*\n)(.*?)(?=^## )", lambda m: m.group(1) + "\n" + body + "\n\n", t, count=1, flags=re.S | re.M)
setsec("Analysis plan", "**Primary statistic.** The correlation between thickening and capacity loss across films.\n**Secondary.** Nothing.\n**Threshold.** r above 0.5.")
setsec("Registered predictions", "- Under [[H002]]: r above 0.5.\n- Under the rival: r near zero.")
setsec("Decision rule", "Supports above 0.5, refutes below 0.1, otherwise inconclusive.")
open(p, "w").write(t)
PY
python3 tools/mesh.py experiment register $EID | grep -q "sealed" && grep -q "^status: registered" $E && grep -q "^$EID [0-9a-f]\{64\} " ledger/registrations.txt && pass "experiment register seals the analysis plan, predictions and decision rule" || fail "register"
python3 tools/mesh.py build > /dev/null; (python3 tools/mesh.py check || true) > chk.txt 2>&1; grep -q "$EID: its analysis plan" chk.txt && fail "build's link expansion broke the seal" || pass "the seal survives build expanding links inside the frozen sections"
sed -i.bak 's/^Supports above 0.5, refutes below 0.1, otherwise inconclusive.$/Supports above 0.3, refutes below 0.1, otherwise inconclusive./' $E; rm -f experiments/*.bak
(python3 tools/mesh.py check || true) | grep -q "$EID: its analysis plan, registered predictions or decision rule have changed since it was sealed" && pass "a decision rule moved after sealing is an error" || fail "seal not enforced"
sed -i.bak 's/^Supports above 0.3, refutes below 0.1, otherwise inconclusive.$/Supports above 0.5, refutes below 0.1, otherwise inconclusive./' $E; rm -f experiments/*.bak
mkdir -p "$T/run1"; cd "$T/run1"
cat > run.py <<'PY'
print("films measured: 6")
print("correlation between thickening and capacity loss: r = 0.81")
print("shuffled control, 95th percentile: 0.42")
print("mean binding capacity at 45 C: 1.4 mg/g")
PY
python3 run.py > output.txt
printf -- '- outcome:: supported\n\nr = 0.81 across six films.\n\n## Amendments\n\nNone.\n' > result.md
printf 'From the cards P001-005 and P003-002; no external data.\n' > DATA.md
printf 'python 3.13\n' > environment.txt
cd "$T/xp"
python3 tools/mesh.py experiment run E099 --from "$T/run1" > out.txt 2>&1 && fail "a run of a card that does not exist was recorded" || pass "experiment run needs a real experiment card"
python3 tools/mesh.py experiment run $EID --from "$T/run1" > out.txt; P=$(grep -o "^P0[0-9][0-9]" out.txt | head -1)
[ -n "$P" ] && [ -f sources/$P-*/${P}_text.md ] && [ -f sources/$P-*/${P}_MANIFEST.tsv ] && grep -q "correlation between thickening and capacity loss: r = 0.81 \^b" sources/$P-*/${P}_text.md && pass "experiment run seals the run and anchors its output line by line" || { cat out.txt; fail "experiment run"; }
grep -q "^- run_of:: \[\[$EID\]\]" sources/$P-*/$P-*.md && grep -q "^- kind:: own-result" sources/$P-*/$P-*.md && grep -q "^- environment:: " sources/$P-*/$P-*.md && grep -q "run.py	" sources/$P-*/${P}_MANIFEST.tsv && [ -f sources/$P-*/${P}_SI-run.py ] && pass "the run card records what ran, in what environment, with every file checksummed and the code stored" || { ls sources/$P-*/; fail "run card"; }
grep -q "^- results:: \[\[$P\]\]" $E && grep -q "^status: running" $E && pass "the experiment card points at its run" || fail "results link"
D=$(dirname sources/$P-*/${P}_text.md)
B=$(grep -o "capacity loss: r = 0.81 \^b[0-9]*" "$D/${P}_text.md" | grep -o "\^b[0-9]*" | tr -d "^")
B2=$(grep -o "mean binding capacity at 45 C: 1.4 mg/g \^b[0-9]*" "$D/${P}_text.md" | grep -o "\^b[0-9]*" | tr -d "^")
cat > "$D/$P-001-thickening-tracks-capacity-loss.md" <<CARD
---
type: observation
status: derived
updated: 2026-11-26
---
# Across six films, thickening and capacity loss correlate at r = 0.81

From the run of [[$EID]], the loss of [[binding-capacity]] tracked the rise in [[film-thickness]].

**Source:** the run output, line $B.

## Codes
- id:: $P-001
- stat:: r = 0.81 (six films)
- concepts:: [[binding-capacity]], [[film-thickness]]
- missing:: method — a synthetic run for the tests
- anchor:: [[${P}_text#^$B]]
- loc:: "correlation between thickening and capacity loss: r = 0.81"
CARD
cat > "$D/$P-002-capacity-at-45-degrees.md" <<CARD
---
type: observation
status: measured
updated: 2026-11-26
---
# The run reports a mean binding capacity of 1.4 mg/g at 45 °C

From the run of [[$EID]], [[binding-capacity]] at 45 °C averaged 1.4 mg/g across the six films.

**Source:** the run output, line $B2.

## Codes
- id:: $P-002
- value:: [[binding-capacity]] = 1.4 mg/g
- concepts:: [[binding-capacity]], [[temperature]]
- missing:: method — a synthetic run for the tests
- anchor:: [[${P}_text#^$B2]]
- loc:: "mean binding capacity at 45 C: 1.4 mg/g"
CARD
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && pass "a card anchored to a line of the sealed run builds clean" || { grep "^ERROR" b.txt | head -3; fail "run-anchored card"; }
sed -i.bak 's/= 1.4 mg\/g/= 1.9 mg\/g/' "$D/$P-002-"*.md; rm -f "$D"/*.bak
(python3 tools/mesh.py check || true) > chk.txt; grep -q "$P-002: value 1.9 not found in the anchored source" chk.txt && pass "a number that is not in the sealed output is caught, as for a paper" || { grep "$P" chk.txt | head -3; fail "number check"; }
sed -i.bak 's/= 1.9 mg\/g/= 1.4 mg\/g/' "$D/$P-002-"*.md; rm -f "$D"/*.bak
rm -f ledger/registrations.txt; (python3 tools/mesh.py check || true) > chk.txt
grep -q "$P: a run of $EID, which was never sealed" chk.txt && grep -q "$EID: \(registered\|running\), but never sealed" chk.txt && pass "a run whose experiment was never sealed is flagged, and so is the card" || { grep "$P\|$EID" chk.txt | head -4; fail "unsealed run"; }
python3 tools/mesh.py experiment run $EID --from "$T/run1" --as P099 > out.txt 2>&1 && fail "a run of an unsealed experiment was recorded" || grep -q "never sealed" out.txt && pass "experiment run refuses an unsealed experiment" || { cat out.txt; fail "run refuses"; }
python3 tools/mesh.py experiment register $EID > /dev/null
printf '%s %s 2099-01-01 00:00:00\n' "$EID" "$(grep "^$EID " ledger/registrations.txt | cut -d' ' -f2)" > ledger/registrations.txt
(python3 tools/mesh.py check || true) | grep -q "$P: the run is dated .*, before $EID was sealed on 2099-01-01" && pass "a run dated before its registration is an error" || fail "run before seal"
python3 tools/mesh.py experiment register $EID --force > /dev/null; python3 tools/mesh.py build > /dev/null


# 1.30.0: hypothesis deepen — the whole brain brought to bear on a claim, and every card weighed
H=hypotheses/H002-swelling-sets-the-loss.md
python3 tools/mesh.py hypothesis deepen H002 > dp.txt
grep -q "pertinent cards in" dp.txt && grep -q "How far the claim reaches" dp.txt && grep -q "### Evidence that bears on the claim directly" dp.txt && pass "hypothesis deepen files every pertinent card by how it can bear on the claim" || { head -20 dp.txt; fail "deepen"; }
grep -q "bears: ?" dp.txt && pass "every card it finds arrives unjudged, to be read and weighed" || { head -20 dp.txt; fail "deepen unjudged"; }
python3 tools/mesh.py hypothesis deepen H002 --write > /dev/null
grep -q "^## Connections" $H && grep -q "^- deepened:: " $H && grep -q "^## Codes" $H && pass "deepen --write puts the connections in the card and records that it was deepened" || { cat $H; fail "deepen write"; }
awk '/^## Connections/{c=1} /^## Codes/{c=0} c' $H | grep "bears: ?" > /dev/null && pass "the written connections carry the unjudged mark until a reader replaces it" || fail "deepen write unjudged"
python3 tools/mesh.py build > /dev/null; (python3 tools/mesh.py check || true) > chk.txt
grep -q "H002: .* not yet judged" chk.txt && pass "check asks for the unjudged cards of a hypothesis under a registered experiment" || { grep H002 chk.txt | head -3; fail "deepen check"; }
python3 - "$H" <<'PY2'
import re, sys
p = sys.argv[1]; t = open(p).read()
t = re.sub(r" · bears: \?$", " · bears: the mechanism of the swelling step", t, flags=re.M)
open(p, "w").write(t)
PY2
python3 tools/mesh.py hypothesis deepen H002 --write > /dev/null
awk '/^## Connections/{c=1} /^## Codes/{c=0} c' $H | grep "bears: the mechanism of the swelling step" > /dev/null && pass "a judgment already written survives the next deepen" || fail "judgments lost"  # not grep -q: it leaves at the first match, and under pipefail awk's broken pipe then failed the test now and then
(python3 tools/mesh.py check || true) > chk.txt; grep -q "H002: .* not yet judged" chk.txt && fail "check still asks for judgments that are written" || pass "check is satisfied once every card is weighed"
python3 tools/mesh.py hypothesis deepen --text "solvent uptake sets the capacity lost on heating" > dp.txt
grep -q "pertinent cards in" dp.txt && pass "deepen also works on a claim that has no card yet" || { head -5 dp.txt; fail "deepen --text"; }
python3 tools/mesh.py hypothesis deepen K001 > out.txt 2>&1 && fail "deepen accepted a card that is not a hypothesis" || pass "deepen needs a hypothesis card or a claim"
# 48. a citation by number waiting for cite is pending, not broken (issue #48)
cp -r "$ROOT/demo-vault" "$T/pc"; cd "$T/pc"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
E=$(ls $S1/P001-003-*.md); sed -i 's/^- id:: P001-003$/- id:: P001-003\n- cites:: ref 12 — the capacity method/' $E
E2=$(ls $S1/P001-004-*.md); sed -i 's/^- id:: P001-004$/- id:: P001-004\n- cites:: ref 12 — the same method/' $E2
ok=0; python3 tools/mesh.py check P001 > k.txt 2>&1 || ok=$?
[ $ok = 0 ] && ! grep -q "'cites::' has no card link" k.txt && pass "check passes a source whose cards cite by number before cite has run" || { cat k.txt; fail "pending cites:: ref N is an error"; }
grep -q "P001: 2 'cites:: ref N' lines are not linked yet (P001-003, P001-004); run \`mesh.py cite P001\` at the merge" k.txt && pass "the pending citations are named, with the remedy" || { cat k.txt; fail "pending citations not named"; }
E3=$(ls $S1/P001-005-*.md); sed -i 's/^- id:: P001-005$/- id:: P001-005\n- cites:: Smith said so/' $E3
python3 tools/mesh.py check P001 > k.txt 2>&1 && fail "a malformed cites:: line passed check" || { grep -q "ERROR P001-005: 'cites::' has no card link" k.txt && pass "a cites:: line that is neither a link, ref N nor none is still an error" || { cat k.txt; fail "malformed cites"; }; }
sed -i '/^- cites:: Smith said so$/d' $E3
cat > $S1/P001_refs.md <<'REFS'
# P001 reference list

## 12
- raw:: K. Lee, J. Park, J. Appl. Polym. Sci. 98, 101–109 (2015).
- authors:: Lee, K.; Park, J.
- year:: 2015
- title:: Hydrogel swelling scales with temperature
- journal:: J. Appl. Polym. Sci.
- volume:: 98
- pages:: 101--109
- kind:: article
- cited_at:: b0004
REFS
python3 tools/mesh.py cite P001 > c.txt 2>&1; python3 tools/mesh.py build > b.txt 2>&1
grep -q "check: 0 errors" b.txt && ! grep -q "cites:: ref N" b.txt && grep -q "^- cites:: \[\[R0" $E && pass "after cite, neither warning nor error" || { cat c.txt; grep -E "ERROR|cites:: ref" b.txt; fail "after cite"; }
# 50. a range is not its lower bound, and a judged non-duplicate is recorded rather than recoded (issue #50)
cp -r "$ROOT/demo-vault" "$T/rg"; cd "$T/rg"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
mk() { printf -- "---\ntype: observation\nstatus: measured\nupdated: 2026-11-26\n---\n# Capacity reading %s\n\nAt 60 °C in [[water]] the [[binding-capacity|binding capacity]] was %s.\n\n## Codes\n- id:: P001-0%s\n- value:: [[binding-capacity]] = %s\n- when:: [[temperature]] = 60 degC\n- when:: [[solvent]] = [[water]]\n- anchor:: [[P001_text#^b0004]]\n- loc:: \"At 25 °C the binding capacity was 4.2\"\n" "$1" "$2" "$1" "$2" > $S1/P001-0$1-capacity-reading-$1.md; }
mk 20 "1 neuron for cadaverine"; mk 21 "1 to 11 for alcohols, 1 to 7 for esters, 2–33 for aldehydes"
python3 tools/mesh.py build > b.txt 2>&1; ! grep -q "P001-021: duplicates P001-020" b.txt && pass "a range and a single value that share its lower bound are not duplicates" || { grep -E "^ERROR" b.txt | head; fail "range read as its lower bound"; }
mk 22 "between 1 and 11 for alcohols, 1–7 for esters, 2 to 33 for aldehydes"
python3 tools/mesh.py build > b.txt 2>&1; grep -q "P001-022: duplicates P001-021" b.txt && pass "two lines stating the same ranges, written differently, are" || { grep -E "^ERROR" b.txt | head; fail "same ranges"; }
rm $S1/P001-022-*.md; mk 22 "1 to 33 neurons"
python3 tools/mesh.py build > b.txt 2>&1; ! grep -q "P001-022: duplicates P001-021" b.txt && ! grep -q "P001-022: duplicates P001-020" b.txt && pass "ranges with other endpoints are not" || { grep -E "^ERROR" b.txt | head; fail "different ranges"; }
rm $S1/P001-02[012]-*.md
mk 23 "0.58 ± 0.15 (n = 23) after ten to thirty days"; mk 24 "0.58 ± 0.21 (n = 18) across five sessions"
python3 tools/mesh.py build > b.txt 2>&1; grep -q "P001-024: duplicates P001-023" b.txt && grep -q "contradictions dismiss values:P001-023~P001-024" b.txt && pass "two cards sharing a headline number still collide, and the error says how to record that they differ" || { grep -E "^ERROR" b.txt | head; fail "same headline number"; }
python3 tools/mesh.py contradictions dismiss values:P001-024~P001-023 "different samples and comparisons; only the headline number is shared" > d.txt 2>&1 && grep -q "values:P001-023~P001-024 — " ledger/contradictions.md && pass "contradictions dismiss records a judged non-duplicate of one source" || { cat d.txt; fail "dismiss same source"; }
python3 tools/mesh.py build > b.txt 2>&1; ! grep -q "P001-024: duplicates P001-023" b.txt && grep -q "check: 0 errors" b.txt && pass "check honours the judgement, and the value lines stay as written" || { grep -E "^ERROR" b.txt | head; fail "dismissed duplicate"; }
# 53. folding a proposal into a concept leaves each concept once on a line, and check flags a repeated or empty item (issue #53)
cp -r "$ROOT/demo-vault" "$T/dd"; cd "$T/dd"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
python3 tools/mesh.py propose cavity-distortion "The distortion of the imprinted cavities as the network swells." --from P001 > /dev/null
E=$(ls $S1/P001-010-*.md); sed -i 's/^- concepts:: \[\[swelling\]\], \[\[temperature\]\]$/- concepts:: [[swelling]], [[cavity-distortion]], [[temperature]]/' $E
E2=$(ls $S1/P001-007-*.md); sed -i 's/^- id:: P001-007$/- id:: P001-007\n- concepts:: [[cavity-distortion]], , [[swelling]]/' $E2
grep -q "^- concepts:: \[\[swelling\]\], \[\[cavity-distortion\]\], \[\[temperature\]\]$" $E || fail "setup: the card does not link the proposal"
python3 tools/mesh.py adopt cavity-distortion into swelling > a.txt 2>&1
grep -q "^- concepts:: \[\[swelling\]\], \[\[temperature\]\]$" $E && pass "adopt into rewrites a line that linked both names to carry the concept once" || { cat a.txt; grep concepts $E; fail "fold left a repeated concept"; }
! grep -E -q "^- concepts::.*(, ,|^- concepts:: ,|, *$)" $E2 && grep -q "^- concepts:: \[\[swelling\]\]$" $E2 && pass "and drops the empty items a fold leaves" || { grep concepts $E2; fail "fold left an empty item"; }
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && ! grep -q "repeats \[\[" b.txt && pass "the folded vault builds clean" || { grep -E "^ERROR|repeats" b.txt | head; fail "build after fold"; }
E3=$(ls $S1/P001-005-*.md); sed -i 's/^- id:: P001-005$/- id:: P001-005\n- based_on:: , [[P001-003-capacity-4-2-at-25c-water]]\n- concepts:: [[temperature]], [[swelling]], [[temperature|Temperature]]/' $E3
python3 tools/mesh.py check P001 > k.txt 2>&1 || true
grep -q "P001-005: 'concepts::' repeats \[\[temperature\]\]" k.txt && pass "check flags a concept repeated on one line" || { cat k.txt; fail "repeated item not flagged"; }
grep -q "P001-005: 'based_on::' has an empty item" k.txt && pass "check flags an empty item on any link line" || { cat k.txt; fail "empty item not flagged"; }
python3 tools/mesh.py tidy P001 > t.txt 2>&1; grep -q "^- concepts:: \[\[temperature\]\], \[\[swelling\]\]$" $E3 && grep -q "^- based_on:: \[\[P001-003-capacity-4-2-at-25c-water\]\]$" $E3 && grep -q "^- anchor:: \[\[P001_text#^b0004\]\], \[\[P001_text#^b0002\]\]$" $(ls $S1/P001-003-*.md) && pass "tidy keeps each link once and drops empty items, and leaves two anchors in one file alone" || { cat t.txt; grep -E "concepts|based_on" $E3; fail "tidy"; }
python3 tools/mesh.py check P001 > k.txt 2>&1 || true; ! grep -E -q "repeats \[\[|has an empty item" k.txt && pass "after tidy, check flags nothing" || { grep -E "repeats|empty item" k.txt; fail "after tidy"; }
# 52. the Methods after a reference list are text the scan reads; names against punctuation match; scan says what it matches (issue #52)
cp -r "$ROOT/demo-vault" "$T/sm"; cd "$T/sm"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
cat > concepts/membrane-phospholipid.md <<'CON'
---
type: concept
aliases: ["Membrane phospholipid", "POPC"]
updated: 2026-11-26
---
# Membrane phospholipid

**Definition.** A phospholipid of the bilayer in which a receptor sits.

## Where it appears
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- id:: membrane-phospholipid
- kind:: entity
CON
rm -f $S1/P001_refs.md
printf '\nReferences ^b0300\n\n1. Lee, K. & Park, J. Hydrogel swelling scales with temperature. J. Appl. Polym. Sci. 98, 101-109 (2015). 2. Novak, P. Imprinted films in water. Eur. Polym. J. 41, 230-238 (2005). ^b0301\n\nArticle Methods ^b0302\n\nFilms were cast on a 75%% palmitoyl-oleoyl-phosphatidylcholine (POPC)–25%% cholesterol layer, and then POPC–CHSD and POPC, in turn, were allowed to move freely. ^b0303\n\n3. Chen, D. Binding retained in acetonitrile. Polymer Sensing Letters 4, 55-60 (2023). ^b0304\n' >> $S1/P001_text.md
python3 tools/mesh.py scan P001 > s.txt 2>&1
grep -A3 "^\[\[membrane-phospholipid\]\]" s.txt | grep -q "b0303" && pass "a methods paragraph after the reference list, under a running head ('Article Methods'), is scanned" || { cat s.txt; fail "methods after the reference list skipped"; }
python3 - <<'PY'
import importlib.util
spec = importlib.util.spec_from_file_location("mesh", "tools/mesh.py"); mesh = importlib.util.module_from_spec(spec); spec.loader.exec_module(mesh)
m = mesh.Mesh(".")
rx, _k = mesh.concept_rx(m.cards["membrane-phospholipid"])
t = "Films were cast on a 75% palmitoyl-oleoyl-phosphatidylcholine (POPC)–25% cholesterol layer, and then POPC–CHSD and POPC, in turn, POPC/POPE, were allowed to move."
assert len(rx.findall(t)) == 4, rx.findall(t)
assert not rx.search("the POPCX lipid and xPOPC"), "a longer word matched"
print("punctuation ok")
PY
[ $? = 0 ] && pass "a name against a bracket, a dash, a slash or a comma is matched, and not inside a longer word" || fail "punctuation"
grep -q "names and aliases only" s.txt && grep -q "names and aliases only" $S1/P001_scan.md && pass "scan says it matches names and aliases only, in its output and its file" || { tail -5 s.txt; fail "scan does not say what it matches"; }
python3 tools/mesh.py refs P001 --force > r.txt 2>&1; grep -q "P001: 3 references (numbered list)" r.txt && grep -A3 "^## 3$" $S1/P001_refs.md | grep -q "Binding retained in acetonitrile" && pass "refs still reads a numbered list that the Methods interrupt, from where its numbering resumes" || { cat r.txt; grep "^## " $S1/P001_refs.md; fail "refs across the Methods"; }
python3 tools/mesh.py propose odotope "The part of an odorant a receptor recognises." --from P001 --alias "osmophore" > /dev/null
python3 tools/mesh.py propose osmophore-group "A molecular group carrying an odour." --from P002 --alias "osmophore" > /dev/null 2>&1 || true
python3 tools/mesh.py adopt odotope --top "a test vault with no hierarchy" > a1.txt 2>&1; python3 tools/mesh.py adopt osmophore-group --top "a test vault with no hierarchy" > a2.txt 2>&1 && fail "a concept was adopted with an alias another concept holds" || true
grep -q "osmophore.*already.*odotope" a2.txt && [ ! -f concepts/osmophore-group.md ] && pass "adopting a concept whose alias another concept already holds is refused, naming the concept that holds it (1.39.3; a warning before)" || { cat a1.txt a2.txt; fail "alias collision at adoption"; }
# 54. a concept whose everyday name is ambiguous can be given names the scan reads narrowly (issue #54)
cp -r "$ROOT/demo-vault" "$T/nn"; cd "$T/nn"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py propose or-family "Receptors sharing 40 per cent identity." --from P001 --alias "OR families" > p.txt 2>&1
grep -A4 "^=== or-family$" sources/P001*/P001_concepts.md | grep -q '^aliases: \["OR families"\]$' && grep -q "title" p.txt && pass "propose writes only the aliases given, not a title that is the slug in other case, and says so" || { cat p.txt; grep -A4 "^=== or-family" sources/P001*/P001_concepts.md; fail "propose added the slug title as an alias"; }
python3 tools/mesh.py propose principal-odor-map "A map of odour percepts." --from P001 --title "Principal odor map" > /dev/null
grep -A4 "^=== principal-odor-map$" sources/P001*/P001_concepts.md | grep -q '^aliases: \[\]$' && pass "nor one that differs only in case" || { grep -A4 "^=== principal-odor-map" sources/P001*/P001_concepts.md; fail "case-only title"; }
python3 tools/mesh.py propose odour-receptor-gene "A gene of the receptor family." --from P001 --title "Receptor gene of the family" > /dev/null
grep -A4 "^=== odour-receptor-gene$" sources/P001*/P001_concepts.md | grep -q '^aliases: \["Receptor gene of the family"\]$' && pass "a title in other words is kept as a name" || { grep -A4 "^=== odour-receptor-gene" sources/P001*/P001_concepts.md; fail "other title dropped"; }
mkc() { printf -- "---\ntype: concept\naliases: [%s]\nupdated: 2026-11-26\n---\n# %s\n\n**Definition.** %s\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: %s\n- kind:: concept\n%b" "$2" "$3" "A test concept for issue 54." "$1" "$4" > concepts/$1.md; }
mkc or-family-level '' 'OR family (40% level)' ''
mkc receptor-clade '"=OR families"' 'Receptor clade' ''
mkc or-clan '"OR clan"' 'OR clan' '- scan_names:: aliases\n'
mkc pom-map '"Principal odour map (POM)"' 'Pom map' ''
S1=$(ls -d sources/P001*)
printf '\nThe OR family is large, and the OR families OR1 to OR14 are smaller; an OR clan sits within one, and the POM and the principal odour map were used. ^b0400\n' >> $S1/P001_text.md
python3 - <<'PY'
import importlib.util
spec = importlib.util.spec_from_file_location("mesh", "tools/mesh.py"); mesh = importlib.util.module_from_spec(spec); spec.loader.exec_module(mesh)
m = mesh.Mesh(".")
t = "The OR family is large, and the OR families OR1 to OR14 are smaller; an OR clan sits within one."
def hits(cid):
    rx, _k = mesh.concept_rx(m.cards[cid]); return [x.group(0) for x in rx.finditer(t)] if rx else []
assert hits("or-family-level") == [], ("a bracketed qualifier is matched", hits("or-family-level"))
assert hits("receptor-clade") == ["OR families"], ("an exact alias", hits("receptor-clade"))
assert hits("or-clan") == ["OR clan"], ("scan_names:: aliases still reads the aliases", hits("or-clan"))
m.cards["or-clan"].fm["aliases"] = []
assert hits("or-clan") == [], ("scan_names:: aliases reads neither the id nor the title", hits("or-clan"))
rx, _k = mesh.concept_rx(m.cards["pom-map"]); got = [x.group(0) for x in rx.finditer("the POM and the principal odour map")]
assert got == ["POM", "principal odour map"], ("a bracketed acronym still gives both names", got)
assert m.resolve("receptor-clade") and m.alias.get("or families") == "receptor-clade", "an exact alias still names its concept"
print("names ok")
PY
[ $? = 0 ] && pass "a bracketed qualifier, an exact plural alias and id matching switched off none match 'the OR family'" || fail "narrow names"
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && pass "a vault with exact aliases and scan_names builds clean" || { grep -E "^ERROR" b.txt | head; fail "build with narrow names"; }
# 49. a Cell-style reference list, numbered or not: the year after the authors, the title to its full stop, the journal, volume and pages in their own fields (issue #49)
cp -r "$ROOT/demo-vault" "$T/ce"; cd "$T/ce"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
rm -f $S1/P001_refs.md
cat >> $S1/P001_text.md <<'TXT'

REFERENCES ^b0500

1. Pfister, P., Smith, B.C., Evans, B.J., Brann, J.H., Trimmer, C., Sheikh, M., Arroyave, R., Reddy, G., Jeong, H.-Y., Raps, D.A., et al. (2020). Odorant receptor inhibition is fundamental to odor encoding. Curr. Biol. 30, 2574–2587.e6. ^b0501

2. Buck, L., and Axel, R. (1991). A novel multigene family may encode odorant receptors: a molecular basis for odor recognition. Cell 65, 175–187. ^b0502

3. Zak, J.D., Reddy, G., Vergassola, M., and Murthy, V.N. (2019). Antagonistic odor interactions in olfactory sensory neurons are widespread in freely breathing mice. bioRxiv. https:// doi.org/10.1101/847525. ^b0503

4. Wickham, H. (2017). tidyverse: Easily Install and Load the ‘Tidyverse’, R package version 1.2.1 (Vienna, Austria: R Core Team). ^b0504

5. Peterlin, Z., Li, Y., Sun, G., Shah, R., Firestein, S., and Ryan, K. (2008). The importance of odorant conformation to the binding and activation of a representative olfactory receptor. ll OPEN ACCESS Current Biology 30, 2574–2587, July 6, 2020 2585 Article Chem. Biol. 15, 1317–1327. ^b0505

6. Shepherd, G.M. (1988). Neurobiology (New York: Oxford University Press). ll OPEN ACCESS 2587 Current Biology 30, 2574–2587, July 6, 2020 Article STAR+METHODS KEY RESOURCES TABLE REAGENT or RESOURCE SOURCE IDENTIFIER Forskolin Sigma Cat# F3917 ^b0506
TXT
python3 tools/mesh.py refs P001 > r.txt 2>&1; grep -q "P001: 6 references" r.txt || { cat r.txt; fail "Cell-style list not read"; }
f() { grep -A14 "^## $1$" $S1/P001_refs.md | sed '/^$/q' | grep -q "^- $2:: $3$"; }
f 1 title "Odorant receptor inhibition is fundamental to odor encoding" && f 1 journal "Curr. Biol." && f 1 volume 30 && f 1 year 2020 && f 1 kind article && pass "a ten-author entry: the title ends where the title ends, with journal, volume and year in their own fields" || { grep -A12 "^## 1$" $S1/P001_refs.md; fail "Cell entry 1"; }
grep -A14 "^## 1$" $S1/P001_refs.md | grep -q "^- pages:: 2574.*e6$" && grep -A14 "^## 1$" $S1/P001_refs.md | grep -q "^- authors:: Pfister, P\.; .*Raps, D\.A\.; others$" && pass "the .eN page suffix stays with the pages, and et al. is kept as others" || { grep -A12 "^## 1$" $S1/P001_refs.md; fail "Cell pages or et al."; }
f 2 title "A novel multigene family may encode odorant receptors: a molecular basis for odor recognition" && f 2 journal "Cell" && f 2 volume 65 && f 2 authors "Buck, L.; Axel, R." && pass "a two-author entry, 'and' not taken into a name" || { grep -A12 "^## 2$" $S1/P001_refs.md; fail "Cell entry 2"; }
f 3 kind preprint && f 3 title "Antagonistic odor interactions in olfactory sensory neurons are widespread in freely breathing mice" && f 3 doi "10.1101/847525" && pass "a bioRxiv entry is a preprint, its title without the server's name" || { grep -A12 "^## 3$" $S1/P001_refs.md; fail "Cell preprint"; }
f 4 kind software && grep -A14 "^## 4$" $S1/P001_refs.md | grep -q "^- title:: tidyverse: Easily Install and Load" && pass "an R package with no journal is software" || { grep -A12 "^## 4$" $S1/P001_refs.md; fail "Cell software"; }
f 5 journal "Chem. Biol." && f 5 volume 15 && f 5 title "The importance of odorant conformation to the binding and activation of a representative olfactory receptor" && ! grep -A14 "^## 5$" $S1/P001_refs.md | grep -q "OPEN ACCESS\|July 6" && pass "a Cell Press page footer that falls mid-entry is stripped" || { grep -A12 "^## 5$" $S1/P001_refs.md; fail "Cell footer"; }
f 6 kind book && f 6 title "Neurobiology" && f 6 publisher "Oxford University Press" && ! grep -A14 "^## 6$" $S1/P001_refs.md | grep -q "KEY RESOURCES" && pass "a book gives its publisher, and the STAR Methods table after the last entry is not taken into it" || { grep -A12 "^## 6$" $S1/P001_refs.md; fail "Cell book"; }
python3 tools/mesh.py cite P001 > c.txt 2>&1; python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && grep -q "^@misc{" references/library.bib && pass "the cards are made and the vault builds clean; a preprint and software are @misc in BibTeX" || { grep -E "^ERROR" b.txt | head; fail "Cell cite"; }
# 47. a two-column page whose lines sit at the same heights is anchored column by column (issue #47)
if python3 -c "import pymupdf" 2>/dev/null || python3 -c "import fitz" 2>/dev/null; then
python3 "$MESH" init "$T/tc" "Columns" "two-column test" > /dev/null; cd "$T/tc"
python3 - <<'PY'
try: import pymupdf as fitz
except ImportError: import fitz
L = ("The left column opens the methods here. Neurons were taken from the septum of adult mice and dissociated in a buffer "
     "without calcium. Each cell was loaded with a dye and imaged under a microscope at room temperature. Responses were read "
     "as the fall in emission under violet light, and a cell counted as responsive when the change exceeded half of that to "
     "potassium. The left column ends its paragraph here.").split()
R = ("Adrian, E.D. (1950). Sensory discrimination with some recent evidence from the olfactory organ. Br. Med. Bull. 6, 330-333. "
     "Amoore, J. (1970). Molecular Basis of Odor (New York: Charles C. Thomas). "
     "Buck, L., and Axel, R. (1991). A novel multigene family may encode odorant receptors. Cell 65, 175-187.").split()
def wrap(ws, width=40):
    out, cur = [], ""
    for w in ws:
        if cur and len(cur) + len(w) + 1 > width: out.append(cur); cur = w
        else: cur = (cur + " " + w).strip()
    return out + [cur]
doc = fitz.open(); pg = doc.new_page(width=612, height=792)
lw, rw = wrap(L), wrap(R)
for i in range(max(len(lw), len(rw))):  # drawn line by line across the page, as old journal PDFs are
    if i < len(lw): pg.insert_text((60, 100 + 11 * i), lw[i], fontsize=9)
    if i < len(rw): pg.insert_text((320, 100 + 11 * i), rw[i], fontsize=9)
pg.insert_text((60, 100 + 11 * max(len(lw), len(rw)) + 20), "Figure 1. A caption that runs the full width of the page across both columns, and must stay whole.", fontsize=9)
one = doc.new_page(width=612, height=792)  # a one-column page, read as before
one.insert_text((60, 100), "A single column of text on the second page.", fontsize=9)
doc.save("two.pdf")
d = fitz.open("two.pdf"); blocks = [b[4] for b in d[0].get_text("blocks") if b[6] == 0]
assert any("left column opens" in b and "Adrian" in b for b in blocks), "the fixture should interleave the columns in one block"
PY
python3 tools/mesh.py anchor P001 two.pdf > a.txt 2>&1 || { cat a.txt; fail "anchor two-column"; }
TX=sources/P001/P001_text.md
python3 - "$TX" <<'PY'
import sys, re
t = open(sys.argv[1], encoding="utf-8").read()
paras = [re.sub(r" \^b\d{4}$", "", l) for l in t.splitlines() if re.search(r"\^b\d{4}$", l)]
body = " ".join(paras)
left = "The left column opens the methods here. Neurons were taken from the septum of adult mice and dissociated in a buffer without calcium."
assert left in body, ("the left column's sentences are not whole", paras)
assert body.index("The left column ends its paragraph here.") < body.index("Adrian, E.D. (1950)"), ("the right column began before the left one ended", paras)
assert "Sensory discrimination with some recent evidence from the olfactory organ." in body, ("a reference was spliced", paras)
assert body.index("Adrian, E.D.") < body.index("Amoore, J.") < body.index("Buck, L., and Axel"), paras
cap = "Figure 1. A caption that runs the full width of the page across both columns, and must stay whole."
assert cap in paras, ("the full-width caption was split or merged", paras)
assert paras.index(cap) == len(paras) - 2 and paras[-1] == "A single column of text on the second page.", paras
print("columns ok")
PY
[ $? = 0 ] && pass "anchor reads a two-column page column by column: the left column whole and first, a full-width caption one block" || fail "two-column anchoring"
else echo "skip 47: PyMuPDF not installed"; fi
# 56. one reading queue that every skill feeds: queue add, the old table migrated, forward citations from OpenAlex (stored fixtures), and staleness said in health, sync and MAP (issue #56)
cp -r "$ROOT/demo-vault" "$T/rq"; cd "$T/rq"; cp "$MESH" tools/mesh.py; export BRAIN_MESH_NO_MARK=1; D=$(date +%F)
cat > ledger/reading-queue.md <<EOF
# Reading queue (papers found that are not yet in the brain)

Updated 2026-11-20: a note written by hand.

| ref | would fill | priority | access | status |
|---|---|---|---|---|
| [Haupt et al. 2019, *Swelling of imprinted films under heat cycles*, J. Test. Mater. 20, 10-19](https://doi.org/10.5555/haupt.2019) | G001: whether swelling recovers on cooling | high | open access | found 2025-01-01, outside check |
| [Garcia 2023, *Imprinted polymer films retain analyte X binding at elevated temperature in acetonitrile*](https://doi.org/10.0000/psl.2023.014) | the acetonitrile control | normal | open access | found 2026-11-01 |
| A talk somebody mentioned | the swelling question | normal | unknown | asked for |
| [Kraft 2000, *Odds and Trends: Recent Developments in the Chemistry of Odorants*, Angew. Chem. Int. Ed. 39, 2980-3010](https://doi.org/10.1002/1521-3773(20000901)39:17<2980::AID-ANIE2980>3.0.CO;2-%23) | a DOI with brackets and a hash | normal | paywalled | queued $D |
EOF
python3 tools/mesh.py build > b.txt 2>&1 || true
R1=$(ls references/R0001-*.md); R2=$(ls references/R0002-*.md)
grep -q "^- suggested_by:: 2025-01-01 high hand-written table — G001: whether swelling recovers on cooling (access: open access) \[found 2025-01-01, outside check\]$" $R1 && grep -q "^status: suggested$" $R1 && grep -q "^- doi:: 10.5555/haupt.2019$" $R1 && grep -q "^- journal:: J. Test. Mater.$" $R1 && pass "build turns a row of the hand-written table into a suggestion on a reference card, with its reason, date and priority" || { cat b.txt; cat $R1; fail "table row migrated"; }
grep -q "1 named a source already in the brain" b.txt && ! grep -q "retain analyte X binding" ledger/reading-queue.md && pass "a row naming a source already in the brain is dropped" || { cat b.txt; fail "held row dropped"; }
grep -q "^status: queued$" $R2 && grep -q "^- queued:: $D — hand-written table$" $R2 && grep -q "^- doi:: 10.1002/1521-3773(20000901)39:17<2980::aid-anie2980>3.0.co;2-#$" $R2 && grep -q "(https://doi.org/10.1002/1521-3773(20000901)39:17%3C2980::aid-anie2980%3E3.0.co;2-%23)" ledger/reading-queue.md && pass "a queued row stays queued from its date, and a DOI with brackets, angles and a hash survives in the card and the link" || { grep -E "status|queued|doi" $R2; fail "queued row"; }
grep -q "^| A talk somebody mentioned " ledger/reading-queue.md && grep -q "ledger/reading-queue.md: 1 row of the old hand-written table could not be read" b.txt && pass "a row it cannot read stays at the top, and check names it" || { cat b.txt; fail "unread row kept"; }
! grep -q "^Updated 2026-11-20" ledger/reading-queue.md && grep -q "^## Suggested by the skills (2)$" ledger/reading-queue.md && grep -q "^## Forward: recent works citing the brain's sources (0; last search never)$" ledger/reading-queue.md && grep -q "^## Backward: what the brain's sources cite$" ledger/reading-queue.md && pass "the rest of the file is generated: suggested by the skills, forward, backward" || { cat ledger/reading-queue.md; fail "queue generated"; }
cp ledger/reading-queue.md rq1.md; python3 tools/mesh.py build > /dev/null 2>&1 || true
cmp -s rq1.md ledger/reading-queue.md && [ "$(ls references/R*.md | wc -l)" = 2 ] && pass "building again migrates nothing twice and changes nothing" || { diff rq1.md ledger/reading-queue.md; ls references; fail "migration idempotent"; }
sed -i '/^| A talk somebody mentioned /d' ledger/reading-queue.md; python3 tools/mesh.py build > b.txt 2>&1 || true
! grep -q "^## Rows of the old hand-written table" ledger/reading-queue.md && grep -q "check: 0 errors, 0 warnings" b.txt && pass "with the last unread row gone, the whole file is generated and check is quiet" || { cat b.txt; fail "unread rows cleared"; }
python3 tools/mesh.py health > h.txt; grep -q "^Reading queue: 2 sources never searched forward (run \`mesh.py forward\`); 1 suggestion undecided for over 30 days (\`mesh.py queue\`); 2 cited works not yet indexed from their abstracts (\`mesh.py literature --unindexed\`)\. Last forward search: never\.$" h.txt && pass "health says how stale the queue is: sources never searched forward, suggestions left undecided, cited works not yet indexed" || { grep "Reading queue" h.txt; fail "health staleness"; }
cat > "$T/rq-fx.json" <<'EOF'
{
 "api.openalex.org/works/doi:10.5555/new.2025": {"id": "https://openalex.org/W900", "doi": "https://doi.org/10.5555/new.2025", "title": "Cooling restores binding capacity in swollen imprinted films", "publication_year": 2025, "type": "article", "authorships": [{"author": {"display_name": "Mei Lin Tanaka"}}, {"author": {"display_name": "Oskar Berg"}}], "primary_location": {"source": {"display_name": "Polymer Sensing Letters"}}, "biblio": {"volume": "6", "first_page": "1", "last_page": "9"}},
 "api.openalex.org/works/doi:10.5555/fwd.2025": {"id": "https://openalex.org/W501", "doi": "https://doi.org/10.5555/fwd.2025", "title": "Recovery of imprinted films after heating", "publication_year": 2025, "type": "article", "authorships": [{"author": {"display_name": "Ana Ruiz"}}]},
 "api.openalex.org/works/doi:10.0000/jtm.2021.001": {"id": "https://openalex.org/W1", "publication_year": 2021},
 "api.openalex.org/works/doi:10.0000/psl.2023.014": {"id": "https://openalex.org/W2", "publication_year": 2023},
 "filter=cites:W1,": {"meta": {"count": 4, "next_cursor": null}, "results": [
   {"id": "https://openalex.org/W501", "doi": "https://doi.org/10.5555/fwd.2025", "title": "Recovery of imprinted films after heating", "publication_year": 2025, "type": "article", "authorships": [{"author": {"display_name": "Ana Ruiz"}}], "referenced_works": ["https://openalex.org/W1"]},
   {"id": "https://openalex.org/W503", "doi": "https://doi.org/10.5555/fwd.2026", "title": "Swelling and binding capacity of imprinted films at high temperature", "publication_year": 2026, "type": "article", "authorships": [{"author": {"display_name": "Ines Ortega"}}], "primary_location": {"source": {"display_name": "Journal of Test Materials"}}, "referenced_works": ["https://openalex.org/W1", "https://openalex.org/W2", "https://openalex.org/W77"]},
   {"id": "https://openalex.org/W502", "doi": "https://doi.org/10.5555/fwd.2024", "title": "A survey of sensors", "publication_year": 2024, "type": "article", "authorships": [{"author": {"display_name": "Bo Chen"}}], "referenced_works": ["https://openalex.org/W1"]},
   {"id": "https://openalex.org/W2", "doi": "https://doi.org/10.0000/psl.2023.014", "title": "Imprinted polymer films retain analyte X binding at elevated temperature in acetonitrile", "publication_year": 2023, "type": "article", "authorships": [{"author": {"display_name": "Carla Garcia"}}], "referenced_works": ["https://openalex.org/W1"]}
 ]},
 "filter=cites:W2,": {"meta": {"count": 1, "next_cursor": null}, "results": [
   {"id": "https://openalex.org/W503", "doi": "https://doi.org/10.5555/fwd.2026", "title": "Swelling and binding capacity of imprinted films at high temperature", "publication_year": 2026, "type": "article", "authorships": [{"author": {"display_name": "Ines Ortega"}}], "referenced_works": ["https://openalex.org/W1", "https://openalex.org/W2"]}
 ]}
}
EOF
export BRAIN_MESH_FIXTURES="$T/rq-fx.json"
python3 tools/mesh.py queue add 10.5555/new.2025 --why "would show whether cooling restores capacity" --from gaps:G001 > q.txt; R3=$(ls references/R0003-*.md)
grep -q "R0003 Tanaka & Berg (2025) Cooling restores binding capacity.*: new reference card, suggested; 1 suggestion on record" q.txt && grep -q "^- authors:: Tanaka, M. L.; Berg, O.$" $R3 && grep -q "^- title:: Cooling restores binding capacity in swollen imprinted films$" $R3 && grep -q "^- pages:: 1--9$" $R3 && grep -q "^- suggested_by:: $D gaps:G001 — would show whether cooling restores capacity$" $R3 && pass "queue add makes a reference card from OpenAlex's record of a DOI, and records who suggested it and why" || { cat q.txt $R3; fail "queue add new"; }
python3 tools/mesh.py queue add https://doi.org/10.5555/NEW.2025 --why "the recovery question" --from outside --high > q.txt
grep -q "suggested; 2 suggestions on record" q.txt && [ "$(ls references/R0003-*.md references/R0004-*.md 2>/dev/null | wc -l)" = 1 ] && grep -q "^- suggested_by:: $D high outside — the recovery question$" $R3 && pass "a second suggestion of the same work, by its link, accumulates on the one card" || { cat q.txt; ls references; fail "queue add accumulates"; }
python3 tools/mesh.py queue add 10.5555/new.2025 --why "the recovery question" --from outside --high > q.txt; grep -q "already suggested by outside for that reason" q.txt && [ "$(grep -c '^- suggested_by::' $R3)" = 2 ] && pass "the same suggestion twice in a day is kept once" || { cat q.txt; fail "queue add twice"; }
python3 tools/mesh.py queue add 10.0000/psl.2023.014 --why "the control" --from report > q.txt; grep -q "^P002 .* is already a source in the brain: nothing to queue$" q.txt && pass "queue add will not queue a source already in the brain" || { cat q.txt; fail "queue add held"; }
BRAIN_MESH_FIXTURES= BRAIN_MESH_OFFLINE=1 python3 tools/mesh.py queue add "Haupt 2000 Molecular imprinting for sensors and their thermal limits" --why "the original statement of the method" --from write > q.txt; R4=$(ls references/R0004-*.md)
grep -q "^- authors:: Haupt$" $R4 && grep -q "^- year:: 2000$" $R4 && grep -q "^- title:: Molecular imprinting for sensors and their thermal limits$" $R4 && pass "with no network, queue add makes the card from 'author year title'" || { cat q.txt $R4; fail "queue add offline"; }
python3 tools/mesh.py queue add --why "a reason" --from write > q.txt 2>&1 && fail "queue add with no work named went through" || pass "queue add with no work named stops"
python3 tools/mesh.py queue add 10.5555/x.1 --from write > q.txt 2>&1 && fail "queue add with no reason went through" || { grep -q "say what it would fill" q.txt && pass "queue add needs what the work would fill and who suggests it"; } || { cat q.txt; fail "queue add reason"; }
python3 tools/mesh.py outside add G001 answered --where "OpenAlex" --found "10.5555/fwd.2025, doi:10.5555/new.2025" --note "a 2025 study measured recovery on cooling" > o.txt; R5=$(ls references/R0005-*.md)
grep -q "^- suggested_by:: $D outside G001 — a 2025 study measured recovery on cooling$" $R5 && grep -q "^- title:: Recovery of imprinted films after heating$" $R5 && grep -q "^- suggested_by:: $D outside G001 — a 2025 study measured recovery on cooling$" $R3 && grep -q "queue: R0005" o.txt && grep -q "The works found are on the reading queue" o.txt && pass "outside add --found puts each DOI it names on the queue, with the check's note as the reason" || { cat o.txt; fail "outside feeds the queue"; }
python3 tools/mesh.py queue mark R0004 skip "not needed after all" > /dev/null && python3 tools/mesh.py queue mark 10.5555/new.2025 queued > /dev/null && grep -q "^status: skip$" $R4 && grep -q "^- skipped:: $D — not needed after all$" $R4 && grep -q "^status: queued$" $R3 && grep -q "^- queued:: $D$" $R3 && pass "queue mark records the user's decision, by id or by DOI" || { grep -E "status|queued|skipped" $R3 $R4; fail "queue mark"; }
python3 tools/mesh.py forward > f.txt; grep -q "^forward: no DOI on P003" f.txt && grep -q "^P001: 4 works citing it since 2021, 4 new to the log$" f.txt && grep -q "^P002: 1 work citing it since 2023, 0 new to the log$" f.txt && grep -q "\"P001\": {\"date\": \"$D\"" ledger/forward.json && grep -q "\"P001\": \"W1\"" ledger/forward.json && pass "forward asks OpenAlex for the works citing each source, and stamps the date of each source's search" || { cat f.txt; cat ledger/forward.json; fail "forward"; }
python3 tools/mesh.py forward > f2.txt; grep -q "every source with a DOI was searched within the last 30 days" f2.txt && pass "forward run again leaves sources searched in the last 30 days alone" || { cat f2.txt; fail "forward again"; }
python3 tools/mesh.py build > b.txt 2>&1 || true; sed -n '/^## Forward/,/^## Backward/p' ledger/reading-queue.md > fw.txt
grep -q "^## Forward: recent works citing the brain's sources (2; last search $D)$" fw.txt && grep -q "^- \[ \] Ortega (2026) Swelling and binding capacity of imprinted films at high temperature · \[doi:10.5555/fwd.2026\].* — cites P001, P002; about .*\[\[binding-capacity\]\].*\[\[swelling\]\]" fw.txt && [ "$(grep -n 'Ortega' fw.txt | cut -d: -f1)" -lt "$(grep -n 'Chen (2024)' fw.txt | cut -d: -f1)" ] && pass "the Forward section ranks a recent work citing two sources on the brain's concepts above one citing one" || { cat fw.txt; fail "forward section"; }
! grep -q "retain analyte X binding" fw.txt && ! grep -q "Recovery of imprinted films" fw.txt && pass "and leaves out a source already in the brain and a work already suggested" || { cat fw.txt; fail "forward exclusions"; }
grep -q "Last forward search: $D (\`mesh.py forward\`" MAP.md && pass "MAP's Focus gives the date of the last forward search" || { grep -n Focus MAP.md; fail "MAP forward date"; }
sed -n '/^## Suggested by the skills/,/^## Forward/p' ledger/reading-queue.md > sg.txt
[ "$(grep -n 'R0002-kraft' sg.txt | cut -d: -f1)" -lt "$(grep -n 'R0001-haupt' sg.txt | cut -d: -f1)" ] && grep -q "^- \[~\] \[\[R0003-tanaka-2025.*— queued $D — 3 suggestions$" sg.txt && grep -q "^  - $D outside G001: a 2025 study measured recovery on cooling$" sg.txt && ! grep -q "R0004" sg.txt && pass "Suggested by the skills: the queued first, each with every reason and who gave it; a skipped work leaves" || { cat sg.txt; fail "suggested section"; }
printf -- '---\ntype: reference\nstatus: suggested\nupdated: 2026-11-21\n---\n# Smith (2021) mangled\n\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: R0099\n- authors:: Smith, A.\n- year:: 2021\n- title:: Smith A, Jones B. Temperature dependence of analyte X binding by an imprinted polymer film. J. Test. Mater. 12\n- kind:: article\n- suggested_by:: 2026-11-21 hand-written table — the founding study\n' > references/R0099-smith-2021-mangled.md
python3 tools/mesh.py build > b.txt 2>&1 || true; grep -q "R0099 is now a source in the brain (P001): marked held" b.txt && grep -q "^status: held$" references/R0099-*.md && ! grep -q "R0099" ledger/reading-queue.md && pass "a suggested work whose first author, year and title match a source is marked held, its title mangled or not, and leaves the queue" || { cat b.txt; fail "fuzzy held"; }
for yn in "1990 1" "2020 2"; do y=${yn% *}; n=${yn#* }; printf -- '---\ntype: reference\nstatus: not-held\nupdated: 2026-11-21\n---\n# Old (%s) A work both sources cite\n\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: R009%s\n- authors:: Old, A.\n- year:: %s\n- title:: A work both sources cite from %s\n- journal:: J. Test.\n- kind:: article\n- cited_by:: [[P001]] ref 9%s\n- cited_by:: [[P002]] ref 9%s\n' "$y" "$n" "$y" "$y" "$n" "$n" > "references/R009$n-old-$y-work.md"; done
python3 tools/mesh.py build > b.txt 2>&1 || true; q=ledger/reading-queue.md
sed -n '/^### ⌛ Classics/,$p' $q | grep -q "R0091-old-1990" && ! sed -n '/^### Cited by more than one/,/^### ⌛ Classics/p' $q | grep -q "R0091-old-1990" && sed -n '/^### Cited by more than one/,/^### ⌛ Classics/p' $q | grep -q "R0092-old-2020" && pass "an old work foundational only because two sources cite it goes to the classics, out of the main lists" || { sed -n '/^## Backward/,$p' $q; fail "classics"; }
printf -- '---\ntype: reference\nstatus: not-held\nupdated: 2026-11-21\n---\n# Lin (2018) drift\n\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: R0081\n- authors:: Lindgren, Q.; Wernersson, R.\n- year:: 2018\n- title:: Thermal drift in quartz crystal microbalance sensors\n- journal:: Sens. Act.\n- doi:: 10.5555/lin.2018\n- kind:: article\n- cited_by:: [[P001]] ref 81\n' > references/R0081-lin-2018-drift.md
printf -- '---\ntype: reference\nstatus: suggested\nupdated: 2026-11-21\n---\n# Lin (2018) mangled\n\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: R0082\n- authors:: Lindgren, Q.\n- year:: 2018\n- title:: Lindgren Q, Wernersson R. Thermal drift in quartz crystal microbalance sensors. Sens. Act. 9, 1-5\n- kind:: article\n- suggested_by:: 2026-11-21 report — the drift control\n' > references/R0082-lin-2018-mangled.md
python3 tools/mesh.py check > k.txt 2>&1 || true; grep -q "R0082 and R0081 look like the same work (first author, year and title)" k.txt && pass "check finds two reference cards for one work by first author, year and title when no identifier joins them" || { grep -E "R008[12]" k.txt; fail "fuzzy reference duplicates"; }
python3 tools/mesh.py merge R0081 R0082 > /dev/null && grep -q "^- suggested_by:: 2026-11-21 report — the drift control$" references/R0081-*.md && grep -q "^- retired:: merged into" references/R0082-*.md && pass "merge folds them, and the survivor keeps every suggestion" || { cat references/R0081-*.md; fail "merge keeps suggestions"; }
if command -v git > /dev/null; then
  git init -q -b main . ; git config user.email t@t; git config user.name t
  python3 tools/mesh.py sync "the reading queue" > s0.txt 2>&1; grep -v "^Calibration owed: " s0.txt > s.txt; tail -4 s.txt | head -1 | grep -q "^Reading queue: .*Last forward search: $D\.$" && tail -3 s.txt | head -1 | grep -q "^Concepts: .* meshed across every source and indexed abstract" && tail -2 s.txt | head -1 | grep -q "^Sweep" && tail -1 s.txt | grep -q "^Proposals" && pass "sync ends with the queue's staleness line, the concept-coverage line, the sweep line and the proposals line" || { cat s.txt; fail "sync staleness"; }
fi

cd "$T/xp"  # the vault of the 1.30.0 hypothesis-deepen section above
# 1.31.0: three more health queues — a hypothesis the brain has moved past, a study whose inputs moved after sealing, an index entry whose work has been read
python3 tools/mesh.py health > hl.txt
grep -q "Hypotheses the brain has moved past" hl.txt && pass "health asks after hypotheses the brain has moved past" || fail "no hypothesis queue"
grep -A3 "Hypotheses the brain has moved past" hl.txt | grep -q "H002" && fail "a deepened hypothesis is still listed" || pass "a hypothesis deepened after its newest evidence is not listed"
sed -i.bak '/^- deepened:: /d' hypotheses/H002-swelling-sets-the-loss.md; rm -f hypotheses/*.bak
python3 tools/mesh.py health > hl.txt
grep -A3 "Hypotheses the brain has moved past" hl.txt | grep -q "H002.*never deepened" && pass "a hypothesis never brought up against the brain is listed" || { grep -A3 "moved past" hl.txt; fail "never-deepened not listed"; }
python3 tools/mesh.py hypothesis deepen H002 --write > /dev/null
mkdir -p data-sets
cat > data-sets/D001-batch-rebinding-results.md <<'CARD'
---
type: dataset
status: on-request
updated: 2099-12-31
---
# Batch rebinding capacities of imprinted films in water at three temperatures

**What it is.** Binding capacities measured by batch rebinding on imprinted films in [[water]] at 25, 35 and 45 °C.

## Codes
- id:: D001
- name:: Smith batch rebinding data
- size:: 9 films, 3 temperatures
- access:: from the authors on request
- concepts:: [[binding-capacity]], [[temperature]]
CARD
sed -i.bak "s|^- tests:: |- uses:: [[D001]] — its input\n- tests:: |" experiments/$EID-*.md; rm -f experiments/*.bak
python3 tools/mesh.py build > /dev/null; python3 tools/mesh.py health > hl.txt
grep -A3 "changed after they were sealed" hl.txt | grep -q "$EID" && pass "a study whose data card moved after sealing is listed" || { grep -A3 "sealed" hl.txt; fail "sealed-inputs queue"; }
sed -i.bak 's/^updated: 2099-12-31/updated: 2026-11-20/' data-sets/D001-*.md; rm -f data-sets/*.bak
python3 tools/mesh.py build > /dev/null; python3 tools/mesh.py health > hl.txt
grep -A3 "changed after they were sealed" hl.txt | grep -q "$EID" && fail "still listed once the data card is older than the seal" || pass "the sealed-inputs queue clears when nothing moved"
grep -q "Citation-index entries whose work has since been read" hl.txt && pass "health asks after index entries whose work has been read" || fail "no citation-index queue"

# 60. checksums as git keeps a file: a text file registered with CRLF or mixed line ends matches on every copy of the vault (1.35.1)
cp -r "$ROOT/demo-vault" "$T/eol"; cd "$T/eol"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001-*)
printf '<HTML>\r\n<BODY>\nCORP page\r\n</BODY></HTML>\n' > page.htm  # mixed line ends, as in a page a browser saved: not on the old list of data extensions
want=$(tr -d '\r' < page.htm | sha256sum | cut -d' ' -f1); raw=$(sha256sum page.htm | cut -d' ' -f1)
python3 tools/mesh.py anchor P001 --si page.htm > /dev/null
grep -q "^P001_SI-page.htm $want [0-9-]* lf$" ledger/checksums.txt && pass "a text file is sealed with its checksum as git keeps it (LF text), marked lf" || { cat ledger/checksums.txt; fail "seal as git keeps it"; }
printf 'a\0b\r\nc\r\n' > blob.dat; python3 tools/mesh.py anchor P001 --si blob.dat > /dev/null
grep -q "^P001_SI-blob.dat $(sha256sum blob.dat | cut -d' ' -f1) [0-9-]*$" ledger/checksums.txt && pass "a file git takes for binary is sealed as it is, unmarked" || { cat ledger/checksums.txt; fail "binary seal"; }
if command -v git > /dev/null; then
  mkdir "$T/eolgit"; ( cd "$T/eolgit" && git init -q . && printf '* text=auto eol=lf\n' > .gitattributes && python3 - "$T/eol/tools/mesh.py" <<'PY'
import importlib.util, subprocess, sys
spec = importlib.util.spec_from_file_location("mesh", sys.argv[1]); mesh = importlib.util.module_from_spec(spec); spec.loader.exec_module(mesh)
samples = {"crlf.txt": b"a,b\r\n1,2\r\n", "mixed.htm": b"<p>\r\nx\n</p>\r\n", "lonecr.txt": b"a\rb\r\nc\n", "nulbyte.dat": b"a\x00b\r\n",
           "ctrl.dat": b"\x01\x02\x03abc\r\n" * 20, "fewctrl.txt": (b"x" * 300 + b"\x01\r\n") * 3, "eof.txt": b"line\r\n\x1a",
           "latin1.txt": "café\r\nnaïve\r\n".encode("latin-1"), "utf8.md": "α → β\r\n".encode()}
for n, b in samples.items(): open(n, "wb").write(b)
subprocess.run(["git", "add", "-A"], check=True, capture_output=True)
bad = [n for n, b in samples.items() if subprocess.run(["git", "cat-file", "blob", ":" + n], capture_output=True, check=True).stdout != mesh.git_bytes(b, n)]
sys.exit(f"git_bytes disagrees with git on: {bad}" if bad else 0)
PY
  ) && pass "what the tooling takes for text, and the bytes it expects git to keep, agree with git itself" || fail "git_text against git"
  git init -q -b main .; git config user.email t@t; git config user.name t; git add -A > /dev/null 2>&1; git commit -qm init
  git clone -q . "$T/eol2"; S2="$T/eol2/$S1"
  ! grep -q $'\r' "$S2/P001_SI-page.htm" && (cd "$T/eol2" && { python3 tools/mesh.py check P001 > c.txt 2>&1 || true; } && ! grep -q "P001_SI-page.htm" c.txt) && pass "a clone, which git gives the LF text, matches the checksum" || { grep -i page "$T/eol2/c.txt"; fail "clone matches"; }
  sed -i "s|^P001_SI-page.htm .*|P001_SI-page.htm $raw 2026-11-28|" ledger/checksums.txt  # as 1.35.0 recorded it, on the copy that still holds the bytes it was given
  python3 tools/mesh.py build > b.txt 2>&1
  grep -q "^checksums: 1 text file registered with CRLF line ends now recorded as git keeps them" b.txt && grep -q "^P001_SI-page.htm $want 2026-11-28 lf$" ledger/checksums.txt && pass "build on the copy that registered it records the checksum git keeps, keeping the date" || { grep checksums b.txt; grep page ledger/checksums.txt; fail "fixsums"; }
  python3 tools/mesh.py build > b2.txt 2>&1; ! grep -q "^checksums:" b2.txt && pass "and does so once" || fail "fixsums repeats"
  cd "$T/eol2"; sed -i "s|^P001_SI-page.htm .*|P001_SI-page.htm $raw 2026-11-28|" ledger/checksums.txt  # the old checksum reached a clone
  python3 tools/mesh.py check P001 > c2.txt 2>&1 || true
  grep -q "P001_SI-page.htm no longer matches its checksum, and it is a text file registered before checksums were taken as git keeps a file" c2.txt && grep -q "seal P001 --again P001_SI-page.htm --why" c2.txt && pass "on a clone of an old checksum, check says line ends may be why, and how to settle it" || { grep page c2.txt; fail "eol diagnosis"; }
  ! python3 tools/mesh.py seal P001 --again P001_SI-page.htm > s0.txt 2>&1 && grep -q "only when the user has confirmed\|Only when the user has confirmed" s0.txt && pass "seal --again refuses without the reason the user checked" || { cat s0.txt; fail "seal again no why"; }
  ! python3 tools/mesh.py seal P001 --again P001_SI-other.htm --why "x" > /dev/null 2>&1 && pass "seal --again refuses a file that is not registered" || fail "seal again unknown file"
  python3 tools/mesh.py seal P001 --again P001_SI-page.htm --why "compared with the publisher's file: only the line ends differ" > s.txt 2>&1
  grep -q "^re-sealed P001_SI-page.htm" s.txt && grep -q "re-sealed P001_SI-page.htm: checksum [0-9a-f]* → [0-9a-f]*, as git keeps the file — compared with the publisher's file" ledger/CHANGELOG.md && grep -q "^P001_SI-page.htm $want [0-9-]* lf$" ledger/checksums.txt && pass "seal --again, on the user's word, records it as git keeps it and logs why" || { cat s.txt; tail -2 ledger/CHANGELOG.md; fail "seal again"; }
  python3 tools/mesh.py check P001 > c3.txt 2>&1 || true; ! grep -q "P001_SI-page.htm" c3.txt && pass "then the clone checks clean" || { grep page c3.txt; fail "clean after reseal"; }
  echo "<!-- edited -->" >> "$S2/P001_SI-page.htm"; python3 tools/mesh.py check P001 > c4.txt 2>&1 || true
  grep -q "P001_SI-page.htm has changed since it was registered" c4.txt && ! grep -q "registered before checksums were taken" c4.txt && pass "a changed text file sealed as git keeps it is still caught, with no line-end explanation offered" || { grep page c4.txt; fail "changed lf file"; }
  cd "$T/eol"
fi

# 75. a PDF whose font subset names its glyphs /G<hex> is decoded, not anchored as a substitution cipher (issue #75)
if python3 -c "import pymupdf" 2>/dev/null || python3 -c "import fitz" 2>/dev/null; then
python3 "$MESH" init "$T/gl" "Glyphs" "cipher test" > /dev/null; cd "$T/gl"
python3 - <<'CIPHER'
# A one-page PDF written by hand: the font's /Differences maps code 36 onward to /G41 /G4E ... so a reader that
# cannot resolve those names returns the codes, and the page reads as a substitution cipher. Older Windows
# typesetting tools make fonts of exactly this kind.
words = ["ANCHOR", "READS", "THESE", "WORDS", "PLAINLY", "AFTER", "THE", "FIX"]
letters = "".join(words); first = 36
txt, code = [], first
for w in words:
    txt.append("".join(chr(code + i) for i in range(len(w)))); code += len(w)
content = ("BT /F1 14 Tf 60 700 Td (%s) Tj ET" % " ".join(txt)).encode("latin-1")
objs = {1: b"<< /Type /Catalog /Pages 2 0 R >>",
        2: b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        3: b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>",
        4: b"<< /Length %d >>\nstream\n%s\nendstream" % (len(content), content),
        5: b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding 6 0 R >>",
        6: b"<< /Type /Encoding /Differences [ %d " % first + b" ".join(b"/G%02X" % ord(c) for c in letters) + b" ] >>"}
out, offs = bytearray(b"%PDF-1.4\n"), {}
for n in sorted(objs):
    offs[n] = len(out); out += b"%d 0 obj\n" % n + objs[n] + b"\nendobj\n"
x = len(out)
out += b"xref\n0 %d\n" % (len(objs) + 1) + b"0000000000 65535 f \n"
for n in sorted(objs): out += b"%010d 00000 n \n" % offs[n]
out += b"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (len(objs) + 1, x)
open("cipher.pdf", "wb").write(bytes(out))
try: import pymupdf as fitz
except ImportError: import fitz
# Which of the two a reader does is its own business: PyMuPDF up to 1.25 returns the glyph codes, and 1.26 and
# later resolve the names themselves. The anchored text must come out as the words either way, so the fixture
# records which reader this is and the checks below hold for both.
raw = fitz.open("cipher.pdf")[0].get_text()
open("reader.txt", "w").write("codes" if "ANCHOR" not in raw else "resolved")
CIPHER
echo "     (this PyMuPDF returns the /G<hex> font as $(cat reader.txt))"
python3 tools/mesh.py anchor P001 cipher.pdf > g.txt 2>&1 || { cat g.txt; fail "anchor cipher.pdf"; }
grep -q "ANCHOR READS THESE WORDS PLAINLY AFTER THE FIX" sources/P001/P001_text.md && pass "a /G<hex> font subset is anchored as the words and not their codes" || { sed -n '1,12p' sources/P001/P001_text.md; fail "the /G<hex> text was not anchored plainly"; }
grep -q "FNEFOR\|RTFRS\|TFTST" sources/P001/P001_text.md && fail "the decoder ran on text the reader had already resolved and scrambled it" || pass "text the reader resolved itself is left alone, not decoded twice"
grep -q "may be a substitution cipher" g.txt && fail "the cipher warning fired on text that decoded" || pass "no cipher warning once the text decodes"
# The other half of the same question, and the one a reader's version decides: a page whose text the reader
# already gives as characters, in a font that still declares /G<hex> names. Decoding it again would scramble it.
# This fixture draws the words themselves, so it reads that way on every PyMuPDF, old or new.
python3 - <<'PLAIN'
words = ["ANCHOR", "READS", "THESE", "WORDS", "PLAINLY", "AFTER", "THE", "FIX"]
letters = "".join(words); first = 36
content = ("BT /F1 14 Tf 60 700 Td (%s) Tj ET" % " ".join(words)).encode("latin-1")
objs = {1: b"<< /Type /Catalog /Pages 2 0 R >>",
        2: b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        3: b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>",
        4: b"<< /Length %d >>\nstream\n%s\nendstream" % (len(content), content),
        5: b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding 6 0 R >>",
        6: b"<< /Type /Encoding /Differences [ %d " % first + b" ".join(b"/G%02X" % ord(c) for c in letters) + b" ] >>"}
out, offs = bytearray(b"%PDF-1.4\n"), {}
for n in sorted(objs):
    offs[n] = len(out); out += b"%d 0 obj\n" % n + objs[n] + b"\nendobj\n"
x = len(out)
out += b"xref\n0 %d\n" % (len(objs) + 1) + b"0000000000 65535 f \n"
for n in sorted(objs): out += b"%010d 00000 n \n" % offs[n]
out += b"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (len(objs) + 1, x)
open("plain.pdf", "wb").write(bytes(out))
PLAIN
if [ "$(cat reader.txt)" = codes ]; then
python3 tools/mesh.py anchor P002 plain.pdf > g2.txt 2>&1 || { cat g2.txt; fail "anchor plain.pdf"; }
grep -q "ANCHOR READS THESE WORDS PLAINLY AFTER THE FIX" sources/P002/P002_text.md && pass "a /G<hex> font whose text the reader already resolved is anchored unchanged, not decoded a second time" || { sed -n '1,12p' sources/P002/P002_text.md; fail "text that was already plain was decoded again and scrambled"; }
else echo "     (plain.pdf check skipped: this reader resolves the names, and the cipher fixture above covers that case)"; fi
else echo "skip 75: PyMuPDF not installed"; fi

# 77. a statistic's bracket is not a citation: F(1,2) must not cite references 1 and 2 (issue #77)
cp -r "$ROOT/demo-vault" "$T/fr"; cd "$T/fr"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
rm -f $S1/P001_refs.md
cat >> $S1/P001_text.md <<'FRATIO'

The two curves could not be told apart, F(1,2) = 0.13, p = 0.944, and the films behaved as others have reported (3). ^b0600

Each film was scored by eye on a five-point scale (0-5) by two assessors working apart from one another. ^b0605

REFERENCES ^b0601

1. Pfister, P., and Smith, B.C. (2020). Odorant receptor inhibition is fundamental to odor encoding. Curr. Biol. 30, 2574-2587. ^b0602

2. Buck, L., and Axel, R. (1991). A novel multigene family may encode odorant receptors. Cell 65, 175-187. ^b0603

3. Zak, J.D., and Murthy, V.N. (2019). Antagonistic odor interactions in olfactory sensory neurons. J. Neurosci. 39, 1-10. ^b0604
FRATIO
python3 tools/mesh.py refs P001 > r2.txt 2>&1 || { cat r2.txt; fail "refs with an F ratio"; }
at() { grep -A20 "^## $1$" $S1/P001_refs.md | sed '/^$/q' | grep "^- cited_at::"; }
at 3 | grep -q "b0600" && pass "a real citation, (3), is traced to its paragraph" || { at 3; fail "the real citation was lost"; }
at 1 | grep -q "b0600" && { at 1; fail "F(1,2) was read as a citation of reference 1"; } || pass "F(1,2) is not read as a citation of reference 1"
at 2 | grep -q "b0600" && { at 2; fail "F(1,2) was read as a citation of reference 2"; } || pass "an F ratio's degrees of freedom stay out of the citation index"
grep -q "b0605" $S1/P001_refs.md && { grep "cited_at" $S1/P001_refs.md; fail "the scale (0-5) was read as a citation of references 0 to 5"; } || pass "a score range, (0-5), is not a citation: there is no reference 0"

# 80. a paper that cites in square brackets: its round-bracketed numbers are not citations (issue #80)
cp -r "$ROOT/demo-vault" "$T/sq"; cd "$T/sq"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
rm -f $S1/P001_refs.md
cat >> $S1/P001_text.md <<'SQUARE'

Imprinted films rebind their template [1], and the effect survives in acetonitrile [2]. Two later studies [3] agree, as do others [2,3], and the original report [1] stands. ^b0700

Films were scored on the number of defects seen (0-5), and the sensitivity analyses were: (1) refitting without the outlier, and (2) including the second assessor. ^b0701

REFERENCES ^b0702

1. Pfister, P., and Smith, B.C. (2020). Odorant receptor inhibition is fundamental to odor encoding. Curr. Biol. 30, 2574-2587. ^b0703

2. Buck, L., and Axel, R. (1991). A novel multigene family may encode odorant receptors. Cell 65, 175-187. ^b0704

3. Zak, J.D., and Murthy, V.N. (2019). Antagonistic odor interactions in olfactory sensory neurons. J. Neurosci. 39, 1-10. ^b0705
SQUARE
python3 tools/mesh.py refs P001 > r3.txt 2>&1 || { cat r3.txt; fail "refs with square-bracket citations"; }
grep -q "b0700" $S1/P001_refs.md && pass "square-bracket citations are traced to their paragraph" || { grep "cited_at" $S1/P001_refs.md; fail "square-bracket citations were lost"; }
grep -q "b0701" $S1/P001_refs.md && { grep "cited_at" $S1/P001_refs.md; fail "round-bracketed numbers were traced in a paper that cites in square brackets"; } || pass "in a square-bracket paper a score range and an enumeration are not citations"

# 78. a delimited file's field separator is not a thousands separator (issue #78)
cd "$T/fr"
printf 'receptor,mean,sem\nh2W1,55136.67,10149.87\npCI,3637.33,898.23\nbig,"12,345.6",1\n' > "$S1/P001-T9.csv"
python3 - "$S1/P001-T9.csv" <<'CSVNUM'
import importlib.util, os, sys
spec = importlib.util.spec_from_file_location("mesh", os.path.join("tools", "mesh.py"))
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
ns = set(m.csv_numbers(sys.argv[1]))
assert 3637.33 in ns, ("the field separator was read as a thousands separator: " + repr(sorted(ns)))
assert 898.23 in ns and 55136.67 in ns, sorted(ns)
assert 12345.6 in ns, ("a real thousands separator inside a quoted cell was not stripped: " + repr(sorted(ns)))
assert not any(abs(x - 3637.33898) < 1e-6 for x in ns), ("two fields were joined into one number: " + repr(sorted(ns)))
print("csv numbers ok")
CSVNUM
[ $? = 0 ] && pass "a .csv is read cell by cell, so 'pCI,3637.33,898.23' holds 3637.33 and not 3637.33898" || fail "csv number parsing"

# 82. relevance: how far a cited work overlaps the brain's subject, by its own concepts and by the cards that cite it (issue #82)
cp -r "$ROOT/demo-vault" "$T/rel"; cd "$T/rel"; cp "$MESH" tools/mesh.py; mkdir -p references  # git keeps no empty folder, so a fresh clone of the repository has none
cat > concepts/batch-size.md <<'LOWC'
---
type: concept
priority: low
updated: 2026-01-01
---
# Batch size

**Definition.** How many samples a training step uses. A generic machine-learning term, kept low.

## Codes
- id:: batch-size
- kind:: variable
- unit:: 1
LOWC
mk_ref() {  # id, title, concepts line, indexed?, cited_by lines...
cat > "references/$1-fixture.md" <<REFC
---
type: reference
status: not-held
updated: 2026-01-01
---
# $1 fixture

## Codes
- id:: $1
- authors:: Fixture, A.
- year:: 2020
- title:: $2
- kind:: article
$3
$4
$5
REFC
}
mk_ref R9001 "Binding capacity of imprinted films" "- concepts:: [[binding-capacity]]" "- indexed:: 2026-01-01 — fixture" "- cited_by:: [[P001-smith-2021-temperature-binding-water]] ref 1 — b0001"
mk_ref R9002 "Adam: a method for stochastic optimization" "- concepts:: none — a generic optimiser" "- indexed:: 2026-01-01 — fixture" "- cited_by:: [[P001-smith-2021-temperature-binding-water]] ref 2 — b0001"
mk_ref R9003 "An unrelated paper about nothing here" "- concepts:: none — nothing of this vault" "- indexed:: 2026-01-01 — fixture" "- cited_by:: [[P001-smith-2021-temperature-binding-water]] ref 3 — b0001"
mk_ref R9004 "A paper nobody has indexed yet" "" "" "- cited_by:: [[P001-smith-2021-temperature-binding-water]] ref 4 — b0001"
mk_ref R9005 "A work three sources lean on" "- concepts:: none — generic" "- indexed:: 2026-01-01 — fixture" "- cited_by:: [[P001-smith-2021-temperature-binding-water]] ref 5 — b0001, [[P002-garcia-2023-binding-retained-acetonitrile]] ref 5 — b0001, [[P003-own-2026-heat-cool-cycle-results]] ref 5 — b0001"
# one evidence card of the brain cites the first three; its own concepts are what `via` reads
C1=$(ls sources/P001*/P001-001-*.md | head -1)
python3 - "$C1" <<'PY'
import io, sys
p = sys.argv[1]; s = io.open(p, encoding="utf-8").read()
add = ("- cites:: [[R9001]] — the topical one\n- cites:: [[R9002]] — the tool\n")
i = s.index("- anchor::") if "- anchor::" in s else s.index("\n## Linked from")
io.open(p, "w", encoding="utf-8").write(s[:i] + add + s[i:])
PY
# a card whose only concepts are low or categorical, citing the off-topic work
cat > sources/P001-smith-2021-temperature-binding-water/P001-901-a-card-with-no-topical-concepts.md <<'CARD'
---
type: observation
status: measured
updated: 2026-01-01
---
# A card whose concepts carry no topical signal

The training step used a batch of sixteen.

**Source:** fixture

## Codes
- id:: P001-901
- concepts:: [[batch-size]]
- cites:: [[R9003]] — the off-topic one
- anchor:: [[P001_text#^b0001]]
CARD
python3 tools/mesh.py build > rb.txt 2>&1
python3 tools/mesh.py relevance > rel.txt 2>&1 || { cat rel.txt; fail "relevance ran"; }
band() { python3 tools/mesh.py relevance "$1" 2>/dev/null | grep -c "^  $2 "; }
[ "$(band topical R9001)" = 1 ] && pass "a work whose own abstract names a topical concept is topical" || { cat rel.txt; fail "R9001 should be topical"; }
[ "$(band tool R9002)" = 1 ] && pass "a work with no concepts of its own, cited from a topical card, is a tool and not off-topic" || { python3 tools/mesh.py relevance tool; fail "R9002 should be a tool"; }
[ "$(band off-topic R9003)" = 1 ] && pass "a work with no concepts of its own, cited from a card with none either, is off-topic" || { python3 tools/mesh.py relevance off-topic; fail "R9003 should be off-topic"; }
[ "$(band unknown R9004)" = 1 ] && pass "an unindexed work is unknown, not off-topic: a missing abstract is not evidence of irrelevance" || { python3 tools/mesh.py relevance unknown; fail "R9004 should be unknown"; }
[ "$(band core R9005)" = 1 ] && pass "a work three sources cite is kept whatever its own abstract says" || { python3 tools/mesh.py relevance core; fail "R9005 should be core"; }
python3 tools/mesh.py relevance --apply > rela.txt 2>&1 || { cat rela.txt; fail "relevance --apply"; }
grep -q "^priority: low" references/R9002-fixture.md && grep -q "^- relevance:: .*tool" references/R9002-fixture.md && pass "--apply sets the tool band low and writes the reason on the card" || { sed -n '1,12p' references/R9002-fixture.md; fail "R9002 not marked"; }
grep -q "^priority: low" references/R9003-fixture.md && pass "--apply sets the off-topic band low too" || fail "R9003 not marked"
grep -q "^priority: low" references/R9001-fixture.md && fail "--apply must not touch a topical work" || pass "--apply leaves a topical work alone"
grep -q "^priority: low" references/R9004-fixture.md && fail "--apply must not touch an unindexed work" || pass "--apply leaves an unindexed work alone"
grep -q "^priority: low" references/R9005-fixture.md && fail "--apply must not touch a work three sources cite" || pass "--apply leaves a widely cited work alone"
[ -f references/R9003-fixture.md ] && pass "nothing is deleted: the citation record stays whatever the band" || fail "a reference card was removed"

# 90. the search agenda: every open question with whether the literature has been asked, a search plan aimed at an answer, and no experiment on an unsearched question (issue #90)
cp -r "$ROOT/demo-vault" "$T/ag"; cd "$T/ag"; cp "$MESH" tools/mesh.py; mkdir -p references; D=$(date +%F)
cat > gaps/G003-third-solvent-swelling-not-measured.md <<'G3'
---
type: gap
status: open
updated: 2026-11-20
---
# Whether the film swells in a third solvent has not been measured

**Unknown.** Whether the [[imprinted-polymer-film|film]] [[swelling|swells]] in a third solvent.

## Why it matters
It would say whether the swelling is general.

## What is known
[[film-thickness|Thickness]] rose 18% in water ([[P001-005-film-thickens-18-percent|Smith & Jones 2021]]).

## Search log
- Not yet searched.

## What would close it
Ellipsometry of the films in a third solvent at 25 and 45 °C.

## Codes
- id:: G003
- kind:: unmeasured
- graded:: 2026-11-20 open — logged
- reviewed:: 2026-11-21 P001 — untouched: water only
- reviewed:: 2026-11-21 P002 — untouched: no thickness measured
- reviewed:: 2026-11-21 P003 — untouched: no thickness measured
- from:: [[P001-005-film-thickens-18-percent]]
- concepts:: [[film-thickness]], [[swelling]], [[imprinted-polymer-film]]
G3
cat > experiments/E002-thickness-in-a-third-solvent.md <<'E2'
---
type: experiment
status: proposed
updated: 2026-11-20
---
# Thickness of the film in a third solvent at two temperatures

**Question.** Does the [[imprinted-polymer-film|film]] [[swelling|swell]] in a third solvent?

## Design
Ellipsometry at 25 and 45 °C.

## Codes
- id:: E002
- addresses:: [[G003-third-solvent-swelling-not-measured]]
- concepts:: [[film-thickness]], [[swelling]], [[temperature]]
E2
cat > experiments/E003-repeat-the-heat-cool-cycle.md <<'E3'
---
type: experiment
status: proposed
updated: 2026-11-20
---
# The heat-cool cycle repeated on thicker films

**Question.** Does [[binding-capacity|binding capacity]] recover on cooling in thicker films?

## Design
The cycle of E001 on 400 nm films.

## Codes
- id:: E003
- tests:: [[H001-loss-is-reversible-swelling]]
- addresses:: [[X001-does-heat-or-solvent-uptake-lower-capacity]]
- concepts:: [[binding-capacity]], [[temperature]], [[film-thickness]]
E3
cat > fx.json <<'EOF'
{"api.openalex.org/works/doi:10.0000/jtm.2021.001": {"id": "https://openalex.org/W1", "publication_year": 2021},
 "api.openalex.org/works/doi:10.5555/fwd.2026": {"id": "https://openalex.org/W503", "doi": "https://doi.org/10.5555/fwd.2026", "title": "Thickness of imprinted films in methanol", "publication_year": 2026, "type": "article", "authorships": [{"author": {"display_name": "Ines Ortega"}}]},
 "filter=cites:W1,": {"meta": {"count": 3, "next_cursor": null}, "results": [
   {"id": "https://openalex.org/W503", "doi": "https://doi.org/10.5555/fwd.2026", "title": "Thickness of imprinted films in methanol", "publication_year": 2026, "type": "article", "authorships": [{"author": {"display_name": "Ines Ortega"}}, {"author": {"display_name": "Bo Chen"}}], "referenced_works": ["https://openalex.org/W1"], "abstract_inverted_index": {"We": [0], "measured": [1], "swelling": [2], "by": [3], "ellipsometry.": [4]}},
   {"id": "https://openalex.org/W502", "doi": "https://doi.org/10.5555/fwd.2024", "title": "A survey of sensors", "publication_year": 2024, "type": "article", "authorships": [{"author": {"display_name": "Bo Chen"}}], "referenced_works": ["https://openalex.org/W1"]},
   {"id": "https://openalex.org/W2", "doi": "https://doi.org/10.0000/psl.2023.014", "title": "Imprinted polymer film swelling and analyte X binding in acetonitrile", "publication_year": 2023, "type": "article", "authorships": [{"author": {"display_name": "Carla Garcia"}}], "referenced_works": ["https://openalex.org/W1"]}
 ]}
}
EOF
export BRAIN_MESH_FIXTURES="$T/ag/fx.json"
python3 tools/mesh.py build > b.txt 2>&1
grep -q "check: 0 errors" b.txt && grep -q "^warn *E002: proposed, with no literature search on record for its question (it stands on G003 (never searched))\. Search before designing further, so the experiment does not repeat a published one: \`mesh.py prior-art G003\`" b.txt && pass "check warns of an experiment proposed on a gap nobody has searched, and names the search to run" || { grep "E002\|ERROR" b.txt; fail "the gate on a proposed experiment"; }
grep -q "^warn *E003: proposed, with no literature search on record for its question (it stands on H001 (never searched))" b.txt && pass "an experiment's question is carried by the hypothesis it tests" || { grep E003 b.txt; fail "the gate through tests::"; }
python3 tools/mesh.py agenda > a.txt
grep -q "^Experiments not yet run, on questions nobody has searched (2)\. Search before designing further" a.txt && grep -q "^- E002 \[experiment, proposed, normal\] open as of 2021 · Thickness of the film in a third solvent at two temperatures — it stands on G003 (never searched)$" a.txt && pass "agenda puts the experiments standing on unsearched questions first" || { cat a.txt; fail "agenda: experiments first"; }
grep -q "^- G003 \[gap, open, normal\] open as of 2021 · Whether the film swells in a third solvent has not been measured — waited on by E002 — never searched$" a.txt && pass "and lists the gap with the year it was last known open and the experiment waiting on it" || { cat a.txt; fail "agenda: the gap row"; }
grep -q "^Plan the search for one: \`mesh.py prior-art E00[23]\`" a.txt && pass "and ends with the search to plan first" || { tail -2 a.txt; fail "agenda: next step"; }
python3 tools/mesh.py health > h.txt; grep -q "^Search agenda: [0-9]* of [0-9]* open questions never searched in the literature.*; 2 experiments not yet run stand on them (E002, E003) (\`mesh.py agenda\`)\.$" h.txt && pass "health counts the open questions never searched and the experiments standing on them" || { grep -i agenda h.txt; fail "health: the agenda line"; }
python3 tools/mesh.py agenda --bogus > e.txt 2>&1 && fail "agenda took an unknown argument" || pass "agenda refuses an argument it does not know"
python3 tools/mesh.py prior-art P001-005 > e.txt 2>&1 && fail "prior-art took an evidence card" || { grep -q "is not an open question" e.txt && pass "prior-art refuses a card that is not an open question" || { cat e.txt; fail "prior-art on an evidence card"; }; }
python3 tools/mesh.py prior-art G003 > p.txt
grep -q "^Prior art: G003 \[gap, open\] Whether the film swells" p.txt && grep -q "Open as of 2021: the newest source it rests on is P001 Smith & Jones (2021)\. Anything later may have answered it\.$" p.txt && pass "prior-art dates the question by the newest source behind it" || { head -3 p.txt; fail "prior-art: the question dated"; }
grep -q "^What would close it: Ellipsometry of the films in a third solvent" p.txt && grep -q "A paper on the topic is not an answer" p.txt && grep -q "^Search state: never searched\.$" p.txt && pass "says what would count as an answer, and the search state" || { cat p.txt; fail "prior-art: the answer"; }
grep -q "^1\. forward: the works citing the papers it rests on, since 2021\." p.txt && grep -q "^   P001 Smith & Jones (2021) doi:10.0000/jtm.2021.001$" p.txt && grep -q "^2\. authors: later work by the people who posed it: Smith A; Jones B\." p.txt && grep -q '^3\. keywords, from 2021\..*("Film thickness"' p.txt && grep -q "^4\. reviews:" p.txt && grep -q "^5\. preprints:" p.txt && grep -q "^6\. cited:" p.txt && pass "and gives the six routes in order, with the papers to follow forward and the starting queries" || { cat p.txt; fail "prior-art: the routes"; }
grep -q "^'nothing' needs two routes, one of them forward\." p.txt && pass "and what a verdict of nothing needs" || { tail -2 p.txt; fail "prior-art: the rule for nothing"; }
python3 tools/mesh.py prior-art G003 --search > ps.txt
grep -q "^forward, from OpenAlex: 3 works cite P001 since 2021; 1 name the question's terms\." ps.txt && grep -q "^- Ortega, I\. et al\. (2026) Thickness of imprinted films in methanol doi:10.5555/fwd.2026 — names .*swelling.*; cites P001$" ps.txt && pass "--search asks who cites the papers behind the question and keeps those that name its terms, reading the abstract as well as the title" || { cat ps.txt; fail "prior-art --search"; }
! grep -q "A survey of sensors" ps.txt && ! grep -q "Garcia" ps.txt && grep -q "candidates to screen against the answer above, not answers" ps.txt && pass "and leaves out a work that names none of them and a source already in the brain" || { cat ps.txt; fail "prior-art --search: what is left out"; }
python3 tools/mesh.py prior-art add G003 nothing --routes keywords --where "PubMed" --query "imprinted film swelling methanol" > r.txt 2>&1 && fail "one route was taken as an absence" || { grep -q "'nothing' needs at least two routes searched, one of them forward" r.txt && pass "one keyword search cannot be recorded as nothing found" || { cat r.txt; fail "the two-route rule"; }; }
python3 tools/mesh.py prior-art add G003 nothing --routes forward,keywords --where "OpenAlex; PubMed" > r.txt 2>&1 && fail "nothing was recorded with no query" || { grep -q "give the exact queries with --query" r.txt && pass "nor without the exact queries" || { cat r.txt; fail "the query rule"; }; }
python3 tools/mesh.py prior-art add G003 nothing --routes forward,guesswork --where x --query y > r.txt 2>&1 && fail "an unknown route was taken" || { grep -q "say which routes were searched with --routes, from: forward" r.txt && pass "nor by a route that is not one" || { cat r.txt; fail "the route names"; }; }
grep -q "^status: open" gaps/G003-*.md && [ ! -f ledger/outside.md ] || ! grep -q "G003" ledger/outside.md && pass "a refused record writes nothing" || fail "a refused record changed the vault"
python3 tools/mesh.py prior-art add G003 nothing --routes forward,keywords --where "OpenAlex; PubMed" --query "cited-by of Smith 2021 since 2021; imprinted film swelling methanol" > r.txt
grep -q "^G003: Search log written, searched:: $D, status open -> confirmed$" r.txt && grep -q "^status: confirmed" gaps/G003-*.md && grep -q "^- searched:: $D$" gaps/G003-*.md && grep -q "^- graded:: $D confirmed — no answer found in OpenAlex; PubMed on $D$" gaps/G003-*.md && pass "a search that finds nothing confirms the gap: status, searched:: and a graded line" || { cat r.txt; grep -n "status\|searched\|graded" gaps/G003-*.md; fail "prior-art add nothing on a gap"; }
grep -q "^- $D — routes: forward, keywords\. Where: OpenAlex; PubMed\. Queries: cited-by of Smith 2021 since 2021; imprinted film swelling methanol\. Verdict: no answer found in OpenAlex; PubMed on $D\.$" gaps/G003-*.md && ! grep -qi "not yet searched" gaps/G003-*.md && pass "the gap's Search log has the routes, the places, the queries and the verdict, and 'not yet searched' is gone" || { sed -n '/^## Search log/,/^## What/p' gaps/G003-*.md; fail "the Search log line"; }
grep -q "^- $D | G003 | nothing | routes: forward, keywords | where: OpenAlex; PubMed | query: cited-by of Smith 2021 since 2021; imprinted film swelling methanol$" ledger/outside.md && grep -q "Say it as that, never as 'nobody has done this'" r.txt && pass "the same search is on the outside record, and the wording rule is said" || { cat ledger/outside.md; fail "the outside record"; }
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt && ! grep -q "E002: proposed, with no literature search" b.txt && pass "the experiment's warning goes once its gap has been searched" || { grep "E002\|ERROR" b.txt; fail "the gate after a search"; }
python3 tools/mesh.py agenda > a.txt; grep -q "^Searched, no answer found" a.txt && grep -q "^- G003 \[gap, confirmed, normal\].*— waited on by E002 — searched $D: no answer found$" a.txt && grep -q "^- E002 .*— its question (G003) was searched, the latest on $D: no answer found$" a.txt && grep -q "^Experiments not yet run, on questions nobody has searched (1)" a.txt && pass "agenda moves the gap and its experiment to searched, no answer found" || { cat a.txt; fail "agenda after a search"; }
python3 tools/mesh.py outside add H001 nothing --where "PubMed" --query "reversible swelling imprinted film cooling" > /dev/null
python3 tools/mesh.py build > b.txt 2>&1; ! grep -q "E003: proposed, with no literature search" b.txt && pass "an outside check of the hypothesis counts for the experiment that tests it; the tension it only addresses is not asked for" || { grep E003 b.txt; fail "the gate through an outside record"; }
python3 tools/mesh.py prior-art add G003 partly --routes forward --where "OpenAlex" > r.txt 2>&1 && fail "a partial answer was recorded with nothing found" || { grep -q "name what was found with --found" r.txt && pass "an answer needs what was found" || { cat r.txt; fail "the --found rule"; }; }
python3 tools/mesh.py prior-art add G003 answered --routes forward --where "OpenAlex" --found "10.5555/fwd.2026" --note "measures thickness in methanol by ellipsometry" > r.txt
grep -q "^G003: Search log written, searched:: $D, status confirmed -> fillable$" r.txt && grep -q "^  queue: " r.txt && grep -q "E002 waits on this question: record there what the search changes" r.txt && pass "a search that finds an answer makes the gap fillable, queues the work and names the experiment that waits" || { cat r.txt; fail "prior-art add answered"; }
ls references/ | grep -q . && grep -rq "suggested_by::.*prior-art G003" references/ && pass "the work found is on the reading queue with the question as its reason" || { ls references; fail "the queue from prior-art"; }
python3 tools/mesh.py build > b.txt 2>&1; grep -q "^warn *E002: a search of G003 on $D found work to read, which may already answer its question\. Read it" b.txt && pass "check then tells the experiment to read what was found before going further" || { grep E002 b.txt; fail "the gate after an answer"; }
python3 - <<EOF
import glob, io
p = glob.glob("experiments/E002-*.md")[0]; s = io.open(p, encoding="utf-8").read()
io.open(p, "w", encoding="utf-8", newline="\n").write(s.rstrip("\n") + "\n- reviewed:: $D G003 — the work found measures methanol; the design moves to a fourth solvent\n")
EOF
python3 tools/mesh.py build > b.txt 2>&1; ! grep -q "E002: a search of G003" b.txt && pass "and is satisfied by a reviewed:: line saying what the search changed" || { grep E002 b.txt; fail "the gate cleared by a review"; }
OLD=$(python3 -c "import datetime; print(datetime.date.today() - datetime.timedelta(days=400))")
python3 - <<EOF
import glob, io
for p in ["ledger/outside.md"] + glob.glob("gaps/G003-*.md"):
    s = io.open(p, encoding="utf-8").read()
    s = s.replace("- $D | G003 |", "- $OLD | G003 |").replace("- searched:: $D", "- searched:: $OLD")
    io.open(p, "w", encoding="utf-8", newline="\n").write(s)
EOF
python3 tools/mesh.py agenda --due > a.txt; grep -q "^Searched too long ago (1)" a.txt && grep -q "^- G003 .*— last searched $OLD, over 180 days ago$" a.txt && grep -q "^- E002 .*it stands on G003 (last searched $OLD, over 180 days ago)$" a.txt && ! grep -q "^Searched, no answer found" a.txt && pass "a search older than the limit for its priority is stale: the gap and its experiment are due again, and --due lists only what is due" || { cat a.txt; fail "staleness"; }
python3 tools/mesh.py help | grep -q "^agenda \[--due\] \[--all\]" && python3 tools/mesh.py help | grep -q "^prior-art <id> \[--search\]" && pass "help lists agenda and prior-art" || fail "help"

# 1.38.0: what a card already settles is written by split, and neighbours says each thing once (issue #89, tokens per paper)
cp -r "$ROOT/demo-vault" "$T/tk"; cd "$T/tk"; cp "$MESH" tools/mesh.py; D=$(date +%F)
python3 tools/mesh.py build > /dev/null
cat > tk.md <<'TK'
Conditions every card in this batch may take with "- when:: default":
- when:: [[solvent]] = [[water]]
- when:: [[temperature]] = 25 degC

=== P001-012-thickness-rises-late-in-heating
---
type: observation
status: measured
---
# The film thickens late in heating

The [[film-thickness|thickness]] of the [[imprinted-polymer-film|film]] rose by 18% between 25 and 45 °C.

## Codes
- value:: [[film-thickness]] = 18 % increase at the end of heating
- when:: default
- when:: [[temperature]] = 30 to 45 degC
- concepts:: [[imprinted-polymer-film]]
- missing:: method — the paper gives no method for the thickness measurement
- anchor:: b0004, F1a, p1
- loc:: "Film thickness increased by 18%"

=== P001-013-cured-for-twelve-hours
---
type: method
status: reported
---
# Films were cured for twelve hours

Films were spin coated and cured for 12 h.

**Basis:** the authors' description of film preparation.

## Codes
- when:: default
- concepts:: [[imprinted-polymer-film]]
- loc:: "cured for 12 h"

=== P001-014-a-phrase-in-several-paragraphs
---
type: claim
status: asserted
---
# A card whose phrase is in several paragraphs

Binding capacity is discussed.

## Codes
- concepts:: [[imprinted-polymer-film]]
- loc:: "binding capacity"

=== P001-015-a-phrase-in-no-paragraph
---
type: claim
status: asserted
---
# A card whose phrase is nowhere

Nothing.

## Codes
- concepts:: [[imprinted-polymer-film]]
- loc:: "this phrase is not in the paper at all"

=== P001-016-written-in-full-by-hand
---
type: limitation
status: asserted
updated: 2021-05-05
---
# Organic solvents were left for later work

The authors did not test organic solvents.

**Source:** Smith & Jones 2021, Discussion, p. 2 · [[P001.pdf#page=2|open page]]

## Codes
- concepts:: [[imprinted-polymer-film]]
- anchor:: [[P001_text#^b0005]]
- loc:: "We did not test organic solvents"
TK
python3 tools/mesh.py split tk.md > tk.txt
A=$(ls sources/P001-*/P001-012-*.md); B=$(ls sources/P001-*/P001-013-*.md); H=$(ls sources/P001-*/P001-016-*.md)
grep -q "^3 cards written; split filled in: " tk.txt && pass "split writes the cards it can complete and says what it filled in" || { cat tk.txt; fail "split fill summary"; }
grep -qx -- "- anchor:: \[\[P001_text#^b0004\]\], F1a, p1" "$A" && pass "a bare paragraph id on anchor:: becomes the link to the paragraph" || { cat "$A"; fail "short anchor"; }
grep -qx -- "- anchor:: \[\[P001_text#^b0003\]\]" "$B" && pass "with no anchor::, the anchor is the one paragraph that holds the loc phrase" || { cat "$B"; fail "anchor from loc"; }
grep -q "^skipped P001-014-.*its loc phrase is in 4 paragraphs (b0002, b0003, b0004, b0005): give '- anchor::'" tk.txt && [ -z "$(ls sources/P001-*/P001-014-* 2>/dev/null)" ] && pass "a phrase in several paragraphs refuses the card and names them" || { cat tk.txt; fail "ambiguous loc"; }
grep -q "^skipped P001-015-.*its loc phrase is in no paragraph of P001's text" tk.txt && [ -z "$(ls sources/P001-*/P001-015-* 2>/dev/null)" ] && pass "a phrase in no paragraph refuses the card" || { cat tk.txt; fail "loc not found"; }
grep -qx -- "- when:: \[\[solvent\]\] = \[\[water\]\]" "$A" && grep -qx -- "- when:: \[\[temperature\]\] = 30 to 45 degC" "$A" && ! grep -q "= 25 degC" "$A" && ! grep -q "when:: default" "$A" \
  && pass "when:: default takes the batch's conditions, less a variable the card gives itself" || { cat "$A"; fail "when default"; }
grep -qx -- "- when:: \[\[temperature\]\] = 25 degC" "$B" && grep -qx -- "- when:: \[\[solvent\]\] = \[\[water\]\]" "$B" && pass "a card with only when:: default takes every default" || { cat "$B"; fail "when default all"; }
grep -qx -- "\*\*Source:\*\* Smith & Jones 2021, Fig. 1a, p. 1 · \[\[P001.pdf#page=1|open page\]\]" "$A" && pass "a card with no Source line gets one from its anchors: who, year, figure, page and the page link" || { cat "$A"; fail "source line"; }
[ "$(grep -n "^\*\*Basis:\*\*" "$B" | cut -d: -f1)" = "$(( $(grep -n "^\*\*Source:\*\* Smith & Jones 2021, p. 1 · " "$B" | cut -d: -f1) - 1 ))" ] && pass "the Source line goes under the Basis line" || { cat "$B"; fail "source line place"; }
grep -qx "updated: $D" "$A" && grep -qx "updated: $D" "$B" && pass "a card with no date gets today's" || { cat "$A"; fail "date"; }
grep -qx -- "\*\*Source:\*\* Smith & Jones 2021, Discussion, p. 2 · \[\[P001.pdf#page=2|open page\]\]" "$H" && [ "$(grep -c "^\*\*Source:" "$H")" = 1 ] && grep -qx "updated: 2021-05-05" "$H" && grep -qx -- "- anchor:: \[\[P001_text#^b0005\]\]" "$H" \
  && pass "a card written in full is left as its author wrote it" || { cat "$H"; fail "full card untouched"; }
printf '=== P001-017-no-defaults-in-this-batch\n---\ntype: claim\nstatus: asserted\n---\n# No defaults in this batch\n\nText.\n\n## Codes\n- when:: default\n- anchor:: b0004\n' > tk2.md
python3 tools/mesh.py split tk2.md > tk2.txt
grep -q "^0 cards written" tk2.txt && grep -q "says '- when:: default', but the batch gives no '- when::' line" tk2.txt && pass "when:: default with no defaults set refuses the card" || { cat tk2.txt; fail "no defaults"; }
env -u BRAIN_MESH_NO_MARK python3 tools/mesh.py build > /dev/null; python3 tools/mesh.py check P001 > tkc.txt || true  # drawn on the PDF: this block sets BRAIN_MESH_NO_MARK, and an integrated paper with cards never drawn is an error (2.3.12)
grep -q "check: 0 errors" tkc.txt && ! grep -q "P001-01[236].*\(anchor\|loc phrase\|no link to the PDF\|updated\)" tkc.txt && pass "the cards split completed build and check clean" || { cat tkc.txt; fail "filled cards check"; }
python3 tools/mesh.py neighbours P001 > nb.txt
[ "$(grep -c "Calls: " nb.txt)" = 1 ] && grep -q "^Each line: score, call, card, .*LINK = another source: link with a reason" nb.txt && ! grep -q "OTHER SOURCE\|^ *-> " nb.txt && pass "neighbours says what each call asks once, at the top" || { head -5 nb.txt; fail "neighbours legend"; }
[ "$(grep -c -E "^   [0-9]\.[0-9]{2} (LINK|PAGE|DUP) " nb.txt)" = "$(tail -1 nb.txt | cut -d' ' -f1)" ] && grep -q -E "^   [0-9]\.[0-9]{2} (LINK|PAGE|linked) [A-Z][0-9]{3}(-[0-9]{3})? \[[a-z]+\] .* · [a-z]" nb.txt \
  && pass "one line for each candidate: score, call, card, shared concepts; the count at the end is the lines that ask for a judgement" || { tail -3 nb.txt; fail "neighbours lines"; }
K=$(grep -o -E "(LINK|PAGE|linked) K001 \[finding\]" nb.txt | wc -l); [ "$K" = 1 ] && grep -q -E " K001 \(above\) · " nb.txt && pass "a candidate's title is printed the first time it is listed, then '(above)'" || { grep K001 nb.txt; fail "neighbours above"; }
python3 tools/mesh.py neighbours P001-004 > nb1.txt; ! grep -q "(above)" nb1.txt && grep -q "K001 \[finding\]" nb1.txt && pass "neighbours of a single card shows every title" || { cat nb1.txt; fail "neighbours one card"; }
python3 tools/mesh.py help > hp.txt; grep -q "^split <batch.md> .*it writes the anchor links, the Source line, default conditions and the date" hp.txt && pass "help says what split fills in" || fail "help split"
printf '=== P001-018-figure-on-another-page\n---\ntype: observation\nstatus: measured\n---\n# A figure printed a page before its passage\n\nText.\n\n## Codes\n- concepts:: [[imprinted-polymer-film]]\n- anchor:: b0005, F1a, p1\n' > tk3.md
python3 tools/mesh.py split tk3.md > tk3.txt; F18=$(ls sources/P001-*/P001-018-*.md)
grep -qx -- "\*\*Source:\*\* Smith & Jones 2021, text p. 2; Fig. 1a, p. 1 · \[\[P001.pdf#page=2|open page\]\]" "$F18" \
  && pass "a figure on another page than its passage: the Source line names both pages, never the label beside the wrong one (#144)" || { cat tk3.txt "$F18"; fail "source line figure page"; }

# 102. a removed id is never handed out again: id, cite and experiment new allocate above ledger/removed.md (issue #102)
cp -r "$ROOT/demo-vault" "$T/rid"; cd "$T/rid"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*); printf '# P001 reference list

## 1
- authors:: Novak, P.
- year:: 2005
- title:: Thermal response of imprinted films
- journal:: Eur. Polym. J.
- volume:: 41
- pages:: 230--238
- kind:: article
- cited_at:: b0004

## 2
- authors:: Lee, K.; Park, J.
- year:: 2015
- title:: Swelling of hydrogel films in water
- journal:: J. Appl. Polym. Sci.
- volume:: 98
- pages:: 101--109
- kind:: article
- cited_at:: b0004
' > $S1/P001_refs.md
python3 tools/mesh.py cite P001 > c0.txt 2>&1 || { cat c0.txt; fail "cite P001"; }
TOP=$(ls references/ | grep -o "^R[0-9]*" | sort | tail -1); NEXT=$(printf "R%04d" $((10#${TOP#R} + 1)))
python3 tools/mesh.py remove "$TOP" --force --why "made by mistake" > rm.txt 2>&1 || { cat rm.txt; fail "remove a reference card"; }
[ "$(python3 tools/mesh.py id R)" = "$NEXT" ] && pass "id R gives the number above a removed reference card" || fail "id R reused a removed id"
python3 tools/mesh.py cite P001 > c.txt 2>&1
if ls references/ | grep -q "^$TOP-"; then cat c.txt; fail "cite reused the removed id $TOP (issue #102)"; fi
ls references/ | grep -q "^$NEXT-" && pass "cite makes the card again above the removed id, never under it" || { ls references; cat c.txt; fail "cite after remove"; }
python3 tools/mesh.py experiment new "Does heat swell the film?" > e1.txt 2>&1 || { cat e1.txt; fail "experiment new"; }
E1=$(ls experiments/ | grep -o "^E[0-9]*" | sort | tail -1); E2=$(printf "E%03d" $((10#${E1#E} + 1)))
python3 tools/mesh.py remove "$E1" --force --why "made by mistake" > /dev/null 2>&1
python3 tools/mesh.py experiment new "Does cooling reverse it?" > e2.txt 2>&1 || { cat e2.txt; fail "experiment new after remove"; }
if ls experiments/ | grep -q "^$E1-"; then ls experiments; fail "experiment new reused the removed id $E1"; fi
ls experiments/ | grep -q "^$E2-" && pass "experiment new takes the number above a removed experiment, not the lowest gap" || { ls experiments; cat e2.txt; fail "experiment id"; }

# 101. a handed-over contradiction is taken only from a bullet that starts with its cards and does not deny being one (issue #101)
cp -r "$ROOT/demo-vault" "$T/hv"; cd "$T/hv"; cp "$MESH" tools/mesh.py
P=$(ls -d sources/P001-*); E3=$(basename "$P"/P001-003-*.md .md); E4=$(basename "$P"/P001-004-*.md .md); Q=$(ls -d sources/P002-*); F3=$(basename "$Q"/P002-003-*.md .md)
mkdir -p contradictions; N0=$(ls contradictions/ | wc -l)
cat > "$P/P001_progress.md" <<NOTE
# P001 progress

## Contradictions
- \`contradictions P001\` lists 3 possible pairs and none is real.
- Two **internal** inconsistencies of the paper are carded as oddities: [[$E3]] and [[$E4]] (one compound under two names).
- One statement in the brain misreads this paper: [[$F3]] reads it loosely, and [[$E4]] now qualifies it. Not a contradiction to log, the review is loose.
- [[$E3]] ~ [[$E4]] — the two temperatures of one paper disagree
- [[$E4]] ~ [[$F3]] — not a contradiction: the solvents differ
- [[$E4]] ~ [[$F3]] — Capacity collapses at 45 degrees in water but holds in acetonitrile
NOTE
python3 tools/mesh.py handover P001 --apply > hv.txt 2>&1 || { cat hv.txt; fail "handover with prose under Contradictions"; }
[ "$(ls contradictions/ | wc -l)" = "$((N0 + 1))" ] && ls contradictions/ | grep -q "capacity-collapses" && pass "only the bullet in the form [[A]] ~ [[B]] — clash is logged as a contradiction" || { ls contradictions; cat hv.txt; fail "prose bullets logged as contradictions (issue #101)"; }
grep -q "not in the form" hv.txt && grep -q "says it is not a contradiction" hv.txt && grep -q "every card is from one source" hv.txt && pass "prose, a denial and an inconsistency inside one paper are reported as unreadable, with why" || { cat hv.txt; fail "unreadable reasons"; }
cd "$ROOT"

# 104. a PDF whose subset fonts carry no ToUnicode and no /Differences reads as glyph codes: fall back, never anchor that
OUT=$(MESH_DIR="$ROOT/tools" python3 - <<'PY'
import os, sys
sys.path.insert(0, os.environ["MESH_DIR"])
import mesh
# control characters are what an unmapped subset font yields; a sound page has none outside whitespace
print("ciphered", mesh.unreadable_text_layer([["".join(chr(i) for i in range(1, 25))]]))
print("sound", mesh.unreadable_text_layer([["Odds and Trends: Recent Developments in the Chemistry of Odorants", "Philip Kraft, Jerzy A. Bajgrowicz"]]))
print("empty", mesh.unreadable_text_layer([[]]))
print("whitespace", mesh.unreadable_text_layer([["a" + chr(9) + "b" + chr(10) + "c" + chr(13) + chr(10) + "d" + chr(12)]]))
PY
)
echo "$OUT" | grep -q "^ciphered True$" && pass "a text layer of glyph codes is reported unreadable" || { echo "$OUT"; fail "ciphered layer"; }
echo "$OUT" | grep -q "^sound False$" && pass "a readable text layer is left alone" || { echo "$OUT"; fail "sound layer"; }
echo "$OUT" | grep -q "^empty False$" && pass "an empty text layer is not called unreadable" || { echo "$OUT"; fail "empty layer"; }
echo "$OUT" | grep -q "^whitespace False$" && pass "whitespace controls do not count towards the cipher test" || { echo "$OUT"; fail "whitespace"; }
grep -q "its subset fonts say nowhere what their codes stand for" "$MESH" && pass "the message when no extractor can read such a file names the cause, not a missing library" || fail "104 message"

# 106. a text layer ciphered onto printable characters is weak, not unreadable: try the others, keep what reads better
OUT=$(MESH_DIR="$ROOT/tools" python3 - <<'PY'
import os, sys
sys.path.insert(0, os.environ["MESH_DIR"])
import mesh
# the Kraft 2000 case of issue #106: PyMuPDF returns printable junk, so #104s control-character test says nothing
junk = ["  !  ( # )* !  : 5 # 4 :; <;-& = ! " * 40, "B C , D C 1 5 ? 4 C C E (F E! CG E ( 8 .0HH CG )9 ? * (#& " * 40]
prose = ["Odds and Trends: Recent Developments in the Chemistry of Odorants, by Philip Kraft and Jerzy Bajgrowicz. " * 12,
         "Fragrance chemistry is one of the few domains in which chemists can experience structure activity relations. " * 12]
print("junk unreadable", mesh.unreadable_text_layer([junk]))
print("junk weak", mesh.weak_text_layer([junk]))
print("prose weak", mesh.weak_text_layer([prose]))
print("short weak", mesh.weak_text_layer([["! ? # % & *"]]))
print("better", mesh.letter_share([prose]) > mesh.letter_share([junk]))
PY
)
echo "$OUT" | grep -q "^junk unreadable False$" && pass "a cipher onto printable characters is not caught by the control-character test" || { echo "$OUT"; fail "106 unreadable"; }
echo "$OUT" | grep -q "^junk weak True$" && pass "a cipher onto printable characters is reported weak" || { echo "$OUT"; fail "106 weak"; }
echo "$OUT" | grep -q "^prose weak False$" && pass "a page of prose is not reported weak" || { echo "$OUT"; fail "106 prose"; }
echo "$OUT" | grep -q "^short weak False$" && pass "too little text to judge is not reported weak" || { echo "$OUT"; fail "106 short"; }
echo "$OUT" | grep -q "^better True$" && pass "letter share ranks the readable text above the ciphered one" || { echo "$OUT"; fail "106 share"; }
grep -q "weak = pages" "$MESH" && pass "pdf_pages keeps a weak layer and goes on to the other extractors" || fail "106 fallback"
grep -q "the others were tried and read it no" "$MESH" && pass "the warning says the other extractors were tried" || fail "106 warning"

# 120. a value in scientific notation is one number, in a data file and in prose (issue #120)
cp -r "$ROOT/demo-vault" "$T/sci"; cd "$T/sci"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
printf 'mutant,alpha,pval\nF32A,5.9,2.56E-08\nK81A,2.9,1.4e-3\n' > "$S1/P001-ST9.csv"
printf -- '---\ntype: observation\nstatus: measured\nupdated: 2026-12-07\n---\n# A p-value in scientific notation\n\nThe [[binding-capacity]] of the mutant, 2.56e-08. **Source:** Table S9.\n\n## Codes\n- id:: P001-120\n- value:: [[binding-capacity]] = 2.56e-08\n- when:: [[temperature]] = 25 degC\n- anchor:: SI-T9\n- loc:: "pval"\n- concepts:: [[binding-capacity]]\n- missing:: method — a test card with no method card\n' > "$S1/P001-120-a-value-in-scientific-notation.md"
(python3 tools/mesh.py check || true) > sci.txt 2>&1
! grep -q "P001-120: value" sci.txt && pass "a value written 2.56e-08 is found in a .csv cell written 2.56E-08 (issue #120)" || { grep "P001-120" sci.txt; fail "scientific notation in a data file"; }
sed -i 's/= 2\.56e-08$/= 2.56e-09/' "$S1/P001-120-a-value-in-scientific-notation.md"
(python3 tools/mesh.py check || true) > sci2.txt 2>&1
grep -q "P001-120: value 2.56e-09 not found in the anchored source" sci2.txt && pass "a value in scientific notation that the file does not hold still warns" || { grep "P001-120" sci2.txt; fail "wrong value in scientific notation"; }
OUT=$(MESH_DIR="$ROOT/tools" python3 - <<'SCINUM'
import os, re, sys
sys.path.insert(0, os.environ["MESH_DIR"])
import mesh
print("prose", re.findall(mesh.NUMBER_IN_TEXT, "p = 2.56E-08, and 1.4e-3, at 25 degC"))
print("article", re.findall(mesh.NUMBER_IN_TEXT, "Curr. Biol. 33, 1523-1534.e4"))
SCINUM
)
echo "$OUT" | grep -q "^prose \['2.56E-08', '1.4e-3', '25'\]$" && pass "the same number pattern reads an exponent in prose, where a page's values are checked" || { echo "$OUT"; fail "prose exponent"; }
echo "$OUT" | grep -q "^article \['33', '1523', '1534', '4'\]$" && pass "a Cell Press article number such as 1534.e4 is not read as an exponent" || { echo "$OUT"; fail "article number"; }
cd "$ROOT"

# 1.39.0: who set a priority. The user's word and the citation indexer's judgement are told apart on the card, in the
# reading queue, in health, MAP and literature; and an index entry waits for its source's cards before health asks to clear it
rm -rf "$T/ps"; cp -r "$ROOT/demo-vault" "$T/ps"; cd "$T/ps"; cp "$MESH" tools/mesh.py; mkdir -p references
mkref() {  # id slug status title [one more Codes line]
cat > "references/$1-$2.md" <<REF
---
type: reference
status: $3
updated: 2026-11-23
---
# Doe & Roe (2020) $4

## Abstract

$4, measured in water.

## What it claims
- $4 ([[binding-capacity]])

## Notes

## Codes
- id:: $1
- authors:: Doe, J.; Roe, R.
- year:: 2020
- title:: $4
- journal:: J. Test
- kind:: article
- concepts:: [[binding-capacity]]
- indexed:: 2026-11-23 — abstract from the publisher's page
- cited_by:: [[P001-smith-2021-temperature-binding-water]] ref 1 — b0001
${5:-}
REF
}
mkref R0801 doe-2020-a-measured-isotherm not-held "A measured isotherm"
mkref R0802 doe-2020-a-second-isotherm not-held "A second isotherm"
mkref R0803 doe-2020-a-third-isotherm not-held "A third isotherm"
mkref R0804 doe-2020-a-fourth-isotherm not-held "A fourth isotherm"
python3 tools/mesh.py build > /dev/null 2>&1
python3 tools/mesh.py priority R0801 high "the user wants this read first" > /dev/null
python3 tools/mesh.py priority R0802 high "would test K001: the abstract reports a capacity at 45 degrees" --indexer > p.txt
grep -q "^- prioritised:: [0-9-]* high (you) — the user wants this read first$" references/R0801-*.md && grep -q "^- prioritised:: [0-9-]* high (indexer) — would test K001" references/R0802-*.md && grep -q "the indexer's judgement" p.txt && pass "priority records who set it: (you) by default, (indexer) with --indexer" || { grep prioritised references/R080*.md; cat p.txt; fail "setter on the card"; }
python3 tools/mesh.py priority P001 high "the founding study" --indexer > p.txt 2>&1 && fail "the indexer set a source's priority" || { grep -q "only a cited work's priority is the indexer's" p.txt && ! grep -q "^priority:" sources/P001-*/P001-smith-*.md && pass "--indexer is refused on anything but a cited work" || { cat p.txt; fail "indexer refusal"; }; }
sed -i 's/^status: not-held$/status: not-held\npriority: high/' references/R0803-*.md references/R0804-*.md
sed -i 's/^- id:: R0803$/- id:: R0803\n- prioritised:: 2026-11-30 high — a result others argue with/' references/R0803-*.md
python3 tools/mesh.py build > b.txt 2>&1; q=ledger/reading-queue.md
grep -q "^- prioritised:: .* high — set without a reason (in Obsidian or by hand)" references/R0804-*.md && pass "a priority set by hand in Obsidian is recorded, and is the user's" || fail "hand-set reference priority"
mine=$(sed -n '/^### Marked high by you/,/^### /p' $q); judged=$(sed -n '/^### Set high, not recorded as yours/,/^### ★/p' $q)
echo "$mine" | grep -q "R0801-" && echo "$mine" | grep -q "R0804-" && ! echo "$mine" | grep -q "R0802-\|R0803-" && pass "the 'Marked high by you' tier holds only what the user set" || { cat $q; fail "mine tier"; }
echo "$judged" | grep -q "R0802-.* · high by the indexer: would test K001" && echo "$judged" | grep -q "R0803-.* · high setter not recorded: a result others argue with" && pass "the indexer's highs have their own tier, each with its reason; an older line is not called the user's" || { cat $q; fail "judged tier"; }
echo "$judged" | grep -q "^_1 of these were set before 1.39.0, which did not record who set a priority, so any of them may be yours" && [ "$(echo "$judged" | grep -n 'R0802-' | cut -d: -f1)" -lt "$(echo "$judged" | grep -n 'R0803-' | cut -d: -f1)" ] && pass "the tier counts the older lines, and lists a recorded judgement first" || { echo "$judged"; fail "judged heading"; }
python3 tools/mesh.py literature > lit.txt 2>&1
grep -q "Cited works set high priority (4: 2 by you, 1 by the indexer, 1 setter not recorded)" lit.txt && grep -q "R0802 .*\[by the indexer\]" lit.txt && pass "literature says who set each high work" || { grep -A12 "set high" lit.txt; fail "literature setters"; }
python3 tools/mesh.py health > hl.txt
sed -n '/^## Focus/,/^## Priority hygiene/p' hl.txt > fo.txt
grep -q "R0801" fo.txt && ! grep -q "R0802\|R0803" fo.txt && grep -q "Not recorded as yours: 2 set high (1 by the citation indexer; 1 before 1.39.0 recorded who sets a priority)" fo.txt && pass "health's focus is the user's; the indexer's highs are counted apart" || { cat fo.txt; fail "health focus"; }
grep "^\*\*Focus\*\*" MAP.md | grep -q "R0801" && ! grep "^\*\*Focus\*\*" MAP.md | grep -q "R0802" && grep -q "Set high but not recorded as yours: 2 cited works" MAP.md && pass "MAP's focus names only what the user set" || { grep "Focus" MAP.md; fail "MAP focus"; }
sed -i 's/^type: concept$/type: concept\npriority: high/' concepts/swelling.md && sed -i 's/^- kind:: /- prioritised:: 2026-12-01 high (indexer) — the indexer thought so\n- kind:: /' concepts/swelling.md
(python3 tools/mesh.py check || true) | grep -q "swelling: its last 'prioritised::' line says the indexer set it, but only a cited work's priority is the indexer's" && pass "check flags an indexer's priority on a card that is the user's to rank" || { grep prioritised concepts/swelling.md; fail "indexer off a reference"; }
mkdir -p sources/P004-doe-2020-a-registered-paper
cat > sources/P004-doe-2020-a-registered-paper/P004-doe-2020-a-registered-paper.md <<'SRC'
---
type: source
status: registered
updated: 2026-11-23
---
# Doe & Roe (2020) A registered paper

**Citation.** J. Doe, R. Roe. *J. Test* 1, 1–2 (2020).

## Codes
- id:: P004
SRC
mkref R0805 doe-2020-a-paper-read-in-full held "A paper read in full" "- held:: [[P002-garcia-2023-binding-retained-acetonitrile]]"
mkref R0806 doe-2020-a-paper-only-registered held "A paper only registered" "- held:: [[P004-doe-2020-a-registered-paper]]"
python3 tools/mesh.py health > hl.txt 2>&1
sed -n '/^## Citation-index entries whose work has since been read/,/^$/p' hl.txt > ci.txt
grep -q "R0805 .*read as P002" ci.txt && ! grep -q "R0806" ci.txt && grep -q "Not yet: 1 more are held by sources with no evidence cards (P004); keep their index" ci.txt && pass "health asks to clear an index only once a source holding the work has cards" || { cat ci.txt; fail "index entry waiting for cards"; }
cd "$ROOT"

unset BRAIN_MESH_FIXTURES BRAIN_MESH_NO_MARK

# issue #122: a reference list bound in from the preceding article, before the paper's text, is not the paper's reference list
cp -r "$ROOT/demo-vault" "$T/pa"; cd "$T/pa"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
python3 - $S1/P001_text.md <<'PY'
import sys
p = sys.argv[1]; s = open(p, encoding="utf-8").read(); i = s.index("## Page 1") + len("## Page 1") + 2
pre = "References and Notes ^b0290\n\n1. A. Author, J. Organomet. Chem. 12, 34 (1973). 2. B. Writer, Inorg. Chem. 5, 6 (1972). ^b0291\n\n"
open(p, "w", encoding="utf-8").write(s[:i] + pre + s[i:])
PY
printf '\nReferences and Notes ^b0300\n\n1. Lee, K. & Park, J. Hydrogel swelling scales with temperature. J. Appl. Polym. Sci. 98, 101-109 (2015). ^b0301\n' >> $S1/P001_text.md
python3 tools/mesh.py scan P001 > s.txt 2>&1
grep -q "^P001: 9 concepts named in the text" s.txt && pass "the scan reads a paper whose PDF opens with the preceding article's reference list (issue #122)" || { head -3 s.txt; fail "a bound-in reference list hid the paper from the scan"; }
# issues #127 and #128: two parts of one series in one list keep a card each; an entry marked kind:: note is not a cited work
cp -r "$ROOT/demo-vault" "$T/sp"; cd "$T/sp"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
python3 - $S1/P001_refs.md <<'PY'
import sys
P2 = "- authors:: Spreitzer, H.; Pichler, A.\n- year:: 1999\n- title:: Synthesis and odor of chiral partial structures of vetivone, Part 2\n- journal:: Chirality\n- volume:: 11\n- pages:: 133--138\n- doi:: 10.1000/part.two\n- kind:: article\n"
P1 = "- authors:: Spreitzer, H.; Pichler, A.\n- year:: 1999\n- title:: Synthesis and odor of chiral partial structures of vetivone. I.\n- journal:: Chirality\n- volume:: 11\n- pages:: 14--20\n- doi:: 10.1000/part.one\n- kind:: article\n"
NOTE = "- raw:: Combinatorial olfactophores seem to us a logical consequence of the receptor code.\n- year:: 1999\n"
open(sys.argv[1], "w", encoding="utf-8").write("# P001 reference list\n\n## 1\n- raw:: H. Spreitzer et al., Chirality 1999, 11, 133.\n- year:: 1999\n- kind:: misc\n- cited_at:: b0001\n\n## 2\n" + P2 + "- cited_at:: b0002\n\n## 3\n" + NOTE + "- kind:: misc\n- cited_at:: b0003\n")
open(sys.argv[1] + ".fixed", "w", encoding="utf-8").write("# P001 reference list\n\n## 1\n" + P2 + "- cited_at:: b0001\n\n## 2\n" + P1 + "- cited_at:: b0002\n\n## 3\n" + NOTE + "- kind:: note\n- cited_at:: b0003\n")
PY
python3 tools/mesh.py cite P001 > /dev/null; mv $S1/P001_refs.md.fixed $S1/P001_refs.md; python3 tools/mesh.py cite P001 --update > c.txt 2>&1
A=$(grep -l "^- doi:: 10.1000/part.two" references/R*.md); B=$(grep -l "^- doi:: 10.1000/part.one" references/R*.md)
[ -n "$A" ] && [ -n "$B" ] && [ "$A" != "$B" ] && grep -q "^- cited_by:: \[\[P001\]\] ref 1 " $A && grep -q "^- cited_by:: \[\[P001\]\] ref 2 " $B && ! grep -q "ref 2 " $A && pass "cite --update keeps two parts of one series on a card each, each with its own citation (issue #127)" || { cat c.txt; grep -H "doi::\|cited_by::\|retired::" references/R*.md; fail "series parts"; }
N=$(grep -l "Combinatorial olfactophores" references/R*.md); grep -q "^- retired:: not a cited work" $N && ! grep -q "^- cited_by::" $N && pass "an entry marked kind:: note is not a cited work, and a card made for it before is retired (issue #128)" || { cat c.txt; cat $N; fail "note entry"; }
rm -f references/R*.md; python3 tools/mesh.py cite P001 > c.txt 2>&1
[ "$(grep -l '^- doi:: 10.1000/part' references/R*.md | wc -l)" = 2 ] && ! grep -lq "Combinatorial olfactophores" references/R*.md && grep -q "1 notes skipped" c.txt && pass "a first cite gives each part of a series its own card and makes none for a note (issues #127, #128)" || { cat c.txt; ls references; fail "first cite parts"; }

# issues #130 and #131: a hub fact that names its cards inside the fact writes plain cites:: reasons; a contradiction's clash stops before a later sentence about other cards
cp -r "$ROOT/demo-vault" "$T/hx"; cd "$T/hx"; cp "$MESH" tools/mesh.py
printf -- '# P001 reference list

## 1
- raw:: K. Lee, J. Park, J. Appl. Polym. Sci. 98, 101-109 (2015).
- authors:: Lee, K.; Park, J.
- year:: 2015
- title:: Hydrogel swelling scales with temperature
- kind:: article
- cited_at:: b0001
' > $(ls -d sources/P001*)/P001_refs.md
python3 tools/mesh.py cite P001 > /dev/null 2>&1; R1=$(basename $(grep -l "cited_by:: \[\[P001" references/R*.md | head -1) .md)
P=$(ls -d sources/P001-*); E5=$(basename "$P"/P001-005-*.md .md); E3=$(basename "$P"/P001-003-*.md .md); E4=$(basename "$P"/P001-004-*.md .md); Q=$(ls -d sources/P002-*); F3=$(basename "$Q"/P002-003-*.md .md)
sed -i "s/^- id:: P001-005$/- id:: P001-005\\n- cites:: [[$R1]] — the work behind it/" "$P/$E5.md"
mkdir -p contradictions
cat > "$P/P001_progress.md" <<NOTE
# P001 progress

## Hub facts
- [[swelling]]: films thicken by 18 percent in water at 45 degrees ([[$E5]]); see ![[P001-F1.webp]]

## Contradictions
- [[$E4]] contradicts [[$F3]]: Capacity collapses at 45 degrees in water but holds in acetonitrile. Across sources, [[$E3]] also qualifies [[$F3]] (a looser reading); the merge may judge.
NOTE
python3 tools/mesh.py handover P001 --apply > hx.txt 2>&1
grep -q "^- cites:: \[\[${R1:0:5}\]\] — Films thicken by 18 percent in water at 45 degrees (P001-005); see$" concepts/swelling.md && ! grep "^- cites::" concepts/swelling.md | grep -q "\[\[P001-005" && pass "a cites:: reason handover writes on a hub links nothing but its target (issue #130)" || { cat hx.txt; grep -n "cites::" concepts/swelling.md; fail "hub cites reason"; }
python3 tools/mesh.py check > hk.txt 2>&1; ! grep -q "'cites::' links a reference card" hk.txt && pass "check passes the hub once handover has written it (issue #130)" || { grep "cites::" hk.txt | head -3; fail "check after handover"; }
V=$(ls contradictions/*capacity-collapses*.md); grep -q "^# Capacity collapses at 45 degrees in water but holds in acetonitrile.$" $V && ! grep -q "merge may judge" $V && ! grep -q "^- sides:: \[\[P001-003" $V && pass "a contradiction's clash stops before a later sentence about other cards (issue #131)" || { cat hx.txt; cat $V; fail "clash cut"; }
cd "$ROOT"

# issue #134: cite refuses a run-on entry heading; cite --update stops on a shifted list and never retires another work into an entry's card
cp -r "$ROOT/demo-vault" "$T/sh"; cd "$T/sh"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
python3 - <<'PY'
import glob
rows = [("Adams, A.", 2001, "Alpha"), ("Baker, B.", 2002, "Beta"), ("Clark, C.", 2003, "Gamma"), ("Dixon, D.", 2004, "Delta"), ("Evans, E.", 2005, "Epsilon")]
f = glob.glob("sources/P001*")[0] + "/P001_refs.md"
open(f, "w", encoding="utf-8").write("# P001 reference list\n" + "".join(f"\n## {i}\n- raw:: {a} {t}. J. Test {i}, {i}0 ({y}).\n- authors:: {a}\n- year:: {y}\n- title:: {t}\n- journal:: J. Test\n- volume:: {i}\n- pages:: {i}0\n- kind:: article\n- cited_at:: b0001\n" for i, (a, y, t) in enumerate(rows, 1)))
PY
python3 tools/mesh.py cite P001 > c.txt 2>&1; [ "$(grep -l 'cited_by:: \[\[P001\]\] ref' references/*.md | wc -l)" = 5 ] && pass "setup: five reference cards for five entries" || { cat c.txt; fail "shift setup"; }
cp $S1/P001_refs.md good.md; cp -r references refs0
python3 - <<'PY'
import glob
f = glob.glob("sources/P001*")[0] + "/P001_refs.md"; t = open(f, encoding="utf-8").read()
assert t.count("- cited_at:: b0001\n\n## 3\n") == 1
open(f, "w", encoding="utf-8").write(t.replace("- cited_at:: b0001\n\n## 3\n", "- cited_at:: b0001## 3\n"))  # the heading run onto the line above
PY
python3 tools/mesh.py cite P001 --update > c.txt 2>&1 || true; grep -q "entry headings run onto the line before them" c.txt && diff -rq references refs0 > /dev/null && pass "cite refuses a list with an entry heading run onto the line before it, and writes nothing (issue #134)" || { cat c.txt; grep -n "##" $S1/P001_refs.md || true; diff -rq references refs0 || true; fail "run-on heading"; }
python3 - <<'PY'
import glob, re
f = glob.glob("sources/P001*")[0] + "/P001_refs.md"; t = open("good.md", encoding="utf-8").read()
t = t.replace("## 1\n", "## X\n", 1)
for i in range(2, 6): t = t.replace(f"## {i}\n", f"## {i - 1}\n", 1)  # entries renumbered one too low
t = t.replace("## X\n", "## 5\n", 1)
open(f, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py cite P001 --update > c.txt 2>&1 || true; grep -q "the list is most likely shifted against the cards" c.txt && diff -rq references refs0 > /dev/null && pass "cite --update stops on a shifted list before writing anything (issue #134)" || { cat c.txt; diff -rq references refs0 || true; fail "shift stop"; }
python3 tools/mesh.py cite P001 --update --force > c.txt 2>&1 || true; ! grep -q "^- retired::" references/*.md && grep -q "names another work, so it was kept, not merged" c.txt; R=$?
for a in adams baker clark dixon evans; do grep -q "^- cited_by:: \[\[P001\]\] ref" references/R*-$a-*.md || R=1; done
[ $R = 0 ] && pass "even with --force, cite --update never retires another work into an entry's card (issue #134)" || { cat c.txt; grep -H "retired\|cited_by" references/*.md || true; fail "no merge across works"; }
cp good.md $S1/P001_refs.md; rm -rf references; cp -r refs0 references
sed -i 's/^- authors:: Baker, B.$/- authors:: Baker, B.; Bell, C./' $S1/P001_refs.md; python3 tools/mesh.py cite P001 --update > c.txt 2>&1
grep -q "^# Baker & Bell (2002) Beta$" references/R*-baker-*.md && ! grep -q "shifted" c.txt && pass "cite --update still rewrites a card from a corrected entry of the same work (issue #134)" || { cat c.txt; cat references/R*-baker-*.md || true; fail "ordinary update"; }
cd "$ROOT"

# 1.39.1 and 1.39.2: proposed concepts cannot pile up unseen, and are settled by four rules. The standing line in
# health and at the end of sync; the ceiling that pauses a new paper; the numbered review list, which shows what each
# decision rests on and the outcome the rules give; a parent for every adoption; `under`; the guard on folds
cp -r "$ROOT/demo-vault" "$T/pp"; cd "$T/pp"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*)
python3 tools/mesh.py health > h0.txt 2>&1; [ "$(head -1 h0.txt)" = "Proposals: no proposed concept is waiting for the user." ] && pass "health opens by saying that no proposal waits" || { head -3 h0.txt; fail "health line with no proposals"; }
python3 tools/mesh.py staged > st0.txt 2>&1; grep -q "^no proposed concepts$" st0.txt && grep -q "none" ledger/proposals.md && pass "staged with nothing proposed says so and writes an empty review list" || { cat st0.txt; fail "staged, none"; }
python3 tools/mesh.py propose film-cracking "Cracks that open in a film as it swells and dries." --from P001 > /dev/null
python3 tools/mesh.py propose swellings "Uptake of solvent by a film, in the plural, invented for this test." --from P001 > /dev/null
python3 tools/mesh.py propose cavity-deformation "Cavities change their shape." --from P001 > /dev/null
python3 tools/mesh.py propose cavity-distortion "Cavities lose their shape." --from P002 > /dev/null
python3 tools/mesh.py propose pore-collapse "Pores close as the film dries." > /dev/null
python3 tools/mesh.py propose swelling-ratio "Swollen thickness over dry thickness." --kind variable --unit 1 --from P001 > /dev/null
python3 tools/mesh.py propose thin-layer "A film as a sample, invented for this test." --alias "films" --from P002 > /dev/null
for f in $(grep -l "^- concepts:: " $S1/P001-0*.md | head -3); do sed -i 's/^- concepts:: /- concepts:: [[film-cracking]], /' "$f"; done
F5=$(ls $S1/P001-005-*.md); sed -i 's/^- id:: P001-005$/- id:: P001-005\n- value:: [[swelling-ratio]] = 1.18/' "$F5"; grep -q "^- value:: \[\[swelling-ratio\]\] = 1.18$" "$F5" || fail "setup: the value line was not written"
python3 tools/mesh.py staged > st.txt 2>&1
grep -q "^By the rules: merge 1 into a concept the brain has, adopt 1 as variables and 1 that three or more papers name, file 4 under a parent with no new concept, your call 0\. 6 of the entries to adopt or file have no parent yet" st.txt && pass "the review list sorts the proposals by the four rules and counts those with no parent" || { head -4 st.txt; fail "review list summary"; }
grep -qE '^[0-9]+\. `swelling-ratio` · variable \(1\) · 1 card in 1 source \(P001\) · value or condition lines: 1 · named in the text of 0 sources$' st.txt && grep -q "Adopt as a variable, at low priority: one paper uses it\. NEEDS A PARENT: \`mesh.py staged parent [0-9]* <concept>\`\. Definition: Swollen thickness over dry thickness\." st.txt && pass "rule 1: a proposal that a value line uses is to be adopted as a variable, at low priority when one paper uses it" || { cat st.txt; fail "review: rule 1"; }
grep -qE '^[0-9]+\. `thin-layer` · concept · no card links it yet \(proposed by P002\) · value or condition lines: 0 · named in the text of 3 sources$' st.txt && grep -A1 -E '^[0-9]+\. `thin-layer`' st.txt | grep -q "^   Adopt\. NEEDS A PARENT" && pass "rule 2: a proposal that three sources name in their text is to be adopted" || { cat st.txt; fail "review: rule 2"; }
grep -qE '^[0-9]+\. `film-cracking` · concept · 3 cards in 1 source \(P001\) · value or condition lines: 0 · named in the text of 0 sources$' st.txt && grep -A1 -E '^[0-9]+\. `film-cracking`' st.txt | grep -q "^   No new concept: file its cards under a parent\. NEEDS A PARENT" && pass "rule 3: any other proposal gets no card and is to be filed under a parent" || { cat st.txt; fail "review: rule 3"; }
grep -q "Merge into \[\[swelling\]\] as another of its names\." st.txt && grep -qE 'Note: looks like no\. [0-9]+ `cavity-distortion`: one idea under two names\?' st.txt && pass "a proposal that is an existing concept's name but for its number is a merge, and look-alikes are noted" || { cat st.txt; fail "review: merge and note"; }
grep -q '<!-- numbers: {"next": 8, ' ledger/proposals.md && grep -q '`film-cracking`' ledger/proposals.md && pass "the list is kept, with its numbers, in ledger/proposals.md" || { tail -2 ledger/proposals.md; fail "review list file"; }
python3 tools/mesh.py health > h1.txt 2>&1; head -1 h1.txt > h1a.txt; grep -q "^Proposals waiting for the user: 7 proposed concepts, linked by 4 cards in 1 source\. Show the user the numbered review list" h1a.txt && ! grep -q "CEILING" h1a.txt && pass "health opens with how many proposals wait and how many cards and sources link them" || { cat h1a.txt; fail "health line"; }
num() { grep -oE "^[0-9]+\. \`$1\`" "$2" | cut -d. -f1; }
NF=$(num film-cracking st.txt); NV=$(num swelling-ratio st.txt); NT=$(num thin-layer st.txt); ND=$(num cavity-deformation st.txt); NP=$(num pore-collapse st.txt)
# the guards: no adoption without a parent, no fold that leaves numbers on a non-variable or joins two kinds of thing
python3 tools/mesh.py adopt "$NT" > a0.txt 2>&1 && fail "a concept was adopted with no parent" || { grep -q "every adoption gets a parent link, and 'thin-layer' has none" a0.txt && [ ! -f concepts/thin-layer.md ] && pass "rule 4: adopt refuses a proposal with no parent, naming the three ways on" || { cat a0.txt; fail "adopt without a parent"; }; }
python3 tools/mesh.py adopt "$NT" --broader no-such-concept > a0.txt 2>&1 && fail "a concept was adopted under a parent that does not exist" || { grep -q "the parent 'no-such-concept' is not a concept in the brain" a0.txt && pass "adopt refuses a parent that is not a concept" || { cat a0.txt; fail "adopt, missing parent"; }; }
python3 tools/mesh.py adopt "$NV" into swelling > a0.txt 2>&1 && fail "a variable with values was folded into a concept" || { grep -q "'swelling-ratio' is the variable of 1 value or condition line, and \[\[swelling\]\] is a concept, not a variable: folding would leave numbers on something that is not that quantity" a0.txt && grep -q "^- value:: \[\[swelling-ratio\]\] = 1.18$" "$F5" && pass "a fold is refused when values hang on the proposal and the target is not a variable" || { cat a0.txt; fail "fold guard: values"; }; }
python3 tools/mesh.py adopt "$NV" into film-thickness > a0.txt 2>&1 && fail "a variable was folded into one of another unit" || { grep -q "\[\[film-thickness\]\] is measured in 'nm', not '1'" a0.txt && pass "a fold is refused when the two variables have different units" || { cat a0.txt; fail "fold guard: units"; }; }
python3 tools/mesh.py under "$NV" swelling > a0.txt 2>&1 && fail "a variable with values was filed under a parent" || { grep -q "it must stay a variable" a0.txt && pass "under refuses a proposal that a value line uses as its variable" || { cat a0.txt; fail "under guard"; }; }
python3 tools/mesh.py propose rebinding-test "A test of rebinding, invented for this test." --kind technique > /dev/null
python3 tools/mesh.py adopt rebinding-test into swelling > a0.txt 2>&1 && fail "a technique was folded into a concept" || { grep -q "'rebinding-test' is proposed as a technique and \[\[swelling\]\] is a concept" a0.txt && grep -q "mesh.py under rebinding-test <concept>" a0.txt && pass "a fold is refused between two kinds of thing, pointing to under and adopt" || { cat a0.txt; fail "fold guard: kinds"; }; }
python3 tools/mesh.py adopt rebinding-test into swelling --synonym > a0.txt 2>&1 && grep -q "is now an alias of swelling" a0.txt && pass "with --synonym, the user's word that they are one thing, the fold goes through" || { cat a0.txt; fail "fold with --synonym"; }
# accept before any parent is recorded: only the merge is ready
python3 tools/mesh.py staged > st1.txt 2>&1; python3 tools/mesh.py staged accept all > ac0.txt 2>&1 || { cat ac0.txt; fail "staged accept failed"; }
grep -q "^staged accept: 0 adopted, 1 merged, 0 filed under a parent; waiting for a parent (\`staged parent <n> <concept>\`): " ac0.txt && [ ! -f concepts/thin-layer.md ] && grep -qi "swellings" concepts/swelling.md && pass "staged accept settles what is ready and leaves every entry that has no parent" || { cat ac0.txt; fail "accept without parents"; }
# parents recorded by the session, shown to the user, then accepted
python3 tools/mesh.py staged parent "$NV" swelling --part-of > p1.txt 2>&1 && grep -q "would be part of \[\[swelling\]\]" p1.txt && python3 tools/mesh.py staged parent "$NT" imprinted-polymer-film > p2.txt 2>&1 && python3 tools/mesh.py staged parent "$NF" swelling > p3.txt 2>&1 && pass "staged parent records the concept a proposal would go under" || { cat p1.txt p2.txt p3.txt; fail "staged parent"; }
python3 tools/mesh.py staged parent "$NP" no-such-concept > p4.txt 2>&1 && fail "a parent that does not exist was recorded" || { grep -q "is neither a concept in the brain nor a proposal waiting" p4.txt && pass "staged parent refuses a parent that is neither a concept nor a proposal" || { cat p4.txt; fail "staged parent, missing"; }; }
python3 tools/mesh.py staged accept "$NV" > ac1.txt 2>&1; grep -q "changed since the list was printed, so left: $NV" ac1.txt && [ ! -f concepts/swelling-ratio.md ] && pass "an entry whose parent was recorded after the list was printed waits until the list is shown again" || { cat ac1.txt; fail "accept: changed entry"; }
python3 tools/mesh.py staged > st2.txt 2>&1
grep -q "Adopt as a variable, part of \[\[swelling\]\] (recorded on the proposal), at low priority: one paper uses it\. Definition" st2.txt && grep -q "Adopt, a kind of \[\[imprinted-polymer-film\]\] (recorded on the proposal)\. Definition" st2.txt && grep -q "No new concept: file its cards under \[\[swelling\]\] (recorded on the proposal)\." st2.txt && pass "the list shows each recorded parent in the outcome" || { cat st2.txt; fail "review with parents"; }
[ "$(num film-cracking st2.txt)" = "$NF" ] && pass "a proposal keeps its number when the list is printed again" || fail "numbers are not stable"
python3 tools/mesh.py propose late-idea "An idea proposed after the list was printed, invented for this test." > /dev/null
python3 tools/mesh.py staged accept all --except "$ND" > ac.txt 2>&1 || { cat ac.txt; fail "staged accept failed"; }
grep -q "^staged accept: 2 adopted, 0 merged, 1 filed under a parent; waiting for a parent" ac.txt && grep -q "1 proposal has arrived since the list was printed (late-idea)" ac.txt && pass "staged accept carries out the ready entries and names a proposal made since the list was printed" || { cat ac.txt; fail "accept with parents"; }
grep -q "^- part_of:: \[\[swelling\]\]$" concepts/swelling-ratio.md && grep -q "^priority: low$" concepts/swelling-ratio.md && grep -q "^- prioritised:: .* low (you) — a variable one paper uses" concepts/swelling-ratio.md && grep -q "^- adopted:: " concepts/swelling-ratio.md && grep -q "^- value:: \[\[swelling-ratio\]\] = 1.18$" "$F5" && pass "rule 1 carried out: the variable is adopted with its parent link, at low priority, and its value line stands" || { cat concepts/swelling-ratio.md; fail "accept: variable"; }
grep -q "^- broader:: \[\[imprinted-polymer-film\]\]$" concepts/thin-layer.md && ! grep -q "^priority: low" concepts/thin-layer.md && pass "rule 2 and rule 4 carried out: the concept is adopted with its parent link" || { cat concepts/thin-layer.md; fail "accept: adopt with parent"; }
[ ! -f concepts/film-cracking.md ] && ! grep -rq "\[\[film-cracking" $S1/P001-0*.md && [ "$(grep -l "^- concepts:: .*\[\[swelling\]\]" $S1/P001-0*.md | wc -l)" -ge 3 ] && ! grep -qi "film.cracking" concepts/swelling.md && grep -q "^- film-cracking — .*: filed under \[\[swelling\]\], with no card of its own" ledger/rejected-concepts.md && pass "rule 3 carried out: no card and no alias; the cards link the parent, and the name is recorded" || { grep -h "concepts::" $S1/P001-0*.md | head -4; cat ledger/rejected-concepts.md; fail "accept: under"; }
python3 tools/mesh.py propose film-cracking "again" > a0.txt 2>&1 && fail "a name filed under a parent was proposed again" || { grep -q "filed under \[\[swelling\]\]" a0.txt && pass "a name filed under a parent is not proposed again, and the refusal says where it went" || { cat a0.txt; fail "re-proposal"; }; }
tail -1 ac.txt > ac1.txt; grep -q "^Proposals waiting for the user: 4 proposed concepts" ac1.txt && pass "staged accept ends with what still waits" || { cat ac1.txt; fail "accept: closing line"; }
python3 tools/mesh.py under "$NP" swelling "one paper's term" > u1.txt 2>&1; grep -q "has no card of its own" u1.txt && grep -q "^- pore-collapse — .*filed under \[\[swelling\]\], with no card of its own: one paper's term$" ledger/rejected-concepts.md && pass "under takes a proposal by its number and records the reason" || { cat u1.txt; fail "under by number"; }
python3 tools/mesh.py adopt late-idea --top "a top-level idea in this test" > t1.txt 2>&1; grep -q "^- no_parent:: .* — a top-level idea in this test$" concepts/late-idea.md && pass "a concept with no parent in the brain is adopted only with --top and its reason, which the card keeps" || { cat t1.txt; fail "adopt --top"; }
python3 tools/mesh.py propose gel-fraction "The gel part of the film, invented for this test." --kind variable --unit 1 --part-of swelling > /dev/null; grep -q "^- part_of:: \[\[swelling\]\]$" ledger/concept-proposals.md && python3 tools/mesh.py adopt gel-fraction > g0.txt 2>&1 && grep -q "^- part_of:: \[\[swelling\]\]$" concepts/gel-fraction.md && [ "$(grep -c "^- part_of::" concepts/gel-fraction.md)" = 1 ] && pass "a parent given when the concept is proposed is the parent it is adopted with" || { cat g0.txt; fail "propose with a parent"; }
python3 tools/mesh.py adopt 999 --top "x" > a3.txt 2>&1 && fail "an unknown number was adopted" || { grep -q "no proposal is numbered 999 in the review list" a3.txt && pass "a number that is not in the list is refused" || { cat a3.txt; fail "unknown number"; }; }
python3 tools/mesh.py staged accept 4,x > ax.txt 2>&1 && fail "staged accept took a word for a number" || { grep -q "'x' is not a number or a range such as 3-9" ax.txt && pass "staged accept refuses what is not a number" || { cat ax.txt; fail "accept: bad number"; }; }
# rule 1 from the other side: values on a proposal that is not proposed as a variable
python3 tools/mesh.py propose crack-density "Cracks per unit area of film, invented for this test." --from P001 > /dev/null
F7=$(ls $S1/P001-007-*.md); sed -i 's/^- id:: P001-007$/- id:: P001-007\n- value:: [[crack-density]] = 3 per square millimetre/' "$F7"; grep -q "^- value:: \[\[crack-density\]\] = 3 per square millimetre$" "$F7" || fail "setup: the second value line was not written"
python3 tools/mesh.py staged > st3.txt 2>&1; NC=$(num crack-density st3.txt)
grep -q "^## Your call (1)$" st3.txt && grep -q "Your call: 1 value or condition line uses it as the variable (on P001-007), but it is proposed as a concept, and a number cannot hang on that\. If it is a quantity, adopt it as one: \`mesh.py adopt $NC --kind variable --unit <unit> --broader <concept>\`" st3.txt && pass "a proposal that a value line uses but that is not proposed as a variable is the user's call, with the two ways on" || { cat st3.txt; fail "review: values on a non-variable"; }
python3 tools/mesh.py adopt "$NC" --broader swelling > a4.txt 2>&1 && fail "a concept with a value line on it was adopted as a concept" || { grep -q "'crack-density' cannot be adopted as a concept: 1 value or condition line uses it as the variable" a4.txt && [ ! -f concepts/crack-density.md ] && pass "adopt refuses to leave a value line on a concept that is not a variable" || { cat a4.txt; fail "adopt guard: values on a non-variable"; }; }
python3 tools/mesh.py staged accept "$NC" > a5.txt 2>&1; grep -q "left as your call: $NC" a5.txt && [ ! -f concepts/crack-density.md ] && pass "staged accept leaves an entry that is the user's call" || { cat a5.txt; fail "accept: your call"; }
python3 tools/mesh.py adopt "$NC" --kind variable --part-of swelling > a6.txt 2>&1 && fail "a variable was adopted with no unit" || { grep -q "a variable needs --unit" a6.txt && pass "adopt --kind variable asks for the unit" || { cat a6.txt; fail "adopt --kind without a unit"; }; }
python3 tools/mesh.py adopt "$NC" --kind variable --unit "1/mm2" --part-of swelling > a7.txt 2>&1; grep -q "^- kind:: variable$" concepts/crack-density.md && grep -q "^- unit:: 1/mm2$" concepts/crack-density.md && [ "$(grep -c "^- kind::" concepts/crack-density.md)" = 1 ] && grep -q "^- part_of:: \[\[swelling\]\]$" concepts/crack-density.md && grep -q "^- value:: \[\[crack-density\]\] = 3 per square millimetre$" "$F7" && pass "adopt --kind variable --unit makes it the variable its value line needs, under its parent" || { cat a7.txt; cat concepts/crack-density.md; fail "adopt --kind variable"; }
# 1.39.3: a parent that is itself a proposal is adopted first; a name another concept holds is settled, not doubled
python3 tools/mesh.py propose rate-law "A law for the rate of uptake, invented for this test." --alias "capacity" --from P001 > /dev/null
python3 tools/mesh.py propose rate-constant "The constant of that law, invented for this test." --kind variable --unit 1/min --from P001 > /dev/null
F6=$(ls $S1/P001-006-*.md); sed -i 's/^- id:: P001-006$/- id:: P001-006\n- value:: [[rate-constant]] = 0.2 per minute/' "$F6"; grep -q "^- value:: \[\[rate-constant\]\] = 0.2 per minute$" "$F6" || fail "setup: the third value line was not written"
python3 tools/mesh.py staged > a10.txt 2>&1; NL=$(num rate-law a10.txt); NK=$(num rate-constant a10.txt)
python3 tools/mesh.py staged parent "$NK" "$NL" --part-of > a11.txt 2>&1 && grep -q "'rate-constant' would be part of the proposed concept 'rate-law', which has to be adopted first" a11.txt && pass "staged parent takes another proposal as the parent, by its number" || { cat a11.txt; fail "staged parent: a proposed parent"; }
python3 tools/mesh.py staged parent rate-law rate-constant > a12.txt 2>&1 && fail "a circle of parents was recorded" || { grep -q "'rate-constant' already sits under 'rate-law', so that would make a circle" a12.txt && pass "staged parent refuses a circle of proposals" || { cat a12.txt; fail "staged parent: circle"; }; }
python3 tools/mesh.py staged parent rate-law rate-law > a12.txt 2>&1 && fail "a proposal was made its own parent" || { grep -q "cannot be its own parent" a12.txt && pass "staged parent refuses a proposal as its own parent" || { cat a12.txt; fail "staged parent: own parent"; }; }
python3 tools/mesh.py adopt rate-constant --part-of rate-law > a13.txt 2>&1 && fail "a concept was adopted under a proposal" || { grep -q "the parent 'rate-law' is itself only proposed" a13.txt && grep -q "staged parent rate-constant rate-law" a13.txt && [ ! -f concepts/rate-constant.md ] && pass "adopt refuses a parent that is still a proposal, and says how to take the two in order" || { cat a13.txt; fail "adopt under a proposal"; }; }
python3 tools/mesh.py propose rate-order "The order of that law, invented for this test." --from P001 --broader rate-law > a14.txt 2>&1 && grep -q "^- broader:: \[\[rate-law\]\]$" $S1/P001_concepts.md && pass "propose takes a parent that is itself a name already proposed" || { cat a14.txt; fail "propose under a proposal"; }
python3 tools/mesh.py staged > a15.txt 2>&1; NO=$(num rate-order a15.txt)
grep -q "Adopt as a variable, part of the proposed \`rate-law\` (no. $NL; recorded on the proposal), at low priority: one paper uses it\. WAITS FOR ITS PARENT: no. $NL \`rate-law\` has no parent yet\." a15.txt && grep -q " 2 wait for a parent that is itself a proposal not yet ready\." a15.txt && grep -q "Adopt\. NEEDS A PARENT: \`mesh.py staged parent $NL <concept>\`\. 2 proposals wait for it (nos. $NK, $NO)\. If it sits at the top level, that takes your word: \`mesh.py adopt $NL --top \"<why>\"\`\." a15.txt && pass "an entry under a proposed parent waits until that parent is ready, and the list says why and what waits (1.39.4)" || { cat a15.txt; fail "review: waits for its parent"; }
python3 tools/mesh.py staged parent "$NL" swelling > /dev/null 2>&1; python3 tools/mesh.py staged > a16.txt 2>&1
grep -q "Adopt as a variable, part of the proposed \`rate-law\` (no. $NL; recorded on the proposal), at low priority: one paper uses it\. Definition" a16.txt && grep -q "No new concept: file its cards under the proposed \`rate-law\` (no. $NL; recorded on the proposal)\. Definition" a16.txt && ! grep -q "WAITS FOR ITS PARENT" a16.txt && pass "once the parent proposal has its own parent, the entries under it are ready" || { cat a16.txt; fail "review: chain ready"; }
python3 tools/mesh.py staged accept "$NK" > a17.txt 2>&1; grep -q "waiting for a parent to be adopted first: $NK (after no. $NL)" a17.txt && [ ! -f concepts/rate-constant.md ] && pass "staged accept leaves a child whose parent proposal is not accepted with it" || { cat a17.txt; fail "accept: child before parent"; }
python3 tools/mesh.py staged accept "$NK,$NO,$NL" > a18.txt 2>&1; grep -q "^staged accept: 2 adopted, 0 merged, 1 filed under a parent" a18.txt && grep -q "^- broader:: \[\[swelling\]\]$" concepts/rate-law.md && grep -q "^- part_of:: \[\[rate-law\]\]$" concepts/rate-constant.md && grep -q "^- rate-order — .*: filed under \[\[rate-law\]\], with no card of its own" ledger/rejected-concepts.md && pass "staged accept adopts the parent first, then adopts and files what goes under it" || { cat a18.txt; fail "accept: parents before children"; }
# 1.39.4: a grouping proposed so that others can hang from it is the user's call, not filed away
python3 tools/mesh.py propose kinetics-group "A grouping for rate terms, invented for this test." > /dev/null
python3 tools/mesh.py propose rate-step "One step of a rate law, invented for this test." --from P001 --broader kinetics-group > /dev/null
python3 tools/mesh.py staged > a22.txt 2>&1; NG=$(num kinetics-group a22.txt); NS=$(num rate-step a22.txt)
grep -q "Your call: 1 proposal would go under it (no. $NS), but no number hangs on it and fewer than three sources name it, so by the rules it would get no card\. If it is the grouping they need, adopt it: \`mesh.py adopt $NG --broader <concept>\`, or \`mesh.py adopt $NG --top \"<why>\"\` on your word that it sits at the top level\." a22.txt && grep -q "WAITS FOR ITS PARENT: no. $NG \`kinetics-group\` is your call\." a22.txt && pass "a proposal that others go under, which the rules would file away, is the user's call, and what waits for it says so" || { cat a22.txt; fail "review: a proposed grouping"; }
python3 tools/mesh.py staged accept "$NG,$NS" > a23.txt 2>&1; grep -q "left as your call: $NG" a23.txt && [ ! -f concepts/kinetics-group.md ] && pass "staged accept leaves the grouping and what waits for it" || { cat a23.txt; fail "accept: a proposed grouping"; }
python3 tools/mesh.py adopt "$NG" --top "the top of the kinetics branch in this test" > a24.txt 2>&1; python3 tools/mesh.py staged > a25.txt 2>&1
grep -q "No new concept: file its cards under \[\[kinetics-group\]\] (recorded on the proposal)\. Definition" a25.txt && python3 tools/mesh.py staged accept "$NS" > a26.txt 2>&1 && grep -q "^staged accept: 0 adopted, 0 merged, 1 filed under a parent" a26.txt && pass "once the user adopts the grouping, what waited for it is ready and is carried out" || { cat a25.txt a26.txt; fail "accept: after the grouping"; }
python3 tools/mesh.py propose film-uptake "Uptake by the film alone, invented for this test." --from P001 > /dev/null
sed -i 's/^aliases: \[\(.*\)\]$/aliases: [\1, "film uptake"]/' concepts/swelling.md; grep -q '"film uptake"\]$' concepts/swelling.md || fail "setup: the alias was not added to the existing concept"
python3 tools/mesh.py staged > a19.txt 2>&1; NU=$(num film-uptake a19.txt)
grep -q "Merge into \[\[swelling\]\] as another of its names\. If they are different things: \`mesh.py adopt $NU --broader <concept> --take-name\`\." a19.txt && pass "a proposal whose name a concept already holds is a merge, and the list says what to do if they differ" || { cat a19.txt; fail "review: a held name"; }
python3 tools/mesh.py adopt "$NU" --part-of swelling > a20.txt 2>&1 && fail "two concepts were left answering to one name" || { grep -q "'film uptake' is already a name of \[\[swelling\]\], so two concepts would answer to one name" a20.txt && grep -q "adopt film-uptake into swelling" a20.txt && [ ! -f concepts/film-uptake.md ] && pass "adopt refuses a name another concept already holds" || { cat a20.txt; fail "adopt: a held name"; }; }
python3 tools/mesh.py adopt "$NU" --part-of swelling --take-name > a21.txt 2>&1; grep -q "'film uptake' is no longer a name of \[\[swelling\]\]" a21.txt && [ -f concepts/film-uptake.md ] && ! grep -q "film uptake" concepts/swelling.md && grep -q "solvent uptake" concepts/swelling.md && pass "with --take-name the concept is adopted and the name leaves the other concept, which keeps its other names" || { cat a21.txt; head -4 concepts/swelling.md; fail "adopt --take-name"; }
python3 tools/mesh.py build > bb.txt 2>&1; grep -q "check: 0 errors" bb.txt && pass "the vault builds clean after adoptions with parents, a merge and two filings under a parent" || { grep -E "^ERROR" bb.txt | head -5; fail "build after the rules"; }
# the ceiling
setcap() { python3 - "$1" <<'PY'
import json, sys
d = json.load(open("MESH.json", encoding="utf-8"))
if sys.argv[1] == "none": d.pop("proposal_ceiling", None)
else: d["proposal_ceiling"] = int(sys.argv[1])
json.dump(d, open("MESH.json", "w", encoding="utf-8"), indent=1)
PY
}
setcap 1; echo "A new paper's text, long enough to anchor as one paragraph of a source." > new.txt
python3 tools/mesh.py id P > g1.txt 2>&1 && fail "id P ran over the ceiling" || { grep -q "^id P: stopped. 2 proposed concepts from papers already in the brain are waiting for the user, over the ceiling of 1" g1.txt && grep -q 'mesh.py staged' g1.txt && pass "over the ceiling, the id of a new paper is refused, with the review list's command" || { cat g1.txt; fail "ceiling on id P"; }; }
python3 tools/mesh.py anchor P004 new.txt > g2.txt 2>&1 && fail "anchor of a new paper ran over the ceiling" || { grep -q "^anchor P004: stopped" g2.txt && [ ! -e sources/P004 ] && pass "over the ceiling, a new paper is not anchored and nothing is written" || { cat g2.txt; fail "ceiling on anchor"; }; }
python3 tools/mesh.py health > h2.txt 2>&1; head -1 h2.txt > h2a.txt; grep -q "OVER THE CEILING of 1 (\`proposal_ceiling\` in MESH.json): no new paper can be started until they are answered\.$" h2a.txt && pass "health says when the proposals waiting are over the ceiling" || { cat h2a.txt; fail "health ceiling"; }
python3 tools/mesh.py id L > g3.txt 2>&1 && grep -q "^L" g3.txt && pass "the ceiling stops new papers only, not other ids" || { cat g3.txt; fail "ceiling on id L"; }
setcap 0; [ "$(python3 tools/mesh.py id P 2>&1)" = "P004" ] && pass "a ceiling of 0 turns the pause off" || fail "ceiling 0"
setcap 2; [ "$(python3 tools/mesh.py id P 2>&1)" = "P004" ] && python3 tools/mesh.py anchor P004 new.txt > g4.txt 2>&1 && [ -f sources/P004/P004_text.md ] && pass "at the ceiling, not over it, a new paper starts" || { cat g4.txt; fail "at the ceiling"; }
python3 tools/mesh.py propose paper-four-idea "An idea of the paper still being read, invented for this test." --from P004 > /dev/null
[ "$(python3 tools/mesh.py id P 2>&1)" = "P005" ] && pass "a proposal of a paper still being extracted does not count towards the ceiling, so a batch is never stopped half way" || { python3 tools/mesh.py id P || true; fail "in-progress proposals counted"; }
setcap 1
printf '=== P004-001-a-first-card\n---\ntype: claim\nstatus: asserted\nupdated: 2026-01-01\n---\n# A first card\n\nText.\n\n## Codes\n- id:: P004-001\n- concepts:: [[water]]\n- anchor:: b0001\n' > b4.md
python3 tools/mesh.py split b4.md > g5.txt 2>&1 && fail "the first cards of a paper were written over the ceiling" || { grep -q "^split (the first cards of P004): stopped" g5.txt && ! ls sources/P004/P004-001-* > /dev/null 2>&1 && pass "over the ceiling, the first cards of a registered paper are not written" || { cat g5.txt; fail "ceiling on split"; }; }
python3 tools/mesh.py progress P003 > g6.txt 2>&1; ! grep -q "stopped" g6.txt && pass "a paper that already has cards is never stopped by the ceiling" || { cat g6.txt; fail "ceiling on a paper in hand"; }
setcap none
python3 tools/mesh.py reject "$ND" "not needed in this test" > r1.txt 2>&1; grep -q "cavity-deformation" ledger/rejected-concepts.md && pass "reject takes a proposal by its number" || { cat r1.txt; fail "reject by number"; }
python3 tools/mesh.py adopt "$ND" --top "x" > a2.txt 2>&1 && fail "a settled number was adopted again" || { grep -q "no. $ND ('cavity-deformation') is settled already" a2.txt && pass "a number whose proposal is settled says so" || { cat a2.txt; fail "settled number"; }; }
if command -v git > /dev/null; then
  rm -f h0.txt h1.txt h1a.txt h2.txt h2a.txt st0.txt st.txt st1.txt st2.txt st3.txt g*.txt a*.txt p*.txt t1.txt u1.txt bb.txt r1.txt new.txt b4.md; rm -rf sources/P004  # the paper anchored above has no source card, which a sync refuses
  git init -q -b main . ; git config user.email t@t; git config user.name t
  python3 tools/mesh.py sync "proposals test" > "$T/sy.txt" 2>&1 || { cat "$T/sy.txt"; fail "sync failed in the proposals test"; }
  grep -v "^Calibration owed: " "$T/sy.txt" | tail -1 > "$T/sy1.txt"; grep -q "^Proposals waiting for the user: 1 proposed concept, linked by 0 cards in 0 sources\. Show the user the numbered review list" "$T/sy1.txt" && pass "sync ends with the proposals that wait for the user" || { tail -6 "$T/sy.txt"; fail "sync closing line"; }
fi
cd "$ROOT"

# 1.39.4: a snapshot of card texts on this computer, so a command re-reads only the cards that changed
cp -r "$ROOT/demo-vault" "$T/sn"; cd "$T/sn"; cp "$MESH" tools/mesh.py
find . -name "*.md" -exec touch -d "2 hours ago" {} +
MESH_SNAPSHOT=report python3 tools/mesh.py check > s1.txt 2> s1e.txt || true; NC=$(grep -o "of [0-9]* cards" s1e.txt | cut -d' ' -f2)
grep -q "^snapshot: 0 of $NC cards from the snapshot$" s1e.txt && [ "$NC" -gt 20 ] && grep -q '"format": 1' index/.scratch/cache/cards.snapshot && pass "the first run reads every card and leaves a snapshot on this computer" || { cat s1e.txt; fail "snapshot: first run"; }
MESH_SNAPSHOT=report python3 tools/mesh.py check > s2.txt 2> s2e.txt || true
grep -q "^snapshot: $NC of $NC cards from the snapshot$" s2e.txt && diff -q s1.txt s2.txt > /dev/null && pass "the next run reads none of them again and reports the same" || { cat s2e.txt; diff s1.txt s2.txt | head -5; fail "snapshot: second run"; }
FS=$(ls sources/P001*/P001-001-*.md); sed -i 's/^- id:: P001-001$/- id:: P001-091/' "$FS"
MESH_SNAPSHOT=report python3 tools/mesh.py check > s3.txt 2> s3e.txt || true
grep -q "^snapshot: $((NC - 1)) of $NC cards from the snapshot$" s3e.txt && grep -q "found 'P001-091'" s3.txt && pass "a card changed by hand to the same length is read again, and the change is seen" || { cat s3e.txt; head -5 s3.txt; fail "snapshot: a changed card"; }
sed -i 's/^- id:: P001-091$/- id:: P001-001/' "$FS"
MESH_SNAPSHOT=report python3 tools/mesh.py check > s4.txt 2> s4e.txt || true; MESH_SNAPSHOT=report python3 tools/mesh.py check > s5.txt 2> s5e.txt || true
grep -q "^snapshot: $((NC - 1)) of $NC cards from the snapshot$" s4e.txt && grep -q "^snapshot: $((NC - 1)) of $NC cards from the snapshot$" s5e.txt && diff -q s1.txt s5.txt > /dev/null && pass "a card read within five seconds of its writing is read again next time, so a rewrite in the same tick cannot be missed" || { cat s4e.txt s5e.txt; fail "snapshot: the settling rule"; }
echo "not a snapshot" > index/.scratch/cache/cards.snapshot
MESH_SNAPSHOT=report python3 tools/mesh.py check > s6.txt 2> s6e.txt || true
grep -q "^snapshot: 0 of $NC cards from the snapshot$" s6e.txt && diff -q s1.txt s6.txt > /dev/null && grep -q '"format": 1' index/.scratch/cache/cards.snapshot && pass "a damaged snapshot is ignored and written afresh" || { cat s6e.txt; fail "snapshot: damaged"; }
MESH_SNAPSHOT=0 python3 tools/mesh.py check > s7.txt 2> s7e.txt || true; ! grep -q "snapshot" s7e.txt && diff -q s1.txt s7.txt > /dev/null && pass "MESH_SNAPSHOT=0 turns the snapshot off" || { cat s7e.txt; fail "snapshot: off"; }
rm -f index/.scratch/cache/cards.snapshot; sed -i '/^index\/\.scratch\/$/d' .gitignore
MESH_SNAPSHOT=1 python3 tools/mesh.py check > s8.txt 2>&1 || true; [ ! -f index/.scratch/cache/cards.snapshot ] && pass "no snapshot is written in a vault whose .gitignore does not keep it out of git" || fail "snapshot: written where git would pick it up"
cd "$ROOT"

# 1.39.5: the proposition pilot. Can a proposition line, written for each card on its own, recover the answers the brain
# already knows (a card superseded by a card of another source)? Prepared blind, sealed with a pass mark before any line
# is written, scored only when every item has its line
cp -r "$ROOT/demo-vault" "$T/pl"; cd "$T/pl"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
python3 tools/mesh.py pilot prepare > q0.txt 2>&1 && fail "a pilot was prepared with no known answers" || { grep -q "no known answers to recover" q0.txt && pass "pilot prepare says when the brain holds no answer to recover" || { cat q0.txt; fail "pilot prepare, none"; }; }
sed -i 's/^- id:: P001-008$/- id:: P001-008\n- superseded_by:: [[P002-004-no-change-on-heating-in-acetonitrile]], [[P003-004-capacity-3-9-at-25c-acetonitrile]] — later work/' $S1/P001-008-*.md
sed -i 's/^- id:: P001-007$/- id:: P001-007\n- superseded_by:: [[P003-003-capacity-recovers-on-cooling]] — later work/' $S1/P001-007-*.md
python3 tools/mesh.py pilot prepare > q1.txt 2>&1 || { cat q1.txt; fail "pilot prepare failed"; }
PW=ledger/pilot-propositions/worklist.md; PL=ledger/pilot-propositions/lines.md
grep -q "^pilot prepare: 3 known answers, 5 cards" q1.txt && [ "$(grep -c '^## 00[1-5]$' $PW)" = 5 ] && [ "$(grep -c '^## 00[1-5]$' $PL)" = 5 ] && pass "pilot prepare lists every card of a known answer once, with lines to fill" || { cat q1.txt; fail "pilot prepare"; }
! grep -q "superseded_by" $PW && ! grep -qE "P00[123]-0[0-9][0-9]" $PW && ! grep -q "^\*\*Source:\*\*" $PW && grep -q "^- concepts:: " $PW && pass "the worklist shows each card without its id, its source line or its links to other cards" || { grep -nE "superseded_by|P00[123]-0|Source" $PW | head -5; fail "pilot worklist is not blind"; }
python3 tools/mesh.py pilot score > q2.txt 2>&1 && fail "the pilot was scored before it was sealed" || { grep -q "not sealed. The pass mark is fixed first, on the user's word" q2.txt && pass "pilot score refuses until the pass mark is sealed" || { cat q2.txt; fail "pilot score, unsealed"; }; }
python3 tools/mesh.py pilot seal > q3.txt 2>&1 && fail "the pilot was sealed with no pass mark" || { grep -q "give the pass mark" q3.txt && pass "pilot seal asks for the pass mark" || { cat q3.txt; fail "pilot seal, no mark"; }; }
python3 tools/mesh.py pilot seal --pass 9 > q3.txt 2>&1 && fail "a pass mark above the number of answers was sealed" || { grep -q "must be between 1 and 3" q3.txt && pass "pilot seal refuses a pass mark above the number of known answers" || { cat q3.txt; fail "pilot seal, mark too high"; }; }
cp $PL "$T/lines0.md"; sed -i '0,/^- proposition:: $/s//- proposition:: asks [[swelling]]/' $PL
python3 tools/mesh.py pilot seal --pass 2 > q4.txt 2>&1 && fail "the pilot was sealed after the recode had started" || { grep -q "1 items are already filled. The pass mark is fixed before the recode starts" q4.txt && pass "pilot seal refuses once a line has been written" || { cat q4.txt; fail "pilot seal after a line"; }; }
cp "$T/lines0.md" $PL; cp -r "$T/pl" "$T/pl2"
python3 tools/mesh.py pilot seal --pass 2 > q5.txt 2>&1 || { cat q5.txt; fail "pilot seal failed"; }
grep -q "recover at least 2 of the 3 known answers AND a posing card joins at most 3 answering cards at the median" q5.txt && grep -q '"pass": 2' ledger/pilot-propositions/seal.json && pass "pilot seal fixes the pass mark and the ceiling on joins, and says the rule" || { cat q5.txt; fail "pilot seal"; }
python3 tools/mesh.py pilot seal --pass 1 > q6.txt 2>&1 && fail "a sealed pass mark was changed" || { grep -q "A pass mark is not changed once fixed" q6.txt && pass "a sealed pass mark cannot be changed" || { cat q6.txt; fail "pilot reseal"; }; }
python3 tools/mesh.py pilot score > q7.txt 2>&1 && fail "the pilot was scored with no lines" || { grep -q "5 of 5 items have no line yet" q7.txt && pass "pilot score refuses until every item has its line" || { cat q7.txt; fail "pilot score, unfilled"; }; }
fillp() { python3 - "$1" "$2" <<'PY'
import hashlib, re, sys
ids = ["P001-007", "P001-008", "P002-004", "P003-003", "P003-004"]
order = sorted(ids, key=lambda i: hashlib.sha256(("pilot-propositions|" + i).encode()).hexdigest())
num = {cid: f"{k + 1:03d}" for k, cid in enumerate(order)}
lines = {"P001-008": ["cannot [[solvent]] -> [[binding-capacity]] in [[imprinted-polymer-film]]"],
         "P002-004": [sys.argv[2] + " [[binding-capacity]] -> [[solvent]]"],
         "P003-004": ["shows [[solvent]] -> [[binding-capacity]] in [[imprinted-polymer-film]]"],
         "P001-007": ["asserts [[swelling]] -> [[binding capacity]]", "asks [[made-up-thing]]"],
         "P003-003": ["shows [[temperature]] -> [[binding-capacity]]"]}
out = ["# Proposition pilot: lines", ""]
for cid in order: out += ["## " + num[cid]] + ["- proposition:: " + l for l in lines[cid]] + [""]
open(sys.argv[1], "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
print(num["P001-007"], num["P003-003"], num["P002-004"])
PY
}
fillp $PL proves > q8k.txt; NB=$(cut -d' ' -f3 q8k.txt)
python3 tools/mesh.py pilot score > q8.txt 2>&1 && fail "a line with an unknown stance was scored" || { grep -q "^  $NB: \`proves \[\[binding-capacity\]\] -> \[\[solvent\]\]\`: it must start with one of asks, cannot, assumes, asserts, shows" q8.txt && pass "pilot score names a line it cannot read and what is wrong with its form" || { cat q8.txt; fail "pilot score, bad line"; }; }
fillp $PL shows > q9k.txt; N7=$(cut -d' ' -f1 q9k.txt); N3=$(cut -d' ' -f2 q9k.txt)
python3 tools/mesh.py pilot score > q9.txt 2>&1 || { cat q9.txt; fail "pilot score failed"; }
PR=ledger/pilot-propositions/result.md
grep -q "^\*\*PASS\.\*\* The lines recover 2 of the 3 known answers (pass mark 2, sealed .*), and a posing card joins 2 answering cards at the median (at most 3)\.$" $PR && pass "pilot score counts the known answers recovered and judges them against the sealed pass mark" || { cat q9.txt; fail "pilot score"; }
grep -q "By a stricter rule (the same two concepts in the same direction, no parents): 1 of 3\. By a looser one (any one concept in common): 3 of 3" $PR && grep -q "Joins the lines make that the brain does not record: 0\." $PR && pass "the result shows a stricter and a looser rule beside the sealed one, and the joins the brain does not record" || { cat $PR; fail "pilot result, other rules"; }
grep -q "^- \[\[P001-007-.*|P001-007\]\] (item $N7): asserts swelling -> binding-capacity; asks ?made-up-thing$" $PR && grep -q "^  - answered by \[\[P003-003-.*|P003-003\]\] (item $N3): shows temperature -> binding-capacity$" $PR && grep -q "Names the brain does not hold: 1 (made-up-thing ×1)" $PR && pass "the result lists each missed answer with both cards' lines, and the names the brain does not hold" || { cat $PR; fail "pilot result, misses"; }
python3 tools/mesh.py pilot status > q10.txt 2>&1; grep -q "seal: pass mark 2 of 3" q10.txt && grep -q "lines: 5 of 5 items filled" q10.txt && grep -q "result: written" q10.txt && pass "pilot status says where the pilot stands" || { cat q10.txt; fail "pilot status"; }
python3 tools/mesh.py pilot prepare > q11.txt 2>&1 && fail "a sealed pilot was prepared again" || { grep -q "this pilot was sealed on" q11.txt && pass "a sealed pilot is not prepared again" || { cat q11.txt; fail "pilot prepare after seal"; }; }
cp concepts/temperature.md "$T/temp0.md"; printf -- '- broader:: [[swelling]]\n' >> concepts/temperature.md
python3 tools/mesh.py pilot score > q11b.txt 2>&1 && fail "the pilot was scored against concepts changed after sealing" || { grep -q "concepts, their names or their parent links have changed since the pilot was sealed" q11b.txt && pass "pilot score refuses when a parent link was written after sealing (1.39.7)" || { cat q11b.txt; fail "pilot score, changed concepts"; }; }
cp "$T/temp0.md" concepts/temperature.md; python3 tools/mesh.py pilot score > q11c.txt 2>&1 && pass "with the concepts as sealed, the pilot scores again" || { cat q11c.txt; fail "pilot score after restoring the concepts"; }
cp $PW "$T/wl0.md"; echo "an afterthought" >> $PW
python3 tools/mesh.py pilot score > q12.txt 2>&1 && fail "a worklist changed after sealing was scored" || { grep -q "worklist.md has changed since it was sealed" q12.txt && pass "pilot score refuses a worklist changed after sealing" || { cat q12.txt; fail "pilot score, changed worklist"; }; }
cp "$T/wl0.md" $PW; sed -i 's/^- id:: P001-005$/- id:: P001-005\n- superseded_by:: [[P003-001-capacity-4-0-at-25c-water]] — later work/' $S1/P001-005-*.md
python3 tools/mesh.py pilot score > q13.txt 2>&1 && fail "the pilot was scored against answers added after sealing" || { grep -q "\`superseded_by\` lines have changed since the pilot was sealed" q13.txt && pass "pilot score refuses when the known answers are no longer the sealed ones" || { cat q13.txt; fail "pilot score, changed answers"; }; }
cd "$T/pl2"; python3 tools/mesh.py pilot seal --pass 3 --max-joins 1 > q14.txt 2>&1; fillp $PL shows > /dev/null; python3 tools/mesh.py pilot score > q15.txt 2>&1 || true
grep -q "^\*\*FAIL\.\*\* The lines recover 2 of the 3 known answers (pass mark 3, sealed .*), and a posing card joins 2 answering cards at the median (at most 1)\.$" $PR && pass "below the pass mark, or above the ceiling on joins, the pilot fails and says so" || { cat q14.txt q15.txt; fail "pilot fail verdict"; }
cd "$ROOT"

# 1.39.6: the numbered list of concepts that hang from nothing. A session proposes parents, any number in one call;
# the user approves by number; accept writes only what the list showed
cp -r "$ROOT/demo-vault" "$T/pa"; cd "$T/pa"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py propose capacity "How much a film takes up, invented for this test." > /dev/null; python3 tools/mesh.py adopt capacity --top "the top of the capacities in this test" > /dev/null 2>&1
python3 tools/mesh.py parents > r1.txt 2>&1 || { cat r1.txt; fail "parents failed"; }
pnum() { grep -oE "^[0-9]+\. \`$1\`" "$2" | cut -d. -f1; }
grep -q "^# Concepts with no parent: 12 " r1.txt && grep -q "^With a parent proposed: 1\. Proposed as top level: 0\. No parent yet: 11, and 0 more at low priority\." r1.txt && ! grep -q '`capacity`' r1.txt && grep -q '"next": 13' ledger/parents.md && pass "parents lists every concept with no parent link, numbered, and leaves out one recorded as top level" || { cat r1.txt; fail "parents list"; }
grep -qE '^[0-9]+\. `binding-capacity` · variable \([^)]*\) · [0-9]+ cards in [0-9]+ sources → a kind of \[\[capacity\]\] \(its name ends with it\)$' r1.txt && grep -qE '^[0-9]+\. `water` · entity · [0-9]+ cards? in [0-9]+ sources? → NEEDS A PARENT$' r1.txt && pass "each entry shows what uses the concept, and the parent its own name ends with where there is one" || { cat r1.txt; fail "parents entries"; }
NW=$(pnum water r1.txt); NA=$(pnum acetonitrile r1.txt); NS=$(pnum solvent r1.txt); NT=$(pnum film-thickness r1.txt); NB=$(pnum binding-capacity r1.txt); NI=$(pnum imprinted-polymer-film r1.txt)
python3 tools/mesh.py parents suggest "$NW" solvent acetonitrile "$NS" film-thickness "$NI" --part-of > r2.txt 2>&1 && grep -q "^parents suggest: 3 recorded\." r2.txt && pass "parents suggest records several parents in one call, by number or by name on either side" || { cat r2.txt; fail "parents suggest"; }
python3 tools/mesh.py parents suggest swelling no-such-concept temperature swelling > r3.txt 2>&1 && fail "a parent that does not exist was accepted without complaint" || { grep -q "^parents suggest: 1 recorded, 1 refused\." r3.txt && grep -q "'no-such-concept' (for swelling) is not a concept in the brain" r3.txt && pass "a pair that cannot stand is refused by name, and the others in the call are kept" || { cat r3.txt; fail "parents suggest, refused pair"; }; }
python3 tools/mesh.py parents suggest water water > r4.txt 2>&1 && fail "a concept was made its own parent" || { grep -q "'water' cannot be its own parent" r4.txt && pass "a concept cannot be its own parent" || { cat r4.txt; fail "parents suggest, own parent"; }; }
python3 tools/mesh.py parents suggest solvent water > r5.txt 2>&1; grep -q "would make a circle, so not ready: solvent, water" r5.txt && python3 tools/mesh.py parents > r6.txt 2>&1 && grep -qE '`solvent` .* → NEEDS A PARENT: \[\[water\]\] would make a circle$' r6.txt && pass "two concepts proposed under each other are shown as a circle and are not ready" || { cat r5.txt r6.txt; fail "parents circle"; }
python3 tools/mesh.py parents top "$NS" "the top of the solvents in this test" > r7.txt 2>&1; grep -q "'solvent' is proposed as top level" r7.txt && pass "parents top proposes that a concept sits at the top level, with the reason" || { cat r7.txt; fail "parents top"; }
python3 tools/mesh.py parents accept "$NS,$NW" > r8.txt 2>&1; grep -q "^parents accept: 0 parent links written, 0 recorded as top level; changed since the list was printed, so left: " r8.txt && ! grep -q "no_parent\|broader" concepts/solvent.md concepts/water.md && pass "accept leaves an entry whose proposal changed after the list was last printed" || { cat r8.txt; fail "parents accept, changed entry"; }
python3 tools/mesh.py parents > r9.txt 2>&1
grep -qE "^$NW\. \`water\` .* → a kind of \[\[solvent\]\] \(suggested\)$" r9.txt && grep -qE "^$NT\. \`film-thickness\` .* → part of \[\[imprinted-polymer-film\]\] \(suggested\)$" r9.txt && grep -qE "^$NS\. \`solvent\` .* → top level: the top of the solvents in this test \(suggested\)$" r9.txt && pass "the list shows each proposed parent, and a concept keeps its number" || { cat r9.txt; fail "parents list with suggestions"; }
python3 tools/mesh.py parents accept all --except "$NA" > r10.txt 2>&1 || { cat r10.txt; fail "parents accept failed"; }
grep -q "^parents accept: 4 parent links written, 1 recorded as top level; no parent proposed, so left: " r10.txt && grep -q "7 concepts still with no parent" r10.txt && pass "parents accept writes the links the list showed and leaves what has no parent proposed" || { cat r10.txt; fail "parents accept"; }
grep -q "^- broader:: \[\[solvent\]\]$" concepts/water.md && grep -q "^- part_of:: \[\[imprinted-polymer-film\]\]$" concepts/film-thickness.md && grep -q "^- broader:: \[\[capacity\]\]$" concepts/binding-capacity.md && grep -q "^- broader:: \[\[swelling\]\]$" concepts/temperature.md && grep -q "^- no_parent:: .* — the top of the solvents in this test$" concepts/solvent.md && ! grep -q "^- broader::" concepts/acetonitrile.md && pass "the concept cards carry the links accepted, and the one excepted is untouched" || { tail -5 concepts/water.md concepts/solvent.md; fail "parents accept, cards"; }
python3 tools/mesh.py parents > r11.txt 2>&1; grep -q "^# Concepts with no parent: 7 " r11.txt && grep -qE "^$NA\. \`acetonitrile\` .* → a kind of \[\[solvent\]\] \(suggested\)$" r11.txt && ! grep -q '`water`' r11.txt && pass "settled concepts leave the list, and what remains keeps its number and its proposal" || { cat r11.txt; fail "parents list after accept"; }
python3 tools/mesh.py parents accept 999 > r12.txt 2>&1 && fail "an unknown number was accepted" || { grep -q "no concept is numbered 999 in the list" r12.txt && pass "parents accept refuses a number that is not in the list" || { cat r12.txt; fail "parents accept, unknown number"; }; }
python3 tools/mesh.py build > r13.txt 2>&1; grep -q "check: 0 errors" r13.txt && pass "the vault builds clean with the parent links written" || { grep -E "^ERROR" r13.txt | head -5; fail "build after parents"; }
cd "$ROOT"

# 137. a figure data file whose cell is not a number: check reports the row and does not crash (issue #137)
rm -rf "$T/fv"; cp -r "$ROOT/demo-vault" "$T/fv"; cd "$T/fv"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
printf 'kind,x,y,y_low,y_high,read_error\nbar,1,0.30,,,0.01\nbar,3..3,0.55,,,0.01\nbar,2,nd,,,1..2\n' > "$S1/P001-F1.csv"
printf -- '---\ntype: observation\nstatus: measured\nupdated: 2026-12-08\n---\n# A value read from a figure panel\n\nThe [[binding-capacity]] read from the bars, 0.30. **Source:** Fig. 1.\n\n## Codes\n- id:: P001-137\n- via:: figure\n- value:: [[binding-capacity]] = 0.30 ± 0.01 (Fig. 1, pixel read)\n- when:: [[temperature]] = 25 degC\n- anchor:: F1\n- concepts:: [[binding-capacity]]\n- missing:: method — a test card with no method card\n' > "$S1/P001-137-a-value-read-from-a-figure-panel.md"
(python3 tools/mesh.py check || true) > fv.txt 2>&1
! grep -q "could not convert string to float" fv.txt && grep -q "^check:" fv.txt && pass "check does not crash on a figure data file whose cell is not a number (issue #137)" || { tail -4 fv.txt; fail "figure csv crash"; }
grep -q "P001-137: P001-F1.csv data row 2, column x, holds '3..3', which is not a number" fv.txt && ! grep -q "holds 'nd'" fv.txt && grep -q "column read_error, holds '1..2'" fv.txt && pass "check names the file, the data row and the column of a cell that looks like a mistyped number, and not of a label (issue #137; 1.39.8)" || { grep "P001-137" fv.txt; fail "figure csv warning"; }
! grep -q "P001-137: value 0.30 matches no row" fv.txt && pass "the good rows of the same file still check the card's value" || { grep "P001-137" fv.txt; fail "good row still read"; }
cd "$ROOT"

# 138. an inverse relation: refused on a card, and read the right way round in a handover (issue #138)
rm -rf "$T/iv"; cp -r "$ROOT/demo-vault" "$T/iv"; cd "$T/iv"; cp "$MESH" tools/mesh.py
P=$(ls -d sources/P001-*); E3=$(basename "$P"/P001-003-*.md .md); Q=$(ls -d sources/P002-*); F3=$(basename "$Q"/P002-003-*.md .md)
sed -i "/^- id:: P001-003$/a - qualified_by:: [[$F3]] — the later study measures what this one assumes" "$P/$E3.md"
(python3 tools/mesh.py check || true) > iv.txt 2>&1
grep -q "P001-003: 'qualified_by::' is the generated inverse of 'qualifies::', not a link" iv.txt && pass "check refuses an inverse relation written by hand in ## Codes (issue #138)" || { grep "qualified_by" iv.txt | head -3; fail "inverse relation on a card"; }
sed -i "/^- qualified_by::/d" "$P/$E3.md"
(python3 tools/mesh.py check || true) > iv0.txt 2>&1
! grep -q "is the generated inverse" iv0.txt && pass "the generated inverse under '## Linked from' is still not refused" || { grep "generated inverse" iv0.txt | head -3; fail "back-link refused"; }
cat > "$P/P001_progress.md" <<NOTE
# P001 progress

## Links to papers in this batch
- [[$E3]] qualified_by [[$F3]] — the later study measures what this one assumes
NOTE
python3 tools/mesh.py handover P001 > iv1.txt 2>&1
grep -q "0 unreadable" iv1.txt && grep -q "1 ready" iv1.txt && pass "handover reads a link written with an inverse relation (issue #138)" || { cat iv1.txt; fail "inverse link unreadable"; }
python3 tools/mesh.py handover P001 --apply > iv2.txt 2>&1
grep -qE "^- qualifies:: \[\[P001-003.*\]\] — the later study measures what this one assumes$" "$Q/$F3.md" && pass "'A qualified_by B' is applied as 'B qualifies A', on B's card (issue #138)" || { cat iv2.txt; grep -n "qualifies" "$Q/$F3.md" || true; fail "inverse link applied"; }
python3 tools/mesh.py handover P001 --apply > iv3.txt 2>&1
grep -q "1 applied" iv3.txt && pass "handover run again applies the inverse link no second time" || { cat iv3.txt; fail "inverse link idempotent"; }
cd "$ROOT"

# 1.39.8: build turns an inverse relation written by hand into the link it meant, so a vault that holds such lines can still sync (issue #138)
rm -rf "$T/iw"; cp -r "$ROOT/demo-vault" "$T/iw"; cd "$T/iw"; cp "$MESH" tools/mesh.py
P=$(ls -d sources/P001-*); Q=$(ls -d sources/P002-*); E3=$(basename "$P"/P001-003-*.md .md); E5=$(basename "$P"/P001-005-*.md .md); F3=$(basename "$Q"/P002-003-*.md .md); F4=$(basename "$Q"/P002-004-*.md .md)
sed -i "/^- id:: P002-003$/a - supersedes:: [[$E3]] — measured where the first paper assumed" "$Q/$F3.md"
sed -i "/^- id:: P001-005$/a - superseded_by:: [[$F4]] — the later study settles it" "$P/$E5.md"; sed -i "/^- id:: P002-004$/a - supersedes:: [[P001-005]]" "$Q/$F4.md"
sed -i "/^- id:: P002-005$/a - supersedes:: [[no-such-card]] — a target that is not a card" "$Q"/P002-005-*.md
E7=$(basename "$P"/P001-007-*.md .md); sed -i "/^- id:: P002-006$/a - supersedes:: [[$E7|A title with a bracket, HxxC[DE], as copied from Linked from]] — settled by the later measurement" "$Q"/P002-006-*.md
(python3 tools/mesh.py build || true) > iw.txt 2>&1
grep -q "^3 inverse relations written by hand in Codes turned into the links meant: 2 forward links written on the other card, 1 already there (issue #138)$" iw.txt && pass "build corrects each inverse relation written by hand, and says how many" || { grep -n "inverse" iw.txt; tail -3 iw.txt; fail "build: inverse relations"; }
grep -qE "^- superseded_by:: \[\[$F3\]\] — measured where the first paper assumed$" "$P/$E3.md" && ! awk '/^## Linked from/{nextfile} /^- supersedes::/{f=1} END{exit !f}' "$Q/$F3.md" "$Q/$F4.md" && grep -q "^- supersedes:: " "$Q/$F3.md" && [ "$(grep -c '^- superseded_by::' "$P/$E5.md")" = 1 ] && pass "the forward link is written on the other card with its reason, once; the hand-written line is gone from Codes and build writes the inverse under Linked from" || { grep -n "supersede" "$P/$E3.md" "$P/$E5.md" "$Q/$F3.md" "$Q/$F4.md"; fail "build: forward link"; }
grep -qE "^- superseded_by:: \[\[P002-006-[a-z0-9-]+\]\] — settled by the later measurement$" "$P/$E7.md" && pass "a hand-written inverse whose link carries a title with a bracket in it is corrected too" || { grep -n "supersede" "$P/$E7.md" "$Q"/P002-006-*.md; fail "build: inverse with a bracketed label"; }
grep -q "^- supersedes:: \[\[no-such-card\]\]" "$Q"/P002-005-*.md && grep -q "P002-005: 'supersedes::' is the generated inverse of 'superseded_by::', not a link" iw.txt && pass "a hand-written inverse that names no card is left, and check still reports it" || { grep -n "P002-005" iw.txt | head -3; fail "build: inverse with no card"; }
sed -i "/^- supersedes:: \[\[no-such-card\]\]/d" "$Q"/P002-005-*.md; python3 tools/mesh.py build > iw2.txt 2>&1 || true
! grep -q "inverse relation" iw2.txt && ! grep -q "generated inverse" iw2.txt && pass "a second build finds nothing left to correct" || { grep -n "inverse" iw2.txt; fail "build: inverse relations, second run"; }
cd "$ROOT"

# 1.39.9: a card says which member of a class it is about (`- when:: [[<entity>]] = <name>`); two cards that name
# different members are not one quantity; `parallels` lists the results still to judge, by quantity
rm -rf "$T/mb"; cp -r "$ROOT/demo-vault" "$T/mb"; cd "$T/mb"; cp "$MESH" tools/mesh.py; S2=$(ls -d sources/P002*); S3=$(ls -d sources/P003*)
A="$S2/P002-090-capacity-2-0-at-30c-acetonitrile.md"; B="$S3/P003-090-capacity-3-0-at-30c-acetonitrile.md"
sed -e 's/^- id:: P002-002$/- id:: P002-090/' -e 's/= 3.9 ± 0.4/= 2.0 ± 0.1/' -e 's/= 25 degC/= 30 degC/' "$S2"/P002-002-*.md > "$A"
sed -e 's/^- id:: P003-004$/- id:: P003-090/' -e 's/= 3.9 ± 0.3/= 3.0 ± 0.1/' -e 's/= 25 degC/= 30 degC/' -e '/^- replicates::/d' "$S3"/P003-004-*.md > "$B"
(python3 tools/mesh.py check --all || true) > m1.txt 2>&1; python3 tools/mesh.py contradictions values > m1c.txt 2>&1 || true
grep -q "P003-090 and P002-090: parallel results from different sources" m1.txt && grep -q "say which on each card ('- when:: \[\[<the class>\]\] = <its name>'); \`mesh.py parallels\` lists them by quantity" m1.txt && grep -q "values:P002-090~P003-090" m1c.txt && pass "two results on one variable under the same conditions are parallel, and a possible contradiction when they differ" || { grep -n "P00[23]-090" m1.txt m1c.txt | head -5; fail "members: setup"; }
python3 tools/mesh.py parallels > m2.txt 2>&1 || { cat m2.txt; fail "parallels failed"; }
grep -q "^# Parallel results not yet judged: 1 pair in 1 quantity " m2.txt && grep -q "^1\. \[\[binding-capacity\]\] (observation) · solvent = acetonitrile; temperature = 30 degC · 2 cards from 2 sources · 1 pair not judged · 2 of its cards do not say which named thing they are about$" m2.txt && grep -q "^   - P002-090 · does not say which · 2.0 ± 0.1" m2.txt && grep -q '"next": 2' ledger/parallels.md && pass "parallels lists the results still to judge by quantity, with each card's value" || { cat m2.txt; fail "parallels list"; }
sed -i '/^- id:: P002-090$/a - when:: [[analyte-x]] = compound A (lot 1)' "$A"
(python3 tools/mesh.py check --all || true) > m3.txt 2>&1; python3 tools/mesh.py parallels > m3p.txt 2>&1
grep -q "P003-090 and P002-090: parallel results" m3.txt && grep -q "1 of its cards do not say which named thing they are about" m3p.txt && grep -q "^   - P002-090 · analyte-x: compound-a · " m3p.txt && pass "when only one card says which member it is about, the pair stays to be judged" || { cat m3p.txt; fail "members: one card says"; }
sed -i '/^- id:: P003-090$/a - when:: [[analyte-x]] = Compound B' "$B"
(python3 tools/mesh.py check --all || true) > m4.txt 2>&1; python3 tools/mesh.py contradictions values > m4c.txt 2>&1 || true; python3 tools/mesh.py parallels > m4p.txt 2>&1
! grep -q "P003-090 and P002-090" m4.txt && ! grep -q "values:P002-090~P003-090" m4c.txt && grep -q "^parallels: no parallel results wait to be judged\.$" m4p.txt && pass "two cards that name different members are not one quantity: no parallel pair, no possible contradiction" || { grep -n "090" m4.txt m4c.txt; cat m4p.txt; fail "members: told apart"; }
sed -i 's/^- when:: \[\[analyte-x\]\] = Compound B$/- when:: [[analyte-x]] = COMPOUND  a (another lot)/' "$B"
(python3 tools/mesh.py check --all || true) > m5.txt 2>&1
grep -q "P003-090 and P002-090: parallel results" m5.txt && pass "a member's name is read whatever its case, and without the note after it" || { grep -n "090" m5.txt; fail "members: one name two spellings"; }
sed -i 's/^- when:: \[\[analyte-x\]\] = compound A (lot 1)$/- when:: [[analyte-x]] = [[water]]/' "$A"; sed -i 's/^- when:: \[\[analyte-x\]\] = COMPOUND  a (another lot)$/- when:: [[analyte-x]] = Water (bulk)/' "$B"
(python3 tools/mesh.py check --all || true) > m6.txt 2>&1
grep -q "P003-090 and P002-090: parallel results" m6.txt && pass "a member named in words is the concept it is a name of, where the brain holds one" || { grep -n "090" m6.txt; fail "members: a name that is a concept"; }
python3 tools/mesh.py parallels > m7.txt 2>&1; python3 tools/mesh.py parallels 1 > m7b.txt 2>&1
grep -q "^1\. \[\[binding-capacity\]\]" m7.txt && grep -q "^- P003-090 · analyte-x: water · 3.0 ± 0.1" m7b.txt && grep -q "mesh.py parallels dismiss 1" m7b.txt && pass "a quantity keeps its number, and parallels <n> prints it in full with what to do" || { cat m7.txt m7b.txt; fail "parallels <n>"; }
python3 tools/mesh.py parallels dismiss 1 > m8.txt 2>&1 && fail "a group was dismissed with no reason" || { grep -q 'parallels dismiss: <n> "<why' m8.txt && pass "parallels dismiss asks for the reason" || { cat m8.txt; fail "parallels dismiss, no reason"; }; }
python3 tools/mesh.py parallels dismiss 1 "two different films, not one measurement" > m9.txt 2>&1; (python3 tools/mesh.py check --all || true) > m9c.txt 2>&1
grep -q "^parallels dismiss: 1 pair of group 1 (\[\[binding-capacity\]\]) recorded as not one quantity" m9.txt && grep -q "^- values:P002-090~P003-090 — .*: two different films, not one measurement$" ledger/contradictions.md && ! grep -q "P003-090 and P002-090" m9c.txt && pass "parallels dismiss records every open pair of a quantity as not one quantity, with the reason" || { cat m9.txt; fail "parallels dismiss"; }
C="$S2/P002-091-capacity-2-0-at-30c-acetonitrile-again.md"; sed -e 's/^- id:: P002-090$/- id:: P002-091/' -e '/^- when:: \[\[analyte-x\]\]/d' "$A" > "$C"; sed -i '/^- when:: \[\[analyte-x\]\]/d' "$A"
(python3 tools/mesh.py check --all || true) > m10.txt 2>&1
grep -q "P002-091: duplicates P002-090" m10.txt && sed -i '/^- id:: P002-090$/a - when:: [[analyte-x]] = compound A' "$A" && sed -i '/^- id:: P002-091$/a - when:: [[analyte-x]] = compound C' "$C" && (python3 tools/mesh.py check --all || true) > m11.txt 2>&1 && ! grep -q "duplicates P002-090" m11.txt && pass "two cards of one source with the same value are not duplicates when they name different members" || { grep -n "duplicates" m10.txt m11.txt; fail "members: same-source duplicates"; }
python3 tools/mesh.py parallels 999 > m12.txt 2>&1 && fail "an unknown group was printed" || { grep -q "no group is numbered 999" m12.txt && pass "parallels refuses a number that is not in the list" || { cat m12.txt; fail "parallels, unknown number"; }; }
cd "$ROOT"
# 1.43.1: a member's name keeps a bracket that begins it or stands inside it, and only a note after it, past a space,
# is dropped: (R)- and (S)-carvone, (+)- and (−)-limonene, 2-(methylthio)- and 2-(ethylthio)ethanol are two members each (issue #165)
rm -rf "$T/mbr"; cp -r "$ROOT/demo-vault" "$T/mbr"; cd "$T/mbr"; cp "$MESH" tools/mesh.py; S2=$(ls -d sources/P002*); S3=$(ls -d sources/P003*)
A="$S2/P002-090-capacity-2-0-at-30c-acetonitrile.md"; B="$S3/P003-090-capacity-3-0-at-30c-acetonitrile.md"
sed -e 's/^- id:: P002-002$/- id:: P002-090/' -e 's/= 3.9 ± 0.4/= 2.0 ± 0.1/' -e 's/= 25 degC/= 30 degC/' "$S2"/P002-002-*.md > "$A"
sed -e 's/^- id:: P003-004$/- id:: P003-090/' -e 's/= 3.9 ± 0.3/= 3.0 ± 0.1/' -e 's/= 25 degC/= 30 degC/' -e '/^- replicates::/d' "$S3"/P003-004-*.md > "$B"
paired() {  # true when the two cards, naming $1 and $2, are still one quantity to judge
  sed -i '/^- when:: \[\[analyte-x\]\]/d' "$A" "$B"
  sed -i "/^- id:: P002-090\$/a - when:: [[analyte-x]] = $1" "$A"; sed -i "/^- id:: P003-090\$/a - when:: [[analyte-x]] = $2" "$B"
  (python3 tools/mesh.py check --all || true) > mbr.txt 2>&1; grep -q "P003-090 and P002-090: parallel results" mbr.txt
}
! paired "(R)-carvone (L-carvone)" "(S)-carvone" && pass "a name that begins with a bracket is read whole: (R)- and (S)-carvone are two members" || { grep -n "090" mbr.txt; fail "members: a name that begins with a bracket"; }
paired "(R)-carvone (L-carvone)" "(R)-Carvone" && pass "the note after a name that begins with a bracket is still dropped, whatever the case" || { grep -n "090" mbr.txt; fail "members: a note after a bracketed name"; }
! paired "(+)-limonene" "(−)-limonene" && pass "(+)- and (−)-limonene are two members, not both limonene" || { grep -n "090" mbr.txt; fail "members: optical rotation signs"; }
paired "(-)-limonene" "(−)-limonene" && pass "a hyphen and a minus sign in a rotation sign are one name" || { grep -n "090" mbr.txt; fail "members: hyphen and minus sign"; }
! paired "2-(methylthio)ethanol" "2-(ethylthio)ethanol" && pass "a bracket inside a name is part of it: 2-(methylthio)ethanol and 2-(ethylthio)ethanol are two members" || { grep -n "090" mbr.txt; fail "members: a bracket inside a name"; }
paired "compound A (lot 1)" "Compound A" && pass "a note after a plain name, past a space, is dropped as before" || { grep -n "090" mbr.txt; fail "members: a note after a plain name"; }
! paired "α-pinene" "β-pinene" && pass "a Greek letter is part of a name: α- and β-pinene are two members" || { grep -n "090" mbr.txt; fail "members: Greek letters"; }
paired "α-pinene" "alpha-Pinene" && pass "a Greek letter and its name in Latin letters are one name: α-pinene is alpha-pinene" || { grep -n "090" mbr.txt; fail "members: Greek letter spelled out"; }
cd "$ROOT"

# 1.40.0: the abstracts of the works that cite the brain's sources, by DOI (Crossref, Europe PMC, OpenAlex on the
# user's key), the concepts each names, and `forward about`: has a later paper taken this up?
rm -rf "$T/fa"; cp -r "$ROOT/demo-vault" "$T/fa"; cd "$T/fa"; cp "$MESH" tools/mesh.py
cat > ledger/forward.json <<'EOF'
{
 "openalex": {},
 "searched": {},
 "works": {
  "W1": {"about": [], "authors": "A, B.", "cites": ["P001"], "doi": "10.5555/aa.1", "found": "2026-12-01", "kind": "article", "title": "Films after heating", "year": "2025"},
  "W2": {"about": [], "authors": "C, D.", "cites": ["P001", "P002"], "doi": "10.5555/bb.2", "found": "2026-12-01", "kind": "article", "title": "A second look at imprinted layers", "year": "2024"},
  "W3": {"about": [], "authors": "E, F.", "cites": ["P002"], "doi": "10.5555/cc.3", "found": "2026-12-01", "kind": "article", "title": "Notes on a method", "year": "2023"},
  "W4": {"about": [], "authors": "G, H.", "cites": ["P002"], "found": "2026-12-01", "kind": "article", "title": "A work with no DOI", "year": "2022"}
 }
}
EOF
cat > fxa.json <<'EOF'
{
 "api.crossref.org/works?filter=": {"message": {"items": [
   {"DOI": "10.5555/AA.1", "abstract": "<jats:title>Abstract</jats:title><jats:p>We measured the binding capacity of imprinted polymer films in water after heating and after cooling again. Swelling of the film in water explains the loss, which is fully reversed on cooling in every film we tested &amp; in both laboratories.</jats:p>"},
   {"DOI": "10.5555/cc.3", "abstract": "<jats:p>Too short to be an abstract.</jats:p>"}]}},
 "europepmc/webservices/rest/search": {"resultList": {"result": [
   {"doi": "10.5555/bb.2", "abstractText": "Quartz crystal microbalance measurements show that the temperature at which an imprinted layer is held changes how much analyte it takes up, and that the change depends on the solvent in which the layer is kept during the measurement."}]}},
 "api.openalex.org/works?filter=doi:": {"results": [
   {"doi": "https://doi.org/10.5555/cc.3", "abstract_inverted_index": {"The": [0], "equilibration": [1], "time": [2], "of": [3, 9], "a": [4], "batch": [5], "rebinding": [6], "assay": [7], "depends": [8], "the": [10, 13, 18], "film": [11, 19], "thickness": [12], "and": [14], "on": [15], "how": [16], "long": [17], "was": [20], "left": [21], "to": [22], "dry": [23], "before": [24], "it": [25], "is": [26], "placed": [27], "in": [28], "acetonitrile.": [29]}}]}
}
EOF
BRAIN_MESH_FIXTURES=fxa.json python3 tools/mesh.py forward abstracts > fa1.txt 2>&1 || { cat fa1.txt; fail "forward abstracts failed"; }
grep -q "^forward abstracts: 2 fetched (crossref 1, europepmc 1)\. Abstracts are now held for 2 of the 4 citing works; 1 has no DOI to ask by\.$" fa1.txt && grep -q "OpenAlex was not asked: it needs the user's own free key in OPENALEX_API_KEY" fa1.txt && pass "forward abstracts fetches by DOI from Crossref, then Europe PMC, and says OpenAlex needs the user's key" || { cat fa1.txt; fail "forward abstracts"; }
python3 - <<'PY' && pass "an abstract is kept as plain text without its markup or heading; a teaser is not taken for one; each work records the concepts its abstract names and the services asked" || fail "forward abstracts: what was recorded"
import json
a = json.load(open("ledger/forward-abstracts.json")); w = json.load(open("ledger/forward.json"))["works"]
assert set(a) == {"W1", "W2"}, set(a)
assert a["W1"]["from"] == "crossref" and a["W1"]["text"].startswith("We measured the binding capacity") and "<" not in a["W1"]["text"] and "& in both" in a["W1"]["text"], a["W1"]
assert {"binding-capacity", "water", "swelling", "imprinted-polymer-film"} <= set(w["W1"]["about"]), w["W1"]["about"]
assert {"quartz-crystal-microbalance", "temperature", "solvent"} <= set(w["W2"]["about"]), w["W2"]["about"]
assert w["W3"]["abstract_tried"] == ["crossref", "europepmc"] and "abstract_tried" not in w["W4"], w["W3"]
PY
BRAIN_MESH_FIXTURES=fxa.json python3 tools/mesh.py forward abstracts > fa2.txt 2>&1; grep -q "^forward abstracts: 0 fetched\. Abstracts are now held for 2 of the 4" fa2.txt && pass "a service is asked once for a work: a second run fetches nothing" || { cat fa2.txt; fail "forward abstracts, second run"; }
OPENALEX_API_KEY=testkey BRAIN_MESH_FIXTURES=fxa.json python3 tools/mesh.py forward abstracts > fa3.txt 2>&1; grep -q "^forward abstracts: 1 fetched (openalex 1)\. Abstracts are now held for 3 of the 4" fa3.txt && grep -q '"W3": {"date": ".*", "from": "openalex", "text": "The equilibration time of a batch rebinding assay depends of the film thickness' ledger/forward-abstracts.json && pass "with the user's key, OpenAlex is asked for what the other two did not have" || { cat fa3.txt; fail "forward abstracts with a key"; }
python3 tools/mesh.py forward about binding-capacity water > fb1.txt 2>&1
grep -q "^1 of the 4 works citing the brain's sources name \[\[binding-capacity\]\] and \[\[water\]\]\. Abstracts are on file for 3 of the 4; the rest are matched on their titles alone\.$" fb1.txt && grep -q "^- 2025 · .*Films after heating · doi:10.5555/aa.1 · cites P001 · abstract · not in the brain$" fb1.txt && pass "forward about lists the citing works whose title or abstract names every concept given" || { cat fb1.txt; fail "forward about"; }
python3 tools/mesh.py forward about swelling --since 2026 > fb2.txt 2>&1; grep -q "^0 of the 4 works" fb2.txt && grep -q "That is not 'nobody has done it'" fb2.txt && pass "when nothing on file names them, forward about says what that does and does not show" || { cat fb2.txt; fail "forward about, none"; }
python3 tools/mesh.py forward about no-such-concept > fb3.txt 2>&1 && fail "forward about took a name that is not a concept" || { grep -q "'no-such-concept' is not a concept in the brain" fb3.txt && pass "forward about refuses a name that is not a concept" || { cat fb3.txt; fail "forward about, unknown"; }; }
python3 tools/mesh.py propose heat-treatment "Holding a film above room temperature, invented for this test." --alias "heating" > /dev/null; python3 tools/mesh.py adopt heat-treatment --top "a test vault with no hierarchy" > fb4.txt 2>&1
python3 tools/mesh.py forward about heat-treatment > fb5.txt 2>&1; grep -q "^1 of the 4 works" fb5.txt && grep -q "Films after heating" fb5.txt && pass "a concept adopted later is looked for at once in the citing works' titles and abstracts" || { cat fb4.txt fb5.txt; fail "forward about after an adoption"; }
printf '{"api.openalex.org/works?filter=doi:": {"__http__": 429}, "api.crossref.org": {"message": {"items": []}}, "europepmc": {"resultList": {"result": []}}}' > fxb.json
python3 -c "import json; p='ledger/forward-abstracts.json'; d=json.load(open(p)); d.pop('W3'); json.dump(d, open(p,'w'))"
OPENALEX_API_KEY=testkey BRAIN_MESH_FIXTURES=fxb.json python3 tools/mesh.py forward abstracts --again > fa4.txt 2>&1 || true
grep -q "stopped: openalex: OpenAlex refused the request (HTTP 429): its allowance for today is spent" fa4.txt && ! grep -q "testkey" fa4.txt && grep -q "Abstracts are now held for 2 of the 4" fa4.txt && pass "a refusal by OpenAlex reads as a refusal, the key is never printed, and what was fetched is kept" || { cat fa4.txt; fail "forward abstracts, refused"; }
printf '{"api.openalex.org": {"__http__": 401}}' > fxc.json
BRAIN_MESH_FIXTURES=fxc.json python3 tools/mesh.py forward P001 > fa5.txt 2>&1 && fail "a refused forward search reported success" || { grep -q "^forward: OpenAlex refused the request (HTTP 401): without a key it gives a small shared daily allowance and no paging past a first page\. Set OPENALEX_API_KEY to the user's own free key" fa5.txt && ! grep -q "cannot be reached" fa5.txt && pass "a forward search refused for want of a key says so and says what ends it, where it used to read as an outage (issues #93, #117)" || { cat fa5.txt; fail "forward, refused"; }; }
cd "$ROOT"

# 1.41.0: the representation spaces of a field, as the vault's owner names them: which space each concept belongs to
# (set on a concept, inherited by all under it), the concepts about a mapping between two spaces, what makes each a
# space (its items, axes, measure of distance, dimensionality), and how many cards connect each pair.
rm -rf "$T/sp"; cp -r "$ROOT/demo-vault" "$T/sp"; cd "$T/sp"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py spaces > s0.txt 2>&1 && fail "spaces printed a table with no space named" || { grep -q "this vault names no spaces yet" s0.txt && grep -q 'spaces define <name> "<what it holds>"' s0.txt && pass "with no space named, spaces says what one is and how the user names it" || { cat s0.txt; fail "spaces, none named"; }; }
python3 tools/mesh.py spaces define material "The polymer film and what it is made of." > s1.txt 2>&1 && python3 tools/mesh.py spaces define response "What the film does: how much it binds and how fast." >> s1.txt 2>&1 && python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." --before material >> s1.txt 2>&1
python3 -c "import json; d=json.load(open('MESH.json'))['spaces']; assert list(d) == ['medium', 'material', 'response'], list(d)" && grep -q "^spaces: medium named (3 spaces: medium, material, response)" s1.txt && pass "spaces define names a space in MESH.json, in the order the user gives" || { cat s1.txt; fail "spaces define"; }
python3 tools/mesh.py spaces define none "not a space at all" > s2.txt 2>&1 && fail "a space was named 'none'" || pass "a space cannot be named none"
python3 tools/mesh.py spaces set imprinted-polymer-film,film-thickness material > s3.txt 2>&1 && python3 tools/mesh.py spaces set binding-capacity,equilibration-time response >> s3.txt 2>&1 && python3 tools/mesh.py spaces set solvent,temperature medium >> s3.txt 2>&1 && python3 tools/mesh.py spaces set swelling medium to material "how the medium changes the film" >> s3.txt 2>&1 && python3 tools/mesh.py spaces set batch-rebinding-assay,quartz-crystal-microbalance none "a method" >> s3.txt 2>&1 || { cat s3.txt; fail "spaces set failed"; }
grep -q "^- space:: material$" concepts/film-thickness.md && grep -q "^- space:: medium -> material — how the medium changes the film$" concepts/swelling.md && grep -q "^- space:: none — a method$" concepts/quartz-crystal-microbalance.md && grep -q "^swelling: about the mapping medium -> material" s3.txt && pass "spaces set writes the line on each concept named: a space, a mapping between two (typed 'to', written ->), or none with its reason" || { cat s3.txt; fail "spaces set"; }
python3 tools/mesh.py spaces set water plastic > s4.txt 2>&1 && fail "a concept was put in a space the vault does not name" || { grep -q "'plastic' is not a space this vault names (medium, material, response, or none; " s4.txt && pass "spaces set refuses a space the vault does not name" || { cat s4.txt; fail "spaces set, unknown"; }; }
python3 tools/mesh.py spaces set swelling material to material > s5.txt 2>&1 && fail "a mapping inside one space was taken without saying what it maps" || { grep -q 'a mapping inside one space needs saying what it maps' s5.txt && pass "a mapping inside one space needs saying what it maps" || { cat s5.txt; fail "spaces set, inside one space"; }; }
python3 - <<'PY'
import re
for f, par in (("water", "solvent"), ("acetonitrile", "solvent")):
    p = f"concepts/{f}.md"; t = open(p, encoding="utf-8").read()
    if "- broader::" not in t: t = t.replace("\n- kind::", f"\n- broader:: [[{par}]]\n- kind::", 1)
    open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py spaces > s6.txt 2>&1 || { cat s6.txt; fail "spaces failed"; }
grep -q "^# Spaces: 3, as the vault's owner names them$" s6.txt && grep -Eq "^medium +4 " s6.txt && grep -Eq "^material +2 " s6.txt && grep -Eq "^response +2 " s6.txt && pass "a concept takes the space of the nearest concept above it: water and acetonitrile are in the medium space with solvent" || { cat s6.txt; fail "spaces table: inheritance"; }
grep -Eq "^- medium \+ response: [0-9]+ cards in [0-9]+ sources$" s6.txt && grep -q "^Concepts about a mapping between two spaces (1, with 0 under them): \`swelling\` medium -> material$" s6.txt && grep -q "^In no space, and said so (a species, a method, a statistic): 2 concepts\.$" s6.txt && grep -q "^Not placed yet: 1 concepts" s6.txt && grep -q "^- \`analyte-x\`$" s6.txt && pass "the table counts the cards joining each pair of spaces, lists the concepts about a mapping, those in no space and those not placed" || { cat s6.txt; fail "spaces table"; }
python3 - <<'PY' && pass "the counts are the cards whose Codes name a concept of each space" || fail "spaces table: the counts are wrong"
import re, glob
sp = {"imprinted-polymer-film": "material", "film-thickness": "material", "binding-capacity": "response", "equilibration-time": "response", "solvent": "medium", "temperature": "medium", "water": "medium", "acetonitrile": "medium"}
n = {"medium+response": 0, "material+response": 0}; tot = {"medium": 0}
for f in glob.glob("sources/P*/P*-[0-9][0-9][0-9]-*.md"):
    t = open(f, encoding="utf-8").read()
    if re.search(r"^- retired::", t, re.M): continue
    codes = t.split("## Codes")[1].split("\n## ")[0]; s = {sp[x] for x in re.findall(r"\[\[([^\]|#]+)", codes) if x in sp}
    tot["medium"] += "medium" in s
    for k in n:
        a, b = k.split("+"); n[k] += a in s and b in s
out = open("s6.txt").read()
for k, v in n.items():
    a, b = k.split("+"); mo = re.search(rf"^- {a} \+ {b}: ([\d,]+) cards", out, re.M) or re.search(rf"^- {b} \+ {a}: ([\d,]+) cards", out, re.M); assert mo and int(mo.group(1).replace(",", "")) == v, (k, v, mo and mo.group(1))
mo = re.search(r"^medium +\d+ +([\d,]+) ", out, re.M); assert int(mo.group(1).replace(",", "")) == tot["medium"] > 0, (mo.group(1), tot)
PY
python3 tools/mesh.py spaces role imprinted-polymer-film items > s7.txt 2>&1 && python3 tools/mesh.py spaces role film-thickness axis >> s7.txt 2>&1 && python3 tools/mesh.py spaces role binding-capacity axis >> s7.txt 2>&1 || { cat s7.txt; fail "spaces role failed"; }
python3 tools/mesh.py spaces > s8.txt 2>&1; grep -q "^- space_role:: items$" concepts/imprinted-polymer-film.md && grep -A4 "^- material: The polymer film" s8.txt | grep -q "its items: \`imprinted-polymer-film\` ([0-9,]* cards)" && grep -A4 "^- material: The polymer film" s8.txt | grep -q "an axis its items vary along: \`film-thickness\`" && grep -A4 "^- response: " s8.txt | grep -q "its measure of how alike two items are: none named" && pass "spaces role marks a space's items, axes, measure of distance and dimensionality, and the table says which a space has none of" || { cat s7.txt s8.txt; fail "spaces role"; }
# 1.41.1: two measures of one space are not one measure; a number of channels is not the dimension in use; a mapping may lie inside a space
python3 tools/mesh.py spaces role binding-capacity distance "of amount bound" > r1.txt 2>&1 && python3 tools/mesh.py spaces role equilibration-time distance "of rate" >> r1.txt 2>&1 && python3 tools/mesh.py spaces role film-thickness nominal-dimension "one number per film" >> r1.txt 2>&1 || { cat r1.txt; fail "spaces role with what it is of"; }
python3 tools/mesh.py spaces > r2.txt 2>&1; grep -q "^- space_role:: distance — of amount bound$" concepts/binding-capacity.md && grep -A5 "^- response: " r2.txt | grep -Eq "its measure of how alike two items are: \`(binding-capacity|equilibration-time)\` \(of (amount bound|rate), [0-9,]+ cards\); \`(binding-capacity|equilibration-time)\` \(of (amount bound|rate), [0-9,]+ cards\)" && grep -A5 "^- material: " r2.txt | grep -q "how many separate channels or coordinates it has: \`film-thickness\` (one number per film, " && grep -A5 "^- material: " r2.txt | grep -q "how many dimensions its items actually occupy: none named" && pass "a role says what it is of, two distance measures of one space are shown apart, and nominal and effective dimension are separate marks" || { cat r1.txt; grep -A6 "^- response\|^- material" r2.txt; fail "labelled roles"; }
python3 tools/mesh.py spaces role film-thickness dimensionality > r3.txt 2>&1 && fail "the old single dimensionality mark was taken" || { grep -q "say which dimension" r3.txt && pass "spaces role asks which dimension is meant" || { cat r3.txt; fail "spaces role dimensionality"; }; }
python3 tools/mesh.py spaces role film-thickness axis > /dev/null 2>&1; python3 tools/mesh.py spaces role binding-capacity axis > /dev/null 2>&1; python3 tools/mesh.py spaces role equilibration-time clear > /dev/null 2>&1
python3 tools/mesh.py propose rebinding-model "A model that predicts how fast a film binds from how much it binds, invented for this test." > /dev/null; python3 tools/mesh.py adopt rebinding-model --top "a test vault with no hierarchy" > /dev/null 2>&1
python3 tools/mesh.py spaces set rebinding-model response to response "amount bound to rate" > r4.txt 2>&1 || { cat r4.txt; fail "a mapping inside one space failed"; }
python3 tools/mesh.py spaces response > r5.txt 2>&1; grep -q "^- space:: response -> response — amount bound to rate$" concepts/rebinding-model.md && grep -q "^Mappings inside this space (between two of its descriptions):$" r5.txt && grep -q "^- \`rebinding-model\`: amount bound to rate · 0 cards$" r5.txt && python3 tools/mesh.py spaces | grep -Eq "^response +2 " && pass "a mapping may lie inside one space, is listed under it with what it maps, and is not counted among its concepts" || { cat r4.txt r5.txt; fail "mapping inside a space"; }
python3 - <<'PY2'
p = "concepts/temperature.md"; t = open(p, encoding="utf-8").read(); t = t.replace("\n- kind::", "\n- space_role:: dimensionality\n- kind::", 1); open(p, "w", encoding="utf-8").write(t)
PY2
python3 tools/mesh.py spaces > r6.txt 2>&1; (python3 tools/mesh.py check || true) > r7.txt 2>&1; grep -q "a dimension, not said which: \`temperature\`" r6.txt && grep -q "temperature: its space_role 'dimensionality' does not say which dimension" r7.txt && pass "a dimensionality mark written by 1.41.0 is shown as not saying which, and check asks" || { grep -i "dimension" r6.txt r7.txt | head; fail "old dimensionality mark"; }
git checkout -q -- concepts/temperature.md 2>/dev/null || python3 -c "p='concepts/temperature.md'; t=open(p).read().replace('- space_role:: dimensionality\n',''); open(p,'w').write(t)"
python3 tools/mesh.py spaces role analyte-x items > s9.txt 2>&1 && fail "a role was given to a concept in no space" || { grep -q "analyte-x is in no space yet" s9.txt && pass "a role needs a concept that is in a space" || { cat s9.txt; fail "spaces role, unplaced"; }; }
python3 tools/mesh.py spaces medium > s10.txt 2>&1; grep -q "^# The medium space: What the film sits in while it is measured\.$" s10.txt && grep -q "^- \`solvent\` · 2 under it · " s10.txt && grep -q "^What makes it a space:$" s10.txt && pass "spaces <space> prints one space: where it is set, what is under each, what makes it a space" || { cat s10.txt; fail "spaces <space>"; }
python3 tools/mesh.py spaces medium response > s11.txt 2>&1; grep -q "^# medium and response$" s11.txt && grep -q "That a card names both does not say it relates them" s11.txt && grep -Eq "^- (temperature|solvent|water|acetonitrile) · (binding-capacity|equilibration-time): [0-9]+ cards in [0-9]+ sources$" s11.txt && grep -q "^Never named with the other space: " s11.txt && pass "spaces <space> <space> prints a link: the concept pairs named together and the concepts never named with the other space" || { cat s11.txt; fail "spaces pair"; }
python3 tools/mesh.py spaces medium material > s12.txt 2>&1; grep -q "^Concepts about this mapping: \`swelling\` (medium -> material)$" s12.txt && pass "a link lists the concepts that are about that mapping" || { cat s12.txt; fail "spaces pair, mapping"; }
python3 tools/mesh.py spaces set water material > /dev/null 2>&1; python3 tools/mesh.py spaces | grep -Eq "^material +3 " && python3 tools/mesh.py spaces clear water > s13.txt 2>&1 && python3 tools/mesh.py spaces | grep -Eq "^medium +4 " && pass "a line of its own overrides the concept above, and spaces clear takes it off again" || { cat s13.txt; fail "spaces clear"; }
python3 - <<'PY'
p = "concepts/water.md"; t = open(p, encoding="utf-8").read(); t = t.replace("\n- kind::", "\n- part_of:: [[imprinted-polymer-film]]\n- kind::", 1); open(p, "w", encoding="utf-8").write(t)
p = "concepts/analyte-x.md"; t = open(p, encoding="utf-8").read(); t = t.replace("\n- kind::", "\n- space:: plastic\n- space_role:: centre\n- kind::", 1); open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py spaces > s14.txt 2>&1; grep -q "^Under concepts of different spaces, so needing a line of their own (1): \`water\` (under imprinted-polymer-film, solvent)$" s14.txt && grep -q "^A space line names a space this vault does not: \`analyte-x\` (plastic)$" s14.txt && pass "a concept under two spaces, and a line naming no space of the vault, are listed" || { cat s14.txt; fail "spaces: clash and unknown"; }
python3 tools/mesh.py check > s15.txt 2>&1 || true; grep -q "analyte-x: its space line names 'plastic', which is not a space this vault names" s15.txt && grep -q "analyte-x: its space_role 'centre' is not a property of a space (items, axis, distance, nominal-dimension, effective-dimension, geometry, statistics) or of a mapping" s15.txt && pass "check warns of a space line or a role the vault does not know" || { grep -i "space" s15.txt | head; fail "check: spaces"; }
git checkout -q -- concepts 2>/dev/null || true
python3 tools/mesh.py build > s16.txt 2>&1 && python3 tools/mesh.py check > s17.txt 2>&1 && grep -q "^check: 0 errors" s17.txt && pass "a vault with space lines builds and checks clean" || { tail -5 s16.txt s17.txt; fail "build with spaces"; }
cd "$ROOT"

rm -rf "$T/sp2"; cp -r "$ROOT/demo-vault" "$T/sp2"; cd "$T/sp2"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py spaces define material "The polymer film and what it is made of." > /dev/null && python3 tools/mesh.py spaces set imprinted-polymer-film material > /dev/null
python3 tools/mesh.py propose film-porosity "The share of a film's volume that is pore, invented for this test." --kind variable --unit 1 > /dev/null; python3 tools/mesh.py adopt film-porosity --part-of imprinted-polymer-film > a1.txt 2>&1
python3 tools/mesh.py propose rinse-step "Washing a film between measurements, invented for this test." > /dev/null; python3 tools/mesh.py adopt rinse-step --top "a test vault with no hierarchy" > a2.txt 2>&1
! grep -q "In no space yet" a1.txt && grep -q "^In no space yet: rinse-step\\." a2.txt && python3 tools/mesh.py spaces | grep -Eq "^material +2 " && pass "a concept adopted under a placed concept is in its space at once; one adopted with nothing above it is reported as in no space yet" || { cat a1.txt a2.txt; fail "adopt and spaces"; }
cd "$ROOT"

# 1.42.0: the grid. Levels inside a space; the same properties for every space and for every transformation between
# two; a kind of a concept takes its property, a part of it does not; every cell printed, with its cards by kind.
rm -rf "$T/gr"; cp -r "$ROOT/demo-vault" "$T/gr"; cd "$T/gr"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py spaces define material "The polymer film and what it is made of." > /dev/null && python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." > /dev/null && python3 tools/mesh.py spaces define response "What the film does: how much it binds and how fast." > /dev/null
python3 tools/mesh.py spaces level response amount "How much is bound." > g1.txt 2>&1 && python3 tools/mesh.py spaces level response rate "How fast it binds." >> g1.txt 2>&1 || { cat g1.txt; fail "spaces level failed"; }
python3 -c "import json; d=json.load(open('MESH.json')); assert list(d['space_levels']['response']) == ['amount', 'rate'], d" && grep -q "^spaces: the response space has the level rate (amount, rate)" g1.txt && pass "spaces level names a description inside a space, kept in MESH.json" || { cat g1.txt; fail "spaces level"; }
python3 tools/mesh.py spaces level plastic amount "not a space at all" > g2.txt 2>&1 && fail "a level was named in a space the vault does not have" || pass "a level belongs to a space the vault names"
python3 tools/mesh.py spaces set binding-capacity response/amount > g3.txt 2>&1 && python3 tools/mesh.py spaces set equilibration-time response/rate >> g3.txt 2>&1 && python3 tools/mesh.py spaces set imprinted-polymer-film,film-thickness material >> g3.txt 2>&1 && python3 tools/mesh.py spaces set solvent,temperature medium >> g3.txt 2>&1 || { cat g3.txt; fail "spaces set with a level failed"; }
grep -q "^- space:: response/amount$" concepts/binding-capacity.md && grep -q "^binding-capacity: in the response space, at the level amount$" g3.txt && python3 tools/mesh.py spaces | grep -Eq "^response +2 " && pass "a concept is placed at a level of a space, and still counts in the space" || { cat g3.txt; fail "space/level"; }
python3 tools/mesh.py spaces set water response/speed > g4.txt 2>&1 && fail "a concept was placed at a level the space does not have" || { grep -q "'speed' is not a level of the response space (amount, rate)" g4.txt && pass "spaces set refuses a level the space does not have" || { cat g4.txt; fail "unknown level"; }; }
python3 tools/mesh.py spaces set swelling medium to material "how the medium changes the film" > /dev/null 2>&1
python3 tools/mesh.py spaces role swelling linearity > g5.txt 2>&1 || { cat g5.txt; fail "a property of a mapping failed"; }
grep -q "^- space_role:: linearity$" concepts/swelling.md && grep -q "^swelling: marked as the linearity of the mapping medium -> material" g5.txt && pass "a concept about a mapping takes a property of mappings" || { cat g5.txt; fail "map property"; }
python3 tools/mesh.py spaces role swelling distance > g6.txt 2>&1 && fail "a mapping was given a property of a space" || { grep -q "swelling is about the mapping medium -> material, and distance is a property of a space" g6.txt && pass "a property of a space is refused on a concept about a mapping" || { cat g6.txt; fail "space property on a mapping"; }; }
python3 tools/mesh.py spaces role film-thickness noise > g7.txt 2>&1 && fail "a concept in a space was given a property of a mapping" || { grep -q "film-thickness is in the material space, and noise is a property of a mapping between two" g7.txt && pass "a property of a mapping is refused on a concept in a space" || { cat g7.txt; fail "map property on a space concept"; }; }
python3 tools/mesh.py spaces role solvent axis "what the film sits in" > /dev/null 2>&1; python3 tools/mesh.py spaces role imprinted-polymer-film items > /dev/null 2>&1
python3 - <<'PY'
for f, line in (("water", "- broader:: [[solvent]]"), ("acetonitrile", "- broader:: [[solvent]]"), ("film-thickness", "- part_of:: [[imprinted-polymer-film]]")):
    p = f"concepts/{f}.md"; t = open(p, encoding="utf-8").read()
    if line not in t: t = t.replace("\n- kind::", f"\n{line}\n- kind::", 1)
    open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py spaces grid > g8.txt 2>&1 || { cat g8.txt; fail "spaces grid failed"; }
grep -q "^# The grid: 3 spaces and 1 transformations between them$" g8.txt && grep -q "^### medium: What the film sits in" g8.txt && grep -Eq "^  axis: \`solvent\` \(what the film sits in\) · 3 concepts · [0-9,]+ cards: " g8.txt && pass "a kind of a concept takes its property: water and acetonitrile are axis values with solvent" || { cat g8.txt; fail "grid: a kind inherits the property"; }
grep -Eq "^  items: \`imprinted-polymer-film\` · [0-9,]+ cards" g8.txt && ! grep -Eq "^  items: .*film-thickness|^  items: .* · 2 concepts" g8.txt && pass "a part of a concept does not take its property: film thickness is not an item with the film" || { grep "items" g8.txt; fail "grid: a part must not inherit"; }
grep -A3 "^### response: " g8.txt | grep -q "^  levels: amount (1 concepts); rate (1 concepts); no level said: 0 concepts$" && grep -A3 "^### response: " g8.txt | grep -q "^  nothing named: items, axis, distance, nominal-dimension, effective-dimension, geometry, statistics$" && pass "the grid prints a space's levels and the properties nothing is named for" || { grep -A4 "^### response" g8.txt; fail "grid: levels and empty cells"; }
grep -A3 "^### medium -> material$" g8.txt | grep -Eq "^  linearity: \`swelling\` · [0-9,]+ cards: " && grep -A3 "^### medium -> material$" g8.txt | grep -q "^  nothing named: selectivity, invariance, many-to-one, smoothness, dimension-change, noise, information, dynamics, plasticity, variation, alignment$" && pass "the grid prints each transformation with the properties named and not named" || { grep -A4 "^### medium -> material" g8.txt; fail "grid: transformation"; }
grep -q "^## Pairs of spaces with cards and no concept about the mapping between them$" g8.txt && grep -Eq "^- (material \+ response|medium \+ response): [0-9,]+ cards in [0-9]+ sources$" g8.txt && grep -Eq "^Spaces: [0-9]+ of 21 cells have a concept\. Transformations: 1 of 12\." g8.txt && pass "the grid lists the pairs of spaces with cards and no concept about their mapping, and counts the cells filled" || { tail -8 g8.txt; fail "grid: pairs and totals"; }
python3 - <<'PY' && pass "a cell's cards are those whose Codes name a concept of the cell, split into measured, asserted and open by card type" || fail "grid: the cell counts are wrong"
import re, glob
n = {"measured": 0, "asserted": 0, "open": 0}; tot = 0; G = {"observation": "measured", "claim": "asserted", "cited": "asserted", "definition": "asserted", "model": "asserted", "question": "open", "limitation": "open", "assumption": "open", "oddity": "open"}
for f in glob.glob("sources/P*/P*-[0-9][0-9][0-9]-*.md"):
    t = open(f, encoding="utf-8").read()
    if re.search(r"^- retired::", t, re.M): continue
    codes = t.split("## Codes")[1].split("\n## ")[0]
    if "swelling" in re.findall(r"\[\[([^\]|#]+)", codes):
        tot += 1; ty = re.search(r"^type: (\w+)", t, re.M).group(1)
        if ty in G: n[G[ty]] += 1
line = re.search(r"^  linearity: `swelling` · (.*)$", open("g8.txt").read(), re.M).group(1)
want = f"{tot:,} cards" + (": " + ", ".join(f"{n[g]:,} {g}" for g in ("measured", "asserted", "open") if n[g]) if tot else "")
assert tot > 0 and line == want, (line, want)
PY
python3 tools/mesh.py spaces cell medium to material linearity > g9.txt 2>&1; grep -q "^# medium -> material: linearity$" g9.txt && grep -Eq "^- \[\[P00[0-9]-[0-9]{3}-[^|]+\|P00[0-9]-[0-9]{3}\]\] · [a-z]+ · " g9.txt && pass "spaces cell lists the cards of one cell of a transformation, by kind" || { cat g9.txt; fail "spaces cell, transformation"; }
python3 tools/mesh.py spaces cell medium axis > g10.txt 2>&1; grep -q "^# medium: axis$" g10.txt && grep -q "^Concepts: \`solvent\` (what the film sits in) · 3 concepts$" g10.txt && pass "spaces cell lists the cards of one cell of a space" || { head -5 g10.txt; fail "spaces cell, space"; }
python3 tools/mesh.py spaces cell response distance > g11.txt 2>&1; grep -q "^Nothing is named for this cell" g11.txt && pass "an empty cell says nothing is named for it" || { cat g11.txt; fail "spaces cell, empty"; }
python3 tools/mesh.py spaces grid medium > g12.txt 2>&1; grep -q "^# The grid: the medium space$" g12.txt && grep -q "^### medium -> material$" g12.txt && ! grep -q "^### response" g12.txt && pass "spaces grid <space> prints one space and the transformations it is an end of" || { cat g12.txt; fail "grid of one space"; }
python3 tools/mesh.py spaces grid material response > g13.txt 2>&1; grep -q "^No concept of the brain is about a mapping between material and response" g13.txt && pass "spaces grid <from> <to> says when no concept is about that mapping" || { cat g13.txt; fail "grid of a pair with no mapping"; }
python3 tools/mesh.py propose rebinding-model "A model that predicts how fast a film binds from how much it binds, invented for this test." > /dev/null; python3 tools/mesh.py adopt rebinding-model --top "a test vault with no hierarchy" > /dev/null 2>&1
python3 tools/mesh.py spaces set rebinding-model response/amount to response/rate > g14.txt 2>&1 && python3 tools/mesh.py spaces grid | grep -q "^### response/amount -> response/rate$" && python3 tools/mesh.py spaces response | grep -q "^- \`rebinding-model\`: response/amount -> response/rate · 0 cards$" && pass "a mapping between two levels of one space needs no further word and is listed in the grid and under its space" || { cat g14.txt; python3 tools/mesh.py spaces response | tail -8; fail "mapping between levels"; }
python3 - <<'PY'
p = "concepts/analyte-x.md"; t = open(p, encoding="utf-8").read(); t = t.replace("\n- kind::", "\n- space:: response/speed\n- space_role:: noise\n- kind::", 1); open(p, "w", encoding="utf-8").write(t)
PY
(python3 tools/mesh.py check || true) > g15.txt 2>&1; grep -q "analyte-x: its space line names the level 'speed', which the response space does not have" g15.txt && grep -q "analyte-x: its space_role 'noise' is a property of a mapping, and its space line says it is in a space" g15.txt && pass "check warns of a level a space does not have, and of a property that does not fit the concept's kind" || { grep -i "analyte" g15.txt | head -4; fail "check: levels and kinds of property"; }
python3 -c "p='concepts/analyte-x.md'; t=open(p).read().replace('- space:: response/speed\n- space_role:: noise\n',''); open(p,'w').write(t)"
python3 tools/mesh.py build > g16.txt 2>&1 && python3 tools/mesh.py check > g17.txt 2>&1 && grep -q "^check: 0 errors" g17.txt && pass "a vault with levels, properties and mappings builds and checks clean" || { tail -4 g16.txt g17.txt; fail "build with the grid"; }
cd "$ROOT"

# 1.43.0: every concept card says where it sits, in its generated block; relations between concepts show the step they make
rm -rf "$T/sc"; cp -r "$ROOT/demo-vault" "$T/sc"; cd "$T/sc"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py build > /dev/null 2>&1; ! grep -q "^\*\*Space:\*\*" concepts/*.md && pass "a vault that names no spaces has no space line on its concept cards" || fail "a space line was written with no space named"
python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." > /dev/null && python3 tools/mesh.py spaces define material "The polymer film and what it is made of." > /dev/null && python3 tools/mesh.py spaces define response "What the film does: how much it binds and how fast." > /dev/null && python3 tools/mesh.py spaces level response amount "How much is bound." > /dev/null
python3 tools/mesh.py spaces set solvent,temperature medium > /dev/null && python3 tools/mesh.py spaces set imprinted-polymer-film,film-thickness material > /dev/null && python3 tools/mesh.py spaces set binding-capacity response/amount > /dev/null && python3 tools/mesh.py spaces set swelling medium to material > /dev/null && python3 tools/mesh.py spaces set quartz-crystal-microbalance none "a method" > /dev/null
python3 tools/mesh.py spaces role solvent axis "what the film sits in" > /dev/null && python3 tools/mesh.py spaces role swelling linearity > /dev/null
python3 - <<'PY'
for f, line in (("water", "- broader:: [[solvent]]"), ("temperature", "- affects:: [[binding-capacity]]"), ("temperature", "- affects:: [[swelling]]"), ("binding-capacity", "- affects:: [[temperature]]"), ("film-thickness", "- related:: [[imprinted-polymer-film]]")):
    p = f"concepts/{f}.md"; t = open(p, encoding="utf-8").read()
    if line not in t: t = t.replace("\n- kind::", f"\n{line}\n- kind::", 1)
    open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py build > sc1.txt 2>&1 || { tail -3 sc1.txt; fail "build with space lines failed"; }
auto() { awk '/<!--AUTO:START/{a=1} /<!--AUTO:END-->/{a=0} a' "$1" || true; }   # || true: a `grep -q` that has its match closes the pipe, and under pipefail awk's broken pipe would fail the test
auto concepts/water.md | grep -q "^\*\*Space:\*\* medium · axis (what the film sits in) · from \[\[solvent\]\] #space/medium$" && pass "a concept card says its space, its property and the concept it takes them from, with a tag for the graph" || { auto concepts/water.md | head -4; fail "space line, inherited"; }
auto concepts/binding-capacity.md | grep -q "^\*\*Space:\*\* response, level amount #space/response$" && auto concepts/swelling.md | grep -q "^\*\*About the transformation:\*\* medium → material · linearity #space/transformation$" && auto concepts/quartz-crystal-microbalance.md | grep -q "^\*\*Space:\*\* none (a method) #space/none$" && auto concepts/analyte-x.md | grep -q "^\*\*Space:\*\* not placed yet" && pass "the line gives a level, a transformation and its property, no space with its reason, and not placed yet" || { for f in binding-capacity swelling quartz-crystal-microbalance analyte-x; do auto concepts/$f.md | grep "Space\|transformation"; done; fail "space line, the other kinds"; }
auto concepts/temperature.md | grep "^\*\*Across spaces:\*\* " | grep -q "affects \[\[binding-capacity\]\] (medium → response/amount)" && auto concepts/temperature.md | grep "^\*\*Across spaces:\*\* " | grep -q "affects \[\[swelling\]\] (medium → \[medium → material\])" && ! auto concepts/film-thickness.md | grep "Across spaces" | grep -q "imprinted-polymer-film" && pass "a relation to a concept placed elsewhere shows the step it makes; one inside the same place shows none" || { auto concepts/temperature.md | grep Across; fail "across spaces"; }
cp concepts/water.md w1.md; python3 tools/mesh.py build > /dev/null 2>&1; cmp -s concepts/water.md w1.md && python3 tools/mesh.py check > sc2.txt 2>&1 && grep -q "^check: 0 errors" sc2.txt && pass "the cards build the same a second time and check clean" || { tail -3 sc2.txt; fail "space lines: check"; }
python3 tools/mesh.py spaces grid > sc3.txt 2>&1; grep -Eq "^## Relations the concept cards state from one space to another \([0-9]+\)$" sc3.txt && grep -E "^- medium -> response: [0-9]+ \(affects [0-9]+\): " sc3.txt | grep -q "\`temperature\` affects \`binding-capacity\`" && grep "^Running back along the sequence (feedback, or a link to check): " sc3.txt | grep -q "\`binding-capacity\` affects \`temperature\`" && pass "the grid counts the relations stated between spaces and lists those that run back along the sequence" || { sed -n '/^## Relations/,/^## Pairs/p' sc3.txt; fail "grid: stated relations"; }
python3 tools/mesh.py spaces colours > sc4.txt 2>&1 && fail "colours were written with no .obsidian folder" || { grep -q "no .obsidian folder yet" sc4.txt && pass "spaces colours asks for the vault to be opened in Obsidian first" || { cat sc4.txt; fail "colours, no folder"; }; }
mkdir -p .obsidian; printf '{"showTags": true, "colorGroups": [{"query": "path:sources", "color": {"a": 1, "rgb": 1}}, {"query": "tag:#space/old", "color": {"a": 1, "rgb": 2}}]}' > .obsidian/graph.json
python3 tools/mesh.py spaces colours > sc5.txt 2>&1 && python3 -c "
import json; g = json.load(open('.obsidian/graph.json')); q = [x['query'] for x in g['colorGroups']]
assert g['showTags'] is True and q == ['path:sources', 'tag:#space/medium', 'tag:#space/material', 'tag:#space/response', 'tag:#space/transformation'], q
assert len({x['color']['rgb'] for x in g['colorGroups'][1:]}) == 4" && pass "spaces colours gives each space a colour in Obsidian's graph and keeps the user's own groups and settings" || { cat sc5.txt .obsidian/graph.json; fail "spaces colours"; }
cd "$ROOT"

# issue #146: a concept's knowledge in time. Hub facts go in at their year, tidy --facts puts a hub oldest first,
# chronology --arc and --brain tell one concept's history, the hub shows a timeline, and report chronology lays the brain out in time
cp -r "$ROOT/demo-vault" "$T/chr"; cd "$T/chr"; cp "$MESH" tools/mesh.py
C=concepts/binding-capacity.md
python3 - <<'PY'
p = "concepts/binding-capacity.md"; t = open(p, encoding="utf-8").read()
a = next(l for l in t.splitlines(True) if l.startswith("- In [[water]]")); b = next(l for l in t.splitlines(True) if l.startswith("- In [[acetonitrile]]"))
assert t.index(a) < t.index(b)
open(p, "w", encoding="utf-8").write(t.replace(a, "@@A").replace(b, a).replace("@@A", b))  # the 2023 fact put before the 2021 one
PY
python3 tools/mesh.py chronology > c1.txt 2>&1; grep -q "binding-capacity: 2 of 2 facts out of place" c1.txt && pass "chronology names a hub whose What is known is not oldest first" || { tail -8 c1.txt; fail "hub order not raised"; }
python3 tools/mesh.py health > h1.txt 2>&1; grep -A1 "not oldest first" h1.txt | grep -q "binding-capacity" && pass "health lists it too" || { grep -A2 "oldest" h1.txt; fail "health hub order"; }
python3 tools/mesh.py tidy --facts > t1.txt 2>&1
W=$(grep -n "^- In \[\[water\]\]" $C | cut -d: -f1); A=$(grep -n "^- In \[\[acetonitrile\]\]" $C | cut -d: -f1)
[ "$W" -lt "$A" ] && grep -q "ordered binding-capacity: 2 of 2 facts moved" t1.txt && pass "tidy --facts puts the facts oldest first, a fact resting on a finding at the year its evidence begins" || { cat t1.txt; sed -n '/What is known/,/^## R/p' $C; fail "tidy --facts"; }
python3 tools/mesh.py tidy --facts > t2.txt 2>&1; grep -q "^tidy --facts: 0 hubs" t2.txt && pass "tidy --facts run again changes nothing" || { cat t2.txt; fail "tidy --facts twice"; }
P=$(ls -d sources/P001-*); E5=$(basename "$P"/P001-005-*.md .md); Q=$(ls -d sources/P003-*); G3=$(basename "$Q"/P003-003-*.md .md)
cat > "$P/P001_progress.md" <<NOTE
# P001 progress

## Hub facts
- [[binding-capacity]] :: Capacity falls as films swell in hot water — [[$E5]]
NOTE
cat > "$Q/P003_progress.md" <<NOTE
# P003 progress

## Hub facts
- [[binding-capacity]] :: Capacity recovers on cooling — [[$G3]]
NOTE
python3 tools/mesh.py handover P003 --apply > ho1.txt 2>&1; python3 tools/mesh.py handover P001 --apply > ho2.txt 2>&1
facts=$(sed -n '/^## What is known/,/^## /p' $C | grep "^- " | cut -c1-24 | tr '\n' '|')
[ "$facts" = "- In [[water]] it falls |- Capacity falls as film|- In [[acetonitrile]] it|- Capacity recovers on c|" ] && pass "handover puts each hub fact in at its year, not at the end (issue #146)" || { echo "$facts"; cat ho1.txt ho2.txt; fail "handover fact order"; }
F=$(ls "$P"/P001-011-*.md); sed -i "s|^- id:: P001-011$|- id:: P001-011\n- superseded_by:: [[$G3]] — the heat-then-cool cycle measured it|" "$F"
python3 tools/mesh.py build > b1.txt 2>&1; grep -q "check: 0 errors" b1.txt && pass "the vault builds clean with the facts in order and a claim superseded" || { grep -E "^ERROR" b1.txt | head -3; fail "build"; }
grep -q "^\*\*Timeline:\*\* 2020s: \[\[P001-[^]]*|P001\]\] 2021 ([0-9]*), \[\[P002-[^]]*|P002\]\] 2023" $C && pass "the hub's generated block shows its sources as a timeline by decade" || { grep -n "Timeline\|Evidence published" $C; fail "timeline line"; }
grep -q "^\*\*Superseded:\*\* \[\[P001-011[^]]*\]\] (2021) by \[\[P003-003[^]]*\]\] (2026)" $C && pass "and the claims later work overtook" || { grep -n "Superseded" $C; fail "superseded line"; }
python3 tools/mesh.py chronology binding-capacity --arc > a1.txt 2>&1
y1=$(grep -n "^2021$" a1.txt | cut -d: -f1); y2=$(grep -n "^2023$" a1.txt | cut -d: -f1); y3=$(grep -n "^2026$" a1.txt | cut -d: -f1)
[ -n "$y1" ] && [ "$y1" -lt "$y2" ] && [ "$y2" -lt "$y3" ] && grep -q "^  source     P001 " a1.txt && grep -q "^  fact       Capacity falls as films swell" a1.txt && pass "chronology --arc tells the concept's history year by year: sources and hub facts" || { cat a1.txt; fail "arc"; }
sed -n "/^2026$/,\$p" a1.txt | grep -q "^  overtook   P003-003 (2026) overtook P001-011 (2021)" && pass "a superseded claim appears at the year of the work that overtook it" || { cat a1.txt; fail "arc overtook"; }
grep -q "^  K001 \[probable\] evidence 2021 to 2026" a1.txt && grep -q "grades: 2026-11-20 probable" a1.txt && pass "and the findings on it, with the years of their evidence and their grades over time" || { cat a1.txt; fail "arc findings"; }
python3 tools/mesh.py chronology binding-capacity --brain > a2.txt 2>&1; grep -q "^  reviewed   X001 P003" a2.txt && grep -q "^  read       P001 " a2.txt && pass "chronology --brain tells it by the dates the brain learnt each thing" || { cat a2.txt; fail "arc brain"; }
python3 tools/mesh.py chronology no-such-concept --arc > a3.txt 2>&1 && fail "--arc took an unknown concept" || pass "chronology --arc refuses a name that is not a concept"
python3 tools/mesh.py report chronology > r1.txt 2>&1; R=$(ls reports/*-chronology.md)
grep -q "^## Sources by decade of publication$" $R && grep -q "^## Claims later work overtook (1)$" $R && grep -q "^## Hubs whose 'What is known' is not oldest first (0)$" $R && pass "report chronology lays the brain out in time" || { cat $R; fail "report chronology"; }
python3 tools/mesh.py report chronology binding-capacity > r2.txt 2>&1; R2=$(ls reports/*-chronology-binding-capacity.md)
grep -q "^### 2021$" $R2 && grep -q "^- \*\*source\*\* \[\[P001-[^]]*|P001\]\]" $R2 && grep -q "^- \*\*fact\*\* In \[\[water\]\]" $R2 && pass "report chronology <concept> writes the concept's history with its links kept" || { cat $R2; fail "report chronology concept"; }
cd "$ROOT"

# issue #147: build never marks a reference card held by a source that cites it (a data paper citing its own deposit)
cp -r "$ROOT/demo-vault" "$T/sh147"; cd "$T/sh147"; cp "$MESH" tools/mesh.py; mkdir -p references
cat > references/R0001-smith-2021-deposit.md <<'CARD'
---
type: reference
status: not-held
updated: 2026-12-09
---
# Smith & Jones (2021) Temperature dependence of analyte X binding by an imprinted polymer film

## Codes
- id:: R0001
- authors:: Smith, A.; Jones, B.
- year:: 2021
- title:: Temperature dependence of analyte X binding by an imprinted polymer film
- doi:: 10.5281/zenodo.0000001
- kind:: misc
- cited_by:: [[P001]] ref 1 — the data deposit of the same name
CARD
python3 tools/mesh.py build > b147.txt 2>&1; Z=references/R0001-smith-2021-deposit.md
! grep -q "^status: held" $Z && ! grep -q "^- held::" $Z && ! grep -q "which cites it, so it cannot be that source" b147.txt && grep -q "check: 0 errors" b147.txt && pass "build does not mark a work held as the source that cites it, though author, year and title match (issue #147)" || { sed -n 1,5p $Z; grep -E "held|ERROR" b147.txt | head -4; fail "self-held"; }
cd "$ROOT"

# 1.45.0: the worklist for stating relations between two spaces; a low-priority statistic in no space is not a parallel
# quantity; a running head is not text to scan
rm -rf "$T/rl"; cp -r "$ROOT/demo-vault" "$T/rl"; cd "$T/rl"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." > /dev/null && python3 tools/mesh.py spaces define response "What the film does: how much it binds and how fast." > /dev/null
python3 tools/mesh.py spaces set solvent,temperature,water,acetonitrile medium > /dev/null && python3 tools/mesh.py spaces set binding-capacity,equilibration-time response > /dev/null
python3 tools/mesh.py spaces relations medium to response > rl1.txt 2>&1 || { cat rl1.txt; fail "spaces relations failed"; }
grep -q "^# Relations to write: medium to response$" rl1.txt && grep -Eq "^- \`solvent\` · \`binding-capacity\`: [0-9]+ observation cards in 3 sources \([0-9]+ cards in all\): P001-00[0-9], " rl1.txt && ! grep -q "^- \`temperature\` · \`binding-capacity\`" rl1.txt && grep -Eq "[0-9]+ pairs of the two already have one" rl1.txt && pass "spaces relations lists the pairs of concepts that observation cards of two sources name together and no concept card relates, with the cards, and leaves out a pair already related" || { cat rl1.txt; fail "spaces relations"; }
grep -q "An affects line cites the cards it rests on" rl1.txt && pass "the worklist says how a relation is written and that naming two concepts together does not relate them" || fail "spaces relations: how to write"
python3 - <<'PY'
p = "concepts/solvent.md"; t = open(p, encoding="utf-8").read(); t = t.replace("\n- kind::", "\n- affects:: [[binding-capacity]] — tested: water against acetonitrile, [[P002-002]]\n- kind::", 1); open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py spaces relations medium to response > rl2.txt 2>&1; ! grep -q "^- \`solvent\` · \`binding-capacity\`" rl2.txt && pass "a pair leaves the worklist once a concept card states the relation" || { cat rl2.txt; fail "spaces relations: stated pair"; }
python3 tools/mesh.py spaces relations medium to plastic > rl3.txt 2>&1 && fail "relations were listed for a space the vault does not name" || pass "spaces relations asks for two spaces the vault names"
python3 tools/mesh.py spaces relations medium to response --limit 1 > rl4.txt 2>&1; python3 tools/mesh.py spaces relations medium to response --all > rl5.txt 2>&1
[ "$(grep -c '^- `' rl4.txt)" = 1 ] && grep -Eq "^- … and [0-9]+ more \(\`mesh.py spaces relations medium to response --all\` lists every one\)$" rl4.txt && pass "spaces relations --limit lists the first N pairs, and the rest line names --all (1.49.1)" || { cat rl4.txt; fail "spaces relations --limit"; }
[ "$(grep -c '^- `' rl5.txt)" -ge 2 ] && [ "$(grep -c '^- `' rl5.txt)" = "$(( $(grep -c '^- `' rl4.txt) + $(grep -oE '^- … and [0-9]+ more' rl4.txt | grep -oE '[0-9]+') ))" ] && ! grep -q "^- … and" rl5.txt && pass "spaces relations --all lists every pair, with no rest line (1.49.1)" || { cat rl5.txt; fail "spaces relations --all"; }
cd "$ROOT"
rm -rf "$T/rh"; cp -r "$ROOT/demo-vault" "$T/rh"; cd "$T/rh"; cp "$MESH" tools/mesh.py; S1=$(ls -d sources/P001*)
python3 tools/mesh.py propose film-journal "A journal, invented for this test." --alias "Journal of Film Science" > /dev/null; python3 tools/mesh.py adopt film-journal --top "a test vault with no hierarchy" > /dev/null 2>&1
cat >> $S1/P001_text.md <<'TXT'

Journal of Film Science 12 (2021) 101 ^b0201

Journal of Film Science 12 (2021) 102 ^b0202

Journal of Film Science 12 (2021) 103 ^b0203

We thank the editors of the Journal of Film Science for the suggestion that a film left in water overnight be weighed again before it is heated, which is how the second series of measurements came to be made. ^b0204
TXT
python3 tools/mesh.py scan P001 > rh1.txt 2>&1; grep -q "^\[\[film-journal\]\] — 1 passage with no card about it" rh1.txt && grep -q "b0204" rh1.txt && ! grep -q "b020[123]" rh1.txt && pass "a short paragraph that recurs with only its numbers changing is a running head, and the concept scan leaves it out" || { cat rh1.txt | head -12; fail "scan: running heads"; }
cd "$ROOT"

# 1.46.0: a mapping measured at more than one later stage: each card counts in the transformation its own concepts show
rm -rf "$T/an"; cp -r "$ROOT/demo-vault" "$T/an"; cd "$T/an"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." > /dev/null && python3 tools/mesh.py spaces define material "The polymer film and what it is made of." > /dev/null && python3 tools/mesh.py spaces define response "What the film does: how much it binds and how fast." > /dev/null
python3 tools/mesh.py spaces set solvent,temperature,water,acetonitrile medium > /dev/null && python3 tools/mesh.py spaces set imprinted-polymer-film,film-thickness material > /dev/null && python3 tools/mesh.py spaces set binding-capacity,equilibration-time response > /dev/null
python3 tools/mesh.py spaces define any "everything at once" > an0.txt 2>&1 && fail "a space was named any" || pass "a space cannot be named any"
python3 tools/mesh.py spaces set swelling medium to any > an1.txt 2>&1 && python3 tools/mesh.py spaces role swelling linearity >> an1.txt 2>&1 || { cat an1.txt; fail "spaces set <from> to any failed"; }
grep -q "^- space:: medium -> any$" concepts/swelling.md && grep -q "^swelling: about the mapping medium -> any" an1.txt && pass "a concept can be about a mapping from a space to any later stage" || { cat an1.txt; fail "to any"; }
python3 tools/mesh.py spaces set swelling any to medium > an2.txt 2>&1 && fail "a mapping was set from any" || pass "any is only the far end of a mapping"
python3 tools/mesh.py spaces set film-thickness any > an3.txt 2>&1 && fail "a concept was placed in a space called any" || pass "a concept cannot be placed in any"
python3 tools/mesh.py spaces grid > an4.txt 2>&1 || { cat an4.txt; fail "grid with a mapping to any failed"; }
python3 - <<'PY' && pass "each card naming the concept counts in the transformation to each later space it names, and in none it does not name" || { grep -A3 "^### medium" an4.txt; fail "to any: the cells are wrong"; }
import re, glob
sp = {"imprinted-polymer-film": "material", "film-thickness": "material", "binding-capacity": "response", "equilibration-time": "response"}
want = {"material": 0, "response": 0, "any": 0}
for f in glob.glob("sources/P*/P*-[0-9][0-9][0-9]-*.md"):
    t = open(f, encoding="utf-8").read()
    if re.search(r"^- retired::", t, re.M): continue
    names = set(re.findall(r"\[\[([^\]|#]+)", t.split("## Codes")[1].split("\n## ")[0]))
    if "swelling" not in names: continue
    later = {sp[x] for x in names if x in sp}
    for s in (later or {"any"}): want[s] += 1
out = open("an4.txt").read()
for s, n in want.items():
    mo = re.search(rf"^### medium -> {s}[^\n]*\n(?:  [^\n]*\n)*?  linearity: `swelling` · ([\d,]+) cards", out, re.M)
    assert (int(mo.group(1).replace(",", "")) if mo else 0) == n, (s, n, mo and mo.group(1))
assert want["material"] > 0 and want["response"] > 0, want
PY
auto() { awk '/<!--AUTO:START/{a=1} /<!--AUTO:END-->/{a=0} a' "$1" || true; }   # || true: a `grep -q` that has its match closes the pipe, and under pipefail awk's broken pipe would fail the test
python3 tools/mesh.py build > /dev/null 2>&1; auto concepts/swelling.md | grep -q "^\*\*About the transformation:\*\* medium → any later space (each card says which, by the concepts it names) · linearity #space/transformation$" && python3 tools/mesh.py check > an5.txt 2>&1 && grep -q "^check: 0 errors" an5.txt && ! grep -q "swelling: its space line names" an5.txt && pass "the concept card says so, and check does not take any for an unknown space" || { auto concepts/swelling.md | head -3; grep swelling an5.txt; fail "to any: card line and check"; }
python3 tools/mesh.py spaces medium response > an6.txt 2>&1; grep -q "^Concepts about this mapping: \`swelling\` (medium -> any)$" an6.txt && python3 tools/mesh.py spaces cell medium to response linearity | grep -q "^# medium -> response: linearity$" && pass "the link between two spaces lists a concept that maps to any, and its cell can be opened" || { cat an6.txt; fail "to any: pair view and cell"; }
cd "$ROOT"

# 1.47.0: the new structures are kept up: a line at every sync and health check, what moved said at build, merges
# carrying a concept's place, and the vault's own instructions
rm -rf "$T/mt"; cp -r "$ROOT/demo-vault" "$T/mt"; cd "$T/mt"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py health > mt0.txt 2>&1; ! grep -q "Concepts in no space\|^Spaces: " mt0.txt && pass "a vault that names no spaces hears nothing about them" || fail "health spoke of spaces with none named"
python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." > /dev/null && python3 tools/mesh.py spaces define material "The polymer film and what it is made of." > /dev/null && python3 tools/mesh.py spaces define response "What the film does: how much it binds and how fast." > /dev/null
python3 tools/mesh.py spaces set solvent,temperature medium > /dev/null && python3 tools/mesh.py spaces set imprinted-polymer-film,film-thickness material > /dev/null && python3 tools/mesh.py spaces set binding-capacity,equilibration-time response > /dev/null && python3 tools/mesh.py spaces set swelling medium to material > /dev/null && python3 tools/mesh.py spaces set batch-rebinding-assay,quartz-crystal-microbalance none "a method" > /dev/null
python3 - <<'PY'
for f, line in (("water", "- broader:: [[solvent]]"), ("acetonitrile", "- broader:: [[solvent]]")):
    p = f"concepts/{f}.md"; t = open(p, encoding="utf-8").read(); t = t.replace("\n- kind::", f"\n{line}\n- kind::", 1); open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py health > mt1.txt 2>&1; grep -q "^Concepts in no space: 1 (analyte-x)\. Show the user the list" mt1.txt && pass "health says at its top how many concepts are in no space, and which" || { head -4 mt1.txt; fail "health: concepts in no space"; }
grep -q "^## Concepts about a mapping between two spaces with no property marked .* (1)$" mt1.txt && grep -q "^  swelling (medium -> material)$" mt1.txt && grep -Eq "^## Concepts with no parent link .* \([0-9]+\)$" mt1.txt && grep -Eq "^## Parallel results nobody has judged, by quantity .* \([0-9]+\)$" mt1.txt && pass "health lists the queues that decay unseen: concepts with no parent, mappings with no property, parallels not judged" || { grep "^## " mt1.txt | head -8; fail "health: the queues"; }
python3 tools/mesh.py spaces set analyte-x none "the thing bound, a condition here" > /dev/null; python3 tools/mesh.py health | head -3 | grep -q "^Spaces: every one of the [0-9]* concepts is placed\.$" && pass "and says so when every concept is placed" || fail "health: all placed"
python3 tools/mesh.py build > mt2.txt 2>&1; [ -f index/spaces.json ] && ! grep -q "changed place since the last build" mt2.txt && cp index/spaces.json sj1.json && python3 tools/mesh.py build > /dev/null 2>&1 && cmp -s index/spaces.json sj1.json && pass "build records each concept's place, the same every time nothing changes" || { tail -3 mt2.txt; fail "index/spaces.json"; }
python3 - <<'PY'
p = "concepts/water.md"; t = open(p, encoding="utf-8").read(); t = t.replace("- broader:: [[solvent]]", "- part_of:: [[imprinted-polymer-film]]", 1); open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py build > mt3.txt 2>&1; grep -q "^spaces: 1 concept changed place since the last build without a line of its own, by a changed parent, a merge or a retirement: water (was medium, now material)\. Tell the user" mt3.txt && pass "build says when a changed parent moved a concept to another space" || { grep -i "spaces" mt3.txt; tail -2 mt3.txt; fail "build: silent move"; }
python3 tools/mesh.py build > mt4.txt 2>&1; ! grep -q "changed place since the last build" mt4.txt && pass "and says it once" || fail "build repeated the move"
python3 tools/mesh.py spaces set acetonitrile response > /dev/null; python3 tools/mesh.py build > mt5.txt 2>&1; ! grep -q "changed place since the last build" mt5.txt && pass "a concept the user placed is not reported as moved" || { grep spaces mt5.txt; fail "build: a deliberate placement"; }
python3 tools/mesh.py propose rinse-water "Water used to rinse a film, invented for this test." > /dev/null; python3 tools/mesh.py adopt rinse-water --top "a test vault with no hierarchy" > /dev/null 2>&1
python3 tools/mesh.py propose wash-water "Water used to wash a film, invented for this test." > /dev/null; python3 tools/mesh.py adopt wash-water --top "a test vault with no hierarchy" > /dev/null 2>&1
python3 tools/mesh.py spaces set wash-water medium > /dev/null && python3 tools/mesh.py spaces role wash-water axis "how the film was washed" > /dev/null
python3 tools/mesh.py merge rinse-water wash-water > mt6.txt 2>&1; grep -q "^- space:: medium$" concepts/rinse-water.md && grep -q "^- space_role:: axis — how the film was washed$" concepts/rinse-water.md && grep -q "^merge: rinse-water takes space:: medium and space_role:: axis — how the film was washed from wash-water\.$" mt6.txt && pass "a merge carries the space and the property of the concept folded in to the one kept" || { cat mt6.txt; grep "space" concepts/rinse-water.md; fail "merge: space lines"; }
python3 tools/mesh.py propose soak-water "Water a film is soaked in, invented for this test." > /dev/null; python3 tools/mesh.py adopt soak-water --top "a test vault with no hierarchy" > /dev/null 2>&1; python3 tools/mesh.py spaces set soak-water material > /dev/null
python3 tools/mesh.py merge rinse-water soak-water > mt7.txt 2>&1; grep -q "^merge: soak-water says 'space:: material' and rinse-water says 'space:: medium'; rinse-water's line stands" mt7.txt && grep -q "^- space:: medium$" concepts/rinse-water.md && pass "where the two are placed differently the kept concept's line stands, and the merge says so" || { cat mt7.txt; fail "merge: differing space lines"; }
python3 "$MESH" upgrade . > /dev/null 2>&1; grep -q "^\*\*Spaces are the user's statements\.\*\*" CLAUDE.md && grep -q "Concepts in no space" CLAUDE.md && grep -q "MESH.json\` settings, with the spaces and their levels" CLAUDE.md && pass "the instructions the tooling writes into a vault say what spaces are, whose they are, and what to do when concepts are in none" || { grep -n -i "space" CLAUDE.md | head; fail "CLAUDE.md: spaces"; }
mkdir -p .obsidian; python3 tools/mesh.py spaces define extra "A further space, invented for this test." | grep -q "spaces colours\` gives it a colour in Obsidian's graph" && pass "naming a space reminds of the graph colours where the vault is open in Obsidian" || fail "spaces define: colours hint"
cd "$ROOT"

# 1.48.0: the register of structures. Nothing the tooling keeps goes in without a maintenance plan.
cd "$ROOT"; python3 "$MESH" structures --verify > "$T/st1.txt" 2>&1 && grep -q "^structures: [0-9]* structures have a maintenance plan, each whole and pointing at things that exist; the [0-9]* files, [0-9]* settings and [0-9]* card lines this tooling keeps are all accounted for\.$" "$T/st1.txt" && pass "every structure the tooling keeps has a maintenance plan that is whole and points at things that exist" || { cat "$T/st1.txt"; fail "structures --verify"; }
python3 "$MESH" structures > "$T/st2.txt" 2>&1; grep -q "^## a concept's place (since 1.41.0)$" "$T/st2.txt" && grep -q "^- reminds: sync and health say how many concepts are in no space" "$T/st2.txt" && grep -q "^- the weekly maintenance run: reports the concepts in no space" "$T/st2.txt" && grep -q "^From before the register, with no plan written yet: nothing\." "$T/st2.txt" && pass "structures prints each structure with what stores, writes, checks, reminds, documents and tests it, and what predates the register" || { head -12 "$T/st2.txt"; fail "structures"; }
rm -rf "$T/rg"; mkdir -p "$T/rg/tools" "$T/rg/tests"; cp -r "$ROOT/skills" "$T/rg/skills"; cp "$ROOT/tests/run.sh" "$T/rg/tests/run.sh"
{ cat "$MESH"; printf '\ndef _added(m, c):\n    wr(J(m.root, "ledger", "brand-new.md"), "x")\n    n = m.cfg.get("brand_new_setting")\n    return add_code_line(c.raw, "kind", "- brand_new_line:: " + str(n))\n'; } > "$T/rg/tools/mesh.py"
python3 "$T/rg/tools/mesh.py" structures --verify > "$T/st3.txt" 2>&1 && fail "a structure with no maintenance plan passed" || { grep -q "a new stored structure needs a maintenance plan: the tooling keeps the file 'ledger/brand-new.md'" "$T/st3.txt" && grep -q "keeps the setting 'brand_new_setting'" "$T/st3.txt" && grep -q "keeps the line 'brand_new_line'" "$T/st3.txt" && pass "a new file, a new setting or a new card line that no entry names is refused, each by name" || { cat "$T/st3.txt"; fail "structures --verify: a new structure"; }; }
python3 - "$MESH" "$T/rg/tools/mesh.py" <<'PY'
import sys
t = open(sys.argv[1], encoding="utf-8").read()
a = 'reminded_by="health lists the concepts with no parent link", marks=["Concepts with no parent link"],'; assert t.count(a) == 1
t = t.replace(a, 'reminded_by="", marks=["Concepts with no parent link at all"],')
b = 'tested_by="parallels dismiss asks for the reason"'; assert t.count(b) == 1; t = t.replace(b, 'tested_by="a test ' + 'nobody ' + 'wrote"')
open(sys.argv[2], "w", encoding="utf-8").write(t)
PY
python3 "$T/rg/tools/mesh.py" structures --verify > "$T/st4.txt" 2>&1 && fail "a plan with an empty field passed" || { grep -q "parent links and the parents list: no 'reminded_by'\. Every structure says this" "$T/st4.txt" && grep -q "its reminder 'Concepts with no parent link at all' is not in the tooling outside this register" "$T/st4.txt" && grep -q "no test is titled 'a test nobody wr[o]te'" "$T/st4.txt" && pass "a plan with an empty field, a reminder the tooling does not say, or a test that does not exist is refused" || { cat "$T/st4.txt"; fail "structures --verify: a broken plan"; }; }
rm -rf "$T/rv"; cp -r "$ROOT/demo-vault" "$T/rv"; cd "$T/rv"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py structures | grep -q "^# Structures the tooling keeps, and how each is kept up" && { python3 tools/mesh.py structures --verify > rv1.txt 2>&1 && fail "the register was verified outside the repository" || grep -q "run it from the brain-mesh repository" rv1.txt; } && pass "a vault can read the register; verifying it is done in the repository, where the skills and tests are" || { cat rv1.txt; fail "structures in a vault"; }
cd "$ROOT"

# 1.49.0: a placement that is well formed and wrong; a ceiling on concepts in no space; a vault that knows its tooling is behind
rm -rf "$T/db"; cp -r "$ROOT/demo-vault" "$T/db"; cd "$T/db"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." > /dev/null && python3 tools/mesh.py spaces define material "The polymer film and what it is made of." > /dev/null && python3 tools/mesh.py spaces define response "What the film does: how much it binds and how fast." > /dev/null
python3 tools/mesh.py spaces set solvent,temperature,water,acetonitrile medium > /dev/null && python3 tools/mesh.py spaces set film-thickness material > /dev/null && python3 tools/mesh.py spaces set binding-capacity,equilibration-time response > /dev/null
python3 - <<'PY'
import re, glob
n = 0
for f in sorted(glob.glob("sources/P*/P*-[0-9][0-9][0-9]-*.md")):
    t = open(f, encoding="utf-8").read(); codes = t.split("## Codes")[1].split("\n## ")[0]
    if "[[binding-capacity" in codes and "[[swelling" not in codes and "[[film-thickness" not in codes and re.search(r"^- concepts:: ", t, re.M):
        t = re.sub(r"^(- concepts:: .*)$", r"\1, [[swelling]]", t, count=1, flags=re.M); open(f, "w", encoding="utf-8").write(t); n += 1
assert n >= 5, n
PY
python3 tools/mesh.py spaces set swelling medium to material > /dev/null
python3 tools/mesh.py spaces doubts > db1.txt 2>&1; grep -Eq "^- \`swelling\` is typed medium -> material; its cards name: response [0-9]+" db1.txt && pass "spaces doubts lists a concept typed as about a mapping to one space whose cards mostly name another" || { cat db1.txt; fail "spaces doubts"; }
python3 tools/mesh.py health > db2.txt 2>&1; grep -q "^## Placements the cards do not bear out: .* (1)$" db2.txt && grep -q "^  swelling is typed medium -> material; its cards name response " db2.txt && pass "and health lists it as a queue" || { grep -A2 "Placements" db2.txt; fail "health: doubts"; }
python3 tools/mesh.py spaces set swelling medium to any > /dev/null; python3 tools/mesh.py spaces doubts | grep -q "^spaces: no concept about a mapping is typed to one space while its cards mostly name another\.$" && pass "a concept that maps to any later stage raises no doubt" || fail "spaces doubts: to any"
python3 tools/mesh.py id P > db3.txt 2>&1 && grep -Eq "^P[0-9]{3}$" db3.txt && pass "under the ceiling a new paper is started with concepts still in no space" || { cat db3.txt; fail "id P under the ceiling"; }
python3 -c "import json; d=json.load(open('MESH.json')); d['space_ceiling']=1; json.dump(d, open('MESH.json','w'), indent=1)"
python3 tools/mesh.py id P > db4.txt 2>&1 && fail "a new paper was started over the ceiling of concepts in no space" || { grep -Eq "^id P: stopped\. [0-9]+ concepts are in no space, over the ceiling of 1 \(\`space_ceiling\` in MESH.json; only the user changes it\): " db4.txt && pass "over the ceiling of concepts in no space no new paper is started, and the stop names them" || { cat db4.txt; fail "space ceiling"; }; }
python3 tools/mesh.py spaces set analyte-x,batch-rebinding-assay,quartz-crystal-microbalance,imprinted-polymer-film none "placed for this test" > /dev/null; python3 tools/mesh.py id P > db5.txt 2>&1 && pass "placing them lifts the stop" || { cat db5.txt; fail "space ceiling lifted"; }
rm -rf "$T/dc"; cp -r "$ROOT/demo-vault" "$T/dc"; cd "$T/dc"; cp "$MESH" tools/mesh.py; python3 -c "import json; d=json.load(open('MESH.json')); d['space_ceiling']=1; json.dump(d, open('MESH.json','w'), indent=1)"
python3 tools/mesh.py id P > /dev/null 2>&1 && pass "a vault that names no spaces has no such ceiling" || fail "space ceiling in a vault with no spaces"
V=$(python3 tools/mesh.py version); python3 -c "
import base64, json
json.dump({'api.github.com/repos/tcpearce/brain-mesh/contents/VERSION': {'content': base64.b64encode(b'99.0.0\n').decode()}}, open('fxv.json', 'w'))
json.dump({'api.github.com/repos/tcpearce/brain-mesh/contents/VERSION': {'content': base64.b64encode(b'$V\n').decode()}}, open('fxw.json', 'w'))"
env -u BRAIN_MESH_NO_VERSION_CHECK BRAIN_MESH_FIXTURES=fxv.json python3 tools/mesh.py version --latest > dc1.txt 2>&1; grep -q "^Tooling: this vault runs brain-mesh $V and the repository is at 99.0.0\. Upgrade before other work" dc1.txt && pass "a vault says when its tooling is behind the repository, and what to do" || { cat dc1.txt; fail "tooling behind"; }
env -u BRAIN_MESH_NO_VERSION_CHECK BRAIN_MESH_FIXTURES=fxw.json python3 tools/mesh.py version --latest | grep -q "no newer release was found" && BRAIN_MESH_FIXTURES=fxv.json python3 tools/mesh.py version --latest | grep -q "no newer release was found" && pass "and says nothing when it is current, or when the check is switched off" || fail "tooling current"
cd "$ROOT"

rm -rf "$T/dw"; cp -r "$ROOT/demo-vault" "$T/dw"; cd "$T/dw"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py structures --weekly > dw1.txt 2>&1; grep -q "^# What the weekly maintenance run reports ([0-9]* of [0-9]* structures; brain-mesh " dw1.txt && grep -q "^- \*\*a concept's place\*\*: reports the concepts in no space" dw1.txt && grep -q "^- \*\*the reading queue and the citation index\*\*: regenerates and commits the queue" dw1.txt && grep -q "^Not reported, and why: .*the proposition pilot (closed)" dw1.txt && grep -q "^Tooling: brain-mesh " dw1.txt && pass "structures --weekly prints what a scheduled run reports for each structure, and why the rest need nothing" || { cat dw1.txt; fail "structures --weekly"; }
python3 "$MESH" upgrade . > /dev/null 2>&1; grep -q "over the ceiling (10, \`space_ceiling\`) no new paper can be started" CLAUDE.md && grep -q "spaces doubts" CLAUDE.md && pass "the vault's own instructions carry the ceiling and the doubts list" || fail "CLAUDE.md: ceiling and doubts"
cd "$ROOT"
python3 - "$T" <<'PY'
import sys, re, subprocess, os, shutil
T = sys.argv[1]; d = os.path.join(T, "rw"); shutil.rmtree(d, ignore_errors=True); os.makedirs(os.path.join(d, "tools")); shutil.copytree("skills", os.path.join(d, "skills")); shutil.copytree("tests", os.path.join(d, "tests"))
src = open("tools/mesh.py", encoding="utf-8").read()
a = 'weekly="reports the concepts with no parent link, from `health`"'; assert src.count(a) == 1
open(os.path.join(d, "tools", "mesh.py"), "w", encoding="utf-8").write(src.replace(a, 'weekly="someone should look at this now and then"'))
r = subprocess.run([sys.executable, os.path.join(d, "tools", "mesh.py"), "structures", "--verify"], capture_output=True, text=True)
assert r.returncode != 0 and "its 'weekly' says neither what the scheduled run does about it" in (r.stdout + r.stderr), r.stdout + r.stderr
open(os.path.join(d, "tools", "mesh.py"), "w", encoding="utf-8").write(src.replace(a, 'weekly=""'))
r = subprocess.run([sys.executable, os.path.join(d, "tools", "mesh.py"), "structures", "--verify"], capture_output=True, text=True)
assert r.returncode != 0 and "no 'weekly'" in (r.stdout + r.stderr), r.stdout + r.stderr
open(os.path.join(d, "tools", "mesh.py"), "w", encoding="utf-8").write(src)
hk = os.path.join(d, "skills", "brain-mesh-housekeeping", "SKILL.md"); s = open(hk, encoding="utf-8").read(); open(hk, "w", encoding="utf-8").write(s.replace("structures --weekly", "structures"))
r = subprocess.run([sys.executable, os.path.join(d, "tools", "mesh.py"), "structures", "--verify"], capture_output=True, text=True)
assert r.returncode != 0 and "does not send a scheduled run to" in (r.stdout + r.stderr), r.stdout + r.stderr
PY
pass "a structure with no line for the weekly run, or a vague one, is refused, and so is a housekeeping skill that does not send the run to the list"
test -f "$ROOT/.github/workflows/tests.yml" && grep -q "bash tests/run.sh" "$ROOT/.github/workflows/tests.yml" && grep -q "pull_request" "$ROOT/.github/workflows/tests.yml" && pass "GitHub runs this suite on every pull request" || fail "the workflow that runs the tests is missing"

# 1.49.2: a card says its stage through a mapping concept too; a concept about a mapping as a whole owes no property; the queue lists what a head's property does not reach
rm -rf "$T/dx"; cp -r "$ROOT/demo-vault" "$T/dx"; cd "$T/dx"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." > /dev/null && python3 tools/mesh.py spaces define material "The polymer film and what it is made of." > /dev/null && python3 tools/mesh.py spaces define response "What the film does: how much it binds and how fast." > /dev/null
python3 tools/mesh.py spaces set solvent,water,acetonitrile medium > /dev/null && python3 tools/mesh.py spaces set film-thickness material > /dev/null && python3 tools/mesh.py spaces set equilibration-time response > /dev/null
python3 tools/mesh.py spaces set temperature medium to any > /dev/null && python3 tools/mesh.py spaces role temperature dynamics > /dev/null && python3 tools/mesh.py spaces set binding-capacity material to response > /dev/null
python3 tools/mesh.py spaces grid > dx1.txt 2>&1
grep -q "^### medium -> response$" dx1.txt && pass "a card that names a concept about a mapping into a space says that space as its stage" || { cat dx1.txt; fail "to any: stage said through a mapping concept"; }
grep -q "^### medium -> any (cards that name no concept of a later space, nor one about a mapping into it)$" dx1.txt && pass "and the cards that say no stage either way are still shown as such" || { cat dx1.txt; fail "to any: the remainder"; }
python3 tools/mesh.py health > dx2.txt 2>&1; grep -q "^  binding-capacity (material -> response)$" dx2.txt && pass "a mapping concept with no property is in the queue" || { grep -A4 "no property marked" dx2.txt; fail "queue: head"; }
python3 tools/mesh.py spaces role binding-capacity whole > dx3.txt 2>&1 && fail "whole was accepted with no reason" || { grep -q "say what binding-capacity is of the mapping" dx3.txt && pass "whole needs saying what the concept is of the mapping" || { cat dx3.txt; fail "whole: reason"; }; }
python3 tools/mesh.py spaces role binding-capacity whole "a measure of the mapping" > dx4.txt 2>&1; grep -q "^- space_role:: whole — a measure of the mapping$" concepts/binding-capacity.md && grep -q "health stops asking" dx4.txt && pass "spaces role <concept> whole records that no one property is owed" || { cat dx4.txt; fail "whole: recorded"; }
python3 tools/mesh.py health > dx5.txt 2>&1; grep -q "^  binding-capacity (material -> response)" dx5.txt && fail "a concept marked whole is still in the queue" || pass "and health stops listing it"
python3 tools/mesh.py spaces grid | grep -q "the mapping itself: \`binding-capacity\`" && pass "the grid still shows it as the mapping itself" || fail "whole: the grid"
(python3 tools/mesh.py check || true) > dx6.txt 2>&1; grep -q "binding-capacity: its space_role" dx6.txt && fail "check objects to a concept marked whole" || pass "check accepts whole on a concept about a mapping"
python3 tools/mesh.py spaces role film-thickness whole "a thing" > dx7.txt 2>&1 && fail "whole was accepted on a concept in a space" || { grep -q "is for a concept about a mapping between two" dx7.txt && pass "whole is refused on a concept that sits in a space" || { cat dx7.txt; fail "whole: in a space"; }; }
python3 - <<'PY'
import re
p = "concepts/swelling.md"; t = open(p, encoding="utf-8").read()
assert "- part_of::" not in t
t = re.sub(r"(?m)^(- kind:: .*)$", r"\1\n- part_of:: [[temperature]]", t, count=1); open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py health > dx8.txt 2>&1; grep -q "^  swelling (medium -> any, from temperature, whose property 'dynamics' passes down a kind-of link and not this one)$" dx8.txt && pass "a concept its head's property does not reach is listed in the queue, with why" || { grep -A5 "no property marked" dx8.txt; fail "queue: not reached"; }
cd "$ROOT"

# 1.49.2: a doubtful placement looked at and left is not asked about again
rm -rf "$T/dy"; cp -r "$ROOT/demo-vault" "$T/dy"; cd "$T/dy"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." > /dev/null && python3 tools/mesh.py spaces define material "The polymer film and what it is made of." > /dev/null && python3 tools/mesh.py spaces define response "What the film does: how much it binds and how fast." > /dev/null
python3 tools/mesh.py spaces set solvent,temperature,water,acetonitrile medium > /dev/null && python3 tools/mesh.py spaces set film-thickness material > /dev/null && python3 tools/mesh.py spaces set binding-capacity,equilibration-time response > /dev/null
python3 - <<'PY'
import re, glob
for f in sorted(glob.glob("sources/P*/P*-[0-9][0-9][0-9]-*.md")):
    t = open(f, encoding="utf-8").read(); codes = t.split("## Codes")[1].split("\n## ")[0]
    if "[[binding-capacity" in codes and "[[swelling" not in codes and "[[film-thickness" not in codes and re.search(r"^- concepts:: ", t, re.M):
        open(f, "w", encoding="utf-8").write(re.sub(r"^(- concepts:: .*)$", r"\1, [[swelling]]", t, count=1, flags=re.M))
PY
python3 tools/mesh.py spaces set swelling medium to material > /dev/null; python3 tools/mesh.py spaces doubts | grep -q "^- \`swelling\` is typed medium -> material" || fail "doubts: the test's own setup"
python3 tools/mesh.py spaces doubts keep swelling "no" > dy1.txt 2>&1 && fail "a doubt was kept with no reason" || { grep -q "give <concept> \"<why its placement stands>\"" dy1.txt && pass "spaces doubts keep needs the reason" || { cat dy1.txt; fail "doubts keep: reason"; }; }
python3 tools/mesh.py spaces doubts keep swelling "binding is only the readout here" > dy2.txt 2>&1; grep -Eq "^- space_kept:: [0-9]{4}-[0-9]{2}-[0-9]{2} — binding is only the readout here$" concepts/swelling.md && pass "spaces doubts keep records that the placement stands, and why" || { cat dy2.txt; fail "doubts keep: recorded"; }
python3 tools/mesh.py spaces doubts > dy3.txt 2>&1; grep -q "^Looked at and left as placed, on the user's word (1): swelling\.$" dy3.txt && ! grep -q "^- \`swelling\` is typed" dy3.txt && pass "and the list names it as answered and stops asking" || { cat dy3.txt; fail "doubts keep: list"; }
python3 tools/mesh.py health | grep -q "^  swelling is typed medium -> material" && fail "health still lists a doubt that was answered" || pass "health stops listing it too"
(python3 tools/mesh.py check || true) | grep -q "space_kept" && fail "check objects to the answer" || pass "check accepts the line"
python3 tools/mesh.py spaces set swelling medium to response > /dev/null; grep -q "^- space_kept::" concepts/swelling.md && fail "the answer outlived a new placement" || pass "placing the concept anew takes the answer off"
cd "$ROOT"

# 1.50.0: a pair of concepts read and judged unrelated is recorded, left out of the worklist, and comes back with new cards
rm -rf "$T/rj"; cp -r "$ROOT/demo-vault" "$T/rj"; cd "$T/rj"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." > /dev/null && python3 tools/mesh.py spaces define response "What the film does: how much it binds and how fast." > /dev/null
python3 tools/mesh.py spaces set solvent,temperature,water,acetonitrile medium > /dev/null && python3 tools/mesh.py spaces set binding-capacity,equilibration-time response > /dev/null
python3 tools/mesh.py spaces relations medium to response --all > rj0.txt 2>&1; grep -q "^- \`solvent\` · \`binding-capacity\`" rj0.txt || { cat rj0.txt; fail "relations judge: the test's own setup"; }
N0=$(grep -c '^- `' rj0.txt)
python3 tools/mesh.py spaces relations judge solvent binding-capacity "no" > rj1.txt 2>&1 && fail "a pair was judged with no reason" || { grep -q "give <concept> <concept> \"<why the cards show no relation between them>\"" rj1.txt && pass "spaces relations judge needs the reason" || { cat rj1.txt; fail "relations judge: reason"; }; }
python3 tools/mesh.py spaces relations judge solvent film-thickness "one is not in a space" > rj2.txt 2>&1 && fail "a pair with a concept in no space was judged" || { grep -q "film-thickness is not a concept that sits in a space" rj2.txt && pass "spaces relations judge takes only concepts that sit in a space" || { cat rj2.txt; fail "relations judge: no space"; }; }
python3 tools/mesh.py spaces relations judge solvent binding-capacity "the solvent is a condition of the assay here" > rj3.txt 2>&1
grep -Eq "^- [0-9]{4}-[0-9]{2}-[0-9]{2} \| binding-capacity \| solvent \| [0-9]+ \| 3 \| the solvent is a condition of the assay here$" ledger/relations-judged.md && grep -q "^recorded: no relation between binding-capacity and solvent" rj3.txt && pass "spaces relations judge records the pair, the cards it was read on and the reason" || { cat rj3.txt; cat ledger/relations-judged.md; fail "relations judge: recorded"; }
python3 tools/mesh.py spaces relations medium to response --all > rj4.txt 2>&1; python3 tools/mesh.py spaces relations judged > rj5.txt 2>&1
! grep -q "^- \`solvent\` · \`binding-capacity\`" rj4.txt && [ "$(grep -c '^- `' rj4.txt)" = "$((N0 - 1))" ] && grep -q "^Read before, judged unrelated and left out: 1 " rj4.txt && grep -q "^- \`binding-capacity\` · \`solvent\`: left out\. Judged " rj5.txt && pass "a pair judged unrelated leaves the worklist and is listed as left out" || { cat rj4.txt rj5.txt; fail "relations judge: left out"; }
grep -q "spaces relations judge <concept> <concept>" rj4.txt && pass "the worklist says how to record a pair the cards do not relate" || fail "relations judge: the worklist's instructions"
python3 tools/mesh.py health > rj6.txt 2>&1; grep -q "^## Pairs of concepts judged unrelated that new cards now name together.* (0)$" rj6.txt && pass "health lists no pair whose judgement stands" || { grep "judged unrelated" rj6.txt; fail "health lists a judged pair with no new cards"; }
python3 - <<'PY'
import re
p = "ledger/relations-judged.md"; t = open(p, encoding="utf-8").read(); t2 = re.sub(r"\| (\d+) \| 3 \| the solvent", r"| \1 | 2 | the solvent", t); assert t2 != t; open(p, "w", encoding="utf-8").write(t2)   # as if judged when two sources named the pair; a third has come since
PY
python3 tools/mesh.py spaces relations medium to response --all > rj7.txt 2>&1; python3 tools/mesh.py health > rj8.txt 2>&1
grep -Eq "^- read again, judged unrelated [0-9-]+ on [0-9]+ cards:$" rj7.txt && grep -q "^  - \`solvent\` · \`binding-capacity\`" rj7.txt && grep -q "back below because new cards name them, marked \"read again\": 1\." rj7.txt && pass "a judged pair comes back, marked, when a new source names the two together" || { cat rj7.txt; fail "relations judge: back"; }
grep -q "^## Pairs of concepts judged unrelated that new cards now name together.* (1)$" rj8.txt && grep -Eq "^  binding-capacity · solvent: judged [0-9-]+ on [0-9]+ observation cards from 2 sources; now [0-9]+ from 3$" rj8.txt && pass "and health lists it to be read again" || { grep -A3 "judged unrelated" rj8.txt; fail "relations judge: health"; }
python3 tools/mesh.py spaces relations judge binding-capacity solvent "read again, still only a condition" > /dev/null; python3 tools/mesh.py spaces relations judged | grep -q "^- \`binding-capacity\` · \`solvent\`: left out\." && pass "judging it again on the new cards leaves it out again; the newest line stands" || fail "relations judge: judged again"
python3 - <<'PY'
p = "concepts/solvent.md"; t = open(p, encoding="utf-8").read(); t = t.replace("\n- kind::", "\n- affects:: [[binding-capacity]] — tested: water against acetonitrile, [[P002-002]]\n- kind::", 1); open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py spaces relations judged | grep -q "^- \`binding-capacity\` · \`solvent\`: related\." && pass "a relation stated later overrides the judgement" || fail "relations judge: related later"
python3 tools/mesh.py spaces relations judge solvent binding-capacity "they are not related at all" > rj9.txt 2>&1 && fail "a pair a concept card relates was judged unrelated" || { grep -q "a concept card already states a relation between solvent and binding-capacity" rj9.txt && pass "a pair a concept card relates cannot be judged unrelated" || { cat rj9.txt; fail "relations judge: already related"; }; }
python3 tools/mesh.py spaces relations judge water equilibration-time "two things measured in one experiment" > /dev/null
python3 tools/mesh.py merge acetonitrile water > rj10.txt 2>&1; grep -Eq "^- [0-9-]+ \| equilibration-time \| acetonitrile \| [0-9]+ \| [0-9]+ \| two things measured in one experiment$" ledger/relations-judged.md && pass "a merge moves the judgement to the concept kept" || { tail -5 rj10.txt; cat ledger/relations-judged.md; fail "relations judge: merge"; }
# 1.50.1: what a weekly run reports on the contradictions register and on the reading queue's ways of rising is printed
# in every vault, so that the register's weekly lines always have an answer
rm -rf "$T/wk"; cp -r "$ROOT/demo-vault" "$T/wk"; cd "$T/wk"; cp "$MESH" tools/mesh.py
S3=$(ls -d sources/P003*)
sed -i 's/^- when:: \[\[temperature\]\] = 25 degC$/- when:: [[temperature]] = 45 degC/' $S3/P003-001-*.md
python3 tools/mesh.py build > /dev/null 2>&1; python3 tools/mesh.py health > wk1.txt 2>&1
grep -q "^## Disagreements on high-priority concepts: .* (0)$" wk1.txt && grep -q "^  No concept is set high, so none is looked for here" wk1.txt && pass "health prints the high-priority disagreements in a vault with no high concept, and says why there are none" || { grep -A2 "Disagreements" wk1.txt; fail "weekly: high-priority disagreements"; }
grep -q "^## Worth a reader's look, not counted as contradictions .* (0)$" wk1.txt && grep -q "^## Contradictions awaiting a second reader .* (0)$" wk1.txt && ! grep -q "values:P001-004~P003-001" wk1.txt && grep -q "^  Sources read in no pass: 3; in one: 0; in two or more: 0\. No pass has found anything yet\.$" wk1.txt && pass "health lists the prompts worth a reader's look, what awaits a second reader and the passes, and no values pair" || { grep -A4 "reader" wk1.txt; fail "weekly: candidates in health"; }
grep -q "^## Open contradictions nothing works on: .* (0)$" wk1.txt && pass "and the open contradictions nothing works on, none yet" || { grep -A2 "Open contradictions" wk1.txt; fail "weekly: none open"; }
python3 tools/mesh.py contradictions add values:P001-004~P003-001 --by "weekly test" > /dev/null; python3 tools/mesh.py build > /dev/null 2>&1; python3 tools/mesh.py health > wk2.txt 2>&1
grep -q "^## Contradictions awaiting a second reader .* (1)$" wk2.txt && grep -q "^  V001 · sides P001-004, P003-001 · proposed " wk2.txt && grep -q "^## Open contradictions nothing works on: .* (0)$" wk2.txt && pass "a proposal is listed as awaiting a second reader, not as open" || { grep -A3 "contradictions" wk2.txt; fail "weekly: logged"; }
python3 tools/mesh.py contradictions confirm V001 conflict "both at 45 degC in water" --by "second reader" > /dev/null; python3 tools/mesh.py build > /dev/null 2>&1; python3 tools/mesh.py health > wk2.txt 2>&1
grep -q "^## Contradictions awaiting a second reader .* (0)$" wk2.txt && grep -q "^## Open contradictions nothing works on: .* (1)$" wk2.txt && grep -q "^  V001 " wk2.txt && pass "once confirmed it is listed as open with nothing working on it" || { grep -A3 "contradictions" wk2.txt; fail "weekly: confirmed"; }
mkdir -p references
mkwk() {  # id slug title [one more Codes line]
cat > "references/$1-$2.md" <<REF
---
type: reference
status: not-held
updated: 2026-12-15
---
# Doe & Roe (1990) $3

## Codes
- id:: $1
- authors:: Doe, J.; Roe, R.
- year:: 1990
- title:: $3
- journal:: J. Test
- kind:: article
- concepts:: [[binding-capacity]]
- cited_by:: [[P001-smith-2021-temperature-binding-water]] ref 1 — b0001
${4:-}
REF
}
mkwk R0901 doe-1990-a-first-isotherm "A first isotherm"
mkwk R0902 doe-1990-a-second-isotherm "A second isotherm"
mkwk R0903 doe-1990-a-third-isotherm "A third isotherm"
mkwk R0904 doe-1990-a-fourth-isotherm "A fourth isotherm" "- cited_count:: 120 (OpenAlex, 2026-12-15)"
python3 tools/mesh.py build > /dev/null 2>&1; python3 tools/mesh.py health > wk3.txt 2>&1
grep -q "^Reading queue, ways to rise: marked high by you 0; marked high by the indexer 0; carrying \`foundational::\` 0; with a \`cited_count::\` of 500 or more 0\. Nothing feeds: marked high by you, marked high by the indexer, carrying \`foundational::\`, with a \`cited_count::\` of 500 or more; so the top tier, Marked high by you, is empty; and an old work escapes recency decay only by the brain's own citations (two sources, or the core of one), and 1 work carries a \`cited_count::\` below the threshold\.$" wk3.txt && pass "health names the ways of rising in the reading queue that nothing feeds" || { grep "ways to rise" wk3.txt; fail "weekly: queue paths in health"; }
grep -q "^Reading queue, ways to rise: .* Nothing feeds: marked high by you," ledger/reading-queue.md && pass "and the queue says it under its own staleness line" || { head -12 ledger/reading-queue.md; fail "weekly: queue paths in the queue"; }
python3 tools/mesh.py priority R0901 high "the user wants this read first" > /dev/null; python3 tools/mesh.py priority R0902 high "would test K001" --indexer > /dev/null
sed -i 's/^- id:: R0903$/- id:: R0903\n- foundational:: the isotherm every later study fits/' references/R0903-*.md
sed -i 's/^- cited_count:: 120 (OpenAlex, 2026-12-15)$/- cited_count:: 800 (OpenAlex, 2026-12-15)/' references/R0904-*.md
python3 tools/mesh.py build > /dev/null 2>&1; python3 tools/mesh.py health > wk4.txt 2>&1
grep -q "^Reading queue, ways to rise: marked high by you 1; marked high by the indexer 1; carrying \`foundational::\` 1; with a \`cited_count::\` of 500 or more 1\. Each is fed\.$" wk4.txt && pass "once each way is fed, the line says so" || { grep "ways to rise" wk4.txt; fail "weekly: queue paths fed"; }
python3 tools/mesh.py structures --weekly > wk5.txt 2>&1; grep -q "the contradictions register\*\*: reports the contradictions awaiting a second reader and those disputed, the prompts worth a reader's look, the open contradictions nothing works on" wk5.txt && grep -q "the ways of rising in it that nothing feeds" wk5.txt && pass "the weekly list sends the run to what health now prints" || { cat wk5.txt; fail "weekly: the register's lines"; }
cd "$ROOT"

# 1.52.0: routes --readiness reports what theory work needs
rm -rf "$T/thr"; cp -r "$ROOT/demo-vault" "$T/thr"; cd "$T/thr"; cp "$MESH" tools/mesh.py
git -C "$ROOT" show "$BEFORE_FORMAT2":tools/mesh.py > "$T/old_mesh.py" 2>/dev/null || fail "the reference release 1.50.1 ($BEFORE_FORMAT2) is not in this clone's history: fetch the full history (git fetch --unshallow)"
python3 - <<'PY'
import glob, os
d = glob.glob("sources/P001-*/")[0]
card = lambda name, typ, status, title, codes: open(os.path.join(d, name + ".md"), "w").write(
    f"---\ntype: {typ}\nstatus: {status}\nupdated: 2026-12-01\n---\n# {title}\n\n{title}.\n\n## Codes\n" + "".join(f"- {c}\n" for c in codes))
card("P001-012-capacity-falls-linearly-with-temperature", "model", "derived", "Binding capacity falls linearly with temperature in water",
     ["id:: P001-012", "equation:: Q(T) = Q_0 - k (T - T_0) (eq. 1)", "when:: [[solvent]] = [[water]]", "concepts:: [[binding-capacity]], [[temperature]]"])
card("P001-013-swelling-proportional-to-temperature", "model", "derived", "Swelling rises in proportion to temperature",
     ["id:: P001-013", "concepts:: [[swelling]], [[temperature]]"])
card("P001-014-film-thickness-uniform", "assumption", "asserted", "The film thickness is assumed uniform across the substrate",
     ["id:: P001-014", "concepts:: [[film-thickness]]"])
n = glob.glob("sources/P002-*/P002-004-*.md")[0]
txt = open(n).read(); open(n, "w").write(txt.replace("- null:: true\n", "- null:: true — a change above 0.3 would have been seen (n = 4)\n"))
PY
BRAIN_MESH_NO_VERSION_CHECK=1 python3 tools/mesh.py routes --readiness > out.txt 2>&1
BRAIN_MESH_NO_VERSION_CHECK=1 python3 "$T/old_mesh.py" routes --readiness > old.txt 2>&1
grep -q "^What theory work needs:" out.txt && grep -q "^- hypotheses graded at least once since they were written: 1 of 1 (100%) · limits:" out.txt \
  && grep -q "^- theory cards: 0 · limits: comparing rival accounts" out.txt && grep -q "^- open contradictions that something works on: 0 of 0 (0%)" out.txt \
  && grep -q "^- null results that say how sensitive the test was: 1 of 1 (100%)" out.txt && grep -q "^- experiments finished: 1 of 1 (100%)" out.txt \
  && pass "routes --readiness reports what theory work needs" || { cat out.txt; fail "routes --readiness reports what theory work needs"; }
grep -q "^- model cards with an equation: 1 of 3 (33%) · limits:" out.txt && pass "a model card with an equation is counted, one without is not" || { cat out.txt; fail "a model card with an equation is counted, one without is not"; }
grep -q "^- assumption cards linked to the statement they underlie: 1 of 2 (50%) · limits:" out.txt && pass "an assumption card linked to what it underlies is counted" || { cat out.txt; fail "an assumption card linked to what it underlies is counted"; }
head -n "$(( $(grep -n "^What theory work needs:" out.txt | cut -d: -f1) - 2 ))" out.txt > first.txt
grep -v "^- needs the routes show that have been checked outside" old.txt > old2.txt; grep -v "^- needs the routes show that have been checked outside" first.txt > first2.txt  # 2.2.0 leaves out the needs built on a condition variable
grep -q "^- theory cards: 0 · limits: decisive-test, concept-transfer" old.txt && cmp -s old2.txt first2.txt \
  && pass "the first block of the readiness report is unchanged" || { diff old.txt first.txt; fail "the first block of the readiness report is unchanged"; }
# 1.52.0: format 2, a value read in parts, and the units a vault declares convertible
rm -rf "$T/vp"; cp -r "$ROOT/demo-vault" "$T/vp"; cd "$T/vp"; cp "$MESH" tools/mesh.py
python3 - "$MESH" > vp1.txt 2>&1 <<'PY' && pass "value_parts gives the same number as value_number for every value line" || { cat vp1.txt; fail "value_parts gives the same number as value_number for every value line"; }
import glob, importlib.util, re, sys
sp = importlib.util.spec_from_file_location("mesh", sys.argv[1]); M = importlib.util.module_from_spec(sp); sp.loader.exec_module(M)
rests = [re.sub(r"^\s*\[\[[^\]]*\]\]\s*=\s*", "", l.split("value::", 1)[1]) for f in glob.glob("**/*.md", recursive=True) for l in open(f, encoding="utf-8") if l.startswith("- value::")]
assert len(rests) >= 10, len(rests)
rests += ["3.2 ± 0.4 µM (n = 6)", "0.80 (n = 15 panelists)", "41% (95% CI 35 to 47)", "5000 molecules (approximate)", "12 to 45 nm", "12–45 nm", "12-45 nm", "pEC50 6.2", "OR1A1 responds",
          "GCaMP6f signal 0.4", "C6–C25 alkanes, 3 of them", "6x55 grid", "−3.5e-2 mol/L", "+4 °C", "no significant change, p = 0.41 (n = 4)", "[[film-thickness]] 200 nm", "about 5 nM in water", "", "n = 4", "5nM", "25%", "(7) 8", "1e5 copies", "2.5 ± (SD)"]
for r in rests:
    mo, p = M.value_number(r), M.value_parts(r)
    want = float(mo.group(0).replace("−", "-")) if mo else None
    assert p["number"] == want, (r, p["number"], want)
print("ok", len(rests))
PY
python3 - "$MESH" > vp2.txt 2>&1 <<'PY' && pass "value_parts reads a unit, an uncertainty with its kind, a range and n" || { cat vp2.txt; fail "value_parts reads a unit, an uncertainty with its kind, a range and n"; }
import importlib.util, sys
sp = importlib.util.spec_from_file_location("mesh", sys.argv[1]); M = importlib.util.module_from_spec(sp); sp.loader.exec_module(M)
P = M.value_parts
def eq(t, **kw):
    p = P(t)
    for k, v in kw.items(): assert p[k] == v, (t, k, p[k], v)
eq("3.2 ± 0.4 µM (n = 6)", number=3.2, unit="µM", uncertainty=0.4, uncertainty_kind="unstated", n=6, note="(n = 6)")
eq("2.1 ± 0.3 nM (mean ± SD, n = 5)", unit="nM", uncertainty=0.3, uncertainty_kind="sd", n=5)
eq("4.0 +/- 0.5 mg g-1 (s.e.m.)", unit="mg g-1", uncertainty=0.5, uncertainty_kind="sem")
eq("1.1 ± 0.2 (95% confidence interval, n = 12)", uncertainty_kind="ci95", n=12)
eq("41% (95% CI 35 to 47)", number=41.0, unit="%", uncertainty=(35.0, 47.0), uncertainty_kind="ci95")
eq("12 to 45 nm", number=12.0, unit="nm", uncertainty=(12.0, 45.0), uncertainty_kind="range")
eq("12–45 nm", unit="nm", uncertainty=(12.0, 45.0), uncertainty_kind="range")
eq("0.80 (n = 15 panelists)", number=0.8, unit="", n=15)
eq("5000 molecules (approximate)", unit="molecules", note="(approximate)")
eq("18 % increase", unit="%", note="increase")
eq("41% ± 3%", unit="%", uncertainty=3.0)
eq("5 nM, measured at 25 °C", unit="nM", note="measured at 25 °C")
print("ok")
PY
python3 - "$MESH" > vp3.txt 2>&1 <<'PY' && pass "value_parts leaves empty what it cannot read" || { cat vp3.txt; fail "value_parts leaves empty what it cannot read"; }
import importlib.util, sys
sp = importlib.util.spec_from_file_location("mesh", sys.argv[1]); M = importlib.util.module_from_spec(sp); sp.loader.exec_module(M)
P = M.value_parts
p = P("OR1A1 responds strongly"); assert p["number"] is None and p["unit"] == "" and p["uncertainty"] is None and p["uncertainty_kind"] == "" and p["n"] is None, p
p = P("1.2 ± 0.1 (SD and SEM both reported)"); assert p["uncertainty"] == 0.1 and p["uncertainty_kind"] == "unstated", p   # two kinds named: not guessed
p = P("7 (n = 3 films; n = 4 runs)"); assert p["n"] is None, p                                              # two different counts
p = P("5 nM in water at room temperature"); assert p["unit"] == "", p                                     # a phrase, not a unit
p = P("3.3 times higher than in water"); assert p["unit"] == "", p
p = P("0.41"); assert (p["unit"], p["uncertainty"], p["uncertainty_kind"], p["n"], p["note"]) == ("", None, "", None, ""), p
print("ok")
PY
# the fixture: film thickness measured by two sources in nm and in µm, and once in film layers, which no table converts
mkv() {  # mkv <source folder glob> <id> <slug> <value> <temperature> <solvent>
  cat > "$(ls -d sources/$1*)/$2-$3.md" <<CARD
---
type: observation
status: measured
updated: 2026-12-15
---
# Film thickness under test

The film was $4 thick.

## Codes
- id:: $2
- value:: [[film-thickness]] = $4
- when:: [[temperature]] = $5
- when:: [[solvent]] = [[$6]]
CARD
}
mkv P001 P001-090 thickness-a "200 nm (n = 3)" "60 degC" water
mkv P002 P002-090 thickness-a "0.2 µm (n = 3)" "60 degC" water
mkv P001 P001-091 thickness-b "150 ± 10 nm (SD, n = 3)" "70 degC" water
mkv P002 P002-091 thickness-b "0.5 ± 0.02 µm (SD, n = 3)" "70 degC" water
mkv P001 P001-092 thickness-c "300 nm" "80 degC" acetonitrile
mkv P003 P003-092 thickness-c "40 layers" "80 degC" acetonitrile
git -C "$ROOT" show "$BEFORE_FORMAT2":tools/mesh.py > "$T/old_mesh.py" 2>/dev/null || fail "the reference release 1.50.1 ($BEFORE_FORMAT2) is not in this clone's history: fetch the full history (git fetch --unshallow)"
same=1
python3 tools/mesh.py health | grep -q "\`constraints:film-thickness\` · pools values of film-thickness given in mixed units" || { echo "health does not list the pool in mixed units"; same=0; }  # 2.2.0: such a pool is housekeeping, no longer a discovery signal
for cmd in "parallels" "parallels 1"; do  # `contradictions` and its miner changed on purpose in 2.1.0: values pairs are no longer raised there; `discover constraints` in 2.2.0
  python3 "$T/old_mesh.py" $cmd > old.txt 2>&1 || true; cp ledger/parallels.md old_par.md 2>/dev/null || true
  python3 tools/mesh.py $cmd > new.txt 2>&1 || true
  cmp -s old.txt new.txt || { echo "differs: $cmd"; diff old.txt new.txt | head -20; same=0; }
  [ ! -f old_par.md ] || cmp -s old_par.md ledger/parallels.md || { echo "ledger/parallels.md differs after $cmd"; same=0; }
done
python3 tools/mesh.py parallels | grep -q "\[\[film-thickness\]\] (observation) · solvent = acetonitrile; temperature = 80 degC" || same=0  # the units fixture is in play
[ $same = 1 ] && pass "a format-1 vault's parallels, contradictions and constraints output is unchanged" || fail "a format-1 vault's parallels, contradictions and constraints output is unchanged"
python3 tools/mesh.py health > h1.txt 2>&1
! grep -q "Units on values that are not declared" h1.txt || { grep -A3 "Units on values" h1.txt; fail "health lists the units that are not declared, in a format-2 vault only"; }
python3 - <<'PY'
import json; c = json.load(open("MESH.json", encoding="utf-8")); c["schema"] = 2; json.dump(c, open("MESH.json", "w", encoding="utf-8"), indent=1)
PY
python3 tools/mesh.py contradictions values > c1.txt 2>&1; python3 tools/mesh.py parallels > p1.txt 2>&1; python3 tools/mesh.py discover constraints --full > d1.txt 2>&1
grep -q "Left out as not comparable: 3 pairs of values in units that are not declared convertible" c1.txt && grep -q "Left out as not comparable: 3 pairs" p1.txt \
  && ! grep -q "P001-091 and P002-091" c1.txt && ! grep -q "P001-092" p1.txt && grep -c "Left out as not comparable" c1.txt | grep -qx 1 \
  && grep -q "values in units that cannot be compared (µm, nm\|values in units that cannot be compared (nm, " d1.txt && grep -q "not declared convertible, so they are never compared with each other: \`mesh.py units\`" d1.txt \
  && pass "in a format-2 vault values in units that are not declared convertible are not compared, and the output says how many" || { cat c1.txt p1.txt d1.txt; fail "in a format-2 vault values in units that are not declared convertible are not compared, and the output says how many"; }
python3 tools/mesh.py units > u1.txt 2>&1
grep -q "^Not declared: values in these units are never compared with each other (4):" u1.txt && grep -q "^- µm: 2 value lines, on film-thickness" u1.txt && grep -q "^- layers: 1 value line, on film-thickness" u1.txt || { cat u1.txt; fail "units lists what is not declared"; }
python3 tools/mesh.py health > h2.txt 2>&1
grep -q "^## Units on values that are not declared (\`mesh.py units\`) (4)" h2.txt && grep -q "  layers: 1 value line on film-thickness" h2.txt && pass "health lists the units that are not declared, in a format-2 vault only" || { grep -A4 "Units on" h2.txt; fail "health lists the units that are not declared, in a format-2 vault only"; }
ok=1
for bad in 0 -1 abc nan inf; do python3 tools/mesh.py units set nm m -- "$bad" > /dev/null 2>&1 && ok=0; python3 tools/mesh.py units set nm m "$bad" > us.txt 2>&1 && ok=0; grep -q "the factor must be a positive number" us.txt || ok=0; done
python3 tools/mesh.py units set nm nm 1 > /dev/null 2>&1 && ok=0
grep -q '"units"' MESH.json && ok=0
python3 tools/mesh.py units set nm m 1e-9 > us1.txt 2>&1 && python3 tools/mesh.py units set µm m 1e-6 > us2.txt 2>&1 || ok=0
grep -q "recorded 1 nm = 1e-09 m in MESH.json, as the vault owner's statement. Run \`mesh.py sync\` to send it to GitHub." us1.txt || ok=0
python3 -c "import json; d = json.load(open('MESH.json', encoding='utf-8'))['units']; assert d == {'nm': ['m', 1e-9], 'µm': ['m', 1e-6]}, d" || ok=0
python3 tools/mesh.py units > u2.txt 2>&1; grep -q "^- 1 µm = 1e-06 m" u2.txt && grep -q "^- layers: 1 value line" u2.txt && ! grep -q "^- nm:" u2.txt || ok=0
[ $ok = 1 ] && pass "units set records a conversion and refuses a factor that is not a positive number" || { cat us.txt us1.txt u2.txt MESH.json; fail "units set records a conversion and refuses a factor that is not a positive number"; }
python3 tools/mesh.py contradictions values > c2.txt 2>&1; python3 tools/mesh.py parallels > p2.txt 2>&1; python3 tools/mesh.py discover constraints --full > d2.txt 2>&1
grep -q "P001-091 and P002-091 measure film-thickness under the same conditions and disagree beyond their errors (150 nm against 0.5 µm)" c2.txt && ! grep -q "P001-090 and P002-090" c2.txt \
  && grep -q "Left out as not comparable: 1 pair of values" c2.txt && grep -q "Left out as not comparable: 1 pair " p2.txt \
  && grep -q "\[\[film-thickness\]\] (observation) · solvent = water; temperature = 60 degC · 2 cards from 2 sources · 1 pair not judged, 1 with the same value" p2.txt \
  && grep -q "in m: solvent = water, temperature = 70 degC: 1.5e-07 ± 1e-08 P001-091; 5e-07 ± 2e-08 P002-091  ← disagree beyond their errors" d2.txt \
  && pass "in a format-2 vault two values in declared units are compared after conversion" || { cat c2.txt p2.txt d2.txt; fail "in a format-2 vault two values in declared units are compared after conversion"; }
cd "$ROOT"
# 1.51.0: the registry of card lines (schema --markers, MARKERS) and usage lines for commands given no argument
cd "$ROOT"
python3 - "$MESH" <<'PY' && pass "schema --markers lists every card line the tooling writes or documents" || fail "schema --markers lists every card line the tooling writes or documents"
import sys, json, subprocess, importlib.util
r = subprocess.run([sys.executable, sys.argv[1], "schema", "--markers"], capture_output=True, text=True); assert r.returncode == 0, r.stderr
d = json.loads(r.stdout); assert r.stdout == json.dumps(d, indent=1, sort_keys=True, ensure_ascii=False) + "\n", "not stable, sorted JSON"
spec = importlib.util.spec_from_file_location("mesh", sys.argv[1]); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
src = open(sys.argv[1], encoding="utf-8").read(); body = src[:src.index("CARD_KINDS = [")] + src[src.index("STRUCTURES = ["):]
fm = open(sys.argv[1].replace("tools/mesh.py", "skills/brain-mesh/FORMATS.md"), encoding="utf-8").read()
want = (m.structures_scan(body)["lines"] | set(m.LINK_KEYS) | set(m.REF_FIELDS) | set(m.RECORD_KEYS) | m.formats_lines(fm)) - set(m.NOT_CARD_LINES)
assert not want - set(d), sorted(want - set(d))
assert len(d) >= 100 and {"value", "when", "anchor", "loc", "cites", "suggested_by", "space_role", "main_claim", "graded", "used_by"} <= set(d)
for k, e in d.items(): assert e["on"] and e["form"] and e["means"] and isinstance(e["reads"], list) and isinstance(e["writes"], list) and isinstance(e["many"], bool), k
assert d["value"]["on"] == ["evidence"] and d["value"]["many"] and d["obtained_by"]["types"] == ["observation"] and d["missing"]["values"] == m.MISSING
assert {"decided", "relation", "proposition"} <= m.formats_lines(fm) and not {"decided", "relation", "proposition", "status"} & set(d)  # not card lines: named in NOT_CARD_LINES
assert m.formats_lines("A `obtained_by` link, `status:` in front matter, `- when:: x` and `cites::` in prose\n```markdown\n- id:: P001-004\nstatus: measured\n  - loc:: indented\n```\n") == {"when", "cites", "id"}
PY
python3 - "$T" <<'PY' && pass "a card line with no entry in the registry is refused" || fail "a card line with no entry in the registry is refused"
import sys, subprocess, os, shutil
T = sys.argv[1]; d = os.path.join(T, "mk"); shutil.rmtree(d, ignore_errors=True); os.makedirs(os.path.join(d, "tools")); shutil.copytree("skills", os.path.join(d, "skills")); shutil.copytree("tests", os.path.join(d, "tests"))
src = open("tools/mesh.py", encoding="utf-8").read(); mp = os.path.join(d, "tools", "mesh.py")
run = lambda: subprocess.run([sys.executable, mp, "structures", "--verify"], capture_output=True, text=True)
a = "\ndef stamp_line(r):"; assert src.count(a) == 1
open(mp, "w", encoding="utf-8").write(src.replace(a, '\ndef swelling_note(c): return "- swelling_ratio:: " + c\n' + a))  # the code writes a new line and the registry has no entry
r = run(); assert r.returncode != 0 and "the card line 'swelling_ratio', which the code writes, has no entry in MARKERS" in r.stderr, r.stdout + r.stderr
open(mp, "w", encoding="utf-8").write(src); fp = os.path.join(d, "skills", "brain-mesh", "FORMATS.md")
s = open(fp, encoding="utf-8").read(); open(fp, "w", encoding="utf-8").write(s + "\n- `- film_batch:: <the batch the film was cast in>` on evidence cards.\n")  # the document shows a new line
r = run(); assert r.returncode != 0 and "the card line 'film_batch', which skills/brain-mesh/FORMATS.md documents, has no entry in MARKERS" in r.stderr, r.stdout + r.stderr
open(fp, "w", encoding="utf-8").write(s)
a = '    "loc": dict('; assert src.count(a) == 1
open(mp, "w", encoding="utf-8").write(src.replace(a, '    "loc_was": dict('))  # an entry dropped: loc is written and documented and now has none
r = run(); assert r.returncode != 0 and "the card line 'loc', which the code writes and skills/brain-mesh/FORMATS.md documents, has no entry in MARKERS" in r.stderr, r.stdout + r.stderr
open(mp, "w", encoding="utf-8").write(src); r = run(); assert r.returncode == 0, r.stdout + r.stderr
PY
python3 - "$T" <<'PY' && pass "a registry entry naming a command that does not exist is refused" || fail "a registry entry naming a command that does not exist is refused"
import sys, subprocess, os, shutil
T = sys.argv[1]; d = os.path.join(T, "mk2"); shutil.rmtree(d, ignore_errors=True); os.makedirs(os.path.join(d, "tools")); shutil.copytree("skills", os.path.join(d, "skills")); shutil.copytree("tests", os.path.join(d, "tests"))
src = open("tools/mesh.py", encoding="utf-8").read(); mp = os.path.join(d, "tools", "mesh.py")
run = lambda: subprocess.run([sys.executable, mp, "structures", "--verify"], capture_output=True, text=True)
a = "\n# Lines that the source writes or FORMATS.md shows"; assert src.count(a) == 1
for extra, said in (('MARKERS["equation"]["reads"] = ["check", "swellcheck"]', "MARKERS 'equation': its 'reads' names 'swellcheck', which is not a command, a miner or a skill"),
                    ('MARKERS["loc"]["writes"] = ["brain-mesh-film-skill"]', "MARKERS 'loc': its 'writes' names 'brain-mesh-film-skill', which is not a command, a miner or a skill"),
                    ('MARKERS["loc"]["on"] = []', "MARKERS 'loc': no 'on'"), ('MARKERS["stat"]["means"] = ""', "MARKERS 'stat': no 'means'"),
                    ('MARKERS["value"]["on"] = ["film"]', "MARKERS 'value': 'film' is not a kind of card")):
    open(mp, "w", encoding="utf-8").write(src.replace(a, "\n" + extra + a))
    r = run(); assert r.returncode != 0 and said in r.stderr, (extra, r.stdout + r.stderr)
PY
rm -rf "$T/mu"; cp -r "$ROOT/demo-vault" "$T/mu"; cd "$T/mu"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py schema --markers --usage > mu.json 2> mu.err; python3 tools/mesh.py schema --markers > mp.json
python3 - <<'PY' && pass "schema --markers --usage counts the cards that carry a line and those that could" || { cat mu.err; fail "schema --markers --usage counts the cards that carry a line and those that could"; }
import json, glob, re
d = json.load(open("mu.json")); ev = [f for f in glob.glob("sources/*/P[0-9][0-9][0-9]-[0-9][0-9][0-9]*.md")]
carry = lambda k, fs: sum(1 for f in fs if re.search(r"^- " + k + r"::", open(f).read().split("\n## Linked from")[0], re.M))
assert d["anchor"]["permitted"] == len(ev) and d["anchor"]["carried"] == carry("anchor", ev), (d["anchor"], len(ev))
obs = [f for f in ev if re.search(r"^type: observation$", open(f).read(), re.M)]
assert d["obtained_by"]["permitted"] == len(obs) and d["obtained_by"]["carried"] == carry("obtained_by", ev) > 0, d["obtained_by"]
assert d["graded"]["carried"] > 0 and d["suggested_by"]["carried"] == 0 and all(e["permitted"] >= 0 and e["carried"] >= 0 for e in d.values())
assert "carried" not in json.load(open("mp.json"))["value"]
PY
python3 tools/mesh.py schema > sc.txt; python3 tools/mesh.py schema --usage > sc2.txt
python3 - <<'PY' && pass "plain schema output is unchanged" || fail "plain schema output is unchanged"
import json
t = open("sc.txt").read(); d = json.loads(t); assert t == open("sc2.txt").read()
assert list(d) == ["schema", "study_designs (what each can establish)", "relation_basis", "evidence_types", "evidence_status", "origin (default authors)", "via (default text)", "evidence_relations", "pages (folder, type, status, link keys)", "gap_kinds", "concept_kinds", "concept_relations", "inverse_labels_in_linked_from", "source_status", "coverage_depths", "source_kinds", "reference_status", "reference_fields", "priority", "data_and_code_status", "claims_status", "record_lines (written by the tooling, never by hand)"], list(d)
assert "markers" not in t.lower() and t.startswith('{\n "schema": 1,')
PY
python3 tools/mesh.py equations > eq.txt 2>&1 && fail "equations with no source prints its usage" || { grep -q "^equations: name the source whose equations to list, as in \`python3 tools/mesh.py equations <P###> \[--si\]\`\.$" eq.txt && ! grep -q "Traceback" eq.txt && pass "equations with no source prints its usage" || { cat eq.txt; fail "equations with no source prints its usage"; }; }
bad=""; for c in init upgrade repoinfo anchor progress place refs claims mentions remove cite equations latex id split related neighbours impact merge dismiss sample unread; do
  python3 tools/mesh.py $c > na.txt 2>&1 && bad="$bad $c(ran)"; grep -q "Traceback" na.txt && bad="$bad $c"; [ "$(wc -l < na.txt)" -eq 1 ] && grep -q "^$c: .*, as in \`python3 tools/mesh.py $c" na.txt || bad="$bad $c(message)"
done
python3 tools/mesh.py merge P001-003 > na.txt 2>&1 || true; grep -q "^merge: name the card to keep and the card to fold into it" na.txt || bad="$bad merge-one"
[ -z "$bad" ] && pass "a command given no argument prints its usage, not a traceback" || fail "a command given no argument prints its usage, not a traceback:$bad"
cd "$ROOT"


# 2.0.0: sealed pilots for any name, the format fixtures, and the weekly record of counts
cd "$ROOT"
git -C "$ROOT" show "$BEFORE_FORMAT2":tools/mesh.py > "$T/old_mesh.py" 2>/dev/null || fail "the reference release 1.50.1 ($BEFORE_FORMAT2) is not in this clone's history: fetch the full history (git fetch --unshallow)"
rm -rf "$T/sp"; cp -r "$ROOT/demo-vault" "$T/sp"; cd "$T/sp"; cp "$MESH" tools/mesh.py
printf '# sources to re-read\nP001\nP002\n\nP003\n' > ledger/sample-audit.txt
SH=$(python3 -c "import hashlib, sys; print(hashlib.sha256(open(sys.argv[1], 'rb').read()).hexdigest()[:16])" ledger/sample-audit.txt)
python3 tools/mesh.py pilot seal migration-audit --mark "correct >= 0.9" --mark "false-joins <= 3" --sample ledger/sample-audit.txt --note "recode the value lines" > ps1.txt 2>&1 || { cat ps1.txt; fail "pilot seal failed"; }
python3 tools/mesh.py pilot seal migration-audit --mark "correct >= 0.5" --sample ledger/sample-audit.txt > ps2.txt 2>&1 && fail "a sealed pilot was sealed again" || true
MK=$(python3 -c "import importlib.util, sys; sp = importlib.util.spec_from_file_location('mesh', 'tools/mesh.py'); M = importlib.util.module_from_spec(sp); sp.loader.exec_module(M); print(M.pilot_mark('.', 'migration-audit', 'correct'), M.pilot_mark('.', 'migration-audit', 'none'), M.pilot_mark('.', 'nothing', 'correct'))")
grep -q "^- [0-9-]* | migration-audit | sealed | correct >= 0.9; false-joins <= 3 | sample ledger/sample-audit.txt sha256:$SH (3 items) | recode the value lines$" ledger/pilots.md \
  && grep -q "^Written only by \`mesh.py pilot seal\` and \`mesh.py pilot score\`" ledger/pilots.md && grep -q "the vault owner's decision" ps1.txt && grep -q "Run \`mesh.py sync\` to send it to GitHub" ps1.txt \
  && grep -q "a second attempt is a new pilot under a new name" ps2.txt && [ "$(grep -c '| migration-audit | sealed |' ledger/pilots.md)" = 1 ] && [ "$MK" = "0.9 None None" ] \
  && pass "pilot seal records the marks and the sample's checksum, and a sealed name cannot be sealed again" || { cat ps1.txt ps2.txt ledger/pilots.md; echo "$MK"; fail "pilot seal records the marks and the sample's checksum, and a sealed name cannot be sealed again"; }
ok=1
python3 tools/mesh.py pilot seal no-mark --sample ledger/sample-audit.txt > ps3.txt 2>&1 && ok=0; grep -q "give at least one mark" ps3.txt || ok=0
python3 tools/mesh.py pilot seal no-sample --mark "correct >= 0.9" > ps4.txt 2>&1 && ok=0; grep -q "give the sample, \`--sample <file>\`" ps4.txt || ok=0
python3 tools/mesh.py pilot seal gone --mark "correct >= 0.9" --sample ledger/nothing.txt > ps5.txt 2>&1 && ok=0; grep -q "there is no sample file" ps5.txt || ok=0
python3 tools/mesh.py pilot seal bad-mark --mark "correct is high" --sample ledger/sample-audit.txt > ps6.txt 2>&1 && ok=0; grep -q "cannot read the mark" ps6.txt || ok=0
python3 tools/mesh.py pilot seal list --mark "correct >= 0.9" --sample ledger/sample-audit.txt > ps7.txt 2>&1 && ok=0; grep -q "cannot name a pilot" ps7.txt || ok=0
grep -qE '\| (no-mark|no-sample|gone|bad-mark|list) \|' ledger/pilots.md && ok=0
[ $ok = 1 ] && pass "a pilot needs at least one mark and a sample file" || { cat ps3.txt ps4.txt ps5.txt ps6.txt ps7.txt; fail "a pilot needs at least one mark and a sample file"; }
printf 'correct = 0.95\nsome other line\n' > res1.txt
python3 tools/mesh.py pilot score migration-audit --from res1.txt > ps8.txt 2>&1 && fail "a pilot was scored with a measure missing" || true
grep -q "the results have no line for false-joins" ps8.txt && ! grep -q "^- [0-9-]* | migration-audit | scored |" ledger/pilots.md && pass "pilot score refuses when a sealed measure has no result" || { cat ps8.txt; fail "pilot score refuses when a sealed measure has no result"; }
printf 'false-joins = 2\n' >> res1.txt; cp ledger/sample-audit.txt "$T/sample-kept.txt"; echo "P004" >> ledger/sample-audit.txt
python3 tools/mesh.py pilot score migration-audit --from res1.txt > ps9.txt 2>&1 && fail "a pilot was scored on a changed sample" || true
grep -q "has changed since it was sealed" ps9.txt && ! grep -q "^- [0-9-]* | migration-audit | scored |" ledger/pilots.md && pass "pilot score refuses when the sample changed after sealing" || { cat ps9.txt; fail "pilot score refuses when the sample changed after sealing"; }
cp "$T/sample-kept.txt" ledger/sample-audit.txt
python3 tools/mesh.py pilot score migration-audit --from res1.txt > ps10.txt 2>&1 || { cat ps10.txt; fail "pilot score failed"; }
python3 tools/mesh.py pilot seal second-try --mark "correct >= 0.9" --mark "false-joins <= 3" --sample ledger/sample-audit.txt > /dev/null 2>&1 || fail "pilot seal failed"
printf 'correct = 0.97\nfalse-joins = 4\n' > res2.txt
python3 tools/mesh.py pilot score second-try --from res2.txt > ps11.txt 2>&1 || { cat ps11.txt; fail "pilot score failed"; }
python3 tools/mesh.py pilot list > ps12.txt 2>&1
grep -q "^- [0-9-]* | migration-audit | scored | correct = 0.95 (mark >= 0.9: met); false-joins = 2 (mark <= 3: met) | passed$" ledger/pilots.md \
  && grep -q "^- [0-9-]* | second-try | scored | correct = 0.97 (mark >= 0.9: met); false-joins = 4 (mark <= 3: missed) | failed$" ledger/pilots.md \
  && grep -q "'migration-audit' PASSED" ps10.txt && grep -q "'second-try' FAILED: 1 of 2 marks missed. The result is recorded in ledger/pilots.md either way" ps11.txt \
  && grep -q "^  migration-audit: passed" ps12.txt && grep -q "^  second-try: failed" ps12.txt \
  && pass "a pilot passes only when every mark is met, and the result is recorded either way" || { cat ps10.txt ps11.txt ps12.txt ledger/pilots.md; fail "a pilot passes only when every mark is met, and the result is recorded either way"; }
python3 tools/mesh.py pilot score second-try --from res1.txt > ps13.txt 2>&1 && fail "a scored pilot was scored again" || true
grep -q "was scored on .* and failed. A result stands once recorded" ps13.txt && [ "$(grep -c '| second-try | scored |' ledger/pilots.md)" = 1 ] && pass "a pilot already scored cannot be scored again" || { cat ps13.txt; fail "a pilot already scored cannot be scored again"; }
python3 tools/mesh.py pilot seal third-try --mark "correct > 0.8" --sample ledger/sample-audit.txt > /dev/null 2>&1 || fail "pilot seal failed"
python3 tools/mesh.py health > ph.txt 2>&1
grep -q "^## Pilots sealed and not yet scored .* (1)$" ph.txt && grep -q "^  third-try: sealed [0-9-]*, marks correct > 0.8" ph.txt && grep -q "Failed and on record: second-try" ph.txt \
  && pass "health lists a pilot sealed and not scored" || { grep -A3 "Pilots" ph.txt; fail "health lists a pilot sealed and not scored"; }
# the proposition pilot's forms keep their meaning and their output: the tool of the pinned release and this one, on one copy
same=1
for cmd in "pilot status" "pilot" "pilot seal" "pilot seal --pass 2" "pilot score" "pilot prepare" "pilot nonsense"; do
  r1=0; python3 "$T/old_mesh.py" $cmd > old.txt 2>&1 || r1=$?
  r2=0; python3 tools/mesh.py $cmd > new.txt 2>&1 || r2=$?
  { cmp -s old.txt new.txt && [ $r1 = $r2 ]; } || { echo "differs: $cmd ($r1, $r2)"; diff old.txt new.txt | head; same=0; }
done
[ $same = 1 ] && pass "the proposition pilot's own commands are unchanged" || fail "the proposition pilot's own commands are unchanged"
cd "$ROOT"

# the format fixtures: a format-1 vault builds and checks with no error and none of its cards changes; one that declares
# format 2 with no format-2 line yet builds too; and the commands print what the release before format 2 printed
cd "$ROOT"
rm -rf "$T/fx"; cp -r "$ROOT/demo-vault" "$T/fx"; cd "$T/fx"; cp "$MESH" tools/mesh.py
cat > "$T/cardsums.py" <<'PY'
# a checksum of every card that build is not meant to regenerate, its generated parts (AUTO blocks, Linked from) cut out
import hashlib, json, os, re, sys
out = {}
for d in ("sources", "concepts", "findings", "tensions", "gaps", "hypotheses", "experiments", "theories", "contradictions", "data-sets", "code", "references"):
    for base, _dirs, files in os.walk(d):
        for f in files:
            if not f.endswith(".md"): continue
            p = os.path.join(base, f); t = open(p, encoding="utf-8").read().replace("\r\n", "\n")
            t = re.sub(r"<!--AUTO:START-->.*?<!--AUTO:END-->", "", t, flags=re.S).split("\n## Linked from")[0].rstrip()
            out[p.replace(os.sep, "/")] = hashlib.sha256(t.encode()).hexdigest()
json.dump(out, open(sys.argv[1], "w"), indent=0, sort_keys=True)
PY
python3 "$T/cardsums.py" "$T/fx-before.json"
python3 tools/mesh.py build > fb.txt 2>&1 || true; python3 tools/mesh.py check > fc.txt 2>&1 || true
python3 "$T/cardsums.py" "$T/fx-after.json"
[ "$(python3 -c "import json, sys; print(len(json.load(open(sys.argv[1]))))" "$T/fx-before.json")" -gt 20 ] && grep -q "^check: 0 errors" fb.txt && grep -q "^check: 0 errors" fc.txt && cmp -s "$T/fx-before.json" "$T/fx-after.json" \
  && pass "a format-1 vault builds and checks with no errors, and no card file changes" || { cat fb.txt fc.txt; diff "$T/fx-before.json" "$T/fx-after.json"; fail "a format-1 vault builds and checks with no errors, and no card file changes"; }
same=1
cat > "$T/no210.py" <<'PY'
# 2.1.0 changed, on purpose, how contradictions are shown: health's sections on them, the heads of the contradictions and
# moderators miners. Those parts are cut from both outputs, so every other line must still be the same.
import re, sys
t = open(sys.argv[1], encoding="utf-8").read()
t = re.sub(r"(?ms)^## (?:Possible contradictions not on the register|Contradictions awaiting a second reader|Contradictions disputed|Coverage by passes for conflicts|What waits for a reader of contradictions|Worth a reader's look)[^\n]*\n.*?(?=^## |\Z)", "", t)
t = re.sub(r"(?m)^(## (?:contradictions|moderators): ).*( \(\d+\))$", r"\1\2", t)
open(sys.argv[1], "w", encoding="utf-8").write(t)
PY
cat > "$T/no220.py" <<'PY'
import re, sys
t = open(sys.argv[1], encoding="utf-8").read()
t = re.sub(r"(?ms)\n## (?:Housekeeping needs|Data-set cards that state nothing|Question cards that hold several questions|Reporting inconsistencies the reader caught|Oddity cards not yet sorted|Lines recorded at reading time|What was counted, and the panels)[^\n]*\n.*?(?=\n## |\n\S|\Z)", "", t)
t = re.sub(r"(?m)^  Condition variables \(.*\n", "", t)
t = re.sub(r"(?ms)\n## (?:Likely mentions of a concept in concept text|Names in concept text that are|Relations proposed between concepts|Pairs of concepts the cards or the facts join)[^\n]*\n.*?(?=\n## |\n\S|\Z)", "", t)  # 2.3.8
t = re.sub(r"(?m)^(?:Calibration owed: |Theories and hypotheses that state no mathematics: |PLAN\.md: ).*\n", "", t)  # 2.3.14
open(sys.argv[1], "w", encoding="utf-8").write(t)
PY
find . -name "*.md" -path "./[a-z]*" -not -path "./tools/*" -exec sed -i '/^- \(answered_by\|answered_outside\|still_open\|challenged\|test_judged\|needs_of_data\|values_checked\|holds\|n\|panel\|test_kind\|tested\|measured_in\|space_map\|space_geometry\|parameter\|fitted_on\|tested_on\):: /d' {} +  # the demo's 2.2.0 lines, which the older release does not know
# 2.2.0 changed, on purpose, what gaps, routes and discover put forward (condition variables and housekeeping are left
# out, each tested in its own section) and added health sections of its own; those are taken out before comparing
for cmd in "health" "check" "parallels" "spaces"; do  # `contradictions` itself changed on purpose in 2.1.0
  python3 "$T/old_mesh.py" $cmd > old.txt 2>&1 || true
  python3 tools/mesh.py $cmd > new.txt 2>&1 || true
  python3 "$T/no210.py" old.txt; python3 "$T/no210.py" new.txt
  python3 "$T/no220.py" new.txt
  # routes --readiness gained a second block in 1.52.0, "What theory work needs:", which is not about format 2 and is
  # tested on its own above: only the first block, everything before the blank line ahead of that heading, must not change
  if [ "$cmd" = "routes --readiness" ] && grep -q "^What theory work needs:" new.txt; then head -n "$(( $(grep -n "^What theory work needs:" new.txt | cut -d: -f1) - 2 ))" new.txt > new1.txt; mv new1.txt new.txt; fi
  [ -s old.txt ] && cmp -s old.txt new.txt || { echo "differs: $cmd"; diff old.txt new.txt | head -20; same=0; }
done
[ $same = 1 ] && pass "the same commands print the same thing in a format-1 vault as the release before format 2" || fail "the same commands print the same thing in a format-1 vault as the release before format 2"
python3 - <<'PY'
import json; c = json.load(open("MESH.json", encoding="utf-8")); c["schema"] = 2; json.dump(c, open("MESH.json", "w", encoding="utf-8"), indent=1)
PY
python3 tools/mesh.py build > fb2.txt 2>&1 || true; python3 tools/mesh.py check > fc2.txt 2>&1 || true
grep -q "^check: 0 errors" fb2.txt && grep -q "^check: 0 errors" fc2.txt && grep -q '"schema": 2' MESH.json \
  && pass "a vault that declares format 2 with no format-2 lines yet builds and checks with no errors" || { cat fb2.txt fc2.txt; fail "a vault that declares format 2 with no format-2 lines yet builds and checks with no errors"; }
cd "$ROOT"

# weekly: one line of counts for trend-keeping, written once a date by the scheduled run
cd "$ROOT"
rm -rf "$T/wk"; cp -r "$ROOT/demo-vault" "$T/wk"; cd "$T/wk"; cp "$MESH" tools/mesh.py
D=$(python3 -c "import datetime; print(datetime.date.today().isoformat())"); V=$(python3 tools/mesh.py version)
python3 tools/mesh.py weekly > w1f.txt 2>&1 || { cat w1f.txt; fail "weekly failed"; }; head -1 w1f.txt > w1.txt  # 2.3.14: the line of counts comes first, and the calibration section under it
python3 - <<'PY'
import json; c = json.load(open("MESH.json", encoding="utf-8")); c["schema"] = 2; json.dump(c, open("MESH.json", "w", encoding="utf-8"), indent=1)
open("ledger/migration.md", "w").write("# Migration\n\n- 2026-12-01 | P001 | read | x\n- 2026-12-03 | P001 | coded | y\n- 2026-12-02 | P002 | read | z\nnot a line\n")
PY
python3 tools/mesh.py weekly > w2.txt 2>&1 || { cat w2.txt; fail "weekly failed in format 2"; }
cp "$ROOT/demo-vault/MESH.json" MESH.json; rm -f ledger/migration.md
[ "$(grep -c '^date=' w1f.txt)" = 1 ] && sed -n 3p w1f.txt | grep -q "^## Calibration" && grep -q "^date=$D; version=$V; sources=3; sources_read_in_full=[0-9]*; sources_extracted=3; sources_with_material_not_held=[0-9]*; evidence_cards=[0-9]*; concepts=[0-9]*; concepts_in_no_space=-; check_errors=0; check_warnings=[0-9]*; open_contradictions=[0-9]*; contradictions_awaiting_second_reader=[0-9]*; sources_in_no_conflict_pass=[0-9]*; contradictions_not_logged=[0-9]*; parallels_not_judged=[0-9]*; proposals_waiting=0; likely_mentions_waiting=[0-9]*; relations_with_no_proposal=[0-9]*; relations_waiting=0; after_paper_undecided=[0-9]*; reading_queue=[0-9]*; conclusions_with_no_expectation_line=[0-9]*; calibration_pairs_owed=[0-9]*; theories_and_hypotheses_with_no_mathematics=[0-9]*; format=1$" w1.txt \
  && grep -q "; format=2; migration_coded=1; migration_read=1$" w2.txt \
  && pass "weekly prints one line of counts with the date and the version" || { cat w1.txt w2.txt; fail "weekly prints one line of counts with the date and the version"; }
python3 tools/mesh.py weekly --write > w3.txt 2>&1 || { cat w3.txt; fail "weekly --write failed"; }
python3 tools/mesh.py weekly --write > w4.txt 2>&1 && fail "weekly wrote a second line on one date" || true
grep -q "^Written only by \`mesh.py weekly --write\`" ledger/weekly.md && [ "$(grep -c '^- date=' ledger/weekly.md)" = 1 ] && grep -q "^- $(cat w1.txt)$" ledger/weekly.md \
  && grep -q "Run \`mesh.py sync\` to send it to GitHub" w3.txt && grep -q "already holds a line for $D" w4.txt \
  && pass "weekly --write appends the line once a day and never twice" || { cat w3.txt w4.txt ledger/weekly.md; fail "weekly --write appends the line once a day and never twice"; }
sed -i "s/^- date=$D; \(.*\)sources=3;\(.*\)evidence_cards=\([0-9]*\);/- date=2026-01-05; \1sources=2;\2evidence_cards=20;/" ledger/weekly.md
python3 tools/mesh.py weekly --write > /dev/null 2>&1 || fail "weekly --write failed on a new date"
python3 tools/mesh.py weekly --trend > w5.txt 2>&1 || { cat w5.txt; fail "weekly --trend failed"; }
EV=$(sed -n 's/.*evidence_cards=\([0-9]*\);.*/\1/p' w1.txt)
grep -q "^count  *2026-01-05  *$D$" w5.txt && grep -q "^sources  *2  *3 (+1)$" w5.txt && grep -q "^evidence_cards  *20  *$EV (+$((EV - 20)))$" w5.txt && grep -q "^concepts_in_no_space  *-  *-$" w5.txt \
  && grep -q "^Moved since the line before: sources, evidence_cards\.$" w5.txt \
  && pass "weekly --trend shows what moved since the line before" || { cat w5.txt ledger/weekly.md; fail "weekly --trend shows what moved since the line before"; }
# 2.0.0: the card lines of format 2: what theories need recorded so they can be compared, their predictions checked and models composed
cd "$ROOT"
cat > "$T/f2fix.py" <<'PY'
# The format-2 fixtures (2.0.0), on a copy of the demo vault: a model card with its interface, two data-set cards,
# an assumption's kind and standing, a theory with commitments and predictions, a hypothesis's prediction, a gap's
# closure line and a null result's bound. Each line is the example FORMATS.md gives. Run in the vault's folder.
import glob, os, re, sys
def put(path, text): os.makedirs(os.path.dirname(path), exist_ok=True); open(path, "w", encoding="utf-8").write(text)
def add(glob_, lines):
    f = glob.glob(glob_)[0]; t = open(f, encoding="utf-8").read()
    t = re.sub(r"(\n## Codes\n(?:- .*\n)*)", lambda mo: mo.group(1) + "".join(f"- {l}\n" for l in lines), t, count=1)
    open(f, "w", encoding="utf-8").write(t)
d1 = glob.glob("sources/P001-*/")[0]
for n, (nm, what) in enumerate((("Film series A", "capacities of 12 films between 25 and 45 °C"), ("Film series B", "capacities of six films from a second batch")), 1):
    put(f"data-sets/D00{n}-film-series-{'ab'[n - 1]}.md", f"---\ntype: dataset\nstatus: unavailable\nupdated: 2026-12-01\n---\n# {nm}: {what}\n\n**What it is.** {what.capitalize()}, measured by batch rebinding.\n\n## Codes\n- id:: D00{n}\n- name:: {nm}\n- used_by:: [[P001]] — the films the model is fitted and tested on\n- concepts:: [[binding-capacity]], [[imprinted-polymer-film]]\n")
put(os.path.join(d1, "P001-012-capacity-falls-linearly-with-temperature.md"),
    "---\ntype: model\nstatus: derived\nupdated: 2026-12-01\n---\n# Binding capacity falls linearly with temperature in water\n\n"
    "In [[water]], [[binding-capacity|binding capacity]] falls linearly with [[temperature]] between 25 and 45 °C:\n\n$$Q(T) = Q_0 - k (T - T_0)$$\n\n"
    "**Source:** Smith & Jones 2021, Results, p. 1 · [[P001.pdf#page=1|open page]]\n\n## Codes\n- id:: P001-012\n- equation:: Q(T) = Q_0 - k (T - T_0) (eq. 1)\n"
    "- anchor:: [[P001_text#^b0002]]\n- loc:: \"Binding capacity decreased from 4.2 to 1.3 as temperature rose\"\n- when:: [[solvent]] = [[water]]\n- concepts:: [[imprinted-polymer-film]]\n"
    "- input:: [[temperature]] — the rebinding temperature, in degC\n- output:: [[binding-capacity]] — analyte bound per gram of dry film, in mg g-1\n"
    "- parameter:: [[binding-capacity]] — fitted; Q_0, the capacity at the reference temperature\n- parameter:: [[temperature]] — fixed = 25 degC; T_0, the reference temperature\n"
    "- fitted_on:: [[D001]] — capacities of 12 films between 25 and 45 °C\n- tested_on:: [[D002]] — held out; six films from a second batch\n")
add("sources/P001-*/P001-009-*.md", ["assumption:: experimental; untested — no kinetic data are shown at either temperature"])
add("gaps/G002-*.md", ["closes_when:: film thickness measured by ellipsometry in acetonitrile at 25 and 45 °C"])
add("hypotheses/H001-*.md", ["predicts:: [[binding-capacity]] = 4.0 ± 0.3 mg g-1 — when [[temperature]] = 25 degC, [[solvent]] = [[water]]; computed"])
put("theories/T001-capacity-loss-is-swelling.md",
    "---\ntype: theory\nstatus: active\nupdated: 2026-12-01\n---\n# Capacity loss on heating is solvent uptake swelling the network\n\n"
    "**Core claim.** Heating lowers binding capacity only where the film takes up the solvent: water swells the network and distorts the cavities.\n\n"
    "## Mathematical statement\n\nE1: $Q(T) = Q_0 (1 - \\alpha s(T))$ — formalised here\n\nSymbols:\n- $Q$: binding capacity, in mg per g of dry film\n- $s$: fractional thickening of the film (dimensionless)\n\nParameters:\n- $\\alpha$: fitted\n\n"
    "## Codes\n- id:: T001\n- explains:: [[K001]] — water uptake rises with temperature\n- concepts:: [[binding-capacity]], [[swelling]], [[water]], [[temperature]]\n"
    "- graded:: 2026-12-01 active — written from the claims of P001 and P002\n"
    "- commits:: C1 — water uptake on heating swells the network and distorts the cavities; rests on [[P001-009]]\n"
    "- commits:: C2 — heating without solvent uptake leaves the cavities intact\n"
    "- predicts:: C1 → [[film-thickness]] rises — when [[temperature]] = 45 degC, [[solvent]] = [[water]]; deduced\n"
    "- predicts:: C2 → [[binding-capacity]] unchanged — when [[solvent]] = [[acetonitrile]]; needs [[P001-009]]; deduced\n")
nf = glob.glob("sources/P002-*/P002-004-*.md")[0]; t = open(nf, encoding="utf-8").read()
open(nf, "w", encoding="utf-8").write(t.replace("- null:: true\n", "- null:: true — bound 0.3 mg g-1 (power 0.8, n = 4)\n"))
if "schema2" in sys.argv[1:]:
    import json; c = json.load(open("MESH.json", encoding="utf-8")); c["schema"] = 2; json.dump(c, open("MESH.json", "w", encoding="utf-8"), indent=1)
PY
f2vault() { rm -rf "$T/$1"; cp -r "$ROOT/demo-vault" "$T/$1"; cd "$T/$1"; cp "$MESH" tools/mesh.py; rm -f sources/P003-*/P003-040-*.md; python3 "$T/f2fix.py" $2 > /dev/null
  find . -name "*.md" -not -path "./tools/*" -not -path "./.brain-mesh/*" -exec sed -i '/^- \(answered_by\|answered_outside\|still_open\|challenged\|test_judged\|needs_of_data\|values_checked\|holds\|n\|panel\|test_kind\|tested\|measured_in\|space_map\|space_geometry\):: /d; /P003-040/d' {} +; }  # 2.2.0: the demo's own new lines, which the older release compared against does not know
f2edit() { python3 - "$@" <<'PY'
import glob, sys
f = glob.glob(sys.argv[1])[0]; t = open(f, encoding="utf-8").read()
for k in range(2, len(sys.argv), 2):
    assert sys.argv[k] in t, (f, sys.argv[k]); t = t.replace(sys.argv[k], sys.argv[k + 1], 1)
open(f, "w", encoding="utf-8").write(t)
PY
}
git -C "$ROOT" show "$BEFORE_FORMAT2":tools/mesh.py > "$T/old_mesh.py" 2>/dev/null || fail "the reference release 1.50.1 ($BEFORE_FORMAT2) is not in this clone's history: fetch the full history (git fetch --unshallow)"
# format 1: the same vault, every format-2 line on it, some on the wrong card and one card the brain's own reading
f2vault f2a ""
f2edit "sources/P001-*/P001-003-*.md" "## Codes
" "## Codes
- commits:: C1 — misplaced on an observation
- input:: [[D001]] — not a concept
- closes_when:: two
"
f2edit "sources/P003-*/P003-001-*.md" "## Codes
" "## Codes
- origin:: claude
"
f2edit "sources/P003-*/P003-002-*.md" "## Codes
" "## Codes
- origin:: claude
"
python3 tools/mesh.py mark P001 > /dev/null 2>&1  # the fixture's new card is drawn on the PDF: since 2.3.12 an integrated paper with a card never drawn is an error, which the older release does not know
same=1
for cmd in "check" "health" "independence" "independence K001"; do
  python3 "$T/old_mesh.py" $cmd > old.txt 2>&1 || true; python3 tools/mesh.py $cmd > new.txt 2>&1 || true
  python3 "$T/no210.py" old.txt; python3 "$T/no210.py" new.txt  # health's contradiction sections changed on purpose in 2.1.0
  python3 "$T/no220.py" new.txt  # and 2.2.0 added sections of its own
  cmp -s old.txt new.txt || { echo "differs: $cmd"; diff old.txt new.txt | head -20; same=0; }
done
python3 tools/mesh.py routes --readiness > rd.txt 2>&1
grep -q "^- null results that say how sensitive the test was: 1 of 1" rd.txt && ! grep -q "in migrated sources\|predictions recorded\|what would close them" rd.txt || { cat rd.txt; same=0; }
python3 tools/mesh.py independence K001 | grep -q "2 sources, 2 independent groups: P001 | P003" || same=0
[ $same = 1 ] && pass "a format-1 vault ignores the format-2 lines and its check output is unchanged" || fail "a format-1 vault ignores the format-2 lines and its check output is unchanged"
cd "$ROOT"
# format 2: the examples FORMATS.md gives pass check as they stand
f2vault f2b schema2
python3 tools/mesh.py build > /dev/null 2>&1; python3 tools/mesh.py check > c0.txt 2>&1
grep -q "^check: 0 errors, 0 warnings" c0.txt || { cat c0.txt; fail "a model's input, output and parameter lines are read and must link concepts"; }
python3 - "$MESH" > mi.txt 2>&1 <<'PY' || { cat mi.txt; fail "a model's input, output and parameter lines are read and must link concepts"; }
import importlib.util, sys
sp = importlib.util.spec_from_file_location("mesh", sys.argv[1]); M = importlib.util.module_from_spec(sp); sp.loader.exec_module(M)
m = M.Mesh(".")
mi = M.model_interface(m.cards["P001-012"])
assert mi["input"] == [("temperature", "the rebinding temperature, in degC")], mi
assert mi["output"] == [("binding-capacity", "analyte bound per gram of dry film, in mg g-1")], mi
assert mi["parameter"] == [("binding-capacity", "fitted", "", "Q_0, the capacity at the reference temperature"), ("temperature", "fixed", "25 degC", "T_0, the reference temperature")], mi
assert "P001-012" in m.cards["temperature"].raw or "P001-012" in {c.id for c in m.cards.values() if "temperature" in m.terms(c)}
PY
f2edit "sources/P001-*/P001-012-*.md" "- input:: [[temperature]]" "- input:: [[D001]] — the film series
- input:: [[temperature]]" "- parameter:: [[temperature]] — fixed = 25 degC" "- parameter:: [[swelling]] — fixed
- parameter:: [[film-thickness]] — guessed
- parameter:: [[temperature]] — fixed = 25 degC"
python3 tools/mesh.py check > c1.txt 2>&1 || true
grep -q "^ERROR P001-012: 'input::' links D001, which is not a concept card" c1.txt && grep -q "^warn  P001-012: 'parameter::' links swelling, whose kind is concept, not variable" c1.txt \
  && grep -q "^warn  P001-012: the parameter film-thickness is 'guessed'" c1.txt && grep -q "^warn  P001-012: the parameter swelling is fixed but gives no value" c1.txt \
  && pass "a model's input, output and parameter lines are read and must link concepts" || { cat c1.txt; fail "a model's input, output and parameter lines are read and must link concepts"; }
cd "$ROOT"
f2vault f2c schema2
f2edit "sources/P001-*/P001-003-*.md" "## Codes
" "## Codes
- commits:: C1 — misplaced on an observation
- input:: [[temperature]] — on an observation
- fitted_on:: [[D001]] — an observation may say what it was fitted on
"
f2edit "hypotheses/H001-*.md" "## Codes
" "## Codes
- closes_when:: a gap's line on a hypothesis
"
python3 tools/mesh.py check > c1.txt 2>&1 || true
grep -q "^ERROR P001-003: 'commits::' belongs on a theory card, not on an evidence card of type observation" c1.txt && grep -q "^ERROR P001-003: 'input::' belongs on an evidence card of type model, not on an evidence card of type observation" c1.txt \
  && grep -q "^ERROR H001: 'closes_when::' belongs on a gap card, not on a hypothesis card" c1.txt && ! grep -q "P001-003: 'fitted_on::' belongs" c1.txt \
  && pass "a line on the wrong kind of card is an error" || { cat c1.txt; fail "a line on the wrong kind of card is an error"; }
cd "$ROOT"
f2vault f2d schema2
f2edit "sources/P001-*/P001-012-*.md" "- fitted_on:: [[D001]]" "- fitted_on:: [[P001-003]] — the observation
- fitted_on:: [[D001]]" "- tested_on:: [[D002]] — held out" "- tested_on:: [[binding-capacity]] — held out
- tested_on:: [[D002]] — held out"
python3 tools/mesh.py check > c1.txt 2>&1 || true
grep -q "^ERROR P001-012: 'fitted_on::' must link a data-set card (D###), not P001-003" c1.txt && grep -q "^ERROR P001-012: 'tested_on::' must link a data-set card (D###), not binding-capacity" c1.txt \
  && [ "$(grep -c "must link a data-set card" c1.txt)" = 2 ] \
  && pass "fitted_on and tested_on must link data-set cards" || { cat c1.txt; fail "fitted_on and tested_on must link data-set cards"; }
cd "$ROOT"
f2vault f2e schema2
python3 tools/mesh.py check > c0.txt 2>&1 || true
f2edit "sources/P001-*/P001-012-*.md" "- tested_on:: [[D002]] — held out" "- tested_on:: [[D001]] — held out"
python3 tools/mesh.py check > c1.txt 2>&1 || true
f2edit "sources/P001-*/P001-012-*.md" "- tested_on:: [[D001]] — held out" "- tested_on:: [[D002]] — the fitting data; the authors call it validation"
python3 tools/mesh.py check > c2.txt 2>&1 || true
! grep -q "independent test" c0.txt && ! grep -q "independent test" c1.txt \
  && grep -q "^warn  P001-012: tested on the data it was fitted on (D002): not an independent test of the model" c2.txt \
  && pass "a result tested on its fitting data is marked as not an independent test" || { cat c0.txt c1.txt c2.txt; fail "a result tested on its fitting data is marked as not an independent test"; }
cd "$ROOT"
f2vault f2f schema2
f2edit "theories/T001-*.md" "- commits:: C2 — heating" "- commits:: C1 — a second first commitment
- commits:: C4 misplaced dash
- commits:: C2 — heating" "; needs [[P001-009]]; deduced" "; needs [[P001-009]]; deduced
- predicts:: C3 → [[binding-capacity]] falls; deduced
- predicts:: [[binding-capacity]] falls; plausible
- predicts:: C2 → [[no-such-variable]] rises; deduced"
python3 tools/mesh.py check > c1.txt 2>&1 || true
grep -q "^ERROR T001: the commitment number C1 is used 2 times; number each commitment once" c1.txt && grep -q "^ERROR T001: 'commits:: C4 misplaced dash' must read 'C<n> — <one proposition>'" c1.txt \
  && grep -q "^ERROR T001: 'predicts:: C3 → \[\[binding-capacity\]\] falls; deduced' names C3, which is not one of this theory's commitments (C1, C2)" c1.txt \
  && grep -q "^ERROR T001: 'predicts:: \[\[binding-capacity\]\] falls; plausible' names no commitment" c1.txt \
  && grep -q "^ERROR T001: 'predicts:: C2 → \[\[no-such-variable\]\] rises; deduced' names no variable that resolves to a concept card" c1.txt \
  && pass "commitment numbers are unique and a prediction must name one that exists" || { cat c1.txt; fail "commitment numbers are unique and a prediction must name one that exists"; }
cd "$ROOT"
python3 - "$MESH" > "$T/pp.txt" 2>&1 <<'PY' && pass "prediction_parts reads the commitment, variable, direction, conditions, assumptions and basis" || { cat "$T/pp.txt"; fail "prediction_parts reads the commitment, variable, direction, conditions, assumptions and basis"; }
import importlib.util, sys
sp = importlib.util.spec_from_file_location("mesh", sys.argv[1]); M = importlib.util.module_from_spec(sp); sp.loader.exec_module(M)
p = M.prediction_parts("C2 → [[binding-capacity]] unchanged — when [[solvent]] = [[acetonitrile]], [[temperature]] = 45 degC; needs [[P001-009-equilibrium-assumed-within-60-min]]; deduced")
assert (p["commitment"], p["variable"], p["direction"], p["value"], p["basis"], p["problems"]) == (2, "binding-capacity", "unchanged", None, "deduced", []), p
assert p["when"] == [("solvent", "[[acetonitrile]]"), ("temperature", "45 degC")] and p["needs"] == ["P001-009"], p
q = M.prediction_parts("[[binding-capacity]] = 4.0 ± 0.3 mg g-1 (SD; n = 4) -> ignored — when [[temperature]] = 25 degC; computed")
assert q["commitment"] is None and q["direction"] == "equals" and q["basis"] == "computed", q
r = M.prediction_parts("C1 -> [[film-thickness]] rises; speculative")
assert (r["commitment"], r["direction"], r["when"], r["needs"], r["basis"], r["problems"]) == (1, "rises", [], [], "speculative", []), r
v = M.prediction_parts("[[binding-capacity]] = 4.0 ± 0.3 mg g-1 (SD; n = 4) — when [[temperature]] = 25 degC; computed")
assert v["value"]["number"] == 4.0 and v["value"]["unit"] == "mg g-1" and v["value"]["n"] == 4 and v["problems"] == [], v
PY
f2vault f2g schema2
python3 - "$MESH" > pm.txt 2>&1 <<'PY' || { cat pm.txt; fail "a malformed prediction says what is wrong with it"; }
import importlib.util, sys
sp = importlib.util.spec_from_file_location("mesh", sys.argv[1]); M = importlib.util.module_from_spec(sp); sp.loader.exec_module(M)
P = lambda l: " | ".join(M.prediction_parts(l)["problems"])
assert "'sinks' is not a direction" in P("[[binding-capacity]] sinks; deduced"), P("[[binding-capacity]] sinks; deduced")
assert "must begin 'when [[<variable>]] = <value>'" in P("[[binding-capacity]] falls — if [[temperature]] = 45 degC; deduced")
assert "it must name the variable as a link" in P("binding capacity falls; deduced")
assert "it does not say how it was reached" in P("[[binding-capacity]] falls")
assert "it gives two bases, deduced and computed" in P("[[binding-capacity]] falls; deduced; computed")
assert "'maybe' is not understood" in P("[[binding-capacity]] falls; maybe; deduced")
assert "'=' is followed by no value" in P("[[binding-capacity]] = ; deduced")
assert "must be followed by →" in P("C1 [[binding-capacity]] falls; deduced")
PY
f2edit "hypotheses/H001-*.md" "; computed" "; computed
- predicts:: [[binding-capacity]] sinks — when [[temperature]] = 45 degC
- predicts:: C1 → [[binding-capacity]] falls; plausible
- predicts:: [[binding-capacity]] falls; needs [[K001]]; plausible"
python3 tools/mesh.py check > c1.txt 2>&1 || true
grep -q "^warn  H001: 'predicts:: \[\[binding-capacity\]\] sinks — when \[\[temperature\]\] = 45 degC': 'sinks' is not a direction: write rises, falls, unchanged or = <value with unit>; it does not say how it was reached" c1.txt \
  && grep -q "^warn  H001: 'predicts:: C1 → \[\[binding-capacity\]\] falls; plausible': a hypothesis has no numbered commitments; leave out 'C1 → '" c1.txt \
  && grep -q "^warn  H001: 'predicts:: \[\[binding-capacity\]\] falls; needs \[\[K001\]\]; plausible' needs K001, which is not an assumption card" c1.txt && ! grep -q "^ERROR H001" c1.txt \
  && pass "a malformed prediction says what is wrong with it" || { cat c1.txt; fail "a malformed prediction says what is wrong with it"; }
cd "$ROOT"
f2vault f2h schema2
f2edit "sources/P001-*/P001-009-*.md" "- assumption:: experimental; untested" "- assumption:: guessed; unknown"
python3 tools/mesh.py check > c1.txt 2>&1 || true
f2edit "sources/P001-*/P001-009-*.md" "- assumption:: guessed; unknown" "- assumption:: measurement"
python3 tools/mesh.py check > c2.txt 2>&1 || true
python3 tools/mesh.py schema --markers > mk.txt 2>&1
grep -q "^ERROR P001-009: the assumption's kind 'guessed' is not one of mathematical, structural, mechanistic, statistical, biological, experimental, measurement, approximation" c1.txt \
  && grep -q "^ERROR P001-009: the assumption's standing 'unknown' is not one of established, supported, untested, convenient, contested, contradicted" c1.txt \
  && grep -q "^ERROR P001-009: the assumption's standing 'not given'" c2.txt && ! grep -q "assumption's kind" c2.txt \
  && python3 -c "import json,sys; d=json.load(open('mk.txt')); a=d['assumption']; assert a['values']['kind'][0]=='mathematical' and 'untested' in a['values']['standing'] and a['types']==['assumption']; assert d['tested_on']['values'][2]=='the fitting data'" \
  && pass "an assumption's kind and standing come from the lists" || { cat c1.txt c2.txt; fail "an assumption's kind and standing come from the lists"; }
cd "$ROOT"
f2vault f2i schema2
f2edit "gaps/G002-*.md" "- closes_when:: film thickness measured by ellipsometry in acetonitrile at 25 and 45 °C
" ""
python3 tools/mesh.py check > c1.txt 2>&1 || true
f2edit "gaps/G001-*.md" "status: closed" "status: fillable"
python3 tools/mesh.py check > c2.txt 2>&1 || true
grep -q "^warn  G002: a confirmed gap with no closure line: add '- closes_when:: <the evidence that would close it>'" c1.txt && ! grep -q "G001: a .* gap with no closure line" c1.txt \
  && grep -q "^warn  G001: a fillable gap with no closure line" c2.txt \
  && pass "a gap that is fillable or confirmed with no closure line is warned about" || { cat c1.txt c2.txt; fail "a gap that is fillable or confirmed with no closure line is warned about"; }
cd "$ROOT"
f2vault f2j schema2
python3 tools/mesh.py mark P001 > /dev/null 2>&1  # the fixture's new card is drawn on the PDF, or check names it (2.3.12) and the test below asks that P001-012 is not named
f2edit "sources/P001-*/P001-012-*.md" "- input:: [[temperature]] — the rebinding temperature, in degC
" ""
f2edit "sources/P001-*/P001-009-*.md" "- assumption:: experimental; untested — no kinetic data are shown at either temperature
" ""
mkdir -p ledger; printf -- '- 2026-12-01 | P001 | 0 | - | format 2 declared for the vault | audit none\n- 2026-12-01 | P002 | 0 | - | format 2 declared for the vault | audit none\n- 2026-12-01 | P003 | 0 | - | format 2 declared for the vault | audit none\n' > ledger/migration.md  # a source the ledger does not name was extracted under format 2 and owes its lines; one at level 0 does not yet
python3 tools/mesh.py check > c1.txt 2>&1 || true
printf -- '- 2026-12-01 | P001 | 0 | - | registered | audit none\n- 2026-12-14 | P001 | 1 | abc1234 | value lines read in parts | audit pending\n- 2026-12-14 | P002 | 1 | abc1234 | value lines read in parts | audit pending\n' > ledger/migration.md
python3 tools/mesh.py check > c2.txt 2>&1 || true
! grep -q "owed" c1.txt && ! grep -q "P001-012" c2.txt \
  && grep -q "^warn  P001-009: owed: an assumption card with no '- assumption:: <kind>; <standing>' line, on a migrated source" c2.txt && [ "$(grep -c "owed" c2.txt)" = 1 ] \
  && python3 -c "import importlib.util,sys; sp=importlib.util.spec_from_file_location('mesh','tools/mesh.py'); M=importlib.util.module_from_spec(sp); sp.loader.exec_module(M); assert M.migration_levels('.')=={'P001':1,'P002':1}, M.migration_levels('.')" \
  && pass "a model card owes no interface, and an assumption its standing only once its source is migrated" || { cat c1.txt c2.txt; fail "a model card owes no interface, and an assumption its standing only once its source is migrated"; }
cd "$ROOT"
f2vault f2k schema2
for c in P003-001 P003-002; do f2edit "sources/P003-*/$c-*.md" "## Codes
" "## Codes
- origin:: claude
"; done
python3 tools/mesh.py independence K001 > i1.txt 2>&1
python3 tools/mesh.py check > c1.txt 2>&1 || true
for c in P001-003 P001-004; do f2edit "sources/P001-*/$c-*.md" "## Codes
" "## Codes
- origin:: claude
"; done
python3 tools/mesh.py check > c2.txt 2>&1 || true
grep -q "1 source, 1 independent group: P001$" i1.txt && grep -q "not counted, the brain's own reading (origin:: claude): P003-001, P003-002" i1.txt && ! grep -q "K001: graded" c1.txt \
  && grep -q "^warn  K001: graded probable, but every card it rests on is the brain's own reading (origin:: claude), which is not independent support" c2.txt \
  && pass "a card that is the brain's own reading adds no independent group in a format-2 vault" || { cat i1.txt c1.txt c2.txt; fail "a card that is the brain's own reading adds no independent group in a format-2 vault"; }
cd "$ROOT"
f2vault f2l schema2
printf -- '- 2026-12-14 | P001 | 1 | abc1234 | value lines read in parts | audit pending\n' > ledger/migration.md
python3 tools/mesh.py routes --readiness > rd.txt 2>&1; python3 tools/mesh.py health > h1.txt 2>&1
! grep -q "model cards with an input and an output" rd.txt && grep -q "^- assumption cards with a kind and a standing, in migrated sources: 1 of 1 (100%)" rd.txt \
  && grep -q "^- predictions recorded on theory and hypothesis cards: 3 · limits:" rd.txt && grep -q "^- predictions with an observation of their variable under their conditions: 3 of 3 (100%)" rd.txt \
  && grep -q "^- fillable and confirmed gaps that say what would close them: 1 of 1 (100%)" rd.txt \
  && grep -q "^- null results that say how sensitive the test was: 1 of 1 (100%)" rd.txt \
  && grep -A1 "^## Assumptions marked untested that a prediction needs" h1.txt | grep -q "P001-009 .*\[needed by T001\]" \
  && pass "readiness counts standings, predictions and closure lines in a format-2 vault" || { cat rd.txt; grep -A3 "Assumptions marked" h1.txt; fail "readiness counts standings, predictions and closure lines in a format-2 vault"; }
# 2.0.0: moving a vault to format 2 (`migrate`), source by source in levels, only ever adding lines
cd "$ROOT"
rm -rf "$T/mig"; cp -r "$ROOT/demo-vault" "$T/mig"; cd "$T/mig"; cp "$MESH" tools/mesh.py
python3 - <<'PY'
import glob, os
d = glob.glob("sources/P001-*/")[0]
card = lambda name, typ, status, title, codes: open(os.path.join(d, name + ".md"), "w").write(
    f"---\ntype: {typ}\nstatus: {status}\nupdated: 2026-12-01\n---\n# {title}\n\n{title}, with a slope of 0.145 per degC.\n\n**Source:** Smith & Jones 2021, Results, p. 1 · [[P001.pdf#page=1|open page]]\n\n## Codes\n" + "".join(f"- {c}\n" for c in codes))
card("P001-012-capacity-falls-linearly-with-temperature", "model", "derived", "Binding capacity falls linearly with temperature in water",
     ["id:: P001-012", "value:: [[binding-capacity]] = 0.145 per degC (slope)", "when:: [[solvent]] = [[water]]", "concepts:: [[temperature]], [[film-thickness]]", "uses_data:: [[D001]], [[D002]], [[D003]], [[D004]]", "anchor:: [[P001_text#^b0004]]", 'loc:: "At 45 °C it decreased to 1.3"', "origin:: claude"])
os.makedirs("data-sets", exist_ok=True)
for n, what in ((1, "rebinding runs"), (2, "swelling runs"), (3, "ageing runs"), (4, "solvent runs")): open(f"data-sets/D00{n}-{what.replace(' ', '-')}.md", "w").write("---\ntype: dataset\nstatus: open\nupdated: 2026-12-01\n---\n# The rebinding runs of the imprinted films at two temperatures in water\n\n"
    "**What it is.** Every rebinding run of the imprinted polymer films in water at 25 and 45 degC, as deposited by the authors.\n\n**What it contains.** Binding capacity per film and temperature.\n\n"
    "## Codes\n- id:: D001\n- name:: rebinding runs\n- url:: https://example.org/rebinding-runs\n- concepts:: [[binding-capacity]], [[temperature]]\n- used_by:: [[P001]] — fitting the model\n".replace("rebinding", what.split()[0]).replace("D001", f"D00{n}"))
PY
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt || { cat b.txt; fail "the migration fixture builds"; }
git init -q; echo "/*.txt" >> .git/info/exclude; git config user.email t@example.org; git config user.name test; git add -A; git commit -qm "format 1"
python3 tools/mesh.py migrate status > out.txt 2>&1
grep -q "this vault is at format 1" out.txt && grep -q "with the 3 sources that hold evidence cards at level 0" out.txt && [ -z "$(git status --porcelain)" ] && grep -q '"schema": 1' MESH.json \
  && pass "migrate status in a format-1 vault says so and changes nothing" || { cat out.txt; git status --porcelain; fail "migrate status in a format-1 vault says so and changes nothing"; }
ok=1
python3 tools/mesh.py migrate start > out.txt 2>&1 && ok=0; grep -q "no git tag \`format-1-final\`" out.txt && grep -q "git tag format-1-final" out.txt || ok=0
git tag format-1-final; echo "a note" > stray.md
python3 tools/mesh.py migrate start > out2.txt 2>&1 && ok=0; grep -q "uncommitted changes" out2.txt || ok=0
rm stray.md; grep -q '"schema": 1' MESH.json && [ ! -f ledger/migration.md ] || ok=0
[ $ok = 1 ] && pass "migrate start refuses without the format-1-final tag, and with uncommitted changes" || { cat out.txt out2.txt; fail "migrate start refuses without the format-1-final tag, and with uncommitted changes"; }
python3 tools/mesh.py migrate start > out.txt 2>&1; cp ledger/migration.md led1.md
python3 tools/mesh.py migrate start > out2.txt 2>&1
grep -q '"schema": 2' MESH.json && [ "$(grep -c '| 0 | [0-9a-f]* | format 2 declared for the vault | audit none$' ledger/migration.md)" = 3 ] && grep -q "already done" out2.txt && cmp -s led1.md ledger/migration.md \
  && pass "migrate start declares format 2, starts the ledger and is harmless twice" || { cat out.txt out2.txt ledger/migration.md; fail "migrate start declares format 2, starts the ledger and is harmless twice"; }
rm led1.md; git add -A; git commit -qm "migrate: format 2 declared"
python3 tools/mesh.py migrate propose P001 > out.txt 2>&1; python3 tools/mesh.py migrate propose P002 >> out.txt 2>&1
R1=$(ls sources/P001-*/P001_migration.md); R2=$(ls sources/P002-*/P002_migration.md); ok=1
for want in "    - fitted_on:: \[\[D001\]\] — <which part?>" "    - fitted_on:: \[\[D004\]\] — <which part?>" "    - assumption:: <kind?>; <standing?> — <note?>" "Rests on: \`- uses_data:: \[\[D001"; do grep -q -- "$want" "$R1" || { echo "missing in P001: $want"; ok=0; }; done
grep -q -- "    - null:: <true — bound" "$R2" && grep -q -- "Replaces the line: \`- null:: true\`" "$R2" && grep -q "## Possible predictions the authors state (1)" "$R2" && grep -q "P002-006" "$R2" || ok=0
! grep -q "    - .*P002-006" "$R2" && grep -q "## How to accept" "$R1" || ok=0
grep -q "^    - \(input\|output\)::" "$R1" && { echo "a model's input or output was drafted"; ok=0; }  # 2.2.0: owed by nobody
[ $ok = 1 ] && pass "migrate propose drafts a model's fitting data, an assumption's kind and a null's bound, and lists the speculative claims" || { cat out.txt "$R1" "$R2"; fail "migrate propose drafts a model's fitting data, an assumption's kind and a null's bound, and lists the speculative claims"; }
rm -rf "$T/mig_before"; cp -r sources "$T/mig_before"; cp ledger/migration.md "$T/mig_led.md"
python3 tools/mesh.py migrate accept P001 all > out.txt 2>&1 && { cat out.txt; fail "migrate accept refuses a candidate the reader has not completed"; }
grep -q "nothing was written" out.txt && grep -q "not completed, still asks <kind?>, <standing?>, <note?>" out.txt && diff -r -q "$T/mig_before" sources > /dev/null && cmp -s "$T/mig_led.md" ledger/migration.md \
  && pass "migrate accept refuses a candidate the reader has not completed" || { cat out.txt; fail "migrate accept refuses a candidate the reader has not completed"; }
python3 - "$R1" "$R2" <<'PY'
import sys
p1, p2 = sys.argv[1], sys.argv[2]
t = open(p1).read()
for a, b in [("<kind?>; <standing?> — <note?>", "experimental; untested — no kinetic data are shown"), ("[[D001]] — <which part?>", "[[D001]] — the runs in water"),
             ("[[D002]] — <which part?>", "[[D002]] — the runs at 25 and 45 degC"), ("[[D004]] — <which part?>", "[[D004]] — the runs in water")]:
    assert a in t, a; t = t.replace(a, b)
open(p1, "w").write(t)
t = open(p2).read(); i = t.index("    - null:: <"); j = t.index("\n", i); open(p2, "w").write(t[:i] + "    - null:: true — no bound given" + t[j:])
PY
# 2.0.2: accepting some of a source's candidates writes their lines and leaves its level where it was
rm -rf "$T/mig_part"; cp -r . "$T/mig_part"
(cd "$T/mig_part" && python3 tools/mesh.py migrate accept P001 1-2 > part.txt 2>&1; python3 tools/mesh.py migrate status > st.txt 2>&1
 grep -q "3 candidates still to decide (no. 3, 4, 5), so P001 stays at level 0" part.txt && tail -1 ledger/migration.md | grep -q "| P001 | 0 | [0-9a-f]* | accepted 2 of 5 proposed candidate lines (2 written, 0 already on their cards); 3 still to decide | audit pending$" \
   && grep -q "level 0: .*P001" st.txt && grep -q -- "- assumption:: experimental; untested" sources/P001-*/P001-009-*.md) \
  && pass "accepting part of a source's candidates writes their lines and does not call the source migrated" || { cat "$T/mig_part/part.txt" "$T/mig_part/st.txt"; tail -2 "$T/mig_part/ledger/migration.md"; fail "accepting part of a source's candidates writes their lines and does not call the source migrated"; }
python3 tools/mesh.py migrate accept P001 all --except 4 > out.txt 2>&1; python3 tools/mesh.py migrate accept P002 all >> out.txt 2>&1
python3 - "$T/mig_before" sources > cmp.txt 2>&1 <<'PY'
import sys, os
old, new = sys.argv[1], sys.argv[2]; added, replaced, bad = 0, 0, []
for dp, _d, fs in os.walk(new):
    for f in fs:
        if not f.endswith(".md") or f.endswith("_migration.md"): continue
        pn = os.path.join(dp, f); po = os.path.join(old, os.path.relpath(pn, new))
        if not os.path.exists(po): bad.append("new file " + f); continue
        a, b = open(po).read().split("\n"), open(pn).read().split("\n")
        if a == b: continue
        i = 0; extra = []
        for line in b:
            if i < len(a) and line == a[i]: i += 1
            elif i < len(a) and a[i] == "- null:: true" and line == "- null:: true — no bound given": i += 1; replaced += 1
            else: extra.append(line)
        if i != len(a): bad.append(f"{f}: an existing line was changed or removed")
        if any(not e.startswith(("- input:: ", "- output:: ", "- parameter:: ", "- fitted_on:: ", "- assumption:: ")) for e in extra): bad.append(f"{f}: added {extra}")
        added += len(extra)
print(f"added {added} replaced {replaced}"); print("\n".join(bad))
PY
C12=$(ls sources/P001-*/P001-012-*.md)
grep -q "added 4 replaced 1" cmp.txt && [ "$(wc -l < cmp.txt)" -le 2 ] && ! grep -q . <(sed 1d cmp.txt) && grep -q -- "- fitted_on:: \[\[D002[^]]*\]\] — the runs at 25 and 45 degC" "$C12" && ! grep -q -- "- fitted_on:: \[\[D003" "$C12" \
  && grep -q "| P001 | 1 | [0-9a-f]* | accepted 4 of 5 proposed candidate lines (4 written, 0 already on their cards); left out by name: 4 | audit pending$" ledger/migration.md && grep -q "| P002 | 1 |.*| audit pending$" ledger/migration.md \
  && [ "$(grep -c '^Accepted on ' "$R1")" = 4 ] && python3 tools/mesh.py build 2>&1 | grep -q "check: 0 errors" \
  && pass "migrate accept writes the completed lines onto their cards, changes nothing else on them, and records level 1" || { cat out.txt cmp.txt; tail -3 ledger/migration.md; fail "migrate accept writes the completed lines onto their cards, changes nothing else on them, and records level 1"; }
git add -A; git commit -qm "migrate P001 P002 level 1"; rm -rf "$T/mig_before"; cp -r sources "$T/mig_before"; cp ledger/migration.md "$T/mig_led.md"
python3 tools/mesh.py migrate accept P001 all --except 4 > out.txt 2>&1; python3 tools/mesh.py migrate accept P001 1-3 >> out.txt 2>&1
grep -q "already accepted" out.txt && diff -r -q "$T/mig_before" sources > /dev/null && cmp -s "$T/mig_led.md" ledger/migration.md || { cat out.txt; fail "accepting twice adds nothing"; }
sed -i '/^Accepted on /d' "$R1"; python3 tools/mesh.py migrate accept P001 all --except 4 > out.txt 2>&1   # the marks gone, and build has since written the data set's full name
grep -q "0 lines written onto 0 cards of P001, 4 already there" out.txt && diff -r -q -x '*_migration.md' "$T/mig_before" sources > /dev/null && tail -1 ledger/migration.md | grep -q "(0 written, 4 already on their cards); left out by name: 4 | audit none$" \
  && pass "accepting twice adds nothing" || { cat out.txt; diff -r "$T/mig_before" sources | head; fail "accepting twice adds nothing"; }
ok=1
python3 tools/mesh.py migrate done P001 2 --lens L001 > out.txt 2>&1 && ok=0; grep -q "ledger/lenses.md has no lens pass L001" out.txt || ok=0
printf '\n## L001 — which data set does each model of capacity rest on (2026-12-15)\n- P001: one more card\n' >> ledger/lenses.md
python3 - <<'PY'
import glob, os
d = glob.glob("sources/P001-*/")[0]
open(os.path.join(d, "P001-013-capacity-runs-from-one-batch.md"), "w").write("---\ntype: method\nstatus: reported\nupdated: 2026-12-15\n---\n# The binding runs come from one batch of films\n\nThe [[batch-rebinding-assay|rebinding assay]] was run on films from one batch.\n\n**Source:** Smith & Jones 2021, Methods, p. 1 · [[P001.pdf#page=1|open page]]\n\n## Codes\n- id:: P001-013\n- concepts:: [[batch-rebinding-assay]]\n- anchor:: [[P001_text#^b0003]]\n- loc:: \"using three replicate films per condition\"\n- lens:: L001\n- origin:: claude\n")
PY
python3 tools/mesh.py migrate done P003 2 --lens L001 > out2.txt 2>&1 && ok=0; grep -q "P003 is not at level 1 yet" out2.txt || ok=0
python3 tools/mesh.py migrate done P001 2 --lens L001 > out3.txt 2>&1 || ok=0
grep -q "| P001 | 2 | [0-9a-f]* | lens pass L001: 1 card carries it | audit pending$" ledger/migration.md || ok=0
[ $ok = 1 ] && pass "migrate done needs a lens pass that exists, and records level 2" || { cat out.txt out2.txt out3.txt; fail "migrate done needs a lens pass that exists, and records level 2"; }
python3 tools/mesh.py build > /dev/null 2>&1; git add -A; git commit -qm "migrate P001 level 2"
python3 tools/mesh.py migrate audit --sample --min 3 > s1.txt 2>&1; python3 tools/mesh.py migrate audit --sample --min 3 > s2.txt 2>&1
python3 tools/mesh.py migrate audit --sample > s3.txt 2>&1
cmp -s s1.txt s2.txt && grep -q "^3 of the 6 lines added by the 3 batches awaiting audit" <(sed 's/^migrate audit: //' s1.txt) && grep -q "^3\. " s1.txt && ! grep -q "^4\. " s1.txt && grep -q "^6\. " s3.txt && grep -q "loc: " s1.txt \
  && rm s1.txt s2.txt s3.txt && [ -z "$(git status --porcelain)" ] && pass "migrate audit --sample is repeatable and writes nothing" || { cat s1.txt s3.txt; git status --porcelain; fail "migrate audit --sample is repeatable and writes nothing"; }
rm -rf "$T/mig2"; cp -r "$T/mig" "$T/mig2"; ok=1
cd "$T/mig2"; python3 tools/mesh.py migrate audit record --checked 20 --correct 18 > out.txt 2>&1 || ok=0
grep -q "below the mark of 0.95" out.txt && grep -q "to be reverted" out.txt && grep -q "git revert" out.txt && [ "$(grep -c '| audit failed 18 of 20$' ledger/migration.md)" = 3 ] || ok=0
tail -1 ledger/migration.md | grep -q "| P002 | 0 |" && grep -q "| P001 | 0 | .*audit of the level 1 batch.*failed 18 of 20" ledger/migration.md || ok=0
cd "$T/mig"; printf '# Pilots\n\n- 2026-12-01 | migration-audit | sealed | correct >= 0.9 | set before any batch was checked\n' > ledger/pilots.md
python3 tools/mesh.py migrate audit record --checked 20 --correct 18 --mark 0.99 > out.txt 2>&1 && ok=0; grep -q "sealed at 0.9" out.txt || ok=0
python3 tools/mesh.py migrate audit record --checked 20 --correct 18 > out.txt 2>&1 || ok=0
grep -q "meets the mark sealed in ledger/pilots.md of 0.9" out.txt && [ "$(grep -c '| audit passed 18 of 20$' ledger/migration.md)" = 3 ] && grep -q "| P001 | 2 | .*audit of the level 2 batch.*passed" ledger/migration.md || ok=0
python3 tools/mesh.py migrate status > st.txt 2>&1; grep -q "Batches awaiting audit: 0" st.txt || ok=0
[ $ok = 1 ] && pass "an audit below the mark is recorded as failed, and one at the mark as passed" || { cat out.txt st.txt; tail -8 ledger/migration.md; fail "an audit below the mark is recorded as failed, and one at the mark as passed"; }
ok=1; cd "$T/mig2"
python3 tools/mesh.py sync --no-push > sy.txt 2>&1 || ok=0
grep -q "^Migration: 3 sources at level 0, 0 at level 1, 0 at level 2; 0 batches await audit; 2 failed their audit" sy.txt || ok=0
python3 tools/mesh.py health > h.txt 2>&1; grep -q "## Sources not yet migrated to level 2, by level" h.txt && grep -q "^  level 0: P001, P002, P003 (3)" h.txt && grep -q "## Migration batches awaiting audit, or failed .* (2)$" h.txt || ok=0
python3 tools/mesh.py routes --readiness > r.txt 2>&1; grep -q "sources migrated to level 1 or more: 0 of 3" r.txt || ok=0
rm -rf "$T/mig1"; cp -r "$ROOT/demo-vault" "$T/mig1"; cd "$T/mig1"; cp "$MESH" tools/mesh.py; git init -q; git config user.email t@example.org; git config user.name test; git add -A; git commit -qm "format 1"
python3 tools/mesh.py sync --no-push > sy.txt 2>&1 || ok=0; ! grep -q "Migration" sy.txt || ok=0
python3 tools/mesh.py health > h.txt 2>&1; ! grep -q "migrated\|Migration" h.txt || ok=0
python3 tools/mesh.py routes --readiness > r.txt 2>&1; ! grep -q "migrated to level" r.txt || ok=0
[ $ok = 1 ] && pass "sync and health say what is not yet migrated, in a format-2 vault only" || { cat "$T/mig2/sy.txt" sy.txt; grep -i -A3 "migrat" "$T/mig2/h.txt" h.txt; fail "sync and health say what is not yet migrated, in a format-2 vault only"; }
cd "$ROOT"
git -C "$ROOT" show "$BEFORE_FORMAT2":tools/mesh.py > "$T/old_mesh.py" 2>/dev/null || fail "the reference release 1.50.1 ($BEFORE_FORMAT2) is not in this clone's history: fetch the full history (git fetch --unshallow)"
rm -rf "$T/migA" "$T/migB"; cp -r "$ROOT/demo-vault" "$T/migA"; cp -r "$ROOT/demo-vault" "$T/migB"; cp "$T/old_mesh.py" "$T/migA/tools/mesh.py"; cp "$MESH" "$T/migB/tools/mesh.py"
for v in migA migB; do find "$T/$v" -name "*.md" -not -path "*/tools/*" -not -path "*/.brain-mesh/*" -exec sed -i '/^- \(answered_by\|answered_outside\|still_open\|challenged\|test_judged\|needs_of_data\|values_checked\|holds\|n\|panel\|test_kind\|tested\|measured_in\|space_map\|space_geometry\|parameter\|fitted_on\|tested_on\):: /d' {} +; done  # 2.2.0: the demo's new lines, which the older release does not know
for v in migA migB; do (cd "$T/$v" && python3 tools/mesh.py build > "$T/$v.build" 2>&1; python3 tools/mesh.py check > "$T/$v.check" 2>&1; python3 tools/mesh.py migrate status > /dev/null 2>&1 || true); done
cmp -s "$T/migA.build" "$T/migB.build" && cmp -s "$T/migA.check" "$T/migB.check" && diff -r -q -x .scratch -x mesh.py "$T/migA" "$T/migB" > /dev/null \
  && pass "a format-1 vault's build and check are unchanged by the migrate code" || { diff "$T/migA.build" "$T/migB.build"; diff -r -q -x .scratch -x mesh.py "$T/migA" "$T/migB"; fail "a format-1 vault's build and check are unchanged by the migrate code"; }
# 2.0.1: the scale generator, and discovery holding only what it prints with every count exact
rm -rf "$T/sc"; python3 "$ROOT/tests/scale.py" make "$T/sc" --sources 6 --cards-per-source 20 --seed 3 > /dev/null; cd "$T/sc"; cp "$MESH" tools/mesh.py
python3 tools/mesh.py build > /dev/null 2>&1; python3 tools/mesh.py check > sc1.txt 2>&1 || true
grep -q "^check: 0 errors" sc1.txt && pass "the scale generator makes a vault the tool builds with no errors" || { head -20 sc1.txt; fail "the scale generator makes a vault the tool builds with no errors"; }
python3 tools/mesh.py discover > sc2.txt 2>&1 && grep -q "^## bridges: .*([0-9]*)$" sc2.txt && grep -q "^[0-9]* signals" sc2.txt && pass "discover runs on a generated vault" || { tail -20 sc2.txt; fail "discover runs on a generated vault"; }
n=$(grep "^## bridges: " sc2.txt | sed 's/.*(\([0-9]*\))$/\1/'); python3 tools/mesh.py discover bridges --top 100000 > sc3.txt 2>&1
[ "$n" -gt 3 ] && [ "$(grep -c '^  [0-9]*\. \[' sc3.txt)" = "$n" ] && grep -q "^  … $((n - 3)) more" sc2.txt && pass "a miner's count is the number of signals it lists in full, and the overview's 'more' line is that count less those shown" || { echo "count $n"; grep -c '^  [0-9]*\. \[' sc3.txt; fail "discover counts"; }
cd "$ROOT"
# 2.0.2: what the first trial on a working vault showed wrong: a card that format 2 would reject is found before the
# format is declared; several DOIs given with commas are several works; a source is read in full when no held page
# was skimmed, whatever files it was never given
cd "$ROOT"
python3 - "$MESH" <<'PY' && pass "several DOIs given to --found with commas and no space are read as several works" || fail "several DOIs given to --found with commas and no space are read as several works"
import importlib.util, sys
spec = importlib.util.spec_from_file_location("mesh", sys.argv[1]); M = importlib.util.module_from_spec(spec); spec.loader.exec_module(M)
assert M.found_items("10.5555/a.1,10.5555/b.2;R0003 doi: 10.5555/c.3, https://doi.org/10.5555/d.4") == ["10.5555/a.1", "10.5555/b.2", "10.5555/c.3", "10.5555/d.4", "R0003"], M.found_items("10.5555/a.1,10.5555/b.2;R0003 doi: 10.5555/c.3, https://doi.org/10.5555/d.4")
assert M.found_items("10.5555/fwd.2025, doi:10.5555/new.2025") == ["10.5555/fwd.2025", "10.5555/new.2025"]
PY
f2vault rc ""
wk() { python3 tools/mesh.py weekly | tr ';' '\n' | grep "sources_$1=" | cut -d= -f2; }
[ "$(wk read_in_full)" = 3 ] && [ "$(wk with_material_not_held)" = 0 ] || { python3 tools/mesh.py weekly; fail "the fixture's three sources are read in full"; }
f2edit "sources/P001-*/P001-smith-*.md" "- coverage:: Supplementary material | none |" "- coverage:: Supplementary tables | missing | named in the paper, never supplied
- coverage:: Supplementary material | none |"
[ "$(wk read_in_full)" = 3 ] && [ "$(wk with_material_not_held)" = 1 ] || { python3 tools/mesh.py weekly; fail "a file never supplied is not unread text, and is counted on its own"; }
f2edit "sources/P002-*/P002-garcia-*.md" "- coverage:: Discussion | full |" "- coverage:: Discussion | skim |"
[ "$(wk read_in_full)" = 2 ] && python3 tools/mesh.py routes --readiness | grep -q "^- sources read in full: 2 of 3 " \
  && pass "a source is read in full when no held page was skimmed; a supplement it lacks or was never given does not count against it" || { python3 tools/mesh.py weekly; fail "a source is read in full when no held page was skimmed"; }
f2vault pf ""
f2edit "sources/P001-*/P001-002-*.md" "## Codes
" "## Codes
- assumption:: the film is at equilibrium when read
"
git init -q; echo "/*.txt" >> .git/info/exclude; git config user.email t@example.org; git config user.name test; git add -A; git commit -qm "format 1"; git tag format-1-final
python3 tools/mesh.py migrate start > out.txt 2>&1 && { cat out.txt; fail "migrate start declared format 2 over a card it would reject"; }
grep -q "nothing was changed" out.txt && grep -q "P001-002: 'assumption::' belongs on" out.txt && grep -q '"schema": 1' MESH.json && [ ! -f ledger/migration.md ] && [ -z "$(git status --porcelain)" ] || { cat out.txt; fail "migrate start names the cards format 2 would reject and changes nothing"; }
f2edit "sources/P001-*/P001-002-*.md" "- assumption:: the film is at equilibrium when read
" ""
git add -A; git commit -qm "the line moved"; python3 tools/mesh.py migrate start > out.txt 2>&1
grep -q '"schema": 2' MESH.json && pass "migrate start names the cards format 2 would reject, changes nothing, and goes through once they are put right" || { cat out.txt; fail "migrate start after the cards are put right"; }
printf -- '# What the brain put out\n\n- [new] the first\n- [known] the second\n- [ ] the third\n' > sheet.md
python3 tools/mesh.py pilot tally sheet.md > out.txt 2>&1 && { cat out.txt; fail "a sheet with an unscored item was counted"; }
grep -q "1 of the 3 items are not scored yet" out.txt || { cat out.txt; fail "pilot tally says what is not scored"; }
printf -- '# What the brain put out\n\n- [new] the first\n- [known] the second\n- [wrong] the third\n- [Known] the fourth\n' > sheet.md
python3 tools/mesh.py pilot tally sheet.md > out.txt 2>&1
grep -q "^owner-new = 1$" out.txt && grep -q "^owner-known = 2$" out.txt && grep -q "^owner-wrong-share = 0.250$" out.txt && pass "pilot tally counts the owner's scores and refuses a sheet not fully scored" || { cat out.txt; fail "pilot tally counts the owner's scores"; }
# 2.0.2: the ten science scenarios. Each is a small brain in which the right answer is known beforehand; the tool must
# give it. What a later build must add is said for each in tests/SCENARIOS.md and is not asserted here. A scenario that
# gives a wrong answer fails the suite; `$T/scenarios.txt` lists how each came out.
cd "$ROOT"
: > "$T/scenarios.txt"
scn() { echo "scenario $1: $2" >> "$T/scenarios.txt"; pass "scenario $1: $2"; }
newobs() { python3 - "$@" <<'PY'
import sys, glob, os
pid, n, slug, title, value, temp, solvent = sys.argv[1:8]
d = glob.glob(f"sources/{pid}-*/")[0]
open(os.path.join(d, f"{pid}-{n}-{slug}.md"), "w", encoding="utf-8").write(
    f"---\ntype: observation\nstatus: measured\nupdated: 2026-12-01\n---\n# {title}\n\n{title}.\n\n**Source:** p. 1\n\n## Codes\n- id:: {pid}-{n}\n"
    f"- value:: [[binding-capacity]] = {value}\n- when:: [[temperature]] = {temp}\n- when:: [[solvent]] = [[{solvent}]]\n- concepts:: [[imprinted-polymer-film]]\n")
PY
}
rivalT() { cat > theories/T002-capacity-loss-is-thermal-damage.md <<'CARD'
---
type: theory
status: active
updated: 2026-12-01
---
# Capacity loss on heating is thermal damage to the cavities

**Core claim.** Heat itself degrades the imprinted cavities, whatever the solvent.

## Mathematical statement

E1: $Q(T) = Q_0 e^{-k (T - T_0)}$ — formalised here

Symbols:
- $Q$: binding capacity, in mg per g of dry film
- $T$, $T_0$: the temperature and the reference temperature, in degC

Parameters:
- $k$: fitted

## Codes
- id:: T002
- explains:: [[K001]] — capacity falls on heating
- rivals:: [[T001]]
- concepts:: [[binding-capacity]], [[temperature]]
- graded:: 2026-12-01 active — the rival account
- commits:: C1 — heating lowers capacity in any solvent
- predicts:: C1 → [[binding-capacity]] falls — when [[solvent]] = [[acetonitrile]]; deduced
CARD
}
npred() { python3 tools/mesh.py routes --readiness 2>/dev/null | grep "predictions with an observation" | grep -o "[0-9][0-9]* of [0-9][0-9]*" | head -1; }

# 1. New data arrives that bears on an old theory. The theory predicts a capacity at 60 degC in acetonitrile; nothing
# has been measured there, so the prediction is untested; when the measurement arrives it becomes testable.
f2vault sc1 schema2
f2edit "theories/T001-*.md" "- predicts:: C2 → " "- predicts:: C2 → [[binding-capacity]] = 3.9 ± 0.3 mg g-1 — when [[temperature]] = 60 degC, [[solvent]] = [[acetonitrile]]; deduced
- predicts:: C2 → "
[ "$(npred)" = "3 of 4" ] || { npred; fail "scenario 1: a prediction at 60 degC in acetonitrile was counted as tested by measurements at other temperatures"; }
newobs P002 009 capacity-1-1-at-60c-acetonitrile "Capacity is 1.1 at 60 °C in acetonitrile" "1.1 ± 0.2 (± unspecified, n = 4)" "60 degC" acetonitrile
[ "$(npred)" = "4 of 4" ] && scn 1 "PART. Known answer given: a prediction is untested until a measurement under its own conditions arrives, then testable. Waiting: saying that 1.1 contradicts the predicted 3.9" || { npred; fail "scenario 1: the new measurement under the prediction's conditions was not matched to it"; }

# 2. A new theory contradicts data the brain already holds. The rival says heat damages the film in any solvent; the
# brain holds a null result in acetonitrile. Recorded as a conflict, the matrix must show it and stop calling the pair unseparated.
f2vault sc2 schema2; rivalT
python3 tools/mesh.py discover theories > d1.txt 2>&1 || true
grep -q "theories:unseparated:T001~T002" d1.txt || { cat d1.txt; fail "scenario 2: two theories with no finding between them were not reported as unseparated"; }
f2edit "theories/T002-*.md" "- rivals:: [[T001]]" "- rivals:: [[T001]]
- conflicts_with:: [[P002-004]] — no change on heating in acetonitrile"
f2edit "theories/T001-*.md" "- explains:: [[K001]] — water uptake rises with temperature" "- explains:: [[K001]] — water uptake rises with temperature, [[P002-004]] — no solvent uptake in acetonitrile, so no loss"
python3 tools/mesh.py theories > m.txt 2>&1; python3 tools/mesh.py discover theories > d2.txt 2>&1 || true
grep -q "^P002-004 *E *C " m.txt && ! grep -q "theories:unseparated:T001~T002" d2.txt && scn 2 "PART. Known answer given: once the conflict is recorded, the null result separates the two theories. Waiting: finding the conflict from the rival's own prediction" || { cat m.txt; fail "scenario 2: a recorded conflict did not separate the theories"; }

# 3. Two measurements that look contradictory and differ in conditions. 1.3 in water and 3.7 in acetonitrile, both at
# 45 degC, are not a contradiction; the same two numbers in one solvent are.
f2vault sc3 schema2
python3 tools/mesh.py contradictions values > c1.txt 2>&1
grep -q "under the same recorded conditions: 0$" c1.txt || { cat c1.txt; fail "scenario 3: measurements in different solvents were raised as a contradiction"; }
f2edit "sources/P002-*/P002-003-*.md" "- when:: [[solvent]] = [[acetonitrile]]" "- when:: [[solvent]] = [[water]]"
python3 tools/mesh.py contradictions values > c2.txt 2>&1
grep -q "values:P001-004~P002-003" c2.txt && scn 3 "PASS. Different conditions: no contradiction. The same conditions: raised" || { cat c2.txt; fail "scenario 3: the same quantity under the same conditions, differing beyond error, was not raised"; }

# 4. Two competing models of the same data. One was tested on held-out films, the other only on the films it was fitted
# to: only the first has been tested at all.
f2vault sc4 schema2
python3 - <<'PY'
import glob
f = glob.glob("sources/P001-*/P001-012-*.md")[0]; t = open(f, encoding="utf-8").read()
g = f.replace("P001-012-capacity-falls-linearly-with-temperature", "P001-013-capacity-falls-exponentially-with-temperature")
t = t.replace("P001-012", "P001-013").replace("falls linearly", "falls exponentially").replace("Q(T) = Q_0 - k (T - T_0)", "Q(T) = Q_0 exp(-k (T - T_0))").replace("- tested_on:: [[D002]] — held out; six films from a second batch", "- tested_on:: [[D001]] — the fitting data")
open(g, "w", encoding="utf-8").write(t)
PY
(python3 tools/mesh.py check || true) > k.txt 2>&1
grep -q "P001-013: tested on the data it was fitted on" k.txt && ! grep -q "P001-012: tested on the data it was fitted on" k.txt && scn 4 "PART. Known answer given: of two models fitted to the same data, the one never tested on other data is named. Waiting: comparing their fit on the shared held-out data" || { grep "P001-01[23]" k.txt; fail "scenario 4: the model tested only on its fitting data was not told from the one tested on held-out data"; }

# 5. A model that could drop an assumption. Nothing released does this.
echo "scenario 5: WAITING. Removing an assumption and showing what the model loses needs the later build" >> "$T/scenarios.txt"
# 6. A chain of mappings across spaces that fails at one link. Nothing released composes mappings.
echo "scenario 6: WAITING. Composing mappings across spaces and naming the failing link needs the later build" >> "$T/scenarios.txt"

# 7. Overlooked literature. A gap may not be called a research gap before the literature was searched.
f2vault sc7 schema2
python3 - <<'PY'
import glob, re
f = glob.glob("gaps/G002-*.md")[0]; t = open(f, encoding="utf-8").read()
t = re.sub(r"^status: .*$", "status: confirmed", t, count=1, flags=re.M); t = re.sub(r"^- searched::.*\n", "", t, flags=re.M)
open(f, "w", encoding="utf-8").write(t)
PY
(python3 tools/mesh.py check || true) > k.txt 2>&1
grep -q "G002: status confirmed needs '- searched:: <date>'" k.txt && scn 7 "PART. Known answer given: a gap called confirmed with no literature search on record is flagged. Waiting: ranking what to read by what each work would test" || { grep G002 k.txt; fail "scenario 7: a gap was accepted as a research gap with no search on record"; }

# 8. Circular validation. A model tested on its fitting data, and a replication that rests on the same data set, are
# not independent support.
f2vault sc8 schema2
f2edit "sources/P001-*/P001-012-*.md" "- tested_on:: [[D002]] — held out; six films from a second batch" "- tested_on:: [[D001]] — the fitting data"
(python3 tools/mesh.py check || true) > k.txt 2>&1
grep -q "P001-012: tested on the data it was fitted on (D001): not an independent test" k.txt && scn 8 "PASS. A model tested on the data it was fitted on is named as untested" || { grep "P001-012" k.txt; fail "scenario 8: circular validation was not flagged"; }

# 9. A computational experiment runs to a result: the plan is sealed before the run, and the run becomes a source.
f2vault sc9 schema2
python3 tools/mesh.py experiment new H001 > out.txt 2>&1; EID=$(grep -o "E0[0-9][0-9]" out.txt | head -1); E=$(ls experiments/$EID-*.md)
python3 tools/mesh.py experiment register $EID > r0.txt 2>&1 && fail "scenario 9: an experiment with no plan was sealed"
python3 - "$E" <<'PY'
import re, sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
def setsec(name, body):
    global t
    t = re.sub(r"(^## " + re.escape(name) + r"\s*\n)(.*?)(?=^## )", lambda m: m.group(1) + "\n" + body + "\n\n", t, count=1, flags=re.S | re.M)
setsec("Analysis plan", "**Primary statistic.** Capacity after cooling.\n**Secondary.** Nothing.\n**Threshold.** At least 3.5.")
setsec("Registered predictions", "- Under [[H001]]: at least 3.5 after cooling.\n- Under the rival: below 2.")
setsec("Decision rule", "Supports at 3.5 or more, refutes below 2, otherwise inconclusive.")
open(p, "w", encoding="utf-8").write(t)
PY
sed -i "s/^## Codes$/## Codes\n- values_checked:: $(date +%F) — each data set: one value is a binding capacity, larger is more bound, as its README says; range 1 to 5/" experiments/$EID-*.md  # 2.2.0: register asks that the values were read
python3 tools/mesh.py experiment register $EID > r1.txt 2>&1 || { cat r1.txt; fail "scenario 9: register"; }
mkdir -p "$T/sc9run"; printf 'print("capacity after cooling: 3.8 mg/g")\n' > "$T/sc9run/run.py"; (cd "$T/sc9run" && python3 run.py > output.txt && printf -- '- outcome:: supported\n\n3.8 after cooling.\n\n## Amendments\n\nNone.\n' > result.md && printf 'From the cards of P001.\n' > DATA.md && printf 'python 3\n' > environment.txt)
python3 tools/mesh.py experiment run $EID --from "$T/sc9run" > out.txt 2>&1 || { cat out.txt; fail "scenario 9: run"; }
P=$(grep -o "^P0[0-9][0-9]" out.txt | head -1)
[ -n "$P" ] && grep -q "capacity after cooling: 3.8 mg/g \^b" sources/$P-*/${P}_text.md && grep -q "^$EID [0-9a-f]\{64\} " ledger/registrations.txt && scn 9 "PASS. The plan is sealed before the run, an unplanned experiment is refused, and the run becomes a source whose output is anchored line by line" || { cat out.txt; fail "scenario 9: the run was not sealed as a source"; }

# 10. A theory is revised. The old theory's card and its grading history stay; a status changed with no reason is flagged.
f2vault sc10 schema2; rivalT
sed -i.bak 's/^status: active/status: abandoned/' theories/T001-*.md; rm -f theories/*.bak
(python3 tools/mesh.py check || true) > k.txt 2>&1
grep -q "T001: status is abandoned but its last 'graded::' line says active" k.txt || { grep T001 k.txt; fail "scenario 10: a theory's status was changed with no grading line and nothing said so"; }
f2edit "theories/T001-*.md" "- graded:: 2026-12-01 active — written from the claims of P001 and P002" "- graded:: 2026-12-01 active — written from the claims of P001 and P002
- graded:: 2026-12-02 abandoned — the film lost capacity at 60 degC in acetonitrile, where it takes up no solvent"
(python3 tools/mesh.py check || true) > k.txt 2>&1; python3 tools/mesh.py theories > m.txt 2>&1
! grep -q "T001: status is abandoned" k.txt && grep -q "^T001 \[abandoned\]" m.txt && grep -q "graded:: 2026-12-01 active" theories/T001-*.md && scn 10 "PART. Known answer given: an abandoned theory keeps its card, its verdicts and its grading history, and a status changed with no reason is flagged. Waiting: naming the theory that replaced it and carrying its verdicts over" || { cat m.txt; fail "scenario 10: the abandoned theory's record was not kept"; }
n_pass=$(grep -c "PASS\|PART" "$T/scenarios.txt"); n_wait=$(grep -c "WAITING" "$T/scenarios.txt")
[ "$n_pass" = 8 ] && [ "$n_wait" = 2 ] && pass "the ten science scenarios: 8 give their known answer as far as the release goes, 2 wait on the later build, none gives a wrong answer" || { cat "$T/scenarios.txt"; fail "the ten science scenarios"; }
cd "$ROOT"

# 2.1.0: how conflicts are found, graded, confirmed and counted. One definition and a three-way grade; a proposal counts
# only once a second reader confirms it; scope differences are their own list, grouped by the condition, and feed
# hypotheses about what moderates a result; coverage is counted by repeated passes; the values comparison finds nothing.
rm -rf "$T/cf"; cp -r "$ROOT/demo-vault" "$T/cf"; cd "$T/cf"; cp "$MESH" tools/mesh.py; D=$(date +%F)
S3=$(ls -d sources/P003*)
sed -i 's/^- when:: \[\[temperature\]\] = 25 degC$/- when:: [[temperature]] = 45 degC/' $S3/P003-001-*.md
python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py contradictions propose P001-004 P003-001 --grade conflict "Capacity at 45 degC in water is 1.3 in one study and 4.0 in another" --by "reader A" > c1.txt; V=$(ls contradictions/V001-*.md)
grep -q "^- grade:: conflict$" $V && grep -q "^- proposed:: $D conflict — reader A$" $V && grep -q "^proposed V001 (conflict)" c1.txt && pass "propose makes a contradiction card with its grade and the proposal: date, grade and reader" || { cat c1.txt $V; fail "propose"; }
python3 tools/mesh.py contradictions propose P001-004 P002-003 --grade scope "Capacity at 45 degC is 1.3 in water and 3.7 in acetonitrile" > c2.txt 2>&1 && fail "a scope difference with no condition was taken" || { grep -q "a scope difference names the condition that differs" c2.txt && [ ! -f contradictions/V002-*.md ] 2>/dev/null && pass "a scope difference with no condition named is refused" || { cat c2.txt; fail "scope without condition"; }; }
python3 tools/mesh.py contradictions review > r1.txt
grep -q "^V001, for a second reader$" r1.txt && grep -q "^  P001-004 — Smith & Jones (2021): Binding capacity for analyte X falls to 1.3 at 45 °C in water$" r1.txt && grep -q "^      value: binding-capacity = 1.3" r1.txt && grep -q "^      when: temperature = 45 degC$" r1.txt && grep -q "^      when: solvent = water$" r1.txt \
  && ! grep -qi "reader A" r1.txt && ! grep -q "in one study and 4.0 in another" r1.txt && ! grep -q "grade:: \|proposed" r1.txt && pass "review shows the sides' statements, values and conditions, and nothing of the proposer's grade, reason or title" || { cat r1.txt; fail "review blind"; }
python3 tools/mesh.py routes --route resolve-contradiction > o1.txt; python3 tools/mesh.py contradictions > l1.txt
! grep -q "resolve-contradiction: V001" o1.txt && grep -q "^Awaiting a second reader (1)$" l1.txt && grep -q "^  V001 \[awaiting\]" l1.txt && pass "a proposal awaiting its second reader is no need in routes and is listed apart" || { cat o1.txt l1.txt; fail "unconfirmed in routes"; }
python3 tools/mesh.py contradictions confirm V001 conflict "same film, same assay" --by "Reader  A" > c3.txt 2>&1 && fail "a reader confirmed their own proposal" || { grep -q "a reader may not confirm their own proposal" c3.txt && ! grep -q "^- confirmed::" $V && pass "a reader may not confirm their own proposal" || { cat c3.txt; fail "own confirm"; }; }
python3 tools/mesh.py contradictions confirm V001 conflict "both films at 45 degC in water, far beyond their errors" --by "reader B" > c4.txt; python3 tools/mesh.py build > /dev/null; python3 tools/mesh.py routes --route resolve-contradiction > o2.txt
grep -q "^V001 confirmed as a conflict (two readings agree)" c4.txt && grep -q "^- confirmed:: $D conflict — reader B — both films at 45 degC" $V && grep -q "resolve-contradiction: V001 \[contradiction, open\]" o2.txt && grep -A3 "^## Confirmed conflicts (1)" ledger/contradictions.md | grep -q "V001" && pass "a proposal counts only once a second reader confirms it" || { cat c4.txt o2.txt ledger/contradictions.md; fail "confirm"; }
python3 tools/mesh.py contradictions propose P001-003 P002-002 --grade conflict "Capacity at 25 degC is 4.2 in one film and 3.9 in the other" --by "reader A" > /dev/null
python3 tools/mesh.py contradictions confirm V002 scope "the solvents differ" --condition "solvent — water against acetonitrile" --by "reader B" > c5.txt; python3 tools/mesh.py contradictions > l2.txt
grep -q "^V002 is disputed: the readings differ\. It is listed for another reading" c5.txt && ! grep -q "conflict, scope" c5.txt && grep -q "^Disputed, awaiting another reader (1)$" l2.txt && pass "a second reading of another grade marks the card disputed and lists it for a third reader" || { cat c5.txt l2.txt; fail "disputed"; }
python3 tools/mesh.py contradictions confirm V002 scope "water against acetonitrile, both hold" --condition "Solvent — water against acetonitrile" --by "reader C" > c6.txt
grep -q "^V002 confirmed as a scope difference (settled by majority, 2 of 3 readings)" c6.txt && grep -q "^- grade:: scope$" contradictions/V002-*.md && grep -q "^- condition:: \[\[solvent\]\] — water against acetonitrile$" contradictions/V002-*.md && pass "a third reading settles a disputed card by majority" || { cat c6.txt contradictions/V002-*.md; fail "third reading"; }
python3 tools/mesh.py contradictions propose P002-002 P003-004 --grade conflict "Capacity in acetonitrile is 3.9 in both" --by "reader A" > /dev/null
python3 tools/mesh.py contradictions confirm V003 none "the same value within error" --by "reader B" > c7.txt
grep -q "^V003 is disputed: the readings differ" c7.txt && ! grep -q "^- retired::" contradictions/V003-*.md && ! grep -q "pair:P002-002~P003-004" ledger/contradictions.md && pass "conflict against none is a dispute for another reader, not a retirement" || { cat c7.txt; fail "one none"; }
python3 tools/mesh.py contradictions confirm V003 none "both report 3.9 within error" --by "reader C" > c7.txt
python3 tools/mesh.py contradictions propose P003-004 P002-002 --grade conflict "Capacity in acetonitrile again" --by "reader D" > c8.txt 2>&1 && fail "a pair two readers graded none was proposed again" || { grep -q "^- retired:: $D two readers found no disagreement — both report 3.9 within error$" contradictions/V003-*.md && grep -q "^- pair:P002-002~P003-004 — $D: two readers found no disagreement (V003) — both report 3.9 within error$" ledger/contradictions.md \
  && grep -q "were judged not a contradiction ($D: two readers found no disagreement (V003)" c8.txt && [ "$(ls contradictions | wc -l)" = 3 ] && pass "two readers' none retires the card, puts its pair under Not contradictions, and the pair is not proposed again" || { cat c7.txt c8.txt; fail "none"; }; }
printf -- '---\ntype: contradiction\nstatus: open\nupdated: 2026-11-20\n---\n# Thickening and the null result in acetonitrile\n\n**The clash.** A test clash logged before 2.1.0.\n\n**Why both cannot hold.** A test.\n\n**Ways out.** A test.\n\n## Codes\n- id:: V004\n- sides:: [[P001-005-film-thickens-18-percent]] — thickens\n- sides:: [[P002-004-no-change-on-heating-in-acetonitrile]] — no change\n- concepts:: [[binding-capacity]]\n- kind:: other\n- logged_by:: import P002\n- graded:: 2026-11-20 open — logged from import P002\n' > contradictions/V004-thickening-and-the-null-result.md
python3 tools/mesh.py build > b1.txt; python3 tools/mesh.py contradictions > l3.txt; python3 tools/mesh.py health > h1.txt
grep -q "check: 0 errors" b1.txt && grep -A2 "^Awaiting a second reader (1)$" l3.txt | grep -q "^  V004 \[awaiting\]" && grep -q "^  V004 · sides P001-005, P002-004 · proposed 2026-11-20$" h1.txt && ! grep -q "Thickening and the null result" h1.txt l3.txt && pass "a card logged before 2.1.0, with only logged_by, counts as a proposal awaiting a second reader" || { cat b1.txt l3.txt; grep -A3 "awaiting" h1.txt; fail "old card"; }
python3 tools/mesh.py contradictions propose P001-003 P001-004 --grade conflict "The paper's text and table give different capacities" --by "reader A" > c9.txt; python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py contradictions review > r9.txt
grep -q "Every side is in P001: it is listed apart as a source against itself" c9.txt && grep -q "It counts once a second reader" c9.txt && grep -A4 "^## A source against itself (1)" ledger/contradictions.md | grep -q "V005.*awaiting" && ! grep -A4 "^## Confirmed conflicts" ledger/contradictions.md | grep -q "V005" \
  && grep -A2 "^Sources against themselves: every side is in one source" r9.txt | grep -q "^V005, for a second reader$" && [ "$(grep -n "^V005, for" r9.txt | cut -d: -f1)" -gt "$(grep -n "^V004, for" r9.txt | cut -d: -f1)" ] && pass "a contradiction whose sides are all one source's gets a second reading, in its own group of review, and is listed apart as a source against itself" || { cat c9.txt r9.txt ledger/contradictions.md; fail "one source"; }
python3 tools/mesh.py contradictions confirm V005 conflict "the table and the text give different numbers for one measurement" --by "reader B" > c9b.txt; python3 tools/mesh.py build > /dev/null
grep -q "^V005: recorded\. 1 more await your reading (V004)" c9b.txt &&  # 2.2.0: the outcome is shown once the reader has nothing left
 grep -A4 "^## A source against itself (1)" ledger/contradictions.md | grep -q "V005.*confirmed" && ! grep -A6 "^## Confirmed conflicts" ledger/contradictions.md | grep -q "V005" && pass "once confirmed it stays apart, as a source against itself" || { cat c9b.txt; fail "one source confirmed"; }
python3 tools/mesh.py contradictions propose P002-003 P001-004 --grade scope --condition "[[solvent]] — water against acetonitrile" "Capacity at 45 degC holds in acetonitrile and falls in water" --by "reader A" > /dev/null
python3 tools/mesh.py contradictions confirm V006 scope "the solvents differ" --condition "solvent — water against acetonitrile" --by "reader B" > /dev/null
python3 tools/mesh.py contradictions propose P003-002 P002-003 --grade scope --condition "heating time — ten minutes against an hour" "Own films lose capacity where the other study's do not" --by "reader A" > /dev/null
python3 tools/mesh.py contradictions confirm V007 scope "heated for different times" --condition "heating time — ten minutes against an hour" --by "reader B" > /dev/null
python3 tools/mesh.py build > b2.txt; python3 tools/mesh.py contradictions scope > s1.txt
grep -q "^solvent (2; sources P001 P002)$" s1.txt && grep -A1 "^Conditions the vault has no concept for (1)" s1.txt | grep -q "^  V007: heating time — ten minutes against an hour$" && grep -q "^  V006: water against acetonitrile$" s1.txt && grep -q "^      holds on one side: P002-003 " s1.txt && grep -q "^\*\*\[\[solvent\]\] (2)\*\*$" ledger/contradictions.md \
  && grep -q "scope differences whose condition is in plain words, as allowed where the vault has no concept for it" b2.txt && pass "contradictions scope groups the scope differences by the condition, and a condition in plain words is noted as a concept worth proposing" || { cat s1.txt b2.txt; fail "scope groups"; }
python3 tools/mesh.py routes --route mechanism > o3.txt; python3 tools/mesh.py discover moderators > d1.txt
grep -q "mechanism: what does solvent change, and why? 2 confirmed scope differences from 2 sources name it (V002 V006)" o3.txt && ! grep -q "what does heating time change" o3.txt && grep -q "2 confirmed scope differences from 2 sources (P001 P002) name solvent: what does it change, and why?" d1.txt && pass "two scope differences on one condition from two sources raise a moderator need in routes and lead the moderators miner" || { cat o3.txt; head -20 d1.txt; fail "moderator need"; }
rm -rf "$T/cp"; cp -r "$ROOT/demo-vault" "$T/cp"; cd "$T/cp"; cp "$MESH" tools/mesh.py
S3=$(ls -d sources/P003*); sed -i 's/^- when:: \[\[temperature\]\] = 25 degC$/- when:: [[temperature]] = 45 degC/' $S3/P003-001-*.md
python3 tools/mesh.py build > b3.txt; python3 tools/mesh.py routes > o4.txt; python3 tools/mesh.py contradictions > l4.txt; python3 tools/mesh.py contradictions values > v4.txt
! grep -q "values:" b3.txt o4.txt l4.txt && { [ ! -f ledger/contradictions.md ] || ! grep -q "values:" ledger/contradictions.md; } && grep -q "^  values:P001-004~P003-001$" v4.txt && head -1 v4.txt | grep -q "it is a check on how numbers are filed, not a way to find conflicts\.$" && pass "values pairs are no longer under the register, in routes or among the contradictions, and contradictions values still lists them" || { cat l4.txt v4.txt; fail "values"; }
python3 tools/mesh.py contradictions pass start --by "reader A" --how "claims and citations" P001 > p1.txt
grep -q "^C001: pass opened over P001 by reader A (claims and citations)" p1.txt && grep -q "^- C001 | opened $(date +%F) | by: reader A | how: claims and citations | sources: P001 | open$" ledger/conflict-passes.md || { cat p1.txt ledger/conflict-passes.md; fail "pass start"; }
python3 tools/mesh.py contradictions propose P001-003 P002-002 --grade conflict "Clash one" --by "reader A" --pass C001 > /dev/null
python3 tools/mesh.py contradictions propose P001-003 P003-001 --grade conflict "Clash two" --by "reader A" --pass C001 > /dev/null
python3 tools/mesh.py contradictions propose P001-004 P002-003 --grade conflict "Clash three" --by "reader A" --pass C001 > /dev/null
python3 tools/mesh.py contradictions pass close C001 --read 30 > p2.txt
python3 tools/mesh.py contradictions propose P001-004 P003-001 --grade conflict "Clash after closing" --by "reader A" --pass C001 > p3.txt 2>&1 && fail "a proposal was taken in a closed pass" || true
grep -q "^C001 closed: 3 proposals: 0 confirmed, 0 retired, 3 awaiting or disputed; of those not retired, 3 new, 0 found before\. Pairs read recorded: 30 for the pass\. Build (or sync) now that the pass is closed" p2.txt && grep -q "| closed $(date +%F) | pairs read: 30$" ledger/conflict-passes.md && grep -q "pass C001 is closed" p3.txt || { cat p2.txt p3.txt; fail "pass close"; }
python3 tools/mesh.py contradictions pass start --by "reader B" --how "full text" P001 > /dev/null
python3 tools/mesh.py contradictions propose P002-003 P001-004 --grade conflict "Clash three, read again" --by "reader B" --pass C002 > p4.txt
python3 tools/mesh.py contradictions propose P001-005 P002-004 --grade conflict "Clash four" --by "reader B" --pass C002 > /dev/null
python3 tools/mesh.py contradictions pass close C002 > /dev/null
grep -q "^found again: P002-003 and P001-004 are already on V003; pass C002 is recorded on it as finding it again (no second card)" p4.txt && grep -q "^- found_again:: C002 $(date +%F) conflict$" contradictions/V003-*.md && [ "$(ls contradictions | wc -l)" = 4 ] && pass "a pass is opened and closed, and a second pass re-proposing a pair adds found_again and no second card" || { cat p4.txt; ls contradictions; fail "found again"; }
for v in V001 V002 V003 V004; do python3 tools/mesh.py contradictions confirm $v conflict "they cannot both hold" --by "reader C" > /dev/null; done
python3 tools/mesh.py contradictions coverage > cv1.txt; python3 tools/mesh.py build > /dev/null; python3 tools/mesh.py health > h2.txt
grep -q "^P001: read in 2 passes: C001 by reader A (claims and citations); C002 by reader B (full text)$" cv1.txt && grep -q "^  confirmed conflicts found: 4 (V001 V002 V003 V004); scope differences: 0$" cv1.txt && grep -q "^  the latest pass, C002: 2 proposals: 2 confirmed, 0 retired, 0 awaiting or disputed; of those not retired, 1 new, 1 found before$" cv1.txt \
  && grep -q "^  estimate: too few conflicts were found twice to estimate what is still unfound (1 found in more than one pass; three are needed)$" cv1.txt && ! grep -q "still unfound$\|0.0 still unfound" cv1.txt && grep -A2 "^Not read in a pass, but a side of proposals found while reading other sources (2):" cv1.txt | grep -q "^  P002: V001 V003 V004 (confirmed conflicts: V001 V003 V004)$" \
  && grep -q "^The whole vault, over 2 closed passes: too few conflicts were found twice" cv1.txt && grep -q "^  C001 C002 *1 *3 *2 *1$" cv1.txt \
  && grep -q "^  claims and citations: 1 pass; pairs read 30; proposals made 3; confirmed as conflict 3, as scope 0; 10.0 confirmed finds per 100 pairs read$" cv1.txt && grep -q "^  full text: 1 pass; pairs read 0; proposals made 2; confirmed as conflict 2, as scope 0; pairs read not counted" cv1.txt \
  && grep -q "Sources read in no pass: 2; in one: 0; in two or more: 1. The latest pass with proposals not retired, C002: 1 of 2 were new (50%)." h2.txt && grep -q "too few conflicts were found twice" ledger/conflict-passes.md \
  && pass "coverage gives no estimate where fewer than three conflicts were found twice, and shows the pairs of passes and each way of reading" || { cat cv1.txt; grep -A1 "Coverage" h2.txt; cat ledger/conflict-passes.md; fail "coverage"; }
python3 tools/mesh.py contradictions pass start --by "reader D" --how "claims" P001 > /dev/null; python3 tools/mesh.py contradictions pass close C003 > /dev/null; python3 tools/mesh.py contradictions coverage P001 > cv2.txt
grep -q "the latest pass, C003: 0 proposals: 0 confirmed, 0 retired, 0 awaiting or disputed; of those not retired, 0 new, 0 found before · no new conflict in the last pass" cv2.txt && grep -q "^  estimate: too few conflicts were found twice" cv2.txt && pass "a source whose last pass found nothing new is reported as such" || { cat cv2.txt; fail "nothing new"; }
cd "$ROOT"; python3 "$MESH" structures --verify > "$T/st210.txt" 2>&1 && python3 "$MESH" schema --markers > "$T/mk210.txt" 2>&1 && python3 -c "import json,sys; d = json.load(open(sys.argv[1])); assert {'grade', 'condition', 'confirmed', 'found_again'} <= set(d) and 'contradiction' in d['proposed']['on']" "$T/mk210.txt" && pass "structures --verify and schema --markers pass with the new lines and file" || { cat "$T/st210.txt"; fail "structures and markers"; }
rm -rf "$T/old210"; mkdir -p "$T/old210"; git -C "$ROOT" archive 06e920d demo-vault | tar -x -C "$T/old210" || fail "the demo vault of release 2.0.2 (06e920d) is not in this clone's history: fetch the full history"
cd "$T/old210/demo-vault"; python3 tools/mesh.py build > ob0.txt 2>&1; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > ob1.txt 2>&1
grep -q "check: 0 errors" ob0.txt && grep -q "check: 0 errors" ob1.txt && [ "$(grep '^ERROR\|^warn' ob1.txt | grep -vc ': states no mathematics: ')" = "$(grep -c '^ERROR\|^warn' ob0.txt)" ] && [ "$(grep -c '^warn  H001: states no mathematics: ' ob1.txt)" = 1 ] && pass "an old vault (the demo vault of 2.0.2) builds with the new tooling with no new error or warning" || { cat ob0.txt ob1.txt; fail "old vault"; }
cd "$ROOT"

# 2.1.0, after a first trial: the second reader sees each side whole; conditions resolve to concepts; the estimate of
# what is unfound is honest; health says plainly what waits for a reader; the register opens with the definition
rm -rf "$T/cg"; cp -r "$ROOT/demo-vault" "$T/cg"; cd "$T/cg"; cp "$MESH" tools/mesh.py
S1=$(ls -d sources/P001*); E=$(ls $S1/P001-004-*.md)
python3 - "$E" <<'PY'
import sys; p = sys.argv[1]; t = open(p, encoding="utf-8").read()
t = t.replace("\n## Codes", "\n\n" + " ".join(["The films were rinsed, dried and weighed before every rebinding run, and the same protocol was followed throughout."] * 14) + " END-OF-LONG-TEXT\n\n## Codes", 1)
open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py contradictions propose P001-004 P002-003 --grade scope --condition "Solvent — water against acetonitrile" "Capacity at 45 degC falls in water and holds in acetonitrile" --by "reader A" > g1.txt
python3 tools/mesh.py contradictions review > g2.txt
grep -q "^  P001-004 — Smith & Jones (2021): " g2.txt && grep -q "^      statement: At 45 °C in water, the binding capacity" g2.txt && grep -q "(cut at 1,500 characters: \`mesh.py show P001-004\` gives the whole card)$" g2.txt && ! grep -q "END-OF-LONG-TEXT" g2.txt \
  && grep -q "^      statement: At 45 °C in acetonitrile, the binding capacity of the imprinted polymer film for analyte X was 3.7 ± 0.3 (four films). Basis: quartz crystal microbalance." g2.txt \
  && grep -q "^  conditions on which the sides differ: solvent (water / acetonitrile)$" g2.txt && grep -q "^  (a prompt for a possible scope difference, read from the cards' conditions; not a verdict)$" g2.txt && ! grep -q "Solvent\|reader A" g2.txt \
  && pass "review shows each side whole, cut at 1,500 characters with a pointer to show, and the conditions on which the sides differ as a prompt" || { cat g2.txt; fail "review whole sides"; }
grep -q "the condition 'Solvent' is taken as the concept \[\[solvent\]\]" g1.txt && grep -q "^- condition:: \[\[solvent\]\] — water against acetonitrile$" contradictions/V001-*.md || { cat g1.txt; fail "condition resolved"; }
python3 tools/mesh.py contradictions propose P003-002 P002-003 --grade scope --condition "heat exposure time — minutes against an hour" "Own films lose capacity where the other study's do not" --by "reader A" > g3.txt
grep -q "the condition 'heat exposure time' is kept in your words, as it should be where the vault has no concept for it" g3.txt && grep -q "^- condition:: heat exposure time — minutes against an hour$" contradictions/V002-*.md \
  && pass "a condition is taken as the concept its words name, and one the vault has no concept for is kept as words, with the nearest concepts" || { cat g1.txt g3.txt; fail "conditions to concepts"; }
python3 tools/mesh.py contradictions confirm V001 scope "the films differ in temperature history" --condition "temperature — heated for different times" --by "reader B" > g4.txt
python3 tools/mesh.py contradictions confirm V002 scope "the times differ" --condition "soaking time — minutes against an hour" --by "reader B" > /dev/null
python3 tools/mesh.py build > /dev/null; python3 tools/mesh.py contradictions scope > g5.txt
grep -q "^- condition_proposed:: \[\[solvent\]\] — water against acetonitrile$" contradictions/V001-*.md && grep -q "^- condition:: \[\[temperature\]\] — heated for different times$" contradictions/V001-*.md && grep -q "^V001: recorded\." g4.txt && ! grep -q "solvent" g4.txt \
  && grep -A1 "^solvent (1; " g5.txt | grep -q "V001: .*(the readers named different conditions)" && grep -A1 "^temperature (1; " g5.txt | grep -q "V001: " \
  && grep -A6 "^Conditions the vault has no concept for (2)" g5.txt | grep -q "^  V002: soaking time — minutes against an hour" && grep -A6 "^Conditions the vault has no concept for (2)" g5.txt | grep -q "^  V002: heat exposure time — minutes against an hour" \
  && pass "where two readers name different conditions both are kept and the card is listed under each; conditions with no concept are listed apart in their own words" || { cat g4.txt g5.txt contradictions/V001-*.md; fail "two conditions"; }
python3 tools/mesh.py contradictions propose P001-003 P003-001 --grade conflict "Capacity at 25 degC is 4.2 in one study and 4.0 in another" --by "reader A" > /dev/null
python3 tools/mesh.py contradictions confirm V003 scope "x" --condition "solvent — differs" --by "reader B" > /dev/null
python3 tools/mesh.py build > /dev/null; python3 tools/mesh.py health > g6.txt; python3 tools/mesh.py sync > g7.txt 2>&1 || true
grep -A3 "^## What waits for a reader of contradictions$" g6.txt | grep -q "^  Contradictions awaiting a second reader: 0$" && grep -A3 "^## What waits for a reader of contradictions$" g6.txt | grep -q "^  Disputed between two readers: 1$" && grep -A3 "^## What waits for a reader of contradictions$" g6.txt | grep -q "^  Sources never read for conflicts in a pass: 3$" \
  && pass "health says in one plain section what waits for a reader: awaiting, disputed, sources never read in a pass" || { grep -A4 "What waits" g6.txt; fail "health waiting"; }
python3 tools/mesh.py contradictions propose P001-005 P002-004 --grade conflict "Thickening against no change" --by "reader A" > /dev/null; python3 tools/mesh.py health > g8.txt
grep -q "^  Contradictions awaiting a second reader: 1 (oldest: V004, $(date +%F))$" g8.txt && pass "and names the oldest proposal awaiting a second reader" || { grep -A4 "What waits" g8.txt; fail "oldest"; }
sed -n '/<!--AUTO:START-->/,+4p' ledger/contradictions.md > g9.txt
sed -n 2p g9.txt | grep -q "^- \*\*Conflict:\*\* as stated, the cards cannot both hold" && grep -q "^\*\*Only what a second reader has confirmed is counted\.\*\*" ledger/contradictions.md && pass "the register's generated part opens with the three-way definition and says only what a second reader confirmed is counted" || { cat g9.txt; fail "register head"; }
python3 - <<'PY'
p = "ledger/contradictions.md"; t = open(p, encoding="utf-8").read()
a = t.index("# Contradictions register"); b = t.index("## Not contradictions")
t = t[:a] + "# Contradictions register\n\nEvery contradiction in the brain: two or more cards that cannot both hold as stated. Each one logged is a card in\n`contradictions/` (V###).\n\n" + t[b:]
open(p, "w", encoding="utf-8").write(t)
PY
cp ledger/contradictions.md g10.txt; python3 "$MESH" upgrade . > g11.txt; python3 tools/mesh.py build > /dev/null
grep -q "^note for 2.1.0: the opening paragraph of ledger/contradictions.md predates the three-way grade" g11.txt && grep -q "^Every contradiction in the brain: two or more cards that cannot both hold as stated. Each one logged" ledger/contradictions.md \
  && pass "upgrade notes that an older register's opening paragraph predates the three-way grade, and leaves that hand-kept paragraph alone" || { cat g11.txt; head ledger/contradictions.md; fail "upgrade note"; }
rm -rf "$T/cs"; cp -r "$ROOT/demo-vault" "$T/cs"; cd "$T/cs"; cp "$MESH" tools/mesh.py
prop() { python3 tools/mesh.py contradictions propose $1 $2 --grade conflict "Clash $1 $2" --by "$3" --pass $4 > /dev/null || fail "schnabel case: $1 $2"; }
python3 tools/mesh.py contradictions pass start --by "reader A" --how "claims and citations" P001 > /dev/null
for p in "P001-003 P002-002" "P001-003 P003-001" "P001-004 P002-003" "P001-005 P002-004"; do prop $p "reader A" C001; done
python3 tools/mesh.py contradictions pass close C001 --read 40 > /dev/null
python3 tools/mesh.py contradictions pass start --by "reader B" --how "full text" P001 > /dev/null
for p in "P001-003 P002-002" "P001-003 P003-001" "P001-004 P002-003" "P001-004 P003-002"; do prop $p "reader B" C002; done
python3 tools/mesh.py contradictions pass close C002 --read 60 > /dev/null
python3 tools/mesh.py contradictions pass start --by "reader C" --how "claims and citations" P001 > /dev/null
for p in "P001-003 P002-002" "P001-003 P003-001" "P001-006 P002-004" "P001-008 P002-007"; do prop $p "reader C" C003; done
python3 tools/mesh.py contradictions pass close C003 --read 20 > /dev/null
for v in $(ls contradictions | cut -c1-4); do python3 tools/mesh.py contradictions confirm $v conflict "they cannot both hold" --by "reader D" > /dev/null; done
python3 tools/mesh.py contradictions coverage > s1.txt
grep -q "^The whole vault, over 3 closed passes: about 7.2 confirmed conflicts in all, 7 found, about 0.2 still unfound (3 found in more than one pass)\.$" s1.txt && grep -q "^  estimate: about 7.2 confirmed conflicts in all, 7 found, about 0.2 still unfound" s1.txt && grep -q "Schnabel's form of capture-recapture over the closed passes) assumes every conflict is equally easy to find, so it tends to be too low" s1.txt \
  && grep -q "^  claims and citations: 2 passes; pairs read 60; proposals made 8; confirmed as conflict 8, as scope 0; 13.3 confirmed finds per 100 pairs read$" s1.txt \
  && pass "coverage gives Schnabel's estimate over every closed pass: 4, 4 and 4 found, 3 and 2 found before, about 7.2 in all" || { cat s1.txt; fail "schnabel"; }
cd "$ROOT"

# 2.1.0, after a second trial with two readers new to the method
rm -rf "$T/ch"; cp -r "$ROOT/demo-vault" "$T/ch"; cd "$T/ch"; cp "$MESH" tools/mesh.py; D=$(date +%F)
S2=$(ls -d sources/P002*)
sed -i 's/^\(- concepts:: \[\[swelling\]\].*\)$/\1\n- cites:: [[P001-smith-2021-temperature-binding-water]] — reports what Smith and Jones found in water/' $S2/P002-006-*.md
python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py contradictions cited P002 > h1.txt; python3 tools/mesh.py contradictions cited P001 > h2.txt; python3 tools/mesh.py contradictions P002 > h3.txt
grep -q "^P002 Garcia & Chen (2023): 1 cited work the vault holds as a source, 0 sources in the vault citing it\.$" h1.txt && grep -q "^  P001 Smith & Jones (2021)$" h1.txt && grep -q "^    its claims: P001-claims " h1.txt && grep -q "^    P002-006 \[claim\]: " h1.txt && grep -q "^      beside it: P001-" h1.txt \
  && grep -A2 "^(b) Sources in the vault that cite it" h2.txt | grep -q "^  P002 Garcia & Chen (2023)$" && grep -q "^    P002-006 \[claim\]: " h2.txt && grep -q "^To read beside P002: 1 cited work the vault holds and 0 sources citing it (\`mesh.py contradictions cited P002\`)\.$" h3.txt \
  && pass "contradictions cited lists the works a source cites that the vault holds, with the cards to set beside them, and the sources citing it; contradictions P### points at it" || { cat h1.txt h2.txt h3.txt; fail "cited"; }
mkdir -p sources/P004-lee-2024-registered-only; printf -- '---\ntype: source\nstatus: registered\nupdated: 2026-12-01\n---\n# Lee (2024) A registered study\n\n## Codes\n- id:: P004\n- kind:: paper\n- authors:: Lee, A.\n- year:: 2024\n' > sources/P004-lee-2024-registered-only/P004-lee-2024-registered-only.md
sed -i 's/^\(- concepts:: \[\[swelling\]\].*\)$/\1\n- cites:: [[P004-lee-2024-registered-only]] — a registered work/' $S2/P002-006-*.md
python3 tools/mesh.py contradictions cited P002 > h4.txt 2>&1
grep -q "^  P004 Lee (2024) · NO EVIDENCE CARDS YET: a conflict with it is recorded with \`contradictions propose <card> --against P004 --says" h4.txt && pass "a cited work the vault holds with no evidence cards is flagged" || { cat h4.txt; fail "no cards flagged"; }
rm -rf sources/P004-lee-2024-registered-only; sed -i '/P004-lee-2024-registered-only/d' $S2/P002-006-*.md; python3 tools/mesh.py build > /dev/null
python3 tools/mesh.py contradictions pass start --by "reader A" --how "cited works and citations" P002 P003 > /dev/null  # 2.2.0: P003 has no claims card, so no claims pass over it
python3 tools/mesh.py contradictions propose P002-006 P001-007 --grade conflict "One study does not give the cause the other gives" --by "reader A" --pass C001 > h5.txt
grep -q "^proposed V001 (conflict): contradictions/V001-one-study-not-give-cause-other\.md\." h5.txt && ! grep -q "mesh.py build" h5.txt && grep -q "Build (or sync) once the pass is closed\.$" h5.txt && pass "a proposal's file name keeps its negation, and propose asks for a build only once the pass is closed" || { cat h5.txt; ls contradictions; fail "propose name and build"; }
python3 tools/mesh.py contradictions propose P002-003 P003-002 --grade scope --condition "Binding capacity — the numbers differ" "Capacity at 45 degC is 3.7 against 1.4" --by "reader A" --pass C001 > h6.txt 2>&1 && fail "a condition that is the quantity measured was taken" || { grep -q "\[\[binding-capacity\]\] is the quantity the sides measure, not a condition\. The condition is what differs between the studies" h6.txt && pass "propose refuses a condition that is the quantity the sides measure" || { cat h6.txt; fail "quantity as condition"; }; }
python3 tools/mesh.py contradictions propose P002-003 P003-002 --grade scope --condition "solvent — acetonitrile against water" "Capacity at 45 degC is 3.7 against 1.4" --by "reader A" --pass C001 > /dev/null
python3 tools/mesh.py build > h7.txt
grep -q "V002: write what the condition suggests (the '(to write' line)" h7.txt && grep -q "^\*\*What it suggests\.\*\* (to write: " contradictions/V002-*.md && pass "a scope difference's card asks for what it suggests, as a line to write" || { cat h7.txt; fail "what it suggests"; }
python3 tools/mesh.py contradictions pass close C001 --read P002=12 P003=4 > h8.txt
grep -q "^- C001 | .* | closed $D | pairs read: P002=12 P003=4$" ledger/conflict-passes.md && grep -q "Build (or sync) now that the pass is closed" h8.txt || { cat h8.txt ledger/conflict-passes.md; fail "per-source read"; }
python3 tools/mesh.py contradictions review > h9.txt
grep -q "^  P002-006 reports a finding of Smith & Jones (2021) (P001), the source of P001-007: it is a conflict only where the report misstates that finding; otherwise it is the same finding counted once (none)\. If the report misstates the finding, grade conflict and add --misreport\.$" h9.txt && grep -q "^  P002-006, P001-007 record no conditions, so the sides' conditions cannot be compared$" h9.txt \
  && grep -q "Not conflicts, as such: a card that reports another work's finding" h9.txt && grep -q "^  conditions on which the sides differ: solvent (acetonitrile / water)$" h9.txt && ! grep -q "One study does not give\|reader A" h9.txt \
  && pass "review says where one side reports the other side's work, prints the cases that are not conflicts, and says when the sides record no conditions" || { cat h9.txt; fail "review notes"; }
python3 tools/mesh.py contradictions confirm V002 scope "different solvents" --condition "solvent — acetonitrile against water" --by "reader B" > /dev/null
python3 tools/mesh.py contradictions confirm V001 none "a faithful report of the same finding" --by "reader B" > /dev/null
python3 tools/mesh.py contradictions coverage > h10.txt
grep -q "^  pairs read 12: 8.3 confirmed finds per 100 pairs read$" h10.txt && grep -q "^  pairs read 4: 25.0 confirmed finds per 100 pairs read$" h10.txt && grep -A1 "^Not read in a pass, but a side of proposals found while reading other sources (1):" h10.txt | grep -q "^  P001: V001$" \
  && grep -q "^  the latest pass, C001: 2 proposals: 1 confirmed, 0 retired, 1 awaiting or disputed; of those not retired, 2 new, 0 found before$" h10.txt \
  && pass "coverage gives finds per 100 pairs read by source when pairs were counted by source, names a source that is only a side of others' finds, and words a pass's finds as proposals" || { cat h10.txt; fail "coverage by source"; }
python3 tools/mesh.py contradictions pass start --by "reader A" --how "full text" P002 P003 > /dev/null; python3 tools/mesh.py contradictions pass close C002 --read 30 > /dev/null; python3 tools/mesh.py contradictions coverage P002 > h11.txt
grep -q "pairs read were given as one number for a pass over several sources, so the figure cannot be split by source" h11.txt && pass "with one number over several sources, coverage says the pairs read cannot be split by source" || { cat h11.txt; fail "cannot split"; }
python3 tools/mesh.py contradictions pass close C002 --read P009=3 > h12.txt 2>&1 || true; python3 tools/mesh.py contradictions pass start --by "reader C" --how "full text" P002 > /dev/null; python3 tools/mesh.py contradictions pass close C003 --read lots > h13.txt 2>&1 || true; python3 tools/mesh.py help > h14.txt 2>&1 || true
grep -q "closed on" h12.txt && grep -q "A pair read is two cards, one of the source being read and one of another source" h13.txt && grep -q "A pair read is two cards, one of the source being read and one of another source" h14.txt && pass "the definition of a pair read is in the command's help and its refusals" || { cat h12.txt h13.txt; fail "pair read defined"; }
python3 tools/mesh.py health > h15.txt
grep -q "^  Settled by the readings: 0 confirmed conflicts, 1 scope differences, 0 sources against themselves or misreporting another, 0 retired as no disagreement$" h15.txt && grep -q "^  Disputed between two readers: 1$" h15.txt && grep -A3 "^## Contradictions disputed" h15.txt | grep -q "^  V001 · sides P002-006, P001-007$" \
  && pass "health says what the readings settled, and names a disputed card by id and sides only" || { grep -A6 "What waits" h15.txt; fail "health settled"; }
E=$(ls sources/P003*/P003-003-*.md); sed -i 's/^\(- id:: P003-003\)$/\1\n- origin:: claude/' $E
python3 tools/mesh.py contradictions propose P003-003 P002-004 --grade conflict "Recovery on cooling against no change on heating" --by "reader A" > /dev/null; python3 tools/mesh.py contradictions review > h16.txt
grep -q "(this card is the brain's own reading, not a statement of its source: a clash with it may be an error in the card)" h16.txt && pass "review says where a side is the brain's own reading rather than its source's statement" || { cat h16.txt; fail "own reading"; }
cd "$ROOT"

# 2.1.0, after a third trial: what a pair read is, one rule for values, misreports and works not yet carded apart
rm -rf "$T/ci"; cp -r "$ROOT/demo-vault" "$T/ci"; cd "$T/ci"; cp "$MESH" tools/mesh.py; D=$(date +%F)
S2=$(ls -d sources/P002*)
sed -i 's/^\(- concepts:: \[\[swelling\]\].*\)$/\1\n- cites:: [[P001-smith-2021-temperature-binding-water]] — reports what Smith and Jones found in water/' $S2/P002-006-*.md
mkdir -p sources/P004-lee-2024-registered-only; printf -- '---\ntype: source\nstatus: registered\nupdated: 2026-12-01\n---\n# Lee (2024) A registered study\n\n## Codes\n- id:: P004\n- kind:: paper\n- authors:: Lee, A.\n- year:: 2024\n' > sources/P004-lee-2024-registered-only/P004-lee-2024-registered-only.md
python3 tools/mesh.py build > /dev/null 2>&1 || true
python3 tools/mesh.py contradictions cited P002 > i1.txt; python3 tools/mesh.py contradictions help > i2.txt; python3 tools/mesh.py contradictions review > i3.txt
grep -q "A one-line candidate or a title is a prompt, not a pair read\. Each line below is a prompt: open both cards and read them in full before you count the pair\." i1.txt && grep -q "A one-line candidate or a title is a prompt, not a pair read" i2.txt && grep -q "that the reader read in full (statement, values and conditions) and graded" "$ROOT/skills/brain-mesh/SKILL.md" \
  && pass "a pair read counts only when both cards were read in full; a one-line candidate is a prompt, said in the definition, help and the cited listing" || { cat i1.txt; fail "pair read in full"; }
grep -q "^  contradictions propose <card> --against <P###|R####> --says" i2.txt && grep -q "^  contradictions complete <V###> <card>" i2.txt && grep -q "^  contradictions pass close C### \[--read <n> | --read P###=<n> ...\]" i2.txt && pass "contradictions help lists every command, one to a line" || { cat i2.txt; fail "contradictions help"; }
grep -q "values of one quantity that cannot both be right, where the cards give the same definition and method of measurement under compatible conditions" i3.txt && grep -q "Two values of one quantity that the cards say were obtained by different definitions, methods, criteria or versions of the data are a scope difference" i3.txt \
  && ! grep -rq "incompatible values of one quantity under compatible conditions" "$ROOT/skills" "$ROOT/tools/mesh.py" && grep -q "Values of one quantity\.\*\* First ask how each card says its value was defined and measured" "$ROOT/skills/brain-mesh/SKILL.md" \
  && pass "the definition gives one rule for values of one quantity: different definitions or methods make a scope difference" || { head -12 i3.txt; fail "one rule for values"; }
! grep -rq "concept or words> — \|\[\[<concept>\]\] — <what differs between the studies>\|--how \"claims and citations\"\|--how \"full text\"" "$ROOT/skills" "$ROOT/tools/mesh.py" && grep -q '"claims, cited works, arguments, numbers" for all four' "$ROOT/skills/brain-mesh-add-paper/SKILL.md" && grep -q "If the source has no claims card, skip this step and say so in \`--how\`" "$ROOT/skills/brain-mesh-add-paper/SKILL.md" \
  && pass "the --how labels name the reading steps, a source with no claims card is said, and the condition is written one way everywhere" || fail "labels and condition form"
python3 tools/mesh.py contradictions propose K001 P002-003 --grade conflict "A finding against a result" --by "reader A" > i4.txt 2>&1 && fail "a synthesis card was taken as a side" || { grep -q "K001 is the brain's own synthesis, not a source's statement; propose against the evidence it rests on" i4.txt && pass "propose refuses a finding as a side and points at its evidence" || { cat i4.txt; fail "synthesis side"; }; }
python3 tools/mesh.py contradictions pass start --by "reader A" --how "cited works, arguments, numbers" P002 P003 > /dev/null  # 2.2.0: P003 has no claims card
python3 tools/mesh.py contradictions propose P002-006 P001-007 --grade conflict "The reporting paper gives a cause for the loss in water that the reported paper does not give, as far as the two cards say" --title "A reported cause the reported paper does not give" --why "The report names water uptake as the reported paper's cause; the reported paper names swelling." --ways "A loose reading in the reporting paper." --misreport --by "reader A" --pass C001 > i5.txt
V=$(ls contradictions/V001-*.md)
[ "$V" = "contradictions/V001-reported-cause-reported-paper-not-give.md" ] && grep -q "^# A reported cause the reported paper does not give$" $V && grep -q "^\*\*Why both cannot hold\.\*\* The report names water uptake" $V && grep -q "^\*\*Ways out\.\*\* A loose reading" $V && grep -q "^- misreport:: $D — reader A$" $V && grep -q "^- proposed:: $D conflict — reader A; pass C001; reading P002$" $V && ! grep -q "Write on the card" i5.txt \
  && pass "propose takes a short title, writes why and the ways out, records a proposed misreport and the source being read" || { cat i5.txt $V; fail "propose options"; }
python3 tools/mesh.py contradictions propose P003-002 P001-004 --grade conflict "One study finds 1.4 where another finds 1.3" --by "reader A" --pass C001 --reading P002 > /dev/null
python3 tools/mesh.py contradictions propose P002-006 --against P004 --says "heating alone damages the cavities" --grade conflict "Water uptake against heat damage as the cause of the loss" --by "reader A" --pass C001 > i6.txt
grep -q "^proposed V003 (conflict): .* It waits for P004 to be read: it is not a contradiction yet and goes to no second reader until \`mesh.py contradictions complete V003 <card>\`" i6.txt && grep -q "^- against_work:: \[\[P004-lee-2024-registered-only\]\] — heating alone damages the cavities$" contradictions/V003-*.md || { cat i6.txt; fail "against"; }
python3 tools/mesh.py contradictions pass close C001 --read P002=10 P003=5 > i7.txt
grep -q "Pairs read recorded: P002 10, P003 5 (15 in all)\." i7.txt && pass "pass close repeats the pairs read it recorded, by source" || { cat i7.txt; fail "pass close echo"; }
python3 tools/mesh.py contradictions review > i8.txt; python3 tools/mesh.py contradictions confirm V003 conflict "x" --by "reader B" > i9.txt 2>&1 || true
! grep -q "^V003, for" i8.txt && grep -q "^V001, for a second reader$" i8.txt && grep -q "V003 waits for P004 to be read" i9.txt && pass "a proposal waiting for another work to be read goes to no second reader" || { cat i8.txt i9.txt; fail "waiting not in review"; }
python3 tools/mesh.py contradictions confirm V001 conflict "the report misstates the cause" --misreport --by "reader B" > i10.txt
python3 tools/mesh.py contradictions confirm V002 conflict "same assay, same temperature, far apart" --by "reader B" > i10b.txt
python3 tools/mesh.py build > /dev/null 2>&1 || true; python3 tools/mesh.py health > i11.txt; python3 tools/mesh.py routes --route resolve-contradiction > i12.txt; python3 tools/mesh.py queue > i13.txt; python3 tools/mesh.py contradictions coverage > i14.txt
grep -q "^V001: recorded\. 1 more await your reading (V002)" i10.txt && grep -q "^V002 confirmed as a conflict" i10b.txt && grep -q "^Your other readings now stand as: V001 misreport\.$" i10b.txt && grep -A4 "^## One source misreporting another (1)" ledger/contradictions.md | grep -q "V001" && ! grep -A8 "^## Confirmed conflicts" ledger/contradictions.md | grep -q "V001" \
  && ! grep -q "resolve-contradiction: V001" i12.txt && grep -q "resolve-contradiction: V002" i12.txt && grep -q "^  Settled by the readings: 1 confirmed conflicts, 0 scope differences, 1 sources against themselves or misreporting another" i11.txt \
  && pass "a conflict a confirming reader marks a misreport is listed apart and not counted among the open contradictions about the field" || { cat i10.txt i12.txt; grep -A6 "What waits" i11.txt; fail "misreport"; }
grep -q "^  Waiting for another work to be read: 1$" i11.txt && grep -A2 "^## Contradictions waiting for another work to be read" i11.txt | grep -q "^  V003 · side P002-006 · waits on P004$" && grep -A5 "^## Waiting for the other work to be read (1)" ledger/contradictions.md | grep -q "V003.* against \[\[P004-lee-2024-registered-only|P004\]\]" \
  && grep -A1 "^Held but not yet extracted, with a contradiction waiting on them (1)" i13.txt | grep -q "^- P004 Lee (2024) A registered study: V003$" \
  && pass "a conflict with a work not yet carded is listed in the register, in health and in the queue with the work it waits on" || { cat i13.txt; grep -A3 "waiting" i11.txt; fail "waiting listed"; }
grep -q "^  the latest pass, C001: 3 proposals: 2 confirmed, 0 retired, 1 awaiting or disputed" i14.txt && pass "coverage counts a find under the source being read, where the proposal names it" || { cat i14.txt; fail "reading source"; }
f=$(ls sources/P003*/P003-001-*.md); sed 's/^- id:: P003-001$/- id:: P004-001/' $f > sources/P004-lee-2024-registered-only/P004-001-heating-damages-cavities.md
python3 tools/mesh.py health > i15.txt; python3 tools/mesh.py contradictions review > i16.txt
python3 tools/mesh.py contradictions complete V003 P003-001 > i17.txt 2>&1 && fail "complete took a card of another work" || true
python3 tools/mesh.py contradictions complete V003 P004-001 > i18.txt; python3 tools/mesh.py contradictions review > i19.txt
grep -q "V003 · side P002-006 · waits on P004 · its cards now exist: \`mesh.py contradictions complete V003 <card>\`" i15.txt && grep -q "Waiting proposals whose other work now has evidence cards (1)" i16.txt && grep -q "give a card of P004, the work V003 waits on" i17.txt \
  && grep -q "^V003: P004-001 is now its other side\. It is an ordinary proposal awaiting a second reader" i18.txt && grep -q "^V003, for a second reader$" i19.txt \
  && pass "once the work has cards, health and review prompt for the card, and complete makes it an ordinary proposal for a second reader" || { cat i15.txt i16.txt i17.txt i18.txt; fail "complete"; }
cd "$ROOT"

# 2.2.0, Part A: the tool puts forward questions, not housekeeping. A concept used mostly in when:: lines is a
# condition variable; a need built on one, or one that asks for a definition or pools values in mixed units, is not put forward
cp -r "$ROOT/demo-vault" "$T/qa"; cd "$T/qa"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
python3 tools/mesh.py facts temperature > a1.txt; python3 tools/mesh.py concept temperature > a2.txt; python3 tools/mesh.py facts binding-capacity > a3.txt
grep -q "^temperature is a condition variable: 12 of its 18 uses (67%) are \`when::\` conditions, above condition_share 0.6" a1.txt && grep -q "temperature is a condition variable" a2.txt && ! grep -q "condition variable" a3.txt \
  && pass "a concept used mostly in when:: lines is a condition variable, and facts and concept say so" || { cat a1.txt a2.txt; fail "condition variable named"; }
python3 tools/mesh.py discover --full --top 50 > a4.txt; python3 tools/mesh.py routes --reach all --budget 20000 > a5.txt; python3 tools/mesh.py routes --why unify:driver:temperature > a6.txt; python3 tools/mesh.py routes --why bridges:analyte-x~film-thickness > a7.txt
! grep -q "key bridges:[a-z-]*~temperature\|key bridges:temperature~\|key unify:driver:temperature" a4.txt && ! grep -q "(\`bridges:equilibration-time~temperature\`)\|unify:driver:temperature" a5.txt && grep -q "signals left out: built on a condition variable, or housekeeping" a4.txt \
  && grep -q "^unify:driver:temperature: left out of the routes, the ranked gaps, zoom's heat and discover (a condition variable): built on temperature" a6.txt && grep -q "^bridges:analyte-x~film-thickness: put forward under the route joining-literatures" a7.txt \
  && pass "a need built on a condition variable is left out of the routes and discover, and routes --why says so" || { cat a6.txt a7.txt; grep "left out\|temperature" a4.txt | head; fail "condition variable left out"; }
python3 tools/mesh.py health > a8.txt; python3 tools/mesh.py routes --why constraints:film-thickness > a9.txt
grep -A1 "^## Housekeeping needs: a definition, or values in mixed units" a8.txt | grep -q "\`constraints:film-thickness\` · pools values of film-thickness given in mixed units (%, nm)" && grep -q "Condition variables (2, condition_share 0.6): solvent, temperature" a8.txt \
  && grep -q "(housekeeping): pools values of film-thickness" a9.txt && ! grep -q "constraints:film-thickness" a5.txt \
  && pass "housekeeping is listed apart in health, never among the routes" || { grep -A3 Housekeeping a8.txt; fail "housekeeping apart"; }
python3 - <<'PY'
import json; d = json.load(open("MESH.json")); d["condition_share"] = 0.7; json.dump(d, open("MESH.json", "w"), indent=1)
PY
python3 tools/mesh.py facts temperature > a10.txt; python3 tools/mesh.py facts solvent > a11.txt
! grep -q "condition variable" a10.txt && grep -q "^solvent is a condition variable: 12 of its 13 uses" a11.txt && pass "condition_share in MESH.json is the owner's threshold" || { head -2 a10.txt a11.txt; fail "condition_share"; }
git checkout -q MESH.json 2>/dev/null || python3 - <<'PY'
import json; d = json.load(open("MESH.json")); d.pop("condition_share", None); json.dump(d, open("MESH.json", "w"), indent=1)
PY
python3 tools/mesh.py gaps --ranked 40 > a12.txt
grep -q "^# Open questions, ranked" a12.txt && grep -q "^1\. Whether the film swells at all in acetonitrile between 25 and 45 °C?" a12.txt && grep -q "from: gap card G002 \[confirmed, priority normal\] · key G002" a12.txt \
  && [ "$(grep -c "key G002" a12.txt)" = "1" ] && ! grep -q "key unify\|key constraints:\|key bridges:\|What measurement or analysis" a12.txt \
  && [ "$(grep -c '^[0-9]*\. ' a12.txt)" = "$(grep -c '^[0-9]*\. .*?' a12.txt)" ] \
  && pass "gaps --ranked prints one list, each row a question saying where it came from, a route that restates a gap card merged into its row" || { cat a12.txt; fail "gaps --ranked"; }
printf 'Extra The QCM readings by analogy to vision, QCM and QCM again with QCM. ^b0099\n' >> sources/P001-smith-2021-temperature-binding-water/P001_text.md
printf 'Extra The QCM readings, QCM and QCM again with QCM. ^b0099\n' >> sources/P002-garcia-2023-binding-retained-acetonitrile/P002_text.md
python3 tools/mesh.py beyond terms > a13.txt
! grep -q "QCM" a13.txt && python3 -c "
import sys; sys.argv = ['mesh.py']; sys.path.insert(0, 'tools'); import mesh
m = mesh.Mesh('.'); print(mesh.acronym_of(m, 'QCM'), mesh.acronym_of(m, 'QCMs'), mesh.acronym_of(m, 'XYZ'))" | grep -q "^quartz-crystal-microbalance quartz-crystal-microbalance None$" \
  && pass "beyond terms takes an acronym that is the initials or an alias of a concept as that concept" || { cat a13.txt; fail "acronym as concept"; }
sed -i 's/^Methods Films were prepared/Methods By analogy to vision, films were prepared/' sources/P001-smith-2021-temperature-binding-water/P001_text.md
python3 tools/mesh.py beyond pointers > a14.txt
mkdir -p references; printf -- '---\ntype: reference\nstatus: not-held\nupdated: 2026-12-01\n---\n# Cited (2020) A method\n\n## Codes\n- id:: R0001\n- cited_by:: [[P001]] ref 1 — b0003\n' > references/R0001-cited-2020-method.md
python3 tools/mesh.py beyond pointers > a15.txt
grep -q "P001 ^b0003" a14.txt && ! grep -q "P001 ^b0003" a15.txt && pass "beyond pointers leaves out a paragraph that has cards and reference-list lines" || { cat a14.txt a15.txt; fail "pointers carded"; }
cd "$ROOT"

# 2.2.0, Part B: a gap says where it stands
cp -r "$ROOT/demo-vault" "$T/qb"; cd "$T/qb"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
python3 tools/mesh.py answer G002 outside 10.1000/demo.2025.1 "Reports film thickness in acetonitrile unchanged from 25 to 45 °C." --dry-run > b1.txt
grep -q "^--dry-run: would change gaps/G002-no-thickness-data-in-acetonitrile.md:$" b1.txt && grep -q "^+- answered_outside:: 10.1000/demo.2025.1 — Reports film thickness" b1.txt && ! grep -q "answered_outside" gaps/G002-*.md \
  && pass "answer --dry-run prints the line it would write and writes nothing" || { cat b1.txt; fail "answer dry run"; }
python3 tools/mesh.py answer G002 outside 10.1000/demo.2025.1 "Reports film thickness in acetonitrile unchanged from 25 to 45 °C." > b2.txt
python3 tools/mesh.py gaps --ranked 40 > b3.txt; python3 tools/mesh.py gaps > b4.txt; python3 tools/mesh.py routes --route fill-gap > b5.txt
grep -q "^- answered_outside:: 10.1000/demo.2025.1 — Reports film thickness" gaps/G002-*.md && ! grep -q "key G002" b3.txt && grep -A2 "^## Gaps answered, not listed as open" b4.txt | grep -q "G002 .* answered outside the brain (10.1000/demo.2025.1)" && ! grep -q "fill-gap: G002" b5.txt \
  && python3 tools/mesh.py answer G002 open "Whether the film swells above 45 °C in acetonitrile" > /dev/null && python3 tools/mesh.py gaps --ranked 40 > b6.txt && grep -A2 "key G002" b6.txt | grep -q "standing: partly answered; still open: Whether the film swells above 45 °C" \
  && pass "a gap answered by a card or a paper is not listed as open, and still_open keeps it open" || { cat b2.txt b3.txt; grep -A3 "answered" b4.txt; fail "gap standing"; }
python3 tools/mesh.py answer P001-011 by P003-003 "capacity recovers on cooling" > b7.txt; python3 tools/mesh.py build > b7b.txt 2>&1 || true; python3 tools/mesh.py gaps --all > b8.txt
grep -q "^- answered_by:: \[\[P003-003-capacity-recovers-on-cooling\]\] — capacity recovers on cooling" sources/P001-*/P001-011-*.md && ! grep -q "answered_by" index/check.txt && ! sed -n "/^## Authors' open questions/,/^## /p" b8.txt | grep -q "P001-011" \
  && pass "a question card takes answered_by, and an answered question leaves the authors' open questions" || { cat b7.txt; grep answered index/check.txt; fail "question answered"; }
printf -- '- 2026-12-01 literature: 10.1000/demo.2026.9 answers it: ellipsometry in acetonitrile at 25 and 45 °C\n' > sl.txt
python3 - <<'PY'
import glob, re
p = glob.glob("gaps/G002-*.md")[0]; t = open(p).read(); t = re.sub(r"^- answered_outside::.*\n|^- still_open::.*\n", "", t, flags=re.M)
t = t.replace("## What would close it", open("sl.txt").read() + "\n## What would close it"); open(p, "w").write(t)
PY
python3 tools/mesh.py gaps > b9.txt; python3 tools/mesh.py gaps --ranked 40 > b10.txt
grep "G002" b9.txt | grep -q "AN ANSWER IS WAITING TO BE READ: its Search log names 10.1000/demo.2026.9" && grep -A3 "key G002" b10.txt | grep -q "AN ANSWER IS WAITING TO BE READ" \
  && pass "gaps flags an answer waiting to be read where the gap's own search log names one" || { grep G002 b9.txt; fail "answer waiting"; }
printf 'Extra Future work could be addressed by ellipsometry, by analogy to vision. ^b0099\n' >> sources/P001-smith-2021-temperature-binding-water/P001_text.md
python3 tools/mesh.py gaps --ranked 60 | grep -o "· key [^ ]*" | sed 's/^· key //' > keys.txt
ok=1; for k in $(cat keys.txt); do python3 tools/mesh.py outside "$k" > o.txt 2>&1 || { ok=0; echo "$k"; cat o.txt; }; done
! grep -q "^beyond:\|^bridges:" keys.txt && grep -q "^G00" keys.txt && grep -q "^P001-009$" keys.txt && [ $ok = 1 ] && pass "outside works for every key the ranked list prints" || { cat keys.txt; fail "outside every key"; }
cd "$ROOT"

# 2.2.0, Part C: known, partly known, not known: grep, quote, stated, and the lines ask ends with
cp -r "$ROOT/demo-vault" "$T/qc"; cd "$T/qc"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
mkdir -p references; printf -- '---\ntype: reference\nstatus: not-held\nupdated: 2026-12-01\n---\n# Novak (2024) Swelling of imprinted films in ethanol\n\n## Abstract\nWe measured film thickness of imprinted films in ethanol between 20 and 50 °C. The films swelled by 9% and binding capacity recovered on cooling.\n\n## Codes\n- id:: R0001\n- title:: Swelling of imprinted films in ethanol\n- year:: 2024\n- cited_by:: [[P001]] ref 1\n' > references/R0001-novak-2024-swelling-ethanol.md
python3 tools/mesh.py grep "capacity recovers" > c1.txt; python3 tools/mesh.py grep "/thick\w+/" --in P001 > c2.txt; python3 tools/mesh.py grep "ethanol" --abstracts > c3.txt; python3 tools/mesh.py grep "cooling" --in swelling > c4.txt
grep -q "^P003 " c1.txt && grep -q "^  P003-003 \[observation\]: Own films: binding capacity recovers to 3.8 after cooling back to 25 °C in water$" c1.txt && ! grep -q "bears:" c1.txt \
  && grep -qF 'grep "/thick\w+/": 4 cards in P001' c2.txt && ! grep -q "P002-" c2.txt && grep -q "^R0001 Novak (2024) Swelling of imprinted films in ethanol" c3.txt && grep -q "We measured film thickness of imprinted films in ethanol" c3.txt \
  && pass "grep searches the cards' own statements by source, a /regex/, --in a source or a concept, and the abstracts on file as their own class" || { cat c1.txt c2.txt c3.txt; fail "grep"; }
python3 tools/mesh.py quote P001-004 "At 45 °C it  decreased to [[binding-capacity|1.3]]" > c5.txt; python3 tools/mesh.py quote P003-003 "capacity recovers on cooling" > c6.txt && fail "quote took words not on the card" || true
grep -q "^P001-004: on the card word for word\.$" c5.txt && grep -q "^P003-003: NOT on the card word for word\. Nearest sentence" c6.txt && pass "quote says whether text is on a card word for word, and the nearest sentence when not" || { cat c5.txt c6.txt; fail "quote"; }
python3 tools/mesh.py stated "binding capacity recovers when the film is cooled after heating in water" > c7.txt; python3 tools/mesh.py stated "the dielectric spectrum of the cross-linker" > c8.txt
grep -q "^  P003-003 \[observation, measured\]" c7.txt && grep -q "^  E001 already tests this \[done\]" c7.txt && grep -q "^  G001 already asks this" c7.txt && [ "$(tail -1 c7.txt)" = "Cards state this or part of it: read them before calling it new." ] \
  && [ "$(tail -1 c8.txt)" = "No card states this." ] && pass "stated finds the cards that state a claim and what already tests it, and ends with one plain line" || { cat c7.txt c8.txt; fail "stated"; }
python3 tools/mesh.py ask "does the film swell in ethanol on cooling?" > c9.txt
grep -q "^No evidence card names ethanol" c9.txt && grep -q "^Cited but not read: R0001 (abstract on file; the brain knows of these works, it does not hold them)" c9.txt && grep -q "^  R0001 .*binding capacity recovered on cooling\|^  R0001 .*ethanol" c9.txt && grep -q "^Look outside: .*ethanol" c9.txt \
  && pass "ask ends with what no card names, the works cited and not read with an abstract that bears on it, and queries to look outside" || { cat c9.txt; fail "ask lines"; }
cd "$ROOT"

# 2.2.0, Part D: nothing reaches the owner as new without a challenge
cp -r "$ROOT/demo-vault" "$T/qd"; cd "$T/qd"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
python3 tools/mesh.py challenge packet H001 G002 > d1.txt
printf '{"statement": "Capacity recovers on cooling in ethanol", "proof": "one heat-then-cool cycle in ethanol"}\n' > props.jsonl; python3 tools/mesh.py challenge packet --from props.jsonl > d2.txt
grep -q "^1\. Statement: The loss of binding capacity on heating in water is reversible swelling, not damage$" d1.txt && grep -q "^   Proposed test: Predictions: - If true: capacity after a 25 → 45 → 25 °C cycle" d1.txt && grep -q "^2\. Statement: Whether the film swells at all in acetonitrile between 25 and 45 °C?$" d1.txt \
  && ! grep -qi "rationale\|rival\|P001-\|from::\|concepts::" d1.txt && grep -q "^1\. Statement: Capacity recovers on cooling in ethanol$" d2.txt && grep -q "^   Proposed test: one heat-then-cool cycle in ethanol$" d2.txt \
  && python3 tools/mesh.py challenge record H001 known-in-vault "P003-003 states the recovery" --by "reader B" > d3.txt 2>&1 && fail "a known verdict with nothing found was taken" || true
python3 tools/mesh.py routes --reach all --budget 20000 > d4.txt
python3 tools/mesh.py challenge record G002 new "no card or abstract states it; the test needs thickness in acetonitrile, which no data set holds" --by "reader B" --test sound "ellipsometry measures thickness directly" > d5.txt
python3 tools/mesh.py routes --reach all --budget 20000 > d6.txt; python3 tools/mesh.py report frontier > /dev/null; R=$(ls reports/*frontier*.md | head -1)
grep -q "a verdict of known-in-vault names what states it with --found" d3.txt && grep -q "fill-gap: G002 .* · not yet challenged" d4.txt && grep -q "^Not yet challenged (.*G002" d4.txt \
  && grep -q "^- challenged:: $(date +%F) new — no card or abstract states it; the test needs thickness in acetonitrile, which no data set holds — by reader B$" gaps/G002-*.md && grep -q "^- test_judged:: $(date +%F) sound — ellipsometry measures thickness directly — by reader B$" gaps/G002-*.md \
  && grep -q "fill-gap: G002 .* · challenged: new" d6.txt && grep -q "G002.*challenged: new" $R \
  && pass "challenge packet gives a second reader only the statement and the test, and challenge record writes the verdict" || { cat d1.txt d3.txt d5.txt; grep G002 d4.txt d6.txt; fail "challenge"; }
cd "$ROOT"

# 2.2.0, Part E: can the test run on the data?
cp -r "$ROOT/demo-vault" "$T/qe"; cd "$T/qe"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
python3 tools/mesh.py dataset holds > e1.txt; python3 tools/mesh.py dataset holds D050 > e2.txt; python3 tools/mesh.py dataset fits H001 > e3.txt
sed -i 's/^- holds:: repeats = .*$/- holds:: repeats = means only, one per film per step — the run folder'"'"'s README/; /^- holds:: matched = /d' data-sets/D050-*.md
python3 tools/mesh.py dataset fits H001 > e4.txt; python3 tools/mesh.py dataset holds D050 > e5.txt
grep -q "^- repeats: trials kept per unit, or means only$" e1.txt && grep -q "^1 of 1 data-set cards state what they hold\.$" e1.txt && grep -q "^  value: binding capacity in µmol per g of film, larger is more bound — the run folder's README$" e2.txt \
  && grep -q "^  MET: repeats per film at each step" e3.txt && grep -q "^  NOT MET: repeats per film at each step · repeats: means only" e4.txt && grep -q "^  NOT STATED: matched films at every step · the card states nothing of matched" e4.txt \
  && grep -q "^  matched: NOT STATED YET$" e5.txt && grep -q "^Not stated yet: matched\." e5.txt \
  && pass "a data-set card says what its data hold, and a test's needs are set beside them" || { cat e2.txt e3.txt e4.txt e5.txt; fail "dataset holds and fits"; }
printf -- '---\ntype: dataset\nstatus: open\nupdated: 2026-11-20\n---\n# Thickness readings of the same films\n\n## Codes\n- id:: D051\n- accession:: demo-thickness-1\n- used_by:: [[P003-own-2026-heat-cool-cycle-results]] — thickness\n' > data-sets/D051-thickness-readings.md
python3 tools/mesh.py health > e6.txt
grep -q "^## Data-set cards that state nothing of what their data hold (1 of 2;" e6.txt && grep -A1 "^## Data-set cards that state nothing" e6.txt | grep -q "D051 Thickness readings of the same films" && pass "health lists the data-set cards that state nothing, with the count" || { grep -A2 "Data-set" e6.txt; fail "health data sets"; }
python3 tools/mesh.py experiment new "Does thickness rise with capacity loss film by film?" > /dev/null; E=$(ls experiments/E002-*.md)
python3 - "$E" <<'PY'
import sys, re
p = sys.argv[1]; t = open(p).read()
for h, body in (("Analysis plan", "Correlate thickness change with capacity loss across films."), ("Registered predictions", "A positive correlation."), ("Decision rule", "r above 0.5 supports it.")):
    t = re.sub(r"(?ms)^## " + h + r"\s*\n.*?(?=^## )", "## " + h + "\n" + body + "\n\n", t)
t = re.sub(r"(?m)^## Codes\n", "## Codes\n- uses:: [[D051-thickness-readings]] — thickness per film\n", t); open(p, "w").write(t)
PY
python3 tools/mesh.py experiment register E002 > e7.txt 2>&1 && fail "an analysis of unread values was registered" || true
sed -i "s/^- uses:: \[\[D051-thickness-readings\]\] — thickness per film$/&\n- values_checked:: $(date +%F) — D051: one value is a film thickness in nm, larger is thicker, as its README says; range 180 to 240/" $E
python3 tools/mesh.py experiment register E002 > e8.txt 2>&1
sed -i 's/^- concepts:: .*/- concepts:: [[binding-capacity]], [[temperature]], [[solvent]]/' data-sets/D050-*.md
python3 tools/mesh.py routes --route scale --reach all > e9.txt; sed -i '/^- holds:: /d' data-sets/D050-*.md; python3 tools/mesh.py routes --route scale --reach all > e10.txt
grep -q "^1\. scale: D050 (open) is used by no card in the brain: what else could it answer?" e9.txt && ! grep -q "D050" e10.txt && pass "routes asks what else a data set could answer only of one that states what it holds" || { cat e9.txt e10.txt; fail "scale route holds"; }
grep -q "^experiment register: E002 analyses D051, and nothing says what one value is" e7.txt && grep -q "^E002 sealed " e8.txt && pass "experiment register refuses an analysis of a data set until its values are said to have been read" || { cat e7.txt e8.txt; fail "values_checked"; }
cd "$ROOT"

# 2.2.0, Part F: the outside check is the default step
cp -r "$ROOT/demo-vault" "$T/qf"; cd "$T/qf"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
mkdir -p references; for n in 1 2 3 4; do printf -- '---\ntype: reference\nstatus: not-held\nupdated: 2026-12-01\n---\n# Lee (202%s) Film thickness in acetonitrile, study %s\n\n## Abstract\nWe report film thickness of imprinted films in acetonitrile at 25 and 45 °C, study %s. Swelling was small.\n\n## Codes\n- id:: R000%s\n- title:: Film thickness in acetonitrile, study %s\n- year:: 202%s\n- cited_by:: [[P001]] ref %s\n' $n $n $n $n $n $n $n > references/R000$n-lee-202$n-thickness.md; done
python3 tools/mesh.py outside G002 > f1.txt; python3 tools/mesh.py outside G002 --more > f2.txt
n=$(sed -n '/^Ready queries/,/^Abstracts/p' f1.txt | grep -c '^  ')
[ "$n" -ge 3 ] && [ "$n" -le 5 ] && ! sed -n '/^Ready queries/,/^Abstracts/p' f1.txt | grep '^  ' | awk '{ if (NF > 6) exit 1 }' | grep -q . && sed -n '/^Ready queries/,/^Abstracts/p' f1.txt | grep -q '^  swells acetonitrile' \
  && grep -q "^Abstracts on file that bear on it (4; read these first" f1.txt && [ "$(grep -c '^  R000[1-4] \[not-held\]' f1.txt)" = 3 ] && grep -q "^  … 1 more (\`mesh.py outside G002 --more\`)" f1.txt && [ "$(grep -c '^  R000[1-4] \[not-held\]' f2.txt)" = 4 ] \
  && pass "outside prints three to five ready queries of two or three terms, most specific first, and the abstracts on file with --more" || { cat f1.txt; fail "outside queries and abstracts"; }
python3 tools/mesh.py outside add recognised:acetonitrile~film-thickness nothing --where "an index" --query "film thickness acetonitrile" > /dev/null
python3 tools/mesh.py outside G002 > f3.txt
grep -q "^Checked before under recognised:acetonitrile~film-thickness (the same need): $(date +%F) nothing" f3.txt && pass "outside says when the same need was checked under another key" || { cat f3.txt; fail "outside checked before"; }
cd "$ROOT"

# 2.2.0, Part G: read-only sessions, and --dry-run on every recording command
cp -r "$ROOT/demo-vault" "$T/qg"; cd "$T/qg"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
git init -q . && git add -A && git -c user.email=t@t -c user.name=t commit -qm start
python3 tools/mesh.py contradictions propose P001-004 P002-003 --grade conflict "1.3 against 3.7 at 45 degC" --by "reader A" > /dev/null; echo "items" > sample.txt; python3 tools/mesh.py pilot seal demo --mark "new >= 3" --sample sample.txt > /dev/null
git add -A && git -c user.email=t@t -c user.name=t commit -qm setup; printf 'new = 4\n' > results.txt
ok=1
for cmd in "outside add G002 nothing --where an-index" "queue add 10.1000/demo.9 --why fills-G002 --from gaps:G002 --title A-paper --authors Lee,K. --year 2024" "propose cure-temperature The-temperature-of-curing --from P001 --broader temperature" \
           "answer G002 open still-open" "challenge record G002 new nothing-states-it --by reader-B" "contradictions propose P001-003 P002-002 --grade conflict 4.2-against-3.9 --by reader-A" \
           "contradictions confirm V001 conflict same-assay --by reader-B" "experiment new Does-thickness-rise?" "pilot score demo --from results.txt"; do
  python3 tools/mesh.py $(echo "$cmd" | sed 's/_/ /g') --dry-run > g.txt 2>&1 || { ok=0; echo "$cmd"; cat g.txt; }
  grep -q "^--dry-run: would \(write\|change\|add\)" g.txt || { ok=0; echo "nothing printed: $cmd"; cat g.txt; }
  [ -z "$(git status --porcelain | grep -v 'results.txt\|g.txt')" ] || { ok=0; echo "wrote: $cmd"; git status --porcelain; git checkout -q .; git clean -fdq -e results.txt; }
done
[ $ok = 1 ] && pass "every recording command takes --dry-run, prints what it would write and writes nothing" || fail "dry runs"
BRAIN_MESH_READ_ONLY=1 python3 tools/mesh.py outside add G002 nothing --where x > g1.txt 2>&1 && fail "a read-only session wrote" || true
BRAIN_MESH_READ_ONLY=1 python3 tools/mesh.py build > g2.txt 2>&1 && fail "a read-only session built" || true
BRAIN_MESH_READ_ONLY=1 python3 tools/mesh.py gaps --ranked 3 > g3.txt 2>&1; BRAIN_MESH_READ_ONLY=1 python3 tools/mesh.py answer G002 open "x" --dry-run > g4.txt 2>&1; BRAIN_MESH_READ_ONLY=1 python3 tools/mesh.py staged > g5.txt 2>&1
[ "$(cat g1.txt)" = "outside add: refused: this session is read-only (BRAIN_MESH_READ_ONLY=1), and this command writes to the vault. \`mesh.py outside add ... --dry-run\` prints exactly what it would write." ] \
  && grep -q "^build: refused: this session is read-only (BRAIN_MESH_READ_ONLY=1), and this command writes to the vault. It has no --dry-run.$" g2.txt && grep -q "^# Open questions, ranked" g3.txt && grep -q "^+- still_open:: x$" g4.txt \
  && [ -z "$(git status --porcelain | grep -v 'results.txt\|g[0-9]*.txt')" ] && pass "a read-only session refuses every writing command with one line naming its --dry-run, and reads as usual" || { cat g1.txt g2.txt; git status --porcelain; fail "read only"; }
python3 tools/mesh.py help > g6.txt
grep -q "^  reads:  .*\bask\b.*\bgrep\b" g6.txt && grep -q "^  writes: .*\bbuild\b" g6.txt && grep -q "^  reads, and writes only so: .*outside (add write)" g6.txt && grep -q "^  --dry-run: outside add, queue add, propose, answer, challenge record, contradictions propose|confirm, experiment new, pilot seal|score" g6.txt \
  && pass "help marks each command as reading or writing" || { tail -6 g6.txt; fail "help marks"; }
cd "$ROOT"

# 2.2.0, Part H: small repairs to finding contradictions
cp -r "$ROOT/demo-vault" "$T/qh"; cd "$T/qh"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*)
for f in $S1/P001-003-*.md $S1/P001-004-*.md; do sed -i "s/^- id:: \(P001-00[34]\)$/- id:: \1\n- cites:: [[P002-garcia-2023-binding-retained-acetonitrile]] — the acetonitrile result it sets itself beside/" $f; done
mkdir -p references; printf -- '---\ntype: reference\nstatus: not-held\nupdated: 2026-12-01\n---\n# Novak (2024) Swelling of imprinted films in ethanol\n\n## Abstract\nFilm thickness rose by 9 percent in ethanol between 20 and 50 °C.\n\n## Codes\n- id:: R0001\n- title:: Swelling of imprinted films in ethanol\n- year:: 2024\n- cited_by:: [[P001]] ref 1\n' > references/R0001-novak-2024-swelling-ethanol.md
python3 tools/mesh.py build > /dev/null 2>&1 || true; python3 tools/mesh.py contradictions cited P001 > h1.txt
[ "$(grep -c "^      beside" h1.txt)" = "1" ] && grep -q "^      beside these: " h1.txt && grep -q "^    P001-003 \[observation\]" h1.txt && grep -q "^    P001-004 \[observation\]" h1.txt \
  && grep -q "^(c) Works it cites that the vault does not hold, with an abstract on file (1;" h1.txt && grep -q "^    abstract: Film thickness rose by 9 percent in ethanol" h1.txt \
  && pass "contradictions cited prints each beside list once and the abstract on file of a cited work the vault does not hold" || { cat h1.txt; fail "cited"; }
python3 tools/mesh.py contradictions propose P001-004 P002-003 --grade conflict "1.3 against 3.7 at 45 degC" --by "reader A" > /dev/null
python3 tools/mesh.py contradictions propose P001-003 P002-002 --grade conflict "4.2 against 3.9 at 25 degC" --by "reader A" > h2.txt 2>&1
python3 tools/mesh.py contradictions propose P001-005 --against R0001 --says "thickness rises in ethanol too" --grade conflict "Thickening in water only, or in any solvent" --by "reader A" --found 10.1000/demo.2024.7 > h3.txt 2>&1
python3 tools/mesh.py contradictions propose P001-005 --against R0001 --says "thickness rises in ethanol" --grade conflict "The same clash again" --by "reader A" > h4.txt 2>&1 && fail "the same card against the same work was proposed twice" || true
grep -q "^proposed V002 (conflict)" h2.txt && grep -q "^proposed V003 (conflict)" h3.txt && grep -q "^- found_outside:: 10.1000/demo.2024.7 — read outside the vault by reader A$" contradictions/V003-*.md && grep -q "P001-005 is already set against R0001 on V003: the same claim is not proposed twice" h4.txt \
  && pass "propose checks for a duplicate per claim, not per pair of sources, and records an outside source read" || { cat h2.txt h3.txt h4.txt; fail "propose per claim"; }
sed -i 's/^- id:: P002-002$/- id:: P002-002\n- origin:: claude/' $S2/P002-002-*.md
python3 tools/mesh.py contradictions propose P001-006 P002-002 --grade conflict "A transient rise against a steady value" --by "reader A" > h5.txt 2>&1
grep -q "^Note: P002-002 is the vault's own reading (\`origin:: claude\`), not the authors' statement: a clash with such a card is first a possible card error" h5.txt && pass "propose warns when a side is the vault's own reading" || { cat h5.txt; fail "origin claude"; }
python3 tools/mesh.py contradictions review V002 > h6.txt
grep -q "^V002, for a second reader$" h6.txt && ! grep -q "^V001, for\|^V004, for" h6.txt && ! grep -q "reader A\|4.2 against 3.9" h6.txt && grep -q "^      value: binding-capacity = 4.2" h6.txt && pass "review takes the proposals to show, without the first reader's grade or reason" || { cat h6.txt; fail "review ids"; }
python3 tools/mesh.py contradictions confirm V001 conflict "same assay, far apart" --by "reader B" > h7.txt; python3 tools/mesh.py contradictions confirm V002 conflict "x" --by "reader B" > h8.txt; python3 tools/mesh.py contradictions confirm V004 scope "y" --condition "solvent — x" --by "reader B" > h9.txt
grep -q "^V001: recorded\. 2 more await your reading (V002, V004)" h7.txt && grep -q "^V002: recorded\. 1 more" h8.txt && grep -q "^Your other readings now stand as: V001 conflict; V002 conflict\.$" h9.txt && pass "confirm says only recorded until the reader has nothing left to grade" || { cat h7.txt h8.txt h9.txt; fail "confirm recorded"; }
python3 tools/mesh.py contradictions pass start --by "reader A" --how "claims, cited works" P001 P003 > h10.txt 2>&1 && fail "a claims pass over a source with no claims card was opened" || true
grep -q "P003 has no claims card, so no pass reads its claims" h10.txt && python3 tools/mesh.py contradictions pass start --by "reader A" --how "claims, cited works" P001 P002 > /dev/null && pass "pass start checks --how against what each source has" || { cat h10.txt; fail "pass how"; }
python3 tools/mesh.py show H001 --plain > h11.txt; python3 tools/mesh.py facts binding-capacity --limit 2 > h12.txt
grep -q "^# The loss of binding capacity on heating in water is reversible swelling, not damage$" h11.txt && grep -q "^- id:: H001$" h11.txt && ! grep -q "Linked from\|tested_by::\|AUTO:START\|## Connections" h11.txt \
  && [ "$(grep -c '^evidence: P' h12.txt)" = 2 ] && grep -q "^evidence: … [0-9]* more, ranked lower (\`--limit" h12.txt && pass "show --plain prints a card's own statement and Codes, and facts takes --limit" || { cat h11.txt; tail -3 h12.txt; fail "show plain"; }
cd "$ROOT"

# 2.2.0, Part I: the ranked list of gaps holds only questions the vault itself states
cp -r "$ROOT/demo-vault" "$T/qi"; cd "$T/qi"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
printf -- '---\ntype: finding\nstatus: single-source\nupdated: 2026-12-01\n---\n# Capacity in acetonitrile is unchanged between 25 and 45 °C\n\n**In brief.** One study measured the film at both temperatures in acetonitrile and found the capacity within error ([[P002-004-no-change-on-heating-in-acetonitrile|Garcia and Chen 2023]]).\n\n## Evidence\nOnly P002 reports it.\n\n## Codes\n- id:: K002\n- support:: [[P002-004-no-change-on-heating-in-acetonitrile]]\n- concepts:: [[binding-capacity]], [[acetonitrile]]\n- when:: [[solvent]] = [[acetonitrile]]\n' > findings/K002-capacity-unchanged-in-acetonitrile.md
python3 tools/mesh.py spaces define material "the film itself" > /dev/null; python3 tools/mesh.py spaces define response "what the film does" > /dev/null
python3 tools/mesh.py spaces set imprinted-polymer-film material > /dev/null; python3 tools/mesh.py spaces set binding-capacity response > /dev/null
python3 - <<'PY'
import json; d = json.load(open("MESH.json")); d["condition_share"] = 0.95; json.dump(d, open("MESH.json", "w"), indent=1)
PY
sed -i 's/^- kind:: variable$/- kind:: variable\n- affects:: [[swelling]] — proposed: heating swells the film/' concepts/temperature.md  # so the unify miner raises one account for temperature
python3 tools/mesh.py build > /dev/null 2>&1 || true
python3 tools/mesh.py gaps --ranked > i1.txt; python3 tools/mesh.py spaces grid > i2.txt; python3 tools/mesh.py discover unify --top 10 > i3.txt
grep -q "^[0-9]*\. Whether the capacity loss reverses on cooling?$" i1.txt && grep -q "from: open question stated by P001-011" i1.txt \
  && grep -q "^[0-9]*\. What explains this: one film at 35 °C showed an unexplained transient rise in capacity?$" i1.txt \
  && grep -q "^[0-9]*\. Does it hold that the assay assumes binding reaches equilibrium within 60 minutes?$" i1.txt \
  && grep -q "^[0-9]*\. Does it hold in an independent group that capacity in acetonitrile is unchanged between 25 and 45 °C?$" i1.txt \
  && grep -q "material + response" i2.txt && grep -q "key unify:" i3.txt && ! grep -q "key grid:\|key unify:\|key bridges:\|key beyond:\|bears on\|What measurement" i1.txt \
  && grep -q "^Not gaps, and not listed here: [0-9]* prompts for a discovery session or for reading ([0-9]* needs in \`routes\` and \`discover\`, [1-9][0-9]* pairs of spaces in \`spaces grid\`" i1.txt \
  && pass "the ranked list holds the questions the cards state, in their words, and no route, unify signal or grid pair" || { cat i1.txt; grep "+" i2.txt; grep key i3.txt; fail "ranked list of questions"; }
python3 tools/mesh.py answer P001-011 by P003-003 "capacity recovers on cooling" > /dev/null; python3 tools/mesh.py gaps --ranked > i4.txt
! grep -q "key P001-011" i4.txt && grep -q "key P001-006" i4.txt && pass "a question card another card answers leaves the ranked list" || { cat i4.txt; fail "answered question"; }
cd "$ROOT"

# 2.2.0, Part J: relevance. stated ranks by rare shared terms; outside's queries come from the need's own words
cp -r "$ROOT/demo-vault" "$T/qj"; cd "$T/qj"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
S2=$(ls -d sources/P002*)
printf -- '---\ntype: observation\nstatus: measured\nupdated: 2026-12-01\n---\n# Cavity relaxation lags the cooling ramp by about ten minutes\n\nAfter the film is cooled, cavity relaxation lags the cooling ramp by about ten minutes, as the microbalance trace shows.\n\n## Codes\n- id:: P002-030\n- concepts:: [[imprinted-polymer-film]], [[quartz-crystal-microbalance]]\n- anchor:: [[P002_text#^b0002]]\n' > $S2/P002-030-cavity-relaxation-lags-cooling.md
printf -- '---\ntype: gap\nstatus: open\nupdated: 2026-12-01\n---\n# The number of responses in each study is not reported as a value\n\n**Unknown.** The number of responses reported in each study, as a value.\n\n## Why it matters\nA test.\n\n## What is known\nNothing.\n\n## Search log\n- Not yet searched.\n\n## What would close it\nA count.\n\n## Codes\n- id:: G009\n- kind:: open-question\n- concepts:: [[imprinted-polymer-film]]\n' > gaps/G009-number-of-responses.md
mkdir -p references; for n in 1 2 3 4 5 6 7 8; do printf -- '---\ntype: reference\nstatus: not-held\nupdated: 2026-12-01\n---\n# Roe (201%s) Study %s of a response\n\n## Abstract\nWe report the number of responses and the effect in study %s, with data and a model of the result.\n\n## Codes\n- id:: R000%s\n- title:: Study %s of a response\n' $n $n $n $n $n > references/R000$n-roe-201$n-study.md; done
printf -- '---\ntype: reference\nstatus: not-held\nupdated: 2026-12-01\n---\n# Kay (2020) Relaxation of imprinted cavities\n\n## Abstract\nCavity relaxation lags the cooling ramp in imprinted films.\n\n## Codes\n- id:: R0009\n- title:: Relaxation of imprinted cavities\n' > references/R0009-kay-2020-relaxation.md
python3 tools/mesh.py build > /dev/null 2>&1 || true
python3 tools/mesh.py stated "cavity relaxation lags the cooling ramp in the response of the study" > j1.txt
sed -n '/^Evidence cards/,/^$/p' j1.txt | sed -n 2p | grep -q "^  P002-030 " && ! grep -q "G009" j1.txt && grep -q "^Abstracts on file that bear on it (1 share its rare terms" j1.txt && grep -q "^  R0009 " j1.txt && ! grep -q "R000[1-8]" j1.txt \
  && grep -q "^Key terms: .*relaxation" j1.txt && ! grep -q "^Key terms: .*\bresponse\b\|^Key terms: .*\bstudy\b" j1.txt \
  && pass "stated ranks by rare shared terms: the card that states it first, no card or abstract that shares only generic words" || { cat j1.txt; fail "stated relevance"; }
python3 tools/mesh.py outside G002 > j2.txt
q=$(sed -n '/^Ready queries/,/^Abstracts/p' j2.txt | grep '^  ' | grep -v '^  Smith ')
[ -n "$q" ] && ! echo "$q" | grep -q '"' && ! echo "$q" | awk '{ if (NF < 2 || NF > 3) bad = 1 } END { exit !bad }' && echo "$q" | grep -q "acetonitrile" && echo "$q" | grep -q "swells" && ! echo "$q" | grep -qi "imprinted polymer film\|film-thickness" \
  && sed -n '/^Ready queries/,/^Abstracts/p' j2.txt | grep -q "^  Smith " \
  && pass "outside builds its queries from the need's own words, two or three plain words each, with the first author for later work" || { cat j2.txt; fail "outside queries from words"; }
cd "$ROOT"

# 2.2.0, Part K: the stated questions ranked by how likely they are still open, with what later work says
cp -r "$ROOT/demo-vault" "$T/qk"; cd "$T/qk"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
S1=$(ls -d sources/P001*); S2=$(ls -d sources/P002*)
q() { printf -- '---\ntype: question\nstatus: reported\nupdated: 2026-12-01\n---\n# %s\n\n%s\n\n## Codes\n- id:: %s\n- concepts:: %s\n- anchor:: [[%s_text#^b0002]]\n' "$3" "$3" "$2" "$4" "$2" > "$1"; sed -i "s/\[\[$(echo $2 | cut -c1-4)-[0-9]*_text/[[$(echo $2 | cut -c1-4)_text/" "$1"; }
q $S1/P001-031-q-a.md P001-031 "Does the cure time change the cavity density?" "[[imprinted-polymer-film]]"
q $S1/P001-032-q-b.md P001-032 "Does the porogen change the rebinding rate?" "[[imprinted-polymer-film]]"
q $S2/P002-031-q-c.md P002-031 "Does film thickness change the uptake of analyte X in acetonitrile?" "[[film-thickness]], [[analyte-x]]"
printf -- '---\ntype: observation\nstatus: measured\nupdated: 2026-12-01\n---\n# Own films: the porogen leaves the rebinding rate unchanged\n\nThe porogen did not change the rebinding rate.\n\n## Codes\n- id:: P003-031\n- concepts:: [[imprinted-polymer-film]], [[batch-rebinding-assay]]\n- anchor:: [[P003_text#^b0002]]\n' > sources/P003-own-2026-heat-cool-cycle-results/P003-031-porogen-rate-unchanged.md
python3 tools/mesh.py build > k0.txt 2>&1 || true; python3 tools/mesh.py gaps --ranked > k1.txt
sed -i 's/^- year:: 2023$/- year:: 2019/' $S2/P002-garcia-*.md; python3 tools/mesh.py gaps --ranked > k2.txt
pos() { grep -n "key $1\b" ${2:-k1.txt} | head -1 | cut -d: -f1; }
p1=$(grep -n "key P001-0" k2.txt | sed -n 2p | cut -d: -f1); p3=$(grep -n "key P001-0" k2.txt | sed -n 3p | cut -d: -f1)
[ "$(pos P002-031)" -lt "$(pos P001-031)" ] && [ "$(pos P002-031)" -lt "$(pos P001-032)" ] \
  && [ "$p1" -lt "$(pos P002-031 k2.txt)" ] && [ "$(pos P002-031 k2.txt)" -lt "$p3" ] \
  && grep -A4 "key P001-032" k1.txt | grep -q "later in the vault: [0-9]* cards from 1 later sources, nearest P003-031" && grep -A4 "key P002-031" k1.txt | grep -q "nothing later in the vault touches this\|later in the vault" \
  && pass "the stated questions rank newest source first, no more than two of one source at the top, each with what later work says" || { cat k1.txt; fail "ranked questions order"; }
cd "$ROOT"

# 2.2.0, Part L: an oddity the reader caught in the reporting is a check on the paper, not a gap
cp -r "$ROOT/demo-vault" "$T/ql"; cd "$T/ql"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > /dev/null 2>&1 || true
printf -- '---\ntype: oddity\nstatus: reported\nupdated: 2026-12-01\n---\n# The number of films is given as three in the methods and four in the table\n\nThe methods say three films per condition; the table lists four.\n\n## Codes\n- id:: P001-040\n- origin:: claude\n- concepts:: [[imprinted-polymer-film]]\n- anchor:: [[P001_text#^b0003]]\n' > sources/P001-smith-2021-temperature-binding-water/P001-040-film-count-differs.md
python3 tools/mesh.py build > /dev/null 2>&1 || true; python3 tools/mesh.py gaps --ranked > l1.txt; python3 tools/mesh.py health > l2.txt
! grep -q "key P001-040" l1.txt && grep -q "^[0-9]*\. What explains this: one film at 35 °C showed an unexplained transient rise in capacity?$" l1.txt && grep -q "^2 reporting inconsistencies the reader caught" l1.txt \
  && grep -A1 "^## Reporting inconsistencies the reader caught" l2.txt | grep -q "P001-040" && pass "an oddity the reader caught in the reporting leaves the ranked list, is counted, and health lists it" || { cat l1.txt; fail "reporting oddity"; }
cd "$ROOT"

# 2.2.0, Part M: an oddity card says which kind it is
cp -r "$ROOT/demo-vault" "$T/qm"; cd "$T/qm"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > m0.txt 2>&1 || true
od() { printf -- '---\ntype: oddity\nstatus: reported\nupdated: 2026-12-01\n---\n# %s\n\n%s\n\n## Codes\n- id:: %s\n%s- concepts:: [[imprinted-polymer-film]]\n- anchor:: [[P001_text#^b0004]]\n' "$2" "$2" "$3" "$4" > sources/P001-smith-2021-temperature-binding-water/$1; }
od P001-051-x.md "One film lost its capacity overnight at room temperature" P001-051 ""
od P001-052-y.md "The legend gives 45 °C where the text gives 40 °C" P001-052 "- flag:: the two temperatures disagree\n"
python3 tools/mesh.py gaps --ranked > m1.txt; python3 tools/mesh.py health > m2.txt; python3 tools/mesh.py check > m3.txt 2>&1 || true
grep -q "key P001-006" m1.txt && ! grep -q "key P001-051\|key P001-052\|key P002-041" m1.txt \
  && grep -q "^2 reporting inconsistencies the reader caught" m1.txt && grep -q "^1 oddity cards not yet sorted into unexplained result or reporting inconsistency: \`health\` lists them\.$" m1.txt \
  && grep -A1 "^## Oddity cards not yet sorted" m2.txt | grep -q "P001-051" && grep -A2 "^## Reporting inconsistencies the reader caught" m2.txt | grep -q "P001-052\|P002-041" \
  && grep -q "P001-051: an oddity card says which kind it is" m3.txt && grep -q "P001-052: an oddity card says which kind it is" m3.txt && ! grep -q "P001-006: an oddity card says" m3.txt \
  && grep -q "^check: 0 errors, 0 warnings" m0.txt \
  && pass "an oddity enters the ranked list only when it says it is unexplained" || { cat m1.txt m3.txt; fail "oddity kinds"; }
cd "$ROOT"

# 2.3.0, Parts N and N2: lines recorded at reading time, settled by two-reader tests, and the three kept optional
cp -r "$ROOT/demo-vault" "$T/qn"; cd "$T/qn"; cp "$MESH" tools/mesh.py; python3 tools/mesh.py build > n0.txt 2>&1 || true
ed2() { f2edit "$@"; }; ck() { (python3 tools/mesh.py check --all || true) > "$1" 2>&1; }
shown=1; for k in n panel fitted_on tested_on test_kind parameter tested measured_in space_map space_geometry; do grep -rqE "^- $k:: " sources/ || { echo "the demo vault shows no $k::"; shown=0; }; done
grep -q "^check: 0 errors, 0 warnings" n0.txt && [ $shown = 1 ] && pass "the demo vault shows each line recorded at reading time, and each optional one, and checks clean" || { cat n0.txt; fail "the demo vault shows each line"; }
# the forms, and the cards each line may sit on
ed2 "sources/P001-*/P001-003-*.md" "- n:: 3 films" "- n:: several films
- n:: 3
- n:: 3 films; two readings
- n:: 1,200 readings; 3 films (for binding capacity) (reader's count)
- n:: 3 films (for film thickness)
- tested:: not in this paper
- parameter:: the slope — fitted"
ed2 "sources/P001-*/P001-002-*.md" "- panel:: 1 analyte — analyte X, the only molecule tested" "- panel:: analyte X — the only molecule tested
- panel:: 1 analyte — analyte X, the only molecule tested
- panel:: 1 analyte — concentration not stated
- panel:: 2 analytes — analyte X and a rival; concentration 1 to 5 mM; list in [[P001-003]]
- panel:: 2 analytes — analyte X and a rival; list in [[D050]]
- panel:: 2 analytes — analyte X and a rival; concentration 1 to 5 mM; list in [[D050]]"
ed2 "sources/P001-*/P001-009-*.md" "- tested:: not in this paper" "- tested:: perhaps
- tested:: by [[P001-004]] — the reading at 60 minutes
- tested:: in this paper by [[P002-004]] — four films
- tested:: by [[temperature]] — a concept
- tested:: contested by [[P002-004]] — four films
- tested:: in this paper by [[P001-004]] — the reading at 60 minutes
- n:: 3 films"
ed2 "sources/P003-*/P003-040-*.md" "- parameter:: slope of capacity against temperature — fitted" "- parameter:: slope of capacity against temperature — guessed
- parameter:: offset — assumed
- parameter:: slope of capacity against temperature — fitted" "- test_kind:: independent data —" "- test_kind:: somehow — a word outside the list
- test_kind:: held-out part — a third
- test_kind:: independent data —"
ck n1.txt
has() { grep -qF -- "$2" "$1" || { echo "missing in $1: $2"; bad=1; }; }; bad=0
has n1.txt "ERROR P001-003: 'n:: several films': 'several films' must begin with a number and say what is counted"; has n1.txt "ERROR P001-003: 'n:: 3': '3' must begin with a number"
has n1.txt "ERROR P001-003: 'n:: 3 films; two readings': 'two readings' must begin with a number"; ! grep -q "1,200 readings" n1.txt || bad=1
has n1.txt "warn  P001-003: 'n:: 3 films (for film thickness)' is for 'film thickness', which is no variable of this card's value:: lines (binding-capacity)"
has n1.txt "ERROR P001-003: 'tested::' belongs on an evidence card of type assumption, not on an evidence card of type observation"
has n1.txt "ERROR P001-003: 'parameter::' belongs on an evidence card of type model"
has n1.txt "warn  P001-009: an 'n::' line with no value:: line"
[ "$(grep -c "^ERROR P001-002: 'panel:: " n1.txt)" = 3 ] || bad=1; ! grep -q "concentration'\|gives no concentration" n1.txt || bad=1; has n1.txt "after ' — ' it gives the set's name, or how it was chosen"; has n1.txt "it must begin with a number and what the set is made of"; has n1.txt "'list in' links the data-set card (D###) that holds the list, not P001-003"
[ "$(grep -c "^ERROR P001-009: 'tested:: " n1.txt)" = 4 ] || bad=1; has n1.txt "P001-004 is a card of this paper: write 'in this paper by [[…]]'"; has n1.txt "P002-004 is a card of another source: write 'by [[…]]'"
has n1.txt "ERROR P003-040: 'test_kind:: somehow — a word outside the list': 'somehow' is not one of independent data, held-out part, cross-validated, not tested, same data"; has n1.txt "warn  P003-040: carries 3 'test_kind::' lines; one statement per model or analysis, or two where it was tested in two ways"
has n1.txt "ERROR P003-040: 'parameter:: slope of capacity against temperature — guessed': 'guessed' does not say how it was set"; has n1.txt "it is assumed but gives no value"
[ $bad = 0 ] && pass "n, panel, test_kind, parameter and tested lines are held to their forms and their cards" || { cat n1.txt; fail "n, panel, test_kind, parameter and tested lines are held to their forms and their cards"; }
# what the two-reader tests settled: no n:: on a value card, a panel with no concentration, two kinds of test
rm -rf "$T/qn6"; cp -r "$ROOT/demo-vault" "$T/qn6"; cd "$T/qn6"; cp "$MESH" tools/mesh.py
ed2 "sources/P001-*/P001-003-*.md" "- n:: 3 films
" ""
ed2 "sources/P003-*/P003-040-*.md" "- test_kind:: independent data —" "- test_kind:: independent data — another laboratory's films
- test_kind:: same data —"
ck a1.txt; python3 tools/mesh.py health > a1h.txt; python3 tools/mesh.py tests P003 > a1t.txt
grep -q "^check: 0 errors, 0 warnings" a1.txt && grep -q "^- panel:: 1 analyte — analyte X, the only molecule tested$" sources/P001-*/P001-002-*.md && grep -q "^## Tested on independent data (1)$" a1t.txt && grep -q "^    how: independent data — another laboratory's films; same data — " a1t.txt \
  && pass "a value card with no n::, a panel with no concentration and two test_kind lines pass check" || { cat a1.txt a1t.txt; fail "a value card with no n::, a panel with no concentration and two test_kind lines pass check"; }
sed -i "/^- \(fitted_on\|tested_on\|test_kind\|parameter\|space_geometry\|space_map\|tested\|measured_in\):: /d" sources/P0*/P0*-*.md
for s_ in medium material response; do python3 tools/mesh.py spaces define $s_ "A space of the demo." > /dev/null; done
python3 tools/mesh.py health > a2h.txt; awk '/^## /{p=0} /^## (Lines recorded at reading time|What was counted, and the panels)/{p=1} p' a2h.txt > a2o.txt; bad=0
for k in fitted_on tested_on test_kind tested measured_in; do grep -Eq "\($k::.*: 0 of [0-9]+; [0-9]+ without$" a2o.txt || { echo "$k is not owed"; bad=1; }; done
grep -q "^## What was counted, and the panels: for information, no fault" a2o.txt && grep -Eq "^  cards with a value:: line and no n:: line: [1-9][0-9]* of [0-9]+$" a2o.txt && grep -Eq "^  method cards that describe a panel \(panel::\): 3 of [0-9]+$" a2o.txt || bad=1
grep -q "parameter\(::\| was set\)\|space_map\|space_geometry" a2h.txt a1h.txt && bad=1
[ $bad = 0 ] && pass "health owes the lines recorded at reading time and none of the optional ones" || { cat a2o.txt; fail "health owes the lines recorded at reading time and none of the optional ones"; }
ADDP="$ROOT/skills/brain-mesh-add-paper/SKILL.md"; bad=0
for k in n panel fitted_on tested_on test_kind tested measured_in; do grep -q "\`$k::\`" "$ADDP" || { echo "the add-paper skill does not name $k::"; bad=1; }; done
grep -q "parameter::" "$ADDP" && { echo "the add-paper skill asks for parameter::"; bad=1; }; grep -q "^\*\*Optional: a measured property of a space, \`space_geometry::\` (2.3.7)\.\*\*" "$ADDP" || bad=1; grep -q "^\*\*Optional: a measured relation between two spaces, \`space_map::\` (2.3.2)\.\*\*" "$ADDP" || bad=1
python3 tools/mesh.py schema --markers > mk.json; python3 -c 'import json; d = json.load(open("mk.json", encoding="utf-8")); d = d.get("markers", d); assert sorted(k for k, e in d.items() if e.get("trial")) == ["parameter"]; assert d["space_geometry"]["means"].startswith("Optional.") and sorted(d["space_geometry"]["values"]) == ["clustering", "dimension", "shape", "sparseness"]; assert d["space_map"]["means"].startswith("Optional.") and d["space_map"]["values"] == ["decodes", "preserves distances", "correlates", "manipulates", "none found"]' || bad=1
[ $bad = 0 ] && pass "the add-paper skill names the seven lines, the two about spaces as optional, and not the one the registry marks as under trial" || fail "the add-paper skill names the seven lines, the two about spaces as optional, and not the one under trial"
# how a model was tested: by test_kind alone, on a model or a method card, once
rm -rf "$T/qn2"; cp -r "$ROOT/demo-vault" "$T/qn2"; cd "$T/qn2"; cp "$MESH" tools/mesh.py; sed -i 's/"schema": 1/"schema": 2/' MESH.json
KIND="- test_kind:: independent data — the line is drawn through one laboratory's films and compared with another's"
ed2 "sources/P003-*/P003-040-*.md" "- fitted_on:: Smith and Jones's capacities in water at 25 and 45 °C, on three films each — both means" "- fitted_on:: [[D050]] — five of the six films" "$KIND" "- test_kind:: held-out part — the sixth film"
ck t1.txt
ed2 "sources/P003-*/P003-040-*.md" "- test_kind:: held-out part — the sixth film" "- test_kind:: same data — scored on the same means"; ck t2.txt; python3 tools/mesh.py tests > t2t.txt
ed2 "sources/P003-*/P003-040-*.md" "- test_kind:: same data — scored on the same means" "- test_kind:: not tested — no test is reported"; ck t3.txt
ed2 "sources/P003-*/P003-040-*.md" "- test_kind:: not tested — no test is reported
" ""; ck t4.txt; python3 tools/mesh.py tests P003 > t4t.txt
ed2 "sources/P001-*/P001-002-*.md" "- panel:: " "- fitted_on:: the three films of each condition — all
- test_kind:: cross-validated — each film left out in turn
- panel:: "
ed2 "sources/P001-*/P001-003-*.md" "- n:: 3 films" "- n:: 3 films
- test_kind:: cross-validated — each film left out in turn"
ed2 "sources/P001-*/P001-007-*.md" "- id:: P001-007
" "- id:: P001-007
- test_kind:: not tested — a claim
"
ck t5.txt; python3 tools/mesh.py tests > t5t.txt; python3 tools/mesh.py tests P001 > t5p.txt; python3 tools/mesh.py tests binding-capacity > t5c.txt
grep -q "^check: 0 errors" t1.txt && ! grep -q "P003-040\|is not stated" t1.txt && grep -q "^warn  P003-040: tested on the data it was fitted on (D050): not an independent test of the model" t2.txt && grep -q "^warn  P003-040: not tested: the paper reports no test of the fit" t3.txt \
  && ! grep -q "^\(warn \|ERROR\) *P003-040" t4.txt && grep -q "^check: 0 errors, .*1 models or analyses of which how it was tested is not stated" t4.txt && grep -q "^    how: how it was tested is not stated$" t4t.txt \
  && pass "check goes by test_kind: one data set in both lines is no warning, the same data and no test are, and a missing line is only counted" || { cat t1.txt t2.txt t3.txt t4.txt t4t.txt; fail "test_kind in check"; }
grep -q "^ERROR P001-007: 'test_kind::' belongs on the model card, or the method card" t5.txt && ! grep -q "P001-002: '\(fitted_on\|test_kind\)" t5.txt && grep -q "^warn  P001-003: repeats a 'test_kind::' line that P001-002 carries" t5.txt \
  && pass "what a model was tested on sits on a model or method card, and is not repeated on a result card" || { cat t5.txt; fail "placement of test_kind"; }
grep -q "^## Tested only on the data it was fitted on (1)$" t2t.txt && [ "$(grep -n "^## " t5t.txt | head -1 | grep -c "How it was tested is not stated (1)")" = 1 ] && grep -q "^## Cross-validated: .* (2)$" t5t.txt && grep -q "^- time to equilibrium = 60 min · P003-040" t5t.txt \
  && grep -q "^# How the models and analyses in Smith & Jones (2021) P001 were tested (2)$" t5p.txt && ! grep -q "P003-040" t5p.txt && grep -q "^- P003-040 \[model\]" t5c.txt && ! python3 tools/mesh.py tests nosuch > /dev/null 2>&1 \
  && pass "tests lists each model with what it was fitted on, tested on and how, the untested first, and the parameters assumed" || { cat t2t.txt t5t.txt t5p.txt; fail "tests"; }
# the pool of one variable's values
cd "$T/qn2"; ed2 "sources/P002-*/P002-002-*.md" "- n:: 4 films
" ""
ed2 "sources/P001-*/P001-004-*.md" "- n:: 3 films" "- n:: 5 films (for film thickness)
- n:: 3 films; 9 readings (for binding capacity)"
python3 tools/mesh.py pool binding-capacity > p1.txt; python3 tools/mesh.py pool "Film thickness" > p2.txt
grep -q "^# Binding capacity \[binding-capacity\]: 9 values from 3 sources" p1.txt && grep -q "^| 1.3 ± 0.2 (± unspecified, n = 3) | - | 3 films; 9 readings | 1 analyte — analyte X, .* (from P001-002) | temperature = 45 degC; solvent = water | Smith & Jones (2021) P001 | 2021 | P001-004 |$" p1.txt \
  && [ "$(grep -c "| n not stated |" p1.txt)" = 1 ] && grep "| P002-002 |" p1.txt | grep -q "| n not stated |" && grep -q "^8 of 9 rows say what was counted (n::)\." p1.txt && grep -q "| P001-005 |$" p2.txt && ! python3 tools/mesh.py pool nosuch > /dev/null 2>&1 \
  && pass "pool lays out every value of a variable with its count, panel, conditions, source and year" || { cat p1.txt p2.txt; fail "pool"; }
ed2 "sources/P001-*/P001-004-*.md" "- n:: 3 films; 9 readings (for binding capacity)
" ""
ed2 "sources/P002-*/P002-003-*.md" "- n:: 4 films" "- n:: four films"
ed2 "sources/P003-*/P003-004-*.md" "- id:: P003-004
" "- id:: P003-004
- retired:: merged elsewhere
"
python3 tools/mesh.py pool binding-capacity > p3.txt
grep "| P001-004 |" p3.txt | grep -qF "| n:: is for film thickness, not this: 5 films |" && grep "| P002-003 |" p3.txt | grep -qF "| n:: cannot be read: four films |" && grep -q "^5 of 8 rows say what was counted (n::)\." p3.txt && grep -q "^Left out: the values on 1 retired card (P003-004)\.$" p3.txt \
  && pass "pool says beside each value whether it has an n:: line, and names what it leaves out" || { cat p3.txt; fail "pool says beside each value whether it has an n:: line, and names what it leaves out"; }
# the lines about spaces: held to the vault's own spaces, and to nothing where it declares none
rm -rf "$T/qn3"; cp -r "$ROOT/demo-vault" "$T/qn3"; cd "$T/qn3"; cp "$MESH" tools/mesh.py
ed2 "sources/P001-*/P001-003-*.md" "- measured_in:: response — analyte bound by the film" "- measured_in:: elsewhere — analyte bound by the film"
ed2 "sources/P001-*/P001-007-*.md" "- id:: P001-007
" "- id:: P001-007
- space_map:: medium -> response — leads to; much; a claim
"
ck s1.txt; python3 tools/mesh.py health > s1h.txt
python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." > /dev/null; python3 tools/mesh.py spaces define material "The film and what it is made of." > /dev/null; python3 tools/mesh.py spaces define response "What the film does: how much it binds." > /dev/null
python3 tools/mesh.py spaces level response amount "how much the film binds" > /dev/null
ed2 "sources/P001-*/P001-004-*.md" "- measured_in:: response —" "- measured_in:: response / speed — how fast it binds
- measured_in:: response / amount —" "- space_map:: medium -> response — manipulates;" "- space_map:: medium -> response — leads to; difference = 2.9; over 3 films; heating
- space_map:: medium -> response — causes; heating only
- space_map:: medium, response — manipulates; difference = 2.9; over 3 films; heating
- space_map:: medium -> response / amount — manipulates;"
ed2 "sources/P003-*/P003-040-*.md" "- space_geometry:: medium —" "- space_geometry:: medium — colour = blue; method seen; over 2 films
- space_geometry:: medium — dimension = 1; over 2 films
- space_geometry:: response — dimension = 1; estimator rank; over 2 films
- space_geometry:: medium —"
ck s2.txt; python3 tools/mesh.py health > s2h.txt; bad=0
grep -q "^check: 0 errors, 0 warnings" s1.txt || bad=1; ! grep -q "measured_in::" s1h.txt && grep -q "^  observation and model cards that say which space the quantity lives in (measured_in::): 11 of 11$" s2h.txt || bad=1
has s2.txt "ERROR P001-003: 'measured_in:: elsewhere — analyte bound by the film': 'elsewhere' is not a space this vault names (medium, material, response)"
has s2.txt "'speed' is not a level of the response space (amount)"; has s2.txt "warn  P001-004: carries 2 'measured_in::' lines; keep one"; has s2.txt "its kind 'leads to' is not one of decodes, preserves distances, correlates, manipulates, none found"
has s2.txt "after the kind come '; <statistic> = <value>; over <number> <items> | over not stated; <what was related>'"; has s2.txt "it begins <space>[ / <level>] -> <space>[ / <level>]"; has s2.txt "ERROR P001-007: 'space_map::' belongs on a result or model card"; has s2.txt "warn  P001-004: carries 4 'space_map::' lines; keep one"
has s2.txt "its property 'colour' is not one of dimension, shape, sparseness, clustering"; has s2.txt "after the value come '; estimator <estimator>; over <number> <items>[ x <number> <units>]' and nothing else"; has s2.txt "warn  P003-040: carries 4 'space_geometry::' lines; keep one"
[ $bad = 0 ] && pass "measured_in, space_map and space_geometry name declared spaces, and nothing is said where none is declared" || { cat s1.txt s2.txt; grep -A9 "at reading time" s1h.txt s2h.txt; fail "measured_in, space_map and space_geometry name declared spaces, and nothing is said where none is declared"; }
python3 tools/mesh.py spaces map > m1.txt; python3 tools/mesh.py spaces map medium response > m2.txt; python3 tools/mesh.py spaces map material to response > m3.txt; python3 tools/mesh.py spaces geometry > m4.txt; python3 tools/mesh.py spaces geometry response > m5.txt
[ "$(grep "^## " m1.txt | cut -d: -f1 | tr '\n' ' ')" = "## Pairs of spaces by kind ## medium -> material ## medium -> response " ] && grep -q "^| medium | response / amount | difference | 4.2 ± 0.3 to 1.3 ± 0.2 | 3 films | heating the water from 25 to 45 °C against analyte bound | Smith & Jones (2021) P001 | P001-004 |$" m1.txt \
  && grep -q "^## medium -> response: 2 from 2 sources (manipulates 1, none found 1)$" m2.txt && ! grep -q "P001-005" m2.txt && grep -q "^No measured relation is recorded between: material + response\." m1.txt && grep -q "^4 space_map:: lines left out as malformed" m1.txt && grep -q "The line is optional" m1.txt && grep -q "The line is optional" m4.txt \
  && grep -q "^No card reports a measured relation between material and response\. \`mesh.py spaces material response\` lists the cards that name a concept of each, which is not a relation\.$" m3.txt && ! python3 tools/mesh.py spaces map medium nosuch > /dev/null 2>&1 \
  && pass "spaces map lists the measured relations between spaces with kind, statistic, count and source, never co-mentions" || { cat m1.txt m2.txt m3.txt; fail "spaces map"; }
[ "$(grep "^## " m4.txt | tr '\n' ' ')" = "## Spaces by property ## medium ## response " ] && grep -q "^| 1 | not stated | 2 temperatures | not said | own (2026) P003 | P003-040 | - |$" m4.txt && grep -q "^2 space_geometry:: lines left out as malformed" m4.txt && grep -q "^No measured property is recorded of: material\.$" m4.txt && grep -q "(1)$" m5.txt && ! grep -q "^## medium" m5.txt \
  && pass "spaces geometry lists the measured properties by space in the order of the pathway" || { cat m4.txt m5.txt; fail "spaces geometry"; }
python3 tools/mesh.py spaces set temperature medium > /dev/null; python3 tools/mesh.py spaces set binding-capacity response > /dev/null; python3 tools/mesh.py spaces set film-thickness material > /dev/null
python3 tools/mesh.py spaces grid > g1.txt; python3 tools/mesh.py spaces medium response > g2.txt
grep -A9 "^## Measured relations beside mentions$" g1.txt > g3.txt; grep -Eq "^- medium \+ response: 2 measured relations \(manipulates 1, none found 1\); [1-9][0-9]* cards in 3 sources name both$" g3.txt && grep -Eq "^- medium \+ material: 1 measured relation \(manipulates 1\); [0-9]+ cards in [0-9]+ sources name both$" g3.txt \
  && grep -q "Relations the cards report as measured: 2 (\`mesh.py spaces map medium response\`)" g2.txt && pass "spaces grid sets each pair's measured relations beside the cards that merely name both" || { cat g1.txt g2.txt; fail "grid beside mentions"; }
# 2.3.2: the typed form of space_map::, each kind and each way a line can fail it; the older form is a warning
rm -rf "$T/qs"; cp -r "$ROOT/demo-vault" "$T/qs"; cd "$T/qs"; cp "$MESH" tools/mesh.py; bad=0
for s_ in medium material response; do python3 tools/mesh.py spaces define $s_ "A space of the demo." > /dev/null; done; for l_ in amount speed; do python3 tools/mesh.py spaces level response $l_ "how the film binds: $l_" > /dev/null; done
cp sources/P001-*/P001-004-*.md "$T/s4.md"; line() { cp "$T/s4.md" sources/P001-*/P001-004-*.md; ed2 "sources/P001-*/P001-004-*.md" "- space_map:: medium -> response — manipulates; difference = 4.2 ± 0.3 to 1.3 ± 0.2; over 3 films; heating the water from 25 to 45 °C against analyte bound" "- space_map:: $1"; ck "$2"; }
for l_ in "medium -> response — decodes; R2 = 0.8; over 12 films; capacity computed from temperature" "material -> response — preserves distances; rho = -0.4; over 1,200 pairs of films; thickness against capacity" \
  "material / none -> response — correlates; r = 0.7; over 9 films; x" "material -> response / amount — correlates; r = 0.7, P < 0.01; over 9 films; thickness; against capacity" "medium -> response — manipulates; fold change = 3.2; over not stated; heating" "medium -> response — none found; P > 0.05; over 4 films; heating" "response / speed -> response / amount — correlates; r = 0.2; over 9 films; rate against capacity"; do
  line "$l_" y.txt; case "$l_" in *none\ -\>*) has y.txt "ERROR P001-004"; has y.txt "'none' is not a level of the material space (it has none)";; *) grep -q "^check: 0 errors, 0 warnings" y.txt || { echo "not taken: $l_"; cat y.txt; bad=1; };; esac; done
python3 tools/mesh.py spaces map response response > y2.txt; grep -q "^| response / speed | response / amount | r | 0.2 | 9 films | rate against capacity | " y2.txt && python3 tools/mesh.py spaces grid | grep -q "^- response, between its levels: 1 measured relation (correlates 1)$" || { cat y2.txt; bad=1; }
no() { line "$1" y.txt; grep -q "^ERROR P001-004: 'space_map:: " y.txt && grep "^ERROR P001-004" y.txt | grep -qF -- "$2" || { echo "not refused: $1"; cat y.txt; bad=1; }; }
no "medium -> response — leads to; r = 0.5; over 3 films; heating" "its kind 'leads to' is not one of decodes, preserves distances, correlates, manipulates, none found"
for x in "over 3 films; heating" "strong; over 3 films; heating" "r = high; over 3 films; heating" "= 0.5; over 3 films; heating"; do no "medium -> response — correlates; $x" "after the kind comes a statistic with its value"; done
no "medium -> response — correlates" "after the kind comes a statistic with its value"
for x in "heating" "over films; heating" "over 3; heating" "P = 0.01; over 3 films; heating"; do no "medium -> response — correlates; r = 0.5; $x" "after the statistic comes 'over <number> <items>', or 'over not stated'"; done
no "medium -> response — correlates; r = 0.5; over 3 films" "after the over clause it says what was related"; no "elsewhere -> response — correlates; r = 0.5; over 3 films; heating" "'elsewhere' is not a space this vault names"; no "medium -> response / colour — correlates; r = 0.5; over 3 films; heating" "'colour' is not a level of the response space"
no "elsewhere -> response — causes; 4.2 to 1.3; heating" "'elsewhere' is not a space this vault names"
while IFS="|" read -r o k; do line "medium -> response — $o; 4.2 to 1.3 (n = 3); heating" y.txt; grep -q "^check: 0 errors, 1 warning" y.txt && grep "^warn  P001-004: " y.txt | grep -qF "older form of space_map:: ('$o' is most likely '$k')" || { echo "older form: $o"; cat y.txt; bad=1; }
  python3 tools/mesh.py spaces map > y3.txt; grep -A4 "^### $k ([12])$" y3.txt | grep -qF "| medium | response | older form ($o) | 4.2 to 1.3 (n = 3) | not given apart | heating | Smith & Jones (2021) P001 | P001-004 |" && grep -q "^1 line in the older form of space_map::" y3.txt || { echo "older form in spaces map: $o"; cat y3.txt; bad=1; }; done <<'OLD'
predicts|decodes
similar to|preserves distances
causes|manipulates
no relation found|none found
OLD
[ $bad = 0 ] && pass "each kind of space_map parses, an untyped line is an error and an older one a warning with its kind" || fail "the typed form of space_map"
line "medium -> response — decodes; R2 = 0.8; over 12 films; capacity computed from temperature" y.txt; ed2 "sources/P003-*/P003-040-*.md" "- space_geometry:: medium —" "- space_map:: medium -> response — predicts; within 0.3; the line against our films
- space_geometry:: medium —"
python3 tools/mesh.py spaces map > y4.txt; python3 tools/mesh.py spaces set temperature medium > /dev/null; python3 tools/mesh.py spaces set binding-capacity response > /dev/null; python3 tools/mesh.py spaces grid > y6.txt
grep -q "^| from -> to | decodes | preserves distances | correlates | manipulates | none found | all | sources |$" y4.txt && grep -q "^| medium -> material | 0 | 0 | 0 | 1 | 0 | 1 | 1 |$" y4.txt && grep -q "^| medium -> response | 2 | 0 | 0 | 0 | 1 | 3 | 3 |$" y4.txt \
  && [ "$(sed -n '/^## medium -> response/,$p' y4.txt | grep "^### " | tr '\n' ' ')" = "### decodes (2) ### none found (1) " ] && grep -q "^- medium + response: 3 measured relations (decodes 2, none found 1); " y6.txt \
  && pass "spaces map groups the measured relations by kind, a table of pairs first, and spaces grid counts them by kind" || { cat y4.txt y6.txt; fail "spaces map by kind"; }
# 2.3.7: the typed form of space_geometry::, each property and each way a line can fail it, and the bound on a dimension
rm -rf "$T/qg"; cp -r "$ROOT/demo-vault" "$T/qg"; cd "$T/qg"; cp "$MESH" tools/mesh.py; bad=0
for s_ in medium material response; do python3 tools/mesh.py spaces define $s_ "A space of the demo." > /dev/null; done; python3 tools/mesh.py spaces level response amount "how much the film binds" > /dev/null
cp sources/P003-*/P003-040-*.md "$T/s40.md"; geo() { cp "$T/s40.md" sources/P003-*/P003-040-*.md; ed2 "sources/P003-*/P003-040-*.md" "- space_geometry:: medium — dimension = 1; estimator not stated; over 2 temperatures" "- space_geometry:: $1"; ck "$2"; }
while IFS= read -r l_; do geo "$l_" y.txt; grep -q "^check: 0 errors, 0 warnings" y.txt || { echo "not taken: $l_"; cat y.txt; bad=1; }; done <<'OK'
response — dimension = 3; estimator participation ratio; over 12 analytes x 30 films
response / amount — dimension = 8-10; estimator variance threshold (90 %); over 1,200 readings x 10 films
response — dimension = 11; estimator intrinsic dimension; over 12 analytes
material — dimension = 2.5; estimator rank; over 12 cured films × 4 sensors
response — shape = Euclidean rejected (P < 0.01); estimator topological; over 12 analytes x 30 films
response — shape = Euclidean not rejected; estimator embedding fit; over 12 analytes
response — shape = hyperbolic fits (radius 6.1); estimator embedding fit; over 12 analytes x 30 films
response — shape = spherical fits; estimator not stated; over 12 analytes
response — sparseness = 0.35; estimator lifetime; over 12 analytes x 30 films
response — clustering = 4; estimator cluster count; over 12 analytes
response — sparseness = 35 %; estimator population; over 12 analytes x 30 films
response — sparseness = 9.5%; estimator population; over 12 analytes x 30 films
response — sparseness = 3-15 %; estimator population; over 12 analytes x 30 films
response — sparseness = 0.1 to 0.3; estimator lifetime; over 12 analytes x 30 films
response — sparseness = < 5 %; estimator population; over 12 analytes x 30 films
response — clustering = about 0.4; estimator silhouette or index; over 12 analytes
response — dimension = ≥ 3; estimator rank; over 12 analytes x 30 films
response — dimension = < 20; estimator rank; over 12 analytes x 30 films
response — clustering = -0.1; estimator silhouette or index; over 12 analytes x 30 films
OK
nog() { geo "$1" y.txt; grep "^ERROR P003-040: 'space_geometry:: " y.txt | grep -qF -- "$2" || { echo "not refused: $1"; cat y.txt; bad=1; }; }
nog "response — colour = 3; estimator rank; over 12 analytes" "its property 'colour' is not one of dimension, shape, sparseness, clustering"
nog "response — curvature = 3; estimator topological; over 12 analytes" "its property 'curvature' is not one of"
nog "response — dimension = 3; estimator lifetime; over 12 analytes" "its estimator 'lifetime' is not one of those for dimension: participation ratio, variance threshold, intrinsic dimension, embedding fit, rank, topological, not stated"
nog "response — shape = hyperbolic fits; estimator rank; over 12 analytes" "its estimator 'rank' is not one of those for shape"; nog "response — sparseness = 0.3; estimator population (90 %); over 12 analytes" "is not one of those for sparseness"
nog "response — dimension = low; estimator rank; over 12 analytes" "the value of dimension is a number or a range (8-10), not 'low'"; nog "response — shape = 3; estimator topological; over 12 analytes" "the value of shape is one of Euclidean rejected"
nog "response — sparseness = Euclidean rejected; estimator lifetime; over 12 analytes" "the value of sparseness is a number"; nog "response — clustering = tight; estimator not stated; over 12 analytes" "the value of clustering is a number"
for x in "2 films per analyte" "35 % of films" "nearly 0.3"; do nog "response — sparseness = $x; estimator population; over 12 analytes" "the value of sparseness is a number, a percentage or a range of either (3-15 %), not '$x'"; done; nog "response — dimension = 80 %; estimator rank; over 12 analytes" "the value of dimension is a number or a range"
nog "elsewhere — dimension = 3; estimator rank; over 12 analytes" "'elsewhere' is not a space this vault names"; nog "response / colour — dimension = 3; estimator rank; over 12 analytes" "'colour' is not a level of the response space"
nog "response — dimension; estimator rank; over 12 analytes" "it gives no value"
for x in "over 12 analytes" "estimator rank" "estimator rank; over 12 analytes; and more"; do nog "response — dimension = 3; $x" "after the value come '; estimator <estimator>"; done
for x in "analytes" "12" "not stated" "12 analytes x films" "12 analytes x" "12 analytes in warm water"; do nog "response — dimension = 3; estimator rank; over $x" "its over clause reads 'over <number> <items> x <number> <units>'"; done
[ $bad = 0 ] && pass "each property of space_geometry parses, a line outside the form is an error and an older one a warning" || fail "the typed form of space_geometry"
bad=0; while IFS="|" read -r o w; do geo "medium — $o = 0.3 or so; method chosen by eye; over the whole set" y.txt; grep -q "^check: 0 errors, 1 warning" y.txt && grep "^warn  P003-040: " y.txt | grep -qF "older form of space_geometry:: ('$o' $w)" || { echo "older form: $o"; cat y.txt; bad=1; }
  python3 tools/mesh.py spaces geometry > y3.txt; grep -qF "| 0.3 or so | chosen by eye | the whole set | not said | own (2026) P003 | P003-040 | older form ($o) |" y3.txt && grep -q "^1 line in the older form of space_geometry::" y3.txt && grep -q "^| medium | 0 | 0 | 0 | 0 | 1 | - | 0 | 1 |$" y3.txt && grep -q "^No measured property is recorded of: medium (older form only), material, response\.$" y3.txt || { cat y3.txt; bad=1; }; done <<'OLD'
dimension|is most likely 'dimension'
curvature|is most likely 'shape'
clustering|is most likely 'clustering'
sparseness|is most likely 'sparseness'
distance measure|has no typed property
OLD
[ $bad = 0 ] && pass "an older free-text line of space_geometry is a warning, and spaces geometry shows it, marked" || fail "the older form of space_geometry"
bad=0; for l_ in "dimension = 3|participation ratio" "shape = hyperbolic fits|topological" "sparseness = 3-15 %|population"; do p_="${l_%%|*}"; e_="${l_##*|}"; for w_ in estimator method; do
  geo "response — $p_; $w_ $e_; over 12 analytes x 30 films" y.txt; python3 tools/mesh.py spaces geometry > y3.txt; [ $w_ = estimator ] && n_=0 || n_=1
  grep -q "^check: 0 errors, $n_ warning" y.txt && [ "$(grep -c "older form of space_geometry::" y.txt)" = $n_ ] && grep -qF "| ${p_#* = } | $e_ | 12 analytes x 30 films |" y3.txt || { echo "spelling $w_: $p_"; cat y.txt y3.txt; bad=1; }; done; done
cp "$T/s40.md" sources/P003-*/P003-040-*.md; ed2 "sources/P001-*/P001-004-*.md" "difference = 4.2 ± 0.3 to 1.3 ± 0.2;" "difference = 4.1 to 2.6 nmol per g;"; ck y.txt; grep -q "^check: 0 errors, 0 warnings" y.txt || { cat y.txt; bad=1; }
for f_ in "$ADDP" "$ROOT/skills/brain-mesh/FORMATS.md"; do grep -q "nothing is computed\*\*" "$f_" && grep -q "difference = 4.1 to 2.6 nmol per g" "$f_" || bad=1; done
[ $bad = 0 ] && pass "the estimator is read under estimator and under the older word method, and a difference of two printed values is taken" || fail "the spellings of the estimator, and a difference of two printed values"
bad=0; while IFS="|" read -r l_ w; do geo "response — $l_" y.txt; grep -q "^check: 0 errors, 1 warning" y.txt && grep "^warn  P003-040: " y.txt | grep -qF -- "$w: check the estimate, the counts or the estimator" || { echo "no bound: $l_"; cat y.txt; bad=1; }; done <<'OVER'
dimension = 5; estimator participation ratio; over 4 analytes x 30 films|dimension 5 over 4 items x 30 units cannot exceed 3
dimension = 6-8; estimator variance threshold (90 %); over 40 analytes x 7 films|dimension 6-8 over 40 items x 7 units cannot exceed 7
dimension = 12; estimator embedding fit; over 12 analytes|dimension 12 over 12 items cannot exceed 11
dimension = > 11; estimator embedding fit; over 12 analytes|dimension > 11 over 12 items cannot exceed 11
OVER
for l_ in "dimension = 3; estimator participation ratio; over 4 analytes x 30 films" "dimension = 6-7; estimator variance threshold; over 40 analytes x 7 films" "clustering = 5; estimator cluster count; over 4 analytes x 3 films"; do geo "response — $l_" y.txt; grep -q "cannot exceed" y.txt && { echo "bound where none is broken: $l_"; bad=1; }; done
[ $bad = 0 ] && pass "a dimension larger than its data can hold is warned of with the bound, one within it is not" || fail "the bound on a dimension"
geo "response — dimension = 5; estimator participation ratio; over 4 analytes x 30 films" y.txt
ed2 "sources/P001-*/P001-004-*.md" "- measured_in:: response —" "- space_geometry:: response / amount — dimension = 2-3; estimator rank; over 12 analytes x 30 films
- measured_in:: response —"
ed2 "sources/P001-*/P001-005-*.md" "- measured_in:: material —" "- space_geometry:: material — shape = Euclidean rejected (P < 0.01); estimator topological; over 9 films
- measured_in:: material —"
python3 tools/mesh.py spaces geometry > g1.txt; python3 tools/mesh.py spaces grid > g2.txt; python3 tools/mesh.py spaces geometry material > g3.txt
grep -q "^| space | dimension | shape | sparseness | clustering | older form | range of dimension | over the bound | sources |$" g1.txt && grep -q "^| material | 0 | 1 | 0 | 0 | 0 | - | 0 | 1 |$" g1.txt && grep -q "^| response | 2 | 0 | 0 | 0 | 0 | 2 to 3 | 1 | 2 |$" g1.txt \
  && [ "$(grep "^##" g1.txt | tr '\n' ' ')" = "## Spaces by property ## material ### shape (1) ## response ### dimension (2) " ] && grep -q "^| 5 | participation ratio | 4 analytes x 30 films | not said | own (2026) P003 | P003-040 | OVER THE BOUND: at most 3 |$" g1.txt && grep -q "^| 2-3 | rank | 12 analytes x 30 films | amount | Smith & Jones (2021) P001 | P001-004 | - |$" g1.txt \
  && grep -q "^1 dimension over the bound" g1.txt && grep -q "^No measured property is recorded of: medium\.$" g1.txt && ! grep -q "response" g3.txt && grep -q "^  measured properties (space_geometry:: lines): dimension 2 (\`mesh.py spaces geometry response\`)$" g2.txt && grep -q "lines): shape 1 (" g2.txt \
  && pass "spaces geometry prints a table of spaces by property and flags the dimension over the bound; spaces grid counts the lines by property" || { cat g1.txt; grep "measured properties" g2.txt; fail "spaces geometry by property"; }
# the signal miners read none of them: with every line taken off, routes, discover and gaps say the same
rm -rf "$T/qn4" "$T/qn5"; cp -r "$T/qn3" "$T/qn4"; cp -r "$T/qn3" "$T/qn5"
for v in qn4 qn5; do find "$T/$v/sources" -name "P0*.md" -exec sed -i '/^- space_map:: medium -> response — leads/d' {} +; done
find "$T/qn5/sources" -name "P0*.md" -exec sed -i '/^- \(n\|panel\|test_kind\|tested\|measured_in\|space_map\|space_geometry\|parameter\|fitted_on\|tested_on\):: /d' {} +
sed -i 's/^- measured_in:: response \/ amount — analyte bound by the film$/- measured_in:: response — analyte bound, in [[acetonitrile]] and [[swelling]]/' "$T"/qn4/sources/P001-*/P001-004-*.md
same=1; for cmd in "routes" "discover" "gaps" "gaps --ranked"; do   # 2.3.1: `spaces` is left out, since it now counts the cards that measure in each space
  (cd "$T/qn4"; python3 tools/mesh.py $cmd > "$T/a.txt" 2>&1 || true); (cd "$T/qn5"; python3 tools/mesh.py $cmd > "$T/b.txt" 2>&1 || true); cmp -s "$T/a.txt" "$T/b.txt" || { echo "differs: $cmd"; diff "$T/a.txt" "$T/b.txt" | head; same=0; }; done
[ $same = 1 ] && pass "no signal miner reads a line recorded at reading time or an optional one" || fail "no signal miner reads a line recorded at reading time or an optional one"
# 2.3.1: what is measured in a space, beside what mentions it
cd "$T/qn4"; for i in 1 2; do python3 tools/mesh.py spaces level response $([ $i = 1 ] && echo speed || echo selectivity) "how the film binds, part $i" > /dev/null; done
sed -i '/^- measured_in:: response \/ speed/d' sources/P001-*/P001-004-*.md
find sources -name "P00[12]-*.md" -exec sed -i 's/^- measured_in:: response — analyte bound.*$/- measured_in:: response \/ amount — analyte bound by the film/' {} +
python3 tools/mesh.py spaces measured > w1.txt; python3 tools/mesh.py spaces measured response > w2.txt; python3 tools/mesh.py spaces measured response amount --limit 2 > w3.txt; python3 tools/mesh.py spaces measured --unmeasured > w4.txt; python3 tools/mesh.py spaces > w5.txt; python3 tools/mesh.py health > w6.txt
head -1 w1.txt | grep -q "^A card touches a space when .* measures in a space when" && [ "$(grep "^| m\|^| r" w1.txt | cut -d'|' -f2 | tr -d ' \n')" = "mediummaterialresponse" ] && grep -Eq "^\| response \| [0-9]+ \| 9 \| 3 \| [0-9]+% \|$" w1.txt && grep -Eq "^\| medium \| [0-9]+ \| 0 \| 0 \| 0% \|$" w1.txt \
  && grep -q "^- response: amount 4; speed 0; selectivity 0; no level said 5$" w1.txt && grep -q "^- material: no level said 1$" w1.txt && grep -q "^1 measured_in:: line left out as malformed or misplaced" w1.txt \
  && pass "spaces measured counts the cards that touch each space and those that measure in it, by level" || { cat w1.txt; fail "spaces measured counts"; }
grep -q "^# Measured in response: 9 cards from 3 sources$" w2.txt && [ "$(grep -c "^## " w2.txt)" = 3 ] && grep -q "^- P001-004 \[observation\] analyte bound by the film (level amount) · " w2.txt && ! grep -q "P001-005" w2.txt \
  && grep -q "^# Measured in response / amount: 4 cards from 2 sources$" w3.txt && [ "$(grep -c "^- P" w3.txt)" = 2 ] && grep -q "^… and 2 more" w3.txt \
  && ! python3 tools/mesh.py spaces measured nosuch > /dev/null 2>&1 && ! python3 tools/mesh.py spaces measured response nosuch > /dev/null 2>&1 && ! python3 tools/mesh.py spaces measured response --limit none > /dev/null 2>&1 \
  && pass "spaces measured <space> [<level>] lists the measuring cards by source with their quantity, up to the limit" || { cat w2.txt w3.txt; fail "spaces measured <space>"; }
grep -q "^- response: speed, selectivity (5 cards measure in response with no level said)$" w4.txt && grep -A2 "^## Spaces in which no card measures anything" w4.txt | grep -Eq "^- medium: [0-9]+ cards touch it$" && grep -A1 "^## Spaces that 10 or more cards touch" w4.txt | grep -q "^None\.$" \
  && grep -q "cards of this space alone  cards measuring in it$" w5.txt && grep -Eq "^response .* 9$" w5.txt && grep -q "^  observation and model cards with no measured_in:: line: 0 of 11 " w6.txt \
  && pass "spaces measured --unmeasured names what no card measures; spaces and health carry the counts" || { cat w4.txt w5.txt; grep measured_in w6.txt; fail "spaces measured --unmeasured"; }
# most measuring lines gone: a space many cards touch and few measure in; then none at all
find sources -name "P00[12]-*.md" -exec sed -i '/^- measured_in:: /d' {} +; find sources -name "P003-00[1-3]-*.md" -exec sed -i '/^- measured_in:: /d' {} +; python3 tools/mesh.py spaces measured --unmeasured > w7.txt; python3 tools/mesh.py health > w8.txt
(cd "$T/qn5"; python3 tools/mesh.py spaces measured; python3 tools/mesh.py spaces measured response) > w9.txt; (cd "$T/qn5"; python3 tools/mesh.py spaces) > w10.txt
grep -A1 "^## Spaces that 10 or more cards touch" w7.txt | grep -Eq "^- response: 2 of the [0-9]+ cards that touch it measure in it \([0-9]+%\)$" && grep -q "^9 observation or model cards have no measured_in:: line" w7.txt && grep -q "^  observation and model cards with no measured_in:: line: 9 of 11 " w8.txt \
  && [ "$(wc -l < w9.txt)" = 2 ] && [ "$(grep -c "^No observation or model card says which space" w9.txt)" = 2 ] && ! grep -q "measuring in it" w10.txt \
  && pass "spaces measured says where few cards measure, and stops at one line where no card carries the line" || { cat w7.txt w9.txt w10.txt; fail "spaces measured, few and none"; }
# 2.3.1: answer takes any DOI, and a line can be taken back
rm -rf "$T/qa"; cp -r "$ROOT/demo-vault" "$T/qa"; cd "$T/qa"; cp "$MESH" tools/mesh.py; g=$(ls gaps/G002-*.md); cp "$g" "$T/g2.md"; bad=0
D1="10.1000/0092-8674(93)90422-M"; D2="10.1000/(SICI)1097(1998)43:3<305::AID-FILM11>3.0.CO;2-J"; D3="10.1000.10/film[2].7"
for d in "$D1" "$D2" "$D3"; do l=$(echo "$d" | tr 'A-Z' 'a-z'); python3 tools/mesh.py answer G002 outside "$d" "Reports film thickness." > u1.txt || bad=1; grep -qF -- "- answered_outside:: $l — Reports film thickness." "$g" && grep -qF "answered outside the brain ($l)" u1.txt || bad=1
  python3 tools/mesh.py answer G002 undo outside "https://doi.org/$d" > u2.txt || bad=1; cmp -s "$g" "$T/g2.md" && grep -qF "G002: taken off: answered_outside:: $l — Reports" u2.txt && grep -q "^  standing: open" u2.txt || bad=1; done
for d in "11.1000/x" "10.1000" "10.1000/" "10.1000/a b"; do python3 tools/mesh.py answer G002 outside "$d" "Reports." > /dev/null 2>&1 && { echo "taken: $d"; bad=1; }; done; cmp -s "$g" "$T/g2.md" || bad=1
python3 - <<'PY' || bad=1
import sys; sys.path.insert(0, "tools"); import mesh
assert mesh.dois_in("found (10.1000/a(1)2), [10.1000/b](https://doi.org/10.1000/b); 10.1000/c;10.1000/d, <10.1000/e>. An answer.") == ["10.1000/a(1)2", "10.1000/b", "10.1000/c", "10.1000/d", "10.1000/e"], mesh.dois_in("found (10.1000/a(1)2), [10.1000/b](https://doi.org/10.1000/b); 10.1000/c;10.1000/d, <10.1000/e>. An answer.")
PY
[ $bad = 0 ] && pass "answer outside takes a DOI with brackets, colons, semicolons or angle brackets, and refuses what is not a DOI" || { cat u1.txt u2.txt; diff "$g" "$T/g2.md"; fail "answer outside with an old DOI"; }
python3 tools/mesh.py answer G002 by P003-003 "capacity recovers" > /dev/null; python3 tools/mesh.py answer G002 outside "$D1" "Reports thickness." > /dev/null; python3 tools/mesh.py answer G002 open "above 45 degrees" > /dev/null; cp "$g" "$T/g3.md"; bad=0
python3 tools/mesh.py answer G002 undo by P003-003 --dry-run > u3.txt; cmp -s "$g" "$T/g3.md" && grep -q "^-- answered_by:: " u3.txt || bad=1
BRAIN_MESH_READ_ONLY=1 python3 tools/mesh.py answer G002 undo open > u4.txt 2>&1 && bad=1; grep -q "refused: this session is read-only" u4.txt && cmp -s "$g" "$T/g3.md" || bad=1
for x in "by P001-003" "outside 10.1000/other" "by" "nosuch"; do python3 tools/mesh.py answer G002 undo $x > u5.txt 2>&1 && bad=1; done; python3 tools/mesh.py answer G002 undo by P001-003 > u5.txt 2>&1 || true; grep -q "G002 has no answered_by:: line for P001-003; nothing is taken off" u5.txt && cmp -s "$g" "$T/g3.md" || bad=1
python3 tools/mesh.py answer G002 undo by P003-003 > u6.txt || bad=1; grep -v "^- answered_by:: " "$T/g3.md" | cmp -s - "$g" || bad=1
python3 tools/mesh.py answer G002 open "another part" > /dev/null; python3 tools/mesh.py answer G002 undo open > u7.txt 2>&1 && bad=1; grep -q "has 2 such lines" u7.txt || bad=1; python3 tools/mesh.py answer G002 undo open "another part" > /dev/null || bad=1
python3 tools/mesh.py answer G002 undo open > /dev/null || bad=1; python3 tools/mesh.py answer G002 undo open > /dev/null 2>&1 && bad=1; python3 tools/mesh.py answer G002 undo outside "$D1" > /dev/null || bad=1; cmp -s "$g" "$T/g2.md" || bad=1
[ $bad = 0 ] && pass "answer undo takes one line off and nothing else, and refuses where there is none" || { cat u3.txt u4.txt u5.txt u6.txt u7.txt; diff "$T/g2.md" "$g"; fail "answer undo"; }
# 2.3.4: readers' verdicts on unread works, the ranking from them, and the check they write
rm -rf "$T/cap"; cp -r "$ROOT/demo-vault" "$T/cap"; cd "$T/cap"; cp "$MESH" tools/mesh.py; mkdir -p references; bad=0; L=ledger/literature-verdicts.md
capref() { cat > "references/R093$1-doe-2021-film-work-$1.md" <<REF
---
type: reference
status: ${2:-not-held}
updated: 2026-11-23
---
# Doe (2021) Film work $1. J. Test (2021)

<!--AUTO:START-->
<!--AUTO:END-->

## Abstract

A film was heated in study $1.

## What it claims

- A film was heated in study $1 ([[swelling]])

## Notes

## Codes
- id:: R093$1
- authors:: Doe, J.
- year:: 2021
- title:: Film work $1
- journal:: J. Test
- doi:: 10.1000/film.$1
- kind:: article
- concepts:: [[swelling]]
- indexed:: 2026-11-23 — abstract from the publisher's page
- cited_by:: [[P001]] ref $1 — b0004
REF
}
for i in 1 2 3 4 5 6; do capref $i; done; capref 7 held; sed -i 's/^- id:: R0937$/- id:: R0937\n- held:: [[P002]]/' references/R0937-*.md
python3 tools/mesh.py contradictions propose P001-004 P002-003 --grade conflict "Capacity at 45 degC is 1.3 in one study and 3.7 in another" --by "reader A" > /dev/null
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt || { grep "^ERROR" b.txt; fail "2.3.4 build"; }
python3 tools/mesh.py sync --no-push > sy0.txt 2>&1 || true; python3 tools/mesh.py health > h0.txt; ! grep -q "^Capture:" h0.txt && ! grep -q "^Capture:" sy0.txt && python3 tools/mesh.py capture | grep -q "^Works with a verdict: 0\." || bad=1
J="python3 tools/mesh.py literature judge"
$J K001 R0931 contradicts "no fall was seen" --by "reader A" --independent yes --dry-run > j0.txt || bad=1; [ ! -e $L ] && grep -q "| K001 | R0931 | contradicts | yes | reader A | cited | no fall was seen$" j0.txt || bad=1
$J K001 R0931 contradicts "no fall was seen" --by "reader A" --independent yes > j1.txt || bad=1; $J K001 https://doi.org/10.1000/FILM.1 contradicts "no fall was seen" --by "reader A" > j2.txt || bad=1; grep -q "already recorded" j2.txt && [ "$(grep -c "^- 20" $L)" = 1 ] || bad=1
$J K001 10.1000/new.9 same topic only "films in another setting" --by "reader A" > /dev/null || bad=1; grep -q "| K001 | 10.1000/new.9 | same topic only | unknown | reader A | open | films in another setting$" $L || bad=1
cp $L "$T/l1.md"; no() { "$@" > j3.txt 2>&1 && { echo "taken: $*"; bad=1; }; cmp -s $L "$T/l1.md" || { echo "written: $*"; bad=1; }; }
no $J K001 R0931 refutes "x" --by B; no $J K001 R0931 scope "x" --by B; no $J K001 R0999 supports "x" --by B; no $J P001-003 R0931 supports "x" --by B; no $J K001 R0931 supports "x"; no $J K001 R0931 supports "x" --by B --pool web; no $J K001 R0931 supports "x" --by B --independent maybe; no $J V001 R0931 sides with P001-003 "x" --by B; no $J K001 film supports "x" --by B
BRAIN_MESH_READ_ONLY=1 no $J K001 R0932 supports "x" --by B; grep -q "refused: this session is read-only" j3.txt || bad=1
[ $bad = 0 ] && pass "literature judge records one verdict by reference card or DOI, and refuses what is not one" || { cat j0.txt j1.txt j2.txt j3.txt $L; fail "literature judge"; }
rm $L; cat > "$T/r1.md" <<'TABLE'
What reader A found, by card.

| synthesis card | its claim | work | verdict | the abstract's words | what should change |
|---|---|---|---|---|---|
| K001 | capacity falls | R0931 Doe 2021 | Disagrees | "QUOTED a | b" | the fall is smaller |
G002 | thickness unmeasured | doi:10.1000/film.2 | **answers** | "QUOTED" | thickness was measured
| [[V001\|V001]] | two capacities | R0933 | agrees with [[P001-004-capacity-1-3-at-45c-water\|P001-004]] | "QUOTED" | capacity was low |
| V001 | two capacities | 10.1000/new.1 | adds a third result | "QUOTED" | capacity was in between |
| K001 | capacity falls | R0934 | perhaps | "QUOTED" | unclear |
TABLE
cat > "$T/r2.md" <<'TABLE'
synthesis card | its claim | work | verdict | independent? | the abstract's words | what should change
K001 | capacity falls | R0931 | narrows | no | "QUOTED" | same films, a smaller fall
| H001 | swelling | R0932 | agrees | yes, another group | "QUOTED" | the film swells |
TABLE
$J --from "$T/r1.md" --by "reader A" --pool forward > i1.txt || bad=1; $J --from "$T/r2.md" --by "reader B" > i2.txt || bad=1; cp $L "$T/l2.md"; $J --from "$T/r1.md" --by "reader A" > i3.txt || bad=1
grep -q ": 5 rows read; 4 recorded; 0 already recorded; 1 unreadable:$" i1.txt && grep -q "^  line 9: 'perhaps' is not a verdict" i1.txt && grep -q ": 2 rows read; 2 recorded; 0 already recorded; 0 unreadable\.$" i2.txt && grep -q ": 5 rows read; 0 recorded; 4 already recorded; 1 unreadable:$" i3.txt && cmp -s $L "$T/l2.md" || bad=1
! grep -q "QUOTED" $L && [ "$(grep "^- 20" $L | cut -d'|' -f2-)" = " K001 | R0931 | narrows | unknown | reader A | forward | the fall is smaller
 G002 | R0932 | answers | unknown | reader A | forward | thickness was measured
 V001 | R0933 | sides with P001-004 | unknown | reader A | forward | capacity was low
 V001 | 10.1000/new.1 | third result | unknown | reader A | forward | capacity was in between
 K001 | R0931 | narrows | no | reader B | cited | same films, a smaller fall
 H001 | R0932 | supports | yes | reader B | cited | the film swells" ] || bad=1
[ $bad = 0 ] && pass "literature judge --from reads both table shapes, maps the readers' words, keeps no quotation and records nothing twice" || { cat i1.txt i2.txt i3.txt $L; fail "literature judge --from"; }
cat > "$T/r3.md" <<'TABLE'
| synthesis card | its claim | work | verdict | the abstract's words | what should change |
|---|---|---|---|---|---|
| K001 | capacity falls | R0934 | supports (the first half only) | "QUOTED" | the fall is seen |
| G002 | thickness unmeasured | R0933 | answers (in part; 2021) | "QUOTED" | one thickness |
| V001 | two capacities | R0934 | third result: a capacity in between | "QUOTED" | add it |
| V001 | two capacities | R0931 | sides with P001-004 (weak) | "QUOTED" | low again |
| K001 | capacity falls | R0933 | near miss (same topic only) | "QUOTED" | nothing |
| K001 | capacity falls | R0932 | supports the premise | "QUOTED" | unclear |
TABLE
bad=0; $J --from "$T/r3.md" --by "reader C" --dry-run > i4.txt || bad=1
grep -q ": 6 rows read; 5 recorded; 0 already recorded; 1 unreadable:$" i4.txt && grep -q "^  line 8: 'supports the premise' is not a verdict" i4.txt || bad=1
[ $bad = 0 ] && pass "literature judge --from reads a verdict the reader qualified (a bracket, a colon, in part) and refuses loose words after one" || { cat i4.txt; fail "literature judge --from, qualified verdicts"; }
# the ranking: a ledger written line by line, so that each rule has its own work
led() { printf '# Verdicts\n\n' > $L; while IFS= read -r l; do echo "- 2026-12-20 | $l" >> $L; done; }; sc() { grep -E "^[0-9.]+  (R|10)" "$1" | sed 's/^\([0-9.]*\)  \([^ ]*\) .*/\2=\1/' | tr '\n' ' '; }
led <<'LEDGER'
K001 | R0931 | contradicts | yes | reader A | cited | no fall
G002 | R0931 | narrows | yes | reader A | cited | thickness in part
K001 | R0932 | narrows | yes | reader A | cited | a smaller fall
K001 | R0932 | same topic only | yes | reader B | cited | nothing on it
G002 | R0933 | answers | no | reader A | cited | thickness measured
K001 | R0934 | supports | yes | reader A | cited | it falls
H001 | R0935 | contradicts | yes | reader A | cited | it does not return
H001 | R0935 | contradicts | yes | reader B | cited | no return on cooling
V001 | R0936 | scope | unknown | reader A | cited | other films
K001 | R0937 | contradicts | yes | reader A | cited | held already
G002 | 10.1000/new.1 | same topic only | unknown | reader A | open | another film
LEDGER
python3 tools/mesh.py capture > c1.txt; python3 tools/mesh.py capture --all > c2.txt; python3 tools/mesh.py capture --top 2 > c3.txt
[ "$(sc c1.txt)" = "R0931=5 R0935=3 R0932=2 R0936=2 R0933=1.5 " ] && head -1 c1.txt | grep -q "^Works with a verdict: 8\. Contradict or answer a card: 4\. Of those, neither held nor queued: 3\.$" && [ "$(sc c2.txt)" = "R0931=5 R0935=3 R0932=2 R0936=2 R0933=1.5 10.1000/new.1=0 R0934=0 " ] && [ "$(sc c3.txt)" = "R0931=5 R0935=3 " ] && grep -q "^… 3 more" c3.txt \
  && grep -A2 "^5  R0931 Film work 1 (2021) doi:10.1000/film.1$" c1.txt | grep -q "^   K001 contradicts: no fall$" && ! grep -q "R0937" c2.txt \
  && pass "capture ranks the unread works by what reading them would change" || { cat c1.txt c2.txt c3.txt; fail "capture ranking"; }
grep -q "^   K001 narrows, same topic only \[readers differ\] — narrows (reader A): a smaller fall; same topic only (reader B): nothing on it$" c1.txt && grep -q "^   H001 contradicts \[two readers\] — " c1.txt && grep -q "^   G002 answers \[not independent\]: thickness measured$" c1.txt && ! grep "two readers" c1.txt | grep -q "K001" \
  && pass "capture counts readers who differ once at the heavier verdict, marks two who agree, and halves a result that is not independent" || { cat c1.txt; fail "capture marks"; }
K=$(ls findings/K001-*.md); G=$(ls gaps/G002-*.md); cp "$K" "$T/k1.md"; cp "$G" "$T/g2.md"; cp MESH.json "$T/m1.json"
sed -i 's/^status: probable$/status: single-source/' "$K"; python3 tools/mesh.py capture > c4.txt; cp "$T/k1.md" "$K"; sed -i 's/^status: confirmed$/status: confirmed\npriority: high/' "$G"; python3 tools/mesh.py capture > c5.txt; sed -i 's/^priority: high$/priority: low/' "$G"; python3 tools/mesh.py capture > c6.txt; sed -i 's/^- id:: G002$/- id:: G002\n- retired:: no longer asked/' "$G"; python3 tools/mesh.py capture > c7.txt; cp "$T/g2.md" "$G"
sed -i 's/^ "schema": 1,/ "schema": 1,\n "capture_weights": {"contradicts": 10, "scope": "x"},/' MESH.json; python3 tools/mesh.py capture > c8.txt; cp "$T/m1.json" MESH.json
sc c4.txt | grep -q "R0934=1 " && sc c5.txt | grep -q "^R0931=7 R0933=3 R0935=3 " && sc c6.txt | grep -q "^R0931=4 .*R0933=0.75 " && sc c7.txt | grep -q "^R0931=3 " && ! sc c7.txt | grep -q R0933 && sc c8.txt | grep -q "^R0931=12 R0935=10 .*R0936=2 " \
  && pass "support counts only for a finding one source holds; priority, retirement and MESH.json capture_weights change the ranking" || { cat c4.txt c5.txt c6.txt c7.txt c8.txt; fail "capture weights"; }
python3 tools/mesh.py capture G002 > f1.txt; python3 tools/mesh.py capture --kind hypothesis contradiction > f2.txt; python3 tools/mesh.py capture K001 --kind gap > f3.txt; bad=0
[ "$(sc f1.txt)" = "R0931=2 R0933=1.5 " ] && ! grep -q "^   K001" f1.txt && [ "$(sc f2.txt)" = "R0935=3 R0936=2 " ] && [ "$(sc f3.txt)" = "R0931=5 R0932=2 R0933=1.5 " ] || bad=1
for x in "P001" "--kind film" "--kind" "--top 0" "--nosuch" "plan" "plan P001" "status K001"; do python3 tools/mesh.py capture $x > f4.txt 2>&1 && { echo "taken: $x"; bad=1; }; done
[ $bad = 0 ] && pass "capture is focused by card ids and by --kind, and only their verdicts count" || { cat f1.txt f2.txt f3.txt; fail "capture focus"; }
python3 tools/mesh.py capture status > s1.txt; grep -q "^| K001 | normal | never | never | never | 1 | 0 | 1 | " s1.txt && grep -q "^| G002 | normal | never | never | 2026-11-20 | 0 | 1 | 1 | " s1.txt && ! grep -q "^| G001 " s1.txt && pass "capture status shows each open card's pools and the unread works that would move it" || { cat s1.txt; fail "capture status"; }
cp $L "$T/l3.md"; cat references/*.md > "$T/refs0"; python3 tools/mesh.py capture --apply --top 2 --dry-run > a0.txt; cat references/*.md | cmp -s - "$T/refs0" || bad=1; BRAIN_MESH_READ_ONLY=1 python3 tools/mesh.py capture --apply > a1.txt 2>&1 && bad=1; grep -q "refused: this session is read-only" a1.txt || bad=1
python3 tools/mesh.py capture --apply --top 2 > a2.txt; grep -q "^- suggested_by:: [0-9-]* high capture — would test K001: contradicts; G002: narrows$" references/R0931-*.md && grep -q "^status: suggested$" references/R0935-*.md && grep -q "^status: not-held$" references/R0932-*.md || bad=1
sed -i 's/^- suggested_by:: [0-9-]* /- suggested_by:: 2026-12-01 /' references/R0931-*.md; cat references/*.md > "$T/refs1"; python3 tools/mesh.py capture --apply --top 2 > a3.txt; python3 tools/mesh.py capture --apply K001 --top 1 > a4.txt; cat references/*.md | cmp -s - "$T/refs1" && grep -q "^capture: 0 of 2 works" a3.txt || bad=1
echo "- 2026-12-21 | H001 | R0931 | answers | yes | reader A | cited | cooling tested" >> $L; python3 tools/mesh.py capture --apply --top 1 > a5.txt; [ "$(grep -c "^- suggested_by::" references/R0931-*.md)" = 2 ] || bad=1; python3 tools/mesh.py capture | grep -q "R0931 .* \[in the reading queue\]$" || bad=1
echo "- 2026-12-21 | K001 | 10.1000/new.1 | contradicts | yes | reader A | open | no fall" >> $L; BRAIN_MESH_OFFLINE=1 python3 tools/mesh.py capture --apply > a6.txt; R=$(grep -l "^- doi:: 10.1000/new.1$" references/R*.md); [ -n "$R" ] && python3 tools/mesh.py capture | grep -q "^3  $(basename "$R" | cut -c1-5) .*\[in the reading queue\]$" || bad=1
python3 tools/mesh.py queue mark R0935 skip "not now" > /dev/null; python3 tools/mesh.py capture > a7.txt; grep -q "^Left out, because the user marked them skip: R0935 " a7.txt && ! sc a7.txt | grep -q R0935 || bad=1
[ $bad = 0 ] && pass "capture --apply queues the top works with the reason their verdicts give, once, a DOI included" || { cat a0.txt a2.txt a3.txt a4.txt a5.txt a6.txt a7.txt; fail "capture --apply"; }
python3 tools/mesh.py capture plan K001 G002 H001 V001 > p1.txt; [ "$(grep -c "^- cited (\|^- forward (\|^- open (" p1.txt)" = 12 ] && [ "$(grep -c "^  next: " p1.txt)" = 12 ] && grep -q "^What would change this: A replication in water" p1.txt && grep -q "^What would close it: Ellipsometry" p1.txt && grep -q "^Predictions: If true" p1.txt && grep -q "^The card does not say\. Write its '## Ways out'" p1.txt \
  && grep -q "never searched for P001; .*verdicts recorded: none" p1.txt && grep -q "never checked; 6 works indexed; verdicts recorded: contradicts 2, narrows 1, same topic only 1, supports 1" p1.txt && [ "$(grep -A1 "^## Ready queries" p1.txt | grep -vc "^## \|^--\|^None")" = 4 ] && pass "capture plan gives what would move a card, its queries and the three pools with their next step" || { cat p1.txt; fail "capture plan"; }
bad=0; cp "$K" "$T/k2.md"; W='full read of 6 works indexed to 2026-12-20'; python3 tools/mesh.py literature record K001 --read "$W" --date 2026-12-21 --dry-run > w0.txt; cmp -s "$K" "$T/k2.md" || bad=1
python3 tools/mesh.py literature record K001 --read "$W" --date 2026-12-21 > w1.txt; grep -v "^- literature_checked:: " "$K" | cmp -s - "$T/k2.md" && grep -q "^- literature_checked:: 2026-12-21 — $W; agree \[\[R0934\]\]; disagree \[\[R0931\]\] (queued), \[\[R0932\]\] (queued), \[\[R0937\]\], \[\[$(basename "${R:-none}" | cut -c1-5)\]\] (queued); answer none$" "$K" || bad=1
python3 tools/mesh.py build > b.txt 2>&1; grep -q "check: 0 errors" b.txt || bad=1; python3 tools/mesh.py literature record K001 --read "$W" --date 2026-12-21 > w2.txt; [ "$(grep -c "^- literature_checked::" "$K")" = 1 ] || bad=1
python3 tools/mesh.py literature record --all --read "$W" --date 2026-12-21 > w3.txt; [ "$(grep -c "^- literature_checked::" "$K")" = 1 ] && grep -q "; agree none; disagree none; answer \[\[R0936\]\] (queued)$" contradictions/V001-*.md && python3 tools/mesh.py literature --against | grep -Eq "^K001 +[0-9]+ +2026-12-21 " || bad=1
for x in "K001" "--read x" "K001 --all --read x" "K001 --read x --date 21-12-2026" "P001 --read x"; do python3 tools/mesh.py literature record $x > /dev/null 2>&1 && { echo "taken: $x"; bad=1; }; done
[ $bad = 0 ] && pass "literature record writes the check on each card once, from the verdicts, and nothing else" || { cat w0.txt w1.txt w2.txt w3.txt; diff "$T/k2.md" "$K"; fail "literature record"; }
# a merged reference card is followed; sync and health speak only while something unread would move a card
cp "$T/l3.md" $L; python3 tools/mesh.py merge R0936 R0933 > /dev/null; python3 tools/mesh.py capture | grep -q "^3.5  R0936 " || { python3 tools/mesh.py capture; fail "a verdict on a merged reference card"; }
git init -q . && git config user.email t@example.org && git config user.name t; python3 tools/mesh.py sync --no-push > sy1.txt 2>&1 || bad=1; python3 tools/mesh.py health > h1.txt
[ "$(tail -1 sy1.txt)" = 'Capture: 2 unread works contradict or answer a card (`mesh.py capture`)' ] && [ "$(tail -1 h1.txt)" = "$(tail -1 sy1.txt)" ] || bad=1
led <<'LEDGER'
K001 | R0932 | narrows | yes | reader A | cited | a smaller fall
K001 | R0937 | contradicts | yes | reader A | cited | held already
LEDGER
python3 tools/mesh.py sync --no-push > sy2.txt 2>&1 || bad=1; python3 tools/mesh.py health > h2.txt; ! grep -q "^Capture:" sy2.txt h2.txt || bad=1
[ $bad = 0 ] && pass "sync and health end with the unread works that contradict or answer a card, and say nothing when there are none" || { tail -4 sy1.txt h1.txt sy2.txt h2.txt; fail "the capture line"; }
cd "$ROOT"

# 2.3.8: concepts linked where a concept card's text names them, and the maintained list of relations to state
rm -rf "$T/il"; cp -r "$ROOT/demo-vault" "$T/il"; cd "$T/il"; cp "$MESH" tools/mesh.py; export BRAIN_MESH_NO_MARK=1
python3 - <<'PY'
def card(slug, title, aliases, body, kind="concept", more=""):
    open(f"concepts/{slug}.md", "w", encoding="utf-8").write(f"---\ntype: concept\naliases: {aliases}\nupdated: 2026-11-20\n---\n# {title}\n\n{body}\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: {slug}\n- kind:: {kind}\n{more}")
card("film-colour", "Film colour", "[]", "**Definition.** The hue of a dry film.")
card("film-stress", "Film stress", '["layer tension"]', "**Definition.** Force per area in a film.")
card("layer-strain", "Layer strain", '["layer-tension"]', "**Definition.** Relative change in length of a layer.")
card("edge-lift", "Edge lift", '["capacity of binding"]', "**Definition.** The rim of a film coming off.", more="- scan_names:: title\n")
card("coating-notes", "Coating notes", "[]", """**Definition.** Notes on FILM-THICKNESS, on film thicknesses and on Film Color.

## What is known
- Water uptake is what filmthickness shows; the QCM agrees and the qcm does not.
- Layer tension, a non-solvent and the water's pull are noted ([[P001-005]]).
- Again water, and Water.

## Relationships
- Kept as is: [[swelling|water]], `solvent`, $temperature$, $$swelling$$ and https://example.org/solvent, [see](water.md).

```
acetonitrile
```

| what | film |
|---|---|
| x | equilibration time |

## How it is measured
The capacity of binding is read by a quartz crystal microbalence after it is swelled; the time of contact is noted.""")
PY
cp concepts/coating-notes.md "$T/il0.md"; python3 tools/mesh.py interlink --dry > d1.txt; cmp -s concepts/coating-notes.md "$T/il0.md" && grep -q "coating-notes, Definition: FILM-THICKNESS → \[\[film-thickness\]\]" d1.txt && grep -q "^- 'layer tension' is a name of film-stress and layer-strain: never linked; on 1 card (coating-notes)$" d1.txt && pass "interlink --dry shows what build would link and the ambiguous names, and writes nothing" || { cat d1.txt; fail "interlink --dry"; }
python3 tools/mesh.py build > b1.txt 2>&1; N=concepts/coating-notes.md
grep -Eq "^[0-9]+ mentions of concepts linked on [0-9]+ concept cards?$" b1.txt && grep -q "^check: 0 errors" b1.txt && grep -qF "**Definition.** Notes on [[film-thickness|FILM-THICKNESS]], on film thicknesses and on [[film-colour|Film Color]]." $N \
  && grep -qF -- "the [[water|water]]'s pull are noted" $N && grep -qF -- "- Again water, and Water." $N && pass "build links the first sure mention of each concept in each section" || { cat b1.txt $N; fail "sure mentions"; }
grep -qF -- "- [[swelling|Water uptake]] is what [[film-thickness|filmthickness]] shows; the [[quartz-crystal-microbalance|QCM]] agrees and the qcm does not." $N && grep -qF -- "- Layer tension, a non-solvent and the" $N && pass "the longest name wins, an acronym matches only in its case, and a name of two concepts is not linked" || { cat $N; fail "longest name, acronym, ambiguous name"; }
grep -qF -- "- Kept as is: [[swelling|water]], \`solvent\`, \$temperature\$, \$\$swelling\$\$ and https://example.org/solvent, [see](water.md)." $N && grep -qx "acetonitrile" $N && grep -qF '| x | [[equilibration-time\|equilibration time]] |' $N \
  && [ "$(sed -n '/^## Codes/,/^## Linked/p' $N | grep -c '\[\[')" = 0 ] && ! sed -n '/^## Codes/,$p' concepts/film-colour.md | grep -v "^- named_in_text_of" | grep -q "\[\[" && pass "nothing is linked inside a link, code, an equation, a URL, Codes or the generated parts, and a table keeps its columns" || { cat $N; fail "masked text"; }
cp -r . ../il2; python3 tools/mesh.py build > b2.txt 2>&1; ! grep -q "mentions\? of concepts linked" b2.txt && diff -r -x b2.txt -x index . ../il2 > /dev/null && pass "a second build links nothing more and changes nothing" || { diff -rq . ../il2; fail "build twice"; }; rm -rf ../il2
[ "$(grep -c "^- named_in_text_of::" concepts/water.md concepts/film-thickness.md | grep -c ":1$")" = 2 ] && grep -q "^- named_in_text_of:: .*\[\[coating-notes|Coating notes\]\]" concepts/film-thickness.md && ! grep -q "^- mentioned_in:: \[\[coating-notes" concepts/*.md && pass "the mentions of a concept in concept text come back as one line" || { tail -5 concepts/water.md concepts/film-thickness.md; fail "named_in_text_of"; }
python3 - <<'PY' && pass "a mention link is counted nowhere as a stated relation" || fail "a mention link was counted as a relation"
import sys; sys.path.insert(0, "tools"); import mesh as M
m = M.Mesh("."); sm = M.space_map(m)[0]; pr = frozenset(("coating-notes", "film-thickness"))
assert "film-thickness" in m.ids(m.cards["coating-notes"].prose())[0]
assert pr not in M.relations_together(m, sm)[2] and not [e for e in m.edges() if set(e[::2]) == set(pr)] and not [k for k in M.effects(m) if set(k) == set(pr)] and not [a for a in M.space_arrows(m, sm) if "coating-notes" in a]
PY
cp $N "$T/il1.md"; python3 tools/mesh.py interlink > i1.txt; num() { awk -v c="[[$1]]" '/^[0-9]+\. /{n=$1; s=$0} index($0, "→ " c) && s ~ /coating-notes/ {sub(/\./, "", n); print n; exit}' i1.txt; }
NB=$(num binding-capacity); NE=$(num equilibration-time); NS=$(num swelling); NQ=$(num quartz-crystal-microbalance)
[ -n "$NB" ] && [ -n "$NE" ] && [ -n "$NS" ] && [ -n "$NQ" ] && cmp -s $N "$T/il1.md" && grep -q "The ==capacity of binding== is read" i1.txt && grep -q "the name's words in another order · 0.80" i1.txt && grep -q "an inflected form of the name" i1.txt && grep -q "'microbalence' is one letter off 'microbalance'" i1.txt && pass "words in another order, an inflected form and a misspelling are listed as likely and not written" || { cat i1.txt; fail "likely mentions"; }
python3 tools/mesh.py interlink no "$NS" "the film is swelled by hand" > i2.txt; python3 tools/mesh.py interlink yes "$NE" --alias > i3.txt; python3 tools/mesh.py interlink yes "$NB" --alias > i4.txt
grep -qF "[[equilibration-time|time of contact]]" $N && grep -q '^aliases: .*"time of contact"' concepts/equilibration-time.md && grep -q "1 mention linked on 1 concept card; 1 added as an alias" i3.txt && grep -qF "[[binding-capacity|capacity of binding]]" $N && ! grep -q "capacity of binding" concepts/binding-capacity.md && grep -q "'capacity of binding' is not made an alias of binding-capacity: it is already a name of edge-lift" i4.txt && pass "interlink yes writes the link, --alias makes the words a name, and a name of another concept is refused as one" || { cat i3.txt i4.txt $N; fail "interlink yes"; }
grep -Eq "^- [0-9-]+ \| coating-notes \| swelled \| swelling \| no \| [0-9a-f]{8} \| the film is swelled by hand$" ledger/interlink.md && python3 tools/mesh.py interlink > i5.txt && [ "$(grep -c "→ \[\[swelling\]\]" i5.txt)" = 0 ] && grep -q "^$NQ\. coating-notes" i5.txt && sed -i 's/after it is swelled/once it is swelled/' $N && python3 tools/mesh.py interlink | grep -q "==swelled==" && pass "interlink no is not asked again until the sentence changes, and the others keep their numbers" || { cat ledger/interlink.md i5.txt; fail "interlink no"; }
python3 tools/mesh.py interlink yes 999 > /dev/null 2>&1 && fail "interlink took a number that is not in the list" || true
python3 tools/mesh.py health > h1.txt; grep -Eq "^## Likely mentions of a concept in concept text, waiting for a reader \(.mesh.py interlink.\) \([1-9][0-9]*\)$" h1.txt && grep -q "^  'layer tension' is a name of film-stress and layer-strain" h1.txt && pass "health lists the likely mentions waiting and the ambiguous names" || { grep -A3 "Likely\|Names in" h1.txt; fail "health: interlink"; }

rm -rf "$T/rl"; cp -r "$ROOT/demo-vault" "$T/rl"; cd "$T/rl"; cp "$MESH" tools/mesh.py; git init -q . && git config user.email t@example.org && git config user.name t
python3 - <<'PY'
p = "concepts/acetonitrile.md"; t = open(p, encoding="utf-8").read(); open(p, "w", encoding="utf-8").write(t.replace("- kind:: entity", "- kind:: entity\n- broader:: [[solvent]]"))
p = "concepts/equilibration-time.md"; t = open(p, encoding="utf-8").read(); open(p, "w", encoding="utf-8").write(t.replace("## Where it appears", "## What is known\n- Longer contact raises swelling ([[P001-007]]).\n\n## Where it appears"))
PY
python3 tools/mesh.py build > b1.txt 2>&1; python3 tools/mesh.py relations --all > r1.txt; n() { sed -n "s/^\([0-9]*\)\. \`$1\` .* · \`$2\` .*/\1/p" "${3:-r1.txt}"; }
[ -n "$(n equilibration-time swelling)" ] && grep -A2 "\`equilibration-time\` .*\`swelling\`" r1.txt | grep -q "fact on equilibration-time: \"Longer contact raises ==swelling== (P001-007).\" (not naming both: P001-007)" && [ -n "$(n analyte-x solvent)" ] && grep -A1 "\`analyte-x\` .*\`solvent\`" r1.txt | grep -q "grounds: 9 observation cards from 3 sources name both; named together [0-9.]* times as often as chance" && [ -f ledger/relations.md ] \
  && pass "relations lists a pair a fact joins, and a pair the cards join with neither concept placed in a space" || { cat r1.txt; fail "relations: grounds"; }
[ -z "$(n acetonitrile solvent)$(n binding-capacity temperature)$(n film-thickness swelling)" ] && pass "a pair already related, and a parent and its child, are not listed" || { cat r1.txt; fail "relations: related pairs"; }
python3 tools/mesh.py spaces define medium "What the film sits in while it is measured." > /dev/null; python3 tools/mesh.py spaces define material "What the film is made of." > /dev/null; python3 tools/mesh.py spaces define response "What the film does when it is measured." > /dev/null
python3 tools/mesh.py spaces set solvent,temperature,water medium > /dev/null; python3 tools/mesh.py spaces set imprinted-polymer-film material > /dev/null; python3 tools/mesh.py spaces set binding-capacity response > /dev/null
python3 tools/mesh.py spaces relations judge solvent binding-capacity "a condition of the assay here" > /dev/null; python3 tools/mesh.py relations --all > r2.txt; [ -z "$(n binding-capacity solvent r2.txt)" ] && [ "$(n equilibration-time swelling)" = "$(n equilibration-time swelling r2.txt)" ] || { cat r2.txt; fail "relations: judged pair"; }
sed -i 's/| 3 | a condition of the assay/| 2 | a condition of the assay/' ledger/relations-judged.md; python3 tools/mesh.py relations --all | grep "\`binding-capacity\` (variable, response, no parent) · \`solvent\`" | grep -q "\[read again: judged unrelated " && pass "a judged pair leaves the list, comes back marked when new cards name it, and the others keep their numbers" || { python3 tools/mesh.py relations; fail "relations: read again"; }
cat concepts/*.md > "$T/rl0"; A=$(n equilibration-time swelling); B=$(n binding-capacity water); C=$(n imprinted-polymer-film temperature); D=$(n analyte-x water); E=$(n analyte-x imprinted-polymer-film); F=$(n analyte-x temperature); bad=0
no() { python3 tools/mesh.py relations suggest "$@" > no.txt 2>&1 && { echo "taken: $*"; bad=1; } || true; }
no $A affects "tested: longer contact, [[P001-007]]"; grep -q "which way does 'affects' run" no.txt || bad=1
no $A affects --on equilibration-time "raises it, [[P001-007]]"; grep -q "start the reason with its basis" no.txt || bad=1
no $A affects --on equilibration-time "tested: longer contact"; grep -q "link the card it rests on" no.txt || bad=1
no $A none; no $A broader; no $A causes; no 999 related; no $A related --on water; no temperature binding-capacity related; no $A affects --on swelling "tested: x, [[P009-001]]"
[ $bad = 0 ] && pass "relations suggest refuses an affects without basis or card, a direction that is not plain, and a pair not on the list" || { cat no.txt; fail "relations suggest: refusals"; }
python3 tools/mesh.py relations suggest $A affects --on equilibration-time "proposed, not tested, by [[swelling]] in water, [[P001-007]]" > s1.txt; python3 tools/mesh.py relations suggest water binding-capacity part-of --on water > s2.txt; python3 tools/mesh.py relations suggest $C related "the film is heated" > s3.txt
python3 tools/mesh.py relations suggest $D broader --on analyte-x > s4.txt; python3 tools/mesh.py relations suggest $E none "the analyte is what the film was made for" > s5.txt; python3 tools/mesh.py relations suggest $F measured_by --on temperature > s6.txt; cat concepts/*.md | cmp -s - "$T/rl0" || bad=1
python3 tools/mesh.py relations accept all > a0.txt; grep -q "^relations accept: 0 relations written, .*not shown since the proposal was made, so left: " a0.txt && cat concepts/*.md | cmp -s - "$T/rl0" || bad=1
python3 tools/mesh.py relations drop $D > a1.txt; python3 tools/mesh.py relations --waiting > w1.txt; [ "$(grep -c "^   proposed " w1.txt)" = 5 ] && ! grep -q "^$D\. " w1.txt && python3 tools/mesh.py relations --all | grep "^$D\. " > /dev/null || bad=1
[ $bad = 0 ] && pass "a proposal is written on no card before it is accepted, accept leaves one the list has not shown, and drop clears one without judging the pair" || { cat s?.txt a0.txt a1.txt w1.txt; fail "relations suggest and drop"; }
python3 tools/mesh.py sync --no-push > sy1.txt 2>&1; grep -q "^Relations proposed between concepts, waiting for the user: 5\. " sy1.txt && python3 tools/mesh.py health > h1.txt && grep -q "^## Relations proposed between concepts, waiting for the user (.*) (5)$" h1.txt && grep -Eq "^## Pairs of concepts the cards or the facts join, with no relation and no proposal \(.*\) \([1-9][0-9]*\)$" h1.txt && python3 tools/mesh.py weekly | grep -q "relations_waiting=5" \
  && python3 tools/mesh.py structures --weekly > sw.txt && grep -q "^- \*\*the list of relations between concepts to state\*\*: reports the pairs with no proposal" sw.txt && grep -q "^- \*\*mention links in concept text, and the likely mentions judged\*\*: reports the likely mentions waiting" sw.txt && pass "sync, health, weekly and structures --weekly report the proposals waiting and the pairs with none" || { tail -8 sy1.txt; grep -A6 "elations" h1.txt; fail "relations: reminders"; }
python3 tools/mesh.py relations accept all --except $F > a2.txt; grep -q "^relations accept: 3 relations written, 1 pair recorded as unrelated\. " a2.txt && grep -q "^- affects:: \[\[swelling\]\] — proposed, not tested, by swelling in water, \[\[P001-007-swelling-distorts-cavities\]\]$" concepts/equilibration-time.md && grep -q "^- part_of:: \[\[binding-capacity\]\]$" concepts/water.md && grep -q "^- related:: \[\[temperature\]\] — the film is heated$" concepts/imprinted-polymer-film.md \
  && grep -Eq "^- [0-9-]+ \| analyte-x \| imprinted-polymer-film \| 9 \| 3 \| the analyte is what the film was made for$" ledger/relations-judged.md && ! grep -q "^- measured_by" concepts/temperature.md && pass "relations accept writes each proposal on the right card, and none to the judged record" || { cat a2.txt ledger/relations-judged.md; fail "relations accept"; }
python3 tools/mesh.py relations accept $F > /dev/null; python3 tools/mesh.py build > b2.txt 2>&1; python3 tools/mesh.py relations --all > r3.txt; grep -q "^- measured_by:: \[\[analyte-x\]\]$" concepts/temperature.md && grep -q "^check: 0 errors" b2.txt && [ -z "$(n equilibration-time swelling r3.txt)$(n analyte-x imprinted-polymer-film r3.txt)" ] && [ "$(n analyte-x solvent)" = "$(n analyte-x solvent r3.txt)" ] && [ "$(n analyte-x water r3.txt)" = "$D" ] && pass "an accepted or judged pair leaves the list and the rest keep their numbers" || { cat b2.txt r3.txt; fail "relations: numbers"; }
python3 tools/mesh.py relations --all --source P002 --top 1 | grep -q "^… [0-9]* more" && python3 tools/mesh.py relations --all --concept swelling | grep -c "^[0-9]*\. " | grep -qv "^0$" && ! python3 tools/mesh.py relations --all --concept swelling | grep "^[0-9]*\. " | grep -vq swelling && [ "$(python3 tools/mesh.py relations --all --budget 40 | grep -c "^[0-9]*\. ")" = 1 ] && pass "relations is narrowed by source, by concept and to a budget" || fail "relations: narrowing"
# 2.3.8: ranked by association, with settings, bare methods and pairs near chance left out of the default list
rm -rf "$T/rs"; cp -r "$ROOT/demo-vault" "$T/rs"; cd "$T/rs"; cp "$MESH" tools/mesh.py
python3 - <<'PY'
import glob, re
def card(slug, title, body, more=""):
    open(f"concepts/{slug}.md", "w", encoding="utf-8").write(f"---\ntype: concept\naliases: []\nupdated: 2026-11-20\n---\n# {title}\n\n**Definition.** {body}\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: {slug}\n- kind:: concept\n{more}")
card("film-stress", "Film stress", "Force per area inside the layer."); card("edge-lift", "Edge lift", "The rim coming off its support.")
card("bath-heating", "Bath heating", "Warming of the bath.", "- broader:: [[temperature]]\n")
obs = sorted(p for p in glob.glob("sources/*/P*-0*.md") if "type: observation" in open(p, encoding="utf-8").read())
take = [p for p in obs if "/P001-" in p][:2] + [p for p in obs if "/P002-" in p][:1]
for p in take:
    t = open(p, encoding="utf-8").read(); t = t.replace("\n## Codes\n", "\n## Codes\n- concepts:: [[film-stress]], [[edge-lift]], [[bath-heating]], [[quartz-crystal-microbalance]]\n", 1); open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py build > b1.txt 2>&1; python3 tools/mesh.py relations > q1.txt; python3 tools/mesh.py relations --all > q2.txt; m() { grep "^[0-9]*\. \`$1\` .* · \`$2\` " "$3"; }
L=$(python3 - <<'PY'
import sys; sys.path.insert(0, "tools"); import mesh as M
m = M.Mesh("."); ob = [c for c in m.evidence() if c.type == "observation"]; print(f"{len(ob) / 3:.1f}")
PY
); m edge-lift film-stress q1.txt > /dev/null && grep -A1 "^[0-9]*\. \`edge-lift\` .*\`film-stress\`" q1.txt | grep -q "3 observation cards from 2 sources name both; named together $L times as often as chance$" && [ "$(grep "^[0-9]*\. " q1.txt | grep -n "\`edge-lift\` .*\`film-stress\`" | cut -d: -f1)" -lt "$(grep "^[0-9]*\. " q2.txt | grep -n "\`analyte-x\` .*\`binding-capacity\`" | cut -d: -f1)" ] \
  && pass "relations ranks a pair by how far above chance the cards name it, and says so on the entry" || { cat q1.txt; fail "relations: lift"; }
bad=0; for x in "binding-capacity solvent" "binding-capacity water" "binding-capacity temperature" "bath-heating film-stress"; do set -- $x; m $1 $2 q1.txt && bad=1; done; m binding-capacity water q2.txt | grep -q "\[a setting: water\]$" && m bath-heating film-stress q2.txt | grep -q "\[a setting: bath-heating\]$" && grep -q "^Left out: [0-9]* with a concept that is a setting " q1.txt && [ $bad = 0 ] \
  && pass "a condition variable, a concept under one and a value of when:: lines are settings, left out and shown by --all" || { cat q1.txt q2.txt; fail "relations: settings"; }
! m film-stress quartz-crystal-microbalance q1.txt && m film-stress quartz-crystal-microbalance q2.txt | grep -q "\[a technique, and no fact joins the two\]$" && sed -i 's/^\*\*Definition\.\*\* Force per area inside the layer\./& Read with a quartz crystal microbalance./' concepts/film-stress.md && python3 tools/mesh.py relations > q3.txt && m film-stress quartz-crystal-microbalance q3.txt > /dev/null \
  && pass "a technique and another concept are listed only where a fact joins them" || { cat q1.txt q2.txt; fail "relations: technique"; }
! m analyte-x binding-capacity q1.txt && m analyte-x binding-capacity q2.txt | grep -q "\[below the floor of 2\]$" && grep -q "less than 2 times as often as chance (\`relations_min_lift\` in MESH.json)" q1.txt || bad=1
python3 tools/mesh.py health | grep "^## Pairs of concepts the cards or the facts join, .* ($(python3 tools/mesh.py relations --top 999 | grep -c "^[0-9]*\. "))$" > /dev/null || bad=1
sed -i 's/^ "schema": 1,/ "schema": 1,\n "relations_min_lift": 99,/' MESH.json; python3 tools/mesh.py relations > q4.txt; ! m edge-lift film-stress q4.txt && m film-stress quartz-crystal-microbalance q4.txt > /dev/null || bad=1
sed -i 's/"relations_min_lift": 99/"relations_min_lift": 0/' MESH.json; python3 tools/mesh.py relations > q5.txt; m analyte-x binding-capacity q5.txt > /dev/null || bad=1
[ $bad = 0 ] && pass "a pair with no fact needs relations_min_lift, a fact needs none, and health counts the default list" || { cat q1.txt q4.txt q5.txt; fail "relations: floor"; }

# 2.3.9: likely mentions in two bands, the fact shown around the mention, and a card counted only by its own lines
rm -rf "$T/lb"; cp -r "$ROOT/demo-vault" "$T/lb"; cd "$T/lb"; cp "$MESH" tools/mesh.py
cat > "$T/lbcard.py" <<'PY'
def card(slug, title, aliases, body, front=""):
    open(f"concepts/{slug}.md", "w", encoding="utf-8").write(f"---\ntype: concept\naliases: {aliases}\nupdated: 2026-11-20\n{front}---\n# {title}\n\n**Definition.** {body}\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: {slug}\n- kind:: concept\n")
PY
PYTHONPATH="$T" python3 - <<'PY'
from lbcard import card
for w in "gloss glare shine blush crease dimple blister ripple streak".split(): card(f"film-{w}", f"Film {w}", "[]", "A fault of the coat, seen as cloudiness.")
card("film-surface-roughness", "Film surface roughness", "[]", "Height of the bumps."); card("film-curvature", "Film curvature", "[]", "Bending out of plane.")
card("porogen-removal-step", "Porogen removal step", "[]", "Washing out the porogen."); card("film-cloudiness", "Film cloudiness", "[]", "Scattered light.")
card("film-brandt", "Film Brandt", "[]", "A named coat."); card("batch-2", "Batch 2", "[]", "The second lot.")
card("layer-opacity", "Layer opacity", "[]", "Light held back.", "priority: low\n"); card("curing-time", "Curing time", "[]", "How long the coat sets."); card("coat-peeling", "Coat peeling", "[]", "Coming off.")
card("note-good", "Note good", "[]", "The surface roughness was read, the time of curing was fixed, and the coat peeled at the rim. The curvature was small.")
card("note-low", "Note low", "[]", "After the removal step the cloudiness was read. The opacity of layer was noted. It was batched 2 days later. There was little time – curing was fast.")
card("note-cited", "Note cited", "[]", "The coat was made before (Brandt et al. 2019)."); card("note-cited-b", "Note cited b", "[]", "The coat was made by Brandt & Moss."); card("note-cited-c", "Note cited c", "[]", "The coat was made before (Moss, Brandt, 2019).")
card("note-comma", "Note comma", "[]", "They read the roughness, surface by surface.")
PY
python3 tools/mesh.py build > b1.txt 2>&1; python3 tools/mesh.py interlink --top 200 > i1.txt; python3 tools/mesh.py interlink --all --top 200 > i2.txt; sed -n '/^# Low band/,$p' i2.txt > lo.txt; e() { grep -A1 "^[0-9]*\. $1, .*$2" "$3" | tail -1; }
bad=0; e note-good "==surface roughness==" i1.txt | grep -q "\[\[film-surface-roughness\]\] · the name without '[Ff]ilm' · 0.90$" || bad=1; e note-good "==curvature==" i1.txt | grep -q "\[\[film-curvature\]\]" || bad=2; e note-good "==time of curing==" i1.txt | grep -q "the name's words in another order · 0.80$" || bad=3
e note-good "==coat peeled==" i1.txt | grep -q "an inflected form of the name · 0.90$" || bad=4
[ $bad = 0 ] && pass "an inflected form, a general qualifier left out and words in another order stay on the default list" || { cat b1.txt i2.txt; fail "interlink: default list ($bad)"; }
low() { e "$1" "$2" lo.txt | grep -Eq "0\.[34]0 · low band: .*$3" && ! grep -q "^[0-9]*\. $1, .*$2" i1.txt || { echo "not in the low band as expected: $1 $2"; bad=1; }; }
low note-low "==removal step==" "'[Pp]orogen' is no general qualifier of the vault"; low note-low "==cloudiness==" "'cloudiness' is an everyday word of the vault"; low note-low "==opacity of layer==" "the concept has low priority"; low note-low "==batched 2==" "a fragment"; low note-low "==time – curing==" "the words run across two phrases"
low note-cited "==Brandt==" "the words are part of a citation"; low note-cited-b "==Brandt==" "the words are part of a citation"; low note-cited-c "==Brandt==" "the words are part of a citation"; ! grep -q "^[0-9]*\. note-comma, .*roughness, surface==" i2.txt || bad=1
[ $bad = 0 ] && pass "each reason puts a match in the low band, which interlink --all shows with the reason" || { cat i2.txt; fail "interlink: low band"; }
python3 tools/mesh.py health > h1.txt; K=$(grep -c "^[0-9]*\. " i1.txt); L=$(grep -c "^[0-9]*\. " lo.txt); grep -q "^## Likely mentions of a concept in concept text, waiting for a reader (.*) ($K)$" h1.txt && python3 tools/mesh.py weekly | grep -q "likely_mentions_waiting=$K;" && grep -q "^Low band: $L weaker matches, counted nowhere" i1.txt && [ "$L" -ge 8 ] && pass "health and weekly count the default list and never the low band" || { grep "Likely" h1.txt; echo "$K $L"; fail "interlink: count"; }
nb() { sed -n "s/^\([0-9]*\)\. $1, .*$2.*/\1/p" "${3:-i2.txt}"; }; R=$(nb note-good "==surface roughness=="); H=$(nb note-low "==cloudiness=="); C=$(nb note-cited "==Brandt=="); P=$(nb note-low "==removal step==")
python3 tools/mesh.py interlink no "$H" "cloudiness in general" > /dev/null; python3 tools/mesh.py interlink yes "$P" > y1.txt; grep -qF "[[porogen-removal-step|removal step]]" concepts/note-low.md || bad=1
python3 - <<'PY'
p = "ledger/interlink.md"; t = open(p, encoding="utf-8").read(); a = "note-good|surface roughness|"; assert t.count(a) == 1   # as numbered when fewer words were marked
open(p, "w", encoding="utf-8").write(t.replace(a, "note-good|roughness|"))
PY
python3 tools/mesh.py interlink --all --top 200 > i3.txt; [ "$(nb note-good "==surface roughness==" i3.txt)" = "$R" ] && [ "$(nb note-cited "==Brandt==" i3.txt)" = "$C" ] && [ -z "$(nb note-low "==cloudiness==" i3.txt)" ] || bad=1
python3 tools/mesh.py interlink no "$R" "another roughness" > /dev/null; sed -i 's/| note-good | surface roughness |/| note-good | roughness |/' ledger/interlink.md; python3 tools/mesh.py interlink --all --top 200 > i4.txt; ! grep -q "note-good, .*roughness==" i4.txt || bad=1
python3 tools/mesh.py interlink yes all > /dev/null; python3 tools/mesh.py interlink --all --top 200 > i5.txt; ! grep -q "|Brandt\]\]" concepts/note-cited*.md && [ "$(nb note-cited "==Brandt==" i5.txt)" = "$C" ] && grep -qF "[[film-curvature|curvature]]" concepts/note-good.md || bad=1
[ $bad = 0 ] && pass "a judged mention keeps its judgement and the others their numbers, and yes all leaves the low band" || { cat i3.txt i4.txt i5.txt ledger/interlink.md; fail "interlink: judged"; }
PYTHONPATH="$T" python3 - <<'PY'
import glob
from lbcard import card
card("edge-lift", "Edge lift", "[]", "The rim coming off."); card("film-stress", "Film stress", "[]", "Force per area inside the layer.")
p = "concepts/edge-lift.md"; t = open(p, encoding="utf-8").read(); far = "The rim comes away from its support slowly in the bath and more so after many cycles of drying, " * 3
open(p, "w", encoding="utf-8").write(t.replace("## Where it appears", f"## What is known\n- {far}and it follows the film stress of the layer ([[P001-007]]), {far}as noted.\n\n## Where it appears"))
p = glob.glob("sources/P001-*/P001-007*.md")[0]; t = open(p, encoding="utf-8").read(); open(p, "w", encoding="utf-8").write(t.replace("\n## Codes\n", "\n## Codes\n- concepts:: [[film-stress]]\n", 1))
PY
python3 tools/mesh.py build > b2.txt 2>&1; python3 tools/mesh.py relations --all --concept edge-lift > r1.txt
F=$(grep "fact on edge-lift: .*==film stress==" r1.txt); W=$(printf %s "$F" | sed 's/.*edge-lift: "\(.*\)" (.*/\1/'); case "$W" in "…"*"…") ;; *) bad=1;; esac; [ "$(printf %s "$W" | python3 -c 'import sys; print(len(sys.stdin.read()) <= 210)')" = True ] || bad=1
[ $bad = 0 ] && pass "a relation's fact is shown around the words that name the other concept, marked, with an ellipsis where it is cut" || { cat r1.txt; fail "relations: fact window"; }
sed -n '/^## Linked from/,$p' sources/P001-*/P001-007*.md | grep -q "\[\[edge-lift" || bad=1; grep -A3 "\`edge-lift\` .*\`film-stress\`" r1.txt > r2.txt; grep -q "(not naming both: P001-007)$" r2.txt && ! grep -q "^   cards: " r2.txt || bad=1
nc() { python3 -c 'import sys; sys.path.insert(0, "tools"); import mesh as M; print(next((r["nc"], r["sources"]) for r in M.relations_rows(M.Mesh("."))[0] if r["key"] == "edge-lift~film-stress"))'; }
[ "$(nc)" = "(0, 0)" ] || bad=1; python3 tools/mesh.py relations --all --source P001 --top 999 | grep -q "\`edge-lift\` .*\`film-stress\`" || bad=1; sed -i 's/^- concepts:: \[\[film-stress\]\]$/- concepts:: [[film-stress]], [[edge-lift]]/' sources/P001-*/P001-007*.md; [ "$(nc)" = "(1, 1)" ] || bad=1
[ $bad = 0 ] && pass "a card that names a concept only in a generated block is not counted or listed for a pair" || { cat r1.txt; fail "relations: a card's own lines"; }
unset BRAIN_MESH_NO_MARK; cd "$ROOT"

# 2.3.12: the ingestion pipeline: a gate at every step, only `ingest finish` integrates; cite --update keeps identifiers; sync keeps a merge
rm -rf "$T/ig"; cp -r "$ROOT/demo-vault" "$T/ig"; cd "$T/ig"; cp "$MESH" tools/mesh.py; unset BRAIN_MESH_NO_MARK; bad=0
python3 tools/mesh.py build > b1.txt 2>&1 || true; python3 tools/mesh.py ingest P001 > i1.txt 2>&1 || true
for s in gather references extract draw verify link integrate close clean; do grep -Eq "^  (done|OWED)  $s" i1.txt || bad=1; done
grep -q "^  OWED  verify .*no '- pass:: <date> | verification" i1.txt && grep -q "^next: " i1.txt || bad=2
[ $bad = 0 ] && pass "ingest prints the gate of every step and names the next one owed" || { cat b1.txt i1.txt; fail "ingest: gates ($bad)"; }
SC=$(ls sources/P001-*/P001-smith-*.md); st() { sed -n 's/^status: //p' $SC; }
python3 - $SC <<'PY'
import sys, re
p = sys.argv[1]; t = open(p, encoding="utf-8").read(); open(p, "w", encoding="utf-8").write(re.sub(r"(?m)^status: .*$", "status: extracted", t, count=1))
PY
python3 tools/mesh.py ingest P001 finish > f1.txt 2>&1 && bad=1; grep -q "finish: refused" f1.txt && [ "$(st)" = "extracted" ] && ! grep -q "^- finished::" $SC || bad=1
[ $bad = 0 ] && pass "ingest finish refuses while a gate is owed and leaves the status as it was" || { cat f1.txt; fail "ingest: finish refuses"; }
BRAIN_MESH_READ_ONLY=1 python3 tools/mesh.py ingest P001 finish > f2.txt 2>&1 || true; grep -q "^ingest: refused: this session is read-only" f2.txt && BRAIN_MESH_READ_ONLY=1 python3 tools/mesh.py ingest P001 > /dev/null 2>&1 || bad=1
[ $bad = 0 ] && pass "ingest reads in a read-only session, and its next and finish are refused there" || { cat f2.txt; fail "ingest: read-only"; }
python3 - $SC <<'PY'
import sys, re
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
t = re.sub(r"(?m)^status: .*$", "status: integrated", t, count=1); t = re.sub(r"(?m)^- pass:: 2026-11-20 ", "- pass:: 2027-01-05 ", t)
open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py check > c1.txt 2>&1 || true; grep -q "^ERROR P001: integrated by hand; a source is integrated only by \`mesh.py ingest P001 finish\`" c1.txt || bad=1
sed -i 's/^- pass:: 2027-01-05 /- pass:: 2026-11-20 /' $SC; python3 tools/mesh.py check > c2.txt 2>&1 || true; ! grep -q "integrated by hand" c2.txt || bad=1
[ $bad = 0 ] && pass "check refuses a paper set integrated by hand, and leaves one first passed before 2.3.12" || { cat c1.txt c2.txt; fail "ingest: integrated by hand"; }
cp MESH.json MESH.json.keep; python3 -c "import json,sys;d=json.load(open('MESH.json'));d['ingest_from']=sys.argv[1];json.dump(d,open('MESH.json','w'),indent=2)" 2026-11-15
python3 tools/mesh.py check > c3.txt 2>&1 || true; grep -q "^ERROR P001: integrated by hand" c3.txt || bad=1
python3 tools/mesh.py ingest > c4.txt 2>&1 || true; grep -q "^  P001 \[integrated\]" c4.txt || bad=1
python3 -c "import json,sys;d=json.load(open('MESH.json'));d['ingest_from']=sys.argv[1];json.dump(d,open('MESH.json','w'),indent=2)" 2027-06-01
python3 tools/mesh.py check > c5.txt 2>&1 || true; ! grep -q "integrated by hand" c5.txt || bad=1; mv MESH.json.keep MESH.json
[ $bad = 0 ] && pass "a vault's earlier ingest_from holds a batch read just before the release to the gates, and a later one frees nothing" || { cat c3.txt c4.txt c5.txt | grep -i "P001\|ingest" | head; fail "ingest: ingest_from"; }
if python3 -c "import pymupdf" 2> /dev/null || python3 -c "import fitz" 2> /dev/null; then
  rm -f index/marks.json; BRAIN_MESH_NO_MARK=1 python3 tools/mesh.py build > b2.txt 2>&1 || true; grep -q "^ERROR P001: integrated, but [0-9]* of its cards were never drawn on its PDF" b2.txt || bad=1
  python3 tools/mesh.py build > b3.txt 2>&1 || true; ! grep -q "were never drawn on its PDF" b3.txt || bad=1
  [ $bad = 0 ] && pass "an integrated paper whose cards were never drawn on its PDF is an error, and a build that draws them clears it" || { cat b2.txt b3.txt; fail "ingest: never drawn"; }
else echo "skip PyMuPDF is not installed: the never-drawn error is not tested"; fi
S1=$(ls -d sources/P001*)
python3 - $S1/P001_refs.md <<'PY'
import sys
E = "- authors:: Lee, K.; Park, J.\n- year:: 2019\n- title:: Swelling of imprinted films in water\n- journal:: Polymer\n- volume:: 12\n- pages:: 40--48\n- kind:: article\n- cited_at:: b0001\n"
open(sys.argv[1], "w", encoding="utf-8").write("# P001 reference list\n\n## 1\n" + E.replace("- kind::", "- doi:: 10.1000/swell\n- kind::"))
open(sys.argv[1] + ".fixed", "w", encoding="utf-8").write("# P001 reference list\n\n## 1\n" + E.replace("Swelling of", "Swelling of the"))
PY
python3 tools/mesh.py cite P001 > /dev/null 2>&1 || true; R=$(grep -l "^- doi:: 10.1000/swell" references/R*.md); sed -i 's/^- doi:: 10.1000\/swell$/- doi:: 10.1000\/swell\n- pmid:: 31415926/' $R
mv $S1/P001_refs.md.fixed $S1/P001_refs.md; python3 tools/mesh.py cite P001 --update > c3.txt 2>&1 || true
grep -q "^- doi:: 10.1000/swell$" $R && grep -q "^- pmid:: 31415926$" $R && grep -q "^# .*Swelling of the imprinted" $R || bad=1
[ $bad = 0 ] && pass "cite --update rewrites a card from the checked entry and keeps the identifiers the entry lacks" || { cat c3.txt $R; fail "cite --update dropped identifiers"; }
rm -rf "$T/igr.git" "$T/igo"; git init -q --bare "$T/igr.git"; git init -q -b main .; git config user.email t@t; git config user.name t; git remote add origin "$T/igr.git"
git add -A > /dev/null; git commit -qm init; git push -q -u origin main 2> /dev/null
git clone -q -b main "$T/igr.git" "$T/igo" && (cd "$T/igo" && git config user.email o@o && git config user.name o && echo "- [stated] elsewhere" > notes-other.md && git add -A && git commit -qm "elsewhere" && git push -q 2> /dev/null)
git checkout -q -b side; echo "- [stated] side" > notes-side.md; git add -A; git commit -qm side; git checkout -q main; echo "- [stated] main" > notes-main.md; git add -A; git commit -qm main
git merge -q --no-ff -m "joined by hand" side; python3 tools/mesh.py sync "after a merge" > s1.txt 2>&1 || true
git log --merges --format=%s > lg1.txt; git -C "$T/igr.git" log main --format=%s > lg2.txt  # read from files: git log writes a pipe commit by commit, and `grep -q` closing it early fails the pipeline under pipefail
grep -q "^joined by hand$" lg1.txt && [ -f notes-other.md ] && [ -f notes-side.md ] && grep -q "^joined by hand$" lg2.txt || bad=1
[ $bad = 0 ] && pass "sync merges GitHub's work into a local history holding a merge commit, and keeps the merge" || { cat s1.txt; git log --oneline --graph | head -12; fail "sync rebased a merge"; }
cd "$ROOT"
# 2.3.12: a gate that cannot be cleared truthfully does not stand: a count written as a word, a review with no result of its own, a label on its caption
rm -rf "$T/ig2"; cp -r "$ROOT/demo-vault" "$T/ig2"; cd "$T/ig2"; cp "$MESH" tools/mesh.py; bad=0
python3 -c "import sys; sys.path.insert(0, 'tools'); import mesh; n = mesh.text_numbers('three cohorts of 1,200 mice and Twelve rats'); assert 3.0 in n and 12.0 in n and 1200.0 in n, n" || bad=1
[ $bad = 0 ] && pass "a count the paper writes as a word is among the numbers check finds in its passage" || fail "number words"
CL=$(ls sources/P001-*/P001-claims.md)
python3 - $CL <<'PY'
import sys, re
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
t = re.sub(r"(?m)^- main_claim:: (.*?) — .*$", r"- main_claim:: \1 — [[P001-007-swelling-distorts-cavities]] states it", t, count=1); open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py check > r1.txt 2>&1 || true; grep -q "P001-claims: main claim links no observation or model of P001" r1.txt || bad=1
for f in sources/P001-*/P001-0*.md; do sed -i 's/^type: \(observation\|model\)$/type: claim/' $f; done
python3 tools/mesh.py check > r2.txt 2>&1 || true; ! grep -q "main claim links no observation or model" r2.txt || bad=1
[ $bad = 0 ] && pass "a claims card is asked for an observation or model only when its source reports one of its own" || { grep -i "claims" r1.txt r2.txt | head; fail "review with no results"; }
if python3 -c "import pymupdf" 2> /dev/null || python3 -c "import fitz" 2> /dev/null; then
  python3 - <<'PY' || bad=1
import sys; sys.path.insert(0, "tools"); import mesh, fitz
d = fitz.open(); p = d.new_page()
p.insert_text((40, 60), "The counts are in Supplementary Figure 2 and in Table 2 below; see Figure 21 too.", fontsize=9)
p.insert_text((40, 300), "Figure 2 | The bars.", fontsize=8)
p.insert_text((40, 400), "Table 2 | The counts.", fontsize=8)
q = d.new_page(); q.insert_text((40, 60), "As in Supplementary Figure 2 and Figure 21, nothing else.", fontsize=9)
fl = fitz.TEXT_DEHYPHENATE | fitz.TEXT_PRESERVE_WHITESPACE
for names, y in ((["Figure 2", "Fig. 2"], 300), (["Table 2"], 400)):
    hit = mesh.label_spot(fitz, d, names, [1], fl); assert hit and hit[0] == 1 and abs(hit[1][0].rect.y1 - y) < 8, (names, hit and hit[1][0].rect)
assert mesh.label_spot(fitz, d, ["Figure 2"], [2], fl) is None
PY
  [ $bad = 0 ] && pass "a figure or table label goes on its caption, never inside a longer label" || fail "label placement"
else echo "skip PyMuPDF is not installed: label placement is not tested"; fi
rm -rf "$T/ig3"; cp -r "$ROOT/demo-vault" "$T/ig3"; cd "$T/ig3"; cp "$MESH" tools/mesh.py; bad=0
EC=$(ls sources/P001-*/P001-003-*.md); KC=$(ls findings/K001-*.md)
sed -i 's/^## Codes$/## Codes\n- corrected:: 2027-01-05 — the capacity is 4.1, not 4.2, read again from the table/' $EC
python3 tools/mesh.py check > k1.txt 2>&1 || true; grep -q "K001: links P001-003, corrected on 2027-01-05 after K001 was last updated (2026-11-20)" k1.txt || bad=1
BRAIN_MESH_READ_ONLY=1 python3 tools/mesh.py ingest P001 > k2.txt 2>&1 || true; grep -q "^  OWED  integrate .*hub or synthesis lines rest on cards corrected since they were written" k2.txt || bad=1
sed -i 's/^updated: .*/updated: 2027-01-06/' $KC; python3 tools/mesh.py check > k3.txt 2>&1 || true; ! grep -q "K001: links P001-003, corrected on" k3.txt || bad=1
[ $bad = 0 ] && pass "a hub or finding that links a card corrected after it was written owes a look, and ingest holds the paper's integrate gate on it" || { grep -i "corrected\|integrate" k1.txt k2.txt k3.txt | head; fail "correction not carried"; }
S3=$(ls -d sources/P001*); python3 - $S3/P001_refs.md <<'PY'
import sys
rows = [("Adams, A.", 2001, "Alpha"), ("Baker, B.", 2002, "Beta"), ("Clark, C.", 2003, "Gamma"), ("Dixon, D.", 2004, "Delta")]
open(sys.argv[1], "w", encoding="utf-8").write("# P001 reference list\n" + "".join(f"\n## {i}\n- authors:: {a}\n- year:: {y}\n- title:: {t} of the films\n- journal:: J. Test\n- kind:: article\n- cited_at:: b000{i}\n" for i, (a, y, t) in enumerate(rows, 1)))
t = open(sys.argv[1], encoding="utf-8").read().replace("## 1\n", "## X\n", 1)
for i in range(2, 5): t = t.replace(f"## {i}\n", f"## {i - 1}\n", 1)
open(sys.argv[1] + ".renumbered", "w", encoding="utf-8").write(t.replace("## X\n", "## 4\n", 1))
PY
python3 tools/mesh.py cite P001 > /dev/null 2>&1 || true; mv $S3/P001_refs.md.renumbered $S3/P001_refs.md; python3 tools/mesh.py cite P001 --update > c5.txt 2>&1 || true
for x in "adams 4 b0001 Alpha" "baker 1 b0002 Beta" "clark 2 b0003 Gamma" "dixon 3 b0004 Delta"; do set -- $x; R=$(ls references/R*-$1-*.md)
  grep -q "^# .*$4 of the films" $R && [ "$(grep -c '^- cited_by:: \[\[P001\]\] ref' $R)" = 1 ] && grep -q "^- cited_by:: \[\[P001\]\] ref $2 — $3$" $R || bad=1; done
[ $bad = 0 ] && pass "a renumbered list keeps each reference card on its own work, matched by the paragraphs that cite it, its number updated" || { cat c5.txt; grep -H "^# \|cited_by" references/R*-adams-* references/R*-baker-* references/R*-clark-* references/R*-dixon-* || true; fail "renumbered list"; }
cd "$ROOT"
# 2.3.13: a supplement that arrives after one is anchored is added to it, and no id or page a card cites moves
if python3 -c "import pymupdf" 2>/dev/null || python3 -c "import fitz" 2>/dev/null; then
python3 "$MESH" init "$T/sa" "Supplement added" "anchor --si --add" > /dev/null; cd "$T/sa"
python3 - <<'PY'
try: import pymupdf as fitz
except ImportError: import fitz
for name, pages in (("si.pdf", [["Supplementary Table 1: the twelve films.", "Each was swollen in acetonitrile."], ["Supplementary Figure 1: rebinding curves."]]),
                    ("review.pdf", [["Peer Review File. Reviewer 1 asked for a control.", "The authors added the vehicle control."]])):
    doc = fitz.open()
    for lines in pages:
        p = doc.new_page(width=400, height=400)
        for k, t in enumerate(lines): p.insert_text((40, 60 + 40 * k), t, fontsize=9)
    doc.save(name)
PY
echo 'The films were tested at three temperatures.' > note.txt
python3 tools/mesh.py anchor P001 note.txt > /dev/null; python3 tools/mesh.py anchor P001 --si si.pdf > /dev/null
S=sources/P001/P001_SI_text.md; before=$(grep -o '.*\^s[0-9]*' $S); last=$(grep -o '\^s[0-9]*' $S | tail -1 | tr -d '^s')
bad=0
python3 tools/mesh.py anchor P001 --si review.pdf > o.txt 2>&1 && bad=1; grep -q -- "--si --add" o.txt || bad=1
[ $bad = 0 ] && pass "a second plain --si is still refused, and the refusal names --si --add" || { cat o.txt; fail "--si refusal"; }
printf 'film,thickness_nm\nfilm A,200\n' > dilutions.csv
python3 tools/mesh.py anchor P001 --si --add review.pdf dilutions.csv > o.txt || { cat o.txt; fail "--si --add ran"; }
bad=0
[ "$(grep -o '.*\^s[0-9]*' $S | head -n "$(echo "$before" | wc -l)")" = "$before" ] || bad=1
first_new=$(grep "Reviewer 1" $S | grep -o '\^s[0-9]*' | tr -d '^s'); [ "$((10#$first_new))" = "$((10#$last + 1))" ] || bad=1
grep -q "^## Page 3$" $S && [ "$(grep -c '^## Page' $S)" = 3 ] || bad=1
grep -q "Added .*: pages 3-3: review.pdf\." $S || bad=1
[ "$(python3 -c "
try: import pymupdf as fitz
except ImportError: import fitz
print(len(fitz.open('sources/P001/P001_SI.pdf')))")" = 3 ] || bad=1
grep -q "^P001_SI-dilutions.csv " ledger/checksums.txt && [ -f sources/P001/P001_SI-dilutions.csv ] || bad=1
[ "$(grep -c '^P001_SI.pdf ' ledger/checksums.txt)" = 1 ] || bad=1
[ $bad = 0 ] && pass "--si --add appends a PDF's pages and paragraphs after the last, keeps every earlier id, and seals a data file" || { cat o.txt; cat $S; fail "--si --add"; }
bad=0
python3 tools/mesh.py anchor P001 --si --add dilutions.csv > o.txt 2>&1 && bad=1; grep -q "already stored" o.txt || bad=1
python3 tools/mesh.py anchor P002 --si --add review.pdf > o.txt 2>&1 && bad=1; grep -q "no supplement anchored yet" o.txt || bad=1
python3 tools/mesh.py anchor P001 --add review.pdf > o.txt 2>&1 && bad=1; grep -q "adds to a source's supplement" o.txt || bad=1
[ $bad = 0 ] && pass "--si --add refuses a data file already stored, a source with no supplement, and --add without --si" || { cat o.txt; fail "--si --add refusals"; }
cd "$ROOT"
fi

# 2.3.14: calibration. Every conclusion states what would count for and against it; the tool pairs each line with the
# evidence cards that name its variables, a reader judges each pair once, a pair reopens only when one side changes,
# and the standing is worked out from the judgements. On the demonstration brain: imprinted polymer films.
rm -rf "$T/cal"; cp -r "$ROOT/demo-vault" "$T/cal"; cd "$T/cal"; cp "$MESH" tools/mesh.py; export BRAIN_MESH_NO_MARK=1; rm -f ledger/calibration.md
git init -q . && git config user.email t@example.org && git config user.name t
cadd() { python3 - "$@" <<'PY'
import glob, sys
f = glob.glob(sys.argv[1])[0]; t = open(f, encoding="utf-8").read()
t = t.replace("\n## Codes\n", "\n## Codes\n" + "".join(f"- {l}\n" for l in sys.argv[2:]), 1); open(f, "w", encoding="utf-8").write(t)
PY
}
cdel() { python3 - "$@" <<'PY'
import glob, sys
f = glob.glob(sys.argv[1])[0]; t = open(f, encoding="utf-8").read()
for l in sys.argv[2:]: assert f"- {l}\n" in t, l; t = t.replace(f"- {l}\n", "", 1)
open(f, "w", encoding="utf-8").write(t)
PY
}
schema() { python3 - "$1" <<'PY'
import json, sys
d = json.load(open("MESH.json", encoding="utf-8")); d["schema"] = int(sys.argv[1]); json.dump(d, open("MESH.json", "w", encoding="utf-8"), indent=1)
PY
}
cq() { python3 - "$@" <<'PY'
import sys; sys.path.insert(0, "tools"); import mesh as M
m = M.Mesh("."); V = M.calib_view(m); B = V.B; a = sys.argv[1:]
if a[0] == "pairs": print(" ".join(f"{e}{'*' if 'sealed run' in w else ''}" for e, w in sorted(B.pairs(a[1], int(a[2])).items())))           # the pairs owed on a line (0: on the card as a whole)
elif a[0] == "possible": print(" ".join(sorted(B.possible(a[1], int(a[2])))))                                                                 # a variable named, a condition of the line not
elif a[0] == "label": print(V.label(a[1], int(a[2]) if len(a) > 2 else None))                 # against the literature
elif a[0] == "labelown": print(V.label(a[1], int(a[2]) if len(a) > 2 else None, lit=False))    # with the brain's own results
elif a[0] == "sig": print(V.signature(a[1], int(a[2]) if len(a) > 2 else None))
elif a[0] == "siglit": print(V.signature(a[1], int(a[2]) if len(a) > 2 else None, True))
elif a[0] == "reopened": print(" ".join(sorted(e["eid"] for e in V.reopened(a[1], int(a[2])))))
elif a[0] == "lines": print(" ".join(f"{l['n']}:{l['key']}" for l in B.lines[a[1]]))
PY
}
# the seeds: a card that cites evidence for or against itself has judged those pairs, and has a standing from the first run
f2edit "findings/K001-*.md" "- against::
" "- against:: [[P002-004]] — no fall on heating in acetonitrile
"
python3 tools/mesh.py build > b0.txt 2>&1; bad=0; L=ledger/calibration.md
grep -q "^calibration: 10 judgements read from the cards' own lines" b0.txt || bad=1   # the finding's five, the gap's one, and four the hypothesis takes through the finding it explains
grep -q "^- [0-9-]* | K001 | 0 | - | P001-003 | literature | supports | card | card | [0-9a-f]\{8\} | cited on the card before calibration$" $L && grep -q "^- [0-9-]* | K001 | 0 | - | P002-004 | literature | contradicts | card | card | " $L && grep -q "| K001 | 0 | - | P003-001 | own | supports | card | card | " $L || bad=1
python3 tools/mesh.py calibrate standing K001 > s0.txt; grep -q "^  against the literature: contested · independent sources for 1 (P001), against 1 (P002)$" s0.txt && grep -q "^  with the brain's own results (E001): contested · independent sources for 2 (P001 | the brain's own), against 1 (P002)$" s0.txt \
  && grep -q "^  on the card as a whole" s0.txt && grep -q "^    contradicts P002-004 .* by card (pair proposed by the card): cited on the card before calibration$" s0.txt && grep -q "^    supports    P003-001 .* by card (the brain's own result: E001) " s0.txt || bad=1
[ ! -e ledger/calibration-moves.md ] || bad=1   # the first run sets the starting position and logs no move
python3 tools/mesh.py build > b0b.txt 2>&1; ! grep -q "^calibration:" b0b.txt && [ "$(grep -c '^- ' $L)" = 10 ] || bad=1
[ $bad = 0 ] && pass "a card's own support and counter-evidence lines are taken as judged by the card, once, and give every conclusion a standing from the first run" || { cat b0.txt s0.txt $L; fail "calibration: seeding"; }
# through a finding: a hypothesis that explains a finding takes the evidence on the finding's support line as its own, for it; the finding's counter-evidence is not carried over
grep -q "^- [0-9-]* | H001 | 0 | - | P001-003 | literature | supports | card | card | [0-9a-f]\{8\} | cited on the card before calibration, through K001$" $L && grep -q "| H001 | 0 | - | P003-002 | own | supports | card | card | .*, through K001$" $L \
  && [ "$(grep -c '| H001 | .* through K001$' $L)" = 4 ] && ! grep -q "| H001 | 0 | - | P002-004 |" $L || bad=1
python3 tools/mesh.py calibrate standing H001 > s0h.txt; grep -q "^  against the literature: supported · independent sources for 1 (P001), against 0 · through K001$" s0h.txt && grep -q "^  with the brain's own results (E001): supported · independent sources for 2 (P001 | the brain's own), against 0 · through K001$" s0h.txt \
  && grep -q "^    supports    P001-004 .* by card (pair proposed by the card): cited on the card before calibration, through K001$" s0h.txt || bad=1
python3 tools/mesh.py show H001 | grep -q "^STANDING against the literature: supported · independent sources for 1, against 0 · through K001 · " || bad=1
[ $bad = 0 ] && pass "a hypothesis that explains a finding takes the cards on the finding's support line as supporting it, recorded as its own judgement through the finding" || { cat s0h.txt $L; fail "calibration: through a finding"; }
sed -i 's/^- against:: .*$/- against::/' findings/K001-*.md
# the tests below start from a hypothesis nothing is judged against: it is taken off the finding here, and what a card takes through a finding is tested again with the theories
sed -i 's/^- explains:: \[\[K001-capacity-falls-on-heating-in-water\]\], /- explains:: /' hypotheses/H001-*.md; grep -q "^- explains:: \[\[X001-" hypotheses/H001-*.md || fail "calibration: the fixture"
# the line: an error where it cannot be indexed, in either format
cadd "findings/K001-*.md" "expects:: — for: nothing is named" "expects:: [[P001-003]] — for: a card is no variable" "expects:: [[binding-capacity]] | [[P001-004]] = 3 — for: a card is no condition" "expects:: [[binding-capacity]] — against: only what counts against"
cadd "sources/P001-*/P001-005-*.md" "expects:: [[film-thickness]] — for: on an observation card"
cadd "hypotheses/H001-*.md" "expects:: [[film-thickness]] — for: the film thins again on cooling"
for sc in 1 2; do
  schema $sc; (python3 tools/mesh.py check || true) > k$sc.txt 2>&1
  grep -q "^ERROR K001: 'expects:: — for: nothing is named': it names no variable" k$sc.txt && grep -q "^ERROR K001: 'expects:: \[\[P001-003\]\].*names the variable P001-003, which is not a concept card" k$sc.txt \
    && grep -q "^ERROR K001: 'expects:: .*names the condition P001-004, which is not a concept card" k$sc.txt && grep -q "^ERROR K001: 'expects:: \[\[binding-capacity\]\] — against.*it has no 'for:' part" k$sc.txt \
    && grep -q "^ERROR P001-005: 'expects::' belongs on a theory, hypothesis, finding, tension, contradiction or gap card, not on an evidence card of type observation" k$sc.txt \
    && grep -q "^warn  H001: 'expects:: \[\[film-thickness\]\].*a hypothesis says what would count against it" k$sc.txt || bad=$sc
done
[ $bad = 0 ] && pass "a faulty expects line is an error in both formats" || { cat k$bad.txt; fail "calibration: check of the expects line (format $bad)"; }
schema 1
cdel "findings/K001-*.md" "expects:: — for: nothing is named" "expects:: [[P001-003]] — for: a card is no variable" "expects:: [[binding-capacity]] | [[P001-004]] = 3 — for: a card is no condition" "expects:: [[binding-capacity]] — against: only what counts against"
cdel "sources/P001-*/P001-005-*.md" "expects:: [[film-thickness]] — for: on an observation card"
cdel "hypotheses/H001-*.md" "expects:: [[film-thickness]] — for: the film thins again on cooling"
# pairs: owed where the card names the line's variable and every condition of the line; dropped by a conflicting when; possible, and never owed, where a condition is not named
KL="expects:: [[binding-capacity]] | [[solvent]] = [[water]] — for: the capacity at 45 °C is well below the capacity at 25 °C; against: the capacity at 45 °C is within error of the capacity at 25 °C"
cadd "findings/K001-*.md" "$KL"
cadd "hypotheses/H001-*.md" "expects:: [[binding-capacity]] | [[solvent]] = [[water]]; [[temperature]] = 25 degC — for: after heating and cooling the capacity is back at its starting value; against: it stays near the value at 45 °C" "expects:: [[film-thickness]] — for: the film thins again on cooling; against: it stays thick"
python3 tools/mesh.py build > b1.txt 2>&1; P=" $(cq pairs K001 1) "; has() { case "$P" in *" $1 "*) ;; *) echo "not paired: $1"; bad=1;; esac; }
has P001-003; has P001-004; has P003-002; [ ! -e ledger/calibration-moves.md ] || bad=1   # writing a line moves the card's own judgements to it, and moves no standing
case "$P" in *"P002-002"*|*"P002-003"*|*"P003-004"*|*"P001-005"*) bad=1;; esac   # acetonitrile, and a card of another variable
case "$P" in *"P003-040"*) bad=1;; esac; [ "$(cq possible K001 1)" = "P003-040" ] || bad=1   # the model names the variable and no solvent: a possible pair, and not owed
python3 tools/mesh.py calibrate pairs K001 --n 50 > p1.txt; ! grep -q "P003-040" p1.txt && grep -A2 "^  [0-9]*\. P003-003 \[observation\]" p1.txt | grep -q "note: its value is of binding-capacity$" && grep -A2 "^  [0-9]*\. P001-006 \[oddity\]" p1.txt | grep -q "note: it names binding-capacity on its concepts line only, with no value of it$" \
  && [ "$(grep -n '^  [0-9]*\. P003-003 ' p1.txt | cut -d: -f1)" -lt "$(grep -n '^  [0-9]*\. P001-006 ' p1.txt | cut -d: -f1)" ] && grep -q "^  line 1 (expects): binding-capacity | solvent = water — for: the capacity at 45 °C" p1.txt \
  && grep -q "^  owed on the line: 2 · possible, a condition not stated: 1$" p1.txt && grep -q "^Pairs owed: 3 in this scope, .* Possible, a condition not stated: 1 (not owed; \`--possible\` lists them)\.$" p1.txt \
  && grep -q "value:: binding-capacity = " p1.txt && grep -Eq "^Size of this list: [0-9]+ characters, about [0-9]+ tokens\.$" p1.txt || bad=1
python3 tools/mesh.py calibrate pairs K001 --possible > p1p.txt; grep -q "^Possible pairs: 1 in this scope\. " p1p.txt && grep -q "^  owed on the line: 2 · possible, a condition not stated: 1$" p1p.txt \
  && grep -A2 "^  1\. P003-040 \[model\]" p1p.txt | grep -q "note: it names binding-capacity on its concepts line only, with no value of it; condition not stated: solvent$" && grep -q "^A possible pair is not owed\." p1p.txt || bad=1
python3 tools/mesh.py calibrate pairs G002 --possible | grep -q "^No pair is possible here\.$" || bad=1
python3 tools/mesh.py calibrate > c0.txt; grep -q "^Pairs possible, a condition not stated: 1, on 1 line\. A card that names a variable of a line and leaves a condition of the line unnamed is not owed, is not counted against the ceiling and holds no paper back; \`mesh.py calibrate pairs --possible\` lists them" c0.txt || bad=1
python3 tools/mesh.py health | grep -q "^Calibration, possible, a condition not stated: 1\. Each of these evidence cards names a variable of a conclusion's line and leaves a condition of that line unnamed: it is not owed, " || bad=1
git add -A; git commit -qm "expectation lines"; python3 tools/mesh.py sync --no-push > "$T/sy0.txt" 2>&1; grep -q "^Calibration, possible, a condition not stated: 1\. " "$T/sy0.txt" && grep "^Calibration owed: " "$T/sy0.txt" | grep -qv "possible" || bad=1   # on a line of its own, apart from what is owed
grep -q "^- [0-9-]* | K001 | 1 | [0-9a-f]\{8\} | P001-003 | literature | supports | card | card | " $L || bad=1   # with a line, the card's own judgement belongs to the line its evidence is paired with
[ $bad = 0 ] && pass "a pair is owed where the card names the line's variable and every condition, is dropped by a conflicting when, and is possible and not owed where a condition is not named" || { echo "$P"; cat p1.txt p1p.txt c0.txt; fail "calibration: pairs"; }
# a numeric condition is read as numbers on both sides: a number, a list, a range, a bound or a mix, and n for any number; the card meets the line where the two overlap; a value that cannot be read keeps the pair, marked
XL="expects:: [[binding-capacity]] | [[temperature]] = 45 — for: the capacity is lower in the hotter bath; against: it is the same as in the cooler one"
cadd "tensions/X001-*.md" "$XL"
python3 - > nf.txt 2>&1 <<'PY' || bad=1
import glob, sys
sys.path.insert(0, "tools"); import mesh as M
f = glob.glob("sources/P001-*/P001-004-*.md")[0]; orig = open(f, encoding="utf-8").read(); was = "- when:: [[temperature]] = 45 degC\n"; assert was in orig
x = glob.glob("tensions/X001-*.md")[0]; xorig = open(x, encoding="utf-8").read(); xwas = "[[temperature]] = 45 — for:"; assert xwas in xorig
cases = [("45", c, w) for c, w in [   # the card's side, against a line that gives one number
             ("45", "meets"), ("45 (the hotter bath)", "meets"), ("25", "excludes"), ("25 and 45", "meets"), ("45 and 60", "meets"), ("25, 45 and 60", "meets"), ("45, 50, 55 and 60", "meets"), ("25 and 60", "excludes"),
             ("50 to 60", "excludes"), ("40 to 60", "meets"), ("25 and 50 to 60", "excludes"), ("25 and 40 to 60", "meets"), ("25 to 60", "meets"), ("n (any temperature)", "meets"), ("45 or more (any hotter bath)", "meets"),
             ("45 degC", "meets"), ("25 degC", "excludes"), ("40 to 60 degC", "meets"), ("warm", "unread"), ("45 degC after 25 degC", "unread")]]
cases += [("40 or more", "25 and 45", "meets"), ("40 or more", "25", "excludes"), ("40 or more", "50 to 60", "meets"), ("40 or more", "n (any temperature)", "meets"), ("40 or more", "45 or more (any hotter bath)", "meets"), ("40 or more", "warm", "unread"),   # the line's side: a bound
          ("40 to 60", "50 to 70", "meets"), ("40 to 60", "25", "excludes"), ("40 to 60", "61 and 70", "excludes"), ("40 to 60", "45 or more (any hotter bath)", "meets"), ("40 to 60", "n (any temperature)", "meets"),   # a range
          ("at most 30", "25 to 45", "meets"), ("at most 30", "45", "excludes"), ("45 and 60", "60", "meets"), ("45 and 60", "25 and 50", "excludes"),   # an upper bound, a list
          ("45 degC", "50 to 60", "excludes"), ("45 degC", "45 or more (any hotter bath)", "meets")]
bad = 0
try:
    for line, form, want in cases:
        open(x, "w", encoding="utf-8").write(xorig.replace(xwas, f"[[temperature]] = {line} — for:")); open(f, "w", encoding="utf-8").write(orig.replace(was, f"- when:: [[temperature]] = {form}\n"))
        B = M.calib_base(M.Mesh(".")); note = B.pairs("X001", 1).get("P001-004")
        got = "excludes" if note is None else "unread" if note.endswith("; its value for the condition could not be read: temperature") else "meets"
        if got != want or "P001-004" in B.possible("X001", 1): bad = 1; print(f"a card that says temperature = {form} against a line that says {line}: {got}, not {want}")
finally:
    open(f, "w", encoding="utf-8").write(orig); open(x, "w", encoding="utf-8").write(xorig)
sys.exit(bad)
PY
python3 tools/mesh.py calibrate pairs X001 --n 50 > nf2.txt; grep -A2 "^  [0-9]*\. P003-003 \[observation\]" nf2.txt | grep -q "note: its value is of binding-capacity; its value for the condition could not be read: temperature$" || bad=1   # 25 degC after 45 degC: two numbers in no form that is read, so the card stays, marked
grep -q "^  [0-9]*\. P001-004 " nf2.txt && ! grep -q "^  [0-9]*\. P001-003 " nf2.txt || bad=1   # 45 degC meets the line; 25 degC is another temperature
(python3 tools/mesh.py check || true) > nf3.txt 2>&1; ! grep -q "X001: 'expects:: .*cannot be read" nf3.txt || bad=1
f2edit "tensions/X001-*.md" "[[temperature]] = 45 — for:" "[[temperature]] = 4.5 x 10^1 — for:"
(python3 tools/mesh.py check || true) > nf4.txt 2>&1; grep -q "^warn  X001: 'expects:: .*: the condition temperature = 4.5 x 10^1 holds a number in a form that cannot be read, so no card is excluded by it: write a number (= 2), a list (= 2 and 3), a range (= 2 to 30) or a bound (= 2 or more, = at most 3), with any note in brackets$" nf4.txt || bad=1
f2edit "tensions/X001-*.md" "[[temperature]] = 4.5 x 10^1 — for:" "[[temperature]] = 45 — for:"
cdel "tensions/X001-*.md" "$XL"
[ $bad = 0 ] && pass "a numeric condition is read on both sides as a number, a list, a range, a bound or a mix of them, a card meets a line where the two overlap, n meets any number, and a value that cannot be read keeps the pair, marked, and never drops it" || { cat nf.txt nf2.txt; grep X001 nf3.txt nf4.txt; fail "calibration: numeric conditions"; }
# cited by the card itself: an evidence card a conclusion links in its own text is a pair of it whatever it names, listed first and marked, and owed until it is judged
[ "$(cq pairs K001 0)" = "P002-004" ] || bad=1   # the finding's text sets the acetonitrile result beside it, and no line of the card judges it; the four cards on its support line are judged by that line
grep -B6 "^  1\. P002-004 \[observation\]" p1.txt | grep -q "^  the card as a whole: evidence it links in its own text, owed on none of its lines$" && grep -q "^  owed on the card as a whole: 1$" p1.txt \
  && grep -A2 "^  1\. P002-004 " p1.txt | grep -q "note: cited by the card itself, in its text: 'Water only\. In acetonitrile the capacity does not fall (P002-004), though that study used a different method\.'$" || bad=1
grep -q "^Pairs never judged: [0-9]*, on [0-9]* lines\? and [0-9]* cards\? as a whole; [0-9]* of them cited by the card itself\." c0.txt || bad=1
python3 tools/mesh.py calibrate standing K001 > s0k.txt; grep -q "^    owed: 1 never judged, cited by the card itself: P002-004$" s0k.txt || bad=1
python3 tools/mesh.py calibrate pairs H001 --n 50 > p1h.txt; grep -q "note: cited by the card itself, in its text: 'P001-005 · bears: the swelling step measured: 18% thickening" p1h.txt || bad=1   # on a line of the list a hypothesis sweeps in: what the card says it bears
[ "$(cq pairs G002 0)" = "" ] && [ "$(cq pairs X001 0)" = "" ] || bad=1   # the card a gap arose from and the sides of a tension are its subject, not cited for or against it
f2edit "hypotheses/H001-*.md" "· bears: the independent acetonitrile baseline at 25 °C" "· bears: irrelevant here — another solvent"; case " $(cq pairs H001 0) " in *" P002-002 "*) bad=1;; esac   # a swept line the card calls irrelevant is no citation
f2edit "hypotheses/H001-*.md" "· bears: irrelevant here — another solvent" "· bears: the independent acetonitrile baseline at 25 °C"; case " $(cq pairs H001 0) " in *" P002-002 "*) ;; *) bad=1;; esac
python3 tools/mesh.py calibrate judge K001 P002-004 outside "another solvent: the finding is of water" --by reader-a > j0.txt; grep -q "^calibrate judge: recorded: P002-004 outside K001 (the card as a whole), by reader-a\.$" j0.txt \
  && grep -q "| K001 | 0 | - | P002-004 | literature | outside | reader-a | card | " $L && [ "$(cq pairs K001 0)" = "P002-004" ] && ! python3 tools/mesh.py calibrate pairs K001 | grep -q "P002-004" || bad=1   # judged: still a pair, no longer owed
[ $bad = 0 ] && pass "an evidence card a conclusion links in its own text is a pair of it whatever it names, listed first, marked cited by the card itself, and owed until judged" || { cat p1.txt p1h.txt s0k.txt j0.txt; fail "calibration: cited by the card itself"; }
# a conclusion nothing is judged against is not called untested: its line says so and gives the card's own grade; an expectation line that exists and that no evidence is judged against is untested
python3 tools/mesh.py calibrate standing G002 > s0g.txt; grep -q "^  against the literature: nothing is judged here yet · the card's own grade: confirmed, graded 2026-11-20$" s0g.txt && ! grep -q "untested" s0g.txt || bad=1
python3 tools/mesh.py show X001 | grep -q "^STANDING against the literature: nothing is judged here yet · the card's own grade: explained, graded 2026-11-20 · states no expectation line$" || bad=1
python3 tools/mesh.py calibrate standing H001 > s0u.txt; grep -q "^  against the literature: nothing is judged here yet · the card's own grade: supported, graded 2026-11-20$" s0u.txt && [ "$(grep -c '^    against the literature: untested · independent sources for 0, against 0$' s0u.txt)" = 2 ] || bad=1
python3 tools/mesh.py ask "is the loss of capacity on heating reversible" | grep -A1 "^H001 \[hypothesis, supported\] " | grep -q "^  standing against the literature: nothing is judged here yet · the card's own grade: supported, graded 2026-11-20 · [0-9]* owed$" || bad=1
cp gaps/G002-*.md "$T/g2.md"; sed -i '/^- graded:: /d' gaps/G002-*.md
python3 tools/mesh.py calibrate standing G002 | grep -q "^  against the literature: nothing is judged here yet · the card's own status: confirmed (no graded:: line dates it)$" || bad=1
cp "$T/g2.md" "$(ls gaps/G002-*.md)"
python3 tools/mesh.py calibrate standing K001 | grep -q "^  against the literature: supported · independent sources for 1 (P001), against 0$" || bad=1   # a card with judgements is said as before
[ $bad = 0 ] && pass "a conclusion nothing is judged against is not called untested: its standing says so and gives the card's own grade with its date, and an expectation line no evidence is judged against is untested" || { cat s0g.txt s0u.txt; python3 tools/mesh.py show X001 | grep STANDING; fail "calibration: nothing judged yet"; }
# a run's cards are paired with every line of the hypothesis its experiment tests, whatever they measure
P=" $(cq pairs H001 2) "; has P001-005; has "P003-001*"; has "P003-003*"
python3 tools/mesh.py calibrate pairs H001 --n 50 | grep -q "note: from a sealed run of E001, which tests H001" || bad=1
[ $bad = 0 ] && pass "a run's cards pair with the tested hypothesis without a shared variable" || { echo "$P"; fail "calibration: a run's cards"; }
# each verdict, and the label after it, by the one rule
J() { python3 tools/mesh.py calibrate judge "$@"; }
lab() { [ "$(cq label H001 1)" = "$1" ] || { echo "label against the literature after $2: $(cq label H001 1), not $1"; bad=1; }; }
own() { [ "$(cq labelown H001 1)" = "$1" ] || { echo "label with the brain's own results after $2: $(cq labelown H001 1), not $1"; bad=1; }; }
N=$(cq pairs H001 1 | wc -w); lab "untested, $N owed" "nothing"
J H001 P003-002 outside "the value at 45 °C, before any cooling" --line 1 --by reader-a > j1.txt; lab "untested, $((N-1)) owed" outside
J H001 P003-040 unclear "a line through two points says nothing of a cycle" --line 1 --by reader-a > j2.txt; lab "untested, $((N-2)) owed" unclear
J H001 P003-003 supports "3.8 after cooling, within error of the 4.0 it started at" --line 1 --by reader-a > j3.txt; own "supported, $((N-3)) owed" supports; lab "untested, $((N-3)) owed" "a result of the brain's own"
J H001 P001-003 narrows "holds for films read after 60 minutes; the card gives no later reading" --line 1 --by reader-a > j4.txt; lab "untested, narrowed, $((N-4)) owed" narrows; own "supported, narrowed, $((N-4)) owed" narrows
J H001 P003-001 contradicts "invented for the test: taken as a value after the cycle" --line 1 --by reader-b > j5.txt; own "contested, narrowed, $((N-5)) owed" contradicts; lab "untested, narrowed, $((N-5)) owed" "a second result of the brain's own"
grep -q "^- [0-9-]* | H001 | 1 | [0-9a-f]\{8\} | P003-003 | own | supports | reader-a | tool | [0-9a-f]\{8\} | 3.8 after cooling, within error of the 4.0 it started at$" $L && grep -q "| H001 | 1 | [0-9a-f]* | P001-003 | literature | narrows | reader-a | tool |" $L || bad=1
grep -q "the evidence is the brain's own result (E001), so the standing against the literature does not move" j3.txt || bad=1
J H001 P003-003 supports "" --line 1 > e1.txt 2>&1 && bad=1; grep -q "a judgement needs its reason" e1.txt || bad=1
J H001 P003-003 proves "it does" --line 1 > e2.txt 2>&1 && bad=1; grep -q "'proves' is not a verdict (supports, contradicts, narrows, outside, unclear)" e2.txt || bad=1
J H001 P001-007 supports "the authors say so" --line 1 > e3.txt 2>&1 && bad=1; grep -q "P001-007 is a card of type claim: a judgement is of a live observation, model or oddity card" e3.txt || bad=1
J H001 P003-004 supports "no line named" > e4.txt 2>&1 && bad=1; grep -q "H001 has 2 expectation lines.*say which with --line" e4.txt || bad=1
python3 tools/mesh.py calibrate standing H001 > s1.txt; grep -q "^    against the literature: untested, narrowed · independent sources for 0, against 0$" s1.txt && grep -q "^    with the brain's own results (E001): contested, narrowed · independent sources for 1 (the brain's own), against 1 (the brain's own)$" s1.txt \
  && grep -q "^    owed: $((N-5)) ($((N-5)) never judged, 0 reopened)$" s1.txt && grep -q "^    supports    P003-003 .* by reader-a (the brain's own result: E001): 3.8 after cooling" s1.txt || bad=1
python3 tools/mesh.py show H001 > sh.txt; grep -q "^STANDING against the literature: untested, narrowed · independent sources for 0, against 0 · " sh.txt && grep -q "^STANDING with the brain's own results (E001): contested, narrowed · independent sources for 1, against 1$" sh.txt || bad=1
python3 tools/mesh.py ask "is the loss of capacity on heating reversible" | grep -A2 "^H001 \[hypothesis, supported\] " > ak.txt; grep -q "^  standing against the literature: untested, narrowed" ak.txt && grep -q "^  standing with the brain's own results (E001): contested, narrowed" ak.txt || bad=1
[ $bad = 0 ] && pass "each verdict is recorded with its reason, reader and date, and the label follows by the fixed rule, against the literature and apart from it with the brain's own results" || { cat j*.txt e*.txt s1.txt sh.txt ak.txt; fail "calibration: verdicts and labels"; }
# a move is logged when a judgement changes a label or a count of independent sources, and only then
M=ledger/calibration-moves.md
[ "$(grep -c '^- ' $M)" = 3 ] && grep -q "^- [0-9-]* | H001 | with the brain's own results | untested → supported; independent sources for 0 → 1, against 0 → 0; against the literature it stays untested | line 1: untested → supported; .* | P003-003 supports on line 1 (the brain's own: E001), by reader-a: " $M \
  && grep -q "| H001 | against the literature | untested → untested, narrowed; independent sources for 0 → 0, against 0 → 0; with the brain's own results: supported → supported, narrowed; " $M \
  && grep -q "| H001 | with the brain's own results | supported, narrowed → contested, narrowed; independent sources for 1 → 1, against 0 → 1; against the literature it stays untested, narrowed |" $M \
  && ! grep -q "| H001 | against the literature | .*cont" $M && grep -q "^moved: .* H001 | with the brain's own results | untested → supported" j3.txt && ! grep -q "^moved" j1.txt || bad=1   # a result of the brain's own never moves the standing against the literature
J H001 P003-003 supports "3.8 after cooling, within error of the 4.0 it started at" --line 1 --by reader-a > j6.txt; grep -q "already recorded" j6.txt && [ "$(grep -c '^- ' $M)" = 3 ] || bad=1
python3 tools/mesh.py calibrate moved > mv.txt; grep -q "^Standings moved: 3 " mv.txt && grep -q "^Text to be revised by a reader (1)" mv.txt && grep -q "^- H001 \[hypothesis, updated 2026-11-20; moved " mv.txt || bad=1
python3 tools/mesh.py calibrate moved --since 2999-01-01 | grep -q "^Standings moved since 2999-01-01: 0 " || bad=1
sed -i "s/^updated: 2026-11-20$/updated: $(date +%F)/" hypotheses/H001-*.md; python3 tools/mesh.py calibrate moved | grep -q "^Text to be revised by a reader (0)" || bad=1
grep -q "^status: supported$" hypotheses/H001-*.md || bad=1   # the tool changes no conclusion's status
[ $bad = 0 ] && pass "a move is logged once, as a move of the standing it moved" || { cat $M mv.txt j6.txt; fail "calibration: moves"; }
# a table of judgements is recorded whole or not at all
n0=$(grep -c '^- ' $L)
printf '| conclusion | evidence | verdict | reason | line | by |\n|---|---|---|---|---|---|\n| K001 | P003-003 | supports | back at 3.8 after cooling, from 1.4 | 1 | reader-c |\n| K001 | P003-040 | agrees | the line fits | 1 | reader-c |\n| K001 | P009-001 | supports | no such card | 1 | reader-c |\n' > tab.md
J --from tab.md > t1.txt 2>&1 && bad=1; grep -q "is refused whole, and nothing of it is recorded; 2 faulty rows" t1.txt && grep -q "^  line 4: 'agrees' is not a verdict" t1.txt && grep -q "^  line 5: 'P009-001' is not an evidence card" t1.txt && [ "$(grep -c '^- ' $L)" = "$n0" ] || bad=1
printf '| conclusion | evidence | verdict | reason | line | by |\n|---|---|---|---|---|---|\n| K001 | P003-003 | outside | the value after cooling, not at 45 °C | 1 | reader-c |\n| [[K001]] | P003-040 | unclear | a model, not a measurement | | |\n' > tab.md
J --from tab.md --by reader-d > t2.txt 2>&1 || bad=1; grep -q "^calibrate judge: 2 judgements recorded, 0 already recorded" t2.txt && grep -q "| K001 | 1 | [0-9a-f]* | P003-040 | own | unclear | reader-d | possible |" $L || bad=1   # the model was a possible pair of that line: the ledger says so
printf 'K001\tP001-006\toutside\tone film, a transient\t1\treader-c\n' > tab.tsv; J --from tab.tsv > t3.txt 2>&1 && grep -q "1 judgement recorded" t3.txt || bad=1
[ $bad = 0 ] && pass "a table of judgements with a faulty row is refused whole, with the rows named, and a sound one is recorded" || { cat t1.txt t2.txt t3.txt; fail "calibration: --from"; }
# a judged pair stays judged; it reopens only when one side changes
[ -z "$(cq reopened K001 1)" ] && [ "$(cq label K001 1)" = "supported" ] || bad=1
python3 tools/mesh.py build > b2.txt 2>&1; [ -z "$(cq reopened K001 1)$(cq reopened H001 1)" ] || bad=1
sed -i 's/^- concepts:: \(.*\)$/- concepts:: \1, [[swelling]]/' sources/P001-*/P001-003-*.md; python3 tools/mesh.py build > /dev/null 2>&1; [ -z "$(cq reopened K001 1)" ] || bad=2
J K001 P002-003 narrows "holds in water; in acetonitrile nothing falls" --line 1 --by reader-b > j7.txt; [ -z "$(cq reopened K001 1)" ] || bad=3
[ $bad = 0 ] && pass "a judged pair stays judged after build, after a concepts change and after another judgement" || { fail "calibration: a judged pair did not stay judged ($bad)"; }
sed -i 's/\(- value:: \[\[binding-capacity\]\] = \)4\.2/\14.4/' sources/P001-*/P001-003-*.md; [ "$(cq reopened K001 1)" = "P001-003" ] || bad=1
python3 tools/mesh.py calibrate pairs K001 > p2.txt; grep -B3 "note: reopened: the evidence card has changed in what it reports; it was judged supports on .* by card" p2.txt | grep -q "^  1\. P001-003 " || bad=1   # reopened pairs come first
[ "$(cq label K001 1)" = "supported, narrowed, 1 owed" ] || bad=1
J K001 P001-003 supports "4.4 at 25 °C against 1.3 at 45 °C" --line 1 --by reader-a > /dev/null; [ -z "$(cq reopened K001 1)" ] || bad=1
cadd "sources/P001-*/P001-004-*.md" "corrected:: 2026-12-02 — the published correction gives 1.5, not 1.3"; [ "$(cq reopened K001 1)" = "P001-004" ] || bad=2
J K001 P001-004 supports "1.5 at 45 °C is still well below 4.4" --line 1 --by reader-a > /dev/null
cadd "sources/P003-*/P003-own-*.md" "retracted:: 2026-12-03 — withdrawn for the test"; [ "$(cq reopened K001 1)" = "P003-001 P003-002 P003-003 P003-040" ] || bad=3
cdel "sources/P003-*/P003-own-*.md" "retracted:: 2026-12-03 — withdrawn for the test"; [ -z "$(cq reopened K001 1)" ] || bad=4
python3 - <<'PY'
import glob
f = glob.glob("findings/K001-*.md")[0]; t = open(f, encoding="utf-8").read(); a = "the capacity at 45 °C is well below the capacity at 25 °C"; assert a in t
open(f, "w", encoding="utf-8").write(t.replace(a, "the capacity at 45 °C is less than half the capacity at 25 °C", 1))
PY
R=$(cq reopened K001 1 | wc -w); [ "$R" -ge 6 ] && python3 tools/mesh.py calibrate standing K001 | grep -q "REOPENED: the line's text has changed" || bad=5
RH=$(cq reopened H001 1 | wc -w); [ "$RH" = 1 ] && python3 tools/mesh.py calibrate | grep -q "Pairs reopened: $((R+RH))\." || bad=6   # the changed value reopened the hypothesis's judgement of that card too
[ $bad = 0 ] && pass "a judged pair reopens after a changed value, a correction, a retraction of its source and a changed line, and is listed first" || { cat p2.txt; python3 tools/mesh.py calibrate standing K001; fail "calibration: reopening ($bad)"; }
python3 tools/mesh.py calibrate reopen H001 > ro.txt; grep -q "every judgement of 1 conclusion is reopened (H001)" ro.txt && [ "$(cq reopened H001 1 | wc -w)" = 5 ] || { cat ro.txt; fail "calibration: reopen on demand"; }
pass "calibrate reopen reopens every judgement of a conclusion for a full reassessment"
# a retired evidence card: its judgements leave the standing and are listed as withdrawn, once
S0="$(cq sig H001 1)"; cadd "sources/P003-*/P003-001-*.md" "retired:: a duplicate of P003-003, for the test"
python3 tools/mesh.py calibrate > c1.txt; grep -q "^Evidence withdrawn: 2: " c1.txt && grep -q "P003-001 on H001 line 1 (it was judged contradicts on " c1.txt || bad=1
[ "$S0" = "('contested, narrowed', 1, 1)" ] && [ "$(cq sig H001 1)" = "('supported, narrowed', 1, 0)" ] || bad=1
python3 tools/mesh.py build > b3.txt 2>&1; grep -q "^calibration: 0 judgements read from the cards' own lines and 2 withdrawn with their evidence.*; 1 standing moved" b3.txt && [ "$(grep -c ' | withdrawn | tool | ' $L)" = 2 ] || bad=1
grep -q "| H001 | with the brain's own results | contested, narrowed → supported, narrowed; .* | evidence withdrawn: P003-001 retired or gone$" $M || bad=1
python3 tools/mesh.py build > /dev/null 2>&1; [ "$(grep -c ' | withdrawn | tool | ' $L)" = 2 ] || bad=1
[ $bad = 0 ] && pass "a retired evidence card is withdrawn: its judgements leave the standing, are listed, and are recorded once" || { cat c1.txt b3.txt $M; fail "calibration: evidence withdrawn"; }
# a reader's pair the tool did not propose counts in the miss rate; a sweep shows what the pairing left out
python3 tools/mesh.py calibrate sweep --n 1 > w1.txt; C1=$(sed -n '3s/ .*//p' w1.txt); grep -q "^  last swept: never$" w1.txt && grep -q "^  close it: mesh.py calibrate swept $C1 --by <who>$" w1.txt && grep -Eq "^Size of this list: [0-9]+ characters" w1.txt || bad=1
python3 tools/mesh.py calibrate swept $C1 --by reader-a > w2.txt; grep -q "^calibrate swept: $C1 swept on $(date +%F) by reader-a" w2.txt && grep -q "| $C1 | 0 | - | \* | - | swept | reader-a |" $L || bad=1
python3 tools/mesh.py calibrate sweep --n 50 > w3.txt; [ "$(grep -c '^  last swept: never$' w3.txt)" = 4 ] && [ "$(grep '^  last swept: ' w3.txt | tail -1)" = "  last swept: $(date +%F) by reader-a" ] || bad=1   # the one swept comes last
sed -n '/^K001 /,/^  close it/p' w3.txt > w4.txt; grep -q "^  candidates the pairing did not propose: " w4.txt && grep -q "^    P002-002 \[observation\].* · of a source it rests on; names binding-capacity$" w4.txt && ! grep -q "^    P001-004 " w4.txt || bad=1   # dropped by its solvent, so offered to the sweep; a paired card is not
python3 tools/mesh.py calibrate | grep -q "^Miss rate of the pairing: 1 of [0-9]* judgements that support, contradict or narrow were on pairs the tool had not proposed" || bad=1   # K001 against P002-003, above
J K001 P002-002 contradicts "invented for the test: read as a value in water" --line 1 --by reader-b > j8.txt; grep -q "the tool had not proposed this pair, which counts in the miss rate" j8.txt && grep -q "| K001 | 1 | [0-9a-f]* | P002-002 | literature | contradicts | reader-b | reader |" $L || bad=1
python3 tools/mesh.py calibrate | grep -q "^Miss rate of the pairing: 2 of [0-9]* judgements .* had not proposed ([0-9]*%); 0 of them were on a possible pair, " || bad=1
J K001 P003-040 narrows "invented for the test: the fit holds for films read after 60 minutes" --line 1 --by reader-b > j9.txt; grep -q "this was a possible pair (a condition of the line not stated on the card), which counts in the miss rate" j9.txt && grep -q "| K001 | 1 | [0-9a-f]* | P003-040 | own | narrows | reader-b | possible |" $L || bad=1
python3 tools/mesh.py calibrate | grep -q "^Miss rate of the pairing: 3 of [0-9]* judgements .*; 1 of them was on a possible pair, which is what it costs to owe a pair only where every condition of the line is named\. Swept: " || bad=1
python3 tools/mesh.py calibrate standing K001 | grep -q "^    narrows     P003-040 .* by reader-b (the brain's own result: E001) (a possible pair: a condition of the line not stated): invented for the test" || bad=1
[ $bad = 0 ] && pass "a reader's unproposed pair and a judgement on a possible pair count in the miss rate, and a sweep lists what the pairing did not propose until it is closed" || { cat w1.txt w2.txt w4.txt j8.txt j9.txt; python3 tools/mesh.py calibrate; fail "calibration: sweep and miss rate"; }
# what is owed: calibrate, health, sync and weekly
python3 tools/mesh.py calibrate > c2.txt; O=$(sed -n 's/^Pairs never judged: \([0-9]*\),.*Pairs reopened: \([0-9]*\)\..*/\1 \2/p' c2.txt); set -- $O; NV=$1; RO=$2
grep -q "^Conclusions that state no expectation line: 3 of 5 (finding 0 of 1, gap 2 of 2, hypothesis 0 of 1, tension 1 of 1)" c2.txt && grep -q "^Ceiling: none set, so nothing is enforced (\`calibration_ceiling\` in MESH.json; only the user sets it)\.$" c2.txt && [ "$NV" -gt 0 ] && [ "$RO" -gt 0 ] || bad=1
CL="Calibration owed: 3 of 5 conclusions state no expectation line; $NV pairs never judged; $RO reopened; 2 judgements withdrawn with their evidence\. "
python3 tools/mesh.py health > h1.txt; grep -q "^$CL" h1.txt || bad=1
git add -A; git commit -qm "calibration test"; python3 tools/mesh.py sync --no-push > sy1.txt 2>&1; grep -q "^$CL" sy1.txt || bad=1
python3 tools/mesh.py weekly > wk.txt; head -1 wk.txt | grep -q "conclusions_with_no_expectation_line=3; calibration_pairs_owed=$((NV+RO)); " && grep -q "^## Calibration (since calibration began)$" wk.txt && grep -q "^5\. Owed: $CL" wk.txt && grep -q "^1\. Standings that moved: [0-9]*$" wk.txt \
  && grep -q "^  - [0-9-]* | H001 | with the brain's own results | untested → supported" wk.txt && grep -q "^Text to be revised by a reader: " wk.txt || bad=1
[ $bad = 0 ] && pass "calibrate, health, sync and weekly say what is owed, and weekly lists every move since the last weekly line" || { cat c2.txt wk.txt; grep "^Calibration" h1.txt sy1.txt; fail "calibration: what is owed"; }
# the ceiling: unset, nothing is enforced; set by the user and passed, no new paper is started
ccap() { python3 - "$1" <<'PY'
import json, sys
d = json.load(open("MESH.json", encoding="utf-8"))
if sys.argv[1] == "none": d.pop("calibration_ceiling", None)
else: d["calibration_ceiling"] = int(sys.argv[1])
json.dump(d, open("MESH.json", "w", encoding="utf-8"), indent=1)
PY
}
[ "$(python3 tools/mesh.py id P 2>&1)" = "P004" ] || bad=1
ccap 2; python3 tools/mesh.py id P > g1.txt 2>&1 && bad=1; grep -q "^id P: stopped\. $((NV+RO)) pairs of a conclusion's line and an evidence card wait for a judgement ($NV never judged, $RO reopened), over the ceiling of 2 (\`calibration_ceiling\` in MESH.json)" g1.txt && grep -q "mesh.py calibrate pairs" g1.txt && grep -q "Only the user changes the ceiling" g1.txt || bad=1
echo "A new paper's text, long enough to anchor as one paragraph of a source." > new.txt; python3 tools/mesh.py anchor P004 new.txt > g2.txt 2>&1 && bad=1; grep -q "^anchor P004: stopped" g2.txt && [ ! -e sources/P004 ] || bad=1
python3 tools/mesh.py health | grep -q "^Calibration owed: .* OVER THE CEILING of 2 (\`calibration_ceiling\` in MESH.json): no new paper can be started until the pairs are judged\.$" || bad=1
python3 tools/mesh.py id L > /dev/null 2>&1 || bad=1
ccap $((NV+RO)); [ "$(python3 tools/mesh.py id P 2>&1)" = "P004" ] || bad=1
cadd "tensions/X001-*.md" "expects:: [[binding-capacity]] | [[film-thickness]] = 200 nm — for: a film of that thickness loses as much; against: it loses less"   # every card that names the capacity is now a possible pair of this line, and none is owed
python3 tools/mesh.py calibrate > c2p.txt; grep -q "^Pairs possible, a condition not stated: [1-9][0-9]*, on 1 line\. " c2p.txt && grep -q "^Pairs never judged: $NV," c2p.txt && [ "$(python3 tools/mesh.py id P 2>&1)" = "P004" ] || bad=1   # possible pairs are not counted against the ceiling
cdel "tensions/X001-*.md" "expects:: [[binding-capacity]] | [[film-thickness]] = 200 nm — for: a film of that thickness loses as much; against: it loses less"
ccap none; [ "$(python3 tools/mesh.py id P 2>&1)" = "P004" ] || bad=1
[ $bad = 0 ] && pass "the ceiling unset enforces nothing and set stops a new paper, and possible pairs are not counted against it" || { cat g1.txt g2.txt; fail "calibration: the ceiling"; }
# the digest for one source, and the file of judgements its reader leaves in the paper's folder
python3 tools/mesh.py calibrate digest P002 > d1.txt; grep -q "^Digest for P002 (García et al\. (2023)\|^Digest for P002 (" d1.txt && ! grep -Eq "^  [0-9]+\. P00[13]-" d1.txt && grep -Eq "^Size of this list: [0-9]+ characters, about [0-9]+ tokens\.$" d1.txt && grep -q "^What the results of P002 did to the theories and hypotheses, as judged so far" d1.txt || bad=1
ND=$(grep -Ec "^  [0-9]+\. P002-" d1.txt); grep -q "^Digest for P002 .* $ND pairs\? to judge" d1.txt || bad=1
cadd "gaps/G002-*.md" "expects:: [[film-thickness]] | [[solvent]] = [[acetonitrile]] — for: a film thickness measured in acetonitrile at 25 and at 45 °C"
cadd "sources/P002-*/P002-003-*.md" "concepts:: [[film-thickness]]"
python3 tools/mesh.py calibrate digest P002 > d2.txt; grep -q "^G002 \[gap, " d2.txt && grep -A3 "^G002 " d2.txt | grep -q "line 1 (expects): film-thickness | solvent = acetonitrile" || bad=1
D=$(ls -d sources/P002-*/); printf '| conclusion | evidence | verdict | reason | line | by |\n|---|---|---|---|---|---|\n| G002 | P002-003 | outside | the card gives a capacity, no thickness | 1 | |\n' > "${D}P002_calibration.md"
python3 tools/mesh.py calibrate | grep -q "^Files of judgements not yet taken in: sources/P002-.*/P002_calibration.md" || bad=1
git add -A; git commit -qm "a paper's judgements"; python3 tools/mesh.py sync --no-push > "$T/sy2.txt" 2>&1 || bad=1; cp "$T/sy2.txt" sy2.txt
grep -q "^calibration: sources/P002-.*/P002_calibration.md taken in: 1 judgement recorded, 0 already recorded\.$" sy2.txt && grep -q "| G002 | 1 | [0-9a-f]* | P002-003 | literature | outside | reader of P002 | tool |" $L && [ -z "$(git status --porcelain | grep -v ' sy2.txt$')" ] || bad=1
python3 tools/mesh.py sync --no-push > sy3.txt 2>&1; ! grep -q "taken in" sy3.txt && [ "$(grep -c '| G002 | 1 | .* | P002-003 | literature | outside' $L)" = 1 ] || bad=1
printf '| G002 | P002-002 | perhaps | not a verdict | 1 | |\n' >> "${D}P002_calibration.md"; python3 tools/mesh.py sync --no-push > sy4.txt 2>&1 || true
grep -q "^calibration: sources/P002-.*/P002_calibration.md is not taken in: line 4: 'perhaps' is not a verdict" sy4.txt && ! grep -q "P002-002 | perhaps" $L || bad=1
sed -i '$d' "${D}P002_calibration.md"
[ $bad = 0 ] && pass "digest lists only what the source bears on, and a paper's file of judgements is taken in by sync, once, or refused whole" || { cat d1.txt d2.txt sy2.txt sy3.txt sy4.txt; fail "calibration: digest and a paper's file"; }
# a theory's or hypothesis's prediction that names its variable is an expectation line too, in a vault of either format; one that cannot be read is said by calibrate, and in format 1 not by check
(python3 tools/mesh.py check || true) > k3a.txt 2>&1
PL="predicts:: [[binding-capacity]] = 4.0 ± 0.3 mg g-1 — when [[temperature]] = 25 degC, [[solvent]] = [[water]]; computed; from E1"
cadd "hypotheses/H001-*.md" "$PL"
for sc in 2 1; do
  schema $sc; [ "$(cq lines H001)" = "1:predicts 2:expects 3:expects" ] || bad=$sc
  P=" $(cq pairs H001 1) "; has P001-003; case "$P" in *" P001-004 "*|*" P002-002 "*) bad=$sc;; esac   # paired as any line is: the variable, both conditions named, and no other temperature or solvent
  [ "$(cq labelown H001 2 | sed 's/, [0-9]* owed//')" = "supported, narrowed" ] || bad=$sc   # the lines below it keep their judgements: a line is known by its text, not its number
  python3 tools/mesh.py calibrate standing H001 | grep -q "^  line 1 (predicts): binding-capacity = 4.0 ± 0.3 mg g-1 — when temperature = 25 degC, solvent = water; computed; from E1$" || bad=$sc
done
(python3 tools/mesh.py check || true) > k3.txt 2>&1; ! grep -q "is not understood\|from E1" k3.txt && diff <(grep -v "^check: \|H001" k3a.txt) <(grep -v "^check: \|H001" k3.txt) > /dev/null || bad=3
! python3 tools/mesh.py calibrate | grep -q "^Prediction lines that cannot be read" || bad=3
cadd "hypotheses/H001-*.md" "predicts:: the capacity comes back on cooling; plausible" "predicts:: [[P001-003]] rises — when [[solvent]] = [[water]]; deduced"
[ "$(cq lines H001)" = "1:predicts 2:predicts 3:expects 4:expects" ] || bad=4   # the one that names no variable is no line; the one whose variable is no concept is a line that pairs with nothing
python3 tools/mesh.py calibrate > c3.txt; grep -q "^Prediction lines that cannot be read as an expectation line, or that pair with nothing: 2$" c3.txt && grep -q "^  H001: 'predicts:: the capacity comes back on cooling; plausible': it names no variable as a link, so it is no expectation line" c3.txt \
  && grep -q "^  H001: 'predicts:: P001-003.* rises — when solvent = water; deduced': it names P001-003, which is no concept card: no evidence card can name it, so the line pairs with nothing$" c3.txt || bad=4
(python3 tools/mesh.py check || true) > k3b.txt 2>&1; ! grep -q "predicts" k3b.txt && [ "$(grep -c '^ERROR' k3b.txt)" = "$(grep -c '^ERROR' k3a.txt)" ] || bad=5   # format 1: check says nothing of a prediction line, as before
[ $bad = 0 ] && pass "a prediction that names its variable is read as an expectation line in a vault of either format, a line keeps its judgements when another is written above it, and one that cannot be read is said by calibrate and not by a format-1 check" || { cat k3.txt c3.txt; grep predicts k3b.txt; cq lines H001; fail "calibration: predicts as a line ($bad)"; }
cdel "hypotheses/H001-*.md" "$PL" "predicts:: the capacity comes back on cooling; plausible" "predicts:: [[P001-003]] rises — when [[solvent]] = [[water]]; deduced"
# theories and hypotheses carry their mathematics
cp hypotheses/H001-*.md "$T/h1.md"; H=$(ls hypotheses/H001-*.md)
python3 - "$H" <<'PY'
import re, sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read(); open(p, "w", encoding="utf-8").write(re.sub(r"## Mathematical statement\n.*?(?=^## )", "", t, flags=re.S | re.M))
PY
(python3 tools/mesh.py check || true) > m1.txt 2>&1; grep -q "^warn  H001: states no mathematics: it has no '## Mathematical statement' section" m1.txt && grep -q "^check: 0 errors" m1.txt || bad=1
python3 tools/mesh.py health | grep -q "^Theories and hypotheses that state no mathematics: 1 of 1 (H001)\. " || bad=1
python3 - "$H" <<'PY'
import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(t.replace("## Connections", "## Mathematical statement\n\nE1: $Q(T) = Q_0 (1 - \\alpha s(T))$\n\n## Connections", 1))
PY
(python3 tools/mesh.py check || true) > m2.txt 2>&1; grep -q "^warn  H001: states no mathematics: its '## Mathematical statement' section lacks a numbered equation and the Symbols: list" m2.txt || bad=2
sed -i 's/^E1: \(.*\)\$$/E1: \1$ — formalised here\n\nSymbols:\n- $Q$: binding capacity, in µmol per g of film/' "$H"
(python3 tools/mesh.py check || true) > m3.txt 2>&1; ! grep -q "states no mathematics" m3.txt && grep -q "^warn  H001: its '## Mathematical statement' section marks no parameter" m3.txt || bad=3
sed -i 's/^- \$Q\$: binding capacity, in µmol per g of film$/&\n\nParameters: no free parameter/' "$H"
cadd "hypotheses/H001-*.md" "expects:: [[binding-capacity]] — for: the capacity follows the thickening; against: it does not; from E2"
(python3 tools/mesh.py check || true) > m4.txt 2>&1; ! grep -q "states no mathematics\|marks no parameter" m4.txt && grep -q "^warn  H001: 'expects:: .*follows 'from E2', and the card's '## Mathematical statement' section states no equation E2" m4.txt || bad=4
sed -i 's/; from E2$/; from E1/' "$H"; (python3 tools/mesh.py check || true) > m5.txt 2>&1; ! grep -q "from E" m5.txt && ! python3 tools/mesh.py health | grep -q "state no mathematics" || bad=5
[ $bad = 0 ] && pass "a theory or hypothesis that states no mathematics is warned about and counted, and a line may name the equation it follows from" || { cat m$bad.txt; fail "calibration: mathematics ($bad)"; }
cp "$T/h1.md" "$H"
# the plan file: the step survives an upgrade, and a plan nobody updates is said
python3 - <<'PY'
import re
t = open("CLAUDE.md", encoding="utf-8").read(); t2 = re.sub(r"\n5\. If the vault has a `PLAN\.md`.*?(?=\n\n)", "", t, flags=re.S)
open("CLAUDE.md", "w", encoding="utf-8").write(t2 + "\nRead PLAN.md every session (the owner's own note).\n")
PY
python3 "$MESH" upgrade . > /dev/null; grep -q "^5\. If the vault has a \`PLAN.md\` at its root, read it after the first sync and update it before the last: change the$" CLAUDE.md && grep -q "theories, hypotheses or what to do next, read it\.$" CLAUDE.md && grep -q "the owner's own note" CLAUDE.md || bad=1
! python3 tools/mesh.py health | grep -q "^PLAN.md" || bad=1
printf '# The plan\n\n## Steps\n\n1. Measure the thickness in acetonitrile: open\n\n## Log\n\n- 2026-01-05 the plan was written\n' > PLAN.md; git add -A; git commit -qm "cards and a plan"
python3 tools/mesh.py health > h3.txt; grep -q "^PLAN.md: the plan has not been updated since 2026-01-05, and the cards were last committed on $(git log -1 --format=%cs)\. " h3.txt || bad=2
python3 tools/mesh.py sync --no-push 2>&1 | grep -q "^PLAN.md: the plan has not been updated since 2026-01-05" || bad=3
printf -- '- %s step 1 reported\n' "$(date +%F)" >> PLAN.md; ! python3 tools/mesh.py health | grep -q "^PLAN.md" || bad=4
[ $bad = 0 ] && pass "an upgrade keeps the step that sends every session to the vault's plan, and health and sync say when the plan has not been updated" || { cat h3.txt; grep -n "PLAN" CLAUDE.md; fail "the plan file ($bad)"; }
# experiments feed calibration, and the two repairs
printf -- '---\ntype: dataset\nstatus: open\nupdated: 2026-12-01\n---\n# Capacities of an unrelated film series\n\n**What it is.** Binding capacities of films nobody in this brain has used.\n\n## Codes\n- id:: D060\n- name:: Unrelated film series\n- concepts:: [[binding-capacity]], [[imprinted-polymer-film]]\n' > data-sets/D060-unrelated-film-series.md
python3 tools/mesh.py experiment new H001 > x1.txt 2>&1; E1=$(grep -o "E0[0-9][0-9]" x1.txt | head -1); F1=$(ls experiments/$E1-*.md)
sed -n '/^## Data$/,/^## Code$/p' "$F1" > x1d.txt; grep -q "^- \[\[D050\]\] " x1d.txt && ! grep -q "D060" x1d.txt && grep -q "^- uses:: \[\[D050\]\] — the data$" "$F1" && ! grep -q "^- uses:: \[\[D060\]\]" "$F1" || bad=1   # D050 is the data the hypothesis names; D060 only shares a concept
python3 tools/mesh.py experiment new "Does the film thin again in acetonitrile?" --concepts binding-capacity > x2.txt 2>&1; E2=$(grep -o "E0[0-9][0-9]" x2.txt | head -1)
sed -n '/^## Data$/,/^## Code$/p' experiments/$E2-*.md | grep -q "^- (no data-set card is linked from the cards this rests on or from their sources: name the data here" && ! grep -q "^- uses:: \[\[D0" experiments/$E2-*.md || bad=2   # the sweep above it still lists every data set of the brain; the Data section names none
[ $bad = 0 ] && pass "experiment new suggests only the data and code linked from the cards the hypothesis cites or from their sources" || { cat x1d.txt; fail "experiment new: data and code ($bad)"; }
python3 - "$F1" <<'PY'
import re, sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
def setsec(name, body):
    global t
    t = re.sub(r"(^## " + re.escape(name) + r"\s*\n)(.*?)(?=^## )", lambda m: m.group(1) + "\n" + body + "\n\n", t, count=1, flags=re.S | re.M)
setsec("Analysis plan", "**Primary statistic.** Capacity after cooling.\n**Secondary.** Nothing.\n**Threshold.** At least 3.5.")
setsec("Registered predictions", "- Under [[H001]]: at least 3.5 after cooling.\n- Under the rival: below 2.")
setsec("Decision rule", "Supports at 3.5 or more, refutes below 2, otherwise inconclusive.")
open(p, "w", encoding="utf-8").write(t)
PY
python3 tools/mesh.py experiment register $E1 > x3.txt 2>&1 || { cat x3.txt; fail "calibration: register"; }
mkdir -p "$T/calrun"; printf 'print("capacity after cooling: 3.8")\n' > "$T/calrun/run.py"; printf 'capacity after cooling: 3.8\n' > "$T/calrun/summary.txt"; printf 'a\tb\n1\t2\n' > "$T/calrun/table.tsv"; printf 'python 3\n' > "$T/calrun/environment.txt"; printf 'note one\n' > "$T/calrun/notes.md"
python3 tools/mesh.py experiment run $E1 --from "$T/calrun" > x4.txt 2>&1 && bad=1; grep -q "^experiment run: no output file found; name it with --log <file> .*the folder has 2)\. The run folder holds: environment.txt, notes.md, run.py, summary.txt, table.tsv$" x4.txt || bad=1
rm "$T/calrun/notes.md"; python3 tools/mesh.py experiment run $E1 --from "$T/calrun" > x5.txt 2>&1 || bad=2
PR=$(grep -o "^P0[0-9][0-9]" x5.txt | head -1); grep -q "^experiment run: taking summary.txt as the run's output" x5.txt && grep -q "capacity after cooling: 3.8 \^b" sources/$PR-*/${PR}_text.md || bad=2
grep -q "^The run's cards, once written, are judged with \`mesh.py calibrate digest $PR\`; the hypothesis it tests is always among the conclusions listed\.$" x5.txt || bad=3
[ $bad = 0 ] && pass "experiment run takes the one text file that is neither code nor a data table, lists the files where it cannot tell, and sends the run's cards to the digest" || { cat x4.txt x5.txt; fail "experiment run: the output file ($bad)"; }
RD=$(ls -d sources/$PR-*/); printf -- '---\ntype: observation\nstatus: measured\nupdated: %s\n---\n# The rerun gives a swelling ratio of 1.18 at 45 °C\n\nThe rerun gives a swelling ratio of 1.18 at 45 °C in water.\n\n**Source:** the run output\n\n## Codes\n- id:: %s-001\n- anchor:: [[%s_text#^b0001]]\n- loc:: "capacity after cooling: 3.8"\n- concepts:: [[swelling]]\n' "$(date +%F)" "$PR" "$PR" > "${RD}$PR-001-swelling-ratio.md"
python3 tools/mesh.py build > b4.txt 2>&1; python3 tools/mesh.py calibrate digest $PR > d3.txt; grep -q "^H001 \[hypothesis" d3.txt && grep -q "note: from a sealed run of $E1, which tests H001" d3.txt || { cat b4.txt d3.txt; fail "calibration: a new run's cards are paired with the hypothesis its experiment tests"; }
pass "the cards of a newly sealed run appear in its digest against the hypothesis the experiment tests"
# untested lines become proposed experiments: drafted, never registered or run
cadd "data-sets/D050-*.md" "holds:: variables = [[film-thickness]] by ellipsometry at each step — the run folder's README"
python3 tools/mesh.py calibrate untested > u1.txt; grep -A4 "^H001 " u1.txt > u2.txt; grep -q "^  line 2 (expects): film-thickness — for: the film thins again on cooling" u2.txt && grep -q "^  held data could test it: D050 (" u2.txt && grep -q "mesh.py experiment new H001 --expects 2$" u2.txt && ! grep -q "line 1 (expects): binding-capacity" u1.txt || bad=1
python3 tools/mesh.py calibrate untested --data D050 > u3.txt; grep -q "^Data set D050: the untested lines it could test\.$" u3.txt && grep -q "^  line 2 (expects): film-thickness" u3.txt || bad=1
python3 tools/mesh.py calibrate untested --data D060 | grep -q "^Expectation lines of theories and hypotheses that no judgement supports or contradicts: 0$" && python3 tools/mesh.py calibrate untested --since 2999-01-01 | grep -q "(none carded since that date)" || bad=1
R0=$(cat ledger/registrations.txt); python3 tools/mesh.py experiment new H001 --expects 2 > x6.txt 2>&1 || bad=1; E3=$(grep -o "E0[0-9][0-9]" x6.txt | head -1); F3=$(ls experiments/$E3-*.md)
grep -q "^status: proposed$" "$F3" && grep -q "show what \[\[H001\]\] expects (its expectation line 2, untested when this card was drafted)? If it holds: the film thins again on cooling\. If it does not: it stays thick\.$" "$F3" \
  && grep -q "^- If \[\[H001\]\] holds: the film thins again on cooling\.$" "$F3" && grep -q "^- If it does not: it stays thick\.$" "$F3" && grep -q "^- tests:: \[\[H001\]\] — its expectation line 2" "$F3" \
  && grep -q "^- drafted_from:: H001 line 2 ([0-9a-f]\{8\}) — film-thickness — for: " "$F3" && grep -q "^- uses:: \[\[D050\]\] — the data$" "$F3" && [ "$(cat ledger/registrations.txt)" = "$R0" ] && grep -q "nothing is registered and nothing is run by this" x6.txt || bad=1
python3 tools/mesh.py experiment new H001 --expects 9 > x7.txt 2>&1 && bad=1; grep -q "H001 has no expectation line 9" x7.txt || bad=1
python3 tools/mesh.py experiment register $E3 > x8.txt 2>&1 && bad=1; grep -q "fill ## Analysis plan, ## Decision rule first" x8.txt || bad=1
(python3 tools/mesh.py check || true) > k4.txt 2>&1; grep -q "^check: 0 errors" k4.txt || bad=1
[ $bad = 0 ] && pass "an untested expectation line that held data could test is drafted as an experiment card marked proposed, and nothing is registered or run" || { cat u1.txt x6.txt x7.txt x8.txt "$F3"; grep ERROR k4.txt; fail "calibration: untested lines"; }
unset BRAIN_MESH_NO_MARK; cd "$ROOT"

# 2.3.14: data against theory. Each result is set against every account at once, and the judgements on record say
# what it did: it separates two rival accounts, every account predicts it, an account forbids it, no account bears on
# it, or pairs still wait. The brain's own results are kept apart from the literature's in every standing.
rm -rf "$T/cal2"; cp -r "$ROOT/demo-vault" "$T/cal2"; cd "$T/cal2"; cp "$MESH" tools/mesh.py; export BRAIN_MESH_NO_MARK=1; rm -f ledger/calibration.md; bad=0
# these tests are of two theories written here: the demonstration hypothesis is taken off the finding it explains and its swept list is put back to unweighed, so that it judges and cites nothing
sed -i -e 's/^- explains:: \[\[K001-capacity-falls-on-heating-in-water\]\], /- explains:: /' -e 's/ · bears: .*$/ · bears: ?/' hypotheses/H001-*.md; grep -q "^- explains:: \[\[X001-" hypotheses/H001-*.md || fail "data against theory: the fixture"
python3 tools/mesh.py spaces define medium "What the film sits in: the solvent and its temperature." > /dev/null; python3 tools/mesh.py spaces define material "The polymer film and what it is made of." > /dev/null; python3 tools/mesh.py spaces define response "What the film does: how much it binds." > /dev/null
theory() { mkdir -p theories; cat > "theories/$1-$2.md" <<CARD  # a fresh clone has no theories folder: git keeps no empty folder
---
type: theory
status: active
updated: 2026-12-01
---
# $3

**Core claim.** $3.

## Mathematical statement

E1: \$Q(T) = Q_0 (1 - \\alpha s(T))\$ — formalised here

Symbols:
- \$Q\$: binding capacity, in µmol per g of film
- \$s\$: fractional thickening of the film (dimensionless)

Parameters:
- \$\\alpha\$: fitted

## Codes
- id:: $1
- concepts:: [[binding-capacity]], [[swelling]]
- graded:: 2026-12-01 active — written for the test
$4
CARD
}
theory T001 capacity-loss-is-swelling "Capacity loss on heating is solvent uptake swelling the network" "- expects:: [[binding-capacity]] | [[solvent]] = [[acetonitrile]] — for: heating leaves the capacity unchanged; against: heating lowers the capacity; from E1"
theory T002 capacity-loss-is-thermal-damage "Capacity loss on heating is thermal damage to the cavities" "- rivals:: [[T001]] — one says the solvent decides, the other that heat alone does
- expects:: [[binding-capacity]] | [[solvent]] = [[acetonitrile]] — for: heating lowers the capacity; against: heating leaves the capacity unchanged"
python3 tools/mesh.py build > b0.txt 2>&1; grep -q "^check: 0 errors" b0.txt || { cat b0.txt; fail "data against theory: the fixture does not build"; }
J() { python3 tools/mesh.py calibrate judge "$@"; }; L=ledger/calibration.md; M=ledger/calibration-moves.md
cq2() { python3 - "$@" <<'PY'
import sys; sys.path.insert(0, "tools"); import mesh as M
m = M.Mesh("."); V = M.calib_view(m); a = sys.argv[1:]
if a[0] == "lit": print(V.signature(a[1], None, True))
elif a[0] == "own": print(V.signature(a[1], None, False))
elif a[0] == "outcome": print(M.calib_outcome(m, a[1])[0])
PY
}
# the brain's own result against a theory: the standing against the literature stays where it was
J T002 P003-004 contradicts "our own films hold 3.9 in acetonitrile" --by reader-a > j1.txt
[ "$(cq2 lit T002)" = "('untested', 0, 0)" ] && [ "$(cq2 own T002)" = "('contradicted', 0, 1)" ] || bad=1
grep -q "| T002 | 1 | [0-9a-f]* | P003-004 | own | contradicts | reader-a | tool |" $L && [ "$(grep -c '^- ' $M)" = 1 ] && grep -q "^- [0-9-]* | T002 | with the brain's own results | untested → contradicted; independent sources for 0 → 0, against 0 → 1; against the literature it stays untested | " $M || bad=1
python3 tools/mesh.py calibrate standing T002 > s1.txt; grep -q "^  against the literature: untested · independent sources for 0, against 0$" s1.txt && grep -q "^  with the brain's own results (E001): contradicted · independent sources for 0, against 1 (the brain's own)$" s1.txt || bad=1
python3 tools/mesh.py theories > th.txt 2>&1; grep -q "^T002 against the literature: untested · " th.txt && grep -q "^T002 with the brain's own results (E001): contradicted · " th.txt && grep -q "^T001 against the literature: nothing is judged here yet · the card's own grade: active, graded 2026-12-01 · [0-9]* owed$" th.txt && ! grep -q "^T001 with the brain's own" th.txt || bad=1
[ $bad = 0 ] && pass "an own result that contradicts a theory leaves its standing against the literature unchanged and shows on the second line, with its experiment" || { cat j1.txt s1.txt th.txt $M; fail "calibration: the brain's own result"; }
# the same result from a literature source moves the first line
J T002 P002-004 contradicts "no change on heating in acetonitrile, p = 0.41" --by reader-a > j2.txt
[ "$(cq2 lit T002)" = "('contradicted', 0, 1)" ] && [ "$(cq2 own T002)" = "('contradicted', 0, 2)" ] && grep -q "^- [0-9-]* | T002 | against the literature | untested → contradicted; independent sources for 0 → 0, against 0 → 1; with the brain's own results: contradicted (label unchanged); independent sources for 0 → 0, against 1 → 2 | " $M || bad=1
grep -q "| T002 | 1 | [0-9a-f]* | P002-004 | literature | contradicts |" $L || bad=1
# the brain's own results are one group however many runs, and no group of the literature's; a source's kind put right is followed
J T002 P003-040 contradicts "invented for the test: a second card of the same run" --by reader-a > /dev/null; [ "$(cq2 own T002)" = "('contradicted', 0, 2)" ] && [ "$(cq2 lit K001)" = "('supported', 1, 0)" ] && [ "$(cq2 own K001)" = "('supported', 2, 0)" ] || bad=2
cp sources/P003-*/P003-own-*.md "$T/p3.md"; cp experiments/E001-*.md "$T/e1.md"
sed -i 's/^- kind:: own-result$/- kind:: paper/; /^- experiment:: /d' sources/P003-*/P003-own-*.md; sed -i '/^- results:: /d' experiments/E001-*.md
[ "$(cq2 lit K001)" = "('supported', 2, 0)" ] && [ "$(cq2 lit T002)" = "('contradicted', 0, 2)" ] || bad=3
cp "$T/p3.md" sources/P003-*/P003-own-*.md; cp "$T/e1.md" experiments/E001-*.md; [ "$(cq2 lit K001)" = "('supported', 1, 0)" ] || bad=3
[ $bad = 0 ] && pass "the same result from a literature source moves the standing against the literature; own results are one group, and a source's kind put right is followed" || { cat j2.txt $M; fail "calibration: literature against own ($bad)"; }
# the four outcomes, from the judgements on record
J T001 P002-004 supports "no change on heating in acetonitrile, as it predicts" --by reader-a > /dev/null       # T001 predicts it, its rival forbids it
J T001 P002-002 supports "3.9 at 25 °C, the baseline both accounts expect" --by reader-a > /dev/null; J T002 P002-002 supports "3.9 at 25 °C, the baseline both accounts expect" --by reader-a > /dev/null
J T001 P003-004 unclear "one temperature only" --by reader-a > /dev/null                                    # T002 forbids it (above), and no rival is judged to predict it
J T001 P002-003 supports "3.7 at 45 °C, within error of 3.9" --by reader-a > /dev/null                       # T002 not judged
for x in "P002-004 separates" "P002-002 predicted by all" "P003-004 forbidden" "P002-003 not judged yet" "P001-005 unexplained" "P001-003 unexplained"; do set -- $x; e=$1; shift; [ "$(cq2 outcome $e)" = "$*" ] || { echo "$e: $(cq2 outcome $e), not $*"; bad=1; }; done
python3 tools/mesh.py calibrate data P002 > d1.txt; sed -n '/^P002-004 /,/^$/p' d1.txt > d1a.txt
grep -q "^Data against theory: the results of P002, each set against every expectation line of a theory or hypothesis it is paired with\. 4 cards: separates 1 · predicted by all 1 · unexplained 1 · not judged yet 1\.$" d1.txt || bad=1
grep -q "value:: binding-capacity = no significant change" d1a.txt && grep -q "^  T001 \[theory\] line 1 (expects): binding-capacity | solvent = acetonitrile — for: heating leaves the capacity unchanged.* → supports, by reader-a on $(date +%F)$" d1a.txt \
  && grep -q "^  T002 \[theory\] line 1 (expects): .* → contradicts, by reader-a on " d1a.txt && grep -q "^  outcome: separates · T001 predicts it and its rival T002 forbids it · from the literature$" d1a.txt || bad=1
grep -q "^  outcome: predicted by all · every one of the 2 accounts paired with it predicts it (T001, T002), so it discriminates nothing · from the literature$" d1.txt && grep -q "^  T002 \[theory\] line 1 (expects): .* → not judged$" d1.txt && grep -q "^  outcome: not judged yet · 1 of its 2 pairs wait for a judgement · from the literature$" d1.txt || bad=1
python3 tools/mesh.py calibrate data P003 --n 50 > d2.txt; grep -q "^  outcome: forbidden · T002 forbids it, and no rival is judged to predict it · the brain's own result (E001)$" d2.txt || bad=1
python3 tools/mesh.py calibrate data P001 > d3.txt; grep -q "^  outcome: unexplained · no line of a theory or hypothesis is paired with it · from the literature$" d3.txt && grep -q "^  outcome: unexplained · no line of a theory or hypothesis is paired with it; a finding, tension, contradiction or gap is paired with it (K001) · from the literature$" d3.txt || bad=1
python3 tools/mesh.py calibrate data --unjudged > d4.txt; grep -q "^P002-003 " d4.txt && ! grep -q "^P002-004 \|^P001-005 " d4.txt && python3 tools/mesh.py calibrate data --since 2026-12-21 | grep -q "the results carded since 2026-12-21.* 1 card: " || bad=1
python3 tools/mesh.py calibrate digest P002 > d5.txt; grep -q "^  P002-004: separates · T001 predicts it and its rival T002 forbids it · from the literature$" d5.txt && grep -q "^  separates 1 · predicted by all 1 · unexplained 1 · not judged yet 1$" d5.txt || bad=1
[ $bad = 0 ] && pass "a result set against every account separates rivals, is predicted by all, is forbidden, is unexplained or is not judged yet, and the digest of its source says which" || { cat d1.txt d2.txt d3.txt d4.txt; tail -12 d5.txt; fail "calibration: data against theory"; }
# the unexplained results, by the space they were measured in and by variable, with what does not fit and nothing works on
cp tensions/X001-*.md tensions/X002-is-the-thickening-the-cause.md; sed -i 's/^status: .*/status: open/; s/^- id:: X001$/- id:: X002/; /^- explained_by:: /d; /^- resolved_by:: /d' tensions/X002-*.md
python3 tools/mesh.py calibrate unexplained > u1.txt; NU=$(sed -n 's/^Unexplained results: \([0-9]*\) of the 12 observation and oddity cards are paired with no line of a theory or hypothesis (\([0-9]*\) of them the brain.s own results).*/\1 \2/p' u1.txt); set -- $NU
[ "${1:-0}" -ge 6 ] && [ "${2:-0}" -ge 3 ] && grep -q "^## response ([0-9]*)$" u1.txt && grep -q "^## material (1)$" u1.txt && grep -A2 "^## material" u1.txt | grep -q "P001-005 \[observation\] Smith & Jones (2021): The film thickens" && ! grep -q "P002-004\|P002-002" u1.txt || bad=1
grep -q "^Confirmed open contradictions and open tensions that no hypothesis, theory or experiment works on: 1\. " u1.txt && grep -q "^  X002 \[tension\] " u1.txt || bad=1
python3 tools/mesh.py calibrate unexplained --space material > u2.txt; grep -q "^Unexplained results: 1 of the 12 observation and oddity cards measured in material " u2.txt && ! grep -q "^## response" u2.txt || bad=1
python3 tools/mesh.py calibrate unexplained --concept film-thickness | grep -q "^    P001-005 \[observation\] .* = film-thickness = 18 % increase$" || bad=1
python3 tools/mesh.py calibrate unexplained --space nowhere > u3.txt 2>&1 && bad=1; grep -q "'nowhere' is not a space this vault names (medium, material, response)" u3.txt || bad=1
[ $bad = 0 ] && pass "calibrate unexplained lists the results no account is paired with, by space and variable, with the contradictions and tensions nothing works on" || { cat u1.txt u2.txt u3.txt; fail "calibration: unexplained"; }
# the report: what the data did to the theories, counts first
python3 tools/mesh.py calibrate report > r1.txt
grep -q "^1\. Standings that moved: [0-9]*$" r1.txt && grep -q "^  - [0-9-]* | T002 | with the brain's own results | untested → contradicted" r1.txt \
  && grep -q "^2\. Results that separate accounts: 1$" r1.txt && grep -q "^  - P002-004 .* · T001 predicts it and its rival T002 forbids it · from the literature$" r1.txt \
  && grep -q "^3\. Results that an account forbids: 2$" r1.txt && grep -q "^  - P003-004 .* · T002 forbids it, and no rival is judged to predict it · the brain's own result (E001)$" r1.txt \
  && grep -q "^4\. Unexplained results (observation and oddity cards that no line of a theory or hypothesis is paired with): $1, of which $2 the brain's own; the newest:$" r1.txt \
  && grep -q "^5\. Owed: Calibration owed: .* Results set against an account and not judged yet: [0-9]* (\`mesh.py calibrate data --unjudged\`)\.$" r1.txt && grep -q "^6\. Untested lines of theories and hypotheses that held data could test: 0$" r1.txt || bad=1
[ "$(grep -n '^[1-6]\. ' r1.txt | cut -d. -f1 | cut -d: -f2 | tr -d '\n')" = "123456" ] || bad=1
python3 tools/mesh.py calibrate report --n 1 > r2.txt; [ "$(sed -n '/^4\. /,/^5\. /p' r2.txt | grep -c '^  - ')" = 1 ] && sed -n '/^4\. /,/^5\. /p' r2.txt | grep -q "^  … $(($1 - 1)) more$" || bad=1
python3 tools/mesh.py calibrate report --since 2999-01-01 > r3.txt; grep -q "^1\. Standings that moved since 2999-01-01: 0$" r3.txt && grep -q "^2\. Results that separate accounts since 2999-01-01: 0$" r3.txt || bad=1
python3 tools/mesh.py weekly > wk.txt; grep -q "^## Calibration (since calibration began)$" wk.txt && grep -q "^2\. Results that separate accounts: 1$" wk.txt && grep -q "^3\. Results that an account forbids: 2$" wk.txt && grep -q "· the brain's own result (E001)$" wk.txt || bad=1
[ $bad = 0 ] && pass "the calibration report gives, in order, the standings that moved, the results that separate and that an account forbids, the unexplained, what is owed and the untested lines, and weekly includes it" || { cat r1.txt r2.txt r3.txt; fail "calibration: the report"; }
unset BRAIN_MESH_NO_MARK; cd "$ROOT"
# the calibration run as one procedure: the worklist in stage order, a budget, and the record of a closed run
export BRAIN_MESH_NO_MARK=1; cd "$T/cal2"; bad=0; D=$(date +%F)
python3 - "$D" <<'PY'
import glob, os, sys
d = glob.glob("sources/P002-*/")[0]; day = sys.argv[1]
open(os.path.join(d, "P002-050-capacity-3-6-at-60c-acetonitrile.md"), "w", encoding="utf-8").write(
    f"---\ntype: observation\nstatus: measured\nupdated: {day}\n---\n# Binding capacity for analyte X is 3.6 at 60 °C in acetonitrile\n\nBinding capacity for analyte X is 3.6 at 60 °C in acetonitrile.\n\n**Source:** p. 1\n\n## Codes\n- id:: P002-050\n"
    "- value:: [[binding-capacity]] = 3.6\n- when:: [[temperature]] = 60 degC\n- when:: [[solvent]] = [[acetonitrile]]\n- concepts:: [[imprinted-polymer-film]]\n")
open("data-sets/D060-capacities-of-a-second-film-series.md", "w", encoding="utf-8").write(
    f"---\ntype: dataset\nstatus: open\nupdated: {day}\n---\n# Capacities of a second film series at 60 °C\n\n**What it is.** Binding capacities of a second series of films, read at 60 °C in water.\n\n## Codes\n- id:: D060\n- name:: Second film series\n- concepts:: [[binding-capacity]], [[imprinted-polymer-film]]\n")
PY
f2edit "hypotheses/H001-*.md" "## Codes
" "## Codes
- expects:: [[binding-capacity]] | [[solvent]] = [[water]]; [[temperature]] = 60 degC — for: the capacity at 60 °C is below the capacity at 45 °C; against: it is no lower
"
mkdir -p "$T/calrun3"; printf 'capacity at 60 degC in water: 1.1\n' > "$T/calrun3/summary.txt"; printf 'print("capacity at 60 degC in water: 1.1")\n' > "$T/calrun3/run.py"
python3 tools/mesh.py experiment run E001 --from "$T/calrun3" > x1.txt 2>&1 || { cat x1.txt; fail "calibration run: the fixture's run was not sealed"; }; PR=$(grep -o "^P0[0-9][0-9]" x1.txt | head -1)
python3 tools/mesh.py calibrate run --since $D > w1.txt
grep -q "^Calibration run: the worklist, in the order of its stages\. No run has been closed yet\." w1.txt && grep -q "^0\. Take stock: what is new since $D$" w1.txt && grep -q "^   sources carded: 1: P002 (each: \`mesh.py calibrate digest <P###>\`)$" w1.txt \
  && grep -q "^   data-set cards added: 1: D060$" w1.txt && grep -q "^   runs sealed: 1: $PR (of E001) (each: \`mesh.py calibrate data <P###>\`)$" w1.txt || bad=1
grep -q "^2\. New data against theory: " w1.txt && grep -Eq "^   [0-9]+ pairs never judged, about [0-9]+ tokens to print \(\`mesh.py calibrate pairs\`" w1.txt && grep -q "^4\. What changed underneath: " w1.txt && grep -q "^   0 pairs reopened$" w1.txt || bad=1
grep -q "^3\. New data sets: 1 added since $D; untested lines of theories and hypotheses they could test: 1 (\`mesh.py calibrate untested --since $D\`" w1.txt && grep -q "^   D060: H001 line 1: binding-capacity | solvent = water; temperature = 60 degC" w1.txt || bad=1
grep -q "^5\. Premises: not built in this version (there is no premise card yet)$" w1.txt && grep -q "^6\. Standings and measures: the standing of every one of the [0-9]* conclusions is worked out again at each command" w1.txt && grep -Eq "^11\. Sweep: [0-9]+ of [0-9]+ conclusions due" w1.txt && grep -q "^14\. Report: \`mesh.py calibrate report --since $D\`" w1.txt || bad=1
for k in 1 7 8 9 10 12 13; do grep -q "^$k\. [A-Z][a-z ]*: not built in this version" w1.txt || { echo "stage $k"; bad=1; }; done
[ "$(grep -o '^[0-9]*\. ' w1.txt | tr -d '. \n')" = "01234567891011121314" ] || bad=1
[ $bad = 0 ] && pass "calibrate run prints the worklist in stage order, naming the new source, the new data set and the sealed run, and the stages not built" || { cat w1.txt; fail "calibration run: the worklist"; }
python3 tools/mesh.py calibrate run --since $D --budget 300 > w2.txt; set -- $(sed -n 's/^   \([0-9]*\) pairs never judged; \([0-9]*\) printed within the budget of 300 tokens, \([0-9]*\) left as owed and carried to the next run:$/\1 \2 \3/p' w2.txt)
[ "${2:-0}" -ge 1 ] && [ "${3:-0}" -ge 1 ] && [ $(($2 + $3)) = "$1" ] && [ "$(grep -Ec '^     [0-9]+\. P0' w2.txt)" = "$2" ] || bad=1
python3 tools/mesh.py calibrate run --since $D --budget 5 | grep -q "^   $1 pairs never judged; none fits what is left of the budget of 5 tokens, so $1 are left as owed and carried to the next run$" || bad=1
python3 tools/mesh.py calibrate run --since $D --budget 1000000 | grep -q "^   $1 pairs never judged; $1 printed within the budget of 1000000 tokens, 0 left as owed" || bad=1
[ $bad = 0 ] && pass "a budget cuts the run's worklist where the pairs printed reach it and counts the rest as owed" || { cat w2.txt; fail "calibration run: the budget"; }
python3 tools/mesh.py calibrate run --close --tokens many > w3.txt 2>&1 && bad=1; [ ! -e ledger/calibration-runs.md ] || bad=1
python3 tools/mesh.py calibrate run --close --tokens 4321 --by reader-a > w3.txt 2>&1 || bad=1; R=ledger/calibration-runs.md
grep -q "^- $D | since calibration began | new: sources 2, data sets 2, runs sealed 2, evidence corrected or retired [0-9]*, conclusions changed [0-9]* | worked: judgements recorded [0-9]*, sweeps closed 0; left owed: never judged $1, reopened 0, conclusions with no expectation line [0-9]*, not yet swept [0-9]* | moves logged [0-9]* | tokens 4321 | by reader-a$" $R || bad=1
python3 tools/mesh.py calibrate report | head -1 | grep -q "^Calibration report since the last closed run ($D): " && python3 tools/mesh.py calibrate run | head -1 | grep -q "The last run was closed on $D\." && python3 tools/mesh.py calibrate run | grep -q "^0\. Take stock: what is new since $D$" || bad=1
python3 tools/mesh.py calibrate run --close > /dev/null; [ "$(grep -c '^- ' $R)" = 2 ] && tail -1 $R | grep -q "^- $D | since $D | .* | tokens not reported | by not named$" && python3 tools/mesh.py weekly | grep -q "^The last calibration run was closed on $D " || bad=1
[ $bad = 0 ] && pass "closing a run writes its line to the ledger, and the next report and the next run start from it" || { cat w3.txt $R; fail "calibration run: closing"; }
unset BRAIN_MESH_NO_MARK; cd "$ROOT"
# 2.3.14 joined to the gates of 2.3.12: a corrected card reopens its judgements, and a new paper's results are judged before it is finished
export BRAIN_MESH_NO_MARK=1; cd "$T/cal2"; bad=0; D=$(date +%F); rm -f sources/P002-*/P002-050-*.md   # the card of the run test above was never drawn on the PDF, and check is read from here on
J() { python3 tools/mesh.py calibrate judge "$@"; }
CF=$(python3 -c 'import sys; sys.path.insert(0, "tools"); import mesh; print(mesh.CALIBRATE_FROM)')
f2edit "sources/P002-*/P002-004-*.md" "## Codes
" "## Codes
- corrected:: $D — the reader found the P value misread; the card now gives it as printed
"
python3 tools/mesh.py calibrate standing T001 > c1.txt; grep -q "^    supports    P002-004 .*REOPENED: the evidence card has changed in what it reports: " c1.txt || bad=1
python3 tools/mesh.py calibrate pairs T001 > c2.txt; grep -q "note: reopened: the evidence card has changed in what it reports; it was judged supports on " c2.txt || bad=1
(python3 tools/mesh.py check || true) > c3.txt 2>&1; grep -q ": links P002-004, corrected on $D after " c3.txt || bad=1   # 2.3.12's own check of the same line: the hub and synthesis cards that repeat the card
J T001 P002-004 supports "still no change on heating, with the P value as printed" --by reader-a > /dev/null; python3 tools/mesh.py calibrate standing T001 > c4.txt; grep "P002-004" c4.txt | grep REOPENED > /dev/null && bad=1
[ $bad = 0 ] && pass "a corrected:: line on an evidence card reopens the judgements of that card, and judging it again settles them" || { cat c1.txt c2.txt; grep "corrected" c3.txt; cat c4.txt; fail "calibration: a corrected card"; }
cfrom() { python3 - "$1" <<'PY'
import json, sys
d = json.load(open("MESH.json", encoding="utf-8"))
if sys.argv[1] == "none": d.pop("calibrate_from", None)
else: d["calibrate_from"] = sys.argv[1]
json.dump(d, open("MESH.json", "w", encoding="utf-8"), indent=1)
PY
}
N2=$(python3 tools/mesh.py calibrate pairs --source P002 --n 999 | grep -Ec "^  [0-9]+\. P002-"); [ "$N2" = 3 ] || bad=1   # T002 against P002-003, never judged, and against the corrected P002-004; and P002-004 again, which the finding links in its own text
python3 tools/mesh.py ingest P002 > i1.txt 2>&1; grep -q "^  done  calibrate  3 pairs of its results with a conclusion's line not judged (first passed before $CF: they do not hold it back, and stay in what calibration owes)$" i1.txt || bad=1
for s in gather references extract draw verify link calibrate integrate close clean; do grep -Eq "^  (done|OWED)  $s" i1.txt || bad=1; done; [ "$(grep -En '^  (done|OWED)  (link|calibrate|integrate)' i1.txt | cut -d: -f1 | tr '\n' ' ' | awk '{print ($2 == $1 + 1 && $3 == $2 + 1)}')" = 1 ] || bad=1
S=$(ls sources/P002-*/P002-garcia-*.md); sed -i "s/^- pass:: 2026-11-20 /- pass:: $D /" "$S"   # read today: a new paper
python3 tools/mesh.py ingest P002 > i2.txt 2>&1; grep -q "^  OWED  calibrate  3 pairs of its results with a conclusion's line not judged$" i2.txt || bad=1
python3 tools/mesh.py ingest P002 finish > i3.txt 2>&1 && bad=1; grep -q "^ingest P002 finish: refused, " i3.txt && grep -q "^  OWED  calibrate " i3.txt && ! grep -q "^- finished::" "$S" || bad=1
J T002 P002-003 outside "one temperature only: no change can be read from it" --by reader-a > /dev/null; J T002 P002-004 contradicts "no change on heating in acetonitrile, with the P value as printed" --by reader-a > /dev/null
J K001 P002-004 outside "another solvent: the finding is of water" --by reader-a > /dev/null
# a possible pair never holds the step: a second line of T001 names a condition no card of P002 names
f2edit "theories/T001-*.md" "- id:: T001
" "- id:: T001
- expects:: [[binding-capacity]] | [[film-thickness]] = 200 nm — for: a film of that thickness holds as much; against: it holds less
"
[ "$(python3 tools/mesh.py calibrate pairs --possible --source P002 --n 99 | grep -Ec '^  [0-9]+\. P002-')" = 3 ] && python3 tools/mesh.py calibrate pairs --source P002 | grep -q "^Pairs owed: 0 in this scope, .* Possible, a condition not stated: 3 (not owed; " || bad=1
python3 tools/mesh.py ingest P002 > i4.txt 2>&1; grep -q "^  done  calibrate  *$" i4.txt || bad=1
python3 tools/mesh.py calibrate digest P002 | grep -q "^Digest for P002 .* 0 pairs to judge; [0-9]* already judged; possible, a condition not stated: 3 (not owed; \`mesh.py calibrate pairs --possible --source P002\` lists them)\. " || bad=1
f2edit "theories/T001-*.md" "- expects:: [[binding-capacity]] | [[film-thickness]] = 200 nm — for: a film of that thickness holds as much; against: it holds less
" ""
sed -i "s/^- pass:: $D /- pass:: 2026-11-20 /" "$S"; python3 tools/mesh.py calibrate reopen T002 > /dev/null   # an earlier paper again, with its three judgements on that theory owed once more
python3 tools/mesh.py ingest P002 2>&1 | grep -q "^  done  calibrate  3 pairs of its results .* (first passed before $CF: " || bad=1
cfrom 2026-11-01; python3 tools/mesh.py ingest P002 > i5.txt 2>&1; grep -q "^  OWED  calibrate  3 pairs of its results with a conclusion's line not judged$" i5.txt || bad=1   # the vault holds the earlier batch to the step
cfrom 2999-01-01; python3 tools/mesh.py ingest P002 2>&1 | grep -q "^  done  calibrate  3 pairs of its results .* (first passed before $CF: " || bad=1; cfrom none   # a later date is ignored
python3 tools/mesh.py calibrate | grep -q "Pairs reopened: [1-9]" || bad=1
[ $bad = 0 ] && pass "ingest has a calibrate step after link: owed while a new paper's results are not judged, never held by a possible pair, and passed for an earlier paper whose pairs stay in what calibration owes" || { cat i1.txt i2.txt i3.txt i4.txt i5.txt; fail "calibration: the ingest step"; }
# 2.3.14: a theory with a record. What it says it explains counts for it and what it says it conflicts with counts against it, through the findings' own support lines;
# a card reached on both sides is owed and not judged by the tool; a finding's counter-evidence is not carried over; and its prediction line is read in format 1
cat > findings/K002-heating-changes-the-capacity-only-in-water.md <<'CARD'
---
type: finding
status: tentative
updated: 2026-12-01
---
# Heating to 45 °C changes the binding capacity of the film only in water

**In brief.** At 45 °C the [[binding-capacity|binding capacity]] is down in [[water]] and unchanged in [[acetonitrile]].

## Codes
- graded:: 2026-12-01 tentative — written for the test
- id:: K002
- support:: [[P002-004]], [[P001-004]]
- against:: [[P001-006]]
- concepts:: [[binding-capacity]], [[water]], [[acetonitrile]]
CARD
theory T003 heat-alone-weakens-the-cavities "Heat alone weakens the cavities, whatever the solvent" "- explains:: [[K001]] — the fall on heating in water
- conflicts_with:: [[K002]] — it expects the same fall in every solvent
- predicts:: C1 → [[binding-capacity]] falls — when [[solvent]] = [[acetonitrile]]; deduced; from E1"
f2edit "theories/T003-*.md" "## Codes
" "## What strains it

Our own films hold their capacity in acetonitrile ([[P003-004]]).

## Codes
"
python3 tools/mesh.py build > b9.txt 2>&1; grep -q "^check: 0 errors" b9.txt || { cat b9.txt; fail "calibration: the theory fixture does not build"; }
[ "$(python3 -c 'import json; print(json.load(open("MESH.json")).get("schema", 1))')" = 1 ] && python3 tools/mesh.py calibrate standing T003 > s9.txt || bad=1
grep -q "^  line 1 (predicts): C1 → binding-capacity falls — when solvent = acetonitrile; deduced; from E1$" s9.txt || bad=1   # format 1: the prediction line is an expectation line
grep -q "^  against the literature: contested · independent sources for 1 (P001), against 1 (P002) · through K001, K002$" s9.txt && grep -q "^  with the brain's own results (E001): contested · independent sources for 2 (P001 | the brain's own), against 1 (P002) · through K001, K002$" s9.txt || bad=1
grep -q "^- [0-9-]* | T003 | 0 | - | P001-003 | literature | supports | card | card | [0-9a-f]\{8\} | cited on the card's explains:: line, through K001$" $L && grep -q "| T003 | 0 | - | P003-002 | own | supports | card | card | .*, through K001$" $L \
  && grep -q "^- [0-9-]* | T003 | 1 | [0-9a-f]\{8\} | P002-004 | literature | contradicts | card | card | [0-9a-f]\{8\} | cited on the card's conflicts_with:: line, through K002$" $L || bad=1   # the card that names the line's variable and its solvent is judged on the line
! grep -q "| T003 | [0-9] | [0-9a-f-]* | P001-006 |" $L && ! grep -q "| T003 | [0-9] | [0-9a-f-]* | P001-004 |" $L || bad=1   # the finding's counter-evidence is not carried over; the card on both findings' support lines is judged by no line
grep -q "^- [0-9-]* | T003 | against the literature | untested → contested; independent sources for 0 → 1, against 0 → 1; .* | by what the card cites | .*, through K00[12]" $M || bad=1
python3 tools/mesh.py calibrate pairs T003 --n 50 > p9.txt
grep -A2 "^  1\. P001-004 \[observation\]" p9.txt | grep -q "note: cited by the card itself, on both sides: through K001 for it and through K002 against it$" && grep -B5 "^  1\. P001-004 " p9.txt | grep -q "^  the card as a whole: evidence it links in its own text, owed on none of its lines$" || bad=2
grep -A2 "^  2\. P003-004 \[observation\]" p9.txt | grep -q "note: cited by the card itself, in its text: 'Our own films hold their capacity in acetonitrile (P003-004)\.'; its value is of binding-capacity$" || bad=2   # linked in the theory's text and a pair of its line: listed first, and marked
python3 tools/mesh.py theories 2>&1 | grep -q "^T003 against the literature: contested · independent sources for 1, against 1 · through K001, K002 · [0-9]* owed$" || bad=2
J T003 P001-004 narrows "the fall is in water; the card says nothing of another solvent" --by reader-a > j9.txt; grep -q "^calibrate judge: recorded: P001-004 narrows T003 (the card as a whole), by reader-a\.$" j9.txt && grep -q "| T003 | 0 | - | P001-004 | literature | narrows | reader-a | card |" $L || bad=3
[ $bad = 0 ] && pass "a theory takes the evidence of the findings it explains as for it and of those it conflicts with as against it, through the finding; a card on both sides is owed; a finding's counter-evidence is not carried; and its prediction is a line in format 1" || { cat s9.txt p9.txt j9.txt; grep T003 $L $M; fail "calibration: a theory through its findings ($bad)"; }
# a sweep reads the possible pairs first, and a judgement on one counts in the miss rate
python3 tools/mesh.py calibrate sweep --n 50 > w9.txt; sed -n '/^T001 /,/^  close it/p' w9.txt > w9a.txt
grep -q "^  candidates the pairing did not propose: [0-9]*, of which possible pairs, listed first: 1$" w9a.txt && grep -A1 "^  candidates the pairing did not propose: " w9a.txt | grep -q "^    P003-040 \[model\] .* · possible on line 1: it names binding-capacity on its concepts line only, with no value of it; condition not stated: solvent$" || bad=1
head -1 w9.txt | grep -q "first its possible pairs (cards that name a variable of a line and leave a condition of the line unnamed)" || bad=1
J T001 P003-040 narrows "invented for the test: the fit is of films in water" --line 1 --by reader-a > j10.txt; grep -q "this was a possible pair (a condition of the line not stated on the card), which counts in the miss rate" j10.txt && grep -q "| T001 | 1 | [0-9a-f]* | P003-040 | own | narrows | reader-a | possible |" $L || bad=1
python3 tools/mesh.py calibrate | grep -q "^Miss rate of the pairing: 2 of [0-9]* judgements .*; 2 of them were on a possible pair, which is what it costs to owe a pair only where every condition of the line is named\. " || bad=1   # this one, and the model card judged against T002 above
python3 tools/mesh.py calibrate sweep --n 50 | sed -n '/^T001 /,/^  close it/p' | grep -q "possible pairs, listed first" && bad=1   # judged: no longer a possible pair that waits
python3 tools/mesh.py calibrate run | grep -q "^   [0-9]* possible, a condition not stated: not owed, not printed here and not carried as owed (\`mesh.py calibrate pairs --possible\`); the sweep of stage 11 reads them first$" || bad=1
[ $bad = 0 ] && pass "a sweep lists a conclusion's possible pairs first, a judgement on one counts in the miss rate as what the stricter pairing cost, and a run's worklist counts them apart from what is owed" || { cat w9a.txt j10.txt; python3 tools/mesh.py calibrate; python3 tools/mesh.py calibrate run | head -12; fail "calibration: the sweep and the possible pairs"; }
unset BRAIN_MESH_NO_MARK; cd "$ROOT"

echo "ALL TESTS PASSED"
