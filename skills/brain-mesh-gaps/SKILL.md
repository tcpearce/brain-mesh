---
name: "brain-mesh-gaps"
description: "Find the key knowledge gaps in a brain mesh, search for papers that fill them, and maintain the research-gaps document for gaps no paper answers. Use for what is missing, what to read next, literature gaps, or research gaps to propose experiments from."
---

# Brain mesh: gaps

> **Date the gap before you card it.** A paper's open question is open as of that paper's year. Check it against the
> sources the brain has read since (`mesh.py chronology`, which lists the later sources bearing on the same concepts)
> and then against the literature. A 2007 review's unanswered question may have been answered in 2010. Carding it as a
> gap makes the brain assert that something is unknown when it is not, which misdirects reading and can stand for
> years. Where the answer exists and the brain has not read it, that is a reading list, not a research gap.

Read `brain-mesh` first, and its FORMATS.md before writing or changing a card, and `brain-mesh-access` for syncing. Find the vault and run `python3 tools/mesh.py build`.

## The ladder

"The brain does not know" has three different meanings, and each needs a different response. Every candidate gap climbs this ladder, one rung at a time:

1. **Extraction gap.** The answer is in a source already in the brain but was never carded. Response: a lens pass.
2. **Brain gap.** The literature answers it but the brain does not hold the paper. Response: a reading list, then ingestion.
3. **Research gap.** A logged search finds no answer. Response: it enters the research-gaps document, and experiments are proposed from it.

Skipping a rung is the main way this goes wrong: proposing an experiment that page 7 of a paper already in the vault has answered. For one idea, `python3 tools/mesh.py report novelty "<the idea>"` lays the rungs out: passages in held papers that no card covers, unread works cited on its concepts, and a starting query (`brain-mesh-report`).

## The map of the field: spaces (1.41.0)

Where the vault names its spaces, start a gap session with `python3 tools/mesh.py spaces`. It answers three questions no single card does:

- **Which links between spaces are thin.** The pairs are listed thinnest first. A thin pair is a candidate, not a gap: few cards join two spaces either because few sources study that link or because the brain has not read those that do, and the table cannot say which. Open the pair (`spaces <space> <space>`), which lists the concepts never named with the other space, then take the best candidates up the ladder like any other: `forward about <concept> <concept>` for work already citing the brain's sources, then prior art.
- **Which space lacks what makes it a space.** A space with no measure of distance named, or no dimensionality, is either a gap in the field (nobody has a metric for it) or a concept the brain has not marked. Say which when reporting it.
- **Which mappings have a concept and which do not.** A pair of spaces with many cards and no concept about the mapping between them may be a relationship the field has not named, or one the brain files under another word.

A card counts for a pair when its Codes name a concept of each space. That says the card mentions both, not that it relates them: read the cards before claiming a link is studied.

### The grid (1.42.0)

`python3 tools/mesh.py spaces grid` is the fixed frame for a gap session. Every space has the same seven properties and every transformation the same twelve, so the cells do not move as the brain grows and a gap has an address: "the noise of the receptor-to-neural mapping", "the effective dimension of receptor space".

