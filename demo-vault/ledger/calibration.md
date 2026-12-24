# Calibration: judgements of conclusions against evidence

One line a judgement of one pair: an expectation line of a conclusion against one evidence card. Written by
`mesh.py calibrate judge` (a reader's judgement), by `build` (the card's own, where it already cites the evidence for
or against itself; reader `card`) and by `sync` (a paper's `P###_calibration.md`). Append-only and never edited by
hand: the latest judgement of a pair stands and the earlier ones stay as history. The fields:

date | conclusion | line number (0: the card as a whole) | hash of the line's text | evidence card | origin of the
evidence (literature, or own: a result of the brain's own) | verdict | reader | proposed by (tool, card or reader) |
state of the evidence card when judged | reason

A line whose verdict is `reopen`, `swept`, `withdrawn` or `taken` records an event, not a judgement: a reassessment
asked for, a sweep closed, a judged evidence card retired, a paper's file of judgements taken in.

- 2026-12-23 | G001 | 0 | - | P003-003 | own | supports | card | card | c652202f | cited on the card before calibration
- 2026-12-23 | K001 | 0 | - | P001-003 | literature | supports | card | card | daaec5a2 | cited on the card before calibration
- 2026-12-23 | K001 | 0 | - | P001-004 | literature | supports | card | card | 9b8e7035 | cited on the card before calibration
- 2026-12-23 | K001 | 0 | - | P003-001 | own | supports | card | card | a41bf700 | cited on the card before calibration
- 2026-12-23 | K001 | 0 | - | P003-002 | own | supports | card | card | ac78c5d6 | cited on the card before calibration
