# What a brain must be able to do: the priority functions of discovery

A brain mesh exists to support discovery. This file lists, in order of priority, the functions it must be able to perform. **The list and its order are the vault owner's statements**: a session may propose an entry or a change, and writes it only on the owner's word. Every change to the method says which function it serves.

The file adds no new machinery. The role of theory, the lines a theory needs and the stages that build them were settled in the programme released as version 2 (CHANGELOG 1.51.0 to 2.0.2; `FORMATS.md`, **Format 2: what theories need**; `brain-mesh-discover`, the theory pass and the theory card; `brain-mesh-experiment`). Each entry below names the part of that programme it rests on, says when the function counts as achieved, and says what is built and what is not.

## The principle

**A theory and a hypothesis are contingent on the data.** Neither is settled by being written down.

- A theory commits to numbered propositions (`commits::`), and from them it predicts (`predicts::`). A hypothesis states its predictions in the same form.
- Each prediction is set against the observations that bear on it, and a reader records a verdict in the words the method already has: **supported, contradicted, outside scope, cannot tell.**
- **A verdict reopens when a new source adds an observation on the predicted variable** (function 3 says how this is kept up without re-reading the brain). After every paper, what the new cards bear on is listed as a decision owed, for theories as for gaps, tensions and hypotheses. After a finished experiment, every prediction, commitment, theory, finding and gap the result bears on is owed a verdict.
- **A theory the verdicts have turned against is revised as a new card.** The old card keeps its commitments, predictions and evidence and points to its successor, so the position at any earlier date can be rebuilt.
- Evidence is never bent to fit an account: a theory or hypothesis changes nothing on the cards beneath it.

Three rules from the trials of that programme bound how this is done:

1. **The tool shortlists and a reader judges.** Matching predictions, contradictions and known facts by rule from the coded lines was tried against sealed marks and failed; reading found what the rules missed. So the tool lists the candidate observations and reopens verdicts; a reader gives each verdict from the cards and the page, with the reason.
2. **No single score.** A theory is reported by its commitments: the support and the counterevidence for each, its assumptions by standing, its predictions checked and unchecked, and the rivals nothing separates.
3. **What a supporting result counts for follows from how it was got:** independent groups and not papers; the study's design; the basis of a relation (`tested`, `correlational`, `proposed`, `inferred`); how a model was tested (`test_kind::`: independent data, a held-out part, cross-validated, same data, not tested); an assumption's standing (established, supported, untested, convenient, contested, contradicted). A fit scored on its own fitting data is not a test. A simulation is never independent of the theory whose commitments it assumed.

## What the words mean here

| | What it is | Where it comes from |
|---|---|---|
| **Theory** | An account that commits to several propositions and, from them, explains and predicts many results. Larger than one result; it has rivals. Status: active, strained, abandoned; replaced through `superseded_by::`. | The literature: the framework a study works within, what its authors say a result supports or rules out, a theory paper's propositions. The brain may compose one from accounts the papers leave implicit, and says so. A theory card is written only on the owner's word. |
| **Model** | A theory, or part of one, made exact enough to compute: its inputs, outputs and parameters, what it was fitted on and what it was tested on. | Computational modelling studies and simulations. A simulation shows what follows from its assumptions; a fitted model shows what predicts the outcome; neither shows by itself what causes it. Computation is done inside registered experiments, never inside the tool. |
| **Hypothesis** | One specific claim that could be tested and has not been: smaller than a theory, new to the brain, with rivals. Status: open, supported, refuted, retired. | Proposed by the brain or its owner: from a commitment nobody has tested, a gap, a contradiction, a pattern across sources. |

---

## 1. Extract the theories the field holds, and say how each stands against the evidence

**The question it answers:** what does the field currently believe about this, on what grounds, and how well does each belief stand?

**What it must do**

