# Brain mesh: card formats

Read this before writing or changing any card. The map, `SKILL.md` beside this file, says what each card family is for and how to work in a vault; this says what goes on each card: its parts, sections and Codes, the evidence types and statuses, the link keys, citations, priority and the PDF rules. `python3 tools/mesh.py schema` prints the keys and statuses the tooling enforces.

**Which lines exist.** `python3 tools/mesh.py schema --markers` is the authority on what card lines exist (1.51.0): one entry per `key::` line, with the kinds of card it sits on, the form of its value, what it records, its allowed values and what reads and writes it; `--usage`, run in a vault, adds how many cards carry each line and how many could. This document explains the lines; the registry lists them all. A line shown here as a code span beginning `key::` or `- key::`, or as a `- key::` line in a code block, must have an entry there (or be named as not a card line), and `structures --verify` refuses one that has none.

## Card anatomy

Every card has the same four parts in the same order.

```markdown
---
type: observation
status: measured
updated: 2026-11-20
---
# Binding capacity for analyte X falls to 1.3 at 45 °C in water

At 45 °C in [[water]], the [[binding-capacity|binding capacity]] of the
[[imprinted-polymer-film|imprinted polymer film]] for [[analyte-x|analyte X]]
was 1.3 ± 0.2 across three replicate films, about a third of its value at 25 °C.

**Basis:** [[P001-002|batch rebinding with UV detection]].
**Source:** Smith & Jones 2021, Results, p. 1 · [[P001.pdf#page=1|open page]]

## Codes
- id:: P001-004
- value:: [[binding-capacity]] = 1.3 ± 0.2 (± unspecified, n = 3)
- when:: [[temperature]] = 45 degC
- when:: [[solvent]] = [[water]]
- concepts:: [[imprinted-polymer-film]], [[analyte-x]]
- obtained_by:: [[P001-002]]
- anchor:: [[P001_text#^b0004]]
- loc:: "At 45 °C it decreased to 1.3"
```

1. **Properties.** Exactly `type`, `status` and `updated`, one per line. Concept cards add `aliases` and have no `status`. Put quotes round any value that contains a colon.
2. **Title.** A `#` heading that states the card's point as a full sentence.
3. **Human part.** The science in plain prose, complete enough to understand with no other card open: name the system, the conditions, the numbers with units and uncertainty, and the direction of any effect. Link concepts and other cards by readable name. Use the labelled lines and sections given for the card type below.
4. **Codes.** A list of `- key:: value` lines. Everything a query might need is here even when the prose already says it: the id, every concept, every typed link, values and conditions in fixed form, and provenance. A generated `## Linked from` section may follow it; never edit that section.

Why both halves: prose alone cannot be traversed reliably, and codes alone cannot be read. They are kept in step by hand. If the user has edited the prose in Obsidian, bring the Codes into line, and the reverse. `build` flags a value or a concept that appears in one half and not the other.

## Card types

### Concept cards: the hubs

A concept is anything the brain needs a shared word for: an `entity` (material, analyte, organism, device), a `variable` (anything measured or set), a `technique`, or a `concept` (mechanism, phenomenon, model). Concept cards are what the user navigates by. Write them as short living articles and extend them every time a source touches them.

```markdown
---
type: concept
aliases: ["Binding capacity", "rebinding capacity"]
updated: 2026-11-20
---
# Binding capacity

**Definition.** One to three sentences.

**How it is measured.** For variables and techniques: the methods the sources use and how they differ, citing method cards.

## What is known
- One line per established point, each citing a finding or evidence card.

## Relationships
- **[[temperature]]** lowers it in water but not in acetonitrile ([[X001|tension X001]]).

## Open questions
- One line each, citing a gap card where one exists.

## Key equations and figures
- **Langmuir isotherm**, how capacity saturates with analyte concentration ([[P001-009|Smith & Jones 2021, eq. 2]], after [[R0007|Langmuir 1918]]):
  $$q = \frac{q_{max} K c}{1 + K c}$$
  ![[P001-eq2.webp]]

## Where it appears
<!--AUTO:START-->
<!--AUTO:END-->

## Codes
- id:: binding-capacity
- kind:: variable
- unit:: 1
- measured_by:: [[batch-rebinding-assay]], [[quartz-crystal-microbalance]]
```

- `kind` is `entity`, `variable`, `count`, `technique` or `concept`. A `count` is a variable that only says how many items a result rests on (`sample-size`). A variable needs `unit`: a unit, `1` for dimensionless, or `categorical` when its values are themselves concept cards (solvent = water).
- Concept-to-concept relations in Codes: `broader` (is a kind of), `part_of`, `measured_by`, `affects`, `related`. Write the relation on the card of the concept that does the affecting or belonging, for example on the temperature card: `- affects:: [[binding-capacity]] — tested: in water only, [[K001]]`. An `affects` line must cite the finding or evidence card it rests on, because it is a scientific claim and not vocabulary.
- **Every `affects` line states its basis,** as the first word of its reason:

  | basis | means |
  |---|---|
  | `tested` | an experiment set the cause and measured the outcome |
  | `correlational` | the two vary together in observational data, a reanalysis or a fitted model; nothing was manipulated |
  | `proposed` | the cited authors say so (theory, mechanism, discussion) without testing it in the cited work |
  | `inferred` | the brain's own inference, from chaining relations or comparing sources |

  `check` warns about a line with no basis, and about `tested` where no cited source is recorded as an experiment. **Causal wording follows the basis:** "causes", "raises", "lowers", "leads to", "drives" only for `tested` relations; "is associated with", "predicts", "is higher where" for `correlational`; "is proposed to" for `proposed`; "the evidence suggests" for `inferred`. This holds in hubs, findings, answers and anything written from the brain.
