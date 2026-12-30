# Changelog

Newest first. Raise `VERSION` here, in the `VERSION` file and in `tools/mesh.py` together.

## 2.3.20 (2026-12-30)

**The papers that conclusions rest on are read a second time, blind and figures first.** In the working vault ten
papers behind its theories were read again by readers who never saw the cards, starting from the figures and taking
values from the PDFs' vector drawings; a second reader then compared the two readings and decided every difference at
the page. Between 5 and 24 cards of each paper were wrong, about 100 in eight papers, mostly values read off figures
by eye, though every paper had passed a verification pass: a verifier who reads the cards first sees what the cards
say. The readings also found what no card had recorded: a combined test done one-sided that is not significant done
two-sided, a goodness-of-fit statistic computed without the measurement error that rejects the model once the error
bars are used, a percentage of the wrong total, a dose stated as ten times lower than the paper's own recipe gives.

- `reread` lists the sources that theories, hypotheses or findings rest on (a judgement of the calibration ledger, or a
  link from the conclusion's text) and that have had no second reading, most conclusions first. `health` and the
  weekly run report the count (`second_readings_owed`).
- `reread <P###>` prepares one: a folder outside the cards (`index/.scratch/reread/<P###>/`) holding the paper's PDFs
  and texts and nothing of the brain's, a brief for the blind reader and a brief for the reader who compares and
  corrects, naming the conclusions that rest on the paper.
- `reread <P###> --done --checked <n> --wrong <n> --report <file> --by <who>` records it as a `pass::` line of kind
  `second reading`.
- A paper's claims card now answers for its corrected cards like a hub: `check` asks it to carry a correction made
  after it was last dated. In the working vault the comparisons had found claims cards still stating results their
  own corrected cards no longer state.

`brain-mesh-housekeeping` (**A second independent reading, figures first**) gives the procedure; the calibration run
has it as stage 4a; `PRIORITIES.md` lists it under function 3.

## 2.3.19 (2026-12-30)

**A build fits in the memory of an ordinary computer.** A full build of the working vault (some 160 papers, 22,800
cards) reached 2.04 GB of memory in the cloud and could not finish on the owner's computer, which had about 1 GB free.
Measured stage by stage, three things made it so, and none of them was work the build needed:

- **Two copies of the brain at once.** The first half of `build` (source-card lists, possible papers, claims tables,
  concept hubs, references and BibTeX) kept the brain it read, and every list of cards it made, while each of the
  following steps read the brain again. That half is now a function of its own, `build_pages`, so all of it is let go
  before the next copy is read.
- **A merged copy of the data files' numbers for every set of files.** `check` looks each number a card states up in
  the data files the card anchors. The numbers of a set of files were merged into one sorted list, held for every
  different set, as Python numbers: 194 MB in the working vault. Each file's own packed list is now used as it is;
  a number is found in a set of files exactly when it is found in one of them, so no warning changes.
- **The hand-written part of every card held twice.** A card kept its text above Codes and back-links as a second copy
  of most of its file, a quarter of the memory a loaded brain takes. It is now worked out from the card's text when
  asked. What `check` read of the anchored files is also let go once `check` is done.
- **The snapshot of card texts read as one string.** On Windows, where the snapshot is on by default, loading it read
  the whole file (100 MB in the working vault) as one string before parsing it: 623 MB to load the brain. The snapshot
  is now written one card to a line and read line by line: 338 MB. A snapshot in the older form is still read, and is
  written in the new form at the end of the next command that reads a changed card.

On the working vault the build's peak fell from 2.04 GB to 1.21 GB with the snapshot off, in the same time (6
minutes), and every file it wrote is byte for byte the same as before. A brain loaded for any other command takes
about a quarter less. New tests anchor a card to two workbooks and find a value in the second, and read a snapshot
in the older form.

## 2.3.18 (2026-12-30)

**The brain's own work has a history: what was proposed, by whom, what became of it and why.** The owner of a working
vault asked how to go back to promising models, experiments and papers identified before. The brain's whole history was
taken as the test: 27 hypotheses, 27 experiments, nine sealed runs and one idea for a paper. Ten hypotheses were shown as
supported and none had passed a test. Five had had an experiment run, and one card said so. Two experiments that had run
said `abandoned`, because no state meant "run, never registered". No run said which equations its code computed. The
paper's claim had been rewritten twice in one row of a plan, and the first two were gone from it.

- **What a hypothesis was written to explain is no support for it.** `calibrate` read `explains::` on a hypothesis as a
  judgement `supports`, for the evidence it cites and for everything under a finding it cites. It now shows that evidence
  on a line of its own and counts it nowhere, as PRIORITIES.md asks ("a hypothesis read from a pattern in some data is not
  supported by those data"). The first build withdraws the judgements recorded before, on the record, and logs each
  standing that changes. Theories keep the old reading until their cards say what each was built from.
- **A page and a history.** `WORKBENCH.md`, written by `build` and linked from the map, lists every possible paper, model,
  hypothesis and experiment, and every idea a campaign or a seed left, with who proposed it, its state, the last change
  and what it waits for. `ledger/own-work.md` keeps each form of each claim, equation, prediction, state and leg with its
  date; the first build reads the earlier forms out of git. `workbench [papers|models|hypotheses|experiments|ideas]` and
  `workbench <card>` print them.
- **A sealed run is closed, or says what it owes.** A model card for the equations its code computes, with `implements::`
  (whose equations, in which form, what is left out), or a method card where it only analyses data; `result_from::` on each
  result (measured data, the model, a check of the code), because a simulation shows what a model implies and nothing
  about the world; a `verdict::` on each hypothesis tested, by the sealed rule; a new grade on that hypothesis, whatever
  the outcome. `experiment run` asks for them, `experiment close` says what is missing and marks the experiment done,
  `check` and every sync name the open runs, and at three (`run_ceiling`) no further experiment is registered.
- **A possible paper has a card,** `M###` in `candidate-papers/`: claim, legs, legs lost, the theory to beat, what is
  published, what would sink it. `build` writes where each leg stands. It is an idea until a leg is supported by a
  registered experiment on measured data that its hypothesis was not written from; `check` refuses `candidate` before
  that, and questions `supported` on a hypothesis on the same ground. `candidate new` writes one.
- **A changed equation or claim keeps its old form.** `revise` writes the new form, the reason and who found it, and moves
  the old one under `## Earlier forms`. Judgements on a prediction that follows from a changed equation are reopened, and
  a run that computed the old form is named. `check` asks a change made by hand for its reason.
- **New states and lines.** Hypotheses may be `proposed` (the brain's, waiting for the user) or `parked`; experiments
  `exploratory` (run, never registered) or `parked`; `origin::` says who proposed a hypothesis, an experiment or a paper; a
  model's parameter may be `scanned`.
- **An experiment is filed under what it is about.** `experiment new` wrote the first eight concepts of the alphabet on
  the card; nine experiments of one programme could not be found from the quantity they measure. It now takes the
  hypothesis's own concepts and variables first, then the closest.
- **13 GB of leftovers.** On Windows the snapshot of the card texts could not replace one another command had open, and
  the half-written copy stayed: 154 of them in one vault, each the size of every card together. A failed save now tries
  again and removes its own copy, and any older than an hour are removed.
- **Two clones' additions to one ledger merge by themselves.** The append-only ledgers of judgements, moves and own work
  are marked `merge=union` in `.gitattributes`.

## 2.3.17 (2026-12-29)

**Counts a reader can quote as they stand.** A weekly maintenance run on a working vault found three counts that misled
the reader who acts on them.

- **One rule, one kind, in the check's summary.** Past forty warnings `check` (and so every `build`) counts them by kind.
  The kind was the warning's words without its cards, numbers and quoted text, so a rule whose words name a concept
  ("corrected … after `<concept>` was last updated"), a unit as written ("gives the unit ppm"), an author ("cites
  van der Berg et al.") or a list of sources of varying length came out as one kind per name. On a working vault of
  over a hundred sources the summary showed about four times as many kinds as there are rules, and the rule that asks
  for a corrected evidence card to be carried into the hubs that repeat it, the debt that keeps conclusions calibrated
  as the evidence is corrected, was shown at under a third of its size, split over dozens of rows by concept name. The
  kind now also leaves out concept names (hyphenated, or any of the vault's concept ids), units, authors before "et
  al." and lists of names, and counts singular and plural wordings together; that rule then counts whole and ranks
  among the largest. Rules that differ in their words ("bears on this gap", "bears on this contradiction") stay apart.
  `warn_kinds` is the summary, and is tested on its own.
- **No readiness share over 100%.** `routes --readiness` counted the sources with a species or preparation on their
  cards among every source, but divided by the sources of the kinds it profiles, so a vault with a source of kind
  `other` read more than 100%. The count is now taken over the same sources as the whole.
- **A card linked against itself is no proposed contradiction.** A `contradicts::` line that named its own card (left
  when a reader's note was mended into a line) became a contradiction proposal with the same card on both sides, and
  two readers were asked to grade it before it was retired. Such a link is no longer proposed, and `check` warns of
  any evidence relation (`contradicts::`, `replicates::`, `supports::` and the rest) that links the card itself.
- **The weekly run's own upkeep.** The register's line for the weekly record of counts says what to report when the
  owner has not let the run commit `ledger/weekly.md` (its counts, and that no trend is kept until the owner allows
  that one file); before, a run that may not write the file had nothing to compare with and no instruction. The
  housekeeping skill says that a scheduled run in a fresh clone sets `BRAIN_MESH_NO_MARK=1`: the clone has no marked
  PDFs, and its first build otherwise spends the better part of an hour redrawing copies the run never opens, while
  `index/marks.json`, which `check` reads, is in git.

## 2.3.16 (2026-12-28)

**A reader who follows the instructions alone gets further, and what single readers miss is asked for.** The skills were
tested by use for the first time: four readers who had never seen the paper each added one by the written instructions,
and three of the four card sets were compared with the working vault's own. The content was good (the same number in 146
of 150 shared results; 39 of 43 models carded). The coding was not: links between a result and the model it tests, how a
model was tested, and which concept a symbol stands for. In the same round 280 results were read by two blind readers.
They agreed on 250 whether a result tests a model, and nearly every difference was a link that the first reader had
missed (29 against 1).

- **What counts as a test of a model**: eight rules in `brain-mesh-add-paper`, in short in `FORMATS.md`. A model cannot
  be shown to hold on the data it was fitted to; it can fail there; and a quantity the model fixes in advance and the
  analysis leaves free does test it. `check` warns of a model that holds only on its own data, of one marked `not
  tested` that a result says it tests, and of a method card used as a target that does not say how it was tested. A check
  made inside a paper's own simulation is `not tested`. `parameter::` is no longer under trial: a model card says what
  was fitted, fixed or assumed.
- **A step that makes the reader look**: `tests P### --look` lays a paper's results beside each of its models and names
  tested models that no result points to, and rivals that stand only on claim, cited or definition cards. `tests P###
  --looked "<n> results, <who>"` records that it was done, and `ingest finish` waits for it.
- **Decisions are owed while a paper is being added**: `ingest`, `place` and the gate count them for a source that is
  still `extracted`. Before, the debt appeared only after `finish`.
- **Characters a PDF's text layer loses**: some publishers' fonts turn "µ" into "m" and drop "−", "±" and the sign for
  "about", and anchoring said nothing. `anchor` writes the sign where the font settles it and marks the place where it
  does not. `anchor P### --glyphs` lists the places in a source anchored before, whose text is not rewritten, and `check`
  names a card that took one over, where every printed occurrence of its number had lost it. `glyphs_read::` records that
  they were looked at, `read_on_page::` a value read on the page image where the text is garbled.
- **The instructions**: one table of which section serves which step, printed by `ingest` (about 21,000 tokens before
  the first card, before about 110,000); one table of what each card type must carry, held to `check` by a test; one rule
  for a number no concept holds (a `stat::` line); limits such as `< 5` in a value line; the claims card before the
  contradictions pass; `finish` reads the calibrate gate last and names what became owed. **A session that cannot start
  a second reader** ends at `extracted`, "read by its writer, second reader owed", and that is no failure.
- **Reading the paper right**: `refs` reads an author-and-year list author by author and names entries that look merged;
  citation tracing leaves such a paper to its names, and a charge or a power is no citation; `symbols` tells a constant
  from its reciprocal and a label from a symbol; `split` writes the Source line in a batch that holds the source card; a
  damaged `index/marks.json` is named and made again.
- **One condition written in two ways** split results that belong together: `health` lists it, and a condition's value
  that is a kind of the one asked for now meets it.

## 2.3.15 (2026-12-24)

**Concept cards show their equations and figures; every symbol of an equation is linked to its concept; and what a
source owes of these is a worklist, a step of the pipeline and a counted debt.** The method's rule that every equation
is extracted with each symbol linked had stood in the skill text and was followed in part, because nothing made it
happen. On the working vault 269 equations had been transcribed onto 238 evidence cards, every one naming its concepts,
and 1,172 figure crops made; but a concept card showed an equation or a figure only where a reader had copied it there
by hand. The equations of 69 of the 238 cards and 452 of the 1,172 crops were on any concept card, 330 of 581 concept
cards showed none, the symbols were explained with a link to their concept on 77 of the 238 cards, and 765 of 872
results read off a figure did not show the figure. A theory card takes each equation by link from the card that holds
it and each symbol from a concept, so this is repaired before theory cards are built. Now:

- **A concept card shows its equations and figures with no hand step.** After its other sections, the generated block
  carries **Equations**, every equation of every live evidence card that names the concept on its own lines (the LaTeX,
  then the card, the source, the equation's own number and the card's type; identical LaTeX from several cards once,
  with all of them), and **Figures**, every figure or table crop such a card embeds or anchors. What a reader chose in
  the hand-kept **Key equations and figures** section is not repeated ("n more chosen by a reader above"); the rest is
  ordered by the number of cards that use it, then one from each source before a second. Six of each are on the card
  (`concept_equations_shown`, `concept_figures_shown` in `MESH.json`) and the whole list is on the concept's page of
  every card, with the count. A low-priority concept gets the count and the link only. `check` and `health` count the
  concept cards a build has not caught up with. The hand-kept section is now for the reader's choice and commentary.
- **`- symbol:: <LaTeX of the symbol> = [[<concept>]] — <what it is here>[; unit <unit>]`**, or `= none — <what it is,
  and why no concept>`, one line for each symbol of a card's equation. `check`, in a vault of either format, warns of
  an equation with a symbol no line names and lists them; refuses a line that links a card that is no concept or names
  a symbol the equations do not contain; and warns where the line's unit is not the concept's. Operators, numerals, `e`,
  `\pi`, functions, the d of a derivative or an integral and the index of a sum are not asked for (one constant,
  `SYMBOL_EXEMPT`). `mesh.py symbols [<P###>|<card>]` lists the equations with symbols owed and the variables each card
  already names, as candidates for a reader and never written by the tool; `symbols --concept <concept>` lists every
  equation in which a symbol stands for the concept, with the notation each source uses. A concept card says, under
  each equation, which symbol stands for it there. A symbol line names its concept as a `concepts::` link does.
- **A result read off a figure shows the figure, one read off a table its transcription, and completeness is
  counted.** `check` warns of a card with `via:: figure` that neither embeds a crop nor anchors a panel that has one,
  and of a card with `via:: table` that shows neither the table's transcription (the card anchors `T2` and
  `P012-T2.csv` is beside the source, or its text links the file) nor a crop of it. A captioned table held as a
  transcription needs no crop. On the working vault 267 of 388 results that did not show their figure were read off
  tables, most of them transcribed already; the two are now counted apart. `mesh.py figures
  [<P###>] --coverage` sets each source's captioned figures and tables against its crops, and the displayed equations
  `equations` lists against the equation lines carded, and says plainly that neither list is complete. A source card
  accounts for what needs no card: `- figures_not_needed:: <which> — <why>`, `- equations_not_needed:: <which> — <why>`.
- **`mesh.py owed [<P###> ...]`** lays out what each source owes so that a reader or an agent can work one source
  from top to bottom inside its folder: each displayed equation on no card, with the command that crops it; each
  equation whose printed original has no crop, and each model card with no equation; each equation with symbols not
  linked, with the candidates; each captioned figure with no crop and table with neither a transcription nor a crop;
  each result that does not show its figure; each result read off a table that shows neither its transcription nor a
  crop. It writes nothing, and its last line gives the counts by kind and its own size in tokens. `--kind` keeps one
  kind.
- **The reader of displayed equations lists what shows mathematics, by a rule the tests hold it to.** It took a
  paper set whole in a font with a name for mathematics for 1,498 equations, and running heads, headings and
  reference lists with them: 1,869 candidates in the working vault, where a few hundred equations are printed. The
  page is now read as rows, measured from the baselines. A candidate carries an equation number at the end of its
  line ((3), [2a], (S4)), or shows a relation or operator sign, stands off from the paragraph (indented, or with
  white above and below) and is more than values stated (`n = 12; SD = 0.5`). The numerator, the denominator and the
  limits of one equation are one candidate with one crop box. A font counts as mathematical only where it sets less
  than a tenth of the document. Never a candidate: a running head or foot, a page number, a heading, a list of
  keywords or abbreviations, a table's cells, a caption, a figure's lettering, a line of a reference list. The second
  equation with a number the paper prints twice is named for its page too (`eq3p7`), and one with no number for its
  page (`eqp4a`). The working vault now has 200 candidates in 37 sources, and the first read of 110 PDFs takes about a
  quarter of a minute; `EQUATION_READER` is 2, so each PDF is read once more. `equations <P###> --why` lists what
  shows a sign and was passed over, with the reason.
- **A name of several letters is one symbol.** `BC50_i` was read as B, C and 50, and `RSS` as R, S and S, so the list
  asked for symbols that do not exist and a right line for the name was refused. A name a `symbol::` line gives is one
  symbol wherever it stands on the card; with no line, so is a run of capitals followed by digits, alone beside an
  equals sign or known to the vault as a concept, a word in roman type that is no function, and a word called as a
  function (`score(x)`). A line with an index (`BC50_i`) answers for the numbered members. `A^T` is a transpose and asks
  for no `T`.
- **`- tests_model:: [[<model card>]] — holds | fails | in part; <what was compared with what>`** on an observation or
  oddity card says which model the result tests, of any source (foundation test 2). `check` refuses a target that is
  missing, retired or no model or method card, and any other outcome. The model's card links back
  (`tested_by_result`); `mesh.py tests` shows the results under each model; and `calibrate` owes a judgement of the
  result to every theory and hypothesis that links the model in its own text, on the card as a whole where none of its
  lines is paired with the result, marked "tests a model this card rests on".
- **A model card says how the model was tested.** One with no `test_kind::` line is a kind of what a source owes
  (`owed --kind tests`), under the step `complete` for a new paper and in the debt line for the others.
- **`parameter::` is allowed on a method card** that carries `fitted_on::` or `test_kind::`, where the analysis is
  described only there; and **`equations_not_needed:: <why>` on a model card** says that the model is no relation (a
  structure, an alignment, an architecture), so no equation is owed on it.
- **A count and a printed number need no reading error.** `check` asked every value on a card read off a figure for a ±,
  and readers wrote `± 0` on counts. A whole number of things (`12 films`), one of so many (`24 of 25`), a value that
  ends ` (count)` and a number its note says is printed in the figure are not asked, and `± 0` is warned of.
- **`parameter:: <name> — free; <note>`** is accepted for a parameter named in words, as for a linked one: a derived model
  leaves its parameters as symbols.
- **A candidate that is not an equation is recorded once.** `mesh.py equations <P###> --not <n>[,<n> ...] "<why>"`
  writes `- not_equation:: p<page> <x0>,<y0>,<x1>,<y1> — <why>` on the source card from the candidate's number in the
  list. `owed` never asks for it again, says in each source's list how to record one, and counts those recorded in its
  last lines; `figures --coverage` counts them apart from the displayed equations. A box written by hand holds where it
  covers half the candidate, so a record outlives a change of the rule. `equations_not_needed` stays for an equation
  that needs no card and for the source that prints none.
- **A displayed equation is found on its card under the number the reader gave it.** A card anchored to the
  candidate's page that carries the same number under a letter of its own (S3 for the supplement's 3, which the paper
  prints as 3 a second time), in an equation line or in the name of its crop, holds the candidate; an equation line
  the reader numbered where the paper prints no number holds an unnumbered candidate on its page.
- **The PDF library's own messages** ("MuPDF error: …") no longer reach the output of `owed`, `health`, `sync` or
  `equations`. A PDF the library cannot read does not stop them: the source's worklist says so.
- **The pipeline has a step `complete` after `verify`**: owed while `owed <P###>` lists anything, so `ingest <P###>
  finish` refuses until the list is worked or accounted for. A source already finished, or integrated before the
  pipeline, is not reopened or demoted: what it owes is debt. `health` and `sync` say it in one line while anything is
  owed (`Completeness owed: <n> equations, <n> symbols, <n> figures, <n> off a figure not shown, <n> off a table not
  shown, <n> models with no test_kind line, in <n> sources`, the same counts as the last line of `owed`), and
  `completeness_ceiling` in `MESH.json`, unset by default and set only by the user, stops new papers over it, by the
  mechanism of `proposal_ceiling`. `owed --run [--budget <tokens>]` gives the order for a calibration run: the sources
  a theory or a hypothesis card links, then those with model cards, then the rest by how much they owe. `calibrate
  run` (2.3.14) has the debt as its stage 14, **Completeness owed**, before the report, which is now stage 15; the
  pipeline's steps run verify, complete, link, calibrate.
- **A condition the owner requires is another kind of what a source owes.** On the working vault 267 of 568 result,
  model and oddity cards that name a concept of one topic did not state the condition without which a theory cannot be
  checked against them, and nothing asked for it. `"requires"` in `MESH.json` is the owner's statement, as the spaces
  are: `{"condition": "<concept>", "with": ["<concept>", …], "on": [<evidence types>]}` (observation, model and oddity
  unless `on` says) asks every such card that names a concept of `with` for a `- when:: [[<condition>]] = …` line. A
  card it does not apply to carries `- not_applicable:: [[<condition>]] — <why>`. `owed <P###>` lists the cards that
  lack it, each with the concept that asks, its file and the passage to read; it holds back `ingest finish` through
  the step `complete`, and for sources already finished it is in the debt line and under the ceiling. `check` warns
  once a source, reports a `not_applicable` line with no reason, and gives an error for an entry that cannot be read
  or names a concept the vault does not hold. `owed --run` takes `--kind`, so a run can be given one kind of work.
- `equations` prints from the same reader that `owed` uses; a PDF is read for its displayed equations once on each
  computer and again only when it or that reader changes, not at an upgrade. `ingest <P###>` reads one source's PDF.
- `PRIORITIES.md`: principle 20, **no rule lives only in words** (every rule is a refusal, a gate or a counted and
  capped debt; the tool makes the worklist and checks what comes back, a reader or an agent judges), and foundation
  tests 13 to 15: equations reach the concepts; figures reach the concepts and extraction is complete; every rule is
  enforced. The skills (`brain-mesh-add-paper`, `brain-mesh-batch`, `brain-mesh-concept-scan`,
  `brain-mesh-housekeeping`) and `FORMATS.md` say the same.

Upgrading changes no card. The concept cards gain their sections at the first build; `check` then warns of every
equation with symbols not linked and every result that does not show its figure, which is the debt `owed` lays out.
## 2.3.14 (2026-12-24)

**Calibration: every conclusion kept in step with the evidence as the brain grows** (`PRIORITIES.md`, function 3, with parts
of functions 1, 2, 5 and 7). In the working vault the conclusions (theories, hypotheses, findings, tensions, contradictions,
gaps: a few hundred cards) were judged against the evidence when written and never again, while evidence cards kept arriving by
the thousand. The older reassessment paired a whole new paper with a whole conclusion by shared concepts and asked one decision
for each; its queue reached several hundred undecided and was abandoned. A conclusion that is not reassessed drifts from the
evidence, and a reassessment whose cost grows with the size of the brain is never done. So this release pairs by the quantity a
conclusion makes a statement about, has each pair judged once, reopens a pair only when one side changes, works the standing
out from the judgements, counts what is owed, and hands the reader of a new paper only the conclusions its results could bear
on. Three rules hold throughout: the tool shortlists and a reader judges (it never writes a verdict of its own); there is no
single score (a standing is shown as its judgements, and its word is a label worked out by one fixed rule); every judgement
says what it counts for (a reason, a reader, a date).

- **The line a conclusion states.** `- expects:: [[variable]][, …] [| [[condition]] = <value>; …] — for: <what a measurement
  shows if this holds>; against: <what it shows if it does not>`, on a theory, hypothesis, finding, tension, contradiction or
  gap, in either card format. `check` reports a line it cannot index as an error, and a theory or hypothesis line with no
  `against:` as a warning. A `predicts::` line of a theory or hypothesis that names its variable is read as one too, in a
  vault of either format; one that cannot be read, or whose variable or condition is no concept, is listed by `calibrate`
  (a format-1 `check` says nothing of a prediction line, as before).
- **Pairs, judgements, standing** (`mesh.py calibrate`). A pair is owed a judgement where an observation, model or oddity
  card names, on its own Codes lines, one of the line's variables and every condition concept of the line, and states no value
  that excludes the line's. A card that names a variable and leaves a condition unnamed is a possible pair: counted on a line
  of its own by `calibrate`, `health` and `sync`, listed by `calibrate pairs --possible`, never owed, never counted against
  the ceiling and never holding a paper back. A numeric condition is read as numbers on both sides (a number, a list, a
  range, a bound such as `2 or more`, or a mix of them, and `n` on a card for any number) and a card meets a line where
  the two overlap, so a card that says `1 and 3` is not taken to cover 2 and a line may say `2 or more`; a value that
  cannot be read keeps the pair, marked. The cards of a sealed run are paired with every line of the card their
  experiment tests. Every observation, model or oddity card a conclusion links in its own text is a pair of it whatever it
  names, listed first and marked "cited by the card itself", and owed where none of the card's own lines judges it (the sides
  of a tension or contradiction, the cards a gap arose from, and a swept line the card calls irrelevant are no citation).
  Where a card already cites evidence for or against itself, it has judged that pair itself, so every conclusion has a
  standing from the first build; a theory or hypothesis that says it explains a finding, or conflicts with it, takes the
  cards on that finding's `support::` line for it, or against it, as its own judgement "through K###". A card nothing has
  been judged against is not called untested: its standing says so and gives the card's own latest grade with its date. `calibrate judge` records a reader's verdict (`supports`, `contradicts`, `narrows`, `outside`, `unclear`) with
  its reason in `ledger/calibration.md`, one at a time or from a table that is refused whole if a row is faulty. A judged pair
  is reopened only when the line is reworded or the evidence card changes in what it reports (its title, prose, value,
  statistic, condition and space lines, a correction or a retraction); a retired evidence card's judgements leave the standing
  and are listed as withdrawn. Every move of a standing is logged in `ledger/calibration-moves.md`, and `calibrate moved` ends
  with the cards whose text a reader now revises: the tool changes no conclusion's text.
- **The state of the field and the brain's own results are kept apart.** Each judgement records whether its evidence is the
  literature's or the brain's own (an own-result source, the sealed run of an experiment, a card marked as the brain's
  reading). Standing is worked out twice and shown as two lines wherever it is shown (`calibrate standing`, `ask`, `show`,
  `zoom`, `theories`, the theory report): against the literature, and, only where one exists, with the brain's own results,
  naming the experiments. A result of the brain's own never moves the first line and is never one of its independent groups;
  on the second it counts as one group however many runs there are.
- **What is owed, and the new paper.** `calibrate` counts the conclusions with no line, the pairs never judged and reopened,
  the evidence withdrawn and the pairing's miss rate; `health` and every `sync` say so in one line, and `weekly` prints the
  report. `calibrate pairs` is the shortlist, the pairs that could most move a standing first, each with the line in full and
  the card's value, statistic and conditions, and its size in tokens. `calibrate digest <P###>` is what the reader of a new
  paper is handed: only the lines that paper's cards bear on. A reader in a batch leaves its judgements in
  `P###_calibration.md`, which `sync` takes in once. `calibrate sweep` shows, for the conclusions least recently swept, the
  evidence the pairing did not propose, their possible pairs first; the share of judgements found that way is the miss rate,
  printed with how many were on a possible pair, which is what the stricter pairing costs. `calibration_ceiling` in
  `MESH.json` is unset by default and then enforces nothing; where the owner sets it, no new paper is started over it.
- **Data against theory.** `calibrate data` starts from the evidence: each result beside every line of a theory or hypothesis
  it is paired with, and what the judgements on record make of it: it separates two rivals, every account predicts it, an
  account forbids it, no account bears on it, or it is not judged yet. `calibrate unexplained` lists the results no account is
  paired with, by space and variable, with the contradictions and tensions nothing works on; `calibrate report` says what the
  data did to the theories since the last run.
- **The calibration run** (`calibrate run`) prints the worklist in the order of the stages `PRIORITIES.md` gives, with a
  budget in tokens that cuts it and counts the rest as owed; `--close` records the run in `ledger/calibration-runs.md`. The
  stages this version does not build are named as such.
- **Experiments.** After `experiment run` seals a run, its cards are judged through the digest. `calibrate untested` lists
  the lines of theories and hypotheses nothing has tested, with the held data that could; `experiment new <T###|H###>
  --expects <n>` drafts a proposed experiment from one, and registers and runs nothing. Two repairs: `experiment new`
  suggests only the data and code linked from the cards the hypothesis cites or from their sources, and `experiment run`
  takes the one text file of a run folder that is neither code nor a data table, or lists the files.
- **Theories and hypotheses carry their mathematics.** A `## Mathematical statement` section with a numbered equation
  (printed in a named source, or formalised by the reader), a `Symbols:` list with units and a `Parameters:` list; `check`
  warns that a card states no mathematics, `health` counts it, and a line may end `; from E<n>`.
- **Joined to the ingest pipeline of 2.3.12.** `ingest` has one more step, calibrate, after link: it is owed while a
  paper's results have pairs with a conclusion's line that nobody has judged (what `calibrate digest <P###>` lists),
  and it holds `ingest <P###> finish` back for a paper first read on or after this release's date (`calibrate_from` in
  `MESH.json` may move the date earlier, never later). For an earlier paper the step shows as passed and its pairs
  stay in what calibration owes. The pairing is worked out once a run and shared, so `ingest` is no slower. A
  `- corrected::` line on an evidence card is a change in what the card reports, and reopens that card's judgements.
