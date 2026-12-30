---
name: "brain-mesh"
description: "Map of a brain mesh: a Zettelkasten vault of interlinked markdown cards that Claude builds from science papers for browsing in Obsidian. Card families, ids, grades, links and navigation; the card formats are in FORMATS.md beside it. Read first for any brain mesh, second brain or research vault task, and before any other brain-mesh-* skill."
---

# Brain mesh

**Every time a vault is opened, by any agent, read `brain-mesh-access` first and follow it**: sync with GitHub before working and after, navigate and change the brain only through the tooling, and leave nothing uncommitted. A vault's own `CLAUDE.md` says the same to an agent that starts inside it.

A brain mesh is a second brain for one research topic. Claude builds it from papers and the user's own results; the user reads and steers it in Obsidian. Its job is to support new science: proposing experiments, designing them and judging their outcomes. Nobody knows in advance which detail of which paper will matter, so the vault is built to lose nothing and to keep every statement traceable to the place on the page it came from.

This document is the map. **Before writing or changing a card, read its section of `FORMATS.md`** beside it (`skills/brain-mesh/FORMATS.md`; in a vault `.brain-mesh/skills/brain-mesh/FORMATS.md`): the parts of a card, each family's sections and Codes, the evidence types, the link keys, citations, priority and the PDF rules. A session that only reads the brain does not need it.

## The ideas that hold it together

1. **Cards.** Every note is one card with a permanent id and a meaningful file name. Evidence cards hold one statement each, so they can be cited, checked and linked individually.
2. **Human first, codes second.** Each card opens with the science in plain prose that a person can read on its own. A `## Codes` section underneath repeats it in structured form: the id, typed links, values, conditions and provenance. People read the top; Claude and the tooling read Codes. The two must always agree.
3. **Concept cards are the hubs.** Every card links the concepts it involves. Concept cards are the one exception to one statement per card: they are living articles that grow with every paper, and they are the main surface the user browses.
4. **Links are typed, reasoned and two-way.** A link names the relation and, across papers, says why. It is written once; the tooling mirrors it onto the target card.
5. **Layers cite only downward.** Sources, then evidence, then findings, tensions and gaps, then hypotheses and experiments, then the discovery cards (theories, analogies, seeds). This keeps methods, results, authors' claims, the brain's own conclusions and its speculation separate.
6. **Importance is never judged at extraction.** Everything of each type is carded. What matters emerges later from what gets linked and used.
7. **The source PDF is the ground truth.** Every evidence card points to an exact place on the page, and every other card reaches the PDF through the evidence it cites. The original file is never changed and its checksum is recorded. The tooling keeps a marked copy in which each card appears as a highlight on the page.

## Where this lives

These instructions and the tooling live in the GitHub repository `tcpearce/brain-mesh`: the documents under `skills/`, the tooling at `tools/mesh.py`, a demo vault and tests. The small `brain-mesh` skill synced to Claude is only a loader that fetches the current version. Wherever a document names a `brain-mesh-...` skill, read `skills/<that name>/SKILL.md` in the repository; where it names `brain-mesh` FORMATS.md, read `skills/brain-mesh/FORMATS.md`. To change anything, change it in the repository (see its README); never patch a copy.

## Which document does what