1. **Capture what a theory needs while each source is read** (`brain-mesh-add-paper`, **What a theory will need**): from an experimental paper, the framework it works within, its explanatory claims, and which account the authors say each result supports or rules out; from a modelling study, the model's assumptions, interface, fitting and test data, and the predictions no data in the paper tests; from a theory paper, its propositions.
2. **Recognise one theory under many wordings** across sources, and propose one card for each account that at least one source states with a mechanism, not one for each paper: the sources that state it, assume it, test it and argue against it, and its rivals.
3. **State its commitments and predictions** in the checked forms.
4. **List each prediction with its candidate observations** (the same variable, conditions that do not exclude it, sources other than those the commitment rests on), for a reader's verdict, recorded and reopened as the principle says.
5. **Set rivals side by side:** what each explains, what none explains, and the predictions on which they differ.
6. **Report each theory** by its commitments, and report every change of verdict with the card that caused it, in `health`, at each sync and in the weekly run.

**Achieved when**

- For a topic the owner chooses, one report gives the theories held, their sources, and each commitment with its verdicts and the cards behind them.
- A new source that bears on a prediction leaves a decision owed, and the verdict that changes is reported.
- Two readers extracting from the same sources blind agree on the theories and commitments at a rate that has been measured and stated.
- The owner has scored a sheet of its outputs as new, known or wrong, against marks sealed beforehand.

**What is built, and what is not**

- *Built:* the `framework::` line on each source (free text, joined to nothing); the nine captures at reading time; the format-2 lines and their checks; `tests` (what each model was fitted and tested on); the theory card and `theories` (the theory × finding matrix, with `explains::` and `conflicts_with::` written by a reader); the theory pass; `report theories`; after-paper review for gaps, tensions and hypotheses.
- *Designed in the version 2 plan and not built:* the prediction worklist and its ledger of verdicts; theory cards in the after-paper review; verdicts owed after a finished run; the report for each theory; looking back to an earlier date; a theory as a requester in the reading queue.
- *Not designed:* joining the sources' stated frameworks to theory cards; measured agreement between readers on extraction.

## 2. Propose new hypotheses, held to the same standard as predictions made from evidence

**The question it answers:** what should be tested next, and why should anyone believe it is worth the test?

**What it must do**

1. **State every proposed hypothesis as predictions in the form a theory's take,** with how each was reached (`deduced`, `computed`, `plausible`, `speculative`) and the assumptions it needs.
2. **Check it against the brain before it is shown:** the observations that already bear on it; the rule that evidence and concept facts are constraints, except where a contradiction on the register frees them; whether it is already known, which takes a quotation and a second reader, or not known, which takes two independent searches.
3. **Give it rivals** and the prediction on which each differs, and put it to an independent challenge before the owner sees it.
4. **Judge it by the same verdicts and the same rule 3 above.** A hypothesis read from a pattern in some data is not supported by those data.
5. **Carry it to a result:** registered before any response is read, run on data, sealed as a source, and the verdicts it owes cleared.
6. **Test its foresight forwards.** A lead is sealed with its date, a search of the brain, a search of the literature and a statement of what its writer already remembers, and is scored by the owner and against what is published later. Scoring leads against papers a model already knows cannot tell methods apart.

**Achieved when**

- No hypothesis card lacks a prediction in the checked form, a rival and a recorded verdict against what the brain holds.
- No hypothesis is proposed that an observation in the brain contradicts, unless the proposal says so and why it stands.
- Leads sealed forwards have been scored: by the owner as new, known or wrong, and against later publications.

**What is built, and what is not**

- *Built:* the miners and `routes`; the constraints rule; the hypothesis card with rivals; `hypothesis deepen`; `predicts::` on hypotheses in a format-2 vault; the challenge by a second reader; the novelty report and outside checks; `experiment register` and `run`; `origin:: claude`, which keeps the brain's own reading from counting as an independent group.
- *Not built:* a prediction required of every hypothesis; the worklist that sets a hypothesis's predictions against observations (the same one function 1 needs); verdicts owed after a run.

---

## 3. Keep every conclusion calibrated against the evidence as the brain grows

**This function must not be lost.** Without it, theories, hypotheses, findings, tensions, contradictions and gaps drift away from the evidence as papers are added. And a brain that re-reads everything for each new paper cannot grow. The function is to avoid both.

