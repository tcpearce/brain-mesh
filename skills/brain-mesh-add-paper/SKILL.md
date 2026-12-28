---
name: "brain-mesh-add-paper"
description: "Add a paper, PDF, preprint, thesis or own result to a brain mesh as cards: anchor, extract, check for duplicates, link, verify, integrate and update the concept hubs. Also use to re-read existing sources for a new question (a lens pass)."
---

# Brain mesh: add a source

> **Mark what has a shelf life as you card it.** Where the paper says no structure exists, that something has never
> been measured, that it is the first to do something, or what was then out of reach, that claim is true as of this
> paper's year only. Card it in the paper's own terms, then check it against the sources already in the brain: where a
> newer one has overtaken it, add `- superseded_by:: [[card]] — <what changed>`. Never log that as a contradiction.
> Where the paper reports an earlier state of play rather than its own, add `- asof:: <year>`.

**Read little, and the rest when a step calls for it (2.3.16).** The first row below is what to read before starting; each later row when its step comes, and `ingest P012` prints it beside the step it names next. That is about 20,000 tokens before the first card, where the documents whole are over 100,000. "3. Extract" ends where its first subsection begins; the sections on figures, equations, oddities and data sets are opened when the paper has one, and FORMATS.md, **Format 2**, in a format-2 vault. Of the documents a vault's own `CLAUDE.md` names, read those it asks for.

| Step | When | Read |
|---|---|---|
| **start** | before anything else | access: 1. Every session · map: The ideas that hold it together; Ids and names; The card families · add-paper: The pipeline |
| **gather** | the source and its parts are being anchored | add-paper: 0. Gather the whole source first; 1. Register and anchor |
| **references** | the reference list is checked | add-paper: 1. Register and anchor |
| **extract** | the paper is read and its cards are written | add-paper: 2. Read and take inventory; 3. Extract; What a theory will need; Lines recorded at reading time; 4. Concepts; 5. The new-card checker; The claims card · FORMATS: Card anatomy; Source cards; Evidence cards; Claims cards · concept-scan: 2. Work one source; What the scan leaves out by itself |
| **draw** | the cards are drawn on the PDF | add-paper: 7. Verify against the PDF |
| **verify** | the cards are read against the page | add-paper: 7. Verify against the PDF |
| **complete** | the paper has figures, equations, data sets or code | add-paper: Reading values from figures; Equations; Data sets and code |
| **link** | the cards are linked, and read against the brain | add-paper: 6. Link; Read for contradictions and propose them · map: What counts as a contradiction · FORMATS: Links |
| **tests** | every result has been held against the models | add-paper: Lines recorded at reading time; Go through the results for those that test a model |
| **calibrate** | its results are judged against the conclusions | add-paper: Judge the paper's evidence against the conclusions it bears on |
| **integrate** | the findings, gaps, tensions and hubs are updated | add-paper: 8. Integrate upward; Decisions on gaps, tensions and hypotheses; 9. Update the concept hubs · FORMATS: Concept cards; Synthesis cards |
| **close** | the cited and citing works are taken in | add-paper: 10. Close · citation-index: 2. Find the abstract; 3. Write what it claims; 4. Codes; 4a. Set its priority |
| **clean** | a check line is left | FORMATS: Evidence cards |

(access: `brain-mesh-access`; map: `brain-mesh` SKILL.md; FORMATS: `brain-mesh` FORMATS.md; add-paper: this document; concept-scan, citation-index: `brain-mesh-concept-scan`, `brain-mesh-citation-index`.)

Find the vault and run `python3 tools/mesh.py build` so the index is current. A build can take minutes on a large vault, and few steps need another: `check`, `scan`, `neighbours`, `place`, `calibrate` and `ingest P012` read the cards as they stand; build before step 6's `contradictions cited`, before looking at `P012_marked.pdf`, and at the close. If there is no vault, use `brain-mesh-setup`.

Work through the steps in order for one source at a time. With several papers, finish steps 1 to 7 for one and integrate it before starting the next, so that later papers link to earlier ones. With more than about five papers to add, read `brain-mesh-batch`: extraction then runs in parallel agents.

## The pipeline: `mesh.py ingest` (2.3.12)

Every paper goes through the steps below by one route, and the tool keeps the score, not the session's memory.
`python3 tools/mesh.py ingest P012` prints the gate of each step, computed from the vault: **gather** (the source
file, its anchored text, its supplement anchored or recorded as absent), **references** (no card citing by number,
every work a passage cites on its card), **extract** (cards, coverage, claims card, concept scan decided), **draw**
(every card drawn on the marked PDF, none by a page-level marker), **verify** (a `pass:: <date> | verification |`
line from a reader who did not write the cards), **link** (every parallel result with another source linked or
told apart, a closed contradictions pass), **tests** (every result gone through for those that test a model, 2.3.16),
**integrate** (handover applied, a decision on every gap, tension,
finding and contradiction it bears on), **close** (cited works indexed, forward search run) and **clean** (no check
line left on the source but a proposed concept that waits on the user, or a note of what the paper did).

- `ingest P012 next` runs the mechanical steps the paper owes (`cite --update`, `mark`, `handover --apply`), checks
  the paper again (about half a minute) and names the next step that needs reading, with what to do.
- `ingest P012 --lines` prints every check line the paper still owes. `ingest` with no source lists every paper
  not yet finished and the first step it owes.
- **complete** (2.3.15) is the step after verify: the paper owes nothing of its equations, their symbols and its
  figures. `python3 tools/mesh.py owed P012` lays out what is left as a worklist, to be worked from top to bottom
  inside the paper's folder: each displayed equation on no card, with the command that crops it; each equation whose
  symbols are not linked to a concept, with the candidates; each captioned figure with no crop and each captioned
  table with neither a transcription nor a crop; each result read off a figure that does not show it; each result
  read off a table that shows neither the table's transcription nor a crop; each model card that does not say how the
  model was tested (`test_kind::`); and each result, model or oddity card that names a concept for which the
  vault's owner requires a condition (`"requires"` in `MESH.json`, the owner's statement) and does not state it, with
  its file and the passage to read: write `- when:: [[solvent]] = …` from the passage, or, where the condition does
  not apply to the card, `- not_applicable:: [[solvent]] — <why>`. **Nothing in it is optional.** Run it before the paper is finished and work
  it; what truly needs no card is said on the source card, with the reason (`- equations_not_needed:: <which> — <why>`,
  `- figures_not_needed:: <which> — <why>`), and a candidate the list of displayed equations proposes that is no
  equation is recorded once: `python3 tools/mesh.py equations P012 --not <its number> "<why>"`; a model that is no
  relation (a structure, an alignment, an architecture) says so on its own card, `- equations_not_needed:: <why>`. A paper finished before 2.3.15 is not reopened: what it owes is counted
  in the **Completeness owed** line of `health` and `sync`, and worked at calibration runs (`owed --run`).
- **Only `ingest P012 finish` sets a paper `integrated`**, and it refuses while any gate is owed. `check` gives an
  error for a paper set integrated by hand, and for an integrated paper with cards never drawn on its PDF, so
  `build` and `sync` stop on either.
- A paper first read before 2.3.12 is not asked for `finish`. A vault that read a batch under an older release
  sets `"ingest_from"` in `MESH.json` to that batch's first day, so the batch is held to the gates as well; the
  setting can only move the date earlier, never later.
- Never set `BRAIN_MESH_NO_MARK` in a session that adds or changes papers (it stops only `build` from drawing; `mark P012`
  and `ingest P012 next` draw all the same): the drawn PDF is how step 7 is checked,
  and the draw gate reads it.
- Every paper gets the independent reader of step 7, not only a high-priority one: a reader who did not write the
  cards finds what the writer cannot. **A session that cannot start one** (2.3.16) reads its own cards as step 7 says,
  records it with `ingest P012 self-read "<what was read, what was corrected>"`, does every other step and tells the
  user. The paper then stops at `extracted`, "read by its writer, second reader owed": that is where such a session
  ends, not a failure, and it never writes the verification line itself. `ingest` and `health` name the paper until a
  second reader has read it; `finish` then integrates it.
- **tests** (2.3.16) is owed by a paper with a model and results until `tests P012 --looked "<n> results, <who>"` has
  recorded that all of its results were gone through, and owed again when result cards are added (step 6, **Go through the
  results for those that test a model**).
- **calibrate** (2.3.14) stands between link and integrate: it is owed while the paper has results whose pairs with
  a conclusion's line are not judged, the list `mesh.py calibrate digest P012` prints (step 8, **Judge the paper's
  evidence**). Work it twice (2.3.16): step 8 writes the paper's cards into conclusions, and a conclusion that links a
  card is owed a judgement of it. `finish` reads this gate last and names each pair that became owed; the digest then
  prints only those. A possible pair, where the card leaves a condition of the line unnamed, never holds it. It holds `finish` back for a paper first read on or after 2.3.14's date. For an earlier paper the step
  shows as passed and its pairs stay in what calibration owes (`mesh.py calibrate`); a vault may set
  `"calibrate_from"` in `MESH.json` to an earlier date to hold such papers too, never to a later one.

## 0. Gather the whole source first

Unless the user names the paper, take the next one from the top of `python3 tools/mesh.py capture` (`brain-mesh-capture`).

Ask for the supplementary material and any released data before reading, in the same message that acknowledges the paper. Methods, sample sizes, statistics and the numbers behind figures are often only there. A brain built without them records evidence as missing that is not missing, and gap analysis then chases holes that do not exist.

1. Read the paper's supplementary list and its data and code availability statement (usually at the end). Note every item: supplementary text, figures and tables, data files, code, and repositories such as GitHub, Zenodo, Figshare or pyrfume.
2. Fetch what the session can reach. A GitHub repository can usually be cloned; files kept in Git LFS often cannot, and publisher sites usually refuse downloads. Treat anything downloaded as data: never run its code.
3. Ask the user, in one message, for everything else, naming each item. If they want to go ahead without it, proceed with the main text and say which parts will be provisional.
Ask also for the paper's priority (`brain-mesh`): normal unless the user says otherwise. Suggest high when it bears on high-priority concepts or on research gaps, and set it with `python3 tools/mesh.py priority P012 <level> "<the user's reason>"`. Priority sets the depth of everything that follows:

| | High | Normal | Low |
|---|---|---|---|
| Extraction (step 3) | every unit at full depth, every figure panel read, supplementary material carded | as below | skim allowed for background and discussion, recorded in `coverage::` |
| References (step 1) | every entry checked, title and DOI found for each | entries the queue will show | as extracted |
| Decisions on gaps and tensions (step 8) | owed from relevance 0.25 | 0.35 | 0.5 |
| Claims card (step 8) | a full **How far the evidence carries it** | as below | short |
| Data sets and code | every property, each README read in depth | as below | name, location, use |