- **The plan survives an upgrade.** The `CLAUDE.md` that `upgrade` writes tells every session to read and update the vault's
  `PLAN.md`, and `health` and `sync` say when the plan has not been updated for more than a week of work on the cards.

## 2.3.13 (2026-12-24)

- **`anchor P012 --si --add <files...>`** adds supplementary files that arrive after a source's supplement was anchored.
  Until now a second `anchor --si` stopped at the existing `P012_SI_text.md`, data files included, and the only way past
  it, `--force`, re-anchors text that cards already cite. With `--add`, data files, spreadsheets and code are stored and
  sealed as `P012_SI-<name>.<ext>` as on the first anchoring, and a supplementary PDF's pages are appended to
  `P012_SI.pdf`, its paragraphs appended to `P012_SI_text.md` with page numbers and `^s` ids counting on from the last.
  Every id and page a card cites stays where it was; the header records which pages came from which file and when. The
  appended PDF is sealed again, and `build` marks it again because its size changed. It refuses a data file whose name is
  already stored, a source with no supplement yet (plain `--si` does that), and a text and PDF whose page counts disagree.
- The refusal of a second plain `--si` now names `--si --add`. Anchoring a new source or supplement is unchanged: the
  paragraph numbering is shared with `--add` through one helper, and gives byte-identical text.
- **Skills:** `brain-mesh-add-paper` (step 0) and FORMATS describe adding a late supplement.

## 2.3.12 (2026-12-23)

**`ingest`: one route from a PDF to an integrated paper, with a gate at every step.** On the working vault a batch of 18
papers and the supplements of 16 more (about 2,100 cards) were set `integrated` with every build run under
`BRAIN_MESH_NO_MARK`: no card had been drawn on its PDF, so no reader had seen one on its passage and no wrong `loc`
had been caught; only 2 of the 18 had an independent reader; 422 parallel results with other papers were left
undecided (0.22 a card, against 0.05 on the papers before); 23 cards lacked the works their passages cite; 13
concept-scan decisions and 9 decisions on synthesis cards were owed; about 290 cited works were left unindexed. Every one
of these was a step the method asked for and the session skipped, and nothing in the tooling noticed. Now:

- `ingest P###` prints the gate of each step, computed from the vault: gather, references, extract, draw, verify,
  link, integrate, close, clean. `ingest P### next` runs the mechanical steps the paper owes (`cite --update`, `mark`,
  `handover --apply`; `BRAIN_MESH_NO_MARK` does not apply to it), checks the paper again in about half a minute (its
  own cards in full, and the two vault-wide passes whose lines can name it) and names the next step that needs
  reading, with what to do. `ingest P### --lines` prints every check line the paper owes; `ingest` alone lists the
  papers not finished and the first step each owes.