| Task | Document |
|---|---|
| **Every session: syncing, navigating, answering, adding your own material, editing and deleting cards** | `brain-mesh-access` |
| **Writing or changing any card:** its parts, sections, Codes and links | `brain-mesh` FORMATS.md |
| **What the brain is for:** the owner's principles for theories, hypotheses and experiments, and the priority functions of discovery in the owner's order, with how far the tooling meets each. **All work on a brain aligns with it and is optimised against it:** read it at the start of a session, and say which function a piece of work serves before doing it | `brain-mesh` PRIORITIES.md |
| Start a vault, install or upgrade its tooling, open it in Obsidian | `brain-mesh-setup` |
| Add a paper or an own result; re-read existing papers for a new question | `brain-mesh-add-paper` |
| Add many papers at once, with agents working in parallel | `brain-mesh-batch` |
| Look for every concept across some or all sources and card each new fact with the works the paper cites for it; backfill after a new concept | `brain-mesh-concept-scan` |
| Decide which papers to read and card next by what reading them would change, on every open card or on those the user names; record readers' verdicts and rank the works | `brain-mesh-capture` |
| Find knowledge gaps, hunt papers that fill them, maintain the research-gaps document | `brain-mesh-gaps` |
| Find out whether the literature already answers an open question, before anything is proposed on it: the search agenda, a search aimed at an answer, the gate on experiments | `brain-mesh-prior-art` |
| Index the works the brain cites but has not read: abstracts, what each claims, where the brain rests on unread literature | `brain-mesh-citation-index` |
| Specifying, registering, running and documenting a study, computational above all; judging its outcome | `brain-mesh-experiment` |
| Mine the brain for new hypotheses and links with the user; theory, analogy and seed cards; recheck them as sources arrive | `brain-mesh-discover` |
| A discovery campaign: competing agents with hourly meetings, blind referees, registered proofs of concept, download requests | `brain-mesh-campaign` |
| Find what the ontology lacks by comparing it with something outside it: terms the sources use with no concept, tools and concepts from other fields, Wikipedia, MeSH, a review, the literature around the sources | `brain-mesh-beyond` |
| Write from the brain (a literature review, a background or related-work section) or audit a draft against it, claim by claim | `brain-mesh-write` |
| Dated reports for deciding what to do next: frontier map, contradiction dossier, theory scorecard, causal map, robustness audit, methods and data landscape, novelty check, what-changed digest | `brain-mesh-report` |
| Health checks, merges, corrections, retractions, periodic audits; a second independent reading, figures first, of the papers conclusions rest on (`mesh.py reread`) | `brain-mesh-housekeeping` |
| **Keeping every conclusion in step with the evidence** (`mesh.py calibrate`): the line each conclusion states, the pairs to judge, each standing against the literature and apart from it with the brain's own results, what a new result did to the theories, and the calibration run | `brain-mesh` FORMATS.md (**Calibration**) for the forms; `brain-mesh-housekeeping` (**The calibration run**) for the procedure; `brain-mesh-add-paper` step 8 for one paper |

## Finding the vault

A vault is a folder containing `MESH.json`. Look, in order, in: a path the user names; a folder on their computer or a repository connected to this session; an uploaded archive. If there is none, use `brain-mesh-setup`.

The vault must outlive the session. If it lives in a connected folder or a repository, work there. If this session's files are temporary, say so at the start and hand back an archive of the whole vault at the end; otherwise the work is lost.

Keep the vault's tooling current: from the repository clone run `python3 tools/mesh.py upgrade <vault folder>`, which copies the tooling and these instructions into the vault, then `build` in the vault. One writer at a time: if the user may have edited cards in Obsidian since the last session, run `build` before anything else so the index matches the files.

## Layout