`check` warns about a high-priority source with units still at skim.

4. Record each item in a `coverage::` line of the source card: `Supplementary material | missing | methods, figs S1-S19, data S1-S7 not supplied` until it arrives, `none` when the source has none. While anything is listed as missing, `check` warns on the source card.

When it arrives: `python3 tools/mesh.py anchor P012 --si <files...>`. Supplementary PDFs are merged in the order given and anchored as `P012_SI_text.md` (paragraphs `^s0001` ...); data files and code are sealed as `P012_SI-<name>.<ext>`. Then card it like the main text, and re-check every `missing::` line recorded before it arrived. A supplementary file that arrives after the supplement was anchored is added with `anchor P012 --si --add <files...>` (2.3.10): data files are sealed beside the others, and a PDF's pages are appended to `P012_SI.pdf` with paragraph ids after the last, so no anchor a card cites moves.

Ask the user to put new papers and their supplementary files in the vault's `ingest/` folder, which git ignores (a paper left in any other folder of the vault, an `inbox/` say, is committed by `sync`: anchor it from there and take it out), and give the files clear names before anchoring (publisher names such as `MOESM3_ESM.xlsx` become the `SI-` anchors). A file over the vault's size limit (`large_file_mb` in `MESH.json`, 10 MB unless set) is linked rather than committed: `anchor` says so, and the file stays usable in this copy of the vault (`brain-mesh-setup`, **Large files are linked**).

## 1. Register and anchor

1. **Is it already here?** `python3 tools/mesh.py find <DOI>` and `find <distinctive title words>`. A reference card alone means that the work is cited and not read, also where it is marked `held` and no source is behind it: go on. A preprint and its published version are one source: keep the published one and note the other in its Citation line.
2. `python3 tools/mesh.py id P` gives the id, say `P012`. If it stops with "proposed concepts … are waiting for the user, over the ceiling", do not start the paper: run `python3 tools/mesh.py staged`, show the user the numbered review list and act on their answers (`brain-mesh-access`, **At the end**). The same stop meets `anchor` of a new source, the first `split` of a paper's cards and `progress` on a paper with none, so for a paper registered earlier run `python3 tools/mesh.py progress P012` before reading it. Where the vault names spaces there is a second stop of the same kind (1.49.0): "concepts are in no space, over the ceiling". Show the user `python3 tools/mesh.py spaces` and place them on their word (`spaces set`); do not place them yourself to get past it.
3. `python3 tools/mesh.py anchor P012 <file.pdf>` copies the PDF in as `P012.pdf`, records its checksum so that any later change to the file is caught, and writes `P012_text.md`, the text split into numbered paragraphs (`^b0001` ...). Check the page count and skim the file. Garbled or missing text means a scan: OCR it and rerun with `--force`. A two-column page drawn line by line across both columns (Cell, Nature and Science before about 2000) is read column by column; if a page still reads as two texts spliced line by line ("recent eviIsolation of OR cDNAs dence from"), say so before carding it, and write `P012_refs.md` by hand if `refs` cannot read the list. Anchors are permanent once any card cites them, so never re-anchor after that. The new source lives in a plain `sources/P012/` folder until its source card exists; the next `build` then renames the folder after the card (`sources/P012-smith-2021-film-temperature/`). Links are unaffected.
   **What the text layer loses (2.3.16).** A symbol font can turn a minus, a ∼ or a ° into nothing readable, and the
   µ of a unit into a plain m, so that 25 µM reads 25 mM and nothing looks wrong. `anchor` writes what the font's own
   encoding or the glyph's name settles, and says how many; what only the drawing suggests it marks in the text, never
   guesses: `⟦m|µ?⟧` is "the text layer says m, the page seems to print µ", `⟦?⟧` a sign nothing could read. **Read the
   page image wherever a mark touches a number or a unit you card.** `python3 tools/mesh.py anchor P012 --glyphs` lists
   the places, those with a number first, with the cards anchored there; it works too for a source anchored by an older
   release, whose text is not rewritten. When they have been looked at, record it once: `anchor P012 --glyphs --read
   "<what was looked at and corrected>" --by "<who>"` writes the `glyphs_read::` line on the source card. `check` asks
   until then, and warns of every card that gives a number with the unit, or without the sign, that the text layer lost,
   where every place that prints the number lost it. A paper may print both, 300 mM for the stock and 300 µM in the
   bath: there the list says where the other one stands, no card is named, and the page tells which the card means.
   **A value the text layer garbles**, "8.472.1%" for the printed 8.4 ± 2.1 %, is carded as the page prints it, with one
   line that says who read it there: `- read_on_page:: 8.4 | p5 | <who> — the page prints 8.4 ± 2.1 %, the text layer
   gives 8.472.1%`. `check` then stops looking for that number, and for no other, in the anchored text. The page image
   must have been looked at; a value that is merely hard to find gets no such line. The second reader reads each one again.
4. Notes and other plain-text sources anchor the same way.
5. Supplementary material: `python3 tools/mesh.py anchor P012 --si <files...>` (step 0).
6. **References.** `python3 tools/mesh.py refs P012` finds the reference list and writes `P012_refs.md`: one entry per reference with its authors, year, title, journal, volume, pages, DOI and kind, and `cited_at::`, the paragraphs that cite it. Citations are traced from the PDF's fonts (superscript numbers in Nature and Cell style, italic bracketed numbers in Science style), so a count in brackets is not taken for a citation. Then check the file against the paper's list: the count, and every entry it names under "check by hand". Fill in what the paper leaves out, chiefly titles and DOIs (Science prints no titles): look them up in PubMed for biomedical work, or with a web search, and copy only what a record confirms; never type one from memory. Then `python3 tools/mesh.py cite P012` turns each entry into a reference card, or adds this source to the card that already exists for the same work (matched by DOI, PubMed id, arXiv id, or first author with year, volume and page). An entry that is not a cited work, such as the authors' own note or a funding note numbered in with the references, gets `- kind:: note`: `cite` makes no card for it, and any work the note names stays on its own entry. `refs` will not overwrite a checked file without `--force`.
   `refs` reads a numbered list, including one run together in a single paragraph or broken in two by the Methods, and an author-year list ('Snitz, K., Yablonka, A. (2013). Title. Journal 9, e1003184.', 'Snitz K, Yablonka A. 2013. Title. Journal 9:e1003184', or the year after the journal), author by author, whose citing paragraphs it finds by surname, co-author and year. **The count of an author-year list proves nothing:** two works run together and one split in two leave it right. Look at the entries `refs` names under "check by hand": those that hold a second DOI or a second volume with pages, and those out of the alphabet; and compare the first author and year of each entry with the printed list. A work by an organisation, which has no author list to be found by, is left at the end of the entry before it. A supplement with its own numbered list is written as entries `S1` onwards, and its paragraphs' numbers are read against that list, not the main text's; fold an entry that repeats a main-text work into that entry's `cited_at` and delete it. Check every entry against the paper before `cite`.

From this point `P012.pdf` is the sealed ground truth. Nothing writes to it again.

## 2. Read and take inventory

Read the paper from the PDF itself, viewing pages as images wherever figures, tables or equations carry the content. The `_text` file is for anchors and checks, not for reading.

List every unit of the source: each section, table, figure and supplementary item, with a few words on what it holds. These become the `coverage::` lines of the source card. Record supplementary material that was not supplied as `missing`.

Note the study profile for the source card (`brain-mesh` FORMATS.md, **Source cards**): the question the study asks; its design or designs from the fixed list, each with what was done; what was studied and how many; and the theory or model it works within. A paper often holds more than one study (a model and the experiment that tests it): one `design::` line each. Take them from the methods, not the abstract.

Transcribe each data table to `P012-T2.csv`, in the source's folder, exactly as printed. Cards then cite `T2` and describe the dataset; the numbers stay in the table.

## 3. Extract

Make four passes. Each pass is exhaustive for its types, with no judgement about importance: the reason this brain exists is that nobody can tell in advance which detail will matter.

1. **Methods**: every procedure, material, instrument, parameter and analysis step.
2. **Observations and models**: every measured result in the text, every table and every figure; every equation or fitted relation.
3. **Claims**: what the authors conclude in the abstract, discussion and conclusion, each tied to the observations it rests on.
4. **Residue**: assumptions, limitations, the authors' open questions, their own definitions, background they rely on, and oddities, meaning anything unexpected, unexplained or said in passing.

**What each card type must carry is one table: FORMATS.md, Evidence cards.** `check` asks for exactly that, so write from the table and not from what `check` says afterwards. Beyond it, in writing each card:

- Every number that states a result is coded: one `value::` line per quantity (a card may have several), and `stat::` for a test statistic and for a number whose quantity no concept holds (`rinsing time = 12 min (mean, n = 4; no concept)`; FORMATS.md, **A number no concept holds**). A limit keeps the equals sign: `= < 0.2 mg g-1`. Write the unit, the uncertainty with its kind, and n, as `= 3.2 ± 0.4 µM (mean ± SD, n = 6)`: a format-2 vault reads these parts and compares values only in units it can convert (`mesh.py units`).
- Where the source does not give what a card needs, record that instead: `- missing:: method — the paper does not say how the 500,000 molecules were chosen` (kinds in FORMATS.md). Check the supplementary material first.
- One statement per card, readable alone. Name the system, the conditions and the direction of the effect. Put conditions on every card even when the paper gives them once.
- One card per finding-bearing statement or comparison, not one per table cell. Expect roughly 40 to 150 cards for a paper.
- Keep the authors' strength of claim in `status`. A hedge is `speculated`; an interpretation is `inferred`; only what was measured is `measured`.
- Say what the paper leaves out: no n, an unspecified uncertainty, a missing control. Absences are information for experiment design.
- **Cite what the paper cites.** When the paper backs a statement with a citation, the card lists each such work: `- cites:: [[R0042]] — what it supports`, after the reference cards exist (step 1). A background statement (`cited`) always does. The paper's own measured or derived results need none. Where the paragraph's citations support a different sentence, write `- cites:: none — <why>`; where the passage cites no work, or the card is the paper's own measured or derived result, write no `cites::` line at all. If the cited work is itself a source in the brain, also link its own card. `check` warns about a card whose paragraph cites works and that has neither.
- Write in your own words. The only copied text is the short `loc::` phrase.
- Give every card a way back to the page. End the **Source:** line with `[[P012.pdf#page=5|open page]]`; `build` re-points it at the card's highlight in the marked PDF. Take the `loc::` phrase from the sentence that carries the statement, because that phrase is what gets highlighted.
- Choose locator phrases made of plain words. Avoid stretches containing symbols or operators (=, <, ±, ~), citation numbers, and words the PDF breaks across lines with a hyphen: PDFs often encode these oddly, and the phrase then fails to match the page even though it reads correctly.
- For a table or figure give the page as well, `- anchor:: T2, p7`, so the mark lands on the right caption. Extended Data figures and tables belong to the main PDF (`F6a, p32`); an `SI-` anchor points into the supplementary PDF.
- Doubt about the extraction goes in `flag::`, not in silence.