- **Key equations and figures** (optional) shows the equations and figure panels that define or measure the concept: the LaTeX or the embedded image, a sentence on what it shows, the evidence card it comes from, and the works that card cites, each with a `cites::` line. `scan` lists the candidates (`brain-mesh-concept-scan` step 7).
- The block under **Where it appears** is generated: every finding, tension, gap, hypothesis and experiment that uses the concept, its evidence cards, relations pointing at it from other concepts, and the concepts it most often appears with. Keep the two AUTO marker lines in the card.
- Before proposing a concept run `python3 tools/mesh.py concept "<name>"`. If an existing concept covers it, add the new name to that card's `aliases` instead. If another agent has proposed it, link that name.
- **New concepts are the user's call.** They come into the brain in two ways:
  - **An agent proposes one:** `python3 tools/mesh.py propose <slug> "<one-sentence definition>" --from P012 [--kind variable --unit 1] [--alias "other name"] --broader <concept>` (or `--part-of <concept>`) writes the proposal into the paper's `P012_concepts.md` (or `ledger/concept-proposals.md` without `--from`), with the parent as a `- broader::` or `- part_of::` line in the proposal. The cards link the proposed name meanwhile; `check` warns, it does not refuse. The user settles it in one of four ways: makes it a card under its parent (`adopt <slug> --broader <concept>` or `--part-of <concept>`; `adopt <slug>` alone where the proposal records the parent; `adopt --all` for proposals that have a parent and match nothing), merges it into an existing concept that is the same thing (`adopt <slug> into <concept>`, which rewrites every link and makes the name an alias), files its cards under a parent with no new concept (`under <slug> <concept> ["<why>"]`: every link is pointed at the parent, the prose keeps the word, the name does not become an alias, and it cannot be proposed again), or turns it down (`reject <slug> "<why>"`; links become plain words and the name cannot be proposed again). An agent folds twins itself, and makes a card only on the user's word or where a vault rule tells it to.
  - **Every adoption carries a parent** (1.39.2): the card gets `- broader:: [[parent]]` or `- part_of:: [[parent]]`, and `adopt` refuses without one. A concept the user says has no parent in the brain is adopted with `--top "<why>"`, which the card keeps as `- no_parent:: <date> — <why>`; never write that line by hand. `--low "<why>"` adopts at low priority (`priority: low` and a `- prioritised::` line).
  - **A parent may itself be a proposal** (1.39.3): `propose <slug> … --broader <a name already proposed>` and `staged parent <n> <number or name of another proposal>` record it. `adopt` and `under` refuse a parent that is still a proposal; `staged accept` adopts parents before what goes under them. A proposal that others go under, which the rules would otherwise give no card, is listed under **Your call** with their numbers (1.39.4).
  - **One name, one concept** (1.39.3): `adopt` refuses a proposal whose slug, title or alias is already a name of another concept. Same thing: `adopt <slug> into <concept>`. Different things: `adopt <slug> --broader <concept> --take-name`, which removes that alias from the other concept (its title and slug cannot be taken).
  - **Folds are guarded** (1.39.2): `adopt <slug> into <concept>` is refused when `value::` or `when::` lines use the proposal as their variable and the target is not a variable of the same unit (the numbers would sit on something that is not that quantity), and when the two are different kinds (`--synonym` is the user's word that they are one thing). `under` is refused for a proposal that such lines use: it must stay a variable. For the same reason `adopt` refuses a proposal that such lines use while it is not a variable; `adopt <slug> --kind variable --unit <unit> --broader <concept>` adopts it as one, and the review list shows it under **Your call** until then.
  - **The user makes one by hand:** a note in `concepts/`, named as they like ("Mixture suppression.md"), holding at least a sentence saying what it is. `build` turns it into a card: front matter, the first paragraph as its definition, the generated block, Codes with its id (the name as a slug, `mixture-suppression`), `kind:: concept` unless they gave one, and `origin:: made by the user`. The file is renamed to the slug and every link to the old name is pointed at it. Check its kind; a variable needs a unit.
- **Every concept is looked for in every paper.** `python3 tools/mesh.py scan P012` searches a source's text for every concept in the brain (by name and alias, British or American spelling, plural or singular; word stems too for high-priority concepts and sources) and lists the passages no card of that source covers, with the works the paper cites in each sentence. `check` warns about a source with such passages and no decision. After a new concept, `scan <concept>` finds it across all sources. `brain-mesh-concept-scan` says how to work through the lists.
  - **Narrowing what the scan reads, for a concept whose everyday name is ambiguous** ("the OR family" for the whole gene family, beside a concept for the 40% identity level). A name's bracketed acronym is a second name (`Principal odor map (POM)` matches both); any other bracket is a qualifier (`OR family (40% level)`), and that name is not matched with the bracket dropped. An alias written with a leading `=` (`aliases: ["=OR families"]`) is exact: no plural folding, no British or American variants, no word stems; elsewhere the `=` is not part of the name. `- scan_names:: aliases` in a concept's Codes makes the scan read its aliases only, and `- scan_names:: title, aliases` everything but the slug, for a slug that is an everyday word (ids are never renamed). `propose` writes as aliases only the names given, and the title only where it is not the slug's own words.
  - **When it was adopted** (1.35.0): `- adopted:: <date>`, written by `adopt`, never by hand. `check` and `sync` count the sweep owed for the concept (passages in the sources that name it and no card covers) until every source is meshed for it.
  - **Where an indexed abstract's mention counts** (1.34.0): `- abstract_scan:: title — <why>` counts the concept on an indexed abstract only where the work's title names it, `claims` where the title or a claim line does, `none` nowhere, `all` (the default) anywhere in the abstract. For condition variables and concepts whose names are everyday words. `ledger/concept-coverage.md` lists every concept so set.

### Source cards

One per paper, preprint, thesis, report, dataset or own result. Name it `P012-<first author>-<year>-<two to four title words>` (`P001-lee-2023-principal-odor-map`): `build` names the source's folder after it, so papers can be told apart in Obsidian's file list. Links are unaffected, because Obsidian resolves them by file name.

Human part: `# Authors (year) Title`, then **Citation.** (with links `[[P012.pdf|original PDF]]`, `[[P012_marked.pdf|marked PDF]]` and `[[P012_text|anchored text]]`), **What they did.**, **What they found.**, **Weaknesses.**, **Extraction.** (one sentence on what has and has not been extracted), then a `## Cards from this source` heading followed by the two AUTO marker lines.

Codes: `kind` (paper, preprint, thesis, report, dataset, own-result, other), `authors` (separated by `;`), `year`, `venue`, `doi`, one `coverage:: unit | depth | what it holds` line for every section, table, figure and supplementary item (depth is `full`, `skim`, `none` or `missing`), and one `pass:: date | kind | cards | verification` line per extraction pass. Status is `registered`, `extracted` or `integrated`.

**The study profile.** Four more Codes lines say what kind of study the source is, because that sets what its results can establish:

- `question::` the question the study asks, in one sentence.
- `design::` one line per study in the paper: a design from the list, then ` — ` and what was done. `- design:: experiment — intensity rated by a trained panel at seven concentrations of 62 odorants`.

  | design | what it can establish |
  |---|---|
  | `experiment` | the investigators set the conditions and measured the outcome: that a variable they changed changes the outcome, within the conditions tested |
  | `observational` | measured without intervening: that things vary together, not which causes which |
  | `reanalysis` | a new analysis of data others collected: as strong as those data, and not independent of the work that produced them |
  | `computational-model` | a model fitted or trained on data and tested on data: what predicts the outcome, not what causes it |
  | `simulation` | a model run from stated assumptions: what follows from them |
  | `theory` | argument or derivation with no new data: a proposal |
  | `review` | a summary of others' work: the evidence is in the original studies |
  | `method` | a technique, instrument, data set or software introduced or validated: that it works as characterised |
  | `case` | one or a few cases described: that something can happen |
  | `other` | say what after the dash |

- `sample::` what was studied and how many: molecules, animals, participants, films, data sets.
- `framework::` the theory or model the study works within, or `none stated`.

`check` asks every extracted paper, preprint, thesis, report and own result for all four. They feed the tables (`table`), the independence check, the basis of relations and the writing skill.

The coverage lines are the record of what has not been read closely. They are what stops "not in the brain" being mistaken for "not in the paper".

### Evidence cards

One statement from one source. Human part as in the example above: the statement, an optional **Basis:** line naming the method or evidence in words, a **Source:** line a person can follow (authors, year, section, figure or table, page, link to the PDF page), and an optional **Caveat:** line. In a batch file the **Source:** line may be left out: `split` writes it from the anchors (authors, year, figure or table, page, link).

| type | what the statement must contain | usual status |
|---|---|---|
| `method` | what was done, to what, with which parameters and instruments; enough to repeat or compare | reported |
| `observation` | what was measured, the value with uncertainty and n, the conditions, the comparison | measured, derived |
| `model` | the relation in words and in LaTeX (see Equations below), fitted parameters, range of validity | derived |
| `claim` | what the authors conclude, how strongly they put it, what it rests on | inferred, speculated |
| `assumption` | what is assumed, where it enters, whether anything tests it | asserted |
| `limitation` | what limits the result and which statements it affects | reported |
| `question` | the open question as the authors pose it | reported |
| `definition` | how this source defines or operationalises a term, where that differs from the concept card, or where the brain holds two or more values of the variable and no definition card yet | reported |
| `cited` | a background statement the source takes from other work, with the reference | cited |
| `oddity` | anything unexpected, unexplained or mentioned in passing that fits nowhere else | measured, reported |

Status says what kind of support the statement has in this source: `reported` (a description of what was done or stated), `measured`, `derived` (computed from measurements), `inferred` (the authors' interpretation), `asserted` (stated without evidence here), `speculated`, `cited`.

Codes on evidence cards:

- `value:: [[variable]] = number ± uncertainty unit (kind of uncertainty, n = N)`. One line per quantity: a card still makes one statement, but that statement may involve several numbers (a count and its total, the two arms of one comparison). A non-numeric outcome may follow the `=`. Put the number first and anything else in the note in brackets: `check` reads the first number that stands on its own before the note, so a label or name with digits in it (`pEC50`, `OR1A1`, `GCaMP6f`) is never taken for the value. A value read from a figure carries its reading error and how it was read: `= 0.354 ± 0.002 (Fig. 5C, POM Linear, read from the picture)`.
- **The parts of a value, in a format-2 vault** (1.52.0). A vault is at format 2 where `MESH.json` holds `"schema": 2` or more; `init` still writes 1, and a format-1 vault is unchanged by what follows. The tooling reads a value line in parts and never rewrites it: the **number** (the same one `check` reads), the **unit** (a short token or up to three words directly after the number or its uncertainty, before any bracket: `µM`, `nm`, `mg g-1`, `%` written straight after the number; a longer phrase is left in the note), the **uncertainty** and its **kind** (`±` or `+/-` and a number is an uncertainty, of kind `sd`, `sem` or `ci95` only where the line says SD, s.d. or standard deviation; SEM, s.e.m. or standard error; 95% CI or 95% confidence interval, otherwise `unstated`; `a to b` or `a–b` as the value is a `range`; a 95% interval given by its two ends anywhere in the line is `ci95`), **n** (from `n = k` anywhere in the line, unless two different counts are given) and the **note** (what is left). A piece that cannot be read with confidence is left empty. So write the unit, the uncertainty with its kind, and n: `- value:: [[binding-capacity]] = 3.2 ± 0.4 µmol g-1 (mean ± SD, n = 6)`. Values are then compared only in units that come down to one base: `MESH.json` `"units": {"µM": ["M", 1e-6], "nM": ["M", 1e-9], "%": ["fraction", 0.01]}` declares each convertible unit with its base and the factor (1 µM = 1e-6 M), written by `mesh.py units set <unit> <base> <factor>` on the vault owner's word. A unit not declared is its own base. A value with no unit is compared as before. Two numbers whose units do not come down to one base are neither a disagreement, a parallel result nor a possible contradiction; `parallels`, `contradictions` and the `constraints` miner say how many pairs they left out, and `mesh.py units` (and `health`) list the units not declared that share a variable with another unit. Where both values carry an uncertainty, a difference is weighed against it in the base unit, a 95% interval counting as its half-width over 1.96.
- `stat:: t = 5.4, d.f. = 987, P < 0.0001 (what was compared)` for a test statistic, which is not a quantity of any variable.
- For a count that only says how many items a result rests on (molecules, stimuli, neurons), use the `sample-size` concept, whose Codes say `kind:: count`. Counts of different things are never compared, so the duplicate and parallel-result checks skip them.
- Every number that states a result goes into a `value::` or `stat::` line, so that searches and comparisons can see it. The checker flags an observation whose prose has numbers and whose Codes have neither.
- `when:: [[variable]] = value`, one line per condition, written on every card even when the paper states it once, because cards are read alone. A categorical value is a concept link. A condition on an **entity** concept says which member of that class the card is about (1.39.9): `- when:: [[odorant]] = acetophenone`, `- when:: [[olfactory-receptor]] = OR51E2 (human)`; the name is plain text, read without the note in brackets and whatever its case, and as the concept it is a name of where the brain holds one. Two results whose cards name different members of the same class are not one quantity: they are not parallel results, duplicates or a possible contradiction. A card that names none is told apart from nothing. In a batch file the `- when::` lines above the first card are defaults: a card takes them with `- when:: default`, `split` writes them out on the card, and the card's own line for a variable replaces the default.
- `concepts::` every other concept involved.
- Typed links (next section).
- `anchor::` where it comes from: `[[P012_text#^b0042]]` for a paragraph, or `T2` (table), `F3b` (figure panel), `p7` (page), `eq4`; in the supplementary material `[[P012_SI_text#^s0042]]`, `SI-T2`, `SI-F3`, `SI-p4`, and `SI-<name>` for a supplementary data file. Give several, separated by commas, when the paper states the same thing more than once, and add the page to a table or figure anchor (`T2, p7`). In a batch file a paragraph may be given by its id alone (`b0042`, `s0042`) and `split` writes the link; a card anchored to one paragraph may leave `anchor::` out and `split` finds it from the `loc::` phrase.
- `loc:: "..."` six to twelve consecutive words copied from the anchored paragraph. The tooling uses it to confirm the anchor and to place the card's highlight on the PDF. It is a locator, not an excerpt; keep it short.
- `missing:: <kind> — <what the source does not give>` when the source itself lacks something the card needs. Kinds: `method`, `basis`, `data`, `statistics`, `sample-size`, `definition`. An observation must link the method that produced it (`obtained_by`) and a claim the evidence it rests on (`based_on`), or say with `missing::` that the source gives none. These are genuine holes in the evidence and feed `brain-mesh-gaps`. Look in the supplementary material before recording one; while it is unread, a `missing::` is provisional and the checker says so.
- `equation:: <LaTeX> (eq. 4)` for an equation the source prints or defines in words. The same LaTeX is displayed in the prose as a `$$ ... $$` block, which Obsidian renders, with the symbols explained in words and linked to their concepts; inline symbols use `$x$`. Under a printed equation, embed the cropped image of the original (`![[P012-eq4.webp]]`) so the transcription can be checked at a glance. Anchor it with `eq4, p3` for a printed equation, or with the paragraph that defines it in words (then say so in the prose). `check` warns when the Codes and the displayed equation differ, when braces or `$` signs are unbalanced, and when an equation has no anchor.
- Housekeeping codes: `retracted:: <date and reason>` on a retracted source (or a single retracted card); `retraction_checked:: P012 — <what changed>` on a card reviewed after a retraction it rests on; `corrected:: <date> — <what changed>` on a card fixed after a published correction, together with an anchor into `P012_correction_text`. See `brain-mesh-housekeeping`.
- Optional: `origin:: claude` when the statement is Claude's reading and not the authors' words; `via:: table`, `figure`, `si` or `inferred` when it did not come from the running text (a value read off a plot is `via:: figure`, with its reading error and the panel's data file, as `brain-mesh-add-paper` describes); `null:: true` for a null or negative result, followed by ` — <how sensitive the test was>` (the detection limit or the power) where the source gives it (`routes --readiness` counts those that do); in a format-2 vault the end may read ` — bound <effect size with unit>`, the smallest effect the test could have seen, or ` — no bound given`, which is not counted as stating it (Format 2, below); `flag:: <doubt about the extraction>`; `ref::` on cited cards; `lens:: L003` when added in a lens pass.
- `computed:: <op> of <column> [where <column> = <value>] [in <sheet or file>]` when the value is a summary the authors computed from a data file the card anchors, so that it sits in no cell of it: a mean, a median, a sum, a count, a minimum, a maximum, an `sd` or an `sem`. `check` reads the file (`.csv`, `.tsv`, or a workbook through openpyxl), recomputes the number and compares it with the value, so the paper's own summary is checked against its deposited rows; it names both numbers when they disagree. Columns and sheets are matched ignoring case and punctuation, and anything after ` — ` is a note. A line `check` cannot read leaves the value unchecked and says so, which is still better than a bare "value not found".

### Claims cards: what each paper says it shows

Every paper, preprint, thesis or report has one claims card, `P012-claims.md`, in its folder: the argument of the paper as its authors make it, one **main claim** and at most five **sub-claims** the main claim depends on. It is the quickest way into a paper and the place to judge how far its evidence carries it.

- Human part: `# P012 claims: <the main claim>`, **Main claim.**, **Sub-claims** (a numbered list), **How far the evidence carries it.** (where the evidence is strong, where thin, what the paper does not show), then the AUTO markers, where `build` tabulates each claim's evidence by type and status and the findings it feeds.
- Codes: one `- main_claim:: <the claim as a sentence> — [[P012-031]] states it; rests on [[P012-012]], [[P012-014]]; feeds [[K003]]` line, and up to five `- sub_claim::` lines in the same form. Each line links the paper's own evidence: the claim card that states it (required for the main claim) and the observations or models it rests on. Each also links the findings, tensions, gaps or hypotheses it feeds, or says `no finding yet`. Status `drafted` or `checked`.
- The links are mirrored, so a finding shows `main_claim_of` or `sub_claim_of` each paper whose claims it carries, and so do the evidence cards. `check` enforces one main claim, at most five sub-claims, links only to the paper's own evidence, and that a linked finding actually cites some of the claim's evidence.
- `python3 tools/mesh.py claims P012` lists the paper's claim cards with what they rest on and feed, and writes a skeleton to fill in.

**Claims and findings are different things.** A claim belongs to one paper and is in the authors' voice: what they say they showed, as they framed it, graded by nobody, fixed once written apart from corrections. A finding (`K`) belongs to the brain: one proposition with its scope, built from evidence across every source that bears on it, graded on independence, directness and replication, and re-graded as papers arrive. A claim feeds findings but is never one. Two papers can make the same claim and yield one finding; one paper's claim can be split across several scoped findings, or count against one. Claim *cards* (evidence of type `claim`) are the individual statements; the claims card arranges them into the paper's argument.

### Data-set cards

One per data set any study uses, in `data-sets/`, `D003-<short name>.md`. Find data sets in a paper with `python3 tools/mesh.py mentions P012`, which lists the paragraphs that name data sets and code, the links and accessions in them, cited works that look like databases, and the cards already in the brain that match.

- Human part: `# <what the data set is, in a sentence>`, **What it is.**, **What it contains.** (samples, variables, size, how collected), **Access.**, **How the brain's studies use it.**
- Codes: `name`, `version`, `creators`, `year`, `url`, `doi`, `accession`, `licence`, `size`, `samples`, `variables`, `modality`, `format`, `collection`, `concepts::`, `derived_from:: [[D001]] — how` for a data set built from others, `see_also::` for any other relevant card, and one `- used_by:: [[P012]] — how the study uses it (training set, re-analysis, validation)` per study. A resource the studies only look things up in (a chemical database, a supplier's catalogue, a compendium of thresholds) also carries `- role:: lookup`: it is carded and linked like any data set, but sharing it does not make two studies dependent (`independence` names it as not counted). Status is its availability: `open`, `on-request`, `restricted`, `unavailable`, `unknown`.
- Cards that rest on a data set link it with `uses_data:: [[D003]] — what for` (evidence cards, code cards). Both directions show: the study's source card lists its data sets, and the data-set card's `## Linked from` lists every card that uses it.

### Code cards

One per code repository or software package any study uses, in `code/`, `C002-<short name>.md`. A vault's rules may pool an instrument's acquisition and control software on one card, with a line per package saying how each study used it; follow the vault's rule where it has one. The card summarises the code the way a good README would, so a reader knows what it does without opening it.

- Human part: `# <name> <does what, in a sentence>`, **What it does.**, **Inputs and outputs.**, **How it works** (method, language, main dependencies), **How the brain's studies use it.**, **Getting it.** (install or access, licence, maintained or not).
- Codes: `name`, `repo` (its URL), `url`, `doi` (a Zenodo or software DOI), `language`, `licence`, `version` or `commit` used, `last_push`, `concepts::` (the methods it implements), `uses_data:: [[D003]] — what for`, `depends_on:: [[C001]] — what for`, `see_also::`, and one `- used_by:: [[P012]] — how the study uses it` per study. Status as for data sets; commercial software that cannot be inspected is `restricted` or `unavailable`.
- `python3 tools/mesh.py repoinfo <github URL>` prints a repository's description, language, licence, activity and the start of its README. Read the README, not just the description, and summarise from it; never describe a repository you have not read. If GitHub cannot be reached, open the repository page with whatever tool can.

### Citations in cards

Any card may cite works: a link in the prose to a reference card (`[[R0042-keller-2017-predicting-human-olfactory|Keller et al. 2017]]`) or to a source in the brain (`[[P001-lee-2023-principal-odor-map|Lee et al. 2023]]`), with the same work in Codes as `- cites:: [[R0042]] — what it supports here`. `check` warns about a reference cited in the prose and missing from Codes.

**Facts carry the citations the paper gives for them.** An evidence card whose statement the paper backs with a citation lists each such work: `- cites:: [[R0042]] — what it supports`. The source's own measured or derived results need none. Where the paragraph's citations support a different sentence, write `- cites:: none — <why>`. Where the passage cites no work, write no `cites::` line. `check` warns about a card that is not `measured` or `derived` whose anchored paragraph cites works and that has neither; `scan` names the works cited in the card's own sentence (numbered and author-year styles). On a concept hub, a line stating a fact from such a card cites the work too, `[[R0042-…|Keller et al. 2017]]`, with its `cites::` line, and `check` flags the lines that do not. The hub's generated evidence list shows the works each card cites.

Concept hubs should cite the closely relevant works in their text: `build` lists, under **Key references** in each concept's generated block, the works cited in the very paragraphs where that concept's evidence cards are anchored, strongest first, and marks those the card already cites. Each reference card lists the cards that cite it.

### Synthesis cards

Written by Claude across sources. One proposition, disagreement or unknown per card. Each cites evidence cards and lists its concepts in `concepts::`.

- **Finding `K`.** `# <the proposition, with its scope>`, **In brief.**, `## Evidence` (for and against, in words, with links), `## Where it holds and where it breaks`, `## What would change this`. Codes: `support::`, `against::`, and the scope as `when::` lines like those on evidence cards (`- when:: [[solvent]] = [[water]]`, `- when:: [[temperature]] = 25 to 45 degC`; several lines for one variable allow several values). The scope in Codes must match the scope in the title. Status: `single-source`, `tentative`, `probable`, `established`, `contested`. Grade on independent sources, directness and replication, not on how confident the authors sound.
  - **Independent means independent.** Sources that share a data-set card (other than a lookup resource, `- role:: lookup`), or two or more authors, or an author who is first or last on both, count once. `python3 tools/mesh.py independence K001` shows the groups behind a finding. `check` warns when a `probable` or `established` finding rests on one group, and questions a `replicates::` link between sources that use the same data. When two grouped sources are independent for this finding (different data, different laboratories' work), say so on the finding: `- independent:: [[P001]], [[P003]] — <why>`.
- **Tension `X`.** **The disagreement.**, `## Sides`, `## Possible explanations` (differing conditions, methods or definitions first), `## What would settle it`. Codes: `sides::`, and once it changes status `explained_by::` (the hypothesis or evidence that accounts for both sides, or a hypothesis that `explains::` it) or `resolved_by::` (the evidence that settled it). Status: `open`, `explained`, `resolved`.
- **Gap `G`.** See `brain-mesh-gaps`.
- **Contradiction `V`: the contradictions register.** Two or more cards that cannot both hold as stated: values of one quantity that disagree beyond error under the same conditions, opposite directions of one effect, a null result against an effect, evidence against a finding, a concept fact the evidence denies, or statements that exclude each other in words. One clash per card, light to write: `# <the clash in one sentence>`, **The clash.**, **Sides.**, **Why both cannot hold.**, **Ways out.** (different conditions, methods or definitions; an error on one side; a moderator: each a candidate hypothesis or experiment). Codes: one `sides::` line per side (evidence, findings or concepts), `concepts::`, `kind::` (`values`, `direction`, `null`, `against`, `link`, `mechanism`, `definition`, `scope`, `attribution` (a source credits another work with something that work does not show), `other`), `logged_by::` (the import of P012, a concept scan, a discovery miner, the user), and a `graded::` history. Status: `open`, `explained` (`explained_by::` a hypothesis, theory or evidence that makes both sides true), `resolved` (`resolved_by::` evidence showing one side wrong), `dissolved` (`dissolved:: <why it was not a contradiction after all>`, with the cards fixed). A tension (`X`) is a disagreement worked up into a question; several contradictions can feed one (`tension::`).
  - **Logging.** `python3 tools/mesh.py contradictions` lists the logged ones and the possible contradictions the tooling sees in the Codes and that are not yet logged (`contradicts::` links, value clashes, opposite directions, null results against effects, evidence against findings). `contradictions add <key>` logs one (or `contradictions add <card> <card> "<the clash>" --by "<who found it>"` for one seen by reading); `contradictions dismiss <key> "<why>"` records that a candidate is not one. `check` warns about candidates neither logged nor dismissed. Dismissing `values:<card>~<card>` also settles `check`'s warning that the two are unlinked parallel results, and works for any two results with the same variable and conditions in different sources, whether or not their values clash: use it when the two are not one quantity (different scales, different targets), where a link between them would say something untrue. The paper import, the concept scan and the discovery miners all log what they find.
  - **The register,** `ledger/contradictions.md`, is rebuilt by `build`: open contradictions with what works on them (theories, hypotheses, seeds, experiments linking them), the explained, resolved and dissolved ones, tensions, candidates not yet logged, and the dismissed. An open contradiction nothing works on is marked: contradictions are a first source of theories, hypotheses and experiments.
  - **Contradictions free a constraint.** Every proposal from discovery must agree with the evidence and the concept facts; it may go against a card only where that card is a side of an open or explained contradiction (`brain-mesh-discover`). After a paper is integrated, each open contradiction it bears on gets a decision, like gaps and tensions.
- **Review after each paper.** Once a paper is integrated, every open gap, tension and hypothesis it bears on carries a decision for it: a status change with a `graded::` line naming the paper, or `- reviewed:: <date> P012 — untouched: <why>`. `check` lists those still undecided (add-paper step 8).
- **Checked against the literature.** `- literature_checked:: <date> — <n> indexed works read; agree [[R0730]]; disagree [[R0222]] (queued); answer none` on a finding, tension, gap, contradiction or hypothesis, once the indexed works that bear on it have been judged (`mesh.py literature --against K014`; `brain-mesh-citation-index`, section 7). It names only the works that agree, disagree or answer, and changes nothing else: an abstract is never evidence, so a work that disagrees goes on the reading queue, and the card changes only once that work is read. `literature` counts the cards never checked and those with works indexed after the date.
- **Grading history.** Findings, tensions, gaps and hypotheses keep one `- graded:: <date> <status> — <why>` line per change of status, oldest first, so each carries its own reasoning trail (`- graded:: 2026-11-21 probable — P003 replicates P001 in the same conditions`). `build` starts the history of a card that has none; `check` warns when the status differs from the last `graded::` line.

### Workbench cards

Hypothesis `H` and experiment `E`: see `brain-mesh-experiment`.

### Discovery cards

Theory `T` (a rival account, judged against every finding with `explains::` and `conflicts_with::`), analogy `A` (a mapping between two systems, `maps:: [[base]] = [[target]] — role`) and seed `S` (an idea the user judged worth a card, not yet a hypothesis or gap). Claude proposes them from the miners and reading passes, and writes only what the user accepts. A card that came from a miner carries a `- mined::` stamp, so `discover --recheck` can tell, after new sources, whether its signal stands, grew, weakened or dissolved. See `brain-mesh-discover`.

### Reference cards: what the sources cite

Every work cited by a source in the brain has one reference card in `references/`, `R0042-keller-2017-predicting-human-olfactory.md`, shared by every source that cites it. It is bibliographic, not evidence: it says what the work is, who cites it and where, and gives its BibTeX. The tooling makes and maintains them (`refs` and `cite` in `brain-mesh-add-paper`); edit only their Codes and the `## Notes` section.

- Front matter `type: reference`; status `not-held` (cited, not in the brain), `suggested` (a skill put it on the reading queue; the user has not decided), `queued` (the user is fetching it), `held` (now a source in the brain), `skip` (decided against).
- Codes: `id`, `authors` (`Surname, I.; Surname, I.`, ending `; others` for et al.), `year`, `title`, `journal` or `booktitle` and `publisher`, `volume`, `pages`, `doi`, `pmid`, `arxiv`, `url`, `kind` (article, incollection, book, misc), one `cited_by:: [[P012]] ref 7 — b0031, b0040` per citing source (its number in that list and the paragraphs that cite it), and `held:: [[P015]]` once the work is a source in the brain. Optional: `foundational:: <why>` for an old work the field still rests on, and `cited_count:: <n> (<source>, <date>)` for an external citation count copied from a record (OpenAlex, Crossref, Google Scholar); both keep an old work at full weight in the reading queue. `build` marks a work held by itself when a source card with the same DOI, the same first author, year, volume and page, or the same first author and year and nearly the same title words appears (a title with its journal or authors run into it still matches).
- The reading queue (1.32.0): `- suggested_by:: <date> [high] <who> — <what it would fill>`, one line per suggestion, written by `mesh.py queue add <doi | R id | "author year title"> --why "..." --from <skill or card id> [--high]`, the one route onto the queue for every skill. Suggestions accumulate, and their number and `high` raise the work on the queue. `queue add` finds the card by id, DOI, or first author, year and title, or makes one (from OpenAlex or Crossref when online, else from what it is given); a card made that way has no `cited_by::` until a source cites it. The user's decision: `mesh.py queue mark <ref> queued|skip`, which writes `- queued:: <date>` or `- skipped:: <date> — <why>`.
- The generated block shows the citation with DOI, PubMed and arXiv links, each citing passage with the evidence cards anchored there ("where P001-039 says this"), and the BibTeX.
- **The citation index.** A reference card may be indexed from its abstract before the work is read in full, so the brain can cross-reference the literature it cites and see where it is thin. An indexed card carries:
  - `## Abstract` — the abstract verbatim, or one line saying why there is none;
  - `## What it claims` — two to eight lines, each one statement the abstract makes, each naming the concepts it bears on as links, for example `- Odour pleasantness is the first principal component of perceptual space ([[hedonic]], [[perceptual-space-dimensionality]])`;
  - Codes `- concepts:: [[a]], [[b]]` (what the work is about: this is what puts it on those hubs) and `- indexed:: <date> — <where the abstract came from>`.
- **An indexed claim is not evidence.** It comes from an abstract, not from text the brain has read and anchored. No card may cite it as evidence, no finding may rest on it, and it never goes on a `support::` or `against::` line. It is there for cross-reference, to show what the surrounding literature says, and to decide what to read next. When the work becomes a source its own evidence cards supersede the index, and the card is marked `held`.
- **A work the vault has no concept for is still indexed**, for the record: `- concepts:: none — <why it bears on none>`. A generic method, a tool, a work from another field. It reaches no hub, and `check` leaves it alone. Without the reason the line is sent back: 'none' must be a judgement, not an omission.
- **Priority on a cited work is the indexer's to set**, unlike a concept's, which is the user's. When indexing a work, set `priority: high` with `mesh.py priority R#### high "<why>" --indexer`, which writes a `- prioritised:: <date> high (indexer) — <why>` line, if it is significant in its field, central to what the vault is about, **or** would fill a hole the brain plainly has; set `low` for a work the brain cites only for a method or a passing fact. `mesh.py literature` lists the high ones first, so they become the reading list.
- **The abstracts feed concept discovery.** Once a work is indexed, `mesh.py beyond` (the `cited_terms` miner) reads its abstract and claims as well as its title, and raises phrases that three or more cited works use and the brain has no concept for. A term a field takes for granted shows up in abstracts long before the brain reads the work, so this is the main way a missing concept is found.
- **A concept the cited literature covers and the brain has not read is a gap candidate**, which `mesh.py literature --gaps` names: those with no gap card of their own. It is a gap only where the brain cannot state something it needs; where the field has already answered it, it is a reading list. The `brain-mesh-citation-index` skill, section 5a, says how to judge and where the candidate goes.
- Each concept hub lists the indexed works about it, and `mesh.py literature` ranks concepts by how many cited works bear on them against how many sources the brain has read, which is where reading pays most.
- **The index read as a whole** (the synthesis pass, `brain-mesh-citation-index` section 7): `mesh.py literature --against` sets every finding, tension, gap, contradiction and hypothesis against the indexed works that bear on it, and `mesh.py literature --pairs` lists pairs of concepts that several abstracts claim together and no evidence card names together, each a relation the literature draws that the brain holds no evidence on: an open question for both hubs, never a statement.
- A source card lists its references by number; `P012_refs.bib` and `references/library.bib` are rebuilt on every `build`.
- A number `S1`, `S2` … is an entry of the supplement's own reference list, whose numbering its paragraphs cite: the card carries `- cited_by:: [[P012]] ref S1`, and a card of the source may cite it as `- cites:: ref S1` before the reference cards exist. Fold an entry that repeats a main-text work into that entry instead (issue #28).
- `ledger/concept-coverage.md` is written by every `build` (1.34.0): the record of which concepts have been looked for across which sources and indexed abstracts. For each concept still to mesh it names the sources whose passages naming it no card covers and no `decided::` line settles, and the indexed abstracts that name it without linking it or a `- concept_decided:: [[concept]] — <why the work is not about it>` line on the reference card; then the concepts meshed everywhere. The last line of `sync` counts what is left.
- `ledger/reading-queue.md` is generated in full by every `build` (1.32.0); never edit it. It opens with one line on how current it is (the same line `health` prints and `sync` ends with), then three parts:
  - **Suggested by the skills**: the works put on it with `queue add`, and those the user queued, each with every reason and who gave it; queued first, then by how often and how urgently each was suggested.
  - **Forward**: recent works citing the brain's sources, from `mesh.py forward [P### …] [--since YEAR] [--max N] [--all]`, which asks OpenAlex (only DOIs and OpenAlex ids leave the machine; `OPENALEX_API_KEY`, the user's own free key, lifts the small daily allowance it gives without one) and keeps what it finds in `ledger/forward.json` with the date of each source's search. `mesh.py forward abstracts [--max N] [--again]` (1.40.0) fetches their abstracts by DOI, from Crossref, then Europe PMC, then OpenAlex where the key is set, into `ledger/forward-abstracts.json` (`{W id: {text, from, date}}`, one work a line), notes on each work the services already asked (`abstract_tried`), and records as `about` the concepts its title and abstract name. An abstract is the authors' summary of a work the brain has not read: it is never evidence. `mesh.py forward about <concept> ... [--since YEAR]` lists the works that name every concept given. They are ranked by the sources they cite (weighted by priority), the concepts their titles and abstracts name and their recency; works the brain holds or has decided on are left out. By default it looks back `forward_years` (5) years, never before the source's own year; `forward_queue_cap` (40) rows are shown.
  - **Backward**: what the sources cite: works cited where research gaps rest (★, read first), works cited where open gaps and tensions rest, works cited near cards that share concepts with a gap or tension, works cited by more than one source, and the classics. Within each list recent work comes first: a work's score halves with every 8 years of age (`queue_half_life` in `MESH.json`), unless it is foundational, in which case it keeps full weight and, once older than the half-life, is marked ⌛. A work is foundational when two or more sources in the brain cite it, when one source cites it in two or more paragraphs where its methods, models or results rest, when the user marks it high, or when its card carries `foundational::` or a `cited_count::` of at least 500 (`queue_foundational_citations`). One foundational only by those counts (the first two) keeps at most half its score once older than two half-lives, and goes to a short list of its own, **Classics the brain cites but has not read**, so the classics stop crowding the rest.
  - A vault from before 1.32.0 had a hand-written table at the top of the file. `build` turns each row it can read into a suggestion on a reference card (`suggested_by:: <date> hand-written table — …`), drops a row naming a source already in the brain, and keeps any row it cannot read at the top until it is dealt with; `check` names them.
- **Sealed pilots** (2.0.0): `ledger/pilots.md`, written only by `mesh.py pilot seal` and `mesh.py pilot score` under a header that explains the rule, never edited by hand. Sealing writes `- <date> | <name> | sealed | <measure> <op> <value>; ... | sample <file> sha256:<first 16 hex of the file's checksum> (<n> items) | <note>`, op one of `>=`, `<=`, `>`, `<`; the sample file is a file in the vault, one item a line (blank lines and lines beginning with `#` are not items). Scoring appends `- <date> | <name> | scored | <measure> = <value> (mark <op> <value>: met|missed); ... | passed|failed`, from a results file of `<measure> = <number>` lines. One sealed line and at most one scored line a name.
- **The weekly record of counts** (2.0.0): `ledger/weekly.md`, written only by `mesh.py weekly --write`, one line a weekly run and one a date, never edited: `- date=<date>; version=<tool>; sources=<n>; sources_read_in_full=<n>; sources_extracted=<n>; sources_with_material_not_held=<n>; evidence_cards=<n>; concepts=<n>; concepts_in_no_space=<n|->; check_errors=<n|->; check_warnings=<n|->; open_contradictions=<n>; contradictions_not_logged=<n>; parallels_not_judged=<n>; proposals_waiting=<n>; after_paper_undecided=<n>; reading_queue=<n>; format=<1|2>`, and in a format-2 vault with `ledger/migration.md` one `migration_<level>=<n>` a level. `-` is a count that could not be taken (no `index/check.txt`; no spaces named). A source is read in full when it has evidence cards and coverage lines and none of them says `skim` or a part: a unit the paper does not have (`none`) and a file the vault was never given (`missing`) are not unread text, and the second is counted in `sources_with_material_not_held` (2.0.2; before, both were taken for unread).
- **Pairs of concepts judged unrelated** (1.50.0): `ledger/relations-judged.md`, one line a judgement, `- <date> | <concept> | <concept> | <observation cards then> | <sources then> | <why>`, written by `mesh.py spaces relations judge`; the newest line for a pair stands. Not edited by hand.
- **A doubted placement that stands** (1.49.2): `- space_kept:: <date> — <why>` on the concept, written by `mesh.py spaces doubts keep` on the user's word.
- **A concept about a mapping as a whole** (1.49.2): `- space_role:: whole — <a theory | a model | a method of it>` on a concept whose space line names a mapping; it owes no one property and stays under "the mapping itself" in the grid. **A card's stage**: where a concept maps `to any` later space, a card says which by naming a concept of that space or a concept about a mapping into it.
- **Spaces** (1.41.0): `MESH.json` `"spaces": {"<name>": "<what it holds>", ...}` names the field's representation spaces in the order its sequence runs, written by `mesh.py spaces define` on the user's word. On a concept card, in Codes: `- space:: <name>` (in that space), `- space:: <from> -> <to>` (about the mapping between two), or `- space:: none — <why>` (in no space); every concept under it by `broader::` or `part_of::` that has no line of its own takes the nearest one above, and a concept whose nearest parents disagree needs its own. `- space_role:: items | axis | distance | nominal-dimension | effective-dimension [— <of what>]` marks the part a concept plays in its space and is not inherited (1.41.1 split the one `dimensionality` mark of 1.41.0 in two and added what a mark is of; a mapping's two spaces may be the same space, with what it maps after the dash). All three are written by `mesh.py spaces set`, `spaces clear` and `spaces role`. 1.42.0: `MESH.json` `"space_levels": {"<space>": {"<level>": "<what it holds>"}}` names descriptions inside a space (`mesh.py spaces level`), and a space line may then read `<space>/<level>` on either side. The far end of a mapping may be `any` (1.46.0: `- space:: chemistry -> any`), for a phenomenon measured at more than one later stage; each card then counts in the transformation to each later space the concepts in its own Codes name, or under `-> any` when it names none. A concept whose space line is a mapping takes a property of mappings in `space_role::`: `selectivity | linearity | invariance | many-to-one | smoothness | dimension-change | noise | information | dynamics | plasticity | variation | alignment`; a concept in a space takes `items | axis | distance | nominal-dimension | effective-dimension | geometry | statistics`. A property is inherited by the concepts that are a kind of the marked one (`broader::`) and sit in the same space or mapping, and not by its parts. `index/spaces.json` (1.47.0, generated by `build`) holds each concept's resolved place, the concept it takes it from and its property, so that the next build can say which concepts changed place without a line of their own. `mesh.py spaces relations <from> to <to>` (1.45.0) is computed, not stored: the pairs of concepts that observation cards of two or more sources name together and no concept card relates. Since 1.43.0 `build` writes each concept's resolved placement into its generated block (`**Space:**` or `**About the transformation:**`, with a `#space/<name>` tag, and `**Across spaces:**` for its relations to concepts placed elsewhere); these lines are generated and never read back. `mesh.py spaces grid` and `spaces cell` read these lines and the card types (`observation` is measured; `claim`, `cited`, `definition`, `model` asserted; `question`, `limitation`, `assumption`, `oddity` open). Nothing is generated or stored beyond these lines: `mesh.py spaces` computes its tables from the cards each time.
- **Parallel results not yet judged** (1.39.9): `ledger/parallels.md` is the numbered list `mesh.py parallels` generates of the variables that cards of different sources report under the same conditions without being linked, dismissed or told apart, each with its cards and their values. Never edit it. `parallels <n>` prints one in full; `parallels dismiss <n> "<why>"` records every pair still open in it as not one quantity (lines `- values:<card>~<card> — <date>: <why>` in `ledger/contradictions.md`).
- **Concepts with no parent** (1.39.6): `ledger/parents.md` is the numbered list `mesh.py parents` generates of the concepts that have no `- broader::`, `- part_of::` or `- no_parent::` line; its last line holds the numbers given out, the parents a session has proposed (`parents suggest`, `parents top`) and what the list last showed. Never edit it. `parents accept <numbers|all> [--except <numbers>]` writes the approved links onto the concept cards: `- broader:: [[parent]]` (a kind of), `- part_of:: [[parent]]` (a part of), or `- no_parent:: <date> — <why>` (top level, the user's word).
- **The proposition pilot** (1.39.5): `ledger/pilot-propositions/` holds `worklist.md` (generated by `mesh.py pilot prepare`; never edited), `lines.md` (filled by the recoder: under each `## NNN`, one to three `- proposition:: <stance> [[a]] -> [[b]] in [[system]]` lines, stance one of `asks`, `cannot`, `assumes`, `asserts`, `shows`, the arrow and the system optional; or `- none:: <why>`), `seal.json` (the user's pass mark, the ceiling on joins, the rule and the checksums of the worklist, of the known answers and (1.39.7) of the concepts, their names and their parent links, written by `pilot seal` before any line) and `result.md` (written by `pilot score`). `brain-mesh-gaps` gives the procedure.
- **Proposed concepts waiting for the user** (1.39.1): `ledger/proposals.md` is the numbered review list, generated in full by `mesh.py staged` (never edit it): for each proposal its number, kind, the cards and sources that link it, the `value::` and `when::` lines that use it as their variable, the sources that name it in their text, the outcome the four rules give it (1.39.2: merge into a concept that is the same thing; adopt as a variable, at low priority when one paper uses it; adopt because three or more sources name it; or no new concept, its cards filed under a parent), the parent recorded for it or NEEDS A PARENT, and its definition. A proposal keeps its number until it is settled, and the last line of the file holds the numbers given out. `adopt <n>`, `adopt <n> into <concept>`, `under <n> <concept>`, `reject <n> "<why>"`, `staged parent <n> <concept> [--part-of]` (records the parent on the proposal) and `staged accept <numbers|all> [--except <numbers>]` take those numbers. `accept` carries out only entries that have a parent (or are merges) and are unchanged since the list was last printed. `MESH.json` may set `proposal_ceiling` (30 unless set; 0 turns it off): with more proposals than that waiting from papers already extracted or integrated, or in the ledger, the tooling starts no new paper (`id P`, `anchor` of a new source, the first `split` of a paper's cards, `progress` on a paper with none). Proposals of a paper still being extracted do not count, so a batch is not stopped half way. The number is the user's to change, never an agent's. `sync` ends and `health` opens with the count.
- Discovery keeps its history in the ledger, never on evidence cards: `ledger/signals.md` (signals the user set aside), `ledger/routes.md` (what `routes` showed at the last record), `ledger/outside.md` (what was asked outside the brain and what came back) and `ledger/explored.md` (branches worked). `PROFILE.md` at the top of the vault is the research profile. A seed, hypothesis, gap or experiment made from an opportunity may carry `- route:: <route> — <need>`. `MESH.json` may set `system_variables` (the categorical conditions that count as systems one can work in; `species` and `preparation` unless set) and `resources` (the literature and data services to name in an outside brief).

## Format 2: what theories need

A theory can be compared with a rival, its predictions checked and models composed only where the cards say what goes into a model and what comes out, what a result was fitted and tested on, what a theory is committed to and what it predicts, what an assumption is and how far it stands, and what would close a gap (2.0.0). Nine lines record these. **They are checked only in a vault at format 2** (`MESH.json` holds `"schema": 2` or more); a format-1 vault ignores them and its `check` is unchanged. **They are owed only on sources that have been migrated**: `migrate` records each source it brings to format 2 in `ledger/migration.md`, one line a step (`- <date> | <P###> | <level> | <commit or -> | <what was done> | audit <…>`), the newest line giving its level, and a source with no line is at level 0. On a source at level 1 or more `check` warns of a model card with an equation and no `input::` or `output::`, and of an assumption card with no `assumption::`. Elsewhere the lines are welcome and checked where present, never owed. The examples use the demo vault's imprinted polymer film.

| line | on | form |
|---|---|---|
| `input::` | evidence, type `model` | `[[<variable concept>]] — <what it is here, with its unit>` |
| `output::` | evidence, type `model` | the same form |
| `parameter::` | evidence, type `model` | `[[<variable concept>]] — fitted`, `— fixed = <value>` or `— free`, optionally `; <note>` |
| `fitted_on::` | evidence, type `model` or `observation` | `[[D###]] — <which part of it>` |
| `tested_on::` | evidence, type `model` or `observation` | `[[D###]] — held out`, `— cross-validated` or `— the fitting data`, optionally `; <note>` |
| `commits::` | theory | `C<n> — <one proposition>`, optionally `; rests on [[<assumption card>]]` (one or more) |
| `predicts::` | theory or hypothesis | `C<n> → [[<variable>]] <direction> — when [[<variable>]] = <value>, …; needs [[<assumption card>]]; <basis>` |
| `assumption::` | evidence, type `assumption` | `<kind>; <standing>`, optionally ` — <note>` (once a card) |
| `closes_when::` | gap | `<the evidence that would close it>`, three words or more (once a card) |

- **A model's interface.** On a model card, one line per variable that goes in, one per variable that comes out, and one per parameter. Each links a concept card of kind `variable`; the text after ` — ` says what it is in this model, with its unit.
  - `- input:: [[temperature]] — the rebinding temperature, in degC`
  - `- output:: [[binding-capacity]] — analyte bound per gram of dry film, in mg g-1`
  - `- parameter:: [[temperature]] — fixed = 25 degC; T_0, the reference temperature` (and `- parameter:: [[binding-capacity]] — fitted; Q_0, the capacity at the reference temperature`)
- **What a result was fitted and tested on.** On a model or an observation, each linking a data-set card. A result tested on the data it was fitted on, or only on data sets that are also in its `fitted_on::`, is warned of as **not an independent test of the model**.
  - `- fitted_on:: [[D001]] — capacities of 12 films between 25 and 45 °C`
  - `- tested_on:: [[D002]] — held out; six films from a second batch`
- **Commitments.** On a theory card, each commitment numbered once, `C1`, `C2` …, a proposition an observation could contradict, with the assumption cards it rests on. A number is never used twice on a card.
  - `- commits:: C1 — water uptake on heating swells the network and distorts the cavities; rests on [[P001-009]]`
- **Predictions.** On a theory card, each from a commitment the card has; on a hypothesis card with no `C<n> → `. The variable is a link; the direction is `rises`, `falls`, `unchanged` or `= <value with unit>`; the conditions follow ` — when ` as `[[<variable>]] = <value>` separated by `, `; then `; needs` and the assumption cards it needs, if any; and last how it was reached: `deduced` (follows from the commitments), `computed` (from a model), `plausible` (argued) or `speculative`. `->` may stand for `→`. `check` says in plain words what is wrong with a line it cannot read.
  - `- predicts:: C1 → [[film-thickness]] rises — when [[temperature]] = 45 degC, [[solvent]] = [[water]]; deduced`
  - `- predicts:: C2 → [[binding-capacity]] unchanged — when [[solvent]] = [[acetonitrile]]; needs [[P001-009]]; deduced`
  - on a hypothesis: `- predicts:: [[binding-capacity]] = 4.0 ± 0.3 mg g-1 — when [[temperature]] = 25 degC, [[solvent]] = [[water]]; computed`
- **An assumption's kind and standing.** On an assumption card, once. Kinds: `mathematical`, `structural`, `mechanistic`, `statistical`, `biological`, `experimental`, `measurement`, `approximation`. Standings: `established`, `supported`, `untested`, `convenient` (assumed because it makes the work tractable), `contested`, `contradicted`. `health` lists the assumptions marked untested that a prediction needs.
  - `- assumption:: experimental; untested — no kinetic data are shown at either temperature`
- **What would close a gap.** On a gap card, once: the evidence that would close it. `check` warns of a `fillable` or `confirmed` gap without one.
  - `- closes_when:: film thickness measured by ellipsometry in acetonitrile at 25 and 45 °C`
- **A null result's bound.** `null:: true` may end ` — bound <effect size with unit>` or ` — no bound given`: `- null:: true — bound 0.3 mg g-1 (power 0.8, n = 4)`.

In a format-2 vault the `input::`, `output::` and `parameter::` variables count among a model card's concepts, so the card appears on their hubs; and a card that is the brain's own reading (`origin:: claude`) brings no source of its own to a finding's independent groups, and `check` warns of a `probable` or `established` finding whose support is all the brain's own reading. `routes --readiness` counts the interfaces and standings on migrated sources, the predictions recorded and those with an observation of their variable under their conditions, and the gaps that say what would close them. The enumerations are in `python3 tools/mesh.py schema --markers`, under each line's `values`.

## Knowledge has a date

Every claim in a brain mesh is true **as of its source's year**. Most claims do not care. Some have a shelf life, and the brain states them as flatly as the rest, so without care it goes on asserting that something is unknown long after it is known.

- **A dated claim** is one about the state of the field rather than about a measurement: that no structure exists, that something has never been measured, that a paper is the first of its kind, that something is currently out of reach, or a count of how many genes or receptors are known. `mesh.py chronology` finds them by their own words, oldest first, together with the sources the brain has read since that bear on the same concepts.
- **`- asof:: <year>`** on a card, where the claim is older than the paper reporting it: a 2007 review giving the state of play as of 1999 is `asof:: 1999`. Without it a review backdates nothing and every claim it repeats inherits its year. Leave it off where the source's own year is the claim's year, which is the usual case.
- **`- superseded_by:: [[card]] — <what changed>`** settles a dated claim: it was right when written, and later work overtook it. This is **not** a contradiction and must not be logged as one — nobody was wrong, the field moved. The inverse link is `supersedes`. A claim with a `superseded_by::` line stays on its card, still readable, no longer asserted.
- **A contradiction whose two sides are many years apart is a chronology candidate first.** Before logging a clash between an old absence and a new existence, ask whether it is progress. `mesh.py chronology` lists open contradictions whose sides are far apart for exactly this reason.
- **Hub facts are written oldest first**, so a concept's section reads as an arc rather than a heap. A fact's year is the earliest claim year of the evidence cards it links (their source's year, or `asof::`), else of the works or sources it links, else the year a linked finding's evidence begins. `handover --apply` puts each fact in at its year, before the first fact of a later year; `mesh.py tidy --facts` puts a whole hub in order (only the order changes, never a fact), and `health` and `chronology` name the hubs that are not. The hub's generated block gives the span of years its evidence covers, the newest source bearing on it, a **Timeline** of its sources by decade with their cards on it, and the claims on it that later work overtook (**Superseded**). A concept whose evidence stops years ago is not wrong, but it is worth knowing.
- **A concept's history** is told two ways. `mesh.py chronology <concept> --arc` tells it by year of publication, the field's time: each source as it arrives, the hub's facts at their year, claims of their day, what overtook what (at the year of the later work), contradictions (at the year of their later side), and the findings, tensions, gaps and hypotheses on it with their grades over time. `--brain` tells it by the dates the brain recorded, which say when the brain learnt each thing: registrations, reading passes, grades and review decisions. `mesh.py report chronology [concept]` writes either as a dated report (`brain-mesh-report`).

The threshold for "old" is `chronology_stale_years` in MESH.json, 8 by default. Set it by the field: five years is a long time in receptor structures and nothing at all in psychophysics.

## Priority: where the brain spends its effort

Every card has a priority: `high`, `normal` (the default) or `low`. **Priority is attention, never evidence.** It decides how much effort the brain spends around a card; grades, statuses and scopes stay governed by evidence alone.

- **Recorded** in front matter as `priority: high` (absent means normal), with one `- prioritised:: <date> <level> (<who>) — <why>` line in Codes per change, like `graded::`. `<who>` is `you` (the user's word, which `priority` writes by default) or `indexer` (the citation indexer's judgement on a cited work, `priority … --indexer`). `build` records a change made by hand (in Obsidian's Properties panel, say) as "set without a reason", which is the user's, and `check` asks for the reason. A line without `<who>` was written before 1.39.0: on any card but a reference card it is the user's; on a reference card it is shown as "setter not recorded", since most such lines were the indexer's.
- **Set** by the user: in Obsidian, or with `python3 tools/mesh.py priority <id> <high|normal|low> "<why>" [--sync]`, or by asking an agent, which runs that command with the user's reason. Claude never sets priority on its own; it may suggest a change with a reason. `priority` with no arguments lists the high and low cards.
- **Spreads one link.** A normal card one link from a card the user set high is *elevated*:
  - a high paper lifts its own evidence, claims card, the reference cards it cites, and the data sets and code it uses;
  - a high concept lifts every card that names it;
  - any high card lifts the cards it links to and that link to it.
  Nothing spreads further, an explicit level always beats an inherited one, and low never spreads. `index/priority.tsv` lists every card's effective level and what lifted it; `MAP.md` opens with the **Focus**.
- **What it changes:**
  - **High:** full-depth extraction and a verifying agent for a paper; more of its citations queued; a wider gap scan, an extended agreement test and more key references for a concept; earlier re-grading for a finding; settling sought for a tension; searches kept fresh (90 days) for a gap; first place in `health`, `gaps`, `gapsdoc` and the reading queue.
  - **Elevated:** queue weight, and lower thresholds for review decisions and cross-paper links; not full-depth extraction.
  - **Low:** a lighter touch (skim allowed) and a lower rank everywhere; nothing is ever hidden.
- **Hygiene:** a card high for 90 days with no change is flagged for the user to confirm. High should stay rare.

## Links

Links live in Codes as `- relation:: [[target]] — reason`.

| on evidence cards | meaning |
|---|---|
| `obtained_by` | this observation was made with that method |
| `based_on` | this claim or model rests on those observations |
| `qualifies` | this limitation restricts that statement |
| `underlies` | this assumption is needed by that statement |
| `supports`, `contradicts` | agrees or disagrees with that card |
| `replicates` | the same measurement under the same conditions from an independent source |
| `extends` | follows on from that card: further conditions, a next step, a refinement |

| `uses_data`, `uses_code` | this card rests on that data set or code |

Synthesis, workbench and discovery cards use `support`, `against`, `sides`, `explained_by`, `resolved_by`, `from`, `closed_by`, `explains`, `rivals`, `tests`, `addresses`, `uses`, `results`, `conflicts_with`, `includes`, `maps`, `promoted_to` and `answered_by`; data-set and code cards `used_by`, `derived_from`, `uses_data` and `depends_on`; claims cards `main_claim` and `sub_claim`. Any card may carry `cites::` (a reference card or a source in the brain) and `see_also::` (any card), each with a reason. `python3 tools/mesh.py schema` prints every allowed key and status.

- **Some Codes lines are records, written by the tooling and never by hand**: on an experiment card `swept::`, `from_proposal::`, `registered::` and `results::`; on a hypothesis `deepened::`; on an own-result source card from a run `run_of::`, `ran::`, `commit::`, `environment::`, `files::` and `coverage::` (`brain-mesh-experiment`). `mesh.py schema` lists them under `record_lines`. Editing one by hand says a study was sealed, swept or run when it was not.

- A link to a card from another source must carry a reason of a few words after ` — `. The reason is what makes the link worth following later, and `build` rejects a cross-source link without one.
- Write each link once, on the newer card. `build` mirrors it onto the target under `## Linked from`, in inverse wording with the same reason, so both cards show the connection and nobody maintains two ends.
- **Every link can be followed both ways.** Not only typed links: `build` gives every card, of every kind, a `## Linked from` section listing each card that links to it and that it does not already link back to. A link in the prose comes back as `mentioned_in`; an evidence or claims card links its source card (`in_source`); a data set or code base the source card lists links that source (`used_in_source`); a reference card lists the concepts whose hub names it among the key references (`key_reference_for`); an evidence card lists the works cited in the paragraph it is anchored to (`cited_in_its_paragraph`). Concept hubs list every card that uses them, the overflow by id, and a concept appears alongside another on both their hubs. `check` warns about any link with no way back, and `build` writes it. A `- key::` line written below `## Linked from` by mistake is moved up into the Codes, not lost.
- Evidence cards link to evidence cards. Findings cite evidence. Hypotheses and experiments cite findings, tensions, gaps and evidence. Nothing cites upward. Claims cards are the exception that proves the rule: they belong to their source but point up to the findings they feed, which is what lets each finding list the papers whose claims it carries.

## The PDF as ground truth

Every statement in the brain must be checkable against the page it came from, in one click.

- **Evidence cards point at the page.** Write the link in the **Source:** line as `[[P012.pdf#page=5|open page]]`. `build` then re-points it at the card's own highlight in the marked copy, as `[[P012_marked.pdf#page=5&annotation=27R|open page]]`. Never write the annotation number by hand; it is regenerated. It is the size of the original PDF's object table plus the card's own number, so it is the same in every copy of the vault and changes only if the card moves to another page.
- **The marked copy.** `P012_marked.pdf` is built by `build` from the original PDF, the source's cards and `P012_annotations.json` (the user's own annotations), and rebuilt whenever one of them changes. It is not kept in git: each copy of the vault builds its own. Each evidence card appears as a highlight on its `loc` phrase, coloured by card type (method blue, observation yellow, claim green, model teal, limitation and assumption orange, question purple, oddity pink, cited and definition grey), with a tag in the margin showing the card id. The highlight's comment holds the card's id and title, and the tag opens the card in Obsidian. A table or figure card is marked on its caption. A card that cannot be placed gets a tag at the top of the page and a warning.
- **It doubles as a coverage map.** Text with no highlight has no card. Looking through the marked pages is the quickest way to see what was not extracted.
- **The original is sealed.** `anchor` records a checksum of the file in `ledger/checksums.txt`, as git keeps it, and `build` reports an error if the file ever differs. A text file (what git takes for text, whatever its extension) is checksummed with LF line ends and its line carries the mark `lf`, so a copy registered on Windows, one straight from a download and one from a clone all match. The user's own highlights and notes belong on the marked copy, never on the original: `build` keeps them in `P012_annotations.json` and draws them again on each rebuild.
- **Everything else reaches the PDF through evidence.** A finding cites evidence cards, and each of those opens the page. Concept hubs cite findings and evidence. No synthesis card should state a fact that cannot be followed down to a highlighted passage.
- **Supplementary material is ground truth too.** `anchor P012 --si <files>` seals it: a supplementary PDF is anchored (`P012_SI_text.md`, paragraphs `^s0001` ...) and gets its own marked copy, and data files and code are sealed as `P012_SI-<name>.*`. A value checked against a supplementary data file is checked like one in the text.
- **Figure values.** `P012-F2.webp` (the panel; `.png` in a vault whose crops were made before 1.24.1, until `mesh.py crops --convert`) and `P012-F2.csv` (every value read from it, each with its reading error) sit beside the PDF. A card that cites a figure value is checked against that file.
- **Sources that are not PDFs** (a results file, lab notes) are anchored the same way. Their cards link to the paragraph with `[[P003_text#^b0002|open passage]]`.
- Marking needs PyMuPDF. Without it `build` says that marking was skipped; the cards and every other check still work.

## Moving a vault to format 2: the migration files (2.0.0)

A vault built at format 1 is brought up to format 2 source by source with `mesh.py migrate` (`brain-mesh-housekeeping`, **Moving a vault to format 2**). Three things record it; none is written by hand except where said.

- **The tag.** `format-1-final`, a git tag on the vault's last format-1 commit, put there by the owner. It is the restore point: `migrate start` refuses without it, and `git checkout format-1-final` shows the vault as it was.
- **The ledger,** `ledger/migration.md`: a short header, then one line per step a source takes, newest last. The newest line for a source gives its level (0 declared, 1 lines from its cards accepted, 2 re-read in a lens pass). The commit is the short hash of HEAD when the line was written, which is before the migration's own commit (`-` outside git). Audit is `none` (nothing to check), `pending`, or `passed k of n` / `failed k of n`, written by `migrate audit record` as a line of its own; a failed audit's line carries the level below, since its batch is to be reverted and redone.

  ```
  - 2026-12-15 | P001 | 0 | 3f2a9c1 | format 2 declared for the vault | audit none
  - 2026-12-16 | P001 | 1 | 7b01e44 | accepted 5 of 6 proposed candidate lines (5 written, 0 already on their cards) | audit pending
  - 2026-12-18 | P001 | 2 | c92d0aa | lens pass L004: 3 cards carry it | audit pending
  - 2026-12-19 | P001 | 2 | c92d0aa | audit of the level 2 batch written at c92d0aa | audit passed 19 of 20
  ```

- **The review file** of each source, `sources/P001-…/P001_migration.md`, written by `migrate propose` and completed by a reader. Each candidate is a numbered heading with its card and why it was drafted, the line to add indented four spaces, and the words of the card it rests on. The reader edits the indented line: every question in angle brackets is replaced by what the source states, `input` becomes `output` or `parameter` where that is what the variable is, and a line the source does not bear out is deleted (and the candidate left out with `--except`). `migrate accept` refuses a line that still holds a question or is not in a form format 2 takes, and marks each candidate it writes `Accepted on <date>.`; those marks are what the audit samples. A null result's candidate names the line it replaces. Speculative claims are listed under **Possible predictions the authors state**, not drafted.

  ```
  ### 2. P001-012 · model card: the variable its value lines report

      - output:: [[binding-capacity]] — <what is it here?>

  Rests on: `- value:: [[binding-capacity]] = 0.145 per degC (slope)`
  Card: [[P001-012-capacity-falls-linearly-with-temperature|P001-012]] · loc: "At 45 °C it decreased to 1.3"
  ```

The drafting rules are fixed: every variable a model card links is a candidate (the one its value lines report as its output, the others as inputs to be confirmed), except a variable that appears only as a condition whose value is a category (`when:: [[solvent]] = [[water]]`), which says where the model holds and is never offered (2.0.2); a data set that a model card, or a result card that links a model of the same source, or the method card either was obtained by, uses is a candidate for the data it was fitted on; every assumption card is asked its kind and standing; every null result without a bound in format 2's form is asked for one. A card that already carries the line is skipped.