```
MAP.md  CLAUDE.md  MESH.json  SCHEMA.md   home note; agent instructions; marker file; cheat sheet
PROFILE.md                                 the research profile: what the user's group can do (theirs to set, like priority)
PLAN.md                                    the vault's plan, where it keeps one: read after the first sync, updated before the last
concepts/<slug>.md                         concept cards (the hubs)
sources/P012-<first author>-<year>-<words>/  one folder per source:
  P012-<slug>.md  P012-007-<slug>.md  P012-claims.md     source card, evidence cards, claims card
  P012.pdf  P012_marked.pdf  P012_text.md                the original (never changed), the marked copy, the anchored text
  P012_SI*, P012_correction*, P012-T2.csv, P012-F5c.webp/.csv  supplementary material, corrections, tables, figure panels and their values
  P012_refs.md  P012_refs.bib  P012_scan.md  P012_concepts.md  P012_progress.md   reference list, concept scan, proposals, an agent's notes
references/R0042-<slug>.md  library.bib    the works the sources cite
findings/K###  tensions/X###  contradictions/V###  gaps/G###   the brain's own conclusions and unknowns
hypotheses/H###  experiments/E###  candidate-papers/M###   the brain's own work: hypotheses and their models, experiments, possible papers
WORKBENCH.md                               all of it on one page, with what became of each (generated; `mesh.py workbench <card>` prints one card's history)
theories/T###  analogies/A###  seeds/S###  discovery cards
data-sets/D###  code/C###                  what the studies use
reports/<date>-<kind>.md                   dated snapshots, never sources
ledger/                                    changelog, reading queue and forward searches, readers' verdicts on unread works, concept coverage, contradictions register, checksums, removed ids, rejected signals and concepts,
                                           explored branches, the routes record, outside checks, the calibration record (judgements of conclusions against evidence, standings that moved, runs closed)
index/                                     generated tables: cards.tsv, edges.tsv, coverage.tsv, priority.tsv, marks.json
tools/mesh.py  .brain-mesh/                the tooling (a copy) and an offline copy of these instructions
notes/                                     the user's own notes, ignored by the tooling
```

## Ids and names

- The id is the code at the start of the file name: `P012` (a source), `P012-007` (its seventh evidence card), `P012-claims`, `K003`, `X001`, `V001`, `G004`, `H002`, `E001`, `T001`, `A001`, `S001`, `D003`, `C002`, `R0042`. A concept card's id is its slug: `binding-capacity`.
- File name = id plus a short meaningful slug, frozen when the card is created. Ids are never changed or reused; a wrong or merged card is retired (`- retired:: <why>`), never deleted.
- Get the next free id from `python3 tools/mesh.py id <kind>`, or `id P012` for that source's next card. In a link a bare id is enough (`[[P012-007|readable text]]`); `build` expands it.

## The card families

| Family | Id | What it holds |
|---|---|---|
| Concept | slug | A hub: a short living article on one shared term (`entity`, `variable`, `count`, `technique` or `concept`), with a generated list of every card that uses it |
| Source | `P012` | One per paper, preprint, thesis, report, data set or own result: citation, what they did and found, weaknesses, the study profile, and coverage lines saying what was not read in full |
| Evidence | `P012-007` | One statement from one source, anchored to its place on the page: a `method`, `observation`, `model`, `claim`, `assumption`, `limitation`, `question`, `definition`, `cited` background or `oddity` |
| Claims card | `P012-claims` | The paper's main claim and up to five sub-claims, in its authors' voice. Never a finding |
| Finding | `K` | The brain's own proposition with its scope, built from every source that bears on it, graded |
| Tension | `X` | A disagreement worked up into a question, with its sides and possible explanations |
| Contradiction | `V` | Two or more cards that cannot both hold as stated, proposed by one reader and confirmed by a second: the contradictions register |
| Gap | `G` | Something the brain does not know, on a ladder from "not in the brain" to a research gap |
| Hypothesis, experiment | `H`, `E` | The workbench: proposed explanations, and designs with registered predictions |
| Theory, analogy, seed | `T`, `A`, `S` | Discovery cards: rival accounts, mappings between systems, ideas the user judged worth a card |
| Data set, code | `D`, `C` | What the studies use, with access |
| Reference | `R0042` | A work the sources cite, shared by every source that cites it |

Every card has properties, a title stating its point as a sentence, plain prose, then `## Codes` (`- key:: value` lines), then a generated `## Linked from`.

## Reading the grades

