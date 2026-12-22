---
name: "brain-mesh-capture"
description: "Discovery-driven capture for a brain mesh: choose the papers to read and card next by how much reading them would change findings, gaps, hypotheses, tensions and contradictions, on every open card or on the cards the user names. Use for what to read next, which papers to ingest, or focusing the literature search on particular cards."
---

# Brain mesh: discovery-driven capture

The papers to read next are those that would most change what the brain concludes or asks. Citation counts do not say which those are; readers do, by judging each work's abstract against the synthesis cards (findings, gaps, hypotheses, tensions, contradictions). This skill runs that loop, records the verdicts, and ranks the works by them.

Read `brain-mesh` first, and `brain-mesh-access` for syncing.

**Three rules hold throughout.**

- **An abstract is a lead, not evidence.** A verdict says what to read, never what is so.
- **Nothing on a synthesis card changes until the source is carded.** The one line this loop writes on a card is `literature_checked::`, the record that it was checked.
- **A work found outside the brain is recorded by its DOI and is a lead** (`outside add`) until its paper is carded.

## 1. Choose the focus

- **Every open card, by priority.** `python3 tools/mesh.py capture status` lists them, each with the date each pool of works was last checked for it and how many unread works contradict, answer or narrow it.
- **The cards the user names**: one, or any combination, such as `K014 G003 H002`, or every card of a kind. Every command below takes the same ids. A change of focus needs no reindexing: the abstracts of indexed works are on file, and only the reading against the newly named cards is new.

`python3 tools/mesh.py capture plan <card id> ...` then gives, for each card, what would move it, in its own words; the ready search queries; and the three pools with their state and the next command for each. If it says the card does not state what would change it, write that part first: a reader needs it to judge an abstract.

## 2. Get abstracts in front of readers

| Pool | What it holds | How |
|---|---|---|
| `cited` | works the brain's sources cite | the full read: `literature --batch --out <dir>` (`brain-mesh-citation-index`, section 7a) |
| `forward` | works citing the brain's sources | `forward <P###> ...`, then `forward abstracts`; `forward about <concept> <concept>` lists those that name a card's concepts |
| `open` | the literature at large | run each card's ready queries from `capture plan` in whatever literature search the session has, and judge the abstracts found |

Give each reader the focused cards (10 to 16 at most), each with its claim and what would change it, and the abstracts. Record a search of the open literature on its card with `outside add`, whether or not it found anything.

## 3. Readers report; they write nothing

A reader returns one table and runs no command that writes. **Agents never call `literature judge`, `literature record` or `capture --apply`.** Those belong to the session that launched them.

```
| synthesis card | its claim | work | verdict | independent? | the abstract's words | what should change |
```

- **work**: its reference card id (`R0123`), or its DOI where the brain has no card for it.
- **verdict**, exactly one of: `supports`; `contradicts` (the claim cannot also be true); `narrows` (a limit on it, or part of an answer); `answers` (the measurement a gap, hypothesis or question lacks); `same topic only`. On a contradiction card also `sides with <card id>`, `scope` (both hold, under different conditions) and `third result`.
- **independent?**: `yes`, `no` or `unknown`: another group and other data than the card's own sources. The column may be left out.
- **the abstract's words**: quoted, for checking. They are not stored.
- **what should change**: the reader's own note, which is. It should say what the abstract reports, in a line.

**A second reader judges anything that contradicts or answers a card**, from the abstract and without seeing the first verdict, before it is relied on.

## 4. Record the verdicts, and show the ranking

```
python3 tools/mesh.py literature judge --from report-1.md --by "reader A" --pool cited
python3 tools/mesh.py capture
```

The import prints how many rows were recorded, how many were on record already and which it could not read: put those right and import again, which records only what is new. Give each reader their own name; two verdicts by different readers on one card and work both stay. A reader who changes their mind on a later date replaces their earlier verdict. One verdict: `literature judge <card> <R####|doi> <verdict> "<what the abstract reports>" --by <who>`.

`capture` ranks the works not yet held. A work scores, for each card, the verdict's weight times the card's weight, halved where the result is not independent of the card's sources:

- verdict: `contradicts`, `answers` 3; `narrows`, `scope` 2; `sides with`, `third result` 1; `supports` 1 where the finding rests on one source or one group, else 0;
- card: high priority 2, normal 1, low 0.5; retired or dissolved 0.

Where readers differ the heavier verdict counts once and the line says `readers differ`; `two readers` marks a weight of 2 or more that two of them agree on. `capture <card id> ...` and `capture --kind gap hypothesis` rank by those cards alone. Any weight can be changed by name in `MESH.json`, for example `"capture_weights": {"answers": 4}`.

**Show the user the top of the ranking, with the cards and the notes behind each score**, so that they can judge the choice for themselves.

## 5. Queue

`python3 tools/mesh.py capture --apply [<card id> ...] [--top <n>]` puts the works shown on the reading queue at high priority, each with its reason ("would test K014: contradicts; G003: answers"). Running it again changes nothing. A work the user marked `skip` is left out and named.

## 6. Obtain and card, from the top

Take the papers in the order of the ranking: `brain-mesh-add-paper` for one, `brain-mesh-batch` for several. Say which could be fetched and which need a file from the user, by title and DOI, in one message.

## 7. Close the loop

1. After carding, `python3 tools/mesh.py discover --recheck`, and update each card the paper bears on (`brain-mesh-add-paper`, step 8). The verdict said where to look; the carded paper says what is so, and may not bear the verdict out.
2. Write the check on the cards that were read against: `python3 tools/mesh.py literature record <card id> ... --read "full read of 400 works indexed to 2026-12-21"`, or `--all`. It composes the `literature_checked::` line from the verdicts.
3. `sync`. It ends with how many unread works contradict or answer a card, for as long as any does.
