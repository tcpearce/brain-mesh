---
name: "brain-mesh-prior-art"
description: "Find out whether the literature already answers what a brain mesh holds open, before anything is proposed on it: the search agenda of every open question, a search plan aimed at an answer, the record of each search, and the rule that no experiment stands on an unsearched question. Use for what needs searching, has this been done already, prior art, or before designing or proposing an experiment."
---

# Brain mesh: prior art

> **An open question is open as of the newest paper behind it, and no later.** A gap carded from a 2014 paper says
> what was unknown in 2014. Every card that says something is not known, not settled or not yet done may already be
> answered in a paper the brain has not read. The worst outcome of this whole method is an experiment that repeats a
> published one. This skill exists to prevent it.

Read `brain-mesh` first, and `brain-mesh-gaps` for the ladder this skill climbs. Find the vault and run `python3 tools/mesh.py build`.

## What counts as an open question

Seven kinds of card, each with the question a search puts to the literature:

| Card | Open while | The question |
|---|---|---|
| Experiment `E` | proposed, registered | Has this experiment, or one that answers its question, already been published? |
| Gap `G` | open, fillable, confirmed, planned | Is this answered in the literature? |
| Hypothesis `H` | open | Has this been tested? |
| Tension `X` | open | Has this disagreement been settled? |
| Contradiction `V` | open and confirmed by a second reader, with sides in two or more sources | Has a later paper said which side holds? |
| Finding `K` | single-source, tentative | Has an independent group reported this? |
| Seed `S` | new, developing | Has this been done? |

A contradiction whose sides all lie in one source (a figure against its own text) is not on the list: no other paper can settle it, only its authors or its data.

## 1. Read the agenda

`python3 tools/mesh.py agenda` lists every open question with the year it was last known open, the experiments that wait on it, and its search state:

- **never**: no search on record.
- **a lead only**: something Claude believes, recorded with `outside add … lead`. A lead is not a search.
- **stale**: searched longer ago than the limit for its priority (90 days high, 180 normal, 365 low).
- **searched, no answer found**: open as far as a dated search can tell.
- **found**: a search found work that answers it, or partly does, and that work is waiting to be read.

It is ordered by risk. Experiments not yet run that stand on unsearched questions come first, then questions never searched (those an experiment waits on at the top), then stale ones. `agenda --due` lists only what needs a search now. `health` and the close of `sync` give the count in one line.

An experiment's question is carried by what it `tests::`; where it tests nothing, by the gaps it `addresses::`. A search of those counts for the experiment, and so does a search of the experiment itself.

**When to run a pass:** before any experiment is designed, registered or shown to the user as a proposal; at the close of every batch of papers; and whenever `agenda --due` is not empty and the session has time. Work down the list from the top. Do not pick the interesting ones.

## 2. Plan the search for one question

`python3 tools/mesh.py prior-art G007` prints the plan:

- **The question, dated.** The newest source it rests on gives the year. Search from that year forward.
- **What would count as an answer.** The variable, the system and the conditions, and for a gap its own **What would close it**. Write this down before searching. Every hit is screened against it.
- **Six routes, in the order to take them:**

| Route | What it is | Why it comes where it does |
|---|---|---|
| `forward` | The works citing the papers the question rests on, since it was posed | A paper that answers a question nearly always cites the paper that asked it. `prior-art <id> --search` asks OpenAlex and ranks the citing works by the question's terms, in title and abstract |
| `authors` | Later work by the people who posed it | The group that asks is the likeliest to answer, and may not cite itself where you expect |
| `keywords` | The question's terms and their other names | Finds answers from groups that never read the brain's papers. The plan gives starting queries from the concepts' names and aliases: reword them round the answer, not the topic |
| `reviews` | Reviews of the last five years | A good review says in a paragraph whether the question is still open, and names who closed it |
| `preprints` | The preprint servers | The newest work is here first. A preprint found is a lead to its published version |
| `cited` | Works the brain's own sources cite where the question rests, unread | The answer may predate the question's source: it was cited and never read |

Take `forward` first whenever a paper behind the question has a DOI. Use the literature connectors the session has, then web search. For a question an experiment waits on, or one of high priority, take at least three routes.

## 3. Screen against the answer, not the topic

For each candidate, read the abstract and ask: does it measure this variable, in this system, under these conditions, and does its result settle the question as stated? Three outcomes:

- **Answers it.** The result settles the question, either way.
- **Partly.** It answers it in another system, at other conditions, or by a weaker method; or it narrows the question.
- **On the topic, not an answer.** Leave it out of the verdict. If it is worth reading anyway, put it on the queue with its own reason.

A title is not enough for a verdict of answered, and an abstract is not enough to put anything on a card. What Claude already knows of the field aims the search and is never its result.

## 4. Record the search

```
python3 tools/mesh.py prior-art add G007 nothing|answered|partly --routes forward,keywords \
  --where "<the databases and services>" --query "<the exact queries>" [--found "<DOIs>"] [--note "<what it means>"]
```

One command for every kind of question. It writes the record in `ledger/outside.md`. For a gap it also writes the dated line in the card's **Search log**, sets `searched::`, and moves the status: `confirmed` when nothing was found, `fillable` when something was.

- **`nothing` is hard to record on purpose.** It needs two routes, one of them `forward` where a paper behind the question has a DOI, and the exact queries. One keyword search that finds nothing is not an absence.
- **`answered` and `partly` need `--found`.** Every DOI given goes on the reading queue with the question as its reason. Tell the user which PDFs to supply.
- **Word it as what it is:** "no answer found in <where> on <date>". Never "nobody has done this", in the record, on a card, or to the user.

Nothing found outside goes onto an evidence card, a hub or a finding until its source is carded (`brain-mesh-add-paper`).

## 5. What each verdict does next

- **Nothing found.** The question stays open, now with a date. A gap becomes `confirmed` and enters the research-gaps document (`brain-mesh-gaps`, rung 3). An experiment on it may go ahead.
- **Answered or partly.** The question becomes a reading task. `check` warns every experiment that waits on it until the work found has been read and the experiment carries `- reviewed:: <date> <the question's id or the paper> — <what changes>`: amended, re-aimed, or abandoned. Nothing new is proposed on the question until then. When the paper is ingested, its step 8 decides the question's fate.
- **The search goes stale.** Repeat it before an experiment is designed or registered on it, however recent it looks: `agenda` says when.

## 6. A pass with agents

For a long agenda, give one question to one agent, one agent at a time, in agenda order. The brief:

- The vault's path, the question's id, and the output of `prior-art <id> --search` pasted in.
- "Find out whether the literature already answers this question. Take the routes in order. Screen every candidate against the answer stated, not the topic. Read abstracts, not titles."
- **May run** `prior-art <id>`, `show`, `find`, `zoom`, and the session's literature connectors and web search. **Must not** write any file, run `prior-art add`, `queue add`, `build` or `sync`, or put anything on a card.
- **Report back:** for each route taken, where it searched and the exact queries; each serious candidate with its DOI, one line on what it measured, and answers / partly / topic only; and its verdict with the two or three works it rests on. What it believes without a source it must label a lead.

The session that launched it reads the report, opens the candidates it will rely on, and runs `prior-art add` itself. An agent's verdict is a recommendation.

## 7. Close

- `python3 tools/mesh.py build`, then `gapsdoc` if a gap changed status.
- `python3 tools/mesh.py log "prior art: <n> questions searched, <n> nothing found, <n> answered or partly, <n> works queued"`.
- Report to the user: the questions searched and their verdicts; the works to supply, in the order the agenda needs them; every experiment whose question turned out to be answered or partly answered; and how many questions are still due.