- **Before calling a cell empty, look for the phenomenon under another transformation** (1.46.0). A cell reads "nothing named" when the concepts for it are typed to a different stage: on the working vault, mixtures looked absent below perception while 468 cards named a mixture concept with a receptor and 253 with a neural one. Take the concepts of the same property in the neighbouring transformations and count their cards by the other spaces they name; where they spread over stages, the concept maps to `any` and the cell was never empty.
- **A cell with nothing named** has no concept of the brain marked for it. Three things can be true, and the report says which was found: the concept exists in the brain and has not been marked (ask the user to mark it); the field has it and the brain has not read it (`forward about`, prior art, the reading queue); or nobody has framed it, which is a candidate gap.
- **A cell that is asserted and not measured**, or **open and not measured**, is the classic gap: claims or questions with no observation card. Open it with `spaces cell ...` and read the open cards against the measured ones.
- **A pair of spaces with cards and no concept about the mapping** is listed at the end of the grid. It is a relationship the sources touch without a name the brain holds.
- **Relations the concept cards state from one space to another** are listed after the transformations (1.43.0): the `affects::`, `measured_by::` and `related::` lines whose two ends lie in different spaces. They are stated relations, where a cell's cards are mentions. A transformation with many cards and few stated relations is one the brain has read about and not yet summed up on its concept cards; one that runs back along the sequence is feedback, or a link to check.
- **Stating what the cards show** (1.45.0; `mesh.py relations`, 2.3.8, is the whole list, for every pair of spaces and for concepts in none). `python3 tools/mesh.py spaces relations <from> to <to>` is the worklist: pairs of concepts, one of each space or level, that three or more observation cards from two or more sources name together and no concept card relates, with the cards. Read the cards of a pair, never the count. Where they show that one depends on the other, write `- affects:: [[<the other>]] — tested: <what, and in what>, [[<card>]]` on the card of the concept that does the affecting (`— proposed, not tested, [[<card>]]` where the cards only claim it); where they only go together, `- related::`. A pair the cards do not relate gets no line on a card: most pairs named together are a method and its subject, or two things measured in one experiment. Record that reading (1.50.0) with `python3 tools/mesh.py spaces relations judge <concept> <concept> "<why>"`, in a few words that say what the two are to each other on these cards. The pair then leaves the worklist, so the list shrinks as it is worked and nothing is read twice. The judgement is of the cards there were: the pair comes back, marked "read again", when a new source names the two together or three more observation cards do, and `health` lists it. `spaces relations judged` shows what was judged, what came back and what has since been related. Judge a pair only after reading its cards; an agent may judge, and says in its report how many it judged and why in the commonest cases. Work one pair of spaces at a time and report the lines written, the pairs judged unrelated and the pairs left unread.
- **What is measured between two spaces** (2.3.0). The grid's section **Measured relations beside mentions** gives, for each pair, the relations cards report as a result, by kind, beside the cards that merely name both; `python3 tools/mesh.py spaces map [<space> <space>]` lists the first from the `space_map::` lines, with a table of pairs by kind (`decodes`, `preserves distances`, `correlates`, `manipulates`, `none found`). A pair of spaces with co-mentions and no measured map is a place where the map of the field rests on mentions. Read some of the cards that name both before calling it a gap, since the line is optional and its absence may only mean that no card says so yet.
- **What is measured of a space itself** (2.3.7). A space with no typed property line (`space_geometry::`) in `python3 tools/mesh.py spaces geometry` is one whose geometry the brain cannot state. A line flagged there as over the bound, a dimension larger than its data can hold, is an oddity to resolve before it is used.
- **What is measured in a space, and what is only mentioned** (2.3.1). `python3 tools/mesh.py spaces measured --unmeasured` lists the levels at which no card measures anything and the spaces many cards touch and few measure in: there the map rests on mentions. `spaces measured <space> [<level>]` lists what has been measured in one (`spaces <space>` still answers what mentions it). A card with no `measured_in::` line is counted nowhere, so look at the cards before calling a level unmeasured.
- **Question against answer.** To check whether a question card has been answered inside the brain, take the cards of its cell (and of the same pair of spaces, same species) as the shortlist and read each against the question. No rule joins a question to its answer reliably: on the working vault a blind pilot of typed proposition lines recovered 25 of 95 known answers, and matching by the pair of spaces put the answer among about ten candidates for 61 of 95. The shortlist is for a reader, and a miss is not an absence.

## 1. Start from the ranked list (2.2.0)

A gap session works from `python3 tools/mesh.py gaps --ranked [n]`. A gap is a specific question that the vault's own
cards state or directly imply, and the list holds only those, each in its card's own words, in this order: gap cards
(the owner's); open questions the papers state (question cards; those two or more independent groups state first,
near-duplicates across sources merged into one row); oddities, results their authors could not explain ("What explains
this: …?"; an oddity card with `origin:: claude` or a `flag::` line is the reader's own catch of a reporting
inconsistency in one paper, a check on that paper and not a gap: it is left out, counted, and listed by `health`;
only an oddity whose card says `oddity_kind:: unexplained` is listed, and one not yet sorted is counted apart);
confirmed conflicts between sources ("Which holds: … or …?"); assumptions several cards rest on that no card tests
("Does it hold that …?"); and findings resting on one independent group. Each row keeps its key, where it came from,
its standing and its challenge state, and `outside <key>` works for every row. A question or oddity that another card
answers (`answered_by::`, or an `answers::`, `explains::` or `resolves::` link to it) is left out.