- Only `ingest P### finish` sets a paper `integrated`, writing `- finished::` with how its cards were drawn, and it
  refuses while any gate is owed. The clean gate holds back on every check line about the paper except a proposed
  concept (the user's decision) and the notes that state what the paper did (a model tested on its fitting data).
- `check` gives an error for a paper (paper, preprint, thesis, report) set integrated by hand, unless it was first
  passed before this release; and for any integrated paper with cards never drawn on its PDF, where PyMuPDF is
  installed (a warning where it is not). `build` and `sync` therefore stop on both.
- `brain-mesh-add-paper` opens with the pipeline and closes with `ingest P### finish`; `brain-mesh-batch` drives its
  merge with it and gives every paper a verifying agent, not only the high-priority ones.

Three gates that no reader could clear truthfully, found by the verifying readers of the same batch, no longer stand:

- A claims card was asked to link an observation or model of its source even when the source reports none (a review,
  a Preview): the request now stands only when the source has one.
- `check` found a value only when the passage gives it in digits, so a count the paper writes as a word ("three
  studies") could never be found; number words now count.
- `mark` put a figure or table label on the first match on the page, which could be inside "Supplementary Figure 2"
  or an in-text mention: it now goes on the caption, a block that opens with the label, and never inside a longer label.

A correction now reaches the lines that repeat it. The readers corrected 114 cards; 90 hub and synthesis cards linked
them and 19 of those still said the old, wrong thing (a direction, a scope, a number), with nothing to say so. A card
a reader changes gets `- corrected:: <date> — <what changed>`; a hub or synthesis card whose prose links it and was
last updated before that date is listed by `check`, and holds the paper's integrate gate in `ingest`, until the
correction is carried or the line confirmed and the card's `updated:` date set.

Two faults found on the same run are mended:

- A paper first read before 2.3.12 is not asked for `ingest finish`, so a batch read by hand in the days before the
  release escaped every gate. A vault now sets `ingest_from` in `MESH.json` to hold such a batch: a date earlier than
  the release brings every source first read since then under the gates, and a later date is ignored.
- `cite --update` matched an entry to the card holding its number. When a checked list had been renumbered and the
  run forced, cards were rewritten one entry along: on one paper 8 cards took the next work, 4 carried two works and
  4 works were left with no card. An entry now finds its card by the paragraphs that cite it (`cited_at`, which a
  renumbering does not move) when exactly one card is cited there, and only then by number; the citation's line
  under its old number is replaced.
- `cite --update` rewrote a reference card cited only by the paper from its checked list entry and dropped every
  identifier the entry lacked: 217 PMID, DOI and URL lines on 201 cards were lost on one run. An identifier the entry
  lacks now stays, unless the entry is plainly another work (a different DOI, or another volume and first page).
- `sync` pulled with `--rebase`, which replays every local commit under a merge commit made by hand (two sessions'
  work joined) and throws its resolution away: on the working vault it began replaying 27 commits. A local history
  holding a merge commit is now merged with GitHub's (`pull --no-rebase`), never rebased.
## 2.3.11 (2026-12-23)

**The owner's principles for theories, hypotheses and experiments, and five more functions.** `skills/brain-mesh/PRIORITIES.md`
now opens by saying that all work on a brain aligns with it and is optimised against it: before a piece of work is proposed or
done, the session says which function it serves, and work that serves none is not done. It carries nineteen principles the owner
set: theories from the literature are never deleted and stand as the benchmark; the brain's own hypotheses, accounts and
experiments are kept apart from them; the reading queue is driven first by theories, hypotheses and experiments; consistency is
checked between theories and data, between theories, and between models; the best account explains more findings across more
spaces on fewer and sounder assumptions; predictions must explain data not used to build the account; explanatory power is
counted, not described; assumptions are exposed and tracked; incompatibility between accounts is tracked. Functions 1 and 2 say
what follows for a theory card (one card for each account a measurement could tell apart, integrating every source that states,
tests or disputes it, with its mathematics and its premises) and for a hypothesis (what it adds to the theory corpus, counted).
Five functions are new: (4) measure explanatory power by counts, and for a mathematical model by its error on data it was not fitted to, never added into one score; (5) keep the corpus
consistent, by logic, by structure and by number, and check data against theory whenever new data arrives (which accounts
predicted each new result, which forbid it, which are silent, and what no account explains); (6) read what the theory corpus needs; (7) carry every prediction to an
experiment; (8) carry what beats the benchmark to a new paper. A theory shows two standings, against the literature and
with the brain's own results, never mixed. An account has a plan of several experiments, each with a role (confirm,
refute, discriminate, replicate, control and others); an experiment is checked for earlier runs, in the brain and outside it,
and judged for novelty before it is defined and before it is sealed. A section says where the spaces fit: every account has a
place in them and the grid is the map of the theory corpus. Function 3 gains the calibration run, stage by stage. A section of foundation tests says what
is measured on a vault before a function is built on it; the first, on the working vault, showed that evidence must be matched
to a theory by its cell in the grid of spaces and not only by the quantity predicted. A last section lists the cards and lines these need, for theory, premise,
hypothesis, own account, experiment and ten other kinds of card. **No tooling changes:** everything new is marked designed or
tried by hand, with the figures from a first trial on twenty sources.

## 2.3.10 (2026-12-23)

**The priority functions of discovery, written down.** `skills/brain-mesh/PRIORITIES.md` is new: the functions a brain must be
able to perform, in the vault owner's order, each with what it must do, when it counts as achieved, and what is built and what
is not. It adds no machinery: it rests on the version 2 programme (1.51.0 to 2.0.2) and restates its principle in one place: a
theory and a hypothesis are contingent on the data; each prediction is set against observations and given a reader's verdict
(supported, contradicted, outside scope, cannot tell); a verdict reopens when a new source bears on it; a theory the verdicts
turn against is revised as a new card. The first three functions: (1) extract the theories the field holds, from experimental
papers and from modelling studies, and say how each stands against the evidence; (2) propose new hypotheses held to the same
standard as predictions made from evidence, with foresight tested forwards; (3) keep every conclusion calibrated against the
evidence as the brain grows, at a cost that grows with each paper and not with the brain. No command changes. The list and its order are the
owner's statements; the map (`brain-mesh` SKILL.md) points to the file, and every change to the method says which function it
serves.

## 2.3.9 (2026-12-23)

**`interlink` lists the matches worth a reader's time, and `relations` shows the words that matter.** On the first run of
2.3.8 on the working vault, of about 580 concepts, readers went through all 1,904 likely mentions, took 691 and refused 1,213:

| rule | taken | refused |
|---|---|---|
| an inflected form of the name | 178 | 50 |
| the name's words in another order | 49 | 43 |
| the name without a word that is a general qualifier of the field (it stands in the names of many concepts) | about 180 | about 30 |
| the name without a word that tells the concept from others | about 10 | about 250 |
| a single ordinary word left from a longer name | about 150 | about 800 |

- **Two bands.** `interlink` shows, and `health` and `weekly` count, only the matches worth reading. The rest is a low band,
  shown by `interlink --all` with the reason for each. A match goes there when a word is left out that is no general
  qualifier of the vault (one in the names of at least 1.5 % of the concepts, and of eight); when a single word is all that
  is matched of a longer name and it stands on more than 5 % of the concept cards (and on more than eight); when the words are
  part of a citation; when the concept has low priority; or when the words run across two phrases or are a number or a small
  word with one other. Replayed on those judgements, the default list holds a third of the matches; about two in three of
  them had been taken, and one in five in the low band.
- `interlink yes` and `no` take the numbers of both bands; `yes all` takes only the default list. The scores follow the table.
- **What was judged stands, and numbers stay.** A refusal or a number holds for the concept in that sentence, also where the
  words marked have become one more or one fewer.
- **`relations` prints the fact around the mention.** It printed the first 200 characters, and the words that name the other
  concept were often cut off. It now prints a window around them, marked `==like this==`.
- **A card counts for a pair only by its own lines.** The cards a fact links were listed and counted for the pair without a
  look at what they name, so some carried one of the two concepts only in a generated back-link. Such a card is now
  neither counted nor listed; beside the fact that links it, it reads "not naming both".
- **The basis of a proposed relation is spelled out** in the help and the skills: `tested` only where the cited work set the
  cause and measured the outcome; groups compared, a regression, a reanalysis or a fitted model is `correlational`; a
  simulation is `tested: in simulation only, …`; a claim not tested is `proposed`. `broader` and `part_of` need every member
  to fit by the definitions.

## 2.3.8 (2026-12-23)

**Concepts are linked where a concept card's text names them, and the relations nobody has stated are one maintained list.**
Parent links are kept because `adopt` refuses a concept without one. Nothing asked for the rest, so it drifted: on the working
vault one definition in twenty linked another concept, the facts named others some 2,250 times without a link, and of the
pairs of concepts the cards name together heavily about one in six was related. The miners that chain effects read only
stated `affects::` lines, so what stood in prose alone was invisible to them.

- **`build` links every sure mention** in the hand-kept text of concept cards, the first in each section, keeping the words
  as written: `[[<concept>|<words>]]`. Sure means the words are a name of exactly one concept across case, hyphen, plural and
  spelling; the longest name wins, an acronym matches only in its case, and a name of two concepts is never linked.
- **`interlink`** lists the likely mentions (another order, an inflected form, a word more or fewer, a misspelling) with the
  sentence, the reason and a score. A reader answers by number: `yes [--alias]` or `no`, kept in `ledger/interlink.md`.
- **A mention link is not a relation.** It counts in no list of stated relations and no miner reads it. On the concept named,
  all of them are one back-link line, `named_in_text_of`.
- **`relations`** is the numbered list (`ledger/relations.md`) of pairs of concepts that a fact on a card joins, or three
  observation cards of two sources, and no card relates, placed in spaces or not. It is ranked by how far above chance the
  cards name the two together, times the sources. By raw counts the head of a real list was all settings, the conditions
  that every card names; so settings, techniques no fact joins to their subject and pairs under `relations_min_lift` (2, in
  `MESH.json`) are left out, counted, and shown by `relations --all`. A session proposes from the fact and the
  cards (`suggest`); the user accepts by number, and only then is a card written (`accept`), or the pair recorded as
  unrelated. `accept` leaves a proposal the list has not shown since it was made. `spaces relations` shares the judged record,
  and a judged pair no longer has to sit in spaces.
- **Kept up:** `health`, `sync`, `weekly` and `structures --weekly` report the likely mentions, the pairs with no proposal and
  the proposals waiting. No ceiling stops new papers for them: a relation is optional knowledge, and a ceiling would hold up
  reading for it.
- `spaces relations judge --dry-run` no longer writes; `merge` unlinks a concept card's mention of itself.

## 2.3.7 (2026-12-22)

**The typed form of `space_geometry::`, and a bound the tool checks.** Two blind readers agreed on the free form of 2.3.0 on
about a third of statements, and on a typed form on 17 of 18 cards and on all 7 facts stated for a whole paper. The typed form
is now the form of the line. It is no longer under trial and stays optional: no card owes one.

- **The form:** `<space>[ / <level>] — <property> = <value>; estimator <estimator>; over <number> <items>[ x <number>
  <units>]`, at most one a card, on observation, model and oddity cards that give a number or the outcome of a formal test.
  The property is `dimension`, `shape`, `sparseness` or `clustering`, the first of these that applies; each has its own kind
  of value and its own list of estimators. FORMATS.md and `brain-mesh-add-paper` define them.
- **`check`** (where the vault declares spaces) holds the line to that form. A line of the older form is a warning, "older
  form of space_geometry::", so a vault that holds such lines still passes; so is a second line on a card.
- **The bound:** `check` warns of a dimension larger than its data can hold, the smaller of the items less one and the units:
  "dimension 5 over 4 items x 30 units cannot exceed 3".
- **`spaces geometry`** begins with a table of spaces by property and the range of dimensions, then gives each line with its
  value, estimator, counts and source, and flags those over the bound. **`spaces grid`** counts the typed lines of each space
  by property.
- **The number on a typed line is one the card or the paper prints; nothing is computed.** FORMATS.md and
  `brain-mesh-add-paper` say so for `space_map::` and `space_geometry::`: two reported values are written `difference =
  <control value> to <changed value>`, `fold change` only where the source prints it, and a percentage stays a percentage.
  The value of `sparseness` and `clustering` may be a number, a percentage or a range of either, with `<`, `>`, `≤`, `≥` or
  `about` before it; that of `dimension` the same without the percentage.
- `method` in place of `estimator` is still read, with the warning for the older form.
- `parameter::` stays under trial.

## 2.3.6 (2026-12-22)

- Back-links from a concept hub to a cited work no longer read `key_reference_for`. The hub's generated lists hold every work cited in a paragraph where one of the concept's cards is anchored, and every work whose indexed abstract names the concept, so a methods paper came out as a "key reference" for whatever concept the citing passage was filed under. The link now reads `cited_beside_cards_of` or `abstract_names`; `build` rewrites the old lines.

## 2.3.5 (2026-12-22)

- `literature judge --from` reads a verdict the reader qualified: `supports (the premise only)`, `answers (in part; 2003)`, `third result: a capacity in between`, `sides with P001-004 (weak)`, `near miss (same topic only)`. The qualifier is kept at the head of the note. On a first import of real reports, two fifths of the rows had been refused for such wording. Loose words after a verdict with no bracket, colon, comma, semicolon or dash are still refused.

## 2.3.4 (2026-12-22)

**Discovery-driven capture: reading is ranked by what it would change, and can be focused on named cards.** The reading
queue was fed by citations, and the verdicts of readers who judged abstracts against the synthesis cards ended in reports.
The tool now keeps the verdicts and ranks the unread works by them.

- **`literature judge`** records what a reader judged a work's abstract to say about a synthesis card, one verdict or a
  report table (`--from`), in `ledger/literature-verdicts.md`: supports, contradicts, narrows, answers, same topic only, and
  on a contradiction card sides with a card, scope or third result. A work without a reference card is kept by its DOI.
- **`capture [<card id> ...] [--kind ...]`** ranks the works not yet held by verdict, card priority and independence, over
  every card or only those named; `--apply` queues the top works with the reason. `capture plan <card id>` gives what would
  move a card, its ready queries and the state of the three pools (cited, citing, the open literature); `capture status`
  gives the pools for every open card. Weights: `capture_weights` in `MESH.json`.
- **`literature record`** writes a card's `literature_checked::` line from the verdicts.
- **`sync` and `health`** end with the number of unread works that contradict or answer a card, while there are any.
- **Skills:** the new `brain-mesh-capture` describes the loop; `brain-mesh-batch` and `brain-mesh-add-paper` take the next
  papers from the top of `capture` unless the user names them.

## 2.3.3 (2026-12-22)

**The literature list for a card ranks by wording as well as concepts, and the full read becomes the standard check.** In a
test on a working vault, two readers judged 316 pairs of a synthesis card and an indexed work as bearing. The rule of shared
concepts held 0.44 of them; wording and concepts together held 0.80 in the top 125 works (0.65 in the top 60, 0.89 in the
top 250).

- **`literature --against <card>`** ranks every indexed work by the card's own words against the work's title, claims and
  abstract (BM25), added to the rarity-weighted shared concepts, each divided by its largest value for that card. It shows
  the first 125: `literature_against_top` in `MESH.json`, `--top <n>` or `--all` changes that. It opens by saying that the
  list is ranked and not complete. A work no longer has to share a concept to be listed, and the cut at 40 works is gone.
- **`literature --against`** with no card keeps its counts by shared concepts, and says that they link under half of the
  bearing works.
- **`literature --batch --out <dir> [--since <date>] [--size <n>]`** writes the indexed works' titles and claims as batch
  files in a folder outside the vault, for a full read. Works whose claims say no abstract was found are left out and counted.
- **Skills:** `brain-mesh-citation-index` (7a, 7d) makes the full read the check to run each time works are indexed;
  `brain-mesh-gaps` checks a gap by the full read or the ranked list, never by the concept count alone.

## 2.3.2 (2026-12-22)

**The typed form of `space_map::`.** Two readers agreed on the free form of 2.3.0 on 0.56 to 0.78 of statements, and on a
typed form on 0.85. The typed form is now the form of the line. It stays optional: no card owes one.

- **The form:** `<space>[ / <level>] -> <space>[ / <level>] — <kind>; <statistic> = <value>; over <number> <items> | over not
  stated; <what was related>`, at most one a card, on observation, model and oddity cards that report a statistic. The kind
  is one of `decodes`, `preserves distances`, `correlates`, `manipulates` and `none found`. FORMATS.md and
  `brain-mesh-add-paper` define them.
- **`check`** (where the vault declares spaces) holds the line to that form: an error for another kind, no statistic with a
  value, no `over` clause or an undeclared space or level. A line of the older form is a warning, "older form of
  space_map::", with the typed kind it most likely is, so a vault that holds such lines still passes; more than one line
  on a card is a warning.
- **`spaces map`** begins with a table of pairs by kind, then gives each pair's lines by kind with statistic, value, number
  of items and source. Lines of the older form stand under their mapped kind, marked. **`spaces grid`** counts the measured
  relations beside mentions by kind, and lists those between two levels of one space.

## 2.3.1 (2026-12-22)

- **`spaces measured`:** what has been measured in each space, from the cards' `measured_in::` lines, beside the cards that
  only touch it, with the sources and the count at each level. `spaces measured <space> [<level>] [--limit N]` lists the
  measuring cards by source, each with its quantity; `spaces measured --unmeasured` lists the levels at which no card
  measures anything, the spaces in which none does, and the spaces that ten or more cards touch and fewer than a quarter
  of those measure in. `spaces` gains the column "cards measuring in it" once any card carries the line, and `health`
  gives the observation and model cards without one as information.
- **`answer ... outside <DOI>` takes any DOI,** those with brackets, semicolons, colons or angle brackets included, and a
  gap's standing prints it whole.
- **`answer <card> undo by <card> | outside <DOI> | open`** takes that one line off and nothing else; it refuses where there
  is no such line, and honours `--dry-run` and a read-only session. To reword a line, undo it, then answer again.

## 2.3.0 (2026-12-22)

**Lines recorded at reading time.** Facts that come from the paper and cannot be recovered later without reading it
again. Two-reader tests settled which lines two people write alike.

- **Seven lines, for every new paper:** `n::` (what a value was counted over), `panel::` (the paper's stimulus or sample
  sets), `fitted_on::`, `tested_on::`, `test_kind::` (independent data, held-out part, cross-validated, same data, not
  tested), `tested::` (on assumption cards) and, where the vault declares spaces, `measured_in::`. A malformed or misplaced
  line is an error; a missing one means "not stated". The definitions are in `brain-mesh-add-paper` and FORMATS.md: one
  count a card, of the independent unit; one panel line a set, on its first method card, without concentration; two
  `test_kind::` lines where a model was tested in two ways; one space, that of the quantity measured, as the vault
  defines its spaces.
- **Three kept optional, under trial:** `parameter::` under the paper's own name (fitted, fixed or assumed),
  `space_map::` and `space_geometry::`. Two readers did not yet agree on them reliably. `check` holds them to their forms;
  no skill asks for them and `health` does not count them. The registry of card lines marks them with a `trial` field.
- **`health`** counts the models, assumptions and measurements without a line, and gives the cards with a value and no
  `n::`, and the method cards with a `panel::`, as information.
- **Fitted and tested.** `fitted_on::` and `tested_on::` may sit on a method card and may name the data in words. `check`
  warns "not an independent test" by `test_kind::` (same data; not tested), no longer because one data set is in both
  lines, and counts the models that do not say how they were tested; a `tested_on::` line of the older form (held out,
  cross-validated, the fitting data) still speaks for itself where there is no `test_kind::`.
- **`input::` and `output::` stay valid and are owed by nobody:** `check`, `routes --readiness`, `migrate propose` and the
  skills no longer ask for them, since two independent readers agreed on them less than half the time.
- **Commands:** `tests [P###|concept]`; `pool <variable>`, which says beside each value whether it has an `n::` and names
  what it leaves out (retired cards, values that link no concept, lines it cannot read); `spaces map [A B]` and
  `spaces geometry [space]`, which say that their lines are optional; `spaces grid` sets each pair's measured relations
  beside the cards that merely name both. No signal miner (`routes`, `discover`, `gaps`) reads the new lines. The demo
  vault shows each, with a new model card (P003-040).

## 2.2.0 (2026-12-21)

Discovery that names questions and checks what is known. Blind trials of 2.1.0 on a working vault found that a third of
the "gaps" the tool put forward were housekeeping, not questions; that gap cards stayed open after their own search log
named an answer; and that at most one proposal in ten survived an independent challenge as new.

- **Questions, not housekeeping (Part A).** A concept that cards use mostly as the variable of a `when::` condition is a
  condition variable: above `condition_share` in MESH.json (0.6 unless the owner sets it), needs built on it ("one
  account for <condition>", its definition, pooling its values) are left out of `routes`, `discover`, zoom's heat,
  the grid's unmapped pairs and the ranked list; `concept` and `facts` say a concept is one, and `routes --why <key>`
  says why a need was left out. A need that asks for a definition or pools values in mixed units is housekeeping:
  `health` lists it under **Housekeeping needs**, and no gap or discovery list carries it. `gaps --ranked [n]` prints
  one ordered list across gap cards, routes, the grid's unmapped pairs and `beyond`, each row a question saying where
  it came from, with the same need merged into one row. `beyond terms` takes an acronym that is the initials or an alias
  of a concept as that concept; `beyond pointers` leaves out a paragraph that already has cards and reference-list lines.
- **A gap says where it stands (Part B).** New lines on gap and question cards: `answered_by:: [[card]] — what it
  answers`, `answered_outside:: <DOI> — what the paper reports`, `still_open:: <what no card and no paper answers>`,
  written by `answer <G###|card> by <card> | outside <DOI> "<sentence>" | open "<text>"` (`--dry-run` prints the line).
  A gap answered by a card or a paper with nothing still open is not listed as open by `gaps`, `gaps --ranked` or the
  routes. `gaps` and `gaps --ranked` show each gap's standing and flag **an answer is waiting to be read** where the
  gap's own Search log, the outside ledger or the reading queue names a work as answering it. `outside <key>` works for
  every key the ranked list prints (gap cards, route needs, grid pairs, passages beyond).
- **Known, partly known, not known (Part C).** `grep "<words or /regex/>" [--abstracts] [--sources] [--in <P###|concept>]`
  searches the cards' own statements (title, statement, value and when lines; never generated blocks or back-links),
  grouped by source with the matching line; `--abstracts` the abstracts on file on reference cards, `--sources` the
  summaries of papers known and not read, each as its own class. `quote <card> "<text>"` says whether the text is on the
  card word for word, else prints the nearest sentence. `stated "<one sentence>"` prints the evidence cards that share
  the statement's key terms, the findings, tensions, hypotheses, gaps and experiments already aimed at it ("E### already
  tests this"), the abstracts on file that bear on it, and ends `No card states this` or `Cards state this or part of
  it: read them before calling it new`. `ask` ends with `No evidence card names <terms>`, `Cited but not read: R####, …
  (abstract on file)` with the abstracts that bear on the question, the summaries of papers known and not read, and
  `Look outside: <ready queries>` when the brain does not hold the answer. The rule is in `brain-mesh-access` under
  **Known, partly known, not known**.
- **Nothing reaches the owner as new without a challenge (Part D).** `challenge packet <ids …>` prints, for seeds,
  hypotheses, gaps or experiments, only each one's statement and proposed test, numbered: what a second reader gets;
  `challenge packet --from <file.jsonl>` does the same for statements kept in a file. `challenge record <id>
  new|partly|known-in-vault|known-in-literature|ill-posed "<what decides it>" --by <who> [--found …] [--test
  sound|unsound "<why>"]` writes the new lines `challenged::` and `test_judged::`. `routes`, `gaps --ranked` and the
  frontier report say `challenged: <verdict>` or `not yet challenged` on each proposal and list the unchallenged apart.
  `brain-mesh-discover` gains **The challenge**; the experiment and gaps skills point to it.
- **Can the test run on the data? (Part E).** A data-set card says what its data hold, read from the deposit's own
  documentation: `holds:: <property> = <value> — <where documented>`, for `units`, `conditions`, `repeats`, `matched`,
  `value`, `selection` and `access`; `dataset holds` lists the properties and `dataset holds D###` what a card states
  and what it does not state yet. A hypothesis, seed or experiment says what its test needs of a data set
  (`needs_of_data:: [[D###]] — <needs>`), and `dataset fits <id>` says, per need, met, not met or not stated.
  `experiment register` refuses an experiment that analyses a data set until it carries `values_checked::` or every
  data-set card it uses has a `holds:: value = …` line. `routes` asks what else a data set could answer only of one
  that states what it holds; `health` lists, with the count, the data-set cards that state nothing. The add-paper
  skill tells the extractor to write the lines when it cards a data set. The demo vault gains its data set, D050.
- **The outside check is the default step (Part F).** `outside <key>` prints three to five ready queries, two or three
  key terms each and most specific first (a literature index joins terms with AND; a sentence finds nothing), the
  abstracts on file that bear on the need with how many more there are (`--more` prints them), and says when the same
  need was checked before under another key. `brain-mesh` SKILL.md gains **Checking outside the brain: read the
  abstract**: abstracts on file, then works the brain cites, then the literature online; read the abstract before
  relying on a paper; each outside statement marked `found: <DOI>` or `from memory, not verified`.
- **Read-only sessions (Part G).** `BRAIN_MESH_READ_ONLY=1` makes every writing command refuse with one line that names
  its `--dry-run` where it has one; a reading command that would refresh a ledger leaves it alone and says so. `help`
  ends with each command marked as reading, writing, or writing only with a given subcommand. Every recording command
  (`outside add`, `queue add`, `propose`, `answer`, `challenge record`, `contradictions propose|confirm`, `experiment
  new`, `pilot seal|score`) takes `--dry-run` and prints exactly the line or card it would write: the tool's one writer
  prints instead of writing, and a later step of the same command reads back what it would have written. The access
  skill says how a read-only session works.
- **Small repairs to finding contradictions (Part H).** `contradictions cited P###` prints each "beside" list once,
  not once per citing card, and shows the abstract on file of a cited work the vault does not hold. `contradictions
  propose` checks for a duplicate per claim (the same two cards, or the same card and work), takes `--found <DOI>` for
  an outside source read (the new line `found_outside::`) and warns when a side is the vault's own reading. `contradictions
  review [V### …]` takes the proposals to show; `contradictions confirm` says only "recorded" until the reader has
  nothing left to grade, then shows where every reading of theirs stands. `contradictions pass start` refuses a
  "claims" pass over a source with no claims card. `show <card> --plain` prints the card's own statement and Codes;
  `facts <concept> --limit n`.
- **The ranked list of gaps holds only questions the vault itself states (Part I).** `gaps --ranked` lists gap cards;
  open questions papers state (two or more independent groups first, near-duplicates merged); oddities ("Why: …");
  confirmed conflicts ("Which holds: … or …?"); assumptions much rests on that nothing tests ("Does it hold that …?");
  and findings resting on one independent group, each in the card's own words with its key, origin, standing and
  challenge state. A question or oddity another card answers is left out. Route signals, unification and pooling, the
  grid's unmapped pairs and beyond's pointers and terms are prompts and reading leads, not gaps: the list ends with one
  line counting them and naming the commands that list them. The "What measurement or analysis would settle this"
  wrapper is gone. The gaps and beyond skills say so.
- **Relevance (Part J).** `stated` weights each key word by its rarity across the vault's cards (words of method and
  reporting never count) and a named concept as a strong term; a card, an "already aimed at it" card or an abstract is
  listed only when it shares two rare words, or one and a concept, ranked by the summed weight; the abstract count is
  of those above that threshold, the best six shown. `ask` drops the same generic words. `outside <key>` builds its
  ready queries from the need's own words (rarest terms and named things, unquoted unless a phrase is an alias the
  vault records), plus the first author with one key term where the need has a source.
- **The stated questions ranked by how likely they are still open (Part K).** In `gaps --ranked` the question and
  oddity rows come after the gap cards in this order: those two or more independent groups state; single questions
  before compound ones and before titles that are not questions (a simple "The authors propose …" becomes "Has … been
  done?"); the newest stating source first; the most evidence around them; and no more than two rows of one source
  among the first twenty. Each row says what later work in the vault there is on it (`later in the vault: n cards from
  n later sources, nearest …`, or `nothing later in the vault touches this`) and the later abstracts on file. `health`
  names the question cards that hold several questions, for splitting.
- **An oddity the reader caught in the reporting is a check on the paper, not a gap (Part L).** An oddity card with
  `origin:: claude` or a `flag::` line is left out of `gaps --ranked`, counted in its closing line, and listed by
  `health` under **Reporting inconsistencies the reader caught**. The oddity rows that remain read "What explains this:
  …?".
- **An oddity card says which kind it is (Part M).** New line `oddity_kind:: unexplained | reporting` on oddity cards.
  `gaps --ranked` takes an oddity only when it says `unexplained`; one marked `reporting`, or with `origin:: claude` or a
  `flag::` line and no kind, is a reporting inconsistency; one with neither is "not yet sorted", counted in the closing
  line and listed by `health`. `check` warns of an oddity card without the line once any oddity card in the vault has
  it. The demo vault shows one of each (P001-006 unexplained, P002-041 reporting).
- **Tests changed on purpose.** Older tests that expected the miners to put forward a definition, a pool in mixed
  units or one account of a condition variable now look for them in `health` or check they are left out; two passes
  over a source with no claims card no longer name claims; the misreport test reads the outcome after the reader's
  last reading. The comparisons of a format-1 vault with older releases strip the demo's 2.2.0 lines and health
  sections first; scenario 9 records that its values were read before registering; in a format-2 vault the
  constraints miner, which keeps unconvertible units apart, still raises its pools.

## 2.1.0 (2026-12-20)

How conflicts between sources are found, graded, confirmed and counted. A trial on a working vault of about a hundred papers showed the register could not be trusted as it stood: a strict reader upheld only about a third of its contradictions, four in ten differed only by a condition and a quarter did not disagree at all, because readers had no shared definition. With one definition and a second, blind reader, a third reader upheld nine in ten of what two readers agreed. Two independent passes over the same papers found mostly different conflicts (about a quarter in common), so the register is far from complete. Comparing coded numbers raised several hundred candidates of which about one was real; conflicts were found where one paper sets out to test, correct or criticise another.

- **One definition and a three-way grade.** A possible contradiction is a **conflict** (as stated, the cards cannot both hold), a **scope difference** (a named condition differs and both hold: a lead on what moderates the result) or **none**. The definition is written once in `brain-mesh` SKILL.md, referred to from every skill that touches contradictions, and opens the register's generated part with the line that only what a second reader confirmed is counted. An older register's hand-kept opening paragraph is left as it is; `upgrade` notes that it predates the three-way grade. A contradiction card gains `- grade::` and, for a scope difference, `- condition:: [[<concept>]] — <what differs>` (plain words where the vault has no concept; `check` notes it as a concept worth proposing). `kind::` becomes optional detail.
- **Proposed, then confirmed by a second reader.** `contradictions propose <card> <card> --grade conflict|scope [--condition "..."] "<the clash>" [--by <who>] [--pass C###]` records a proposal (`- proposed::`); `contradictions add` does the same. `contradictions review [P###|<concept>] [--top n]` is the second reader's worklist, oldest first: each side whole (its source and year, its full statement up to 1,500 characters, every value, statistic, null and condition line), then the conditions on which the sides differ and those only one side states, as a prompt for a possible scope difference, and nothing of the proposer's grade, reasoning or title. `contradictions confirm <V###> conflict|scope|none "<what decides it>" [--condition "..."] [--by <who>]` records a reading (`- confirmed::`): the same grade confirms it; any other grade (conflict against scope, conflict or scope against none) leaves it disputed until a further reading settles it by majority; only when two readers grade it none is the card retired (never deleted) and the pair written under **Not contradictions**, so it is not proposed again. A proposal whose sides are all one source's gets a second reading like any other, in its own group of `review`. A reader may not confirm their own proposal. A `contradicts::` link with no card yet is a proposal too, listed by `review` and carded by `confirm link:<card>~<card>`.
- **Only confirmed conflicts count.** In `routes` (resolve-contradiction), `zoom`, `discover`, `gaps`, `facts`, the reports, `health` and `weekly`, and as the permission for a discovery proposal to go against the evidence, only a conflict a second reader confirmed counts as an open contradiction. The standing of each card is derived, never stored: cards logged before 2.1.0 read as proposals awaiting a second reader, and nothing is rewritten on upgrade. `health` has one plain section, **What waits for a reader of contradictions**: awaiting a second reader (with the oldest), disputed between two readers, sources never read for conflicts in a pass; `sync` and `weekly` say the same. A contradiction whose sides are all one source's is listed apart as **a source against itself**: it bears on that source's reliability, not on the field.
- **Scope differences as their own list.** The register is laid out as confirmed conflicts (open, explained, resolved), scope differences grouped by the condition with their counts, what awaits a second reader, what is disputed, sources against themselves, tensions and the prompts worth a reader's look, with the hand-kept **Not contradictions** list as before. `contradictions scope [<concept>]` prints them by the concept their condition names. A condition given in `propose` or `confirm` is taken as a concept of the vault where its name or an alias matches, said so and linked; otherwise the nearest concepts are printed, the words kept, and such conditions listed apart, never grouped. The confirmer names the condition independently; where two readers name different concepts both are kept (`condition_proposed::`, `condition::`) and the card is listed under each. A condition named by two or more confirmed scope differences from two or more sources is a need of its own in `routes` ("what does it change, and why?", under `mechanism`), and the `moderators` miner reads confirmed scope differences first.
- **Coverage by repeated passes.** `contradictions pass start --by <who> --how <way of reading> P### [...]` opens a pass (`C001`, `C002`, ... in the new `ledger/conflict-passes.md`); `contradictions pass close C### [--read <n> | --read P###=<n> ...]` closes it with the pairs read, one number or one per source. A **pair read** is defined once, in the main skill and in the command's help and output: two cards, one of the source being read and one of another source, set side by side and graded, those graded none included. `contradictions cited P###` lists what a reader sets side by side: every work the source cites that the vault holds, with its citing cards, that work's claims card and the cards of it the citing cards most plausibly speak to (a held work with no evidence cards, or held in another year than cited, is flagged), and every source in the vault that cites it; `contradictions P###` points at it. A pass that proposes a pair already on a card adds `- found_again::` to it instead of a second card, so overlap between passes is countable. `contradictions coverage [P###]` reports per source the passes and their ways of reading, what they found and how many of the latest pass's finds were new; for the whole vault, Schnabel's estimate over every closed pass of the confirmed conflicts in all, said to tend low because it assumes every conflict is equally easy to find, and given only where three or more conflicts were found in more than one pass (otherwise it says too few were found twice); every pair of passes that share sources with what each and both found; and, by way of reading, pairs read, proposals made and confirmed, and confirmed finds per 100 pairs read. `health` and `weekly` count the sources read in no pass, in one and in two or more.
- **The number comparison no longer finds contradictions.** Values of one quantity that differ beyond error under the same recorded conditions are gone from the register, from `check`, from `routes`, from the `contradictions` and `moderators` miners and from every count that says a contradiction may exist. `contradictions values [<concept>]` keeps the comparison as a check on how numbers are filed, headed by what it was worth on a working vault; `contradictions dismiss values:...` works as before. The few prompts of a recorded effect against the data, a null result against an effect and evidence against a finding stay, shown under **Worth a reader's look** and never counted.
- **The reading instructions** in `brain-mesh-add-paper` (now **Read for contradictions and propose them**), `brain-mesh-concept-scan`, `brain-mesh-discover`, `brain-mesh-batch` and the housekeeping skill say where conflicts are found: the source's claims; every card where it reports, criticises, corrects or relies on a work the brain holds, against that work's own cards; the passages where its authors argue with others; its headline numbers, null results and mechanisms against `facts <concept>`; and that shared words or a shared quantity are not evidence of a conflict.
- **After two trials with readers new to the method.** The definition gains the cases that are not conflicts as such: a faithful report of another work's finding set against that work's own card (none), a hedged alternative against a claim, and approximate limits that nest; the main skill adds where the line falls for a general claim against a counter-example, a conflict with a possible moderator, and one quantity defined differently, and gives the second reader one checklist. `review` says where one side reports the other side's work, where a side is the brain's own reading, and when the sides record no conditions. `health`, `sync`, `contradictions` and the register name what awaits a reader by id and sides only, never by the first reader's sentence; `health` also says what the readings settled. `propose` and `confirm` refuse a condition that is the quantity the sides measure; `confirm` no longer prints the other readers' grades or conditions. `coverage` reads a source as read in a pass only if the pass named it, lists a source that is only a side of others' finds as such, counts a pass's proposals as confirmed, retired, awaiting or disputed, gives finds per 100 pairs read by source where pairs were counted by source, and says that too few conflicts were found twice whenever it gives no estimate. A scope difference's card asks for **What it suggests** as a line to write; a proposal's file name keeps its negation; `propose` asks for a build only once the pass is closed.
- **After a third trial.** A pair read counts only when both cards were read in full and graded; a one-line prompt is not one. The definition no longer contradicts itself on values of one quantity: different definitions, methods, criteria or versions of the data make a scope difference, and a conflict needs the same definition and method under compatible conditions, or a value claimed to hold generally; hedged wording decides nothing by itself. A misreport (`--misreport` on `propose` and `confirm`) is listed apart as one source misreporting another and is not counted among the open contradictions. A conflict with a work the vault holds or cites but has not carded is recorded with `propose <card> --against <P###|R####> --says "..."`: it waits for that work to be read, gives it a reason in the reading queue, and becomes an ordinary proposal with `contradictions complete <V###> <card>`. `contradictions help` lists the commands; `propose` takes `--title`, `--why`, `--ways`, `--suggests` and `--reading` (the source being read, under which `coverage` then counts the find) and refuses a synthesis card as a side; `pass close` repeats the pairs read it recorded; `cited` orders results and claims first, shows the cited work's claims and sub-claims, and says when a source has no claims card. The `--how` labels name the reading steps, and `--condition "<what differs between the studies> — <how it differs>"` is written the same way everywhere.
- `weekly` gains `contradictions_awaiting_second_reader` and `sources_in_no_conflict_pass`. New card lines `grade`, `condition`, `condition_proposed`, `confirmed` and `found_again`, and `proposed` on contradictions, each in the registry of lines; the passes ledger has its maintenance plan.
- **A reader's rectangle or ellipse keeps its place on every PyMuPDF release and at every border width.** Releases up to 2.1 report a drawn shape's box a point larger all round, and the tool allowed for that by the border's width when it drew a saved annotation again; 2.3 reports the box as drawn. So on 2.3 each rebuild of a marked copy would have shrunk the shape, and on earlier releases a shape with a border other than one point crept by the difference. The tool now measures, on a scratch page, what the installed release does at that width. Found by the test suite on GitHub, which installs the newest release.

## 2.0.2 (2026-12-16)

What the first trial of format 2 on a working vault showed wrong, put right, and the ten science scenarios as tests.

- **The ten science scenarios** (`tests/SCENARIOS.md`, run by `tests/run.sh`): small brains in which the right answer is known beforehand. Three are given in full (measurements that differ in conditions are not a contradiction; a model tested on its fitting data is not tested; a computational experiment runs to a sealed result), five as far as the release goes, and two wait on a later build. A wrong answer fails the suite.
- **A prediction is testable only by a measurement under its own conditions.** `routes --readiness` counted a prediction as having an observation when any measurement of its variable named the same condition variables, whatever their values: a prediction about one solvent was reported as tested by a measurement in another. The condition values are now compared, by the rule a finding's scope already uses. Scenario 1 found this.
- **`migrate start` checks the cards before it declares format 2.** A card that already used one of the nine line names otherwise (a free-text `assumption::` on a method card) became an error the moment the format was declared, so the first step of a migration left `check` failing. Such lines are now listed and nothing is changed until they are moved.
- **`migrate propose` no longer offers conditions as model variables.** A condition whose value is a category (`when:: [[species]] = [[mouse]]`) was offered as an input of every model card that carried it: about a quarter of all candidates in the trial. A `fitted_on::` line is offered for a model and for a result that reports how a model did, not for a plain measurement that uses a data set.
- **`migrate accept` with some numbers leaves the level where it was.** Accepting three of eleven candidates recorded the source at level 1. A source now reaches level 1 when every candidate is decided: accepted, or left out by name with `all --except`; the ledger line names what was left out.
- **Read in full is counted rightly.** `weekly` and `routes --readiness` took a unit the paper does not have (`none`) and a file the vault was never given (`missing`) for unread text, so a vault with every held page read reported about a quarter of its sources read in full. A source is read in full when no held unit was skimmed; `weekly` adds `sources_extracted` and `sources_with_material_not_held`.
- **`outside add --found "a,b"`** reads DOIs separated by commas with no space as several works; they were read as one DOI and one wrong reference card was made.
- **`pilot tally <sheet>`**: the owner's own score as a measure. A sheet lists what the brain put out on a question, each item a line `- [ ]`; the owner writes new, known or wrong; the command counts them as measure lines for `pilot score`, and refuses a sheet not fully scored (`brain-mesh-housekeeping`, **Sealing a pilot**).

## 2.0.1 (2026-12-15)

A brain of 400 sources stays usable. Nothing a command prints changes.

- **`discover` and `routes --readiness` no longer run out of memory in a large brain.** On a synthetic vault of 400 sources and 43,000 evidence cards they stopped with a memory error at 3 GB; they now finish in about 150 s at 1.05 GB and 58 s at 1.24 GB. On a working vault of about 100 sources `discover` goes from 42 s to 23 s and `routes --readiness` from 41 s to 12 s.
- The links miner no longer stores every pair of cards that share a concept: it finds candidate pairs by set intersection and passes over pairs that provably cannot reach its threshold, so its signals are unchanged. The bridges miner builds one concept's pairs at a time. The definitions miner looks each concept's cards up in an index.
- `discover` holds only the signals it prints; every count, the "… N more" lines included, stays exact. `routes` and the views that rank by heat drop settled and housekeeping signals as they are mined, and no longer run the links miner, whose signals are all housekeeping.
- **Outputs are identical**: `discover` in all its forms, the full lists of the links and bridges miners, `routes`, `routes --readiness`, `agenda` and `zoom` were compared before and after on the demo vault, on a 100-source synthetic vault and on a working vault.
- **`tests/scale.py`** makes a synthetic vault with a real vault's statistics and measures each command's time and peak memory; **`tests/scale.sh`** holds the 400-source vault to budgets. It is too slow for `tests/run.sh`, which gets a small generated vault, and runs weekly and on demand on GitHub (`.github/workflows/scale.yml`).
- The housekeeping skill gains "When the vault grows". README: a change to a miner, `routes`, `health` or `check` is also run through `tests/scale.sh`.

## 2.0.0 (2026-12-15)

Format 2: the card lines theories need, the way an existing vault is brought up to them, and the proof that a vault which has not moved is untouched. The major number changes because the card format does. Every vault stays at format 1 until its owner runs `migrate start`; upgrading the tool never changes a vault's format.

**The lines (checked only in a vault at format 2, owed only on sources that have been migrated or were extracted under format 2).**

- A model card says what goes in and comes out (`input::`, `output::`) and which parameters were fitted, fixed or left free (`parameter::`). A result says what it was fitted and tested on (`fitted_on::`, `tested_on::`). A theory numbers its commitments (`commits::`); theories and hypotheses state predictions (`predicts::`). An assumption card gives its kind and standing (`assumption::`). A gap says what would close it (`closes_when::`). `null::` may end `— bound <effect size>` or `— no bound given`.
- `check` holds them to their forms: a line on the wrong kind of card or linking the wrong kind of card is an error, as are a commitment number used twice, a prediction from a commitment the theory does not have, and a kind or standing outside the lists. A result tested on its own fitting data is marked as not an independent test; a fillable or confirmed gap with no closure line is warned about; so is a probable or established finding whose support is all the brain's own reading.
- A card that is the brain's own reading (`origin:: claude`) adds no source to a finding's independent groups, and `independence` names it as not counted.
- `routes --readiness` counts model interfaces and assumption standings on migrated sources, the predictions recorded and how many have an observation of their variable, the gaps with a closure line, and the sources at each migration level. `health` lists untested assumptions that a prediction needs.
- Readers other features call: `model_interface`, `data_lineage`, `commitments`, `prediction_parts`, `predictions`, `assumption_parts`, `migration_levels`, `source_level`, `needs_level`.

**`mesh.py migrate`: a format-1 vault to format 2, one source at a time, only ever adding lines.**

- `migrate start` declares format 2. It is the owner's decision, and refuses without a git tag `format-1-final` (the restore point) or with uncommitted changes.
- `migrate propose P###` drafts candidate lines from the source's own cards by fixed rules, with no model, into `P###_migration.md`: a model's variables, the data a result rests on, an assumption's kind and standing, a null result's bound; it lists the authors' speculative claims as possible predictions. A reader completes each candidate.
- `migrate accept` writes the completed candidates onto their cards and records level 1. It changes no other line, except that a `null::` line is replaced by its completed form, and it writes nothing while any candidate is incomplete or not in format 2's form.
- `migrate done P### 2 --lens L###` records a lens pass over the source as level 2.
- `migrate audit --sample` draws a sample, the same all day, for a reader who did not write the lines; `migrate audit record` marks the batches passed or failed against 0.95, or against a mark sealed as the pilot `migration-audit`.
- Each step is one line in `ledger/migration.md`; the newest line for a source stands. A source the ledger does not name was extracted under format 2 and is at level 2. `sync`, `health` and `routes --readiness` say what is not yet migrated, in a format-2 vault only.

**Sealed pilots for any change.** `pilot seal <name> --mark "<measure> >= <value>" ... --sample <file>` records the owner's pass marks and the sample's checksum in `ledger/pilots.md` before anything is scored; `pilot score <name> --from <results>` refuses while a measure has no result or the sample has changed, and records passed or failed either way; `pilot list` and `pilot show`; `health` lists pilots sealed and not yet scored. The proposition pilot's commands are unchanged.

**The fixtures that keep format 1 safe.** A format-1 vault builds and checks with no errors and no card changes; a vault declaring format 2 with no format-2 lines builds cleanly; and health, check, parallels, contradictions, gaps, routes --readiness (first block), spaces and discover --full print what release 1.50.1 printed. GitHub fetches the full history so these tests can run that release beside the present tool.

**`mesh.py weekly`** prints one line of counts for trend-keeping; `--write` appends it once a date to `ledger/weekly.md`, which a scheduled run writes only where the vault's owner allows; `--trend [n]` shows what moved.

Every new file, setting and card line is in the register of structures with its weekly line, and every card line in the registry of markers.

## 1.52.0 (2026-12-15)

What theory work needs is reported and asked for at extraction, and the first groundwork for format 2 is in, switched off for every vault that has not declared it.

- **`routes --readiness` adds a second block, "What theory work needs:".** It counts model cards with an equation, assumption cards linked to what they underlie, hypotheses graded since they were written, experiments registered and finished, theory cards, findings judged by a theory, open contradictions something works on, and null results that state their sensitivity. Each line says what it limits. The first block is unchanged.
- **The add-paper skill gains "What a theory will need"**: nine things to capture on every source with today's lines, from assumptions with `underlies::` and models with checked equations to full numbers, data sets, null sensitivity, stated predictions and scope. Where the paper is silent, write `missing::` and infer nothing. Extraction agents in a batch report five counts of these, and the launching session sends back a paper whose counts are implausibly low.
- **A vault's format.** `"schema"` in `MESH.json` is 1 for every vault today. Behaviour that belongs to format 2 runs only where a vault declares 2 (`format2(m)`); a format-1 vault behaves exactly as before, and new vaults stay at format 1. Nothing yet moves a vault to format 2.
- **A value line read in parts, never rewritten** (`value_parts`): number, unit, uncertainty with its kind (SD, SEM, 95% interval, range or unstated), n and the note. Nothing is guessed.
- **Units a vault declares convertible.** `MESH.json` `"units"`, written by `mesh.py units set <unit> <base> <factor>` on the owner's word; `mesh.py units` lists them and the units on value lines that are not declared. In a format-2 vault, disagreements, parallel results, possible contradictions and the constraints miner compare values only in units that come down to one base, convert before comparing, weigh a difference against both stated errors, and say how many pairs they left out; `health` lists the units not declared.
- FORMATS: `null:: true — <how sensitive the test was>` is documented.

## 1.51.0 (2026-12-15)

A registry of every card line, so that a new line cannot be added under a second name, and commands that say what they need.

- **`MARKERS` in `tools/mesh.py`** gives each `key::` line the cards it sits on, the form of its value, what it records, its allowed values, and what reads and writes it: 143 lines. `python3 tools/mesh.py schema --markers` prints it as JSON; `--usage`, in a vault, adds how many cards carry each line and how many could. Plain `schema` is unchanged.
- **`structures --verify` refuses** a card line the code writes or FORMATS.md documents that has no registry entry, an entry with no cards, form or meaning, and one naming a command, miner, skill, kind of card or evidence type that does not exist. Lines kept in files that are not cards are named in `NOT_CARD_LINES`.
- **A command given no argument prints one usage line.** `equations` with no source, and 21 other commands (init, upgrade, repoinfo, anchor, progress, place, refs, claims, mentions, remove, cite, latex, id, split, related, neighbours, impact, merge, dismiss, sample, unread), crashed with a Python traceback.
- FORMATS.md, the brain-mesh skill and the README's "Changing the method" name the registry: a new card line needs its entry.

## 1.50.1 (2026-12-15)

Two weekly lines the tooling could not answer. The first scheduled run against the register (1.49.0) followed `structures --weekly` line by line, and two lines sent it to output that was not there.

- **The contradictions register is reported in every vault.** Its weekly line read "the disagreements on high-priority concepts, from `health`", and `health` printed that section only where some concept was set high. On the working vault none is, so the run found nothing to report, while `check` counted 328 possible contradictions not on the register and 91 open contradictions that nothing works on. `health` now always prints the high-priority disagreements (saying when no concept is high, so none is looked for), the possible contradictions not on the register with a count by kind, and the open contradictions no hypothesis, theory, seed, experiment, tension or gap links. The weekly line names all three.
- **The reading queue says which ways of rising in it nothing feeds.** Its weekly line asked for "any way of rising in it that has gone empty", and nothing printed that. The queue leaves out the tier **Marked high by you** when it is empty, and no command reports that no reference card carries `foundational::` or a `cited_count::`, which is when recency decay judges every old work by the brain's own citations alone. On the working vault all four ways were empty: every high on a cited work predates the record of who set it. A line under the queue's staleness line, and in `health`, now counts each way and names those nothing feeds, with what that means.
- Skills: housekeeping (item 15), citation-index (4a: copy a citation count the record gives).
- Tests: 8 checks in a 1.50.1 section.

## 1.50.0 (2026-12-15)

A reading that finds no relation is now recorded, so the relations worklist shrinks as it is worked.

- **`spaces relations judge <concept> <concept> "<why>"`** records that the cards naming two concepts together show no dependence of one on the other, with the date, the observation cards and sources read, and the reason, in `ledger/relations-judged.md`. Until now such a pair got no line anywhere and was listed, and read, again on every pass: on the working vault about nine pairs in ten of a worklist of 176.
- **The worklist leaves a judged pair out** and says how many it left out. The judgement is of the cards there were: a pair comes back, marked "read again", when a new source names the two together or three more observation cards do, and `health` lists it.
- **`spaces relations judged`** lists every judged pair as left out, back, since related, or gone (a concept retired or no longer in a space).
- A pair that a concept card relates cannot be judged unrelated; a relation stated later overrides a judgement; a merge moves a judgement to the concept kept.
- The ledger is in the register of structures with its plan and its line for the weekly run. Skills: gaps (how and when to judge), housekeeping (the queue).

## 1.49.2 (2026-12-14)

Three faults the first report on a vault typed "to any" showed, and one answer the doubts list could not take.

- **A card says its stage through a mapping concept too.** Where a concept maps `<from> to any`, each card says the stage by the concepts it names. Only concepts placed *in* a later space counted; a concept *about a mapping into* it did not, so a card naming mixture suppression with competitive binding (chemistry to receptor) was shown as naming no stage. On the working vault 133 of 206 such cards said their stage this way. The grid and `spaces doubts` now count the far end of every fixed mapping a card names a concept about.
- **`spaces role <concept> whole "<what it is>"`**: a theory, a model or a method of a mapping as a whole owes no one property. Until now `health` listed such concepts for ever, with a note that they needed nothing: a queue nobody could empty. Marked `whole`, a concept leaves the queue and stays under "the mapping itself" in the grid.
- **`spaces doubts keep <concept> "<why>"`**: a doubted placement the user looks at and leaves is recorded on the concept (`- space_kept::`) and not asked about again; `spaces doubts` names those answered. Placing the concept anew takes the answer off, and a merge carries it.
- **The queue of mappings with no property lists what was hidden.** A concept that takes its place from one whose property does not reach it (a part-of link) showed in the grid as "the mapping itself" and in no queue; it is now listed with the reason. A concept with its own line says how many are under it.

## 1.49.1 (2026-12-13)

`spaces relations` can list every pair (issue #172).

The worklist printed the first 40 pairs and then "… and N more", with no way to see the rest. A pair the cards do not relate gets no line and so stays on the list, which means the pairs after the fortieth could never be reached. On the working vault, chemistry to receptor has 175 pairs, and 135 of them could not be read.

- **`spaces relations <from> to <to> --all`** lists every pair, and **`--limit N`** lists the first N. Without either it still prints at most 40, and the "… and N more" line now names `--all`.
- Tests: 2 checks in the 1.45.0 section.

## 1.49.0 (2026-12-13)

Closing what the audit of 1.48.0 left open: the older structures, the weekly run, placements that are well formed and wrong, a stop where a reminder was not enough, tests that run without being remembered, and a vault that knows it is behind.

- **Every structure has a plan.** The 105 files, settings and card lines the tooling kept before the register (the reading queue, the contradictions register, concept coverage and the scan worklists, discovery's record, registered studies, the sources and their checksums, the vault's history, linked files, what build generates, the codes on a card, priorities and review stamps, the literature thresholds) are written up as twelve entries. `STRUCTURES_BEFORE` is empty: nothing is exempt.
- **The weekly run follows the register.** Every entry has a required `weekly` line: what a scheduled maintenance run reports about the structure, or `none needed: <why>`. **`structures --weekly`** prints the checklist. A scheduled task's prompt points at that command and carries no list of its own, so a structure added later is reported at the next run. `structures --verify` refuses an entry with no such line or a vague one, and refuses a housekeeping skill that does not send the run to the list. The fault this closes: the working vault's weekly task was written before spaces, parents and parallels existed and would have reported on none of them.
- **`spaces doubts`, and a `health` queue of the same.** A space line can be well formed and wrong. A concept typed as about the mapping to one space is listed when its cards, with those of the concepts that take their place from it, name a concept of a different later space at least five times, in two sources, and half again as often as the space it is typed to. Its own branch of the hierarchy is left out of the count. On the working vault as first typed this finds the mixture concepts that had been filed under perception while most of their cards were receptor and neural measurements. The check says where to look, not which is right.
- **A ceiling on concepts in no space.** Over 10 (`space_ceiling` in `MESH.json`; the user's to change; 0 switches it off), `id P`, `anchor` of a new source, the first `split` and `progress` on a paper with no cards stop and name the concepts, as they do for proposals waiting. Only where the vault names spaces.
- **A vault says when its tooling is behind.** `sync` ends with a **Tooling** line when the repository's `VERSION` is newer than the vault's copy, with what to run; `version --latest` asks on demand. One small request to GitHub, silent offline, off with `BRAIN_MESH_NO_VERSION_CHECK=1`. Closes #111.
- **GitHub runs the tests.** `.github/workflows/tests.yml` runs `structures --verify` and `bash tests/run.sh` on every pull request and every push to `main`.
- Skills: housekeeping (scheduled runs, the doubts queue, the stop, the Tooling line), add-paper (the second stop), access (upgrade first when behind), brain-mesh. README: steps 4 and 5 of "Changing the method". The vault instructions `upgrade` writes carry the ceiling and the doubts list.

## 1.48.0 (2026-12-13)

The register of structures: nothing the tooling keeps goes in without a maintenance plan.

An audit after 1.47.0 found the same fault three times over: a structure was added, validated by `check` and covered by tests, and then nobody was reminded to keep it up. A rule in prose would be forgotten the same way, so the rule is in the tests.

- **`STRUCTURES` in `tools/mesh.py`**: an entry for each structure the tooling keeps for longer than one command. It says where the structure is stored, what writes it, what checks it, what reminds a session when work on it is owed, where it is documented, what happens to it on a merge, a retirement or an upgrade, and which test covers it. Ten are entered: the spaces and their levels, a concept's place, its property, the generated place, the graph colours, parent links, proposals, parallels and member conditions, the abstracts of citing works, and the proposition pilot.
- **`structures`** prints the register. **`structures --verify`**, run by the test suite, checks that every entry is whole, that the commands, reminders, skills and tests it names exist, and that the tooling's own source keeps no file under `ledger/` or `index/`, no `MESH.json` setting and no card line that the register does not name. A change that adds one fails with "a new stored structure needs a maintenance plan".
- **`STRUCTURES_BEFORE`**: what the tooling kept before the register, frozen, so the gate starts clean and bites on what is new. An item leaves it when its plan is written.
- README, Changing the method: step 4. Skills: `brain-mesh`, `brain-mesh-housekeeping`.
- Writing the register found three places where a skill did not mention the command that keeps its structure; they are corrected.

## 1.47.0 (2026-12-13)

Keeping the spaces true. An audit of what 1.41.0 to 1.46.0 added found that the structures were validated and tested, and that nothing reminded anyone to keep them up: the same shape as the proposals that piled up before 1.39.1.

- **`sync` and `health` say when concepts are in no space**, with their names, or that every concept is placed. Nothing is said in a vault that names no spaces.
- **`build` says when a concept changed place without a line of its own**: a parent link changed, or a concept above it was merged or retired. It says so once. Each concept's place is kept in `index/spaces.json` for the comparison; a placement the user made is not reported.
- **`health` lists the queues that decay unseen**: concepts with no parent link; concepts about a mapping with no property marked; variables at normal priority that took "no space" from a method or a condition above them; parallel results not judged, by quantity; citing works whose abstract no service has been asked for.
- **`merge` carries a concept's `space::` and `space_role::` lines** to the concept kept, where it has none, and says so when the two were placed differently.
- **The instructions the tooling writes into every vault (`CLAUDE.md`) now say what spaces are**, that they are the user's statements, and what to do when concepts are in none.
- `spaces define` reminds of `spaces colours` where the vault is open in Obsidian.
- Skills: `brain-mesh` (the lines on a concept card), `brain-mesh-add-paper` (say where a proposed concept would sit), `brain-mesh-batch`, `brain-mesh-housekeeping` (keeping the spaces true), `brain-mesh-setup`, `brain-mesh-concept-scan` (what the scan leaves out), `FORMATS.md`, README.

## 1.46.0 (2026-12-13)

A property measured at more than one stage: `<from> to any`.

The grid gave each concept about a mapping one transformation. On the working vault that filed every mixture concept under chemistry to perception, and the grid then read "nothing named" for mixtures at the receptor and in the bulb, while 468 cards named a mixture concept with a receptor concept and 253 with a neural one. The phenomenon was in the brain; the frame had nowhere to put it.

- **`spaces set <concept> <from> to any`**: the concept is about a mapping from one space to whichever later stage a card measures it at. Each card naming it counts in the transformation to each later space its own concepts name (later in the order the vault gives its spaces), and under `<from> -> any` when it names none.
- The concept card says so; `spaces <space> <space>` lists such a concept for either pair; `spaces cell` opens its cells; `check` does not take `any` for an unknown space, and no space can be named `any`.
- Skills: `brain-mesh-gaps` (before calling a cell empty, look for the phenomenon under another transformation), `brain-mesh-access`, `FORMATS.md`.

## 1.45.0 (2026-12-13)

The worklist for stating relations between spaces; statistics out of the parallels list; running heads out of the scan.

- **`spaces relations <from> to <to>`**: pairs of concepts, one of each space or level, that three or more observation cards from two or more sources name together and between which no concept card states a relation, with the cards to read and how a relation line is written. On the working vault the concept cards stated one relation from receptor to neural against 770 cards that name both; this is the list to work from. A pair leaves it when a relation is written.
- **A low-priority variable in no space is left out of `parallels`**, with a line saying how many groups and which variables. Variance explained by two models of two data sets is not a quantity two sources can agree or differ on, and both marks are the user's own statements. On the working vault this took 16 groups off the list, 91 pairs of them on one variable.
- **The concept scan leaves out running heads and feet**: a paragraph of 140 characters or fewer that recurs three times or more in a source, its numbers apart. A journal's name in a page header is not a passage about a concept.
- Skills: `brain-mesh-gaps` (stating what the cards show).

## 1.44.0 (2026-12-12)

**A concept's knowledge in time: hub facts stay oldest first, and the brain can tell a concept's history year by year, both as the field learnt it and as the brain did (fixes #146).**

`chronology` found claims with a shelf life, and each hub gave the span of years its evidence covers, but nothing put a concept's knowledge in order or told how it developed. FORMATS.md asks for hub facts oldest first, yet `handover --apply` added each fact at the end of **What is known**, so a hub read in merge order. On a vault of about a hundred sources, 233 of 317 hubs were out of year order.

- **A fact's year.** The earliest claim year (`pub_year`: the source's year, or `asof::`) of the evidence cards a fact links; else of the works or sources it links; else the year a linked finding's evidence begins. A fact that links nothing dated keeps its place after the fact before it.
- **`handover --apply` puts each hub fact in at its year**, before the first fact of a later year, so a hub stays oldest first as papers arrive. A fact with no dated link, or later than all, still goes last.
- **`tidy --facts [concept ...]`** puts the hubs already written in order. Only the order changes: no fact is added, dropped or reworded; prose and blank lines keep their place; facts of one year keep theirs. Run again, it changes nothing.
- **`health` and `chronology`** name the hubs whose **What is known** is not oldest first, with how many facts are out of place. Not `check`: on an existing vault it would be hundreds of warnings at every build until `tidy --facts` is run once.
- **`chronology <concept> --arc`** tells one concept's history by year of publication: each source as it arrives with its cards on the concept, the hub's facts at their year, claims of their day, what overtook what (at the year of the later work), contradictions (at the year of their later side), then the findings, tensions, gaps and hypotheses on it with the years of their evidence and their grades over time. **`--brain`** tells it instead by the dates the brain recorded: registrations, reading passes, grades and review decisions, which say when the brain learnt each thing.
- **The hub's generated block** gains a **Timeline** line (its sources by decade, each with its year and cards on the concept) and a **Superseded** line (claims on it that later work overtook, with both years).
- **`report chronology`**, a new report kind: the sources by decade, the claims later work overtook, contradictions whose sides are `chronology_stale_years` or more apart, how far back each concept's evidence reaches, concepts whose evidence stops long ago, hubs not oldest first, and when the brain learnt what by month. **`report chronology <concept>`** writes the concept's history both ways, links kept. `report all` now writes eight reports.
- Skills: FORMATS.md (Knowledge has a date), `brain-mesh-access` section 2, `brain-mesh-report`, `brain-mesh-housekeeping`, `brain-mesh-batch` step 4.
- **`build` no longer marks a reference card held as the source that cites it** (fixes #147). Its held pass matched by author, year and title, so a data paper citing its own deposit (another DOI, the same title) had the deposit marked held as itself; `check` then warned, and the next build undid the correction. A source that cites a card is now never taken for it.
- Tests: 16 checks in two new sections.
## 1.43.1 (2026-12-13)

A member's name keeps a bracket that begins it or stands inside it (issue #165).

`members()` read the name in `- when:: [[<entity>]] = <name>` without "the note in brackets after it", but cut from the first bracket anywhere. A name that begins with a bracket, as stereo descriptors do, read as empty: `(R)-carvone` named nothing, so a card that said which odorant it was about was told apart from nothing. A bracket inside a name cut it short: `2-(methylthio)ethanol` and `2-(ethylthio)ethanol` both read as `2`, one member.

- **Only a note after the name, past a space, is dropped.** `(R)-carvone (L-carvone)` reads as `(R)-carvone`, and `compound A (lot 1)` still reads as `compound A`.
- **The sign of an optical rotation is kept.** `(+)-limonene` and `(−)-limonene` are two members, not both `limonene`; `(-)` and `(−)` are one.
- **A Greek letter is kept, spelled out.** `α-pinene` and `β-pinene` are two members, not both `pinene`; `α-pinene` and `alpha-pinene` are one.

A vault needs nothing done: `build` reads every member line again.

## 1.43.0 (2026-12-12)

Every concept card says where it sits, and the relations between concepts show the step they make.

A space line is written once, on the concept where it is set, and everything under it inherits. So most concept cards said nothing of their space when opened, and the graph could not show the spaces.

- **`build` writes each concept's placement into its generated block**: `**Space:** receptor, level sequence · distance (of gene sequence) · from [[olfactory-genetics]] #space/receptor`, or `**About the transformation:** chemistry → perceptual · many-to-one #space/transformation`, or no space with its reason, or not placed yet. The line is generated, so it follows a placement when it changes.
- **`**Across spaces:**`** lists each `affects::`, `measured_by::` and `related::` line to a concept placed elsewhere with the step it makes: `affects [[odour-intensity]] (chemistry/amount → perceptual/intensity)`.
- **The grid counts these stated relations** by the pair of spaces they join, and lists the ones that run back along the sequence: feedback, or a link to check.
- **`spaces colours`** gives each space a colour in Obsidian's graph view, by the `#space/<name>` tag; the user's own colour groups and settings are kept.
- A vault that names no spaces is unchanged.

## 1.42.0 (2026-12-12)

The grid: spaces as mathematical objects, the relations between them as transformations, and one fixed set of properties for each.

A blind pilot on the working vault tried to join question cards to the cards that answer them through typed "thing -> thing" lines. It recovered 25 of 95 known answers against a pass mark of 64, and no rule found afterwards did much better without matching everything. So the method no longer tries to match free statements. It gives every card an address in a frame that does not change.

- **Levels inside a space**: `spaces level <space> <level> "<what it holds>"`, and a concept placed at `<space>/<level>`. A receptor has a sequence, a structure and a response; they are one space and not one description.
- **Every space has the same seven properties**: items, axis, distance, nominal-dimension, effective-dimension, geometry, statistics.
- **Every transformation between two spaces or two levels has the same twelve**: selectivity, linearity, invariance, many-to-one, smoothness, dimension-change, noise, information, dynamics, plasticity, variation, alignment. `spaces role` marks a concept about a mapping with one; a concept about a mapping with none is the mapping itself, a theory or a model of it.
- **A kind of a concept takes its property; a part of it does not.** A kind of distance is a distance; a binding pocket is not a receptor.
- **`spaces grid [<space> | <from> <to>]`** prints every space and every transformation property by property: the concepts named, the cards as measured, asserted and open, and "nothing named" where the brain holds no concept. It ends with the pairs of spaces that have cards and no concept about their mapping, and the count of cells filled.
- **`spaces cell <space> <property>`** and **`spaces cell <from> to <to> [<property>]`** list the cards of one cell, by kind. This is also the shortlist for checking a question against the brain.
- `check` warns of a level a space does not have and of a property that does not fit the concept's kind.
- Skills: `brain-mesh-gaps` (the grid as the frame of a gap session; question against answer is a shortlist for a reader), `brain-mesh-access`, `FORMATS.md`.

On a copy of the working vault, about a hundred lines typed the existing concepts: 19 of 56 space cells and 20 of 204 transformation cells have a concept, 17 transformations are named, and two heavily cited pairs of spaces have no concept about their mapping at all.

## 1.41.1 (2026-12-12)

Spaces: what a mark is of, two kinds of dimension, and mappings inside one space.

- **A role says what it is of**: `spaces role <concept> distance "of gene sequence"`. A space may have more than one measure of how alike two items are, and they are not the same measure: the table shows each with what it compares.
- **`nominal-dimension` and `effective-dimension`** replace the one `dimensionality` mark. The number of channels a space has (receptor types, descriptors) is not the dimension of the subspace its items occupy, and a space with one named and not the other now says so. A `dimensionality` mark written by 1.41.0 is shown as not saying which, and `check` asks.
- **A mapping may lie inside one space**: `spaces set <concept> <space> to <same space> "<what it maps>"`, for a concept that connects two descriptions of the same items (a receptor's sequence and its response). `spaces <space>` lists them with their cards.

## 1.41.0 (2026-12-12)

Spaces: the representations a field's subject passes through, named by the vault's owner, and how the brain's cards connect them.

A concept hierarchy says where a concept is filed. It does not say which representation of the subject a concept belongs to, and a field such as olfaction is a chain of them: odours in the world, molecules, what reaches the receptor, receptor responses, neural activity, percepts, words and behaviour. Results live inside one of these or connect two, and the connections are where the open questions are.

- **`spaces define <name> "<what it holds>" [--before <space>]`** names a space in `MESH.json`, in the order the field's sequence runs. The list is the user's statement; the tooling fixes none.
- **`spaces set <concept[,concept...]> <space>`** writes `- space::` on a concept; every concept under it with no line of its own inherits it from the nearest concept above. **`<from> to <to>`** marks a concept that is about the mapping between two spaces. **`none "<why>"`** says a concept is in no space, as a species, a method or a statistic is. `spaces clear` takes a line off. A space is a property, not a parent: the hierarchy is untouched.
- **`spaces role <concept> <items | axis | distance | dimensionality>`** marks what makes a space a space and not a topic: what its points are, the axes they vary along, the measure of how alike two are, and how many dimensions it has.
- **`spaces`** prints, for each space, its concepts, cards and sources; the cards that name concepts of two spaces, pair by pair, thinnest first; the concepts about a mapping; each space's items, axes, distance measure and dimensionality, or "none named"; the concepts not placed yet, by the top of their branch; and any concept under two spaces. **`spaces <space>`** prints one space and **`spaces <space> <space>`** one link: the concept pairs most often named together and the concepts of each side never named with the other.
- `check` warns of a space line or a role the vault does not know. `adopt` says when a new concept is in no space yet.
- A card counts for a pair when its Codes name a concept of each space. That is mention, not relation, and the output says so.
- Skills: `brain-mesh-access` (navigation; spaces are the user's statements), `brain-mesh-gaps` (the map of the field), `FORMATS.md`.

Tried on a copy of the working vault with eight spaces: about 45 lines placed 560 of 575 concepts, and no card was rewritten.

## 1.40.0 (2026-12-12)

The abstracts of the works that cite the brain's sources, and a way to ask them whether a later paper has taken a question up.

A gap is "nobody has done it" only if nothing that came later did it, and the place a later paper shows itself is the list of works citing the paper that posed the question. `forward` has kept that list since 1.32.0, with titles only: on the working vault 2,541 works, most from 2021 to 2026, of which fewer than half name any concept in their title. And since February 2026 OpenAlex gives a small shared daily allowance without a key and refuses to page past a first page, which `forward` and `prior-art --search` reported as "could not be reached" (#93, #117).

- **`forward abstracts [--max N] [--again]`** fetches the abstract of each citing work by its DOI: Crossref first (free, no key, 25 works a request), then Europe PMC, then OpenAlex where the user's key is set. They are kept as plain text in `ledger/forward-abstracts.json`. A service is asked once for a work; a text shorter than 150 characters is a teaser, not an abstract; a service that refuses stops that service for the run and what was fetched is kept.
- **Each citing work records the concepts its title and abstract name**, where it recorded those of its title. The reading queue's Forward section ranks by them. A concept adopted later is looked for in them at once.
- **`forward about <concept> [<concept> ...] [--since YEAR]`** lists the citing works that name every concept given, newest first, each marked `abstract` or `title only`, with whether the brain holds it. It says how many abstracts are on file, and when it finds nothing it says what that does and does not show.
- **`OPENALEX_API_KEY`**: the user's own free key (openalex.org/settings/api), sent with OpenAlex requests when set and never printed; the tooling never asks for one. With it, `forward` takes the abstracts with the search. A 401, 403 or 429 from OpenAlex now reads as a refusal and says what ends it (the first half of #93 and #117; keeping the first page when paging is refused is not done here).
- An abstract is the authors' summary of a work the brain has not read. It says the work exists and what it is about. It is never evidence, and nothing here puts it on a card.
- Skills: `brain-mesh-gaps` (ask what is on file first), `brain-mesh-add-paper` (step 10), `FORMATS.md`.

Not measured where it matters: Crossref could be asked from the development machine for one batch of ten works (four had abstracts); the run over a whole vault has to be made where the network allows it.

## 1.39.9 (2026-12-12)

A card says which odorant, receptor or other named thing it is about, and results on different ones are no longer taken for one quantity.

The working vault showed 859 "parallel results from different sources" waiting to be judged. Looked at, 843 of them have different values, and most are not one quantity: the largest group is 22 detection thresholds for different odorants, which share a variable, a species and a preparation and nothing else the brain records. Nearly every card states its species and preparation; nine say which receptor or odorant. So the brain could not tell a replication from two unrelated measurements, and the real parallels and contradictions were buried.

- **Which member of a class.** A condition on an entity concept names the member a card is about: `- when:: [[odorant]] = acetophenone`. The name is plain text and needs no concept; it is read without the note in brackets and whatever its case, and as the concept it is a name of where the brain holds one. This is the existing condition line: the cards that already used it now count.
- **Told apart.** Two results whose cards name different members of the same class are not one quantity: they are no longer reported as parallel results, as duplicates within a source, or as a possible contradiction. A card that names no member is told apart from nothing, so no parallel result is hidden while cards are being filled in.
- **`parallels`** lists the results still to judge by quantity, largest first, each with its cards and values, in `ledger/parallels.md`; `parallels <n>` prints one in full; `parallels dismiss <n> "<why>"`, on the user's word, records every open pair of one as not one quantity in a single step.
- Skills: `brain-mesh-add-paper` (**Say which one**, for every new card), `brain-mesh-housekeeping` (step 3), `FORMATS.md`.

## 1.39.8 (2026-12-12)

Four fixes written against 1.39.0, brought onto the current line (pull requests #139, #143 and #145).

- **`check` no longer stops on a figure data file with a cell that is not a number** (#137). A cell such as `3..3` or `nd` made the conversion fail and `check` with it. The reading is now skipped, or the row is read without its reading error. A warning names the file, the row and the column when the cell looks like a mistyped number (`3..3`, `1,5`); a name on a categorical axis is a label and is read as before, with no warning. (As first written the warning fired on every label: 239 times on the working vault.)
- **Inverse relation names** (#138). `handover` reads 'A qualified_by B' (and the other generated inverses) as 'B qualifies A' and applies it once, where it called the link unreadable. An inverse name written by hand as a key in `## Codes` links nothing, and `check` now reports it as an error and says what to write on the other card. A vault that already held such lines could not have synced again until each was corrected by hand (52 cards on the working vault), so `build` corrects them: the forward relation is written on the other card with the reason given, unless that card already has it, and the hand-written line is removed. A line that names no live evidence card is left for `check`.
- **Links to a reference card that `merge` retired** (#140). `merge` redirects the links that exist when it runs; a link written afterwards still pointed at the retired duplicate. `build` now redirects those to the card that replaced it, following a chain of merges, and `check` warns about them until it has.
- **`split` names both pages** when a card's figure is not on the page of its passage: 'text p. 4; Fig. 2, p. 5' (#144), where the Source line gave the figure's label beside the passage's page.

## 1.39.7 (2026-12-12)

The proposition pilot is scored against the concepts as sealed.

The pilot's joining rule counts two names as the same when one is a parent of the other, and reads the concepts' names. 1.39.5 sealed the worklist and the known answers but not those, so a parent link written after the lines were seen, or a concept merged, could turn a miss into a join. `pilot seal` now records a checksum of the concepts, their names, their parent links and the names proposed, and `pilot score` refuses a brain in which any of them changed. `brain-mesh-gaps` says to settle the proposals waiting and the parents of existing concepts before the pilot is prepared.

## 1.39.6 (2026-12-12)

A numbered list of the concepts that hang from nothing, answered by number.

1.39.2 gave every new concept a parent. The concepts already in a vault were left as they were: on the working vault 451 of 478 have no parent link, and the only way to give them one was to edit each card. A flat ontology cannot say that two cards are about the same thing at different levels, which the proposition pilot's joining rule relies on.

- **`parents`** lists every concept with no `broader`, `part_of` or `no_parent` line: its number, kind, the cards and sources that use it, the concepts already under it, and the parent proposed for it. Kept in `ledger/parents.md`; a concept keeps its number.
- **A parent is proposed** by the session (`parents suggest <n|concept> <parent> [--part-of] ...`, any number of pairs in one call, so one load of the vault serves them all) or taken from the concept's own name where it ends with another concept's. `parents top <n> "<why>"` proposes that a concept sits at the top level. A pair that cannot stand is refused by name and the rest of the call is kept; two concepts proposed under each other are shown as a circle and are not ready.
- **`parents accept <numbers|all> [--except <numbers>]`**, on the user's word, writes `- broader::`, `- part_of::` or `- no_parent::` onto the concept cards: only for entries that have a proposal, and only as the list last showed them.
- Skills: `brain-mesh-housekeeping` (step 24), `brain-mesh-access`, `FORMATS.md`.

## 1.39.5 (2026-12-12)

The proposition pilot: a registered test of whether a line saying what a card asks or asserts can recover the answers the brain already knows.

The audit of the working vault found that the ontology codes topics, not propositions: joining a question to its answer by shared concepts recovers 13 of the 91 answers the vault already records, and finding the rest takes a reader. The proposed remedy is a proposition line on every asking and asserting card (a stance, the two things related, the system). That is a recode of thousands of cards, so it is tested first where the answer is known.

- **`pilot prepare`** lists every card of a known answer (a card that a card of another source supersedes, and that card) once, in an order nothing about the cards decides, without ids, source lines or links to other cards: `ledger/pilot-propositions/worklist.md`, with `lines.md` to fill.
- **`pilot seal --pass <n> [--max-joins <k>]`** fixes, on the user's word, how many of the known answers the lines must recover and how many answering cards a posing card may join at the median (3 unless given), with the joining rule. Refused once a line has been written, and never changed.
- **`pilot score`** runs when every item has its line. PASS or FAIL against the sealed marks; beside it, what the same cards' concept lines recover, a stricter and a looser joining rule, the stances used, the names the brain does not hold, every missed answer with both cards' lines, and the joins the brain does not record. Refused if the worklist or the vault's `superseded_by` lines changed after sealing.
- **`pilot status`** says where it stands.
- The pilot changes no card. `brain-mesh-gaps` gives the procedure and `FORMATS.md` the files.

## 1.39.4 (2026-12-12)

A proposed grouping is the user's call, and a command no longer re-reads every card.

Both come from the first use of 1.39.3 on the working vault. The session recorded 107 parents and proposed four new groupings for entries that had none. Three of the four came out under "No new concept", because few papers name them and no number hangs on them, and the ten entries under them said their parent "is not to be adopted itself", which read as a verdict and was only rule 3 applied to the wrong case. And each `staged parent` call took about three minutes there, against one second on Linux: every command opened and read all 17,800 card files, and on Windows each open is slow.

- **A proposal that other proposals go under is listed under Your call** when the rules would otherwise give it no card, with the numbers of the entries that would go under it and the two ways on: adopt it (under a parent, or `--top "<why>"` on the user's word), or give those entries another parent. What waits for it says "is your call". An entry to adopt that has no parent and has others waiting for it says how many and which, and names `--top`. A child of a proposal that has no parent says so.
- **A snapshot of card texts, on this computer only** (`index/.scratch/cache/cards.snapshot`, which git ignores). A command lists each folder once, takes from the snapshot every card whose size and modification time are unchanged, and reads only the rest. An entry is trusted only if it was read at least five seconds after the file was last written, so a rewrite in the same tick of the clock to the same length cannot be mistaken for the earlier text. On by default on Windows; `MESH_SNAPSHOT=1` turns it on elsewhere, `=0` off, `=report` says how many cards came from it. Never written in a vault whose `.gitignore` does not keep `index/.scratch/` out of git. On Linux it gains nothing and is off. The gain on Windows has not been measured: the first run still reads everything, and later runs should take seconds.
- Skills: `brain-mesh-access` and `FORMATS.md`.

## 1.39.3 (2026-12-10)

A parent that is itself a proposal, and a name another concept already holds.

Found when a session's plan for the working vault's proposals was read against 1.39.2. Seven of the parents it gave were themselves new concepts (a sub-note under a new odour note, a variable under the new concept it measures), which `staged parent` refused, so the plan could only be carried out in rounds or round the tool. And one proposal to be adopted on its own bore a name that an existing concept already had as an alias: the adoption went through with a warning and left two concepts answering to one name, an error `check` reported afterwards.

- **A parent may be another proposal.** `staged parent <n> <number or name of another proposal>` and `propose … --broader <a name already proposed>` record it; a circle is refused. The review list shows such an entry under "the proposed" parent with the parent's number, ready when the parent is to be adopted and is ready itself, and otherwise WAITS FOR ITS PARENT with the reason. `staged accept` takes merges first, then each level of parents before what goes under it, and leaves a child whose parent was not accepted with it. `adopt` and `under` name the way on when the parent given is still a proposal.
- **One name, one concept.** `adopt` refuses a proposal whose slug, title or alias is already a name of another concept, and says the two ways on: `adopt <n> into <concept>` if they are the same thing, or `--take-name` if they are different things, which removes that alias from the other concept. The review list says the same on a merge entry.
- Skills: `brain-mesh-access`, `brain-mesh-batch`, `brain-mesh-add-paper` and `FORMATS.md`.

## 1.39.2 (2026-12-10)

Proposed concepts are settled by four rules, which the tool applies and enforces.

1.39.1 made waiting proposals visible. It did not say how to decide them, and a list of names invites a decision by name. On the working vault a session sorted 109 proposals that way: 68 adoptions, none with a parent link, and 41 folds, 13 of them between different kinds of thing, which together would have left 57 value and condition lines on concepts that are not variables. The ontology there was already flat (344 of 478 concepts link to no other concept), and the plan made it flatter. Three things were missing in the tool: no way to adopt with a parent link, no way to put cards under a parent without making the term its alias, and nothing to stop a fold that moves numbers onto a non-variable.

- **The four rules.** (1) A proposal that is the variable of a `value::` or `when::` line stays a variable: adopted as one, at low priority when a single paper uses it, and folded only into an existing variable of the same quantity and unit. (2) A proposal that three or more sources name in their text is adopted, and folded only into a true synonym. (3) Any other proposal gets no concept: its cards are linked to a parent concept and the word stays in the prose. (4) Every adoption gets a parent link.
- **`adopt` needs a parent.** `adopt <name|n> --broader <concept>` or `--part-of <concept>` writes the link on the new card. With no parent it is refused. A parent recorded on the proposal serves. `--top "<why>"` is the user's word that the brain holds no parent, kept on the card as `- no_parent::`. `--low "<why>"` adopts at low priority. `adopt --all` leaves every proposal with no parent.
- **`under <name|n> <concept> ["<why>"]`, the third outcome.** No card and no alias: every card that linked the proposal links the parent, the prose keeps the word, and the name is recorded in `ledger/rejected-concepts.md` so it is not proposed again. Refused for a proposal that value or condition lines use.
- **Folds are guarded.** `adopt <name> into <concept>` is refused when value or condition lines use the proposal and the target is not a variable, or is a variable of another unit; and when the two are different kinds of thing, unless `--synonym` gives the user's word that they are one. A fold between two variables of one unit goes through with a warning to check they are the same quantity.
- **No value line is left on a non-variable by adoption either.** A proposal that value or condition lines use, but that was proposed as a concept, entity or technique, is the user's call in the list, with the cards that carry the lines: it is a quantity and is adopted as one (`adopt <n> --kind variable --unit <unit> --broader <concept>`), or the lines name the wrong variable and are corrected. `adopt` refuses it otherwise. On the working vault this is 5 of the 109.
- **The review list applies the rules and shows what each rests on.** For every proposal: the cards and sources that link it, the value and condition lines that use it as their variable, and the sources that name it in their text. Headings: merge (the same thing under another name), adopt as a variable, adopt (three or more papers name it), no new concept (file its cards under a parent), your call. An entry with no parent says NEEDS A PARENT.
- **`staged parent <n> <concept> [--part-of]`** records the parent on the proposal, for the session to do before it shows the list. `propose` takes `--broader <concept>` or `--part-of <concept>`, so the agent that read the passage says where the thing belongs.
- **`staged accept` carries out all three outcomes** (merge, adopt under the parent, file under the parent) for the numbers given, and leaves every entry that has no parent or has changed since the list was printed.
- Skills: `brain-mesh-access` states the four rules and what the commands refuse; `brain-mesh-add-paper`, `brain-mesh-batch`, `brain-mesh-concept-scan`, `brain-mesh-citation-index`, `brain-mesh-beyond`, `brain-mesh-housekeeping`, `FORMATS.md`, the README and the vault's `CLAUDE.md` follow them. An agent no longer proposes a term that only its paper uses and no value line needs.
- Concepts already in a vault are not changed. Proposals already waiting are sorted by the rules at the next `staged`; most will need a parent recorded before they can be accepted.

## 1.39.1 (2026-12-10)

Proposed concepts can no longer pile up unseen.

New concepts are the user's call, and nothing made the call happen. On a 116-source vault, 27 papers added one at a time over four days left 109 proposals unanswered: 1,456 cards linked names that reached no hub and no miner, and 93 handed-over hub facts waited on them. Each paper's report had asked about its own few. `check` warned and never refused, `sync` and `health` said nothing, the only limit was per paper, and `staged` printed names beside whatever shared a word with them.

- **The standing line.** `sync` ends, and `health` opens, with `Proposals waiting for the user`: how many proposals, the cards and sources that link them, the handed-over items that wait on them, and whether they are over the ceiling.
- **The ceiling.** With more proposals waiting than `proposal_ceiling` in `MESH.json` (30 unless set; 0 turns it off), no new paper is started: `id P`, `anchor` of a new source, the first `split` of a paper's cards and `progress` on a paper with none all stop, naming the review list. Only proposals of papers already extracted or integrated, and those in the ledger, count, so a batch of agents is never stopped half way. There is no flag to pass it: the user answers, or the user changes the number.
- **The review list.** `staged` now prints a numbered list and keeps it in `ledger/proposals.md`: each proposal's kind and definition, the cards and sources that link it, the nearest existing concept and why it is the nearest, and a recommendation. Fold where the name is an existing concept's but for spelling or number; the user's call where it looks like another proposal, belongs to four or more proposals ending in one word (one variable with those values may serve better), or is linked by fewer than three cards of one paper; adopt otherwise. Recommendations come from names and counts alone.
- **Answered by number.** `adopt <n>`, `adopt <n> into <concept>` and `reject <n> "<why>"` take a proposal's number, and `staged accept <numbers|all> [--except <numbers>]` carries out the recommendations to adopt or fold, leaving every entry that is the user's call. A proposal keeps its number until it is settled, so an answer to an earlier printing still holds. `accept` settles only what the list showed, as it showed it: a proposal made since, or one whose recommendation has changed, is left and named. Many adoptions made together load the vault once, not once each (part of issue #83).
- Skills: access (the session that sees the line shows the list; never change the ceiling or work round the stop), add-paper (steps 1 and 10), batch (register; merge step 1), housekeeping (item 14), FORMATS (`ledger/proposals.md`, `proposal_ceiling`), README, and the vault's `CLAUDE.md`.
- The version is 1.39.1 because 1.40.0 and 1.41.0 are taken by pull requests still open.
- Tests: 29 checks in a new section at the end of `tests/run.sh`; two older checks of `staged` read the new format.

## 1.39.0 (2026-12-08)

**Who set a priority is recorded, so the reading queue's "Marked high by you" and the Focus hold only the user's word; and `health` asks to clear an index entry only once a source with cards has replaced it.**

Priority is the user's statement, with one exception: the citation indexer judges a cited work's priority and gives its reason (`brain-mesh-citation-index` 4a). Both wrote the same `prioritised::` line, so nothing could tell them apart, and every output that reads priority took the indexer's calls for the user's.

- **The drift it catches.** Weekly maintenance on a vault of about a hundred sources found 101 reference cards set high, every one with a reason written by an agent while indexing, and none known to be the user's. The reading queue listed 30 of them under "Marked high by you: read these first", `health`'s "Focus: cards you set to high priority" counted them among its 116, `MAP.md`'s Focus line (which every session is told to steer by) named them, and `literature` called the same cards "set high priority while indexing". Two outputs disagreed about who decided, and the user's own path ("read these first") could be empty without anyone seeing it. A high priority also exempts a work from recency decay and adds to its score, so the indexer's judgement steered the queue under the user's name.
- **`priority … --indexer`** writes `- prioritised:: <date> <level> (indexer) — <why>`; without it `priority` now writes `(you)`. `--indexer` is refused on anything but a reference card, and `check` warns where a card that is the user's to rank carries an indexer's line. `relevance --apply` marks the lows it sets as the indexer's.
- **Older lines.** A line with no setter is the user's on any card but a reference card, and a priority set by hand in Obsidian (`build`'s "set without a reason" line) is the user's anywhere. On a reference card an older line is shown as "setter not recorded": it could be either, and most were the indexer's. Nothing is rewritten; `priority R#### high "<why>"` records one as the user's.
- **Reading queue.** "Marked high by you: read these first" lists only the user's; a new tier below it, "Set high, not recorded as yours", lists the indexer's judgements and the older lines, recorded judgements first, with a note counting the older ones. Every line in both tiers ends with who set it and the reason given. Scores and decay are unchanged.
- **`health`, `MAP.md`, `literature`.** The Focus lists only the user's highs, followed by a count of the rest ("Not recorded as yours: …"). `literature` heads its list with the counts by setter and tags each work.
- **Index entries whose work has been read.** `health` counted a work as read once a source held it, even a source only registered, with no evidence cards. Its advice, remove the index, would then take the abstract's concept links off the hubs with nothing in their place. It now lists only works held by a source with evidence cards, says which (`read as P###`), and counts the rest under "Not yet". On the vault above, 12 of 54 entries were of that kind. Housekeeping item 22 says the same.
- Skills: `brain-mesh-citation-index` 4a (always `--indexer`), `brain-mesh-access` section 5, `FORMATS.md` (Priority, The citation index), `brain-mesh-housekeeping` item 22.
- Tests: 11 checks in a new section, and two older checks updated to the new wording.

## 1.38.0 (2026-12-03)

**Fewer tokens for each paper, with the same cards: `split` writes what a card already settles, and `neighbours` says each thing once (issue #89).**

Measured on a vault of 65 sources with cards (7,054 evidence cards), a paper is about 17,000 tokens of text to read and about 47,000 tokens of cards to write. Two places spent tokens on text that code can produce, and neither needed a judgement.

- **`neighbours`: one line for each candidate, the calls explained once, a title printed once.** For one 97-card paper it printed 163,691 characters, about 41,000 tokens. 36% of that was three instruction sentences repeated under 485 candidates, and a third of the rest was the titles of 147 cards printed 485 times. It now prints `score, call, card, shared concepts` on one line, says what `DUP`, `LINK`, `PAGE` and `linked` ask at the top, and gives a candidate listed before by its id and `(above)`: 71,638 characters for the same paper, 56% less. The candidates, their scores and their order are unchanged, and the count at the end is the same.
- **No score floor was added, on purpose.** The first idea was to hold weak candidates back. The vault's own links say not to: of 499 direct links between evidence cards of different sources, the linked pair scores 0.42 at the median and under 0.3 for a quarter, and only 37% of linked cards are within the first five candidates of the card that links them. A floor at 0.5 would have hidden two real links in three.
- **`split` fills in an evidence card.** In a batch file a card may now give an anchor by its paragraph id (`- anchor:: b0042, F3b, p7`), or leave `anchor::` out where its `loc::` phrase is in exactly one paragraph; leave out the **Source:** line, which `split` writes from the anchors (authors and year, figure or table, the page of the anchored paragraph that holds the `loc::` phrase, the page link); take the conditions the batch shares with `- when:: default`, from `- when::` lines above the first card, its own line for a variable replacing the default; and leave out `updated:`. A phrase in several paragraphs or in none, and `default` with no defaults set, refuse the card with the reason. A card written in full is left as it is, and a card that does not say `default` inherits nothing.
- **What that is worth, and how far it can be trusted.** Replayed over the vault's existing cards, those lines are 12.4% of all card text, about 5,900 tokens a paper. One paper's 97 cards rewritten in the short form were 13.3% shorter (about 6,300 tokens), and `split` gave back every line of the originals but the Source line and the date. The page `split` composes equals the page of the hand-written Source line on 99.2% of 6,965 cards. It is the page of the anchored paragraph that holds the `loc::` phrase, the passage `build` highlights; taking the first anchored paragraph instead gave 95.1% and left two cards of a 97-card paper with a highlight that could not be placed. The `loc::` phrase is in exactly one paragraph for 96% of 2,728 one-anchor cards. The section is not composed: taken as the nearest standard heading above the paragraph, it disagreed with the hand-written line on about one card in seven (papers with no 'Results' heading, methods set after the discussion).
- **`cites:: none` only where the rule asks for it.** 2,274 cards say `cites:: none`; for 86% of them the passage cites no work or the card is the paper's own measured or derived result, where `check` asks for nothing. The instructions now say to write no `cites::` line there.
- `brain-mesh-add-paper` and `FORMATS.md` say all of this in the step that writes cards. Tests: 18 checks.

## 1.37.0 (2026-12-02)

**Open questions are searched for in the literature on purpose, and no experiment stands on one that has not been (issue #90).**

The method had every piece of a literature search: the ladder in `brain-mesh-gaps`, the Search log, `outside`, `report novelty`, staleness limits. Nothing drove them. On a 66-source vault seven of eight gap cards had never been searched, eight experiments stood as proposed with `check` asking nothing of them, and 67 of 88 open questions had no search on record. The failure that allows is an experiment that repeats a published paper.

- **`agenda [--due] [--all]`**: the search agenda. Every open question the brain holds (gaps, experiments not yet run, open hypotheses, tensions and contradictions between sources, findings one group holds, seeds), each with the year it was last known open (the newest source behind it), the experiments that wait on it, and its search state: never, a lead only, stale, searched with nothing found, or found and waiting to be read. Ordered by risk, with experiments on unsearched questions first. Contradictions whose sides lie in one source are counted apart, since no other paper can settle them. `health` and the close of `sync` give the count in one line.
- **`prior-art <id> [--search]`**: the search plan for one question, aimed at an answer. It dates the question, says what would count as an answer, and gives six routes in order: `forward` (the works citing the papers the question rests on), `authors`, `keywords`, `reviews`, `preprints`, `cited`. `--search` takes the first route itself: it asks OpenAlex who cites each paper behind the question since the question was posed, reads titles and abstracts, and ranks the works by the rarity of the question's terms each names and by how many of those papers it cites. Only DOIs and OpenAlex ids leave the machine, as with `forward`.
- **`prior-art add <id> nothing|answered|partly --routes … --where … --query … [--found …] [--note …]`**: one record for any kind of question. For a gap it also writes the Search log line, `searched::` and the status (`confirmed`, or `fillable`), with a `graded::` line. **`nothing` is refused unless two routes were searched, one of them `forward` where a paper behind the question has a DOI, and the exact queries are given.** What is found goes on the reading queue with the question as its reason.
- **The gate, in `check`.** A proposed or registered experiment whose question has no search inside the staleness limit gets a warning naming the question and the command. An experiment's question is carried by what it `tests::`, or, where it tests nothing, by the gaps it `addresses::`; a search of those, or of the experiment itself, counts. Where a search found work that may answer the question, the experiment is warned until it carries a `reviewed::` line dated after the search.
- **`brain-mesh-prior-art`**, a new skill: when to run a pass, the routes and why they come in that order, screening against the answer and not the topic, what each verdict does next, the brief for a search agent, and the wording rule ("no answer found in <where> on <date>", never "nobody has done this"). `brain-mesh-gaps`, `brain-mesh-experiment`, `brain-mesh-discover` and `brain-mesh-batch` point to it.
- No card format, Codes key or score changes. `ledger/outside.md` keeps its form, with the routes added to a line; records made with `outside add` count as before.
- Tests: section 90, 31 checks, with OpenAlex stood in for by fixtures.

## 1.36.0 (2026-12-01)

**A relevance filter for cited works, so the strays stop crowding the reading queue.**

A vault that has been running a while accumulates citations that have nothing to do with its subject: on the odour-coding vault, ImageNet, FaceNet, Adam, Google Vizier and "The scaling hypothesis" sit among the receptor papers, all cited once from one source's method cards. They crowd `literature --unindexed`, the reading queue and the indexer's attention.

- `relevance [core|topical|tool|off-topic|unknown] [--apply]`: how far each cited work overlaps the brain's subject, from two signals that fail in different ways — the topical concepts of its **own** indexed abstract, and the topical concepts of the cards that **cite** it. The second needs no indexing and no network, so it is available the moment `cite` makes the card, which is what makes the test usable on new references. "Topical" means any concept except the ones the user has set low and the categorical condition variables; rarity is deliberately not used, because in a vault built on one subject the commonest concepts are the subject's own.
- Bands: `core` (cited by three or more sources, kept whatever its abstract says), `topical`, `tool` (nothing of its own, but cited from a card about the subject), `off-topic` (nothing topical anywhere near it), and `unknown` for anything unindexed. **An unindexed work is `unknown`, never `off-topic`:** on the vault this was built for, reading a missing abstract as a negative answer would have discarded a third of the olfaction literature along with the machine-learning background.
- `--apply` sets the `tool` and `off-topic` bands to priority low with the reason on each card, which is the judgement `brain-mesh-citation-index` already makes the indexer's. **It deletes nothing**: a reference card records that one of the brain's sources cited that work, removing it would falsify the citation record, and `cite` would make it again. It never touches a `core` work, a source the brain holds, or an unindexed one.
- Skill: citation-index gains the order to index in (`unknown` works cited from a topical card first) and the warning not to read "no concepts yet" as "not about the subject".

Eleven assertions, including the two failure modes: an unindexed work must come out `unknown`, and a work three sources cite must survive having no concepts of its own.

## 1.35.2 (2026-12-01)

**Three ways the tooling was quietly wrong about what a source says: a font cipher, an F ratio read as a citation, and a CSV field read as a thousands separator.**

All three were found while merging papers into the odour-coding vault, and all three fail silently — they produce plausible text, plausible citations and plausible warnings, so a session that does not already suspect them will believe the output.

- **A PDF whose font subset names its glyphs `/G<hex>` is now decoded** (issue #75). PyMuPDF cannot resolve such a name and returns the glyph's code instead, so the body of the paper is anchored as a one-to-one substitution cipher while the headings, abstract and reference list, set in other fonts, come out correctly. `anchor` now reads each font's `/Differences` array and translates the affected spans; a page that uses no such font is read exactly as before. The cost of not doing it was not warnings but silence: `scan` found nine concepts in a paper that names dozens and then reported **To do: empty**, so the coverage ledger counted the source as meshed. **Re-anchoring is safe and worth doing:** paragraph ids come from the page geometry, not from the characters, so `anchor P### --force` on an affected source leaves every `^b####` id where it was and existing cards simply start matching their `loc::` phrases again. `anchor` also now says when fewer than 55 per cent of the characters it wrote are letters, in case a font it still cannot decode produces the same kind of text.
- **A statistic's bracket is no longer read as a citation** (issue #77). The citation tracer's fallback took every bracketed number for a reference, so `F(3,36)` cited references 3 and 36, `F(7,80)` cited 7, and `PLoS Genet 8(7)` on a citation line cited 7. One paper carried seven false `cited_at` paragraphs, which `check` then used to ask cards to cite works their statements do not rest on. A citation in running text is preceded by a space or punctuation, so the bracket is now ignored when a letter or a digit comes immediately before it.
- **A delimited file is read cell by cell** (issue #78). The thousands-separator regex also deleted the comma between two CSV fields whenever the next field had exactly three digits before its decimal point, joining them into one number: `pCI,3637.33,898.23` held 3637.33898 and not 3637.33, so `check` reported a correct value as "not found in the anchored source" — on some rows of a table and not others, which looks exactly like a transcription error in the card. `csv_numbers` and `check`'s own number reading now parse `.csv` and `.tsv` with the `csv` module; a real thousands separator inside a quoted cell is still stripped.

**The decoding runs only where the reader has not already done it.** PyMuPDF 1.26 and later resolve `/G<hex>` names themselves, and on those versions translating the text a second time scrambled it: a page reading "ANCHOR READS THESE WORDS PLAINLY" was anchored as "FNEFOR RTFRS TFTST WORRS PLFINLY". Anchored text is permanent, so a font's map is now applied only where its text is demonstrably still in codes: the characters that tell the two apart are those that are a code of the map and not a character it produces, against those that are a character it produces and not a code, and whichever kind the font's spans hold is what the reader returned. A tie leaves the text alone.

Tests: two hand-written one-page PDFs whose `/Differences` names `/G41 /G4E …`, one drawing the codes and one drawing the words, both asserted to anchor as the words, so the pair holds on any PyMuPDF whichever way it reads such a font; a paragraph holding both `F(1,2)` and a real citation `(3)`, asserted to trace only the latter; and a CSV holding `pCI,3637.33,898.23` and a quoted `"12,345.6"`. `mesh.py`'s three bracket-class patterns are raw strings: as plain strings they are an invalid escape sequence, which Python 3.12 and later report as a `SyntaxWarning` on every run, breaking any caller that reads the tooling's output.

## 1.35.1 (2026-12-01)

**Checksums as git keeps a file: a text source registered with CRLF or mixed line ends no longer shows as changed on every other copy of the vault.**

The drift it catches. The vault's `.gitattributes` (`* text=auto eol=lf`) makes git keep text with LF line ends. `anchor` recorded the checksum of the file as it lay on the registering machine, so a text file that arrived with CRLF or mixed line ends (a web page a browser saved, a table exported on Windows) was committed with different bytes from the ones registered. The copy that registered it kept its original bytes and checked clean; every fresh clone (another computer, a cloud session, a scheduled run) got a build error, "has changed since it was registered … restore the original file", which `sync` refuses to commit past and which no copy of the vault can act on. 1.28.0 tolerated line ends only for a list of data extensions, and only for a file converted wholly one way, so a supplementary `.htm` page with mixed line ends still failed. A weekly scheduled maintenance run found it; a table had needed re-sealing by hand for the same cause earlier.

- `seal` (and so `anchor`, `anchor --si`, `experiment run`) records the checksum of the file as git keeps it: for a text file, its LF text, with the mark `lf` on its line in `ledger/checksums.txt`. Text is what git itself takes for text (no NUL byte, no CR outside a CRLF pair, few control characters; the extensions `.gitattributes` marks binary never), whatever the extension.
- `build` re-records, once, each older checksum whose file still matches it byte for byte and that git would convert: the same file, verified at that moment, so this is not a re-seal. It runs on the copy that registered the file, which is the only one that can verify it, and says what it changed.
- `check` accepts any text file, by git's rule rather than the extension list, whose line ends alone differ from the checksum. Where an older checksum cannot be verified any more (the file holds the LF text a clone gets, and its line was written before 1.35.1), the error says that line ends may be the cause and how to settle it, instead of only "restore the original". A file sealed with the `lf` mark that no longer matches has changed, and gets the plain error.
- `seal P012 --again <file> --why "<how it was checked>"` records a registered file's checksum again, as git keeps it, and logs the reason in `ledger/CHANGELOG.md`. It is the user's decision (housekeeping, item 1), for a file they have compared with the original download.
- Skills: housekeeping item 1 (what to do with the new error), FORMATS (**The original is sealed**).
- Tests: new section 60 (12 checks), including one that sets the tooling's rule for text against git itself on nine kinds of file.

## 1.35.0 (2026-11-30)

**A new concept is swept across every source by default, and the sweep is owed until it is done.**

The owner asked that every new concept be meshed across all sources without having to ask each time.

- `adopt` dates each concept it makes (`- adopted:: <date>`, a record line) and links it at once on every card, in every source, whose own text already names it at the passage the card sits on: no reading is needed there, since the card already states the fact. `build` does the same on every run, for every concept (`resolve` reports it as "concept links on cards that already name them"). On the odour-coding vault this clears 61 of 199 concept-source scans outright and 217 of their 530 passages.
- `sweep [<concept>...] [--batch N]`: the passages left, for every adopted concept, in batches by source sized for one agent each.
- The sweep is owed until it is done: `check` warns on each adopted concept still named in passages no card covers, and `sync` ends with a **Sweep owed** line naming them. A `decided::` line in the source's scan file settles a passage, as for `scan`.
- Skills: access (every session: a session that adopted concepts is not finished while a sweep is owed), concept-scan (the sweep, owed and listed by the tooling), batch (the sweep before the next batch), FORMATS (`adopted::`), README schedule table.
- Tests: new section 59 (8 checks).

## 1.34.0 (2026-11-28)

**Integration that cannot be forgotten: every concept across every source and abstract, on the record, and the batch handover applied by the tooling.**

Built on 1.33.0 (PR #70, merged into `fixes`).

### Every concept across every source and every indexed abstract
- `build` writes `ledger/concept-coverage.md`, the record of which concepts have been looked for across which sources and indexed abstracts: for each concept, the sources and abstracts that name it, how many are meshed, and which are still to do. The last line of `sync` counts what is left.
- `scan --abstracts [<concept>] [--apply [--all]]`: concepts an indexed abstract names but its `concepts::` line does not link. `--apply` links those named in the title or a claim line; `--all` those named only in the abstract too. `- concept_decided:: [[concept]] — <why>` on a reference card settles a mention; `- abstract_scan:: title | claims | none — <why>` on a concept card limits where its mentions count (condition variables, everyday words), and the record lists each such setting.
- `adopt` backfills each concept it makes: linked at once on the indexed abstracts whose title or claims name it, with the sources that name it in passages no card covers listed for the sweep.
- `check` counts the abstract mentions neither linked nor decided.

### Connections resolved by default
- `build` makes the connections that need no judgement on every run, so every `sync`, every housekeeping routine and every scheduled maintenance run resolves them: the handover of each source whose extraction agent has finished (status extracted or integrated), and every concept an indexed abstract names in its title or a claim. It prints what it made and what is left for judgement. `resolve [--dry]` does the same on its own. `"auto_resolve": false` in `MESH.json` (or `BRAIN_MESH_NO_RESOLVE`) turns it off.
- `health` ends with the concept-coverage line and what `resolve` would still make.
- housekeeping: the routine and **Running it on a schedule** (a scheduled maintenance run now syncs, committing those connections and nothing else); access (the scheduled-run exception); README schedule table.

### The batch handover (issue #66, item 2)
- `handover <P###...> | --all [--apply]` reads the four handover sections of each extraction agent's progress note (hub facts, key figures, links to papers in the same batch, contradictions), says what is already applied, what is ready and what waits on a proposed concept, and with `--apply` writes the rest: hub facts into **What is known** with the evidence card, its source and the works it cites (and the `cites::` lines), key figures under **Key equations and figures**, links on the agent's cards, contradictions on the register. Applied items are recognised, so it runs again safely after more concepts are adopted.
- `check` refuses a source set `integrated` while its handover has items not yet applied.
- `handover` reads an item an agent wrapped onto indented lines, and a contradiction written `[[A]] against [[B]]: <the clash>`.
- The batch brief fixes the line format of each handover section; batch Phase 3 runs `handover --all --apply` after the build.

### Check
- A categorical condition value that links a proposed concept (`when:: [[species]] = [[anopheles-gambiae]]` before the species is adopted) is a warning, as every link to a proposal is, not an error (issue #72). Agents had dropped the condition from their cards to get past it.

### Skills
concept-scan (**Every concept across every source and every abstract: the record**), batch (handover line formats; Phase 3 steps 4 and 6; the backfill after adoptions), add-paper (step 9 in a batch; step 10.3, mesh the concepts the paper brought), citation-index 5b (concepts that arrive after a work was indexed), housekeeping item 23, FORMATS (`abstract_scan::`, `concept_decided::`, `ledger/concept-coverage.md`).

### Tests
New section 58 (27 checks). The other sections run with `BRAIN_MESH_NO_RESOLVE=1`, so each tests its own feature; section 58 tests the default.

## 1.33.0 (2026-11-27)

**The citation index read as a whole, and the method brought into line with how it is practised.**

Built on 1.32.0 (the reading queue, PR #60), with main's 1.31.0 (drift health can see) merged in.

### The synthesis pass (issue #63)

Indexing put each cited work on its hubs; nothing read the hundreds of abstracts together against the brain's own conclusions or its vocabulary.

- `literature --against [K014 X001 … | all] [--all]` sets every finding, tension, gap, contradiction and hypothesis against the indexed works that bear on it: works sharing its concepts, at least one of them specific (carried by no more than 3 per cent of indexed works, `literature_specific_share`), ranked by rarity, with the claims that name them. Without ids, a table of every synthesis card: bearing works, last check, works indexed since.
- `- literature_checked:: <date> — n read; agree [[R…]]; disagree [[R…]] (queued); answer …` records the check on the card. `literature` says how many cards have bearing works never checked, or indexed since their check.
- `literature --pairs [<concept> …] [--min n]` lists pairs of concepts that several abstracts claim together and no evidence card names together: relations the literature draws and the brain holds no evidence on, each a candidate open question for both hubs.
- `brain-mesh-citation-index` section 7: judge each bearing work (agrees, disagrees, answers, does not bear); queue what disagrees or answers at high priority; never change a card from an abstract; the ontology (missing concepts, definitions that do not fit their use, splits, merges, relations) proposed to the user as one numbered list; patterns no card holds reported, never written as findings.
- Section 2 names the open indexes (OpenAlex, Europe PMC, Semantic Scholar), says to record which services were reached, and says how to check a result before pasting it: the same work, and an abstract rather than page furniture, a citation line, a letter's opening paragraph or an editor's teaser.

### Console encoding (issue #64)

On a Windows console any command printing a character outside the code page crashed with `UnicodeEncodeError`, `sync` included, part-way and before its push. Standard output and error now print such characters as `?`.

### Checks

- A reference card whose heading no longer ends with its `title::` (the fields were corrected, the heading was not) is flagged, with the heading to use.
- A reference card held as the very source that cites it is flagged: a DOI swallowed from the citing paper's page footer makes a cited work look like the paper citing it.
- Contradictions may be of kind `attribution`: a source credits another work with something that work does not show.

### The skills, aligned with practice

Two audits of the session logs (2026-11-21 to 27) compared what was done by hand with what the skills say. The skills now say:

- add-paper: index every new cited work, not a selection; when a newly read work is already credited by other sources, check each credit against what it shows (contradiction kind `attribution`), and retire its indexed abstract.
- housekeeping: refreshing many hubs with agents (drafts outside the vault, applied by the session, definitions unchanged); merging concepts only after checking how the literature uses each; reference cards merged only when one work; undoing a wrong merge; leftover links to merged cards; a retracted cited work; and auditing practice against the skills after a long session.
- access: local edits left in the stash by a clashing pull; the Windows encoding crash; Windows scripting notes; Obsidian saving a stale copy over an edit; definitions, splits, merges and concept priorities are the user's, put as one numbered list; parallel agents draft outside the vault and start no agents of their own; the indexer may set a cited work's priority (as citation-index 4a already said, now consistent in brain-mesh, access and the vault `CLAUDE.md`).
- batch: no agents or forks inside an agent; a scratch folder per agent; a handover in the progress note under fixed headings (hub facts, key figures, contradictions, links, concepts proposed, condition values missing); write a card before linking it; resume a stopped agent by message; carry an approved run through without stopping between batches.
- FORMATS: `literature_checked::`; a pooled acquisition-software card where a vault's rules ask for one.
- README: the release process as practised: an issue, a branch from the newest release, numbering from GitHub, `upgrade demo-vault`, a pull request the owner merges.

## 1.32.0 (2026-11-27)

**One reading queue that every skill feeds, that looks forward as well as back, and that cannot go stale unnoticed; and the faults a batch of 35 papers found in the checker, the scan, the reference reader and the anchor.**

Built on 1.31.0 (chronology), which is built on main at 1.30.0 (computational studies).

### The reading queue (issue #56)

The queue only looked backwards: built from the reference lists of the sources already held, every suggestion was older than the paper citing it. The foundational exemption kept the classics at its head, the skills recommended papers through two hand routes that nothing checked (and some through none), and the hand-written table at its top rotted: a paper sat there as a high-priority read three days after it became a source.

- **`mesh.py queue add <doi | R id | "author year title"> --why "<what it would fill>" --from <skill or card id> [--high]`** is the one route onto the queue, for every skill. It finds the reference card by id, DOI, or first author, year and title, or makes one (from OpenAlex or Crossref when online, else from what it is given), sets the new status **`suggested`** (a skill recommends it; the user has not decided) unless the user has queued or skipped it, and appends `- suggested_by:: <date> [high] <who> — <why>`. Suggestions accumulate, and their number raises the work. `queue mark <ref> queued|skip` records the user's decision with its date; `queue` lists what is suggested and queued.
- **`outside add --found`** puts every DOI and reference card it names on the queue, with the check's note as the reason.
- **`mesh.py forward [P### …] [--since YEAR] [--max N] [--all]`** asks OpenAlex (free, no key; only DOIs and OpenAlex ids leave the machine) for the works citing each source, and keeps them in `ledger/forward.json` with the date of each source's search. Each work's reference list says which of the brain's sources it cites. With no source named it searches those never searched or searched over 30 days ago. Tested with stored fixtures (`BRAIN_MESH_FIXTURES`).
- **The whole of `ledger/reading-queue.md` is generated**, in three parts: **Suggested by the skills** (each work with every reason and who gave it, queued first), **Forward** (recent citing works the brain neither holds nor has decided on, ranked by the sources they cite, the concepts their titles name and their recency) and **Backward** (the lists as before). `build` turns each row of the old hand-written table into a suggestion on a reference card (`hand-written table`), drops a row naming a source already held, and keeps a row it cannot read at the top, which `check` names.
- **The foundational exemption is capped.** A work foundational only because two sources cite it, or one source in two paragraphs where its results rest, keeps at most half its score once older than two half-lives, and goes to a short list of its own, **Classics the brain cites but has not read**. A work someone marked (`foundational::`, `cited_count::`, priority high) keeps full weight.
- **Held means held.** `build` marks a suggested or queued work held, as well as a cited one, when a source has its DOI or its first author, year and title, so a reference card with a title mangled by a mis-parsed list no longer keeps a held paper on the queue. `check` warns of two reference cards for one work by first author, year and title when no identifier joins them, and `merge` carries the suggestions over.
- **Staleness is said.** `health`, and the last line of every `sync`, give one line: sources not searched forward, suggestions undecided and works queued with no PDF for over 30 days, and cited works not yet indexed from their abstracts. The queue opens with the same line, and MAP's Focus line gives the date of the last forward search.
- **Every skill uses `queue add` and nothing else**: access (section 3 and "At the end"), gaps rung 2, discover's outside checks and the genealogy miner, beyond, campaign downloads, citation-index, write and report; housekeeping uses `queue mark`.

### Indexing new reference cards before the sync

`cite` makes a card for every work a new paper cites, and those cards stayed unindexed until someone remembered the citation index. add-paper step 10 and the batch Close step now index the new reference cards from their abstracts (`literature --unindexed`; `brain-mesh-citation-index`) and run `forward` for the new papers before syncing; the access skill's "At the end" says so for every session; and the staleness line counts the cited works still unindexed.

### Fixes

- **#48** `check` called every `cites:: ref N` line an error although brain-mesh-batch prescribes the form until the merge runs `cite`; it is now one warning per source naming the cards and the remedy. Tests section 48.
- **#50** The duplicate check read a range as its lower bound, so `= 1 neuron` and `= 1 to 11 …` collided as an error that blocked the sync. A value line's ranges are kept whole, and `contradictions dismiss values:A~B "<why>"` records a judged non-duplicate of one source, which `check` honours. Tests section 50.
- **#53** `adopt <name> into <concept>` keeps each concept once on a line and drops empty items; `check` warns of a repeated or empty item on any link line; `tidy [P###|<id>]` mends cards already affected. Tests section 53.
- **#52** The scan reads the Methods after a reference list (the list's region ran on through a Methods heading glued to a running head), says it matches names and aliases only, and concept-scan tells a sweep agent to read a source's headings and methods list; `adopt` warns of an alias another concept owns or a two-letter acronym. Tests section 52.
- **#54** A concept with an ambiguous everyday name can be named narrowly: `propose` and `adopt` add only the aliases given, `- scan_names:: aliases` leaves the slug and title out of the scan, an alias written `=OR families` is exact, and a bracket in a name is a qualifier unless it holds an acronym. Tests section 54.
- **#49** `refs` reads Cell-style entries, numbered or not: the title to its full stop, the journal, volume and pages (with an `.eN` suffix) in their own fields, `et al.` kept, and `kind` inferred (preprint, software, book); Cell Press page furniture is stripped. Tests section 49.
- **#47 (in part)** `anchor` reads a two-column page whose lines sit at the same heights column by column, keeping full-width lines whole. Three-column pages, and the anchored text of a source already carded, are left open on the issue. Tests section 47.
- Tests section 56.

## 1.31.0 (2026-11-27): drift health can see

(Released on main while chronology, also numbered 1.31.0, waited in PR #51; both are merged here.)

Three more things `health` can see, all of them kinds of drift a card cannot show on its own.

- **Hypotheses the brain has moved past.** A hypothesis carries `deepened::` once `hypothesis deepen` has brought the brain to it. The queue lists any hypothesis never deepened, or deepened before the newest evidence card that shares a concept with it — the same staleness rule already used for concept hubs and mined cards. Until now a hypothesis was only asked about when a registered experiment sat on it.
- **Studies whose data or code moved after they were sealed.** `check` verifies a *run's* data against the checksums on its data-set cards. This queue covers the gap before the run: a registered experiment whose `uses::` data-set or code card has been updated since the seal, so the plan is sealed but what it would run on is not.
- **Citation-index entries whose work has since been read.** An indexed abstract is superseded the moment its work is read as a source; the entry should be retired so nothing rests on the authors' summary of themselves when the text is in the brain.

Also: `literature` counted indexed works over a different population from the one it reported them against (retired and now-read works included in one count and not the other), so a vault could be told that more works were indexed than are cited.

## 1.31.0 (2026-11-27)

**Knowledge has a date: the brain stops asserting what was only true when it was written.**

(Branched at 1.27.0 as 1.28.0, and renumbered twice as discovery campaigns (1.28.0) and the planning pack (1.29.0) reached main first under the numbers it had; built on main at 1.30.0, computational studies. A vault upgraded from main lost the `chronology` command and the `superseded_by`, `supersedes`, `asof` and `chronology_checked` handling while its cards kept those lines; upgrading to 1.31.0 restores them.)

A claim that no structure exists, that something has never been measured, or that a paper is the first of its kind is true as of its source's year and no later. The brain stored all of it flatly, so it went on asserting absences the field had since filled. Three of the vault this was built for turned out to be answered already, two of them by papers published within three years of the question.

- **`mesh.py chronology`** lists the claims with a shelf life, oldest first, read from the cards' own words: absences, firsts, limits of the day and counts of the day. Beside each it names the sources the brain has read **since**, that share most of what the claim is about. It also lists open contradictions whose two sides are years apart, which are progress before they are disputes, and the concepts whose evidence stops long ago. Only `claim`, `question`, `limitation`, `assumption` and `cited` cards are read: a method or an observation records what was done and does not expire.
- **`- superseded_by:: [[card]] — <what changed>`** settles one: the claim was right when written and later work overtook it. Not a contradiction, and it must not go on that register — nobody was wrong, the field moved. The inverse is `supersedes`, and the claim stays on its card, readable, no longer asserted.
- **`- asof:: <year>`** where a claim is older than the paper reporting it, so a review giving the state of play of an earlier year does not backdate everything it repeats to its own.
- **Every concept hub's generated block now gives the span of years its evidence covers and the newest source bearing on it**, so a hub reads as an arc rather than a heap.
- `chronology_stale_years` in MESH.json, 8 by default: five years is a long time in receptor structures and nothing at all in psychophysics.
- Hooked into the pipeline: `brain-mesh-add-paper` marks a shelf life as it cards one, `brain-mesh-gaps` dates a gap's framing before carding it, and `brain-mesh-housekeeping` runs `chronology` in the health check.
- **A card resting on a settled claim is warned about**, until `- chronology_checked:: <card> — <what changed>` records that it was reviewed. Settling a dated claim says the brain no longer asserts it; a finding that cites it as support does not stop resting on it by itself. This mirrors the retraction-dependants check, which exists for the same reason.
- **The synthesis layer has a date too.** `chronology` lists the findings, tensions, gaps and hypotheses whose newest evidence predates a source since read that bears on the same concepts. Not stale by itself — the newer source may say nothing about it — but not yet read against it either.
- Tests section 45.

## 1.30.0 (2026-11-27)

**Computational studies: specified from the whole ontology, sealed before they run, and documented line by line afterwards.**

- **`experiment sweep <H###|E###|concept ...>`** brings eighteen dimensions of the ontology to bear on a design: the claim and its rivals and theories; the gaps, contradictions and tensions it would settle; established facts it must agree with; what these quantities have measured before, with their spread and uncertainties; conditions already covered; methods that have measured them and their reach under the research profile; limitations and assumptions to control for; oddities that could confound it; open contradictions it must not assume a side of; quantities the sources define differently; data sets and code with their access and who has used them; how many independent groups are behind each claim; sources not read in full; what has been checked outside the brain; hypotheses and experiments already working on it; what rests on the claim; the nearest already-obvious next steps; and what the profile says the group can do.
- **`experiment new <H###|"question"|--from-proposal REC-04> [--bench] [--concepts a b]`** scaffolds the experiment card with that sweep written into a `## What the brain brings` section, the rivals' predictions, the data-set and code cards, and the limitation and assumption cards as a controls checklist. A campaign proposal the user has accepted can be promoted straight into a study. The card records `- swept::`, and `check` reports any heading of the sweep still left untouched on a registered experiment.
- **The card is computational by default**: Data, Code, Analysis plan (one primary statistic, named secondaries, a threshold), Leakage and circularity controls, Pipeline null, Registered predictions per rival, Decision rule. `--bench` adds levels, replicates and wet controls.
- **`experiment register E001`** checksums the analysis plan, registered predictions and decision rule into `ledger/registrations.txt` before anything runs. `check` errors when those sections move without an amendment, and warns when a registered experiment has no decision rule or was never sealed.
- **`hypothesis deepen <H###> [--write] [--concepts a b]`**, or `--text "<the claim>"` for a claim with no card yet, brings every pertinent card in the brain to a hypothesis before it is tested. It works out how far the claim reaches — the concepts it names, those its cited cards carry, those named by a head word, one and two steps through the concept graph, those that keep company with its core on evidence cards, and the rest of a topic it sits in — then files every card that scores against that reach under how it can bear on the claim: evidence, mechanisms and other routes to the same outcome, established findings it must agree with, limitations and oddities that could produce or hide the effect, open gaps and contradictions, theories, data sets and code, and the workbench cards already on that ground. A dispute or finding it finds brings the evidence on its sides with it, no one paper fills a role, and the cards the claim itself cites are always there. With `--write` the result replaces the card's `## Connections` section, every line ending `· bears: ?` until a reader replaces it with how the card bears; judgments already written survive the next run. `check` asks for a hypothesis under a registered experiment to be deepened, and then for every line to be weighed.
- **`experiment run E001 --from <folder>`** turns a finished run folder into a sealed own-result source: every code and configuration file copied in and checksummed, a `P###_MANIFEST.tsv` of every file with size and checksum (data included, without copying it), the git commit, the environment and the run time, and the complete output **anchored line by line** in `P###_text.md`, so a card can cite the line its number came from exactly as a card from a paper cites a paragraph. It refuses a run of an unsealed or since-changed experiment; `check` errors when a run predates its registration and warns when a run's data do not match the checksum on their data-set card.
- Registration refuses a frozen section still in the scaffold's own words, the seal is taken over link targets reduced to card ids so `build` expanding a link cannot break it (seals written by earlier 1.30 tooling are still accepted), and the generated `## Connections` section is left out of a card's own links, so a sweep cannot make every route look taken up.

## 1.29.0 (2026-11-26)

**Follow-on campaigns, the list of what is already obvious, credibility checks, and ranking by impact with what would unlock the rest.**

- **`mesh.py obvious <topic:slug | sources:P004,P005 | concept | id>`** lists what any competent reader would propose next, from the brain itself: the questions and limitations the papers state, the open questions several independent groups already share (axes such as species and preparation left out), what would settle the open gaps, contradictions and tensions, the findings resting on one group, and the standard moves. `campaign init` writes it as `OBVIOUS.md`; proposals name their nearest entry and must differ in kind, not degree.
- **Follow-on campaigns**: `campaign init <name> --sources P004,P005` scopes a campaign to named papers, with the rest of the brain as their literature; every proposal names the result it follows on from (`follows_on::`). Default lenses for a follow-on: sceptic, instrumentalist and transferer.
- **New lens `instrumentalist`** (the field measures the wrong quantity); lenses are marked adjacent or distant.
- **Scoring**: an originality axis (`campaign score --originality`); campaigns rank by impact by default among the proposals that pass the gates, with cogency below 2.5 and originality below 2 as gates; realism is reported, not ranked; `--rank composite` keeps the 1.28 ranking. Existing campaigns keep their ranking.
- **Proposal format 2**: **Prior and outcomes.**, **Nearest obvious entry.**, **Credibility checks.** (circularity and pipeline artefacts, with a pipeline null among a proof of concept's controls), `first_result::`, `paper_months::`, `needs::`.
- **What would unlock most**: the capabilities live proposals need that the research profile does not mark as had, with the impact they hold back, in `status`, meetings and the report. The report also gives independent convergence, the user's steers (`decisions.md`) and a Recommendation for the chair to write; meetings count survivors and suggest stopping when a round adds fewer than two.
- `campaign briefs` rewrites briefs from the current templates; with several campaigns running, `--campaign` is required. Discovery's proposal format (brain-mesh-discover section 5) gains the prior, nearest obvious entry, credibility and time-to-first-result lines.

## 1.28.0 (2026-11-26)

**Discovery campaigns: competing agents, hourly meetings, blind referees, registered proofs of concept.**

- **New document `brain-mesh-campaign`.** Three to five discovery agents, one lens each (recombiner, mechanist, sceptic, transferer, datascout), compete for proposals that score highest on impact, cogency and realism, and share everything else. A chair runs rounds of about 50 minutes and a meeting after each: fresh blind referees and a verifier score, the bottom half is cut (successive halving), merges and kills are recorded, a digest of the shared notes and new assignments go back to the agents. Agents write only in the campaign folder; the user gets one slate at the end and decides what enters the brain (`- miner:: campaign`).
- **`mesh.py campaign`**: `init` (campaign folder, one brief per lens, referee and verifier briefs, the user's constraints), `status`, `check` (proposal format, ids and owners, links to real cards, registrations, outcomes, download requests), `score` (1 to 5 on each axis, novelty, gates), `compare` (pairwise preferences, fitted by Bradley-Terry), `set` (merged, killed with the killer named, withdrawn, cut, final), `poc register|verify|replicate` (a preregistration sealed by its checksum before the code runs; result after registration; the verifier's rerun), `meeting <n> [--cut]` and `close` (REPORT.md: the slate, informative nulls, download requests by value over effort, scoreboard, credit).
- **Scoring.** Composite = geometric mean of the three medians × novelty (open 1, unchecked 0.8, partly 0.6, answered 0) × 0.9 until a reported proof of concept is replicated; a failed gate gives 0. Credit: own live composites, a quarter of those that build on an agent's work, one per evidenced kill.
- **Download requests** carry what they would settle, the brain needs they bear on and the proposals that need them, and are ranked by value over effort.
- **Checksums ignore line endings for text data files.** A supplementary CSV registered with CRLF endings came back from a clone with LF (the vault's `.gitattributes` keeps text in LF), and `check` called it changed; the original bytes and the file with its line ends converted now both match.

## 1.27.0 (2026-11-24)

**The citation index: the works a vault cites but has not read, indexed from their abstracts.**

A brain mesh holds a few papers in full and cites hundreds it has never read. Those citations are the field around the vault, already filtered by the papers the user chose. A reference card may now be indexed from its abstract, which turns that list into a map of the surrounding literature. (Branched at 1.22.2 and merged after main reached 1.26.0, so it is numbered above it.)

- **Reference cards** may carry `## Abstract` (verbatim, or a line saying why there is none), `## What it claims` (two to eight statements, each naming the concepts it bears on as links), and Codes `- concepts:: [[a]], [[b]]` and `- indexed:: <date> — <where the abstract came from>`.
- **An indexed claim is never evidence.** It comes from an abstract, not from text the brain has read and anchored: nothing may rest on it, and no finding may cite it. `FORMATS.md` states the rule.
- **Every concept hub lists the cited works about it**, with what each claims and who cites it, beside the evidence the brain has read. A work reaches a hub through its own `concepts::` line, so the hub shows the literature on that concept, not only the papers read.
- **`mesh.py literature`** ranks concepts by the cited works that bear on them against the sources actually read, so the thinnest coverage comes first; `literature <concept>` asks about one, and `literature --unindexed` lists the works still to index, by the source that cites them.
- **`beyond terms` reads the abstracts.** It mines the works a vault cites for phrases the ontology has no concept for, and read only their titles. For an indexed card it now reads the abstract and the claims drawn from it as well: a title is a few words, an abstract is where a term the field takes for granted actually appears, long before the brain reads the work. Unindexed works still contribute their title alone.
- **Priority on a cited work is the indexer's to set**, unlike a concept's, which stays the user's. The agent reading the abstract is the one who can see that a work is significant in its field, central to the vault's subject, or would fill a hole the brain plainly has. `mesh.py literature` heads its output with those works, most-cited first, each with the reason given: the reading list the index exists to produce.
- **`- concepts:: none — <why it bears on none>`** for a work the vault has no concept for and should not grow one for: a generic method, a tool, a study from another field. It is indexed for the record, reaches no hub, and `check` leaves it alone; the reason is required. A claim from an abstract that names no concept is now reported once a card, with a count, instead of once a claim.
- **A new skill, `brain-mesh-citation-index`**: where to find an abstract (held source → DOI/Crossref → PubMed/arXiv → search → say there is none), never to invent one, how to write claims from it, how to judge priority, and how to split a large run between agents that write only in `references/`.
- **`mesh.py literature --gaps`** names the concepts the cited literature covers and the brain has not read, leaving out those a gap card already names. That is the step that makes the index pay: section 5a of the skill says how to judge each one, and the distinction the index is uniquely able to settle — a concept a dozen indexed works bear on is a reading list; one they circle without answering is a research gap. The thresholds are `literature_gap_min` and `literature_gap_ratio` in MESH.json.
- A gap's priority stays the user's, like a concept's, even though a cited work's is now the indexer's.
- Tests sections 42, 43 and 44.

## 1.26.0 — 2026-11-23

`build` and `check` do each piece of work once and keep what they work out from unchanged files. On a twelve-source vault `build` falls from 34 s to 4 s and `check` from 13 s to 1.6 s (5.6 s the first time); at 36 sources, 91 s to 10 s and 47 s to 5 s. Every file `build` writes and every line `check`, `gaps`, `discover`, `scan`, `health`, `routes`, `facts`, `contradictions` and `independence` print is the same as before, compared on both vaults.

- **A quadratic pass in `build`.** To list the cards that cite each reference, every card's text was read again for every reference card: 495 references by 2,000 cards was two thirds of the build. They are now found in one pass.
- **Anchored material is read once per run, not once per card.** `check` squeezed the text and read the numbers of everything a card anchors, for each card; a deposited data file of two million numbers was read again for every card that cites it. Each paragraph, table and data file is now digested once, and a card's loc phrase and values are looked up in the pieces.
- **Kept between runs** in `index/.scratch/cache/` (not versioned, safe to delete, about 3 MB for twelve sources): a workbook's text cells, a data file's numbers (sorted, packed and compressed), the digest of a large file, and where each concept is named in each source. Each is reused only while the file's size and modification time and the tooling version are unchanged; a concept's hits are searched again when its slug, title or aliases change. So adding a paper or a concept costs the work for that paper or concept.
- **Duplicate checks** work out each card's signature and title words once rather than for every pair, and compare concept names in full only where difflib's quick upper bounds allow a match.
- **Ties are ordered by name** in `zoom`, `gaps`, `report` and `routes`. `zoom`'s "appears with" line could change from one run to the next, because ties were settled by the order of a set. Seven such rankings now use the same rule as the rest of the tooling.
- What still grows with the vault: loading the cards and the checks that compare cards with each other, about a quarter of a second per source for `build`.

## 1.25.0 — 2026-11-23

Marked PDFs leave git, and a card's **open page** link now lands on its highlight.

- **A fault this found.** A marked copy was saved with a setting that renumbers the PDF's objects, so the annotation number written into each card's link (`#page=5&annotation=412R`) named nothing in the saved file: the link opened the right page but did not go to the highlight. In a twelve-source vault none of 1,103 links matched. Each highlight a card links to now sits at a fixed object number, the size of the original's object table plus the card's own number, and the file is saved without renumbering. The number is the same on every computer and after every rebuild, and changes only when a card moves to another page. The first `build` rewrites the one link line in each evidence card.
- **Marked copies are built, not committed.** `build` makes `P012_marked.pdf` from the original, the cards and a side file, always starting from the original, so the result does not depend on what was built before. `.gitignore` lists `sources/*/P*_marked.pdf` (new vaults, and at `upgrade` or the next `build`), and the first `sync` stops versioning the copies an older vault committed; they stay on disk. In that vault the marked copies were 56 MB of the working tree and 156 MB of the history, a full copy stored each time a source's cards changed. History is not rewritten.
- **Your own annotations travel in a side file.** Highlights, underlines, strike-outs, squiggles, notes, typed text, pen strokes, boxes, ovals, lines and polygons that you add to a marked copy are read at the next `build` into `P012_annotations.json`, a small text file that is committed, and drawn again on every rebuild and in every copy of the vault. One you delete is removed everywhere; one added elsewhere arrives. An annotation of another kind (a stamp, an attached file) stays in that computer's copy, and before a rebuild replaces it the copy is kept under `index/.scratch/kept/` and `build` says so. Annotations the publisher's PDF already carries are not taken for yours.
- Whether a marked copy is current is recorded on the computer that built it (`index/.scratch/marked.json`, and inside the PDF), not in the versioned `index/marks.json`, which now holds only where each card is marked.
- `"marked_in_git": true` in `MESH.json` keeps marked copies versioned, for a vault whose owner only pulls and runs no tooling. `BRAIN_MESH_NO_MARK=1` skips building them, for a session that opens no PDF.
- After a pull on the computer where Obsidian runs, `build` (or `sync`) makes that computer's marked copies. A fresh copy of a twelve-source vault takes about a minute more on its first build.

## 1.24.1 — 2026-11-23

Figure and equation crops are WebP. In a twelve-source vault 264 crops took 48.7 MB as PNG, a quarter of the working tree and about 4 MB for every paper added; as WebP at the same pixel size they take 10.3 MB.

- **`figure` writes WebP** (`P012-F2c.webp`, `P012-eq4.webp`) at 300 dpi as before, at quality 80 (MESH.json `"crop_quality"`: 1 to 100, or `"lossless"`). It needs Pillow; without it the crop is a PNG as before. A panel the vault already holds as PNG is cut again as PNG, so the cards that embed it stay right.
- **Thin coloured lines are protected.** Lossy WebP halves the colour resolution, which fades one-pixel coloured lines. Each crop is compared with its rendering over the inked pixels, and one that would differ by more than a set amount (28 dB) is written lossless, every pixel kept. In the vault above that is 22 crops of 264.
- **`crops`** reports the room the crops take and what converting would save, and changes nothing. **`crops --convert`** (optionally for named sources, with `--quality N` or `--lossless`) writes each PNG crop as WebP, rewrites every embed and mention of it in cards, hubs, scan files and the user's notes, removes the PNG and logs the change. Then `build`. Git keeps the PNG in history, and `figure` can cut any crop again from the PDF.
- `scan` matches a figure or equation to its hub embed and its `not_key::` line by name without the extension, so decisions recorded under the PNG name still stand. `latex` reads a crop in either format. `*.webp binary` joins `.gitattributes`, in new vaults and at `upgrade`.

## 1.24.0 (2026-11-23)

Lists that grow with the vault are capped, and nothing is lost. An LLM reading the vault no longer pays for them at every build.

- **A hub's long list moves to its own page.** A concept card lists the first cards of each kind by title, as before. The rest used to follow on one line of links by id, and on a concept most cards name (`species`, `preparation`) that line had reached 15,000 tokens. Up to twenty are still linked on the hub; more go to a generated page, `index/hubs/<concept>--all.md`, which lists every card that names the concept by source and type. The hub links it with a count for each source. Every card is still one link from its hub, the cards' own links are untouched, and the page is removed when the list fits the hub again. On a nine-paper vault the largest hub falls from 62,000 to 19,000 characters. `"hub_inline"` in `MESH.json` sets the twenty.
- **`check` and `build` count warnings by kind once there are more than forty**, with an example of each kind. Every error is still printed. Every line is in `index/check.txt` after a build and under `check --all`; `"check_show"` in `MESH.json` sets the forty. Build output on the same vault: 13,400 characters to 3,600.
- **`gaps` prints the first eight rows of each section**; `gaps --all` prints every row.
- **`discover` with no miner named is an overview**: the top three signals of each miner on one line each. A named miner prints its details as before, and `discover --full` prints every miner in full. 85,000 characters to 15,000.
- `check --all` no longer takes the flag for a source id.

## 1.23.7 (2026-11-23)

Found while measuring how the tooling scales on a vault grown to four times its size.

- **A miner's scores no longer depend on which miners ran before it.** The rarity weighting every miner shares read a variable that the `links` miner reassigned, so every miner after it (`unify`, `recognised`, `limits` and the others added in 1.21.0) was scored with counts taken over another set of cards whenever `links` had run first. `discover links unify` and `discover unify` now rank `unify` the same way, and `zoom` and `routes` rest on the intended weights. Expect some scores in `discover` to move.
- **Scoring pairs of cards is about twice as fast on a large vault.** A card's own part of the comparison (its concepts, their summed weight, its title words) is worked out once for each weighting. `zoom` on 4,400 evidence cards: 14 s to 6 s, with the same output.
- **`routes` prints the same lines on every run.** The three techniques named in "obtained by" were picked in an order that varied between runs when counts tied.

## 1.23.6 (2026-11-23)

What the review of pull requests #41 and #43 found, each seen on real papers.

- **`check` is no slower for reading data files.** Reading workbooks and deposited CSV files had taken `check` on a twenty-source vault from 15 to 23 seconds: every workbook was opened a second time whenever a value was not found, whether or not the card had a `computed::` line, and every value was compared with every number of the file. A workbook is now opened once for both uses, its rows are read only for a card that has a `computed::` line, and a number is looked up in a sorted list. Back to 15 seconds, with the same warnings.
- **A work cited only by a supplement's list is read back as cited.** `ref_cites` did not read `ref S1`, so such a reference card dropped out of its paper's reference list, of the reading queue's counts and of every other reader of `cited_by::`.
- **A numbered protocol in a supplement is not taken for references.** A supplement's numbered list is kept only when at least half of its entries carry a year; otherwise `refs` leaves it out and says so. (A numbered algorithm in one supplement had become five reference entries.) A supplement's list is also parsed in its own style when that differs from the main list's.
- **Author-year entries.** A publisher's place (`Montclair, NJ: Author.`) no longer starts an entry, and APA's `Journal, 30(5), 342–361` gives journal, volume and pages.
- Known limits: an author-year list with no comma between surname and initials and no brackets round the year (`Buck L, Axel R. 1991.`) is read only in the PLOS and eLife forms; book entries give no publisher field.

## 1.23.5 (2026-11-23)

- **A trailing `DOI: https://…` no longer swallows the journal.** eLife ends each entry with a `DOI:` label before the link; the reader stripped the link but left the label, so the volume and pages stayed inside the title and 68 of one paper's 75 entries came out wrong. The label is stripped with the link, and the match is case-insensitive.
- **An entry whose year is followed by no punctuation is found.** `Abraham NM, Spors H … (2004) Maintaining accuracy …` (the Journal of Neuroscience style) has no stop after the closing parenthesis, so an unnumbered list in that style split into nothing. One paper went from no list found to 45 entries, 41 traced.

## 1.23.4 (2026-11-23)

- **eLife-style lists** (issue #45, same code path). `Alvarez-Melis D, Fusi N. 2020. Title. Journal 7:20.` has the initials against the surname like PLOS but a bare year with no parentheses, and the heading runs straight on into the first entry. All three now read: the run-on heading is recognised for an author-year list as well as a numbered one, and the entry parser takes the year in parentheses or bare.
- **Soft hyphens and zero-width spaces are ignored when reading references.** A PDF leaves them inside words (`Alvarez-­Melis`) and URLs, which stopped a surname, a DOI or the heading itself from matching. They are removed from the text the reference reader works on; the anchored text is untouched.
- On the three papers added to a vault today, `refs` went from unusable to 58 of 58, 15 and 75 entries, with 58, 3 and 56 traced to the paragraphs that cite them.

## 1.23.3 (2026-11-23)

- **Square-bracket citations are traced** (issue #44). The fallback that reads citation numbers from the text matched round brackets only, and one stray superscript was enough to stop it running at all, so a paper citing `[1]`, `[2,3]` traced almost nothing: Snitz et al. 2013 gave 1 of 58 references a paragraph. Square brackets are read too, and the font-based pass is trusted only when it found citations for a fair share of the list. The same paper now traces 58 of 58.
- **PLOS and BMC style entries are parsed** (issue #45). `Amoore JE (1977) Specific anosmia and the concept of primary odors. Chemical Senses and Flavor 2: 267-281.` has the initials against the surname, the year after the authors and a colon before the pages, and 14 of Snitz's 58 entries came out with no authors or no year. The authors are rewritten as `Amoore, J. E.` (with `; others` for et al.) and the colon as a comma, and the entry then goes through the author-year reader added for #5. An `In: … editors.` entry is an incollection. A classic numbered entry, whose year sits at the end, is untouched.

## 1.23.2 (2026-11-23)

Three reference lists `refs` could not read.

- **A numbered list run together in one paragraph** (issue #23). Some two-column PDFs come out as a few long blocks, `References 1. Dulac, C. & Torello, A. T. … 2. Belluscio, L. …`, and the heading sits in the same block as the first entries, so `refs` found no list at all and said, wrongly, that the list was author-year. A heading with the list run on after it now starts the region at that paragraph, and a list broken in two by the Methods is picked up in both places so its numbering continues. The paragraphs between the two parts count as text, so citations in the Methods are traced too.
- **Author-year lists** (issue #5), common in chemical senses, psychophysics and food science, are parsed: entries are split at a surname followed by initials and a year, the fields are read by moving the year to the end and reusing the same field parser (so journal, volume, pages and DOI come out as before), and the citing paragraphs are found by surname and year, `(Snitz et al. 2013)`, `(Haddad and Sobel, 2008)`, `Laska et al. (1999a)`, with the letter of `1999a` kept. Entries are numbered in the order printed, so `cite` and `cites:: ref N` work unchanged.
- **A supplement's own reference list** (issue #28). Its numbers mean its own works, not the main text's, so cards anchored in the supplement were told to cite the wrong papers. `refs` now writes it as entries `S1` onwards, traces the supplement's paragraphs against it (through `P012_SI.pdf` where there is one), and `cite` makes cards from `S` entries like any other. Reference numbers are carried as written throughout, and `S` entries sort after the main list.

## 1.23.1 (2026-11-23)

- **A panel with a second y axis is no longer read silently through the first** (issue #15). `figure` calibrates one y axis per box, taking whichever side carries more tick labels, so in a panel with a left and a right axis every series was converted through one of them and the other came out wrong, with nothing to show it. It now detects numeric tick labels on both sides of the plot area, prints both ranges, says in the CSV header which axis the values went through, and flags every row with a y value ("second y axis: verify this series' scaling"). Read the panel once per axis, with a box that takes in only that axis's labels, or pass `--ycal value@position,...` for the axis you want: a calibration given by hand is trusted and the flag goes.

## 1.23.0 (2026-11-23)

- **A summary the authors computed from a data file is recomputed from its rows** (issue #30, the part left open). A mean or an s.e.m. the paper prints sits in no cell of its deposited source data, so `check` could only report "value not found". A card may now say how the number was made, `- computed:: <op> of <column> [where <column> = <value>] [in <sheet or file>]`, with `mean`, `median`, `sum`, `count`, `min`, `max`, `sd` or `sem`. `check` reads the file (`.csv` and `.tsv` directly, a workbook through openpyxl), recomputes the number and compares it with the value: the paper's own summary is now checked against the rows it rests on, and when they disagree the warning names both numbers. A line `check` cannot read leaves the value unchecked and says why. Columns and sheets are matched ignoring case and punctuation; anything after ` — ` is a note.
- **A deposited `.csv` or `.tsv` is read at full precision**, like a workbook since 1.22.1: a value the card rounds from it is confirmed within half a unit in its last decimal place. A number printed in the running text still has to match as printed.

## 1.22.2 (2026-11-23)

Three false alarms cleared and a title that keeps its capitals (issues #31, #36, #39, #40).

- **`check` reads a value's number before its note** (issue #31). The value of a `value::` line is now the first number that stands on its own before the note in brackets. A digit inside a label or name (`pEC50`, `OR1A1`, `GCaMP6f`, `TM5`, `C6–C25`) is not a value, so `= unchanged (pEC50 of R-carvone at OR1A1)` and `= pEC50 −6.29` no longer warn "value 50 not found in the anchored source". The same reading is used when the value is compared with the card's prose. A unit may still follow the number (`5 nM`, `5nM`, `25%`).
- **`propose` keeps the capitals an alias spells** (issue #36). Without `--title`, the title is made from the slug with each word cased as an alias spells it: `propose gnrh-neuron … --alias "GnRH neuron"` gives "GnRH neuron", `class-i-film` with "class I films" gives "Class I film", and "cAMP reporter assay" keeps its small first letter. Nothing is lowered. A concept note made by hand in `concepts/` is titled the same way.
- **A dismissed pair no longer warns as unlinked parallel results** (issue #39). A `values:<card>~<card>` key dismissed on the contradictions register, in either order, settles `check`'s parallel-results warning for the pair, and the dismissal says so. `contradictions dismiss values:<card>~<card> "<why>"` now also takes two results with the same variable and conditions in different sources whose values do not clash, which could not be dismissed before and could only be cleared by a link.
- **A lookup resource does not group its users** (issue #40). A data-set card with `- role:: lookup` (a chemical database, a supplier's catalogue, a compendium) is left out of the independence grouping, directly and as the parent of a derived data set. `independence` names the lookup resources two or more of the sources use as not counted, and `check` questions a role other than `data` or `lookup`.
- Open: #5, #15, #23 and #28 are untouched. Of #30, CSV, TSV and workbook files are now read (1.22.1); a `computed::` line for a mean or other summary taken from a data file is not done.

## 1.22.1 (2026-11-23)

`check` reads the source-data workbooks a card is anchored to (pull request #38).

- **`check` reads source-data workbooks** (issue #37). An `SI-…` anchor to an `.xlsx` or `.xlsm` file was never read, so every value anchored to a paper's source data warned "not found in the anchored source" (77 in the odour-coding vault). With openpyxl installed (an optional dependency, like PyMuPDF), its text cells join the anchored text, so `loc::` phrases and labels are found, and its numeric cells are matched exactly or, since a cell holds full precision, within half a unit in the last decimal place the card prints (a cell of 0.8230456 confirms 0.82). Rounding is accepted only for workbook cells; text sources still need the printed number. A mean or other summary the authors computed from the rows is in no cell and still warns: anchor the passage or legend that prints it, or mark the value derived. Without openpyxl nothing changes. In the odour-coding vault the warnings fell from 77 to 45.

## 1.22.0 (2026-11-23)

What the ontology cannot name: found by comparing the brain with something outside it.

- **`beyond terms`** (no network): phrases and acronyms that two or more independent groups of sources use in their anchored text, and phrases in the titles of the works they cite, that no concept names. Each comes with its count, its sources, the concepts beside it and a paragraph to read. A piece of a longer concept name, a paper's furniture (competing interests, funding, repeated page headers) and stock statistics phrases are not raised; `"beyond_stop"` in `MESH.json` adds a vault's own. A concept or `topic:<slug>` narrows it to the paragraphs that name it.
- **`beyond pointers`** (no network): paragraphs where a source itself points outside the brain, to another field ("by analogy with", "as in vision", "originally developed for", "has transformed") or to what a question would take ("future work could use", "would require").
- **`beyond probe`**: any list of names from outside (Claude's own map of a topic, MeSH headings, a review's headings, a web page) sorted by where each stands in the brain: a concept already; in the sources' text with no concept; only in the titles of cited works; nowhere in the brain. Names are matched across case, plurals, British and American spelling, hyphens and joined words, and inverted headings ("Receptors, Odorant").
- **`beyond wiki`**: the same for the Wikipedia articles of some concepts or of a topic's leading concepts, the links of each article's opening section first; plus the links Wikipedia makes between two concepts the brain has and does not connect, the ties the brain makes that neither article does, and with `--family` the other members of an article's categories. The article is the one named by `- wikipedia::` on the concept card, else found by title, slug, alias or search; a name several articles share is said. Pages are cached in `ledger/beyond/wiki/`, which syncs, so a copy with no network uses what another fetched; with neither, the command says how to go round. Only titles are sent.
- **`beyond works`**: a list of works from outside (a review's reference list, related or citing articles), by DOI, PMID or title, sorted into sources already, cited and held, cited and not held, and unknown to the brain.
- **`beyond judge`** and `ledger/beyond.md`: a verdict on a term, a pair, a paragraph or a work (`skip`, `concept`, `alias`, `lead`, `tool`), recorded with where it stood that day, so it is not raised again. **`beyond`** alone lists the comparisons made, the topics never compared, and what was added since has moved: a lead or tool a new source now names, a term set aside that twice as many sources now use, a proposal not yet adopted. `discover --recheck` prints the same.
- **Tools from other fields.** `outside <need>` now ends with the cross-field question (the problem said without this field's words; which fields have it; what they use) and lists the outside tools kept for that need; `routes` names the tools kept for the import pass; `routes --readiness` counts the topics compared with an outside map.
- New skill `brain-mesh-beyond`: the frames, a session, what each class means and what to do, the import pass by the form of the problem, Wikipedia, and the recheck. `brain-mesh-discover`, `brain-mesh-access`, the map, the loader and the README point to it.
- Not done: the tooling fetches Wikipedia only. MeSH headings, related and citing articles come through the session's literature connectors or web tools and are compared with `probe` and `works`. A name is matched as written, so a synonym the brain files under another name reads as absent until it is an alias.

## 1.21.0 (2026-11-23)

Discovery matched to the ways a paper makes a contribution, focused by what the user can do, checked outside the brain, and kept current as sources arrive.

- **Fix: `discover` and `zoom` crashed** (`TypeError: 'str' object is not callable`) in any vault holding a contradiction candidate not yet on the register. A loop variable in the contradictions miner overwrote a helper the later miners call (since 1.13.0; the demo vault has no unlogged candidate, so no test met it). Tested now.
- **The lens.** One index of the ontology, built once per run and read by every new miner, route and verdict: the techniques each result was obtained by (through `obtained_by::` and the method card's technique concept), which techniques measure each variable, the systems (species, preparation) each card was observed in, the data it uses, the limitation cards against each technique, the independent group of each source, what rests on each card, and which sources cite which works.
- **`routes`.** Twenty routes to a contribution, each a checklist of ingredients read from the lens: resolve-contradiction, unification, joining-literatures, pooling, framework, fill-gap, decisive-test, mechanism, extension, replication, scale, tool-transfer, concept-transfer, new-phenomenon, overturn-assumption, existence-proof, new-method, new-model, new-resource, translation. `routes [topic:<slug> | <concept> | <id>] [--route r] [--reach in|partner|unclear|out|all] [--budget n]` lists the opportunities, best first: each open need under the route it feeds, with the ingredients present, missing and not coded, its reach, the next step and the proof the route needs. `routes --list` describes the routes. `zoom` shows the routes in reach per topic.
- **Nine miners** feed the routes that had none: `unify` (one driver of several outcomes; one form fitted to several quantities), `tools` (a technique that measures a variable elsewhere and that an open question's evidence never used), `mechanism` (relations never tested by intervention), `recognised` (open questions two or more independent groups state themselves), `cornerstones` (much built on, thinly supported), `bottlenecks` (techniques carrying limitations; variables never measured), `ceilings` (one score across methods), `data` (open data only its source has used; data that questions turn on and that is closed), `limits` (stated impossibilities). Three reading passes: import, limits, application.
- **The research profile.** `PROFILE.md` and `mesh.py profile`: the techniques, organisms and preparations the user has, can reach through a partner, or cannot use; the designs they run; the data they can access; what they bring; where they could apply a finding. A mark on a broader concept covers the techniques under it. Every opportunity gets a verdict (in reach, with a partner, unclear, out of reach), the best of three ways of doing the work: from the published record, by reanalysing data its cards use, or by measuring again. The profile is the user's statement, like priority; nothing out of reach is dropped.
- **Outside the brain.** `outside <need>` prints the brief for checking one need against Claude's own knowledge of the field and then the literature: the sources with their DOIs, search terms from the concepts and aliases, and a question for each ingredient the ontology lacks. `outside add <need> nothing|answered|partly|lead ...` records what came back in `ledger/outside.md`; a `lead` is what Claude believes without a source. `routes` counts a need checked and found open as having the ingredient `outside`, and asks again when the check is stale. Nothing from outside goes onto a card until its source is carded.
- **Contingent on the brain, and updateable.** Nothing discovery shows is stored as a result. `routes --record` keeps what the routes showed; `routes --changes`, also printed by `discover --recheck` after new sources, says what moved: opportunities a new source or card brought, ingredients that arrived or went, reach that changed, signals set aside that a source added since reopens, and what is gone. A rejected signal now comes back into `routes`, `zoom` and the frontier report when a source added since bears on it, as `discover` already showed it.
- **`routes --readiness`**: how much of each dimension discovery reads is coded, and which routes each limits.
- Signals mostly about low-priority concepts are never raised as opportunities.
- `brain-mesh-discover` is rewritten around the session loop (zoom, routes, verify, supply the missing ingredient, check outside, propose, record), with what discovery reads from the ontology, the research profile, the routes, the outside check and the changes after new sources. The other skills, the README and the vault's `CLAUDE.md` point to it.
- Not done: the tooling cannot tell whether a technique can set a variable (only whether it measures it), so `mechanism` cannot say whether the intervention is within the profile.

## 1.20.2 (2026-11-22)

Three false alarms of `check` met in a six-paper batch (issue #34).

- **Duplicates read the value's number, not a digit inside a name** (issue #34). The duplicate test compared the first number in each card's value; in `= unchanged relative to consOR1` that was the `1` of `consOR1`, and two values with no number at all compared equal. A number must now stand on its own (not inside `consOR1`, `TM3` or `6x55`), and two values with no number are the same only when their words are. `split` uses the same test when it skips a card that duplicates one already written.
- **A reanalysis is not a duplicate of the card it bears out.** A card of Claude's own recomputation from a source's data (`origin:: claude`) that `supports::` or `replicates::` a card of the same source repeats that card's number on purpose: a trial file reproducing a paper's d′ of 2.02, for example. `check` no longer calls it a duplicate. The same card in the authors' voice still is.
- **Near-identical concept names can be told apart.** The warning asked to "say in each definition how they differ" but never read the definitions, so `class-i-odorant-receptor` and `class-ii-odorant-receptor` were warned of forever. When each definition links the other concept, the pair is taken as told apart; the warning now says so.

## 1.20.1 (2026-11-22)

Lessons from a six-paper batch with parallel agents (`brain-mesh-batch`, `brain-mesh-add-paper`).

- **The verifying agent's brief** is written out: every observation and model card and a sample of 20 others against the pages and data; an independent recomputation of everything the extractor derived. It may also correct the paper's `P012_refs.md` and figure data files, which a verifier needed and was not allowed to fix.
- **While the agents run** the launching session runs no `build`, `mark`, `sync` or `upgrade`, commits shared files by path if it must, and asks the user to pause Obsidian Git.
- **Registration lists every unit**, including Extended Data, the reporting summary, a peer-review file and source data. An agent found a reporting summary that contradicted the Methods and that registration had not listed.
- **`species` and `preparation`** are seeded as the categorical condition variables every card's `when::` lines need. Agents had each proposed their own.
- **Propose sparingly.** About 100 concepts were proposed for six papers, many of them method detail; more than about 15 for one paper means the bar is too low.
- **Extended Data anchors** use the main PDF (`F6a, p32`): eleven cards had pointed them into the supplementary PDF, a peer-review file.
- **References.** Agents may cite by number (`cites:: ref 12`) where they write a reference list by hand, and the merge runs `cite P012 --update` (1.20.0).

## 1.20.0 (2026-11-22)

- **`cite --update` applies a checked reference list to the cards made before it was checked** (issue #27). In a batch, `cite` runs at registration, before the extraction agents correct each `P012_refs.md`, and `cite` never overwrites a field. With `--update` the checked list becomes the truth for the cards only this source cites, and is not applied to works held in the brain:
  - their fields and heading are rewritten from it;
  - a card that turns out to be another card's work is merged into that card, which keeps its citations and links (`merge`);
  - a citation that has moved to another card is taken off the old one.
- **A reference carrying the citing paper's own identifiers is refused** (issue #26). This covers its own DOI, or the reference card of the paper itself. `refs` also strips the page furniture that put them there: page counters ("6 of 6"), publisher download stamps (with the reader's IP address), author-manuscript running heads, and the paper's own DOI.
- **`cite` links `- cites:: ref 12 — …` lines** in the source's cards, cited cards included, to the card of reference 12. A card written before the reference cards existed can cite by number, for example in a paper whose reference list is written by hand (issue #23).

## 1.19.0 (2026-11-22)

Discovery by progressive disclosure: the brain as a hierarchy, revealed on a need-to-know basis.

- **`zoom [topic:<slug> | <concept> | <id>] [--budget n] [--explored "<note>"]`.** Each level fits in about n tokens (1,000):
  - `zoom`: the topics, hottest first, with their size, findings, open contradictions and gaps, signals and when each was last explored; where topics meet and where no card joins them; the strongest signals.
  - `zoom topic:<slug>`: its concepts ranked by need to know, its findings and open questions, the signals inside it, and its joins to other topics with the concept pairs that make them.
  - `zoom <concept>`: hub facts, relations with their basis, broader and narrower concepts and what it appears with, the conclusions that hold it, its signals, its evidence and the parts of sources not read in full.
  - `zoom <K | X | V | G | H | T | S | E id>`: what it says, its sides or support with values, ways out and what would settle it, what works on it, its history.
  - `zoom <evidence id>`: the card, its codes and the passage on the page. `zoom <P012>`: the study profile, claims, the topics its evidence falls in and what was not read.
- **Topics** are computed: concepts tied by the cards that hold them together (each card weighted 1/(k-1) for k concepts) and grouped by the Louvain method, in a fixed order so the same brain gives the same topics. A `broader::` or `part_of::` link ties a concept to its parent as strongly as the strongest pair, so a curated hierarchy wins. Low-priority and count concepts are left out, so a vault's generic vocabulary never organises it.
- **Heat** is need to know: the open contradictions, tensions, gaps, hypotheses, seeds and unfinished experiments holding a concept, plus each miner's ten best fresh signals by rank; doubled for a high-priority concept (1.5 elevated); halved when it was explored and nothing holding it has changed since.
- **`--explored "<note>"`** records a branch worked in `ledger/explored.md`. `discover --focus topic:<slug>` mines a whole topic.
- `brain-mesh-discover` now works top-down (**Working top-down**): the hottest branch, the miners inside it, down only where a signal survives, a shortlist, the branch recorded; one subagent per branch where the session can start them. The access skill, the map, the README and the vault's `CLAUDE.md` point to `zoom` for exploring and `ask` for answering.

## 1.18.1 (2026-11-22)

- `split` gives each new card's duplicate check its own temporary file (`index/.new-<card id>-<process>.md`, removed even on error), so extraction agents can split their batches at the same moment. Before, every process used `index/.new.md`: two agents splitting together could read each other's card, or crash (on Windows, "file in use") with a batch left unwritten. `init` and `upgrade` ignore `index/.new*.md` (issue #25).

## 1.18.0 (2026-11-22)

A small context: a session can navigate, extract from and mine a large brain without filling its context with cards it does not need.

- **`ask "<question>" [--budget n] [--concepts a b] [--source P012]`**: what the brain holds on a question, best first, in about n tokens (2,500 unless set). It finds the question's concepts by name or alias (British or American spelling, plurals) and any card ids it names, then gives: those cards with their opening lines; the brain's conclusions (findings, tensions, contradictions, gaps, hypotheses, theories) with their grades; the definition and facts of the concept hubs the best evidence holds; the relations among the concepts with their basis; the most relevant evidence cards; and the parts of the sources holding them that were not read in full. A named card's own sides and support come first. Ranking weighs rare shared concepts, holding all of them, words in title and prose, the kind and status of each card, how much synthesis cites it, and priority.
- **`find` ranks by relevance**: the concept named first, then cards with the words in their title or linking the concept, findings and observations before background; 25 shown.
- **Short views.** `show` cuts a long generated list or `## Linked from` section to its first lines with a count; for a concept it gives the prose and Codes and the 15 cards that use it most. `--all` prints everything. `table` shows the 25 most relevant rows, taken from each source in turn (`--limit 0` for every row; `--out` saves them all). `place P012` groups a source's evidence by the finding, tension, gap or hypothesis it bears on (`--by-card` for the old layout). `facts` lists the 30 most relevant evidence cards. On the odour-coding vault: `show odour-intensity` 6,500 tokens to 2,200, `show P001` 9,700 to 2,300, `place P003` 11,400 to 2,500.
- **The main skill is split.** `skills/brain-mesh/SKILL.md` is now a 3,700-token map (card families, ids, grades, links, navigation, rules) that every session reads; the card formats, word for word, are in `skills/brain-mesh/FORMATS.md` (9,900 tokens), read before writing or changing a card. A session that only reads the brain saves about 9,000 tokens.
- **Context rules** in `brain-mesh-access` (section 2, **Keeping the context small**) and in the vault's `CLAUDE.md`: query through the tooling, never read a hub or `index/` whole, go down the layers only as far as needed, and hand wide sweeps to subagents that return only their conclusions. `brain-mesh-discover`, `brain-mesh-concept-scan`, `brain-mesh-write` (long drafts) and `brain-mesh-housekeeping` (audits) say how.

## 1.17.1 (2026-11-22)

Review fixes for 1.17.0 (linked files).

- **Other copies of the vault get linked files back.** Stopping tracking a committed file makes git delete it from every other copy at its next pull. `sync` now restores, after the pull, each linked file still in the history, checking an original against its recorded checksum; `linked --restore` does the same by hand. Without this, `linked --all` on one computer took the large PDFs out of every other copy, cloud sessions included.
- **An absent linked file is a note, not a warning.** It is true of one copy only, so counting it made `MAP.md` and `index/stats.json` differ between copies and each sync commit them back and forth. `check` prints it as a `note` line, uncounted.
- A marked copy's checksum is no longer recorded in `ledger/linked-files.md` (it changed with every rebuild, rewriting the ledger each time).
- `build` makes the standard folders when they are missing. Git keeps no empty folders, so a fresh clone could lack `data-sets/` or `code/`, and the test suite failed on a fresh checkout of this repository.

## 1.17.0 (2026-11-22)

- **Large files are linked, not committed.** A source file over the vault's size limit (`large_file_mb` in `MESH.json`, 10 MB unless set), whether an original PDF, a supplementary PDF or data file, or a marked copy, is kept out of git: it stays in its source folder, so every command and Obsidian work as before; it is listed in a managed block of `.gitignore`; and `ledger/linked-files.md` records its size, checksum and where to get it again (the DOI page, or "rebuilt by build" for a marked copy). `anchor` and `build` link such files as they write them, and `sync` links any it finds before committing. Large marked copies, rewritten whenever a source's cards change, no longer add a full copy to the history each time.
- New command `linked`: list the linked files; `linked --all` links the large files of a vault that had them before; `linked <file> --from <url>` links one by hand or records where it can be had; `linked --verify` checks that every linked original is present and unchanged. `check` names a linked original absent from this copy of the vault and where to get it.
- `sync` refuses to commit a binary file over the limit outside the source folders, naming it (text files are always committed), and `init` and `upgrade` add `ingest/` to `.gitignore` as the drop folder for papers and supplementary files waiting to be anchored (issue #22).

## 1.16.2 (2026-11-22)

From the first run of the reports on a real vault.

- `report methods`, **What existing data might answer**: each open question now lists first the data sets its own card points to (named on it, or used by the evidence cards it links through `uses_data::`), whatever their access, and only then the accessible data sets that share two or more concepts with it. Matching by concepts alone missed the data a gap card itself cites when each data set shared one concept with it.
- `report causal` and `table relations`: a contradiction or tension that holds both concepts of a relation is listed as "both concepts appear in V001", not "contested in V001". Holding both concepts does not make the card a dispute about that relation.
- A command whose output is piped to a reader that stops early (`... | head`, `... | grep -q`) now ends quietly with exit code 0 instead of a `BrokenPipeError` traceback. One test failed now and then for this reason.

## 1.16.1 (2026-11-22)

- `sync` with nothing new to commit now pushes any local commits the branch holds, such as the one made by finishing a rebase after a conflict, as sync's own message asks. Before, it reported "up to date" and left them unpushed (issue #21).

## 1.16.0 (2026-11-22)

Reports: eight dated documents assembled from the cards, for deciding what to do next.

- **`report <kind>`** writes `reports/<date>-<kind>.md`, every line linked to the cards it rests on, with a **Reading** section for Claude's judgement that a rerun on the same day keeps. `report all` writes the seven that need no argument; `report` lists the kinds and what has been written; `MAP.md` links the latest of each kind.
  - `frontier [--focus concept] [--top n]`: open contradictions, tensions, gaps by rung, hypotheses with no experiment, experiments not yet run, seeds and the strongest discovery signals, ranked, each with what would settle it and what works on it.
  - `contradictions [V001 X001 ...]`: a dossier for each open or explained contradiction and tension: the sides as an evidence table, what differs between them (conditions, methods, designs, samples, definitions, independence), what the miners point at, ways out, what works on it, decisions so far.
  - `theories`: each theory against each finding, what separates them, pairs nothing separates, findings none explains, discriminating predictions; with no theories, the claims a theory pass would start from.
  - `causal [--focus concept]`: every relation by basis, drawn as a graph; relations that carry weight without a test; chains with an untested link; effects looked for and not found.
  - `robustness`: each finding's sources, independent groups, designs and weak points; replication priorities; second-hand claims by what rests on them; load-bearing assumptions; each source's unread parts.
  - `methods`: designs and samples, techniques and who uses them, quantities not measured alike, methods untried elsewhere, data sets and code, and the accessible data sets that share concepts with each open question.
  - `novelty "<idea>" | <S001> [--concepts a b]`: the cards that already hold the idea's concepts together, whether it has been asked, what it must respect, then the three rungs: uncarded passages in held papers, unread works cited on its concepts, a starting query.
  - `changes [--since date|P012]`: new cards, status changes with reasons, decisions, priority changes, the discovery recheck, the log, and what waits for the user.
- New skill `brain-mesh-report`: what each report holds, the rules (a snapshot, never a source), what the Reading of each says, and which skill acts on what a report shows. The main skill, access, discover, experiment, gaps, housekeeping, write, the loader and the README point to it.

## 1.15.2 (2026-11-22)

- `cite` run again no longer makes a second reference card for a work it cannot key (no DOI, volume or title of three long words, as for a conference paper printed without its title). It now also matches the card whose `cited_by::` line already records the same source and reference number (issue #20).

## 1.15.1 (2026-11-22)

- README: a guide to using the tools well: the loop from adding papers to writing, what to ask for at each stage, the order to work the discovery miners in, how often to run each thing, what to expect at each vault size, and habits that pay.
- `brain-mesh-discover`: the order to work the miners in (check the ground, explain disagreements, extend what holds, stress the structure).

## 1.15.0 (2026-11-22)

What kind of study each source is, whether sources are independent, how far a relation is causal, and writing from the brain.

- **Study profile on every source card:** `question::`, `design::` (experiment, observational, reanalysis, computational-model, simulation, theory, review, method, case, other; one line per study, with what was done), `sample::`, `framework::`. `check` asks every extracted paper and own result for them; `schema` lists the designs and what each can establish.
- **Independence.** Sources that share a data-set card, two or more authors, or an author who is first or last on both, count once. `independence [K001 | P001 P003 ...]` shows the groups. `check` warns when a `probable` or `established` finding rests on one group and questions a `replicates::` link between sources on the same data; `health` and the gap scan count groups, not papers. `- independent:: [[P001]], [[P003]] — <why>` on a finding declares two sources independent for it.
- **Basis of relations.** Every `affects::` line starts its reason with `tested`, `correlational`, `proposed` or `inferred`. `check` warns about a line with none, and about `tested` where no cited source is an experiment. `facts`, the miners and the tables show the basis. Causal wording only for `tested` relations.
- **`definitions` miner:** one term defined or operationalised differently by several sources, one quantity measured by different techniques, two concepts that may be one thing, and open contradictions and tensions whose sides do not define or measure the quantity alike.
- **`table <concept ...|K001|X001|V001|G001> [evidence|relations|definitions]`:** the evidence, one row per card (study, design, sample, result, conditions, how obtained, limits, page) with the independent groups and what each design can establish; the relations a concept has, with direction, basis, evidence and what is unresolved; how each source defines and measures a concept. `--out` saves one with links.
- **`draft <file>`:** a worklist for auditing a draft against the brain. Per sentence: the works cited and whether the brain holds them (author-year, numbers against the draft's reference list, citation keys), the concepts, each number and the card that holds it, the likeliest cards, and what to check: a number on no card, causal wording beyond the recorded basis, a work known only second-hand, a logged contradiction that bears on it.
- **New skill `brain-mesh-write`:** writing a literature review or background section from the brain with every claim traced to a card and page, and auditing a draft claim by claim (supported, overstated, contradicted, not in the brain) with a corrected draft. The main skill, add-paper, batch, discover, access, gaps and housekeeping follow.

## 1.14.8 (2026-11-21)

- `contradictions add` writes the `sides::` lines of a new V card with the sides' card names, as every other typed link in Codes is written. Before, it wrote the bare ids (`[[P002-033]]`), which Obsidian cannot open (issue #19).

## 1.14.7 (2026-11-21)

- A card with no loc phrase, such as a table card, is no longer told its loc phrase could not be found when it is marked at its anchored paragraph (a regression in 1.14.6; issue #18).

## 1.14.6 (2026-11-21)

- Marking a supplement finds labels as many supplements print them: "Supplementary Figure 2" and "Supplementary Table 1", as well as "Figure S2" and "Table S1".
- A card's link and recorded mark are now its best spot: its loc highlight first, then its anchored paragraph, then a label, then the page. Before, they were its first spot, so a failed label search could hide a highlight on the same page. A page marker is no longer added where the card is already highlighted.
- A card anchored in both the main text and the supplement has one loc phrase, which is in one of the two PDFs. In the other PDF it now highlights the opening words of its anchored paragraph, not just the page. `check` warns only when no PDF of the source has the loc phrase highlighted (issue #18).

## 1.14.5 (2026-11-21)

- Supplementary material that arrives in parts (data files, but not the supplementary PDF) is reported as what is still missing, by coverage unit. Before, `check` said a coverage line was out of date and should be updated (issue #8).

## 1.14.4 (2026-11-21)

- Concept matching lets the longer of two overlapping names win. "Olfactory receptor" (the GPCR) is no longer counted inside "olfactory receptor neuron" (the cell), so `scan` and `check` stop asking for cards on false mentions (issue #17).

## 1.14.3 (2026-11-21)

- When a locator still cannot be found, `mark` matches it word by word against the page, joining a word hyphenated at a line end ("pre-" + "dicted"), and highlights those words (issue #16).

## 1.14.2 (2026-11-21)

- A locator broken by a hyphenated line end ("…DREAM Ol-" / "faction…") still gets a highlight on its page. When the phrase and its six-word ends are not found, `mark` tries each four-word window on the anchor's page (issue #16).

## 1.14.1 (2026-11-21)

- `find` no longer crashes when its hits include reference, data-set or code cards (issue #13).
- An isotope label such as "[¹⁴C]" is no longer read as a superscript citation; on Haddad et al. 2008 this removes two false citations of reference 14 (issue #14).

## 1.14.0 (2026-11-21)

- The concept scan puts each concept's key equations and figures on its hub (issue #12).
  - `scan P012` lists every equation and figure panel of the source, for each concept its card names: a crop (`P012-eq4.png`), a card id for an equation with no crop, or a panel image (`P012-F2c.png`, flagged when not yet cropped).
  - An item stays listed until the hub embeds it, or links its card under `## Key equations and figures`, or `P012_scan.md` records `- not_key:: [[concept]] <item> — why`. These decisions survive re-scans.
  - `brain-mesh-concept-scan` step 7 says how to judge, crop, embed and cite them: the evidence card, the works it cites, and the original source of a borrowed equation.
  - The hub template in `brain-mesh` has the section, and `brain-mesh-add-paper` step 9 fills it for new papers.

## 1.13.0 (2026-11-21)

The contradictions register; discovery respects the evidence.

- **Contradiction cards `V###`** in `contradictions/`: two or more cards (evidence, findings, concepts) that cannot both hold as stated, with the clash, why both cannot hold, the ways out, the kind (values, direction, null, against, link, mechanism, definition, scope, other) and who found it. Status open, explained, resolved or dissolved, with a graded history. Hypotheses and theories `explains::` them, seeds come `from::` them, experiments `addresses::` them, tensions gather them (`tension::`).
- **`contradictions [P###|<concept>]`** lists the logged ones and the possible contradictions in the Codes not yet logged: `contradicts::` links, values that clash under the same conditions, a recorded effect the data reverse, opposite directions in different sources, null results against effects, evidence against findings. `contradictions add <key>` (or `<card> <card> "<clash>" --by ...`) logs one; `contradictions dismiss <key> "<why>"` records one that is not. `check` warns about candidates neither logged nor dismissed, and an integrated paper owes each open contradiction it bears on a decision.
- **The register,** `ledger/contradictions.md`, rebuilt by `build`: open contradictions and what works on them (marked when nothing does), the explained, resolved and dissolved, tensions, candidates not yet logged, and the dismissed. MAP lists open contradictions.
- **Discovery respects the evidence.** New miner `contradictions`: candidates to log (housekeeping, once judged real) and open contradictions nothing works on (theory, hypothesis and experiment prompts). `implied` and `analogies` withhold predictions that evidence in the brain looked for and did not find, unless a logged contradiction frees that evidence; `theories` flags theories in conflict with findings no contradiction frees; `moderators` works on contradictions as on tensions. Each signal names its `facts` call.
- **`facts <concept> ...`** lists what a proposal must respect: hub facts and relations, effects and null results, findings, evidence, and the logged contradictions that free a side.
- Skills: discover (constraint rule, contradiction pass and hunt), add-paper and concept-scan (scan for contradictions and log them; decisions on open ones), batch, experiment, access, housekeeping, main skill.
- A test parses the tooling with Python 3.11 where it is installed (beside the 1.12.1 check for backslashes in f-string expressions).

## 1.12.1 (2026-11-21)

- The tooling starts again on Python 3.10 and 3.11. 1.11.0 put a backslash inside an f-string expression, which only Python 3.12 accepts. A test now flags any such expression, and the test suite runs on Windows (UTF-8 mode, paths from glob) (issue #10).
- `sync` finishes with the tooling a pull brings. Before, it built, committed and pushed with the old code still loaded in memory, so generated sections went out in the old format (issue #11).

## 1.12.0 (2026-11-21)

Every link can be followed both ways.

- `build` gives every card, of every kind (sources, claims, concepts and references too, not only evidence and synthesis cards), a generated `## Linked from` section: each card that links to it and that it does not already link back to. Prose links come back as `mentioned_in`; evidence and claims cards link their source card (`in_source`); data and code cards the source lists, `used_in_source`; reference cards, the concepts listing them as key references (`key_reference_for`); evidence cards, the works cited in their paragraph (`cited_in_its_paragraph`).
- Concept hubs no longer stop at 30 evidence cards or 40 synthesis, discovery, data or code cards: the rest are linked by id. "Appears alongside" is symmetric.
- `check` warns about any link with no link back; `build` writes it. In the odour-coding vault this closed 1,007 one-way links of 16 kinds.
- A `- key::` line written below `## Linked from` (an append to the end of the file) is read as Codes and moved up by `build`, instead of being dropped.
- The reference card's "Cited in the brain's cards" list counts only hand-written links.

## 1.11.0 (2026-11-21)

Every concept looked for in every paper; facts carry the citations the paper gives; new concepts are the user's call.

- **`scan P012`** looks for every concept in the brain across a source's text (names and aliases, British or American spelling, plurals; word stems for high-priority concepts and sources; reference lists and the title block left out). It lists the passages no card of the source covers, with the sentence and the works the paper cites in it, numbered or author-year, and the source's cards whose passage cites works but which carry no `cites::` line. Writes `P012_scan.md`, where `decided::` lines record why a concept's remaining passages add nothing. `scan <concept>` does one concept across every source; `scan` alone summarises. `check` warns about a source with passages neither carded nor decided, so a new concept is flagged in every paper that names it.
- **Citations behind facts.** `check` warns about an evidence card, other than a measured or derived result, whose anchored paragraph cites works and that has no `cites::` line; `cites:: none — <why>` answers it. A concept-hub line stating a fact from such a card must cite the works too. The hub's generated evidence list shows the works each card cites.
- **Proposals.** `propose <slug> "<definition>" [--from P012]` writes a proposal (in the paper's `P012_concepts.md`, or `ledger/concept-proposals.md`). Cards may link proposed names: `check` warns, never refuses, so a vault with proposals waiting for the user still syncs. `adopt --all` makes cards of proposals that match nothing; `adopt <name> into <proposal>` folds without making a card; `reject <name> "<why>"` turns one down, turns its links into plain words and records the name so it is not proposed again. `concept` shows rejected names.
- **Concepts made by hand.** A note the user makes in `concepts/` ("Mixture suppression.md", a sentence or more) becomes a concept card at the next `build`: front matter, definition, generated block, id, kind, `origin:: made by the user`, file renamed to the slug and links repointed.
- New skill `brain-mesh-concept-scan`: scan chosen or all sources and card every fact with its citations. add-paper, batch, access, the main skill and the vault's `CLAUDE.md`: agents propose concepts and the user adopts them; extraction cites what the paper cites; every paper gets a concept scan.

## 1.10.0 (2026-11-21)

- The reading queue puts recent work first (issue #7). Within each list a work's score halves with every 8 years of age (`queue_half_life` in `MESH.json`), unless the work is foundational. Foundational means cited by two or more sources in the brain, cited in two or more paragraphs where one source's methods, models or results rest, marked high, or carrying `foundational::` or a `cited_count::` of at least 500 (`queue_foundational_citations`). Foundational works keep full weight and, once older than the half-life, are marked ⌛. Each queue line now shows the work's year.
- Reference cards take two optional Codes lines: `foundational:: <why>` and `cited_count:: <n> (<source>, <date>)`. Counts are copied by hand from a record for now; `build` stays offline.
- `brain-mesh-gaps` rung 2 searches recent work first, then reviews, then the classics they cite. `brain-mesh-add-paper` step 10 reports queue entries with their years.
- `build` no longer crashes when two reference cards claim the same reference number of one source; the duplicate check reports it instead (issue #9).

## 1.9.0 (2026-11-21)

Parallel extraction without a mess of concepts.

- **Agents see each other's proposals.** `concept "<name>"` also searches every paper's `P###_concepts.md` and marks matches PROPOSED, so the second agent links to the first agent's name instead of inventing a twin.
- **`adopt <name> [into <concept>]`** settles a proposal in one command. Alone, it creates the concept from the fullest proposal, with every proposing paper's names as aliases. With `into`, it folds the proposal into an existing concept, or into another proposal adopted first, adds its names as aliases, and rewrites every link to it in every card (plain in Codes, the reader's words kept in the prose). Proposals leave their files, and an emptied file goes. A proposal with `priority: low` keeps it. `staged` now pairs likely twins by shared content words.
- **Sync rule and agents.** The vault's `CLAUDE.md` and `brain-mesh-access` now exempt extraction agents in a batch from the sync rule. Vault rules that ask for a shared change (a new concept, a priority) are met by proposing it in the paper's own files.
- Batch skill: concept search before every proposal, vault rules within the agent's limits, merge by `adopt` with twins first and before `neighbours`, batch size set by the merge, Obsidian Git paused during a batch.

## 1.8.2 (2026-11-21)

- `id P` counts source folders named after their source cards. Before, once `build` had renamed the folders it found none and offered P001 again (issue #2).
- `upgrade` completes when a sync client such as OneDrive leaves the emptied `.brain-mesh/` folders behind. Before, it stopped with `FileExistsError` and left the vault without its offline instructions (issue #3).
- Empty source folders are ignored. A sync client can keep the old, emptied folder when a renamed source folder is pulled, and `build` then reported every source as two folders, one without a source card (issue #6).
- `brain-mesh-add-paper` says that a new source sits in a plain `sources/P012/` folder until its source card exists, and that the next `build` renames the folder after the card (issue #4).
- `brain-mesh-access` gains section 8, **Tooling bugs**: record every tooling or instruction fault as an issue on `tcpearce/brain-mesh` (or, without GitHub access, in the vault's `ledger/tooling-bugs.md`) before working around it, and fix only in the repository.

## 1.8.1 (2026-11-21)

- `sync` no longer stops on local changes. Generated files (`index/`, `*.bib`) changed locally are discarded before the pull, since the build regenerates them. A local edit that clashes with a newer version on GitHub is set aside in the git stash, the GitHub version is kept, and `sync` says which files and how to see the edit. Before, a plain pull refused to run, or left conflict markers.

## 1.8.0 (2026-11-21)

Merges the discovery work (built in parallel from 1.5.0 as "1.6.0", pull request #1) with 1.6.0 and 1.7.0.

- Everything in the discovery release below is now on main alongside claims, data-set and code cards, citations, decisions on gaps and tensions, `brain-mesh-access`, `sync` and priority.
- Id prefixes now cover both lines of work: `D` data sets, `C` code, `T` theories, `A` analogies, `S` seeds, `R` references, and `P012-claims`.
- Discovery cards (`T`, `A`, `S`) take part in priority like any other card: a high theory lifts the findings it explains.

## 1.7.0 (2026-11-21)

Priority across the ontology, as planned in the doc "Brain mesh: priority across the ontology".

- **Priority on every card:** `priority: high | normal | low` in front matter (absent means normal) and a `prioritised:: <date> <level> — <why>` line per change. New command `priority <id> <level> "<why>" [--sync]`; bare, it lists high and low cards and what each lifts. `build` records a priority set by hand (in Obsidian) and `check` asks for its reason; unknown values are errors.
- **Effective priority:** a normal card one link from a high card is elevated. A high paper lifts its own cards, the references it cites and the data and code it uses; a high concept lifts every card naming it; any high card lifts the cards linked to it either way. Explicit levels win; low never spreads. `index/priority.tsv`; a **Focus** line opens `MAP.md`.
- **Reading queue:** one score per work, from the pages it bears on (weighted by their priority), the sources citing it (weighted by theirs and by paragraphs), multi-source citation, the data sets citing it, and its own priority. New lists: **Marked high by you** and **◆ From high-priority sources** (works a high paper cites in two or more paragraphs or in its methods or results). ◆ names the high cards lifting a work; low references bearing on nothing high leave the queue.
- **Thresholds:** review decisions on gaps and tensions owed from relevance 0.25 (high), 0.3 (elevated), 0.35, 0.5 (low); the neighbour floor drops to 0.15 for high and elevated cards; high concepts weigh 1.5 times in ranking; high hubs list 12 key references; gap searches go stale after 90, 180 or 365 days.
- **Concepts:** `gaps` lists, for high concepts, every untested combination of their variable, and hub relationships and open questions with no card behind them. `health` lists disagreements on high concepts (tension candidates) and lens passes worth making.
- **Checks:** a high source with units at skim; a high hub citing nothing; a high gap unsearched or stale; a claim on a high concept feeding nothing; a high card unchanged for 90 days; a priority without a reason.
- **Order:** `health` opens with the focus and orders its queues by priority; `gaps` and `gapsdoc` list high first.
- **Migration:** gap priorities 1, 2, 3 in Codes become high, normal, low, each with a `prioritised::` line.
- Skills: priority in the main skill; who sets it in `brain-mesh-access`; the depth table in add-paper; order and verifiers in batch; the wider scan and staleness in gaps; high first in experiment; focus and hygiene in housekeeping; the Obsidian property, colour group and Git auto-sync in setup.

## 1.6.0 (2026-11-21)

Claims, data sets, code, citations in cards, decisions on gaps and tensions after each paper, and rules for any agent working in a vault.

- **Claims cards.** Each paper gets `P012-claims.md`: one main claim and at most five sub-claims, each linking the paper's own evidence (the claim card stating it, the observations or models it rests on) and the findings, tensions, gaps or hypotheses it feeds. Mirrored onto those cards as `main_claim_of` and `sub_claim_of`; tabulated by evidence type and status in the card's generated block; listed on the source card. `check` enforces the limits, own-source evidence, and that a linked finding cites the claim's evidence, and asks for a claims card on every integrated paper. New command `claims P012` lists the candidates and writes a skeleton. The main skill sets out how claims (per paper, authors' voice, ungraded) differ from findings (cross-source, scoped, graded).
- **Data-set cards** (`data-sets/D###`) and **code cards** (`code/C###`): key properties in Codes, `used_by:: [[P012]] — how` per study, `uses_data::`, `uses_code::`, `derived_from::`, `depends_on::`; status is availability (open, on-request, restricted, unavailable, unknown). Source cards list their data sets and code; data-set and code cards list what uses them. Code cards must summarise the code as a README would. New commands `mentions P012` (paragraphs naming data and code, links, accessions, matching cards) and `repoinfo <github URL>` (description, language, licence, README). `check` flags missing studies, locations, thin summaries and duplicates.
- **Citations in cards.** Any card may carry `cites:: [[R0042]] — why` (a reference card or a source in the brain) and `see_also::`; a reference linked in the prose must also be in Codes. Concept hubs get **Key references**: the works cited in the paragraphs where their evidence cards are anchored. Reference cards list the cards that cite them.
- **Decisions on gaps, tensions and hypotheses.** After a paper is integrated, every open gap, tension or hypothesis it bears on needs a decision: a status change with a `graded::` line naming the paper, or `- reviewed:: <date> P012 — untouched: <why>`. `place P012` lists them under **Decisions to record**; `check` warns until each is made. Tensions gain `resolved_by::` and `explained_by::`; a closed gap must name `closed_by::`. Knock-on warnings: experiments still planned against a closed gap, hypotheses explaining a resolved tension.
- **Any agent, every session.** New skill `brain-mesh-access`, read every time a vault is opened: sync first and last, navigating and answering by layer, where bespoke material goes, editing, retiring and deleting cards, working alongside others. Vaults get a `CLAUDE.md` (written by `init` and refreshed by `upgrade`, keeping the user's own text) that sends local agents such as Claude Code there. New commands `sync ["message"]` (pull with rebase, build, refuse on errors, commit, push, retry once) and `remove <id> [--force] [--why]` (delete for good; refuses while linked unless --force unlinks; a source goes with its folder; ids recorded in `ledger/removed.md` and never reused).
- Links in table cells (`[[card\|label]]`) now resolve. Batch agents draft claims cards and list data sets and code; the orchestrator makes the shared cards.

## Discovery (built as 1.6.0 on its own branch; merged in 1.8.0)

Discovery: mining the brain, with the user, for new hypotheses and links, and following every mined card as sources arrive.

- **New document `brain-mesh-discover`.** Interactive by rule: the miners print signals, Claude judges them and proposes cards with the case for each (where it comes from, why it is worth a card, whether it is already known, the fastest way to kill it), and writes only what the user accepts. Housekeeping signals (`links`, `implied:data`, `genealogy:held`) are done and reported. Reading passes (theory, analogy, inversion, levels, red-team) produce proposals the same way. Unattended runs write proposals to `ledger/proposals.md` and no cards.
- **`discover [miner ...] [--focus concept] [--top n] [--all]`** runs eleven miners over the Codes: `bridges` (Swanson's ABC across sources), `moderators` (what differs between the sides of tensions, contested findings and disagreeing parallel results), `transfer` (outcomes, methods and findings never tried at another value of a categorical variable), `implied` (chained effects with their signs, direct and indirect effects that disagree, loops, effects in the data no hub records), `constraints` (each quantity pooled across sources by conditions, with unit checks), `genealogy` (cited works several sources lean on; held works with no card for what they are cited for), `assumptions` (load-bearing, untested, shared), `oddities`, `theories` (the theory × finding matrix), `analogies` (relations that carry across a mapping) and `links`. Each signal has a stable key, the sources it rests on, the cards that already touch it, and a ready stamp line.
- **New cards.** `theories/T###` (status active, strained, abandoned; `explains::`, `conflicts_with::`, `includes::`, `rivals::`), `analogies/A###` (proposed, productive, failed; `maps:: [[base]] = [[target]] — role`) and `seeds/S###` (new, developing, promoted, answered, dropped; `miner::`, `from::`, `promoted_to::`, `answered_by::`). Theories and analogies keep a grading history. MAP and the concept hubs list them; `theories` prints the matrix.
- **Lifecycle.** A card made from a signal carries `- mined:: <key> | <date> | <score> | <sources>`. `discover --recheck` re-runs the miners behind every live stamped card and every rejection, and sorts them into dissolved (naming the new cards that now hold the signal's concepts), strengthened, weakened, changed, re-opened and standing. `dismiss <key> <reason>` records a rejection in `ledger/signals.md`; `discover` hides it until a new source bears on it. A closed card's stamp counts as a judgement in the same way. `health` lists mined cards with evidence newer than their stamp. The add-paper integrate step, the batch merge phase and housekeeping now run the recheck.
- **Axes for mining.** add-paper asks for species, preparation, level of organisation and stimulus class as categorical `when::` conditions, so the miners can look across them.
- Miner scores use the rarity of concepts in evidence and findings only, so writing discovery cards never moves a score. `check` validates the new cards (mapping lines, stamps, promotion and answer links, dropped reasons).

## 1.5.0 (2026-11-21)

Citations: every source's reference list becomes reference cards, and the reading queue suggests what to read next.

- **`refs P012`** finds a source's numbered reference list and writes `P012_refs.md`, one entry per reference with authors, year, title, journal or book, volume, pages, DOI, arXiv id or link, kind, and `cited_at::`, the paragraphs that cite it. Both the Nature and Cell style (`Surname, I.`, superscript citations) and the Science style (`I. Surname`, italic bracketed citations, no titles) are parsed. Citation places come from the PDF's fonts, so a count in brackets is not mistaken for a citation; without a PDF every bracketed number counts. The file is checked by hand, and missing titles and DOIs filled from PubMed or another record, before the next step. Author-year lists are not parsed yet.
- **`cite P012`** turns the checked list into reference cards, `references/R0001-<surname>-<year>-<words>.md`, one per cited work and shared by every source that cites it, matched by DOI, PubMed id, arXiv id, first author with year, volume and first page, or first author with year and title. Each card has a `cited_by::` line per citing source with its reference number and paragraphs, and status `not-held`, `queued`, `held` or `skip`. A work that is already a source in the brain is marked `held`, at once or at the next `build`.
- **BibTeX.** Each reference card shows its BibTeX; `build` writes `P012_refs.bib` per source and `references/library.bib` with every source in the brain and every work it cites. Source cards list their references by number. Reference cards show each citing passage with the evidence cards anchored there.
- **Reading queue.** `build` writes a generated section in `ledger/reading-queue.md`: works cited where a research gap rests (★, read first), works cited where open gaps and tensions rest, works cited near cards sharing concepts with a gap or tension, and works cited by more than one source; each with its DOI link and how often it is cited. The hand-kept table above it stays.
- **Checks.** Reference cards are checked for type, status, year, DOI form and a citing source; `check` warns when a reference list is extracted but not carded, and when two reference cards look like the same work. `merge` moves the dropped card's citations to the survivor. `health` lists works cited by several sources, and the frontier (MAP and health) now includes them.
- Docs: add-paper step 1 gains the references step; batch agents run `refs` and the orchestrator runs `cite` in turn; gaps rung 2 starts from the works cited where a gap rests; housekeeping item 10.

## 1.4.1 (2026-11-21)

- **Builds on Windows match builds elsewhere.** Files are always written with LF line endings, and every path the tooling writes into a file (the card index, the marked PDFs' links, the marking signature) uses forward slashes. Before, a build on Windows rewrote files with Windows line endings and back-slashed paths, so they no longer matched the repository and `git pull` refused to run.
- Vaults get a `.gitattributes` that keeps text files in LF and treats PDFs and images as binary.

## 1.4.0 (2026-11-21)

Deciding, as the brain grows, whether a new source updates an existing card or needs a new one.

- **Identity rules** in add-paper step 8: what makes two cards of each kind the same card (finding: same proposition and scope; tension: same settling question; gap: same closing measurement; hypothesis: same predictions), with the one-sentence test against lumping and the agreement test for conflicting evidence. Housekeeping gains rules for splitting and merging synthesis cards.
- **Scoped findings.** Findings carry `when::` lines for their scope. `check` warns when a finding cites evidence outside its scope.
- **Agreement check.** `check` warns when a finding's supporting cards from different sources measure the same quantity under the same conditions and disagree beyond their errors.
- **Placement report.** New command `place P012`: for each new card, the findings, tensions, gaps and hypotheses it bears on, and whether it fits within a finding's scope, lies outside it, or conflicts with what the finding cites; plus the results that bear on nothing yet.
- **Grading history.** `graded:: <date> <status> — <why>` lines on findings, tensions, gaps and hypotheses; `build` starts the history where there is none, and `check` warns when a status changes without a new line.

## 1.3.0 (2026-11-21)

From the user's first look at the test vault in Obsidian.

- **Source folders named after their papers.** `build` names each source folder after its source card (`sources/P001-lee-2023-principal-odor-map/`), so papers can be told apart in Obsidian's file list. A new source starts as `sources/P012/` and is renamed once its source card exists. Links are unaffected; the PDF tags are regenerated with the new paths.
- **Equations in LaTeX.** New command `equations P012` lists displayed equations with their boxes; `figure P012 <page> <box> eq4` crops one (`eqf5b` for an equation inside Fig. 5B); new code `equation::` holds the LaTeX, displayed in the prose as a `$$` block that Obsidian renders, with the cropped original embedded beneath; new command `latex <card>` draws the transcription beside the original for checking. `check` flags Codes and prose that disagree on an equation, unbalanced braces or `$` signs, and equations without an anchor. Numbers inside equations no longer count as uncoded result numbers.

## 1.2.0 (2026-11-21)

Housekeeping gaps closed.

- **Retractions.** `retracted::` on a source card (or a single card) now has effect: every card resting on the retracted evidence, directly or through other cards and including concept hubs, is a warning until `- retraction_checked:: P012 — <what changed>` records its review; `check` warns until the source card's prose states the retraction; the marked PDF gets a RETRACTED banner; hubs label retracted cards; `health` lists retracted sources with dependants still to review. `impact` and these warnings share one dependency walk.
- **Published corrections.** `anchor P012 --correction notice.pdf` appends each correction to `P012_correction.pdf` (sealed, marked) and its paragraphs to `P012_correction_text.md` as `^c####`, numbered on so earlier anchors never move. A card with `corrected::` must anchor into the correction. `health` lists corrected sources.
- **Renamed cards.** `build` restores a card's id when its file was renamed without it, from the card's `- id::` line, keeps the user's wording as the slug, adds a renamed concept's new name as an alias, and rewrites the links Obsidian had pointed at the new name.
- **Tests** for `health`, `impact`, `merge`, retractions, corrections and rename repair.

## 1.1.0 (2026-11-21)

From the user's review of the first test on real papers.

- **Supplementary material first.** Add-paper has a new step 0: before reading, list the supplementary material and released data, fetch what can be reached and ask the user for the rest. `anchor P012 --si <files...>` seals it: supplementary PDFs are merged, anchored as `P012_SI_text.md` (paragraphs `^s0001`) and marked as `P012_SI_marked.pdf`; data files and code are sealed as `P012_SI-<name>.*` and can be cited (`anchor:: SI-<name>`), with values checked against them. `check` warns while a source lists its supplementary material as missing.
- **Figure reading.** New command `figure`. `figure P012 <page>` gives a page image with a coordinate grid and an inventory of captions, panel letters and pictures. `figure P012 <page> x0,y0,x1,y1 F2c` reads one panel from the PDF's vector drawing: every bar, marker, error bar and line vertex, converted through the axis tick labels (tick marks where present), with a reading error per row that allows for the fit, the tick placement and drawings made on a coarse coordinate grid, plus plausibility checks (outside the axis range, one-sided or asymmetric error bars, series missing from the legend). For a bar chart that is a picture, `--yticks` measures bars and error bars from the pixels. Values with `via:: figure` must carry their reading error and are checked against the panel's data file.
- **Coded numbers.** `value::` may appear several times on a card; new `stat::` for test statistics. `check` flags an observation whose prose states result numbers but has neither.
- **Missing evidence, per card.** An observation without `obtained_by` and a claim without `based_on` are now warnings on the card, unless `missing:: method` or `missing:: basis` records that the source gives none (other kinds: data, statistics, sample-size, definition). `gaps` lists these lines as gap candidates, marking those recorded before the supplementary material was read.
- **Links between papers.** `neighbours` ranks candidates in other sources by the concepts they share, rare concepts weighing most, and shows the shared concepts. On the test vault it ranked four of the six links found by reading within the top two.
- **Rounded tick labels and counts.** `--yticks` also overrides the tick values of a vector panel, for labels printed rounded (-0.22 for -0.225); `figure` warns when tick labels do not lie on a straight line. New concept kind `count` (`sample-size`): counts of different things are skipped by the duplicate and parallel-result checks.
- **Batch ingest with agents.** New document `brain-mesh-batch`: prepare and seed the vocabulary in one session, extract with one agent per paper in parallel (each writing only its own folder, new concepts staged in `P012_concepts.md`), then merge. New commands `progress P012` (where a source's extraction stands, for resuming) and `staged` (proposed concepts with the existing ones they resemble). `check P012` treats links to its own staged concepts as warnings.

## 1.0.4 (2026-11-20)

Found by rebuilding the test vault from a fresh clone.

- Builds are now identical on every machine: lists ranked by count break ties by name. Before, the "Appears alongside" line of concept hubs could reorder between runs and show up as changes in git.
- The vault name that the PDF tags open is recorded in `MESH.json` (`obsidian_vault`) when a vault is created, and by `upgrade` if it is missing. Before, it was taken from the folder name at each build, so a clone in a differently named folder rewrote every marked PDF.

## 1.0.3 (2026-11-20)

Also from the first test on real papers.

- New command `unread <P###>`: lists the paragraphs of a source that no card is anchored to. On the two test papers it found six statements the first pass had missed.
- Add-paper instructions: the verification step now runs `unread` and reviews each listed paragraph, as well as viewing the marked pages.
- Marking: the legend at the top of page 1 is no longer cut off.

## 1.0.2 (2026-11-20)

Found by the first test on real papers.

- Marking: PDF search now expands typeset ligatures, so a locator phrase containing "fi" or "fl" is found on the page.
- Marking: each tag now sits immediately left of the column holding its highlight, so on a two- or three-column page a tag is beside its own passage. A page margin takes the full card id; a gutter between columns takes the card number alone.
- Marking: a card with two anchors that resolve to the same passage gets one highlight, not two.
- Checks: a value written with a thousands separator in the prose (5,000) now matches the same value in Codes (5000).
- Add-paper instructions: choose locator phrases made of plain words, avoiding symbols, operators and words split by a line-break hyphen.

## 1.0.1 (2026-11-20)

- Vaults kept in their own git repository: `init` writes a `.gitignore`; generated files no longer carry the build date, so they change only when the content does; the setup document explains what to commit, pull and push.

## 1.0.0 (2026-11-20)

First version.

- Card format: human-readable part first, then `## Codes`; one statement per evidence card; concept cards as living hubs.
- Tooling `tools/mesh.py`: anchoring, batch card writing, link expansion and mirroring, checks, duplicate rules, concept hub and source lists, search, condition matrix, gap scan, research-gaps document, health report, impact tracing, merge.
- PDF ground truth: sealed originals with checksums, marked copies with each card highlighted on the page.
- Six instruction documents under `skills/`, a loader skill under `loader/`, a demo vault and tests.