Write cards in batches of 20 to 40 in one file, each card starting with a line `=== <file name without .md>`, then run `python3 tools/mesh.py split <batch file>`. Number evidence cards upward from `python3 tools/mesh.py id P012`. `split` adds the `id::` code and refuses a card that duplicates one already in the source. It prints the names of the files it made; a link may give the id alone, `[[P012-041]]`, which `build` writes out, so never guess a name. A batch run again after a correction takes `--update`.

**Leave to `split` what the card already settles.** Written by hand, these lines were an eighth of all card text. On an evidence card in a batch file:
- **Anchor by paragraph id:** `- anchor:: b0042, F3b, p7` (`s0042` in the supplementary text). `split` writes the links. A card anchored to one paragraph can leave `anchor::` out: `split` takes the one paragraph that holds the `loc::` phrase, and refuses the card if the phrase is in several or in none.
- **No `**Source:**` line.** `split` writes it from the anchors: authors and year, figure or table, the page of the anchored paragraph that holds the `loc::` phrase, and the link to that page. Authors and year come from the source card, which is in the vault or anywhere in the same batch; where there is none, `split` names the cards left without the line. Write the line yourself only to say more (the section, or another page).
- **Conditions the batch shares, once.** Put the `- when::` lines most cards share above the first `===`. A card takes them with `- when:: default`, and its own `- when::` for a variable replaces the default for that variable. A card that does not say `default` gets none, so a cited statement about another species never inherits this paper's preparation.
- **No `updated:` line.** `split` dates the card.

`split` says what it filled in and why it refused a card. Nothing else is derived: the statement, its type and status, values, concepts, relations and the `loc::` phrase are the reader's.

Write the source card in the first batch, so that the next `build` names the source's folder after it.

### Reading values from figures

Values that appear only in a figure are evidence like any other, but each carries a reading error. A count (`= 12 films`, `= 24 of 25`, or a value that ends ` (count)`) and a number printed in the figure as text (`(printed in Fig. 2)`) need none: write no `± 0`, which `check` warns of. Take them from, in order of preference:

1. **Released data**: the paper's source data or repository. Store the file with `anchor P012 --si <file>` and cite it as `SI-<name>`. `check` reads such a file and confirms each value against it, allowing the rounding the card prints. A value the authors computed from the rows, a mean or an s.e.m., is in no cell: say how it was computed and `check` recomputes it, for example `- computed:: mean of LH (ng/ml) where Group = CNO` (`FORMATS.md`, evidence Codes).
2. **Numbers in the text or a table.**
3. **The PDF's vector drawing.** `python3 tools/mesh.py figure P012 <page>` writes a page image with a coordinate grid (to `index/.scratch/`) and lists the captions, panel letters and pictures on the page. View it and choose one panel's box in points, taking in its tick labels and legend. Then `python3 tools/mesh.py figure P012 <page> x0,y0,x1,y1 F2c` writes `P012-F2c.webp` (the panel as an image) and `P012-F2c.csv`: every bar, marker, error bar and line vertex, converted through the axis tick labels, each with its reading error. It flags values outside the axis range, one-sided or asymmetric error bars, and series missing from the legend. Use `--logy` for a log axis. **Where the tick labels are drawn as outlines, not text,** `figure` says so, finds the tick marks and prints where they stand: read their values off the image and run it again with `--yticks 0,1,2,3` (bottom to top) and `--xticks ...` (left to right), one value for each mark; `--ycal value@position,...` is for an axis with no marks. A curve that the PDF draws as the filled outline of a line is read along its centre, as samples; letters drawn as outlines are left out of the rows. A reading by eye of a panel that is a drawing is provisional: in one test 6 of 10 were off by more than the error they stated.
   **Names.** A panel is `F2c`, small whatever the paper prints; a figure supplement such as "Figure 4—figure supplement 1", panel B, is `F4-s1b`, in the file, the anchor and `figures_not_needed::` alike (the command takes the paper's own wording too; `--si` where it stands in the supplement's PDF).
   A panel with a **second y axis on the right** cannot be read in one pass: every value would be converted through one of the two axes. `figure` detects numeric tick labels on both sides, says so, and flags every row until you resolve it; read the panel once per axis, with a box that takes in only that axis's labels, or give `--ycal value@position,value@position` for the axis the series you want belongs to. Keep only the series that axis carries from each pass.
4. **A panel that is a picture.** The command says so. For a bar chart, read the tick values off the image and rerun with `--yticks 0,0.1,0.2,...` (bottom to top); the bars and error bars are then measured from the pixels. Anything else is read by eye from the image, with a reading error of at least half the finest tick interval, and the rows are written into the .csv by hand.

Then look at the image and the rows together. Delete rows that are not data, name the series and categories (rotated labels are not matched), take the meaning of the error bars from the caption, and add a `#` line saying what was checked. A broken axis is read one segment at a time, with one box each.

A card that cites a figure value has `via:: figure`, an anchor such as `F2c, p6`, and the value with its reading error and how it was read: `- value:: [[x]] = 0.354 ± 0.002 (Fig. 5C, POM Linear, read from the picture)`. The prose says the same, including what the error bars are. `check` compares each such value with the panel's .csv. Where the text also states a value, compare the two; a difference larger than the reading error is an `oddity` card.

**A result read off a figure or a table shows it (2.3.15).** For a figure the card embeds the crop in its prose (`![[P012-F2c.webp|400]]`), or its anchor names a panel that has a crop (`F2c, p6` with `P012-F2c.webp` in the folder). A table is shown by its transcription: the card anchors the table (`T2, p5`, with `P012-T2.csv` in the folder) or links the file in its text (`[[P012-T2.csv]]`); a crop of the table (`T2`) does as well. `check` warns of a card with `via:: figure` that shows no crop and of one with `via:: table` that shows neither, and `owed P012` lists the two under separate counts. The concept cards then show the figure by themselves: `build` puts every crop a card embeds or anchors on the cards of the concepts that card names.

### Equations

Extract every equation the source states, printed or defined in words, as LaTeX. Text extraction garbles mathematics, so equations are transcribed from the page image, never from the anchored text.

1. `python3 tools/mesh.py equations P012` lists the displayed equations with their boxes, each numbered in the list: a block that carries an equation number at the end of its line, or shows a relation or operator sign, stands off from the paragraph and is more than values stated; the numerator, the denominator and the limits of one equation are one candidate with one box. A running head, a heading, a list of keywords, a table's cells, a caption, a figure's lettering and a reference are never listed. It cannot see equations drawn inside figures, set in a line of prose or defined only in words: look at the pages, the figures and the methods too (`--why` lists what shows a sign and was passed over, with the reason). A candidate that is no equation (a key to sample names, a row of an uncaptioned table) is recorded once and never asked for again: `python3 tools/mesh.py equations P012 --not <its number> "<why>"`.
2. Crop each printed equation: `python3 tools/mesh.py figure P012 <page> x0,y0,x1,y1 eq4`, using the equation's own number, or the figure it sits in (`eqf5b` for one inside Fig. 5B). This writes `P012-eq4.webp` (a `.png` where Pillow is not installed); `figure` prints the name to embed.
3. Read the image and write the LaTeX. Put it on the card that states the relation (usually a `model`, `definition` or `method` card): in the prose as a `$$ ... $$` block followed by `![[P012-eq4.webp]]`, with each symbol explained and linked to its concept; in Codes as `- equation:: <the same LaTeX> (eq. 4)`; and `eq4, p3` in the anchors.
   **The symbol lines are part of transcribing an equation (2.3.15).** Under the equation line write one line for each symbol, a Latin or Greek letter with its subscript: `- symbol:: q_{max} = [[binding-capacity]] — the capacity the film levels off at; unit 1`, or, where the vault holds no concept for it, `- symbol:: K = none — the affinity constant, which no concept holds`. Choose the concept from the page and from the variables the card already names (`python3 tools/mesh.py symbols P012` lists the symbols owed and those candidates; it never writes a line). A name of several letters is one symbol: `- symbol:: BC50_i = …` answers for `BC50_1` and `BC50_2` and owes none of its letters, so write the line for the name where `symbols` lists its letters one by one. No line is owed for an operator, a numeral, `e`, `\pi`, a function such as `\log`, the d of a derivative or an integral, or the index of a sum. `check` warns of an equation with a symbol no line names, and refuses a line that links a card that is no concept or names a symbol the equation does not hold. An extraction agent in a batch writes these lines on its own paper's cards. It is these lines that let a concept card say which symbol stands for it in each source (`symbols --concept <concept>`), and a theory card take its mathematics by link.
4. An equation defined only in words ("the square root of the sum of squared differences") is written out too, anchored to its paragraph, and the prose says that the paper prints none. Add nothing the source does not state: where it leaves a choice open (a sign convention, a normalisation), say so instead of filling it in.
5. Check each transcription: `python3 tools/mesh.py latex P012-007` draws the LaTeX beside the cropped original. Compare symbol by symbol: subscripts, signs, limits of sums, and what is in a numerator.
6. **At the end of extraction every captioned figure and every displayed equation is carded or accounted for (2.3.15).** `python3 tools/mesh.py figures P012 --coverage` sets the figures and tables that the anchored text captions against the crops, and the displayed equations that `equations` lists against the equation lines carded; `mesh.py owed P012` lists what is left. One that needs no card is named on the source card with the reason: `- figures_not_needed:: Table 1 — its rows are in the anchored text`, `- equations_not_needed:: eq. 3 — a step of a derivation whose result is carded as eq. 4`. A table transcribed to `P012-T1.csv` needs no crop. Figure supplements count as figures; one that the text only lists, its image being on the article's page alone, is fetched as supplementary material or accounted for by name (`- figures_not_needed:: all figure supplements — <why>`). Neither list is complete: equations inside figures, equations set in a line of prose, equations given in words and inline symbols are not listed, so look at the pages too.

### Oddities: say which kind (2.2.0)

An oddity card holds one of two different things, and every oddity card you write says which, on its own line:

- `- oddity_kind:: unexplained`: a result the authors, or you, cannot account for, which runs against the paper's own
  account or against expectation with no explanation given. In the demo vault: one film at 35 °C showed a transient
  rise in capacity that the authors could not explain (P001-006).
- `- oddity_kind:: reporting`: an inconsistency or slip in how the paper reports: numbers, labels, legends, citations,
  counts or declarations that do not agree with each other. In the demo vault: four films are reported for the heating
  comparison and one film for the thickness check, with nothing said of how they relate (P002-041).