**The question it answers:** does each conclusion still say what the evidence now says, and what did the last papers change?

**What it must do**

1. **Every conclusion states, in a line the tool can index, what would count for and against it:** a theory's commitments and predictions; a hypothesis's predictions; a finding's statement with its scope; each side of a tension or a contradiction; what would close a gap. Each names its variables as concept links and its conditions. A conclusion with no such line cannot be kept calibrated, and `check` says so.
2. **A judgement is small, about one pair, and kept.** One conclusion's line against one evidence card: supported, contradicted, outside scope or cannot tell, with the reason, the reader, the date and the state of both cards when judged. A pair is judged once. It is opened again only when either card is changed, corrected, retired or superseded.
3. **The tool finds the pairs; a reader judges them.** New evidence is paired with the lines that share its variable under conditions that do not exclude it. The pairs are ranked by whether a judgement could move a standing: the first test of an untested commitment and a result against a supported one come first; one more result for a line many independent groups already support comes last, and may be left with that reason recorded.
4. **New evidence is judged once, while its paper is open.** The session or agent reading a paper is given the digest of the lines its cards could bear on, one line each, and returns its judgements with the paper. The cost of adding a paper grows with the paper, not with the brain.
5. **A conclusion's standing is worked out by the tool from its judgements,** by one stated rule that counts independent groups, the design of each study and how each model was tested. It costs no reading and is never typed by hand. When a judgement is added the standing is worked out again, and a change is reported with the card that caused it.
6. **A conclusion's text is revised only when its standing has moved.** That puts it in a queue of revisions owed, for a reader and, for a theory, the owner. A second reader confirms any judgement that contradicts or that moves a standing.
7. **What is owed is counted and capped:** pairs waiting for a judgement, judgements reopened, revisions owed, each with its age. `health`, every `sync` and the weekly run report the count. Over a ceiling the tooling starts no new paper, as it does for proposed concepts.
8. **The weekly run recalibrates what the week left, and sweeps.** It reports what is owed and every standing that moved, with why. On a rotation, oldest-checked and highest-priority first, a reader takes a share of the conclusions and reads each against all the evidence on its variables, to catch what the pairing missed. The share of judgements a sweep finds that the pairing did not offer is the pairing's miss rate; it is measured from every sweep and stated. `recalibrate <card or topic>` runs the same sweep on demand.
9. **Evidence known only from an abstract is a lead,** marked as such in the judgement, and replaced when the work is read.
10. **The cost is measured:** tokens for each paper added and for each weekly run, reported beside the count of what is owed. The owner sets the marks.

**Achieved when**

- A paper that contradicts a held theory, added to a copy of a vault, moves that theory's standing, and the next sync reports it, with nothing read again but the new paper's cards.
- What is owed is under its ceiling at every weekly run.
- The pairing's miss rate, measured from sweeps, is under the owner's mark.
- The reading cost of adding one paper is the same, within the owner's mark, at two sizes of the brain.
- No conclusion's last sweep is older than the rotation.

**What is built, and what is not**

- *Built:* the review after each paper for gaps, tensions and hypotheses, which pairs a whole paper with a whole card by shared concepts and asks for one decision; on the working vault that queue grew to several hundred undecided, which is the failure this function has to remove. The record of judged pairs that reopen when new cards arrive (for relations between concepts). The record of what abstracts of unread works bear on each conclusion (`literature judge`, `literature_checked::`). `discover --recheck`. The grading history on a card (`graded::`). The `health` queues for findings whose status no longer matches their evidence and hypotheses the brain has moved past. Ceilings that stop new papers. The weekly register.
- *Not built:* the indexed line on findings, tensions and contradictions (theories, hypotheses and gaps have theirs in a format-2 vault); one record of judgements for every kind of conclusion; the standing worked out from it; the digest given at reading time; the count of what is owed and its ceiling; the sweep and the measured miss rate; the token account.

---

## Further functions

Add the next function below with the next number, in the same form: the question it answers, what it must do, when it is achieved, what is built and what is not.