The stated questions and oddities are ranked by how likely they are still open: those two or more independent groups
state first; then single questions before compound ones and before titles that are not questions; then the newest
stating source; then the most evidence around them; and no more than two rows of one source among the first twenty.
Each says what later work in the vault there is on it: `later in the vault: <n> cards from <n> later sources, nearest
…: read them before calling this open`, or `nothing later in the vault touches this`, and the later abstracts on file.
Read what it names before showing a row to the owner as open.

The routes, the grid's pairs of spaces with no concept about the mapping, and beyond's pointers and terms are **not
gaps**: they are prompts for a discovery session (`routes`, `discover`), the map (`spaces grid`) and reading leads
(`beyond`). The list ends with one line saying how many there are and where; never show one to the owner as a gap.
A prompt counts as anything only once it has been turned into a specific statement on a card.

What the list leaves out, on purpose:

- **Housekeeping.** A need that asks for a definition, a unit conversion, pooling of values in mixed units, a missing
  parent or a missing space is not a question a measurement or analysis could answer. It goes to `health` and the
  housekeeping skill, never to a gap or discovery session.
- **Needs built on a condition variable.** A concept that cards use mostly to say under what condition a result holds
  (in `when::` lines) is a condition variable, not a subject of study: above `condition_share` in MESH.json (0.6
  unless the owner sets it), "one account for <the condition>", "define <the condition>" and "pool <the condition>
  values" are not put forward by `routes`, `discover`, zoom's heat, `spaces grid` or `beyond`. `concept` and `facts`
  say when a concept is one, and `python3 tools/mesh.py routes --why <key>` says why a need was left out.

## 1a. The scan behind it

`python3 tools/mesh.py gaps` prints signals, grouped, the first eight of each group (`gaps --all` prints every row). They are prompts for judgement, not a list of gaps. `python3 tools/mesh.py discover recognised` adds the open questions and limits that two or more independent groups state themselves, the strongest sign that the field already counts something a gap, and `routes --route fill-gap` shows each open gap with what it still lacks and whether closing it is within the research profile.

| signal in the scan | kind of gap it may indicate |
|---|---|
| findings resting on one source, or on sources that are not independent of each other (shared data set or authors) | `unreplicated` |
| open tensions, and confirmed open contradictions (only those a second reader confirmed: `brain-mesh` SKILL.md, **What counts as a contradiction**; a proposal awaiting its second reader is not yet one) | `unresolved-tension` |
| a condition that two or more confirmed scope differences name (`python3 tools/mesh.py contradictions scope`): what does it change, and why? | `open-question` |
| authors' open questions not taken up | `open-question` |
| oddities not taken up | `unexplained` |
| assumptions not taken up | `untested-assumption` |
| models not taken up | `unvalidated-model` (never tested outside the fitted range) |
| limitations not taken up | `method` or `scope` |
| condition variables only ever held at one value; sparse condition pairs | `untested-region` |
| numeric variables never measured as an outcome | `unmeasured` |
| source units not fully extracted | an extraction gap, rung 1 |
| most-cited sources not in the brain, and `ledger/reading-queue.md` (what the skills suggested, the recent works citing the sources, the works cited where gaps and tensions rest) | a brain gap, rung 2 |
| evidence the sources do not give (`missing::`) | marked "supplementary material unread": an extraction gap, rung 1, so get the supplementary material. Otherwise a missing method or basis that a finding or design depends on is a gap of kind `method` or `untested-assumption`, and missing data or statistics a gap of kind `unmeasured` |

For each sparse pair the scan names, run `python3 tools/mesh.py matrix <variable> <variable>` to see exactly which combinations nobody has measured. Read the **Open questions** and **Relationships** sections of the main concept hubs too: a relationship stated with no finding behind it is a gap. The marked PDFs help with rung 1: passages with no highlight were never carded.

**High-priority concepts get a wider scan.** For each concept set to high, `gaps` also lists every untested combination of its variable with the others (not only the sparsest), each line under the hub's **Relationships** with no finding, tension or gap behind it, and each **Open question** not yet a gap card. Take each up as a candidate, or note on the hub why it is not one.

## 2. Choose the key gaps

Most signals are not worth a card. Keep a gap when the answer would matter, judged on three things:

- **Dependence.** How much rests on it. `python3 tools/mesh.py impact <id>` shows what depends on a card, and a gap on a hub concept outranks one at the edge.
- **Decision value.** Would the answer change a finding's status, separate rival hypotheses, or change what the user does next?
- **Tractability.** Could a paper or a feasible experiment answer it?

Give it a priority, the same scale every card uses (`brain-mesh`): `high` when the brain's conclusions turn on it, `normal` (the default) when it would sharpen them, `low` when it is worth recording and no more. Set it with `python3 tools/mesh.py priority G004 high "<why>"`, which records the reason; the old 1/2/3 in Codes is converted by `build`.

Search existing gap cards first (`python3 tools/mesh.py find <words> --type gap`). The same unknown reached from two directions is one gap; add the new origin to its `from::` line.

## 3. Write the gap card

```markdown
---
type: gap
status: open
priority: high
updated: 2026-11-20
---
# Film thickness has never been measured in acetonitrile, so swelling is not ruled in or out there

**Unknown.** One or two sentences stating exactly what is not known, with its scope.

## Why it matters
What depends on the answer: which findings, hypotheses or decisions change.

## What is known
The nearest evidence, with links, and how far it reaches.

## Search log
- Not yet searched.

## What would close it
The observation, paper or experiment that would answer it.

## Codes
- id:: G002
- kind:: unmeasured
- prioritised:: 2026-11-20 high — whether swelling explains the loss turns on it
- from:: [[P001-005]], [[X001]]
- concepts:: [[film-thickness]], [[acetonitrile]], [[swelling]]
```

`kind` is one of: untested-region, unreplicated, unresolved-tension, unexplained, untested-assumption, unvalidated-model, unmeasured, open-question, method, scope. The title states the unknown as a full sentence or question. `from::` lists the cards that reveal the gap.

**What would fill it, for calibration (2.3.14):** in either format, a gap also states `- expects:: [[film-thickness]] | [[solvent]] = [[acetonitrile]] — for: a film thickness measured in acetonitrile at 25 and at 45 °C`: the variables a measurement must be of to bear on the gap, under which conditions, and what it would show. A gap needs no `against:` part. New evidence that names the variable and every condition of the line is then paired with the gap and judged (`mesh.py calibrate pairs G002`), so a paper that fills it cannot go unnoticed; evidence that names the variable and leaves a condition unnamed is listed as possible (`--possible`) and not owed. The cards on the gap's `from::` line are where the question arose: they are its subject, and are not judged for or against it.

**What would close it, in a format-2 vault** (2.0.0): the section's answer also goes into Codes, once, as `- closes_when:: <the evidence that would close it>`, so the gap can be closed by the evidence and not by a judgement made after the fact: `- closes_when:: film thickness measured by ellipsometry in acetonitrile at 25 and 45 °C`. `check` warns of a `fillable` or `confirmed` gap without one. A closed gap keeps the line as the record of what closed it.

Status moves through: `open` (found, not yet searched), `fillable` (papers found, not yet added), `confirmed` (searched; the literature does not answer it), `planned` (an experiment is registered against it), `closed` (answered; `closed_by::` names the cards), `dropped` (ill-posed or not worth pursuing, with the reason in the prose).

## 4. Take each gap up the ladder

Record every step in the card's **Search log**, dated. The log is what makes an absence claim checkable and repeatable.

**Rung 1: is it in a source we already hold?** Look at `index/coverage.tsv` for the sources that share the gap's concepts. If any relevant section, table, figure or supplementary item is not `full`, or the question is finer than the extraction was, run a lens pass (`brain-mesh-add-paper`). If the answer turns up, card it, set the gap to `closed` or `dropped`, and say in the log that it was an extraction gap.

**Rung 2: is it in the literature?** `python3 tools/mesh.py prior-art G003` plans this search and `prior-art add` records it, writing the log line, `searched::` and the status below (`brain-mesh-prior-art`, which also covers the other kinds of open question and lists what is due: `mesh.py agenda`).