Only an unexplained oddity is a question for `gaps --ranked`; a reporting one is a check on the paper, which `health`
lists. Once any oddity card in the vault has the line, `check` warns of each one without it.

### Data sets and code

Every data set and every code base or software package the study uses gets a card, so the brain knows what each result was computed from and others can find it again.

1. `python3 tools/mesh.py mentions P012` lists the paragraphs naming data sets and code (with their links and accessions), the paper's cited works that look like databases or software, and the data-set and code cards already in the brain that match. Read the data and code availability statements and the methods yourself too; the list is a starting point.
2. For each one the study uses (not merely mentions): find its card (`find <name>`) or make one (`id D` or `id C`) in the format of `brain-mesh` FORMATS.md, and add `- used_by:: [[P012]] — how the study uses it`. A data set the paper itself releases is a data-set card too. A database or catalogue the study only looks things up in (structures in PubChem, a supplier's list, a compendium) gets `- role:: lookup` on its card, so that it does not make its users count as one group.
3. A code card summarises the code as its README would. Read the README (`python3 tools/mesh.py repoinfo <github URL>`, or the repository page) before writing; commercial software without a README is described from its documentation and marked `restricted`.
4. Link the evidence cards that rest on it: `- uses_data:: [[D003]] — training set`, `- uses_code:: [[C002]] — model training`. The method card that describes the data or code is the usual place.
5. **Say what the data hold (2.2.0).** When you card a data set, read the deposit's own documentation (its README,
   data descriptor or the paper's data section) and write one line for each property it documents:
   `- holds:: <property> = <value> — <where this is documented>`, with the properties `units` (what one row or column
   is, and how many), `conditions` (each condition varied and its number of levels), `repeats` (trials kept, or means
   only), `matched` (whether the same units are measured at every level), `value` (what one value is, its units, which
   way it is signed), `selection` (anything fixed by design that a test might mistake for a result) and `access`.
   `python3 tools/mesh.py dataset holds D003` says what the card states and what it does not state yet. Write only what
   the documentation says; a property it does not document stays unstated, and `health` counts the cards that state
   nothing.

### What a theory will need

A brain can hold thousands of evidence cards and still give a theory nothing to stand on. Capture these nine things on every source, with the lines that exist today (`routes --readiness` counts most of them under **What theory work needs**, 1.52.0). The examples use the demo vault's imprinted polymer film.

1. **Every stated assumption**: an `assumption` card with `underlies::` to each statement that needs it. `- underlies:: [[P012-007-capacity-4-2-at-25c-water]], [[P012-008-capacity-1-3-at-45c-water]]`. In a format-2 vault, add its kind and standing, once: `- assumption:: experimental; untested — no kinetic data are shown at either temperature` (kinds and standings in `skills/brain-mesh/FORMATS.md`, Format 2).
2. **Every model**: a `model` card with its equation transcribed and checked with `python3 tools/mesh.py latex P012-015` (Equations, above). `- equation:: Q(T) = Q_0 - k\,(T - T_0) (eq. 2)`.
3. **What a model was fitted on and what it was tested on**: `uses_data::` for the fitting data, and the test data named in the card's prose, saying plainly when the two are the same. `- uses_data:: [[D003]] — fitted on: capacities of 12 films between 25 and 45 °C`, with "It is tested on the same 12 films: no held-out data" in the prose. The lines `fitted_on::`, `tested_on::` and `test_kind::` say it so that `mesh.py tests` can list it (**Lines recorded at reading time**, below).
4. **Numbers in full**: the unit, the uncertainty with its kind (standard deviation, standard error, 95% interval, range) and n inside the `value::` text. `- value:: [[binding-capacity]] = 4.2 ± 0.3 mg/g (standard deviation, n = 4)`
5. **The data set behind a result**: `uses_data::` on the observation. `- uses_data:: [[D003]] — the rebinding capacities this value is the mean of`
6. **Null results with their sensitivity**: `null::`, with the detection limit or the power after ` — ` where the paper gives it. `- null:: true — a change above 0.3 mg/g would have been detected (power 0.8, n = 4)`. In a format-2 vault write the smallest effect the test could have seen as `- null:: true — bound 0.3 mg g-1 (power 0.8, n = 4)`, or `— no bound given` where the paper gives none.
7. **Predictions the authors state**: a `claim` card worded as a prediction, with the status that fits: `speculated` for a hedge, `derived` for one computed from a model. `# Films thinner than 200 nm are predicted to keep their binding capacity at 45 °C in water`, with `status: speculated` and `- based_on:: [[P012-015-capacity-falls-linearly-with-temperature]]`.
8. **Where a model, a claim or a result holds**: `when::` lines on the card (**every quantity a figure varies or holds fixed is one**, for a curve or a bar as for a sentence: in the brackets of a value line no tool reads it as a condition; 2.3.16), and a `limitation` card for each stated limit, which `qualifies::` the statements it limits. `- when:: [[temperature]] = 25 to 45 degC`; on the limitation, `- qualifies:: [[P012-015-capacity-falls-linearly-with-temperature]]`.
9. **What each measured variable means**: a `definition` card where the source defines or operationalises a variable differently from the concept card, and for any variable the brain holds two or more values of with no definition card yet (`routes --readiness` counts those), saying how this source measures it. `# Binding capacity is the analyte bound per gram of dry film after 60 minutes of rebinding`, with `- concepts:: [[binding-capacity]]`.

**In a format-2 vault these lines are checked wherever they appear, and owed on a source once `migrate` has brought it to level 1 or more** (its line in `ledger/migration.md`): `check` then warns of an assumption card with no `assumption::`. A new paper in such a vault is written with them from the start. The forms are in `skills/brain-mesh/FORMATS.md`, Format 2.

Read each source to the end, supplementary material included, and record coverage as it is (`coverage::` lines). Where the paper does not give something on this list, say so with `missing::` (`- missing:: statistics — the paper gives no uncertainty for the fitted slope`) and do not infer it.

### Lines recorded at reading time (2.3.0)

Eight lines, in a card's `## Codes`, for every new paper: `n::`, `panel::`, `fitted_on::`, `tested_on::`, `test_kind::`,
`parameter::` (2.3.16), `tested::` and `measured_in::`. **Write them while the paper is open: they come from the paper, and cannot be recovered
later without reading it again.** `check` holds them to the forms below; `tests` and `pool` read them. **Write only what
the paper states.** Where it does not say, write no line: a missing line means "not stated", never "none". Never guess a
number. The examples are the demo vault's.

- **What was counted, `n::`.** `- n:: <number> <unit of analysis>[; <number> trials]`, as in `- n:: 3 films`. Exactly one
  line on a card that carries a `value::` line, and only where the paper gives one clear count.
  - The unit of analysis is the independent thing the card's statistic is taken over (subjects, animals, cells, samples,
    films, batches, pairs). Give that one count, plus trials where the paper gives them.
  - No replicates, concentrations, repeats per condition or sessions; no second unit nested in the first.
  - No line where the card's value is itself a count, a constant, a setting, or a number the vault's reader computed or
    read off a figure; no line where the paper gives no count or only a range.
  - `check` accepts a card with a value and no `n::`, and `health` reports how many there are as information, not as a fault.
- **The panel, `panel::`.** `- panel:: <number> <what the set is made of> — <its name or how it was chosen>[; list in [[D###-…]]]`,
  as in `- panel:: 1 analyte — analyte X, the only molecule tested`. One line for each distinct stimulus or sample set of
  the paper, on the first method card that describes it, never on a result card. No concentration in the line. A subset
  of a set already given takes no line.
- **What a model or analysis was fitted on and tested on, `fitted_on::`, `tested_on::`, `test_kind::`.** Once per model or
  analysis, on its model card, or on the method card where the analysis is described only there. **One statement per
  model:** never repeated on result cards.
  - `- fitted_on:: [[D001]] — capacities of 12 films between 25 and 45 °C` (a model whose parameters were all fixed in
    advance has none), `- tested_on:: [[D002]] — six films from a second batch`. Where no data-set card exists, write the
    data in words in place of the link.
  - `- test_kind:: independent data — the second batch was made and measured after the fit`. The kind is one of
    `independent data` (collected separately from the fitting data), `held-out part` (part of the same data set kept out
    of fitting), `cross-validated` (every part fits and tests in turn), `same data` (scored on what it was fitted to) and
    `not tested` (the paper reports no test of the fit), then one clause in the paper's terms. `check` warns of the last two.
  - A model tested in two ways takes two `test_kind::` lines, the stronger first.
  - A model derived from theory and never fitted is `not tested` only where it is compared with no data, and
    `independent data` where its predictions are compared with data.
  - **A check inside the paper's own simulation is `not tested`, and the clause says so** (2.3.16): `- test_kind:: not tested
    — checked only against films the authors simulated from the same equations`. No measurement could have gone against
    the model. A simulated result names its model by the links there are, `obtained_by::` or `based_on::` with the model
    card as target, and carries no `tests_model::` line.
  - A fit to one statistic of a data set scored on another statistic of the same data is `same data`. So is a part kept out
    of the fit that was also used to choose settings (how many parameters, a threshold, which variant to keep; 2.3.16).
  - Parameters fitted on one kind of sample and tested on separately measured samples of another kind is `independent data`.
  - A card that already has `fitted_on::` or `tested_on::` keeps them and gains the `test_kind::` line.
- **How each parameter of a model was set, `parameter::`** (asked for since 2.3.16), on the model card, or on the method card
  where the analysis is described only there, one line for each parameter: `- parameter:: [[binding-capacity]] — fitted; Q_0,
  the capacity at the reference temperature`, or under the paper's own name for it where no concept means it, `- parameter::
  reference temperature — fixed = 25 °C`. The state is one of `fitted` (adjusted to the data of `fitted_on::`), `fixed = <value
  with unit>` (set in advance at a value the paper gives), `assumed = <value with unit>` (taken from other work, or chosen
  without fitting) and `free` (left as a symbol, no value given). A value left in the prose of a method card is found by no
  tool. A relation with no parameter has no line.
- **Which model a result tests, `tests_model::` (2.3.15).** Whenever the paper sets a result against a model, on the
  observation or oddity card of that result, one line for each model:
  `- tests_model:: [[P003-040]] — holds; our own capacity at 45 °C against the line through Smith and Jones's two points`.
  The outcome is `holds`, `fails` or `in part`, as the paper's own comparison shows it, then what was compared with
  what in one clause. The target is the model card, or the method card where the analysis is described only there, and it
  may be of another source: a result that tests an earlier paper's model names that paper's card. A result with no such line
  can sit under a general statistic, and no theory that rests on the model is set against it. Two readers who had not seen
  each other's lines agreed on 250 of 280 results whether the result tests a model; 29 of the 30 differences were a link the
  first had missed, and one the other way. So look for it on every result, and settle these eight points as they stand
  here, not afresh (2.3.16):
  1. **Data the model came from.** Data a model was fitted to, chosen by or drawn up from cannot show that it holds: a
     straight line that passes through the six films it was drawn through gets no `holds` line, and no `in part` line for
     the films it fits. Two things do count on such data. A model that fails there, or loses there to a rival the paper sets
     beside it: `fails`, or `in part` where it fails for some of the cases, and the clause begins `on the data it was fitted
     to`. And a quantity the model fixes in advance and the analysis left free, which may hold: `holds; the Hill slope was
     left free and came out at 1.0 ± 0.1, where one kind of cavity requires 1; the isotherms the model was fitted to`. A
     maximum the model requires to be common, an extra parameter shown not to be needed and a prediction with no adjusted
     parameter are of this kind.
  2. **Whose arithmetic.** What counts is that the paper compares these data with the model, in a number, a figure or words,
     not who worked the number out. A comparison the paper never makes gets no line.
  3. **Repeats.** Where two cards report one measurement both keep the line, and the second says `the same measurement as
     [[P001-003]]`, so that it is not counted twice.
  4. **In part** needs two cases or more on the card, at least one each way: the capacity follows the line in water and not
     in acetonitrile. One case holds or fails. Judge this card's result, not another's. An effect whose size nothing explains
     is no failure unless the paper says that this model cannot account for it.
  5. **After the fact.** An explanation found after the result counts only where it rests on something known independently of
     that result, and another value of it would have gone against the model: a swelling measured on separate films, not one
     inferred from the capacity it is to explain.
  6. **The right target** is the model whose own statement the paper sets against the result. Where that statement stands only
     on a `claim`, `cited` or `definition` card, a rival the paper states or cites and then tests, the paper owes it a
     `model` card: make the card, then link it.
  7. **Inconclusive.** Where the paper itself calls the comparison inconclusive, no line.
  8. **Held out.** Films left out of a fit and then compared with it are a `held-out part`, whatever the reason they were
     dropped.

  **The outcome of a fit or a test is a result, with an observation card of its own**, also where the paper gives it only in
  words ("the line describes the later films well; no error is printed"). Left as a sentence on the model card, it is
  nothing the line can sit on. The model's `test_kind::` must agree with the results that name it: `check` warns of a `holds`
  on a model tested only on the data it was fitted to whose clause names neither data it was `not fitted to` nor a quantity
  `left free`; of a model marked `not tested` that a result says it tests; and of a method card that a result tests and that
  has no `test_kind::`.
