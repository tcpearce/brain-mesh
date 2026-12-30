---
name: "brain-mesh-housekeeping"
description: "Keep a brain mesh healthy as it grows: health report, stale concept hubs, re-grading findings, merging duplicates, corrections and retractions, audits of old cards, and reconciling edits made in Obsidian. Use for tidy, audit, check or maintain requests."
---

# Brain mesh: housekeeping

> Part of every health check: `mesh.py chronology`. It lists the claims the brain asserts that have a shelf life —
> absences, firsts, limits of the day, counts of the day — oldest first, with the sources read since that bear on
> them. Settle what has moved on with `- superseded_by:: [[card]] — <what changed>`; that is progress, not a
> contradiction, and must not go on the contradictions register. It also names the hubs whose **What is known** is
> not oldest first; `mesh.py tidy --facts` puts them in order. `chronology <concept> --arc` tells one concept's history.

Read `brain-mesh` first, its FORMATS.md before writing or changing a card, and `brain-mesh-access` for syncing. Find the vault.

A vault that only ever grows drifts: hubs fall behind their evidence, findings keep grades they no longer deserve, searches age, and small extraction errors accumulate. Housekeeping is the work that keeps the brain trustworthy enough to design experiments from.

Run it after every five to ten sources, before the brain is used for a proposal or an experiment design, after the user has edited cards in Obsidian, and whenever a source is corrected or retracted.

## The routine

```bash
python3 tools/mesh.py build     # makes the connections that need no judgement, then: errors, duplicate warnings, prose and Codes out of step, changed source files
python3 tools/mesh.py health    # the queues below, ending with what is left to mesh
```

`build` resolves connections by default (1.34.0), so every routine, every `sync` and every scheduled run starts with them made: the handover of each source whose extraction agent has finished (hub facts, key figures, links within its batch, contradictions) and every concept an indexed abstract names in its title or a claim. `python3 tools/mesh.py resolve --dry` shows what it would make. What needs judgement is left and reported: handover items on proposed concepts or unreadable (`handover --all`), and abstract mentions in the body only (`scan --abstracts`); item 23 works them. A vault turns this off with `"auto_resolve": false` in `MESH.json`, for instance while it is being restructured by hand.

Work through the results in this order. Fix what is clear. Bring to the user anything that is a judgement about their science.