- Build queries from the gap's concept cards. Their names and `aliases` are ready-made synonym lists; combine the variable, the system and the condition.
- Use whatever search this session offers: literature connectors, a literature-search skill, web search. Use at least two independent routes for a high-priority gap.
- **Ask what is already on file first** (1.40.0): `python3 tools/mesh.py forward about <concept> [<concept> ...] [--since <the year the question was posed>]` lists the works citing the brain's sources whose title or abstract names every concept given, newest first. A paper that takes up a question nearly always cites a paper that posed it, so this is the quickest look for "we have not read it, but it exists". Each work listed is one to read or to index, never evidence. Nothing listed does not mean nobody has done it: it means no work that cites these sources says so in its title or abstract, and the line it prints says how many abstracts are on file (`python3 tools/mesh.py forward abstracts` fetches the rest). Record the look in the gap's search log like any other.
- **Check the gap against the indexed literature** by the full read or by the ranked list (`python3 tools/mesh.py literature --against G003`), never by the concept-rule count alone, which links under half of the works that bear on a card (`brain-mesh-citation-index`, section 7a).
- Follow citations as well as keywords. Start with the works the brain's own sources cite in the passages this gap rests on: the gap's entries in the Backward part of `ledger/reading-queue.md`, or the reference cards whose "Cited by" names the gap's evidence cards. Then the most-cited references (`index/frontier.tsv`) and the papers that cite the brain's key sources: the queue's Forward part, from `python3 tools/mesh.py forward` (run it if the queue's staleness line says sources are not yet searched).
- Look for recent work first: the last five to ten years, then reviews, then the classic papers those cite. A fundamental older paper that recent work still rests on is admissible, but an old paper alone rarely settles whether a gap is still open.
- **To focus reading on one gap**, `python3 tools/mesh.py capture plan <gap>` gives what would close it, its ready queries and where each pool of unread works stands (`brain-mesh-capture`).
- Screen each hit against the gap as stated: does it measure this variable, in this system, under these conditions? A paper on the general topic does not fill a specific gap.
- Log the date, where you searched, the exact queries, the number of hits, how many were screened, and a one-line verdict on each serious candidate.

Then:

- **Papers that would fill it.** Set status `fillable` and `- searched:: <date>`. Put each on the reading queue, whether or not it has a reference card: `python3 tools/mesh.py queue add <doi | R id | "author year title"> --why "<the gap it would fill, and whether the full text is openly available>" --from gaps:G003` (`--high` for one the gap cannot do without). It finds or makes the reference card and records the suggestion; the generated queue lists it with every reason given. Tell the user which PDFs to supply; full text often cannot be fetched from here. Once a paper is ingested with `brain-mesh-add-paper`, its step 8 decides on the gap: `closed` with `closed_by::` if it is answered, a rewritten **Unknown** if it is only narrowed, or a `reviewed::` line saying why it is untouched. `check` will not let a paper that bears on an open gap stay undecided.
- **Nothing answers it.** Set status `confirmed` and `- searched:: <date>`. Word the conclusion as what it is: "no answer found in <where> on <date>". Never "nobody has done this".

**Rung 3: a research gap.** A confirmed gap goes into the research-gaps document and is offered to `brain-mesh-experiment`. From then on the reading queue stars (★) every work cited where it rests: read those before designing anything, since one of them may answer it after all. When an experiment is registered against it, set status `planned`. When results answer it, `closed`.

**Say where the gap stands (2.2.0).** The status says how far the search went; three lines on the card say what
answers it, so a gap is never left "open" after its own search log names the paper that answers it:

```markdown
- answered_by:: [[P003-003-capacity-recovers-on-cooling]] — what of the gap this card answers
- answered_outside:: 10.1000/example.2024.17 — one sentence on what the paper reports
- still_open:: the part no card and no paper answers
```

`python3 tools/mesh.py answer <G###|question card> by <card> ["<what it answers>"] | outside <DOI> "<what the paper
reports>" | open "<what is still open>"` writes them (`--dry-run` prints the line and writes nothing). `answer <id> undo by <card> | undo outside <DOI> | undo open` takes that
one line off again (2.3.1); to reword a line, undo it, then answer again. A gap with
`answered_by::` or `answered_outside::` and no `still_open::` is not listed as open by `gaps`, `gaps --ranked` or the
routes; the same holds for an authors' question card. `gaps` and `gaps --ranked` print each gap's standing, and flag
**an answer is waiting to be read** where the gap's own Search log, the outside ledger or the reading queue names a work
as answering it: read that work before anything else is done on the gap. An answer outside is a lead until its source is
carded: put the paper on the reading queue and set the status to `fillable`.