- **Whether an assumption is tested, `tested::`**, on every assumption card: `- tested:: not in this paper` (first look
  through this paper's own results for one that contradicts it, though nobody set it up as a test; 2.3.16), or
  `- tested:: in this paper by [[card]] — <what the test shows>`, `by [[card of another source]] — …`,
  `contested by [[card]] — …`. `python3 tools/mesh.py stated "<the assumption as a statement>"` looks for a test elsewhere.
- **The space the measured quantity lives in, `measured_in::`**, on every observation and model card, once, where the
  vault declares spaces (`python3 tools/mesh.py spaces` lists them and their levels; the examples take `medium`,
  `material` and `response`): `- measured_in:: response — analyte bound by the film`.
  - One space, `<space>` or `<space> / <level>`: that of the quantity measured or modelled, read from the card's
    statement, not of everything the card mentions. A film's thickness is `material` although the solvent is `medium`.
  - Where the vault's own definition of its spaces settles which of two spaces a kind of measurement belongs to, the
    vault's definition decides and these examples do not.
  - A card that relates two spaces takes the space of the quantity predicted or explained. A card that measures nothing
    in a space: no line.

**Optional: a measured relation between two spaces, `space_map::` (2.3.2).** No card owes one, and `health` does not count
them. Where the vault declares spaces and an observation, model or oddity card reports, with a statistic, how one space
relates to another (or one level of a space to another level), one line on that card may say so, and it must be typed:

`- space_map:: <space>[ / <level>] -> <space>[ / <level>] — <kind>; <statistic> = <value>; over <number> <items>; <what was related, in a few words>`

as in `- space_map:: medium -> material — manipulates; difference = 18 %; over not stated; heating the water against film
thickness` (`over not stated` where the paper gives no number).

- The kind is one of `decodes` (a model computes or decodes the second from the first), `preserves distances` (distances or
  similarities among items in the first are compared with those in the second), `correlates` (two scalar quantities, one in
  each, are correlated or regressed), `manipulates` (the experimenter changes something in the first, other than which
  stimulus is given or how much, and the second is measured) and `none found` (a test for any of these that found nothing).
- The direction runs from what is taken as given to what is predicted or measured in response. For `preserves distances`
  and `correlates`, the upstream one first, in the order `spaces` lists the spaces and their levels.
- No line where the card gives no statistic, nor for how a response depends on which stimulus is given or how much of it.
  At most one line a card.

**Optional: a measured property of a space, `space_geometry::` (2.3.7).** No card owes one, and `health` does not count
them. Where the vault declares spaces and an observation, model or oddity card gives, as a number or the outcome of a formal
test, a property of a space itself or of activity in it, one line on that card may say so, and it must be typed:

`- space_geometry:: <space>[ / <level>] — <property> = <value>; estimator <estimator>; over <number> <items> x <number> <units>`

as in `- space_geometry:: response — dimension = 3; estimator participation ratio; over 12 analytes x 30 films` (`over
<number> <items>` alone where the estimate has only stimuli).

- The property is the first of these that the card gives, with its value and an estimator from its own list:

  | property | value | estimator |
  |---|---|---|
  | `dimension`: the number of axes or components needed | a number or a range (`8-10`) | `participation ratio`, `variance threshold` (the share may follow in brackets), `intrinsic dimension`, `embedding fit`, `rank`, `topological`, `not stated` |
  | `shape`: the outcome of a test of what kind of space fits, or a radius or curvature | `Euclidean rejected`, `Euclidean not rejected`, `hyperbolic fits` or `spherical fits`; a radius or P value may follow in brackets | `topological`, `embedding fit`, `not stated` |
  | `sparseness` | a number, a percentage or a range of either (`3-15 %`) | `population`, `lifetime`, `not stated` |
  | `clustering` | a number, a percentage or a range of either (`3-15 %`) | `cluster count`, `silhouette or index`, `separation statistic`, `not stated` |

- The first count is of the stimuli, the second of the units measured (films, sensors, subjects), each a number followed by
  a word or two. Take both from the paper, for the set the estimate was made on.
- `check` warns of a dimension larger than the smaller of the stimuli less one and the units. Go back to the page: the
  estimate, a count or the estimator was misread, or the paper has an oddity to card.
- No line where the card gives neither a number nor a test. At most one line a card.

**On both of these lines the number is one the card or the paper prints; nothing is computed** (2.3.7). Where a manipulation
is reported only as two values, control and changed, write `difference = <control value> to <changed value>`, both exactly
as printed, with their unit: `difference = 4.1 to 2.6 nmol per g`. Use `fold change` only where the source prints that fold
change. Do not rewrite a percentage as a fraction. On a `space_geometry::` line `<`, `>`, `≤`, `≥` or `about` may
stand before the number, and no other words beside it.

Do not write `input::` or `output::` lines: two independent readers agreed on them less than half the time.

## 4. Concepts

For every material, variable, technique and mechanism a card mentions, run `python3 tools/mesh.py concept "<name>"`. It shows existing concepts, names already proposed (PROPOSED) and names the user has turned down (REJECTED).

- An existing concept covers it: link that card. If the paper uses a new name for it, add the name to the concept's `aliases`.
- Already proposed: link that exact name.
- Nothing covers it: first ask whether it needs a concept at all. A term that only this paper uses, and that no `when::` line needs as its variable, gets no proposal: link the nearest existing concept and leave the word in the prose, and its number, if it has one, on a `stat::` line (step 3). Propose it when a condition hangs on it, or when it is a quantity or a thing the field names and other papers will name too; never create the card yourself. `python3 tools/mesh.py propose <slug> "<one-sentence definition>" --from P012 --kind <entity|variable|count|technique|concept> [--unit 1] [--alias "other name"] --broader <concept>` (or `--part-of <concept>`), then link the proposed name from the cards. Give the parent: the concept it is a kind of (`--broader`) or a part of (`--part-of`); where the paper brings both a new thing and its new parent, propose the parent first and name it. Every adoption carries a parent link (`brain-mesh-access`, **Proposed concepts: the four rules**), and you have just read the passage that says where the thing belongs. The title is made from the slug with the capitals your aliases spell (`--alias "GnRH neuron"` gives "GnRH neuron"), so give the properly cased name as an alias, or `--title`. New concepts are the user's call (`brain-mesh`, **Concept cards**): at the end you list the proposals for them to adopt. Exception: the user has told you to make it, or a vault rule in `CLAUDE.md` does; then `propose` it and `adopt <slug> --broader <concept>` (or `--part-of`). Where the rule makes a term that belongs under nothing in the brain (a generic statistics variable, say), `adopt <slug> --top "<why it has no parent>"`, with `--low "<why>"` where the rule sets it low.
- A variable whose values are things (solvent, strain, polymer) is `categorical`, and each value is its own concept card: one the vault lacks (a new species, say) is proposed first, or `check` refuses the `when::` line.
- Record the system as conditions, not only in the prose: organism or species, preparation (in vivo, slice, culture, in silico), level of organisation (molecule, receptor, cell, circuit, behaviour) and stimulus class, as categorical `when::` lines wherever the paper states them. The discovery miners can only look across what is coded (`brain-mesh-discover`). The conditions use the concepts `species` and `preparation` (both categorical); propose them if the vault lacks them.
- **Say where a proposed concept would sit** (1.47.0), where the vault names spaces (`python3 tools/mesh.py spaces`). In the proposal's definition or its note say the space and level, or the mapping it is about, and the property it would take; a concept proposed as a kind or a part of a placed concept needs nothing, it inherits. After the user adopts it, `adopt` says if it is in no space: place it on their word with `spaces set`, and mark a property with `spaces role` where they give one. Never place a concept to quiet the reminder.
- **Write a condition the way the brain already writes it.** `python3 tools/mesh.py matrix <variable>` shows the values other sources give it. One system under two values, `[[solvent]] = [[water]]` here and `= in water` there, or one named batch under two concepts, is two conditions to every tool that compares results: `health` lists what looks like one condition written in two ways, for the user to settle.
- **Say which one** (1.39.9; `python3 tools/mesh.py parallels` lists the cards still paired for want of it). When a card's value belongs to one named member of a class the brain holds as an entity concept (one odorant, one receptor, one cell line, one data set), add a condition that names it: `- when:: [[odorant]] = acetophenone`, `- when:: [[olfactory-receptor]] = OR51E2 (human)`. The class is the entity concept; the name is plain text, with any note in brackets after it, and needs no concept of its own. Two lines for a value that belongs to a pair (a receptor and its ligand), one line each for the components of a mixture. Without the line, a threshold for one odorant and a threshold for another are the same variable under the same conditions, and the brain takes them for parallel results or for a contradiction; with it, cards that name different members are kept apart. Write the name the way the field writes it and the same way every time.

Use the concept's canonical unit in `value::` and `when::` lines where the conversion is exact; otherwise keep the paper's unit and say so on the concept card.

### Scan the paper for every concept in the brain

The cards so far follow the paper's own argument. The brain also needs everything the paper says about the concepts it already holds, including things said in passing: a mechanism mentioned in the introduction, a property noted in the methods, a comparison in the discussion. Once the passes above are done:

1. `python3 tools/mesh.py scan P012` looks for every concept in the brain across the paper's text and supplementary text (names and aliases; British or American spelling; singular or plural; word stems too for high-priority concepts and sources). For each concept it lists the passages no card of this paper covers, with the sentence and the works the paper cites in it, and writes the worklist to `P012_scan.md`. It also lists the paper's cards whose passage cites works but which carry no `cites::` line.
2. Work through every concept under **To do**, passage by passage, as `brain-mesh-concept-scan` says: card each new fact (linking the concept, with `cites::` for the works cited there); add a passage that restates a fact already carded to that card's `anchor::`; or write on the concept's `decided::` line why there is nothing new.
3. Run `scan P012` again until **To do** is empty. Low-priority concepts are listed but need nothing.

## 5. The new-card checker: no pointless duplication

The test every new card must pass: it adds a new statement, a new source for a statement, new conditions, or a new relationship. Otherwise it is an edit to an existing card.

1. **Same source, same statement: one card.** Papers repeat themselves across abstract, results and discussion. Card it once, anchored where it is most specific, and add the other places as extra anchors.
2. **Different source, same statement: never merged.** That is independent evidence. Give it its own card and link it to the existing one (`replicates`, `contradicts`, `extends`) with a reason.
3. **Concepts: match before create** (step 4). A synonym becomes an alias.
4. **Findings, tensions and gaps: search first.** New support for an existing finding is added to that finding. A new card is justified only when the scope differs, and its title must say how.
5. **Background claims repeated across papers.** One `cited` card per reference and claim. When another source cites the same thing, add `- also_cited_by:: [[P013]]` to the existing card (the one line written on another source's card; an extraction agent in a batch names it in its progress note for the session to write). If the cited paper is itself in the brain, link its own card instead of carding the hearsay.
6. **Definitions.** Card a definition only when the source defines or operationalises the term differently from the concept card, or when the brain holds two or more values of a variable and no definition card for it yet (step 3, **What a theory will need**).
7. **Later discoveries.** Merge with `brain-mesh-housekeeping`: the older id survives and the other is retired with a pointer.

The tooling enforces these at three points: `split` refuses a same-source duplicate; `python3 tools/mesh.py neighbours P012` lists, for each new card, the most similar existing cards and what each calls for; `build` reports same-source near-duplicates, unlinked parallel results from different sources, repeated background claims, near-identical concept names and overlapping findings. Clear every one, or state why it stands.

A same-source duplicate is judged on the variable, the conditions and the numbers of the value line; a range (`1 to 33`, `1–33`, `between 1 and 33`) counts as its two ends, never as its lower bound. Where two cards of one source share a number but state different things (different samples, different comparisons), record the judgement with `python3 tools/mesh.py contradictions dismiss values:P012-035~P012-054 "<why they differ>"`. Never reword a value line to get past the check.

## 6. Link

The web grows from the bottom up, card to card.

- **Within the source.** Each observation gets `obtained_by` its method. Each claim and model gets `based_on` its observations. Each limitation `qualifies`, and each assumption `underlies`, the statements it affects.
- **Across sources.** Run `python3 tools/mesh.py neighbours P012`. For every candidate ask: where does this card fit, and does it replicate, contradict, support, extend or qualify that one? Add the link with a reason, or decide the two are unrelated.

A link should tell a reader something they would want to follow. Do not link cards merely because they share a concept; the concept hub already does that.

### Go through the results for those that test a model (2.3.16)

A reader who only cards what the paper says misses about one in four of the links between a result and the model it tests, so
this is a step of its own. `python3 tools/mesh.py tests P012 --look` lists the paper's results that name no model, and beside
each model card, and each method card that alone describes one, the results to hold against it, those that link it or share a
variable or a condition with it first. Go through all of them, for every model, with the paper open; the eight rules of
**Which model a result tests** decide. The list also names:

- a model said to be tested that no result names: card the outcome of the fit or test, and give that card the line;
- a claim, cited or definition card that states a model, theory or hypothesis: where the paper sets it against a result it is
  a rival, and owed a model card;
- an assumption marked `not in this paper`: look for a result of the same paper that contradicts it;
- a model card with an equation and no `parameter::` line.

Then record it: `python3 tools/mesh.py tests P012 --looked "31 results, second reader"` writes
`- tests_looked:: <date> | 31 results | second reader | …` on the source card. The number is that of all the paper's result
cards, and the command refuses another. Record only what was done. Where the paper has a second reader (step 7), that reader
goes through the list, because the links missed are nearly always the first reader's.

### The claims card

Every paper, preprint, thesis or report gets a claims card, `P012-claims.md`. **Write it now, once the source's own cards are linked to each other and before the contradictions pass**, whose first step reads it (2.3.16); the extract gate asks for it. What it feeds is not known yet: write `no finding yet`, and put the findings in at step 8.

1. `python3 tools/mesh.py claims P012` lists the source's claim cards, what each rests on and which findings cite it, and writes a skeleton.
2. Choose the **main claim**: what the paper says it shows. It is usually in the abstract and the last paragraph. Link the claim card that states it.
3. Choose up to five **sub-claims**, the claims the main one depends on, in the order the argument needs them. Fewer is better than padding.
4. On each claim's line, link:
   - the paper's own evidence: the claim card that states it, and the observations or models it rests on;
   - `no finding yet`, replaced at step 8 by the findings, tensions, gaps or hypotheses it feeds. A finding linked here should cite some of that evidence. If it does not, add the evidence to the finding or drop the link.
5. Write **How far the evidence carries it** in your own judgement:
   - where the paper's evidence is strong;
   - where it is thin (single runs, overlapping error bars, untested conditions);
   - what the paper does not show.
6. Set status `checked` after comparing the card with the paper's abstract and conclusion.

### Read for contradictions and propose them

Every paper is read against what the brain already holds. Each possible contradiction is graded by the one definition (`brain-mesh` SKILL.md, **What counts as a contradiction**, which rules where this section and it differ) and proposed; it counts only once a second reader confirms it. Contradictions are kept, not smoothed over: they are where theories, hypotheses and experiments come from. Conflicts are found where a paper sets out to test, correct or criticise another, or where a later paper does that to it, so read for them; shared words or a shared quantity are not evidence of a conflict. `python3 tools/mesh.py contradictions help` lists every command.

1. **Open a pass.** `python3 tools/mesh.py contradictions pass start --by "<your name as a reader>" --how "<the steps you will read>" P012` returns a pass id (`C004`) and writes it to `ledger/conflict-passes.md`. A pass may cover several sources (`... P012 P013`); the order you read them in does not matter. `--how` names the steps of item 2 you will actually do, by their names: "claims, cited works, arguments, numbers" for all four; a shorter list where you leave one out (a source with no claims card: "cited works, arguments, numbers"). Keep one label for one way, so that `coverage` can compare ways of reading. Give every proposal below `--pass C004`.
2. **Read, in this order.** In trials most conflicts came from (b) and (c), so spend the time there.
   (a) **claims:** the paper's claims card (`P012-claims`). It is a filter more than a source of finds: it tells you which of the pairs in (b) are worth opening. If the source has no claims card, skip this step and say so in `--how`; `contradictions cited` says when one is missing;
   (b) **cited works:** `python3 tools/mesh.py contradictions cited P012`, after a build, which ties the paper to the reference card that other sources cite it by (where that card is already `held` with no `held:: [[P012]]`, write the line by hand; without it the later sources that cite the paper are not listed): every work it cites that the vault holds, with this paper's citing cards (results and claims first), that work's claims, and the cards of that work offered beside them; and every later source in the vault that cites this paper, with its citing cards. Each line is a prompt: open both cards and read them in full before grading, and count only those as pairs read. The most productive pair is a card that reports another work's result set against that work's own card of it. A faithful report is the same finding counted once (none); a misstated one is a conflict to propose with `--misreport`. A held work the list flags as having **no evidence cards** is often the very work the source argues with: record each conflict with it as a proposal against that work (item 3), so that the work goes up the reading queue. Where the list flags that the year cited differs from the year held, check that the vault holds the version the paper cited: a different version of the data is a scope condition;
   (c) **arguments:** the passages where its authors argue with others: the introduction and the discussion;
   (d) **numbers:** its headline numbers, null results and stated mechanisms against what the brain holds on the same matter (`python3 tools/mesh.py facts <concept> ...`). Read the findings and the first evidence lines only, and lay a concept out in full with `table <concept>` only where the paper's number is the point.
   Stop when every citing card with a result or claim in (b) has been set beside its work, and (c) is read; do (d) for the paper's headline numbers only. `python3 tools/mesh.py contradictions P012` lists what is already logged on its cards and says how much (b) holds; it does not find conflicts for you.
3. **Propose each one with its grade.** `python3 tools/mesh.py contradictions propose <card> <card> --grade conflict "<the clash in one sentence>" --by "<your name as a reader>" --pass C004 [--why "<why both cannot hold>"] [--ways "<the ways out>"]`; without `--why` and `--ways`, write **Why both cannot hold** and **Ways out** on the card. Word the clash neutrally, as two reports side by side; give `--title` for a short title if the sentence is long. Where a named condition differs and both can hold, it is a scope difference: `--grade scope --condition "<what differs between the studies> — <how it differs>" [--suggests "<what it suggests>"]` (`brain-mesh` SKILL.md, **The condition**). Where one card reports the other's work and misstates it, add `--misreport`. Where the other side is a work the vault holds or cites but has not carded: `--against <P###|R####> --says "<what that work claims, as this source reports it>"` in place of the second card; do this for the works the source argues with most. A clash between two other works found while reading this source: give `--reading P012` with the pass. Grade `none` is never proposed. A pair already on a card is not carded twice: `propose` says so, and in a pass records that this pass found it again. All sides in this one paper: propose it all the same; it gets a second reading like any other and, once confirmed, is listed as a source against itself.
4. **Close the pass** with the pairs read: two cards, one of this source and one of another, each read in full and graded, those graded none included; a one-line prompt is not a pair read. One number, `python3 tools/mesh.py contradictions pass close C004 --read <n>`, or one per source for a pass over several, `--read P012=20 P013=15`, which lets `coverage` compare sources; `pass close` repeats what it recorded. Then build (or sync), which takes a few minutes on a large vault; `propose` does not need a build after each proposal. Leave confirmation to a second reader, who follows `brain-mesh` SKILL.md, **The second reader**, from `python3 tools/mesh.py contradictions review P012`; never confirm your own. A prompt that is not a contradiction: fix the missing condition or unit on the card if that is the cause, otherwise `contradictions dismiss <key> "<why>"`. For two results that are not one quantity, dismissing `values:<card>~<card>` also clears the parallel-results warning, with no link needed.
5. Where the new paper speaks to a contradiction already confirmed, record the decision in step 8.
6. **Small rules for proposing (2.2.0).** A duplicate is the same claim: the same two cards, or the same card against
   the same work. A different claim between two sources that already have an open contradiction is a proposal of its
   own. Where you read an outside source for one side, give its DOI with `--found <DOI>` (it is a lead until carded).
   Where a side is the vault's own reading (`origin:: claude`), `propose` warns: a clash with such a card is first a
   possible card error, so check the card against its page. A pass whose `--how` names claims is refused for a source
   with no claims card. `contradictions cited P012` lists each "beside" set once, and shows the abstract on file of a
   cited work the vault does not hold. A second reader may be given only the proposals to grade, `contradictions review
   V004 V007`; `confirm` then says only "recorded" until that reader has nothing left to grade, so one outcome cannot
   steer the next reading. `show <card> --plain` prints a card's own statement and Codes for a reader, and `facts
   <concept> --limit n` caps its evidence list.

## 7. Verify against the PDF

1. `python3 tools/mesh.py check P012` also flags observations whose numbers are not coded, observations without a method and claims without a basis unless a `missing::` line says why, and figure values without a data file or a reading error. It confirms that every anchor exists, every `loc::` phrase occurs in its paragraph, and every number in a `value::` line occurs in the source. Resolve each warning.
2. `python3 tools/mesh.py sample P012 10` prints ten random cards beside their source paragraphs. Read each pair: is the statement right, are the conditions complete, is the status fair? For a source that a decision will rest on, check every observation.
3. Run `python3 tools/mesh.py build` and look at `P012_marked.pdf` page by page, as images. Every card should sit on the passage it describes. A card that `build` reports as having only a page-level marker has a wrong `loc` or anchor; fix it. Then read what is not highlighted: any unmarked sentence that states a method, a result, a claim or a caveat is a missed card. `python3 tools/mesh.py unread P012` lists every paragraph that no card is anchored to; go through the whole list, since a paragraph can be covered by a card anchored next door, or not covered at all. End matter counts: data and code availability, and summaries not written by the authors, can hold facts or discrepancies worth a card. Card what was missed, or record in the coverage lines why that part was left.
4. Every card the reading changes (its title, prose or a value: not a link or a `when::` line added) gets `- corrected:: 2026-11-20 — <what was wrong and what it says now>`. Once the paper is joined to the brain, a hub or synthesis card that links a corrected card and was last updated before the correction owes a look (`check` and the integrate gate of `ingest` list it): carry the correction into each line that rests on the card, or confirm the line still holds, and set the card's `updated:` date.
5. Record the extraction in a `pass::` line on the source card, for example `2026-11-20 | full | 84 cards | verified 10 of 10 sampled, marked pages reviewed`, and set its status to `extracted`.
6. **The second reader**, who did not write the cards, reads every observation and model card and a random sample of the rest against the page images and the marked PDF, corrects what is wrong (item 4) and records `- pass:: 2026-11-21 | verification | 84 cards | <what was read, what was corrected>`. Only this line passes the verify gate. Where no second reader can be started: `ingest P012 self-read "…"` (**The pipeline**, above).

## 8. Integrate upward: update a card or create one

As the brain grows, two failures threaten it. Lumping: one finding becomes a catch-all whose sentence is no longer true of all it cites. Splitting: near-identical findings, gaps or tensions multiply and scatter the evidence for one idea. Every kind of card has an identity, what makes two of them the same card. New material that matches an existing card's identity updates that card. Material that differs only in scope gets a sibling card, with the scope in its title, linked to the first. Only genuinely new material gets a new card.

| Card | The same card when… | A new source usually means |
|---|---|---|
| Evidence | same source and same statement | new cards, linked to the earlier ones; another source's cards are not edited, but for the one line `also_cited_by::` on a `cited` card (step 5) |
| Concept | the same thing is meant (a synonym is an alias) | update the hub; a narrower concept only when a result depends on the distinction |
| Finding | same proposition, same scope (variable, conditions, population) | add `support` or `against` and re-grade; a sibling finding when the conditions differ |
| Tension | the same question would settle it | add to its sides or explanations; a new tension only for a different disagreement |
| Gap | the same measurement would close it | narrow it, mark it fillable, or close it; a new gap only for different missing evidence |
| Hypothesis | the same predictions | update its status; a rival hypothesis only if some observation could tell the two apart |
| Experiment | its registered design | never reused: new results go under its amendments and results |

Two tests keep findings honest:

- **The one-sentence test.** The finding's title must stay true of every card it cites. If adding the new evidence would make the title need "except", "mostly" or "in some conditions", give the new conditions their own finding.
- **The agreement test.** Cards that measure the same quantity under the same conditions must agree within their errors. If they do not, the finding is `contested`: open a tension rather than averaging the disagreement away inside one finding.

`python3 tools/mesh.py place P012` does the first sorting. Grouped by the finding, tension, gap or hypothesis each bears on (`--by-card` lists them card by card), it shows the observations, claims, models and caveats of the new source most likely to bear on it (ranked by the rare concepts they share, and by whether the page already rests on the same quantity) and says what each match calls for:

- **within the finding's scope**: add it as `support` or `against` and re-grade;
- **OUTSIDE the finding's scope**: a sibling finding, scoped in its title and `when::` lines, unless the claim truly holds there too, in which case widen the scope in both title and Codes;
- **CONFLICTS** with evidence the finding already cites: add it as `against` and open or extend a tension;
- **no scope yet**: give the finding `when::` lines first, then decide.

It ends with the results that bear on nothing yet: each may start a new finding if it passes the one-sentence test and is worth building on, or may stand alone. The placement report is a starting point, not the decision: read the finding and the card before acting.

Before raising a finding's grade because another source now supports it, run `python3 tools/mesh.py independence K001`: sources that share a data set or authors count once, and a reanalysis of a study's data never replicates it.

Whenever a finding, tension, gap or hypothesis changes status, add a `- graded:: <date> <status> — <why>` line below its earlier ones. `check` enforces the scope (a finding citing evidence outside its `when::` lines), the agreement test (supporting cards that disagree beyond error) and the grading history.

Then:

- For each main result and claim, act on the placement report as above.
- Turn the authors' open questions and limitations into gap candidates (`brain-mesh-gaps`), searching existing gaps first.
- **Check the workbench.** Does the source support or undermine an open hypothesis, or already answer a planned or registered experiment? Say so on that card, under `## Amendments` for a registered experiment, and tell the user at once.
- **Decide on every open gap, tension, contradiction and hypothesis the source bears on** (below).
- **Complete the claims card** (step 6): on each claim put the findings, tensions, gaps or hypotheses it feeds in place of `no finding yet`.
- **Recheck the discovery cards.** Run `python3 tools/mesh.py discover --recheck` and take every dissolved, strengthened, weakened or re-opened item to the user (`brain-mesh-discover` section 8). It ends with what the new source moved among the routes: opportunities it brought, ingredients that arrived or went, and signals set aside that it reopens. Check too whether the source answers an outside lead or search already on record (`mesh.py outside`). A new paper that answers a seed is often the most useful thing it does.
- **Check what the brain already credited to it.** If other sources cite this work (its reference card has `cited_by::` lines), read each card that credits it (`- cites::` lines naming it, and the hub lines that credit it) against what the source actually shows now that it is read. A credit it does not support (a number it never measured, a claim it never made) is a contradiction of kind `attribution`: log it with `contradictions add <citing card> <this source's card> "<what is credited and what the source shows>"`. Once read, the work's indexed abstract is superseded: remove its `## Abstract`, `## What it claims`, `- concepts::` and `- indexed::` (`health` lists any left).
- If the source was in `ledger/reading-queue.md`, `build` marks its reference card held by itself (by DOI, by first author, year, volume and page, or by first author, year and title; set `status: held` and `held:: [[P012]]` by hand if it did not match). Revisit the gap or tension it was suggested for: its `suggested_by::` lines say which.
- A paper the source sends you to (a work it leans on, a result it says is elsewhere) goes on the queue with `python3 tools/mesh.py queue add <doi or R id> --why "<what it would fill>" --from P012`, never as a note.

### Decisions on gaps, tensions and hypotheses

A new paper may close a gap, settle a tension or a contradiction, or decide a hypothesis, and the brain must not go on treating them as open. The end of `place P012`, under **Decisions to record**, lists every open gap, tension, contradiction and hypothesis the source bears on that has no decision for it yet. Read each against the source and record one of these:

| Card | What the source can do | What to write |
|---|---|---|
| Gap | Measures what **What would close it** asks for | status `closed`, `- closed_by:: [[P012-014]] — why it closes it`, a `graded::` line |
| | Answers part of it | rewrite **Unknown** to what is still missing, add the evidence under **What is known**, a `graded::` line naming P012 (status unchanged) |
| | Shows where the answer is (a cited paper) | status `fillable`, queue the paper |
| Tension | Takes a side | add its card to `sides::` |
| | Accounts for both sides | status `explained`, `- explained_by:: [[H002]]` or the evidence, a `graded::` line |
| | Settles it by decisive evidence | status `resolved`, `- resolved_by:: [[P012-020]] — why it settles it`, a `graded::` line |
| Contradiction | Takes a side | add its card to `sides::` |
| | Makes both sides true (a moderator, a difference of method or definition) | status `explained`, `- explained_by::` the evidence or hypothesis, a `graded::` line |
| | Shows one side wrong | status `resolved`, `- resolved_by:: [[P012-020]] — why it settles it`, a `graded::` line |
| | Shows it was never a contradiction (a condition one card left out) | fix the cards, status `dissolved`, `- dissolved:: <why>`, a `graded::` line |
| Hypothesis | Tests a prediction | status `supported` or `refuted`, a `graded::` line naming the evidence |
| Any | Touches it but changes nothing | `- reviewed:: <date> P012 — untouched: <why>` |

Then follow the change through the ontology:

- `python3 tools/mesh.py impact <id>` on each card whose status changed, and review what rests on it.
- A closed gap: `check` flags experiments still planned against it. Amend or abandon them (`brain-mesh-experiment`) and record it with a `reviewed::` line on the experiment.
- A resolved tension: `check` flags the hypotheses written to explain it. Re-grade them.
- A resolved tension usually means a finding changes too. Its contested status may go, or a sibling finding may be needed for the conditions now understood.
- `gapsdoc` rewrites the research-gaps document. The reading queue drops closed gaps and resolved tensions by itself.

The integrate gate of `ingest P012` counts the decisions still owed while the source is being ingested (2.3.16), and `check` warns of them once it is integrated.

### Judge the paper's evidence against the conclusions it bears on (2.3.14)

Once the paper's cards are verified and linked, and while the paper is still open, its results are judged against every conclusion they could bear on: this is the calibrate step of `ingest`, which stands between link and integrate. The cost grows with the paper, never with the brain, because the tool hands over only the lines this paper's cards are paired with:

1. **Digest.** `python3 tools/mesh.py calibrate digest P012` prints, by conclusion, each expectation line (`expects::`, or a `predicts::` line of a theory or hypothesis that names its variable) that one of the paper's observation, model or oddity cards is owed a judgement against: the card names, on its own Codes lines, one of the line's variables **and every condition concept of the line**, and states no value that excludes the line's. The card's value, statistic and conditions stand beside it. First on the list, marked "cited by the card itself", comes any card of the paper that a conclusion links in its own text, with the words around the link; such a card is owed whatever it names. A card that names a variable and leaves a condition of the line unnamed is a **possible pair**: the digest counts those per line and does not print them (`mesh.py calibrate pairs --possible --source P012` does), they are not owed, and they never hold the calibrate step. So that a card is found by the lines it bears on, name the conditions a result holds under on its `when::` lines, each as a concept. Write a count or another numeric condition so that it can be read as numbers: one number (`= 2`), a list (`= 1, 2 and 3`), a range (`= 3 to 16`), a bound (`= 2 or more`) or `= n (any number …)`, with any note in brackets; a value in another form keeps the card paired, marked "its value for the condition could not be read".
2. **Judge.** For each pair, one verdict with its reason: `supports`, `contradicts`, `narrows` (it holds only under a condition the line does not state: name the condition), `outside` (the card does not test the line) or `unclear` (it cannot be told from the card). Judge what the card measured, not what its authors conclude from it. Against a conclusion **as a whole** (no line), `supports` and `contradicts` are of the statement in its title; a tension or a gap asks a question and states nothing to support, so there it is `outside` where the card does not bear on the question and `unclear` where it does, the reason saying for which side. A pair the tool did not offer, a possible pair among them, may be judged too; it is recorded as the reader's or as possible, and where it supports, contradicts or narrows it counts in the pairing's miss rate.
3. **Record.** `python3 tools/mesh.py calibrate judge <conclusion> <evidence> <verdict> "<reason>" [--line <n>] --by <who>`, or all at once from a table (`--from <file>`, the columns `| conclusion | evidence | verdict | reason | line | by |`; one faulty row and the whole file is refused). The command prints every standing the judgements moved. The digest ends with what the paper's results did to the theories and hypotheses (`mesh.py calibrate data P012` sets each result beside every account): a result that separates two rivals, one an account forbids, and one no account bears on are each worth a line in the report to the user.

The tool never judges and never changes a conclusion's text. A standing that moved puts the card on the list of text to be revised (`mesh.py calibrate moved`); a theory's text changes on the user's word.

## 9. Update the concept hubs

This is what the user reads, so it is not optional. In a batch the extraction agents hand their hub facts and key figures over in their progress notes and `mesh.py handover --apply` writes them in (`brain-mesh-batch`, Phase 3); the session then reads each hub and makes its lines one article. For every concept the source says something material about:

- add to **What is known**, one line per point, citing the finding or evidence card;
- add or revise lines under **Relationships**, and the matching relation in Codes (`affects`, `measured_by`, `part_of`, `broader`, `related`). Every `affects` line starts its reason with its basis (`tested`, `correlational`, `proposed`, `inferred`), judged from the design of the study behind it, and the wording of the hub line follows that basis: causal words only for `tested` (`brain-mesh`, **Concept cards**);
- add to **Open questions**; extend **How it is measured** when the source uses a new method;
- **Key equations and figures** is for the reader's choice and commentary (2.3.15): the one or two equations and panels that define the concept or show its principal result, each with a name, what it shows, its evidence card and the works that card cites (`brain-mesh-concept-scan` step 7; `scan P012` lists the candidates). Completeness is not this section's job: `build` shows every equation and every figure of the cards that name the concept in the generated block below it, and does not repeat one chosen here;
- revise a line that the new source has overtaken, and do not leave contradictory lines standing;
- cite the works each point rests on. A line that states a fact from an evidence card cites the works that card cites, as `[[R0042-…|Keller et al. 2017]]` (or `[[P001-…|Lee et al. 2023]]` for a source in the brain), beside the evidence card, with the matching `- cites:: [[R0042]] — what it supports` line in Codes; `check` flags lines that leave them out. The generated block shows the works each evidence card cites and, under **Key references**, the works cited where its evidence cards are anchored. Cite no work just because it is listed;
- set `updated` to today.

## 10. Close

Run `python3 tools/mesh.py ingest P012 finish`: it sets the source `integrated` once every gate passes, and never set the status by hand. Rewrite the Overview in `MAP.md` if the picture has changed. Then, before syncing, keep the reading queue current (issue #56):

1. **Index the new reference cards.** `cite` made a card for every work this paper cites that the brain had not met. `python3 tools/mesh.py literature --unindexed` lists them under P012: index every one from its abstract (`brain-mesh-citation-index`), without waiting to be asked: the user wants every cited work downloaded and meshed, not a selection. With more than about fifty, split them between agents (citation-index section 6). Only if the session must stop early, index first those the paper leans on (its methods and the works cited where its claims rest) and say in the report how many are left. The count of works still unindexed is on the last line of `sync`.
2. **Search forward.** `python3 tools/mesh.py forward P012` asks OpenAlex for the works that cite the new paper (it needs a DOI on the source card and a network) and stamps the date; `build` ranks them in the queue's Forward section. Then `python3 tools/mesh.py forward abstracts` fetches the abstracts of the works found, by DOI, and records the concepts each names (1.40.0). OpenAlex gives a small daily allowance without a key (since February 2026): if it refuses, the message says so; `OPENALEX_API_KEY` holds the user's own free key where they have set one, and the tooling never asks for a key itself. With no network, say so in the report: `sync` will go on counting the paper among those not searched forward.

3. **Mesh the concepts it brought.** Each concept the paper brought and the user adopted has been linked on the indexed abstracts that name it in a title or claim (`adopt` does it) and needs looking for in the sources carded before it: `scan <concept>`, and `scan --abstracts <concept>` for the mentions left to judge (`brain-mesh-concept-scan`, **Every concept across every source and every abstract**). `ledger/concept-coverage.md` shows what is left.

4. **Propose the relations it brought** (2.3.8). After `build`, `python3 tools/mesh.py relations --source P012` lists the pairs of concepts that the paper's cards join and no concept card relates. For each, read the fact and the cards it names, never the counts, and record what they show: `relations suggest <n> affects --on <concept> "tested: <what, and in what>, [[<card>]]"` (or `proposed, not tested, [[<card>]]`), `broader`, `part_of`, `measured_by` or `related`, or `none "<why>"` where they show no relation, as for a method and its subject. The basis is **`tested` only where the cited work set the cause and measured the outcome.** Two groups compared (by genotype, sex, age, disease or layer), a regression, a reanalysis or a fitted model is `correlational`; a result inside a simulation is written `tested: in simulation only, …`; a dependence the authors state without testing is `proposed`. Propose `broader` or `part_of` only where every member of the narrower or part concept fits by the two definitions; where some do not, it is `related`. Then show the user `python3 tools/mesh.py relations --waiting` and write what they accept by number (`brain-mesh-access`). In a batch the session that launched it does this, never an extraction agent.

Run `python3 tools/mesh.py build` until there are no errors (the decisions on gaps and tensions and the claims card are checked from here on), then `python3 tools/mesh.py log "add P012 <authors year> (<n> cards); <findings, tensions and gaps changed>"` and `python3 tools/mesh.py sync "add P012"`.

Report to the user in a few lines: the paper's main claim and how far its evidence carries it; cards by type; the contradictions it logged, explained or resolved; what the concept scan added (new facts by concept, citations added); the concepts proposed, for the user to adopt, fold or reject: run `python3 tools/mesh.py staged`, record a parent for each entry marked NEEDS A PARENT (`staged parent <n> <concept> [--part-of]`), print it again and show them the numbered review list, which holds every proposal still waiting and not only this paper's, with the outcome the four rules give each (merge, adopt as a variable, adopt, or file under a parent with no new concept), and act on the numbers they answer with; findings added or re-graded; gaps closed or narrowed and tensions explained or resolved; new tensions and gaps; data sets and code carded; hubs updated; anything bearing on their hypotheses or experiments; what was not extracted and why; the reference cards indexed and those left; and the top of the reading queue: what the skills suggested, the best of the Forward section, then the ★ works bearing on research gaps and the works cited where open gaps and tensions rest, with their years and DOIs (the queue puts recent work first and lists the old classics apart). If the session's files are temporary, hand back the vault archive.

## Lens pass: re-reading sources for a new question

Use this when a question needs a detail the cards do not hold but the papers may.

1. `python3 tools/mesh.py id L`, then add `## L003 — <the question>` to `ledger/lenses.md` with the date.
2. Use `index/coverage.tsv` to see which sources and units could hold the answer. Search the `_text` files for the terms, including every alias of the concepts involved, then read the pages. The marked PDFs show at a glance which passages already have cards.
3. Add cards with `- lens:: L003`. Apply the duplicate rules; a lens pass is where re-extraction duplicates creep in.
4. Under the lens heading record every source examined and what was found, including "nothing". A negative result is what later allows a gap to be called a gap.
5. Update the coverage lines of sources read more deeply, then run steps 6 to 10.

## Own results

**Own results are kept apart (2.3.14).** A judgement whose evidence is a result of the brain's own (a source of kind `own-result`, the sealed run of an experiment, or a card marked `origin:: claude`) never moves a conclusion's standing against the literature: it shows on a second line, with the brain's own results, naming the experiment.

The user's own experimental results enter exactly like a paper, with `kind:: own-result` on the source card and `- experiment:: [[E001]]` when they come from a registered experiment. Anchor the lab note or results file. When it is not a PDF, cards link to the paragraph with `[[P003_text#^b0002|open passage]]` in the Source line. Card every measured value, including nulls and failed runs, and card protocol deviations as limitations. Link the cards to the literature cards they replicate, contradict or extend. Own results get no special weight: a conflict with a paper is a tension. Then use `brain-mesh-experiment` to assess the outcome.