**Housekeeping needs (2.2.0).** `health` lists, under **Housekeeping needs**, the needs that are not questions: a
concept defined in its own way by several sources, two names for one thing, a variable whose values are given in mixed
units. They never reach `routes`, `gaps --ranked` or a discovery session, so this routine is the only place they are
worked: settle the definition on the concept card, propose the alias, or declare the unit conversion (`units set`, on
the owner's word). The same section names each **condition variable**: a concept that cards use mostly in `when::`
lines, above `condition_share` in MESH.json (0.6 unless the owner sets it). Needs built on one are left out of the
question lists; `routes --why <key>` says why for one.

**Reporting inconsistencies the reader caught (2.2.0).** `health` lists the oddity cards with `origin:: claude` or a
`flag::` line: a count, a number or a claim the paper gives differently in two places. Raise each with the paper's
cards (correct a card that took the wrong one; say on the card which the paper means where it can be told); never
present one as a gap.

**Oddity cards not yet sorted (2.2.0).** `health` lists the oddity cards with no `oddity_kind::` line and neither
`origin:: claude` nor a `flag::` line. Read each against its page and write `- oddity_kind:: unexplained` or
`- oddity_kind:: reporting` (`brain-mesh-add-paper`, **Oddities: say which kind**); `gaps --ranked` counts the rest.

**Lines recorded at reading time (2.3.0).** `health` counts how many models and analyses say what they were fitted on,
tested on and how (`fitted_on::`, `tested_on::`, `test_kind::`), how many model cards with an equation say how each
parameter was set (`parameter::`, 2.3.16; none where the relation has no parameter), how many sources with a model had their
results gone through for those that test it (`tests_looked::`; `tests P012 --look` lays them out, a source at a time), how many assumption cards say whether they are tested
(`tested::`) and, where the vault declares spaces, how many cards say which space the quantity lives in
(`measured_in::`). A card without one: the source does not state the fact, or nobody has looked. How many cards with a
value have no `n::`, and how many method cards describe a `panel::`, are given for information and are no fault. The
optional lines, `space_map::` and `space_geometry::` (FORMATS.md, **Optional lines**), are not
counted, and no card owes one. Where `check` says "older form of space_map::", rewrite the line from its card in the typed
form (2.3.2): the kind it names is the likeliest, not a ruling, and a line with no statistic comes off. The same goes for
"older form of space_geometry::" (2.3.7): a distance measure has no typed property, so that line comes off. Where `check` says
that a dimension "cannot exceed" a number, read the counts, the value and the estimator against the page and correct the line;
if the paper does say so, keep it and say on the card what is wrong with the estimate. To bring an existing source up to date:

1. **All but `measured_in::` need the paper.** Make a re-read pass: open its anchored text beside its cards and write the
   lines as `brain-mesh-add-paper`, **Lines recorded at reading time**, says, changing nothing else on a card. One agent a
   source where there are many (`brain-mesh-batch`), writing only in that source's folder. Never fill a number from
   memory or by inference.
2. **`measured_in::` comes from the cards alone,** read one by one; open the paper only where a card is unclear.
3. `python3 tools/mesh.py check P012` at 0 errors: a malformed line is an error, a missing one never is.
4. **A second reader checks a sample,** at least one card in ten and never fewer than twenty lines over the batch, against
   the paper, without having written any of them. A line kind on which the two often differ is not used until its rule is
   put right and its lines redone: say so to the owner with the count.

`python3 tools/mesh.py tests P012` and `python3 tools/mesh.py pool <variable>` then show what the lines give. `check`
warns of a model tested on its own fitting data or not tested: that is a fact about the paper to say where the result is
used, not an error to clear.

**Question cards that hold several questions (2.2.0).** `health` names each question card whose title holds several
questions ("poses three questions: …"). Such a card ranks below single questions in `gaps --ranked`; split it into one
question a card (`brain-mesh-add-paper`), keeping the anchor, and retire the compound card as a pointer.

1. **Errors from `build`.** Broken links, missing codes, anchors that do not exist, a source file whose checksum no longer matches. Fix all of them. A changed source file is restored from a backup or from git, never re-sealed, unless the user confirms that the registered file was the wrong one. A text file registered before 1.35.1 can show as changed on every copy but the one that registered it, because git keeps text with LF line ends and the checksum was of the CRLF file: `check` says so when that may be the cause. Run `build` on the copy that registered it, which records the checksum git keeps; if that copy is gone, ask the user to compare the file with the original download, and only on their word that only the line ends differ, `mesh.py seal P012 --again <file> --why "<how they checked>"`.
2. **Cards with only a page-level marker.** Their `loc` phrase was not found on the PDF page. Correct the phrase or the anchor so the card sits on its passage.
3. **Duplicate warnings.** Same-source near-duplicates, parallel results from different sources left unlinked, repeated background claims, near-identical concept names, overlapping findings. Apply the duplicate rules in `brain-mesh-add-paper`; merge as described below. For the parallel results, `python3 tools/mesh.py parallels` lists them by quantity (1.39.9), largest first, and `parallels <n>` prints one in full. Most large entries are not one quantity: the cards are about different odorants, receptors or data sets and none says which. Work an entry card by card: add the condition that says which (`- when:: [[<the class>]] = <its name>`, `brain-mesh-add-paper`, **Say which one**), or another condition that really differs (how many components, which data set), or correct a variable that is not the one measured. Cards that then name different members leave the entry by themselves. What remains and truly is one quantity is linked (`replicates`, `contradicts`, `extends`) or cited together in a finding. Only what remains and is not one quantity, and cannot be told apart by any condition, is dismissed, a whole entry at a time and on the user's word: `python3 tools/mesh.py parallels dismiss <n> "<why>"`.
4. **Concept hubs older than their newest card.** Reread the cards listed under **Where it appears**, then bring **What is known**, **Relationships** and **Open questions** up to date and set `updated`. The hubs are what the user reads, so a stale hub misleads even when every card beneath it is right. A hub with a definition and nothing else is the stalest of all: count those too. **Many hubs at once, with agents:** hubs are shared files, so agents never write them. Each agent takes a list of hubs and writes a draft of each hub's hand-written sections into a folder outside the vault that the session names (its scratch or temporary directory). The session then puts each draft in place by hand or with a short script that keeps the live front matter, the generated block between `<!--AUTO:START-->` and `<!--AUTO:END-->`, `## Linked from` and the Codes, refuses a draft whose definition differs from the live one (a definition change is the user's call), and sets `updated`. Then `build`, and read the hub checks it reports (lines whose evidence cites works the line does not credit, issue #61).
5. **Findings whose status no longer matches their evidence.** Re-grade: still `single-source` after a second source supports it, still `established` after counter-evidence arrived, graded above `single-source` on one paper.
6. **Old gap searches.** Repeat them with `brain-mesh-gaps`. A confirmed research gap is only as good as its last search.
7. **Claims, observations and models cited by nothing.** Either integrate them into a finding or a tension, or leave them deliberately. Not every card needs a finding, but a paper's main results do.
8. **Flagged cards.** Go back to the PDF page, resolve the doubt and remove the flag, or keep it with a clearer note.
9. **Concepts used by at most one card.** Fold them into a broader concept as an alias, or leave them if more sources on the topic are coming.
10. **References.** `check` warns when a source's reference list is extracted but not turned into cards (`cite P012`), when two reference cards look like the same work (merge them: the survivor takes over every `cited_by::` line), and when a card has no year or a malformed DOI. `health` counts the papers whose reference list was never extracted: run `refs` on them (add-paper step 1). Read `ledger/reading-queue.md` with the user and record each decision with `queue mark <ref> queued` (they are fetching it) or `queue mark <ref> skip` (it will not be read), so the list stays short. Cards a later source has made `held` need nothing. `health`, and the last line of `sync`, say how current the queue is: sources not searched forward (`forward`), suggestions undecided or works queued with no PDF for over 30 days, and cited works not yet indexed (`brain-mesh-citation-index`). Work them off here.
11. **Undecided gaps, tensions and hypotheses.** `check` lists each open one that an integrated paper bears on without a recorded decision. Decide as add-paper step 8 says: a status change with its `graded::` line, or `- reviewed:: <date> P012 — untouched: <why>`. It also flags experiments still planned against a closed gap and hypotheses explaining a resolved tension: amend, abandon or re-grade them.
12. **Claims, data sets and code.** Integrated papers without a claims card; claims linked to findings that no longer cite their evidence; data-set and code cards with no study (`used_by::`), no location, or a summary too thin to stand in for a README; two cards for one data set or repository (merge them).
13. **Priority.** `health` opens with the focus (the cards the user set high, and how many cards each lifts) and orders its queues by effective priority; low-priority sources drop out of the unused-evidence list. Work high items first. It also lists high cards untouched for 90 days (ask the user to confirm them or set them back to normal), disagreements on high concepts (tension candidates) and lens passes worth making for high concepts. In periodic audits, sample high-priority cards at twice the rate.
14. **Concept scan and citations.** `check` warns about sources whose text names a concept in passages no card covers and no decision answers (often because a concept was added after the source), about cards whose passage cites works but which carry no `cites::` line, and about hub lines that state a cited fact without its work. `python3 tools/mesh.py scan` lists the sources with work left; clear them with `brain-mesh-concept-scan`. Proposed concepts the user has not answered: `health` opens with how many wait and what depends on them. Run `python3 tools/mesh.py staged`, show the user the numbered review list and act on the numbers they give (`brain-mesh-access`, **At the end**).
15. **The contradictions register.** Contradictions are graded by one definition (`brain-mesh` SKILL.md, **What counts as a contradiction**) and count only once a second reader confirms them. `health` says it in one plain section, **What waits for a reader of contradictions** (proposals awaiting a second reader with the oldest, those disputed between two readers, sources never read for conflicts in a pass, and what the readings have settled), and `sync` and `weekly` say the same; its lists name each card by id and sides only. That tells the session that reading is owed; it is not where the reading is done. The second reader works only from `python3 tools/mesh.py contradictions review`, as `brain-mesh` SKILL.md, **The second reader**, says, as a reader who did not propose them and without opening their cards. Any difference of grade between two readers is settled by a further reader by majority; a card is retired only when two readers graded it none. `health` also lists the proposals **waiting for another work to be read** (a conflict with a work the vault holds or cites but has not carded): extract or queue that work first (`queue` lists the held ones), and once it has cards run `contradictions complete <V###> <card>`. A conflict a confirming reader marked a misreport is listed apart, like a source against itself, and is not counted among the open contradictions. Cards logged before 2.1.0 (no `proposed::` line) count as proposals awaiting a second reader; nothing is rewritten. `check` warns about a proposal with no `grade::`, a scope difference with no `condition::`, contradiction cards still missing **Why both cannot hold** or **Ways out**, and, once a paper is integrated, confirmed conflicts it bears on with no decision; it notes a condition written in plain words, a concept worth proposing. `health` lists, in every vault, what awaits a reader, the prompts worth a reader's look (never counted as contradictions), the confirmed conflicts nothing works on, the disagreements on high-priority concepts, and the coverage by passes: sources read in no pass, in one, in two or more, and how many of the latest pass's finds were new (`ledger/conflict-passes.md`; `contradictions coverage` gives the estimate of what is still unfound once three or more conflicts were found twice, and which way of reading pays). A source no pass has read is owed one (add-paper, **Read for contradictions**); a source whose two passes found mostly different conflicts is owed a third. Read `ledger/contradictions.md`: a confirmed conflict that nothing works on goes to `brain-mesh-discover` (contradiction pass) or `brain-mesh-experiment`; a condition several confirmed scope differences name goes to `brain-mesh-discover` as a moderator; one whose side was retired or corrected is re-read and dissolved, resolved or kept with a `graded::` line. Numbers compared by the tooling (`contradictions values`) are a check on how values are filed, not a source of contradictions.
16. **Study profiles, independence and the basis of relations.** `check` warns about extracted sources with no study profile, about `affects::` lines with no basis or with `tested` and no experiment behind it, and about `probable` or `established` findings whose sources are not independent. `health` lists findings to regrade for that reason, and `independence` shows the groups. Fill the profiles from each paper's methods; regrade, or declare the sources independent on the finding with the reason.
17. **Hubs that have grown long.** Split: propose narrower concepts to the user with the hub as their parent (`propose <slug> "<definition>" --broader <hub>`); `adopt` writes each one's `- broader::` line pointing at the hub. Then move the relevant lines to them, and re-point the cards whose statement is specifically about the narrower concept.
18. **Experiments registered or running for a long time; sources not yet integrated.** Ask the user, or finish the integration.
19. **Mined cards with newer evidence.** Run `python3 tools/mesh.py discover --recheck` and take the changes to the user (`brain-mesh-discover` section 8). The housekeeping signals of `discover` (`links`, `implied:data`, `genealogy:held`) can be done without asking; everything else from the miners is proposed, never written unasked.

20. **Hypotheses the brain has moved past.** A hypothesis never deepened, or deepened before the newest evidence that shares a concept with it, is being tested against a brain that has since changed. Run `python3 tools/mesh.py hypothesis deepen <H###> --write`, judge the new lines, and rewrite the rationale, the rivals and the predictions against what they say (`brain-mesh-experiment`, section 2.1). Deepen before registering an experiment, never after.
21. **Studies whose data or code moved after they were sealed.** The analysis plan is sealed; its inputs are not. Check that the study still runs on what it registered: if the data-set or code card changed in a way that matters, write it under `## Amendments` on the experiment card before the run, or re-register.
22. **Citation-index entries whose work has since been read.** `health` lists a work here once a source that holds it has evidence cards; a work held only by a registered source, with no cards yet, is counted under **Not yet** and keeps its index until then, since nothing would take the abstract's place on the hubs. Remove the index from the reference card (its `## Abstract`, `## What it claims`, `- concepts::` and `- indexed::`), as add-paper step 8 says: an abstract is the authors' summary of themselves, and nothing should rest on it once the text is in the brain and carded. Do not retire the reference card itself: it carries the work's `cited_by::` lines and the links of every card that cites it.
23. **Concepts not yet meshed everywhere.** `ledger/concept-coverage.md` lists every concept still to look for in a source or an indexed abstract. Run `python3 tools/mesh.py scan --abstracts --apply`, judge the mentions it leaves (link, or `concept_decided::` on the reference card), and work the sources by the sweep in `brain-mesh-concept-scan`. A concept that floods the list with passing mentions needs a narrower alias or `abstract_scan:: title`, not hundreds of decisions. The aim is an empty **Still to mesh** section.
24. **Concepts that hang from nothing** (1.39.6). `python3 tools/mesh.py parents` lists every concept with no `broader`, `part_of` or `no_parent` line, numbered, with what uses it and the parent its own name ends with where there is one (`ledger/parents.md`). A flat ontology cannot say that two cards are about the same thing at different levels, so this list is worked down, not left. Propose a parent for the ones you can place: `python3 tools/mesh.py parents suggest <n> <concept> [--part-of] <n> <concept> ...`, as many pairs as you like in one call. Where the right parent is not a concept yet, propose it first (`propose`), for the user to adopt. Where a concept sits at the top of its branch, `python3 tools/mesh.py parents top <n> "<why>"`. Then print the list again and show it to the user: every parent link is their call. `python3 tools/mesh.py parents accept <numbers|all> [--except <numbers>]` writes what they approve, and only what the list last showed. Never write a `- broader::`, `- part_of::` or `- no_parent::` line on a concept card by hand or by script.
25. **Likely mentions in concept text** (2.3.8). `build` links every sure mention itself. `python3 tools/mesh.py interlink` lists the likely ones: the words of a name in another order, an inflected form, a word more or fewer, a misspelling. **The default list is the one to work**, and the only one `health` counts. Below it is a low band (2.3.9) of matches that readers mostly refused: a word left out that tells the concept from others, an everyday word alone, a name in a citation, a concept of low priority, words that run across two phrases. Read it (`interlink --all --concept <c>`, each with its reason) only when a concept is known to be under-linked; `yes all` takes none of it. Read the sentence, never the score alone, and answer by number: `interlink yes <numbers> [--alias]` (`--alias` where the words always mean that concept, so that they are sure from then on) or `interlink no <numbers> "<why>"`. An agent may judge these, since a mention link is navigation and not a statement of the user's; it says in its report how many it took and how many it refused. `interlink --dry` lists the names two concepts share, which are never linked: take the name off one.
26. **Relations to state between concepts** (2.3.8). `python3 tools/mesh.py relations` is the whole list of pairs that a fact or the cards join and no concept card relates. Work it from the top: read the pair's fact and cards, record a proposal (`relations suggest`), then show the user `relations --waiting` and write what they accept (`relations accept <numbers>`). The list leaves out settings, techniques no fact joins to their subject, and pairs named together no more than chance would have it; its head says how many (`relations --all`). Never accept on your own reading. A pair marked "read again" was judged unrelated before new cards came. Report how many were proposed and how many wait.
27. **Calibration owed** (2.3.14). `health` opens with a **Calibration owed** line while any conclusion is behind the evidence, and `python3 tools/mesh.py calibrate` says what: the theories, hypotheses, findings, tensions, contradictions and gaps that state no `expects::` line (write one on each, as `brain-mesh` FORMATS.md says; without it no new evidence is paired with the card), the pairs never judged, the judgements reopened, the evidence withdrawn, and any `predicts::` line it cannot read. A pair is owed where the evidence card names one of the line's variables and every condition concept of the line, or where the conclusion links the card in its own text ("cited by the card itself"). A card that names a variable and leaves a condition unnamed is a possible pair: `health` and `sync` count those on a line of their own ("possible, a condition not stated"), they are never owed and never count against the ceiling, and `mesh.py calibrate pairs --possible` lists them. Work `mesh.py calibrate pairs` from the top, since it lists first what a card cites itself and then what could most move a standing: judge each pair from the list where it can be judged and open the card where it cannot, then `mesh.py calibrate judge <conclusion> <evidence> supports|contradicts|narrows|outside|unclear "<reason>" --by <who>`, or a table with `--from`. Then read `mesh.py calibrate moved`: every standing a judgement moved, and at its end the cards whose text a reader now revises (set `updated:` when you have; a theory's text changes on the owner's word). Close with one sweep, `mesh.py calibrate sweep --n 1`: read the conclusion least recently swept against the evidence the pairing did not propose, its possible pairs first, judge what bears on it, and record `mesh.py calibrate swept <card> --by <who>`; the share of judgements found this way is the pairing's miss rate, which `calibrate` prints together with how many of them were on a possible pair: what it costs to owe a pair only where every condition is named. Never set `calibration_ceiling`: it is the owner's number. `health` also counts the theory and hypothesis cards that state no mathematics; each owes its `## Mathematical statement` section, written from the sources and never from memory.

Finish with `build`, then `python3 tools/mesh.py log "housekeeping: <what was done>"`.

## Splitting and merging synthesis cards

The identity rules in `brain-mesh-add-paper` step 8 decide when two findings, tensions, gaps or hypotheses are one card, and when one card has become two.

- **Split a finding** when the one-sentence test fails, when `check` reports evidence outside its scope or supporting cards that disagree, or when its evidence falls into groups by condition with different results. Write a sibling finding for each scope, with the scope in its title and `when::` lines, and move the evidence to the finding it belongs to. Keep the original card for the scope it still describes, or retire it as a pointer to its successors with `merge`; never delete it. Record the change with a `graded::` line on each card involved.
- **Split a tension** whose sides argue about different quantities or conditions: one tension per question that would settle it.
- **Merge two findings, tensions, gaps or hypotheses** whose identities match (same proposition and scope, same settling question, same closing measurement, same predictions), as below.
- A gap partly filled by a new source is narrowed, not duplicated: rewrite what is still missing, and keep the evidence that narrowed it in its Codes.

## Merging

Merging keeps both ids: the dropped card becomes a pointer. To delete a card outright, see **Removing a card** in `brain-mesh-access` (`mesh.py remove`); it is for cards added by mistake or that must not be kept, not for wrong or duplicate cards.

Never delete a card file; other cards and the user's own notes may point at it.

1. Decide which card survives: the older id, unless the newer card is clearly the better one.
2. Move anything worth keeping into the survivor by hand: for a concept, its aliases and the lines of its article; for an evidence card, its anchors and any detail the survivor lacks.
3. `python3 tools/mesh.py merge <keep> <drop>` redirects every link and retires the dropped card with a pointer to the survivor. Merging two concepts carries the dropped one's `space::` and `space_role::` lines to the kept one where it has none, and says so when the two were placed differently (1.47.0): tell the user which stands.
4. `build`.

Two cards from different sources that say the same thing are not duplicates. They are independent evidence and stay separate, linked by `replicates`.

- **Two concepts the papers seem to use as one.** Before merging, read how the cited literature uses each (their hubs list the indexed works, with what each claims). If the meanings differ even slightly, put the choice to the user with the difference stated: merge, keep both and link them, or make one an alias. Merging concepts, splitting them and changing a definition are the user's decisions, like a new concept.
- **Reference cards are merged only when they are one work.** Two entries one source cites under different numbers are two works (issue #62), even when their titles are close; compare authors, year, journal and pages, not title words alone.
- **Undoing a wrong merge.** Remove the `- retired:: merged into …` line from the dropped card, restore what it lost (for a reference card, its `- cited_by::` lines, read again from each citing source's `P###_refs.md`), and re-point the links `merge` redirected that belonged to it: `python3 tools/mesh.py impact <survivor>` lists what links the survivor. If the dropped card has a true twin elsewhere, merge it into that twin instead. Then `build`, and log it.
- **Links left pointing at a merged-away card.** Re-running `merge <keep> <drop>` redirects them again, so run it once more for any merged pair a later edit or a late agent linked to the old id.

## Corrections and retractions

`python3 tools/mesh.py impact <card id or P###>` lists everything that rests, directly or through other cards, on a card or on a whole source: the claims built on an observation, the findings that cite it, the hypotheses those findings prompted, the experiments testing them, and the concept relations that cite it.

- **An extraction error found later.** Check the passage on the PDF page, then fix the card, prose and Codes together. Run `impact` on it and review each dependant. Log it.
- **A published correction** (erratum, corrigendum, notice). Register it with `python3 tools/mesh.py anchor P012 --correction notice.pdf`. Each correction is appended to `P012_correction.pdf`, sealed, and its paragraphs added to `P012_correction_text.md` as `^c0001`, `^c0002` …, numbered on so that anchors already cited never move. Add a `coverage::` line for it on the source card. Then fix each affected card, keeping its id: correct prose and Codes together, say in the prose what the correction changed, add `- corrected:: <date> — <what changed>`, and add an anchor into the correction (`[[P012_correction_text#^c0003]]`). `check` warns about a corrected card with no such anchor; `build` marks the correction notice like any other PDF; `health` lists the sources that have corrections. Run `impact` on each corrected card and review its dependants.
- **A retraction.** Do not remove the source or its cards; the history matters. Add `- retracted:: <date and reason>` to the source card's Codes and state the retraction at the top of its prose (`check` warns until the prose says so). One retracted statement within a source gets `retracted::` on its own card instead. From then on:
  - every card that rests on the retracted evidence, directly or through other cards, including concept hubs whose relations cite it, is a warning until it has been reviewed. Re-grade each finding as though that evidence were absent, re-open gaps it had closed, correct hubs and hypotheses, then record the review on the card: `- retraction_checked:: P012 — <what changed>`;
  - the source's marked PDF carries a RETRACTED banner on its first page, and concept hubs label its cards **retracted**;
  - `health` lists retracted sources with the number of dependants still to review.

- **A retracted cited work.** When a work the brain cites but has not read is retracted (an index such as PubMed marks it so), add `- retracted:: <date and reason>` to its reference card, then run `impact` on every evidence card that cites it (`- cites::`) and on the hubs whose lines credit it: state the retraction on each card that repeats the work's result, and record the review with `- retraction_checked:: R0123 — <what changed>`.

Tell the user what changed in the brain's conclusions, not only which cards were edited.

### A second independent reading, figures first (2.3.20)

A single reading of a paper is not enough for the papers that conclusions rest on. In the working vault, ten papers
behind its theories were read a second time by readers who never saw the cards, starting from the figures and taking
their values from the PDFs' vector drawings: between 5 and 24 cards of each paper were wrong, mostly values read off
figures by eye, and the readings found tests done one-sided, a goodness-of-fit statistic that left out the measurement
error, and percentages of the wrong total, which no card had recorded. Every one of those papers had passed a
verification pass, because a verifier who reads the cards first sees what the cards say.

- `python3 tools/mesh.py reread` lists the sources that theories, hypotheses or findings rest on (a judgement of the
  calibration ledger, or a link from the conclusion's text) and that have had no second reading, most conclusions
  first. `health` says how many there are.
- `python3 tools/mesh.py reread P012` prepares one: a folder outside the cards (`index/.scratch/reread/P012/`) holding
  the paper's PDFs and texts and nothing of the brain's, and two briefs. Give a reader that has never seen the cards
  `BRIEF-read.md` and that folder alone; it writes `read-P012.md`, every result with its reading error and how it was
  read, the equations, and the disagreements inside the paper. Then give a second reader `BRIEF-compare.md`: it matches
  every number on the cards against the blind reading, decides each difference at the page, corrects the wrong cards
  (`- corrected:: <date> — … — second independent reading, figures first`) and lists what the brain lacks that the
  conclusions resting on the paper would use.
- Copy both files into `reports/` and record the reading:
  `python3 tools/mesh.py reread P012 --done --checked <numbers checked> --wrong <cards corrected> --report reports/<file> --by <who>`.
  It writes a `pass::` line of kind `second reading` on the source card.
- Then carry the corrections: `check` lists every hub, theory, finding, contradiction and claims card whose text links
  a card corrected after it was last updated; the calibration ledger reopens every judgement on a corrected card
  (stage 4 of the calibration run). Card the missing results and the disagreements inside the paper (`oddity_kind::
  reporting`) as new cards of the paper.

Run the readers as agents, one paper each; the blind reader must be given nothing but its folder.

## Edits made in Obsidian

The user is free to edit prose. After they have, `build` shows what moved: a value or concept in the prose that no longer matches the Codes, a renamed file whose name no longer starts with its id, a broken link.

- Treat the user's prose as their intent. Where an edit corrects content, change the Codes to match, then check the PDF page to see who is right, and say so if the source disagrees with the edit.
- Where the intent is unclear, ask. Never silently revert a user's edit.
- A note the user made in `concepts/` becomes a concept card at the next `build` (`brain-mesh` FORMATS.md, **Concept cards**). Check its kind and aliases with them, then `scan <concept>` to find it in the sources already in the brain.
- A renamed file gets its id back automatically. If a card was renamed but kept its id at the start, `build` re-points the links. If the id was dropped, `build` restores it from the card's `- id::` line, keeps the user's wording as the slug, and rewrites the links Obsidian had pointed at the new name. A renamed concept keeps its old file name, which is its id, and gains the user's new name as an alias.
- A link list in Codes that names one card twice or has an empty item (`- concepts:: [[a]], [[a]], , [[b]]`), left by a hand edit or an older fold, is a `check` warning: each item would be counted twice, or as nothing, wherever links are counted. `python3 tools/mesh.py tidy [P012|<id>]` keeps each link once and drops the empty items, and changes nothing else. `adopt <name> into <concept>` does this itself on the lines it rewrites.
- Edits inside `## Linked from` or an AUTO block are overwritten by the next `build`. Move anything of value into the card's own prose first.
- The user's own highlights and notes on a marked PDF are saved by `build` to `P012_annotations.json` (committed; the marked copy is not) and drawn again each time the copy is rebuilt, on every computer. Annotations on an original PDF change its checksum: move them to the marked copy and restore the original.

## Periodic audit

Checks on anchors and numbers catch transcription slips, not misreadings. Every so often run `python3 tools/mesh.py sample P### 10` on a few sources, favouring older ones and those the main findings rest on. Read each card against its passage on the marked PDF for meaning, completeness of conditions and fairness of status.

Run `python3 tools/mesh.py routes --readiness` as part of each audit: it says how much of each dimension discovery reads is coded (methods linked to techniques, conditions, data sets, definitions, reference lists, outside checks) and which routes each limits. The lowest lines are the coding work that would let the miners see most.

Where the session can start subagents, give each source's sample to one; it returns only the cards that need correcting, with what is wrong and the page, so the main conversation does not hold every card read.

Log the result, for example `audit: 30 cards across P004, P011, P019; 1 corrected`. If more than about one card in twenty needs correcting in a source, re-verify that source in full.

**Practice against the skills.** After a long session, or one that needed scripts of its own, compare what was done by hand with what the skills and `mesh.py` say. Every ad hoc script, workaround and correction the user gave is either a gap in the method or a departure from it. File each gap as an issue on the method's repository and close it there with a test (`brain-mesh-access`, section 8), and fix any departure in the vault. The user asked for this on 2026-11-27: practice that lives only in one session's scripts is lost to the next.

## Sealing a pilot (2.0.0)

A change that would re-read or re-code cards already in the brain (a new card line written across old cards, a migration, a recode by a new rule) is first tried on a sample, and its pass marks are fixed before anything is scored, so that no mark can be moved once the result is seen.

1. Write the sample into the vault: a file listing what the pilot runs on, one item a line (source ids, card ids, pairs). Lines that are blank or begin with `#` are not items.
2. Ask the vault's owner for the marks. They are the owner's decision, never the session's: what is measured, and the value it must reach.
3. Seal: `python3 tools/mesh.py pilot seal <name> --mark "correct >= 0.9" [--mark "false-joins <= 3" ...] --sample <file> --note "<what is being tried>"`. It records the marks and the sample's checksum in `ledger/pilots.md`. A name is sealed once; `prepare`, `seal`, `score`, `status`, `list` and `show` cannot be names.
4. Run the pilot on the sample, write each measure as a `<measure> = <number>` line in a results file, and score: `python3 tools/mesh.py pilot score <name> --from <file>`. It refuses while a sealed measure has no result or the sample has changed since sealing, and records the result whichever way it falls. It passes only when every mark is met.
5. A failed pilot stays on record. The change is dropped, or redesigned and sealed again under a new name; the old marks are never edited.

**The owner's own score as a measure (2.0.2).** Whether the brain tells its owner anything they did not know is measured by the owner and by no one else. Write a sheet in the vault listing what the brain put out on one question, one item a line beginning `- [ ]`, each in the terms of the science and with the cards it rests on. The owner writes `new`, `known` or `wrong` between the brackets of every item. `python3 tools/mesh.py pilot tally <sheet>` counts them and prints `owner-new`, `owner-known`, `owner-wrong` and `owner-wrong-share` as measure lines for the results file; it refuses a sheet with an item not scored. Seal the marks for these measures before the sheet is written. A session never scores the sheet.

`pilot list` gives each pilot's state, `pilot show <name>` its lines, and `health` lists the pilots sealed and not yet scored and names those that failed. The proposition pilot (`pilot prepare | seal --pass <n> | score | status`) keeps its own commands (`brain-mesh-gaps`).
## When the vault grows (2.0.1)

Measured on synthetic vaults made by `tests/scale.py` on two cores: at 100 sources (about 11,000 evidence cards) `health` takes 5 s, `check` 9 s, `discover` 13 s and `routes --readiness` 8 s, none above 0.35 GB of memory; at 400 sources (about 43,000 cards) they take 49 s, 86 s, 152 s and 58 s, at most 1.25 GB. A real vault's cards and source texts are longer, so `check` and `health` take longer there. At 400 sources discovery over the whole brain counts over half a million signals, far more than anyone can judge, though it prints only the head of each miner: once a vault is large, run discovery with a focus, `discover <miner> --focus <concept>` (or `--focus topic:<slug>` from `zoom`), rather than over the whole brain. `bash tests/scale.sh` measures it again.

## Versioning and safety

- One writer at a time. If the vault is in git, `python3 tools/mesh.py sync` before starting and `sync "<what changed>"` after each completed operation (`brain-mesh-access`).
- Before a large change such as a batch merge, a hub split or a migration, commit or copy the vault first.
- Tooling and card-format upgrades go through `brain-mesh-setup`.
- Publisher PDFs, their marked copies and anchored text stay out of any shared copy; see `brain-mesh-setup`.

## The calibration run (2.3.14)

One procedure keeps every conclusion in step with the evidence (`PRIORITIES.md`, function 3, items 11 to 13). It runs at three moments, so that the scheduled run deals only with what is left:

- **A paper is read:** `python3 tools/mesh.py calibrate digest <P###>` (`brain-mesh-add-paper`, step 8; in a batch the agent leaves `P###_calibration.md` and the launching session's `sync` takes it in).
- **A run of an experiment is sealed:** once its result cards are written, `mesh.py calibrate data <P###>` (`brain-mesh-experiment`, section 4b).
- **On a schedule, or on demand:** `mesh.py calibrate run [--since <date>] [<card>|--concept <c>|--source <P###>] [--budget <tokens>]`. It prints the worklist in the order of the stages below, each with its count and the command that works it. With `--budget` it prints the pairs themselves, the ones that could most move a standing first, until their size reaches the budget, and counts the rest as owed for the next run.

| Stage | What is done, and the command | Who | Waits for the owner |
|---|---|---|---|
| 0. Take stock | What is new since the last closed run: sources carded, data-set cards added, runs sealed, evidence corrected or retired, conclusions changed. `calibrate run` | tool | nothing |
| 1. New sources into the corpus | Each new source's accounts set against the theory cards. Not built in this version: done by hand in a theory pass (`brain-mesh-discover`) | reader | every new theory card |
| 2. New data against theory | Each new result judged against every line it is paired with. `calibrate pairs` (or `calibrate digest <P###>`), `calibrate judge`, then `calibrate data` for what each result did: it separates rivals, every account predicts it, an account forbids it, or no account bears on it | tool shortlists; reader judges; a second reader re-judges any judgement that contradicts or moves a standing (by hand in this version: the latest judgement stands) | nothing: judgements are recorded without the owner |
| 3. New data sets | The untested lines each could test, and a proposed experiment for each. `calibrate untested --since <date>`, `experiment new <card> --expects <n>` | tool lists and drafts | registering and running any experiment |
| 4. What changed underneath | Judgements reopened because a line was reworded or an evidence card corrected, retracted or changed. `calibrate pairs` lists them first; `calibrate judge` | tool reopens; reader judges again | nothing |
| 4a. Second readings | The sources that conclusions rest on and that have had no second reading, blind and figures first: `reread`, most conclusions first; `reread <P###>` prepares one (**A second independent reading** above) | tool lists; a blind reader, then a reader who compares and corrects | nothing |
| 5. Premises | Not built: there is no premise card yet | | |
| 6. Standings and measures | Worked out again at every command from the judgements on record, in two lines never merged (against the literature; with the brain's own results). `calibrate standing`, `calibrate moved` | tool | nothing |
| 7. Consistency | Not built in this version; the contradictions register and its passes stand as before (item 15) | reader, second reader | |
| 8. Proposals | Not built as a numbered list. The starting points are printed: `calibrate unexplained` (results no account bears on, by space and variable, and the contradictions and tensions nothing works on) | reader proposes (`brain-mesh-discover`) | every new theory, hypothesis and own account |
| 9. Experiments | By role and with the check for earlier runs: not built in this version. Drafts from untested lines come from stage 3 | tool drafts | every run |
| 10. Reading | Not built in this run; the reading queue is kept as before (`brain-mesh-capture`) | reader | |
| 11. Sweep | The conclusions least recently swept, each read against the evidence the pairing did not propose, its possible pairs first (a variable named, a condition of the line not). `calibrate sweep --n <k>`, `calibrate swept <card> --by <who>` | reader | nothing; the miss rate is reported, with the share found on possible pairs |
| 12. Text | Not built: the tool changes no card. `calibrate moved` ends with the cards whose standing moved since their `updated:` date | reader | a theory's text, and the superseding of a theory |
| 13. Frontier | Not built in this version | | |
| 14. Completeness owed | What the sources already read owe of their equations, their symbols, their figures and tables, how their models were tested and the conditions the owner requires, with the counts `health` gives; `owed --run [--budget <tokens>]` gives the sources most worth working first, one agent a source (the section **Completeness owed** below) | tool lists; an agent a source works its list | a new concept for a symbol; an entry of `requires` |
| 15. Report | `calibrate report` (standings that moved; results that separate accounts and that an account forbids, each marked as the literature's or the brain's own; the unexplained; what is owed; untested lines that held data could test), then `calibrate run --close --tokens <n> --by <who>`, which records the run in `ledger/calibration-runs.md` | tool; the session reports its tokens | the owner reads it |

A run records judgements and works out standings without the owner. It never writes a theory, hypothesis or premise card, places nothing in the spaces, runs no experiment and supersedes no theory: those wait for the owner. `mesh.py calibrate report` with no date reports since the last closed run, and `weekly` includes it.

## Running it on a schedule

Where scheduled tasks are available and the vault is somewhere a scheduled run can reach (a git repository, say), offer a weekly or monthly maintenance run. The run clones the vault and runs `sync`: its `build` makes the connections that need no judgement and `sync` commits and pushes them, so the vault's connections are resolved on schedule by default. It then runs `health` and `gaps` and reports the queues, any errors and what is left to mesh (`ledger/concept-coverage.md`, the handover items waiting). Apart from those connections it edits nothing: It may also assemble the what-changed digest (`report changes`) in its own copy and include it. everything that needs judgement it reports, and the next working session acts on the report. Never schedule it while extraction agents are writing in the vault's working copy on someone's computer: that copy must not pull until they have reported.

**What the run reports is the tooling's list, not the prompt's (1.49.0).** After `sync`, the run prints `python3 tools/mesh.py structures --weekly` and reports on every line of it: each structure the tooling keeps says there what a weekly run is to say about it, so a structure added to the tooling is covered at the next run with no change to the scheduled task. Write the task's prompt to say that, and not to carry a list of its own, which goes stale the first time the tooling grows (a run written in November reported nothing on spaces, parents or parallels in December). The same output ends with whether the vault's tooling is behind the repository. A vault whose tooling is too old to have the command is reported as behind, first, before anything else. The run reports; it places no concept, sets no priority and edits no card.

**The calibration run on a schedule (2.3.14).** The scheduled run prints `python3 tools/mesh.py calibrate run` and `mesh.py calibrate report` and reports both; `weekly` prints the same report under its line of counts. Where the vault's owner has allowed the run to record judgements, it works the stages above within the budget it was given and closes the run (`calibrate run --close --tokens <n>`); otherwise the next working session does, from the report. Either way it writes no card.

**The weekly record of counts (2.0.0).** Where the vault's owner has allowed the run to commit it, the run also writes one line of counts with `python3 tools/mesh.py weekly --write`, appended to `ledger/weekly.md`: the date, the tool version, and the counts it watches (sources and those read in full, evidence cards, concepts and those in no space, the last check's errors and warnings, contradictions, parallels, proposals, decisions owed after a paper, the reading queue, the vault's format). It is the one file the run writes by its own command, besides what `sync` commits, and it refuses a second line on the same date. It is for trends: `weekly --trend` shows the last lines and what moved, and the run reports each count that moved against the line before. Nothing else in the vault is changed by it.

**A scheduled run in a fresh clone (2.3.17).** The run's clone has none of the marked PDFs (git does not keep them), so its first `build` draws every card on every PDF again: on a vault of a hundred sources that is the better part of an hour, for copies the run never opens. Run its commands with `BRAIN_MESH_NO_MARK=1`; the record of what has been drawn, `index/marks.json`, is in git, so `check` still names the cards never drawn. Where the owner has not let the run commit `ledger/weekly.md`, there is no earlier line to compare with: the run prints `weekly` without `--write`, reports its counts, and says that no trend is kept until the owner allows that one file. In the warnings it reports, one kind is one rule: since 2.3.17 the check's summary counts a rule's warnings together whatever concepts, units, authors or lists of sources they name, so its counts can be quoted as they stand.

## Report

Give the user a short account: errors fixed; duplicates merged; hubs refreshed; findings re-graded and why; searches repeated; anything they need to decide; and the audit result.

## Keeping the spaces true (1.47.0)

Where the vault names spaces, four things decay if nobody looks, and `health` lists each as a queue:

- **Concepts in no space** (also said at the end of every `sync`). Show the user `python3 tools/mesh.py spaces` and place on their word (`spaces set`).
- **Concepts about a mapping with no property marked.** A phenomenon has one (`spaces role <concept> <property>`). A theory, a model or a method of the mapping as a whole owes none: say so, on the user's word, with `python3 tools/mesh.py spaces role <concept> whole "a theory of the mapping"`, and the queue stops asking (1.49.2); a queue nobody can empty stops being read. The queue also lists a concept that takes its place from one whose property does not reach it (a property passes down a kind-of link, not a part-of one).
- **Pairs of concepts judged unrelated that new cards now name together (1.50.0).** A reading recorded with `spaces relations judge` holds for the cards there were. Read the pair's cards again (`spaces relations judged` lists them), then write the relation or judge it again.
- **Placements the cards do not bear out (1.49.0).** A space line can be well formed and wrong: a concept typed as about the mapping to one space whose cards, with those of the concepts under it, mostly name concepts of a different later space. `python3 tools/mesh.py spaces doubts` lists each with the counts. The check cannot say which is right. Read a few of the cards, then show the user: move it, set it `<from> to any` where the phenomenon is measured at several stages, or leave it. Where they leave it, record the answer with `python3 tools/mesh.py spaces doubts keep <concept> "<why>"` (1.49.2) so that it is not asked again; placing the concept anew takes the answer off. A card says its stage by naming a concept of a later space or a concept about a mapping into it.
- **Variables in no space at normal priority.** A measured quantity that took "none" from a method or a condition above it in the hierarchy. It belongs in a space; a statistic that truly belongs in none is set to low priority, and is then left out of `parallels`.
- **A concept that changed place without anyone placing it.** `build` says so once, when a parent link changed, or a concept above it was merged or retired. Tell the user; do not put it back yourself.

**The stop (1.49.0).** A reminder does not force anything. Over the ceiling of concepts in no space (10; `space_ceiling` in `MESH.json`, which only the user changes; 0 switches it off) no new paper can be started: `id P`, `anchor` of a new source, the first `split` and `progress` on a paper with no cards all stop and name the concepts. Placing them on the user's word lifts it.

Retiring a concept that carries a space line leaves everything under it in no space: move the line to its replacement first, on the user's word. A space or a level is not renamed: name the new one, re-set the concepts that carried the old, then take the old from `MESH.json` on the user's word; `check` warns of any line still naming it. After naming a space, `python3 tools/mesh.py spaces colours` gives it a colour in Obsidian's graph on that machine.

## Completeness owed: equations, symbols and figures (2.3.15)

A source finished before the pipeline had its step **complete** is not reopened. What such sources owe is a debt: `health` and `sync` say it in one line while anything is owed (`Completeness owed: <n> equations, <n> symbols, <n> figures, <n> off a figure not shown, <n> off a table not shown, <n> models with no test_kind line, in <n> sources (mesh.py owed)`: the last three count the results read off a figure that show no crop of it, those read off a table that show neither the table's transcription nor a crop, and the model cards that do not say how the model was tested), and `"completeness_ceiling"` in `MESH.json`, which only the user sets and which is unset by default, stops new papers while the total is over it. The debt is worked as stage 14 of the calibration run, **Completeness owed**, which `calibrate run` prints with the same counts:

1. `python3 tools/mesh.py owed --run [--budget <tokens>]` gives the order: first the sources a theory or a hypothesis card links, then those with model cards, then the rest by how much they owe; with a budget it stops where the worklists reach it and says how many sources are left for the next run.
2. One agent a source, with this brief: "Work `python3 tools/mesh.py owed P012` from top to bottom in the source's folder. Transcribe each equation from its crop, never from the text layer or from memory; choose each symbol's concept from the candidates, or say none and why; crop each figure; write nothing outside the folder; finish by saying what you could not do and why." The session then builds, runs `owed P012` again and writes on the source card what the agent found needs no card (`equations_not_needed::`, `figures_not_needed::`). A candidate of the list of displayed equations that is no equation is recorded by the agent itself, with a word of why (`python3 tools/mesh.py equations P012 --not <its number> "<why>"`, which writes a `not_equation::` line on the source card): it is never owed again, and the last line of `owed` counts those recorded. A result read off a table is settled by the table's transcription (`P012-T2.csv`, exactly as printed, with the card anchored to `T2` or linking the file), not by a crop alone.
3. A second agent repeats a sample of the sources blind, from the state before the first agent's work, so that the agreement between the two can be stated: the share of symbols given the same concept, and of equations transcribed alike.

**Conditions the owner requires.** Where the owner has stated in `MESH.json` that the cards naming certain concepts must give a condition (`"requires": [{"condition": "solvent", "with": ["swelling", "batch-rebinding-assay"]}]`: a result on swelling cannot be set against a theory without its solvent), the cards that lack it are a further kind of what a source owes, counted in the same line and under the same ceiling. `python3 tools/mesh.py owed --run --kind conditions` gives the sources, and `owed P012 --kind conditions` each card with its file and the passage to read; the agent writes `- when:: [[solvent]] = …` from the passage, or `- not_applicable:: [[solvent]] — <why>` where the condition does not apply, and never a value the passage does not give. An entry of `requires` is the owner's statement: propose one with the count of cards it would ask, and write it only on the owner's word.

The concept cards need nothing from this stage but the build: each shows the equations and figures of the cards that name it. `python3 tools/mesh.py figures --coverage` gives, source by source, the captioned figures against the crops and the displayed equations against those carded.

## Characters the text layer lost (2.3.16)

`check` warns once of each source whose anchored text holds characters that are not what the page prints, and of each card
that took over a unit or a number from one. A µ that came out as m is an error of a factor of a thousand which no other
check can see, because the card and the anchored text agree, so work the card warnings first. For each source run
`python3 tools/mesh.py anchor P012 --glyphs`: it lists the kinds, then every place where a number hangs on one, with the
cards anchored there. No card is named where the source prints the number both ways, 300 mM and 300 µM; the list says so,
and the page tells which one the card means. Look at those on the page image and correct the cards (`- corrected:: …`); the anchored text is
ground truth and stays as it is. Then record the look with `--read "<what was looked at and corrected>" --by "<who>"`,
naming a card that stands as it is. A page set in a font no extractor can read shows as thousands of `?`: read that
source from its page images only.

## Moving a vault to format 2 (2.0.0)

Format 2 adds the card lines that theories need: the data a model or result was fitted and tested on (`fitted_on::`, `tested_on::`), an assumption's kind and standing (`assumption::`), and the bound of a null result (how a model's parameters were set, `parameter::`, is asked for of a new paper and counted by `health`, not owed by `migrate`). A vault built at format 1 is brought up to them with `python3 tools/mesh.py migrate`, source by source, in three levels:

- **Level 0, mechanical.** `migrate start` declares format 2 for the whole vault (`"schema": 2` in `MESH.json`) and starts `ledger/migration.md` with every source that holds evidence cards at level 0. It is the owner's decision: it refuses until the vault's git repository has the tag `format-1-final` (the restore point: `git tag format-1-final` on the last format-1 commit, pushed with `git push origin format-1-final`) and while the working tree has uncommitted changes. It also checks the cards first (2.0.2): format 2 gives nine line names a fixed meaning, and a card that already uses one of them otherwise (a free-text `assumption::` on a method card, say) would be an error the moment the format is declared, so `migrate start` lists such lines and changes nothing until each is moved into the card's prose or onto a card of the right type.
- **Level 1, proposed from the cards.** `migrate propose P012` writes `P012_migration.md` in the source's folder: a numbered list of candidate lines drafted by fixed rules from what the cards already say (no model is asked), each with its card and the words it rests on, and the source's speculative claims listed as possible predictions. A reader completes each candidate in the file, replacing every question in angle brackets, then `migrate accept P012 all` (with `--except <numbers>` for the candidates the paper does not bear out) writes them onto the cards and records level 1. Accepting some numbers only (`migrate accept P012 1-4`) writes those lines and leaves the source at its level: it reaches level 1 when every candidate is decided, accepted or left out by name (2.0.2). The drafts ask nothing of a model's variables (2.3.0); a `fitted_on::` line is offered for a model and for a result that reports how a model of the source did, not for a plain measurement that uses a data set (2.0.2).
- **Level 2, re-read.** A lens pass over the source (`brain-mesh-add-paper`, **Lens pass**) finds what the cards could not give, its cards carrying `- lens:: L007`; `migrate done P012 2 --lens L007` records it.

`migrate status` shows where every source stands. The safeguards:

- **Additive only.** Migration adds lines; it never touches a card's prose, anchor, location or any other line. The one line it replaces is a null result's `null::` line, by the bound the reader completes; the review file shows the old line.
- **One commit per source per level,** named for both: `python3 tools/mesh.py sync "migrate P012 level 1"`. A batch that fails its audit is then one `git revert`.
- **Idempotent.** `start`, `accept` and `done` run twice change nothing the second time.
- **No line the paper does not state.** A candidate the source does not bear out is left out (`--except`). A reader's own inference carries `origin:: claude`; what the paper lacks goes on the card as `missing::`. No evidence status is changed.
- **Agents write only inside their own source folder.** In a migration batch (`brain-mesh-batch`) each agent completes its source's review file; the launching session runs `accept` and `done` and commits, one source at a time, since the ledger is shared.

After every batch:

1. `python3 tools/mesh.py build`, and `check` at 0 errors.
2. **The sample audit.** `migrate audit --sample` (at least 20 lines, or a tenth of those added, whichever is more; the same draw all day) prints lines the batches added, each with its card and `loc::`. A reader who did not write them checks each against the source, then `migrate audit record --checked <n> --correct <k>`. Below the mark (0.95, or the one sealed in `ledger/pilots.md` as `migration-audit`) the batch is reverted, the guidance that led to the errors corrected and the batch redone.
3. **The regrade list.** `health` then shows which findings no longer match their evidence once the new lines are read: work that queue.

`sync` says how many sources are at each level while any is below level 2 or a batch awaits audit, and `health` lists them; a format-1 vault hears nothing of it. Upgrading the tooling never moves a vault to format 2.

## The register of structures (1.48.0)

`python3 tools/mesh.py structures` is the list to audit against: every structure the tooling keeps and how each is kept up. In a housekeeping session, for each entry whose reminder is a `health` queue, work the queue or say why it stands. An entry that says "none needed" has said why; if that reason no longer holds in this vault, open an issue. Each entry also says what the weekly scheduled run reports about it (`structures --weekly`, above); since 1.49.0 the register covers everything the tooling keeps, the older structures included.

**When the tooling is behind (1.49.0).** `sync` ends with a **Tooling** line when the vault's copy of `mesh.py` is older than the repository's, and `python3 tools/mesh.py version --latest` asks on demand. Upgrade before other work: what a newer release checks and reminds of is not being done until then. The check asks GitHub for one small file and is silent offline; `BRAIN_MESH_NO_VERSION_CHECK=1` switches it off.