**Before a gap is shown to the owner as open** (2.2.0): check it by the rule **Known, partly known, not known**
(`brain-mesh-access`: `stated`, a second search with other words, the abstracts on file), run the outside check
(`python3 tools/mesh.py outside <key>`, which works for every key `gaps --ranked` prints), and have it challenged
(`brain-mesh-discover`, **The challenge**: `challenge packet G###` for the second reader, `challenge record` for the
verdict). A gap that fails any of the three is not open.

A search goes stale: after 90 days for a high-priority gap, 180 for normal and 365 for low. Repeat it before an experiment is designed on a confirmed gap, and whenever `python3 tools/mesh.py health` reports it as stale; `check` warns about a high-priority gap whose search is stale or not yet made.

## The proposition pilot (1.39.5)

The brain codes what a card is about, not what it asks or asserts. So a question and its answer are joined only by the concepts they share, and that join finds few of the answers the brain already holds: on the working vault, 13 of 91. A proposition line on each card (a stance, the two things related, and the system) is the proposed remedy. It would be a large recode, so it is tested first on the answers the brain knows: every card that a card of another source supersedes (`- superseded_by::`), and the card that supersedes it.

The pilot is a registered test. Its order is fixed and the tool enforces it.

1. **Prepare.** `python3 tools/mesh.py pilot prepare` writes `ledger/pilot-propositions/worklist.md`: every such card once, in an order nothing about the cards decides, without its id, its source line or its links to other cards. It also writes `lines.md`, empty.
2. **Seal, on the user's word.** The user sets the pass mark: how many of the known answers the lines must recover. `python3 tools/mesh.py pilot seal --pass <n> [--max-joins <k>]` records it with the joining rule. The second number (3 unless given) is the most answering cards a posing card may join at the median, so that a line which joins everything cannot pass. Never choose the mark yourself, and never seal after a line has been written: the tool refuses both a second seal and a seal once `lines.md` holds a line. From the seal to the score the vault's concepts stand still (1.39.7): adopt, merge or file no concept and write no parent link, because the joining rule reads them and `pilot score` refuses a brain whose concepts changed after sealing. So settle the proposals waiting, and the parents of existing concepts, before the pilot is prepared.
3. **Recode blind.** Fill `lines.md` from `worklist.md` alone, in the format at its top. Whoever writes the lines does not open the cards, the hubs, the index or `git log`, and does not try to work out which items belong together; `mesh.py concept "<name>"` to find a concept's name is fine. Where agents are available, give each a part of the worklist and nothing else. One to three lines per item, or `- none:: <why>`.
4. **Score.** `python3 tools/mesh.py pilot score` runs only when every item has its line. It writes `result.md`: PASS or FAIL against the sealed marks, what the same cards' concept lines recover, a stricter and a looser rule for comparison, every known answer the lines missed with both cards' lines, and the joins the brain does not record. A line whose form cannot be read is named: correct its form, never its content. Do not change a line after seeing the score.
5. **Read it with the user.** A join the brain does not record is either an answer nobody linked or a false join: judge a sample of them together before trusting a pass. A fail is read from the missed answers: wrong concept, no concept for the thing, or two cards that state the proposition at different levels. Either way the next step is the user's decision; the pilot recodes nothing in the vault.

## 5. The research-gaps document

`python3 tools/mesh.py gapsdoc` assembles `gaps/RESEARCH-GAPS.md` from the gap cards:

- a summary table of confirmed and planned gaps, high priority first, with the date last searched and any experiment addressing each;
- the full human-readable part of each of those gaps, including its search log;
- gaps that papers may fill, and gaps not yet searched, as short lists;
- the sources cited.

Everything below its AUTO marker is regenerated, so edit the gap cards and rerun, never the assembled text. Above the marker, write and maintain an introduction: the scope of the brain, how the gaps were identified, where and when the literature was searched, the three or four gaps that matter most and why, and the limits of the search.

To share it outside Obsidian, produce it in whatever document format the user asks for, replacing card links with author-year citations and keeping the gap ids.

## 6. Close

- Add each key gap to **Open questions** on the concept hubs it concerns, with a link.
- Run `python3 tools/mesh.py build`, then `gapsdoc`, then `python3 tools/mesh.py log "gaps: <n> new, <n> fillable, <n> confirmed, <n> closed"`.
- Report to the user: how many candidates were extraction gaps, brain gaps and research gaps; the reading list in score order; and the top research gaps, each with one line on what would close it.