- **Findings:** `single-source`, `tentative`, `probable`, `established`, or `contested` (a tension says why). Graded on independent sources, directness and replication; sources that share data or authors count once (`independence K001`).
- **Evidence status:** `measured`, `derived` (computed from measurements), `reported` (a description), `inferred` (the authors' interpretation), `asserted` (stated without evidence here), `speculated`, `cited` (taken from other work).
- **Study design** (`design::` on a source card): `experiment`, `observational`, `reanalysis`, `computational-model`, `simulation`, `theory`, `review`, `method`, `case`. It sets what the source's results can establish.
- **Relation basis** (on `affects::` lines): `tested`, `correlational`, `proposed`, `inferred`. Causal wording ("causes", "raises", "lowers") only for `tested`; "is associated with" or "predicts" for `correlational`; "is proposed to" for `proposed`; "the evidence suggests" for `inferred`.
- **Coverage** (on a source card): what was read in full, skimmed or not read. "Not in the brain" is never "not in the paper", and never "not known".

## What counts as a contradiction (2.1.0)

Every reader grades a possible contradiction by this one definition, and every skill that touches contradictions refers here. Where a skill and this section differ, this section rules.

- **Conflict:** as stated, the cards cannot both hold: opposite findings; values of one quantity that cannot both be right, where the cards give the same definition and method of measurement under compatible conditions (no difference of system, preparation, criterion or version of the data that either card names), or where a card claims its value holds generally; a null result against an effect; one mechanism excluding the other; or one source misreporting what another found (listed apart as a misreport).
- **Scope difference:** the statements differ only because a condition differs (the system, the preparation, the dose, how the quantity was defined or measured, a criterion, a version of the data), and both can hold. Two values of one quantity that the cards say were obtained by different definitions, methods, criteria or versions of the data are a scope difference, with that as the condition. The condition is named. It is a lead on what moderates the result, not a contradiction.
- **None:** different quantities or subjects, one elaborating the other, or a misreading.
- **Not conflicts, as such:** a card that reports another work's finding, set against that work's own card, is a conflict only where the report misstates the finding (otherwise it is the same finding counted once: none); hedged wording ("could", "may", "suggest") decides nothing by itself: a possibility raised beside a claim without excluding it is none, while two explanations of one observation that exclude each other are a conflict, hedged or not; approximate limits that nest (about 400 against 300) are a scope difference or none unless a side states its limit as exclusive.

Where the line falls in harder cases:

- **Values of one quantity.** First ask how each card says its value was defined and measured. Different definitions, methods, criteria or versions of the data: a scope difference, with that as the condition. The same definition and method under compatible conditions, or a card that claims its value holds generally: a conflict. Conditions are compatible when neither card names a difference of system, preparation, criterion or version of the data between them.
- **A general claim against a counter-example in another system.** If the claim, as stated, covers the other system, it is a conflict; if it is stated for its own system only, it is a scope difference, with that system as the condition.
- **A conflict with a possible moderator.** Grade by what the statements say as they stand. If both hold under their stated conditions, it is a scope difference. If they cannot both hold as stated, it is a conflict even where an untested moderator might later explain it: write that moderator under **Ways out**.
- **Different quantities.** None where the sides report two quantities each well defined (a response size against a concentration for half the response).
- **A misreport.** Where one card reports another work's finding and misstates it, it is a conflict, proposed or confirmed with `--misreport`. Once a confirming reader marks it so, it is listed apart as **one source misreporting another**: like a source against itself, it says something about the reporting source and nothing about the field, and it is not counted among the open contradictions.
- **A card that is the brain's own reading** (`origin:: claude`, a recomputation from a table) is not the source's statement: a clash with it is first a possible error in the card, to be checked against the paper.
- **Sides are cards of sources** (evidence or claims cards). A finding, tension or hypothesis is the brain's own synthesis: propose against the evidence it rests on; `propose` refuses a synthesis card as a side.

**A pair read** is two cards, one of the source being read and one of another source, that the reader read in full (statement, values and conditions) and graded, those graded none included. A one-line candidate in the `cited` listing, or a title, is a prompt, not a pair read. It is the unit `pass close --read` counts. A pair whose two sides are both in the pass counts once, under the source being read when it was found.

**The condition** of a scope difference is written the same way everywhere: `--condition "<what differs between the studies> — <how it differs>"`. The first part is what differs (the system, the preparation, the method, a definition, a version of the data), in a concept's name where the vault has one (the tool takes it as that concept and says so) or in plain words where it has none (kept as words; that is allowed). Never the quantity the sides measure, which `propose` and `confirm` refuse. Where two things differ at once, name the one most likely to matter first and the other in the second part.

**The first reader** proposes each contradiction found with a grade: `mesh.py contradictions propose <card> <card> --grade conflict|scope "<the clash>" --by "<your name as a reader>" [--pass C###] [--condition "..."] [--misreport] [--title "<short title>"] [--why "..."] [--ways "..."] [--suggests "..."]`. `--by` names the reader, not the source. Word the clash neutrally, as two reports side by side; it becomes the card's clash, and a short title is cut from it unless `--title` gives one. `--why` and `--ways` (for a conflict) and `--suggests` (for a scope difference) write those parts of the card; otherwise write them on the card by hand, as `check` reminds. `propose` itself says when the pair is already on a card (and, in a pass, records that the pass found it again), so there is no need to search first. Where a source only reports another work's finding, propose against that work's own card if the vault has carded it. Where the vault holds or cites the work but has not carded it, record the conflict all the same: `mesh.py contradictions propose <card> --against <P###|R####> --says "<what that work claims, as this source reports it>" --grade conflict|scope "<the clash>" --by "<you>"`. It waits for that work to be read, is no contradiction until then, gives the work a reason in the reading queue, and once the work has cards `mesh.py contradictions complete <V###> <card>` names the card that carries the claim. A clash between two other works found while reading is proposed with `--reading P###` (the source you were reading) in a pass, or without `--pass`. A clash whose sides are all one source's is proposed like any other.

**The second reader**, step by step:

1. Work only from `mesh.py contradictions review [P###]`. It lists every proposal awaiting a reading, those whose sides are all one source's in their own group last, each side whole (its source and year, its full statement, its values, statistics, null results and conditions), and says where one side reports the other side's work. It shows nothing of the first reader's grade, reasoning or sentence. Do not open the proposal's card, and do not read `health`'s or the register's lists first: they name cards by id only, but the cards themselves carry the first reading. `mesh.py contradictions help` lists every command.
2. Grade each by the definition above. `confirm` records your reading, whatever its grade: `mesh.py contradictions confirm <V###> conflict|scope|none "<the one thing that decides it>" --by "<your name as a reader>"`; for `scope`, add `--condition "<what differs between the studies> — <how it differs>"` as you read it from the sides; where one side reports the other's work and misstates it, grade conflict and add `--misreport`. If you cannot decide between two grades, record nothing and leave the card for another reader.
3. What follows: the same grade as the first reader confirms the card. Any other grade (conflict against scope, conflict or scope against none) makes it **disputed**, and a further reader, who has seen none of the readings, settles it by majority. Only when two readers have graded it `none` is the card retired (never deleted) and its pair written under **Not contradictions**, after which `propose` refuses that pair. Never confirm your own proposal; the tool compares the names given and cannot verify them, so give your own name honestly. The register is rebuilt at the next build or sync.

Only confirmed conflicts about the field count as open contradictions anywhere: in routes, discovery, gaps, reports, the counts, and the permission for a proposal to go against the evidence. Confirmed scope differences are listed by the concept their condition names (`contradictions scope`) and feed hypotheses about what moderates a result. A confirmed conflict whose sides are all one source's is **a source against itself**, and one marked a misreport is **one source misreporting another**: each says something about a source and nothing about the field, and is listed apart.

How conflicts are found: by reading, never by the Codes alone. Read the source's claims; every card where it reports, criticises, corrects or relies on a work the brain holds, and every card of a later source that cites it (`contradictions cited P###` lists both, with the cards to set beside them); the passages where its authors argue with others (introduction and discussion); its headline numbers, null results and stated mechanisms against what the brain holds on the same matter (`facts <concept>`). In trials most conflicts came from the cited works and the arguing passages. Shared words or a shared quantity are not evidence of a conflict: comparing coded numbers raised several hundred candidates on a working vault, of which about one was real (`contradictions values` keeps that comparison as a check on how numbers are filed). Coverage is counted by passes, not by a share of a register that is never complete: each reading is a pass (`contradictions pass start`, over one source or several), and repeated passes over the same sources estimate how many conflicts are still unfound, once at least three were found more than once (`contradictions coverage`, which also shows which way of reading finds most per pair read).

## Priority

Every card is `high`, `normal` (the default) or `low`. Priority is the user's statement of interest: attention, never evidence. The research profile (`PROFILE.md`, `mesh.py profile`) is its companion: the user's statement of what they can do, which marks every discovery opportunity in reach, with a partner or out of reach. Only the user sets it (`priority <id> <level> "<why>"`), with one exception: the priority of a cited work the brain has not read is the indexer's to judge (`brain-mesh-citation-index`, section 4a); it spreads one link as *elevated*; `MAP.md` opens with the **Focus**. Details in FORMATS.md.

## Links

Links live in Codes as `- relation:: [[target]] — reason`; a link to another source's card must give the reason. Each is written once, on the newer card, and `build` mirrors it onto the target under `## Linked from`, so every link can be followed both ways. Layers cite only downward. The keys are in FORMATS.md, and `mesh.py schema` prints them.

## The PDF as ground truth

Every evidence card's **open page** link lands on its highlight in the marked copy of the PDF. The original and the supplementary files are sealed with checksums and never changed. For anything a decision will rest on, read the passage on the page.

## Navigating and answering

Work from the top down, read only what the question needs, and keep the context small (`brain-mesh-access`, section 2):

1. **`python3 tools/mesh.py ask "<the question>"`** first. Within about 2,500 tokens it returns the brain's conclusions on the question with their grades, the hub facts, the relations with their basis, the most relevant evidence cards and what was not read in full, each with an id to open.
2. **`routes`** for what could be done and whether it is in reach (`brain-mesh-discover`); **`beyond`** for what the brain cannot name yet (`brain-mesh-beyond`); **`zoom`** to explore rather than answer: the topics ranked by need to know, then one topic, concept, finding or card at a time, about 1,000 tokens a level.
3. `show <id>` for a card, its source paragraph and what links to it; `find <words>` to search, most relevant first; `table <concept>` to lay the evidence side by side; `facts <concepts>` before proposing anything.
4. `MAP.md` for the overview and the hubs; `index/*.tsv` for bulk work, searched with grep, never read whole.
5. When a detail matters, open the PDF page the card points to.

When answering: cite card ids, and the source in words (authors, year, page) for anything the user may repeat; say what kind of statement each point is (measured, the authors' interpretation, the brain's synthesis); check coverage before saying the brain has nothing on a point, and where the answer may sit in a part not read in full, run a lens pass (`brain-mesh-add-paper`) instead of reporting an absence.

Without code execution the same route works by reading `MAP.md`, then the concept card's prose, then only the cards it cites for the point in question.

## Checking outside the brain: read the abstract (2.2.0)

The outside check is the default step for any need before it is called open or new, not a last resort.
`python3 tools/mesh.py outside <key>` works for every key `routes` and `gaps --ranked` print. It gives:

- **Ready queries**, three to five, most specific first, each two or three plain words taken from the need's own text
  (its rarest terms and named things: a compound, gene, species, method), never the vault's own concept names, which a
  literature index will not match; and, where the need has a source, its first author with one key term, for the work
  that follows it up. A literature index joins its terms with AND, so a sentence finds nothing. Paste them as they are.
- **The abstracts on file that bear on the need**, and how many more there are (`--more` prints them all).
- **Whether the same need was checked before**, under whichever key or topic it was met (the outside ledger).

The order is fixed: the abstracts on file first, then the works the brain cites (`ask`'s `Cited but not read`, the
reading queue), then the literature online. **Read the abstract before relying on a paper**: a title is not a finding.
Mark each statement from outside the brain `found: <DOI>` when a source in hand says it, or `from memory, not verified`
when it does not; nothing else. Outside knowledge is a lead until its source is carded (`brain-mesh-add-paper`):
record what came back with `outside add`, and put the paper on the reading queue.

## Rules that keep it sound

- Read the section of FORMATS.md for a kind of card before writing or changing one.
- Never edit a source PDF, its anchored text or an id. If `build` reports that a source file has changed, restore the original before doing anything else.
- After any change run `python3 tools/mesh.py build`. It expands links, mirrors them, refreshes the hub lists and `MAP.md`, re-marks the PDFs whose cards changed, rebuilds `index/` and runs every check. Fix all errors before finishing; treat each warning as work to do or to explain.
- Record each completed operation with `python3 tools/mesh.py log "<what changed>"`.
- Before creating any card, apply the duplicate rules in `brain-mesh-add-paper`.
- Propose concepts; do not create them: new concepts are the user's call (FORMATS.md, **Concept cards**).
- Propose every contradiction you find, graded by the definition above (**What counts as a contradiction**), and leave its confirmation to a second reader; never resolve one by quietly dropping or rewording a side.
- Keep prose and Codes in agreement on every card touched, and set its `updated` date.
- If the vault is a git repository, every change ends up on GitHub: `python3 tools/mesh.py sync "<what changed>"` at the end of each completed operation, as `brain-mesh-access` says.

## Spaces, where a vault names them (1.41.0 to 1.47.0)

A vault's owner may name the representations the field's subject passes through (for olfaction: source, chemistry, perireceptor, receptor, neural, perceptual, language, behavioural), with levels inside a space. They are the user's statements, kept in `MESH.json`. On a concept card, in Codes:

- `- space:: <space>` or `<space>/<level>`: the concept is in that space. Everything under it by `broader::` or `part_of::` takes the same place unless it has a line of its own.
- `- space:: <from> -> <to>`: the concept is about the mapping between two spaces or levels. `<from> -> any` is for a phenomenon measured at more than one later stage; each card then counts where its own concepts say it was measured.
- `- space:: none — <why>`: a species, a method, a statistic.
- `- space_role:: <property>`: one of seven for a concept in a space (items, axis, distance, nominal-dimension, effective-dimension, geometry, statistics) or one of twelve for a concept about a mapping (selectivity, linearity, invariance, many-to-one, smoothness, dimension-change, noise, information, dynamics, plasticity, variation, alignment). A kind of the concept inherits it; a part does not.

The spaces themselves are named with `mesh.py spaces define`. All four lines are written by `mesh.py spaces set`, `spaces role` and `spaces level`, on the user's word, never by hand in the generated block. `build` writes each concept's resolved place on its card. `mesh.py spaces` and `spaces grid` read them; `sync` and `health` say when concepts are in no space. The rules are in `brain-mesh-access`, the use in `brain-mesh-gaps`, the formats in `FORMATS.md`.

## Every structure has a maintenance plan (1.48.0)

`python3 tools/mesh.py structures` lists everything the tooling keeps for longer than one command, a file under `ledger/` or `index/`, a setting in `MESH.json`, a line on a card, and for each: where it is stored, what writes it, what checks it, what reminds a session when work on it is owed, where it is documented, what happens to it on a merge, a retirement or an upgrade, the test that covers it, and what the weekly scheduled run reports about it (`structures --weekly`). Read an entry before working on its structure. When changing the method, a new structure goes in with its entry, or the tests refuse the change (README, Changing the method).

`python3 tools/mesh.py schema --markers` (1.51.0) lists every card line the tooling knows, from its registry `MARKERS`: the cards each sits on, the form of its value, what it records and what reads and writes it (`--usage`, in a vault, adds how many cards carry it and could). Look there before adding a line, so the same thing does not get a second name; `structures --verify` refuses a line with no entry.
