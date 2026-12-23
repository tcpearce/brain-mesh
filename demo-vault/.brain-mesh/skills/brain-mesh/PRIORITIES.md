# What a brain must be able to do: the priority functions of discovery

A brain mesh exists to support discovery. This file lists, in order of priority, the functions it must be able to perform. **The list and its order are the vault owner's statements**: a session may propose an entry or a change, and writes it only on the owner's word. Every change to the method is judged against this list: say which function it serves, and do not let work on a lower function hold up a higher one.

Each entry says what the function is, what it must do, when it counts as achieved, and where the tooling stands today.

## The principle the functions rest on

**A theory and a hypothesis are contingent on the data.** Neither is settled by being written down, and neither is ever finished.

- Each carries a **standing**: where it stands against the evidence in the brain on a stated date. The standing is worked out from the evidence, by one rule for every card. It is never set by hand and never left as it was.
- **When evidence arrives, the standing is worked out again.** A new source, a correction, a retraction or a recoded card can move it. Every move is reported, with the card that caused it.
- **When the standing moves against it, the theory or hypothesis is revised**: a commitment narrowed, a condition added, the account replaced by a rival. The revision is recorded with its reason and its date, on the owner's word, and the earlier form is kept.
- **Evidence is never bent to fit an account.** A theory or hypothesis changes nothing on the cards beneath it.

## What the words mean here

| | What it is | Where it comes from |
|---|---|---|
| **Theory** | An account that commits to several propositions and, from them, explains and predicts many results. It is larger than any one result and has rivals. | The literature. Experimental papers state or assume one (the framework the study works within, and what the authors say their result supports or rules out). Theory papers argue one. The brain may also compose one from accounts the papers leave implicit, and says so. |
| **Model** | A theory, or part of one, made exact enough to compute: what goes in, what comes out, which parameters were fitted, fixed or free, what it was fitted on and what it was tested on. | Computational modelling studies and simulations. A model's assumptions are a theory's commitments in exact form. |
| **Hypothesis** | One specific claim that could be tested and has not been: smaller than a theory, new to the brain. | The brain or its owner proposes it: from a commitment of a theory that nobody has tested, from a gap, from a contradiction, from a pattern across sources. |

What a modelling study can establish follows from its design. A simulation shows what follows from its assumptions. A model fitted to data shows what predicts the outcome. Neither shows on its own what causes it. A fit scored on the data it was fitted to is not a test.

A theory and a hypothesis are held to **one standard**. Both state predictions in the same form (the variable, its direction or value, the conditions, the assumptions needed, the basis), and both are judged against observations by the same rule.

## The standing of a commitment, a prediction or a hypothesis

Worked out from the observations that bear on it, each counted by what it can establish: independent groups and not papers; the study's design; the basis of the result (tested, correlational, proposed); whether a model was tested on independent data or on its own fitting data; and the conditions it was taken under.

| Standing | Meaning |
|---|---|
| **supported by test** | An independent observation from a study that set the conditions agrees with it, and none contradicts it within its stated conditions |
| **supported, not tested** | Observations agree, but only correlational ones, reanalyses or model fits |
| **fitted only** | It holds on the data it was built from and has met no independent data |
| **contested** | Observations of comparable weight agree and disagree; the contradiction is on the register |
| **contradicted** | An independent observation that could have agreed does not, within its stated conditions |
| **untested** | No observation in the brain bears on it |

"Not in the brain" is never "not in the literature": a standing is always given with the date and with how far the literature on the point has been searched.

---

## 1. Extract the theories the field holds, and say how each stands against the evidence

**The question it answers:** what does the field currently believe about this, on what grounds, and how well does each belief stand?

**What it must do**

1. **Extract from every source, as part of reading it.**
   - From an experimental paper: the framework it works within, the explanatory claims of its discussion, and which account the authors say each result supports or rules out.
   - From a computational modelling study or simulation: the assumptions the model embodies, its inputs and outputs, what it was fitted and tested on, and the predictions it makes that no data in the paper tests.
   - From a theory paper: its propositions.
2. **Recognise one theory under many wordings.** Sources name the same account differently, and many assume it without naming it. One card for each theory, with the sources that state it, assume it, test it and argue against it, and with its rivals.
3. **State each theory as numbered commitments,** each a proposition an observation could contradict, with the predictions that follow from each.
4. **Work out the standing** of every commitment and prediction from the evidence (the table above), and from those the standing of the theory: what is supported by test, what only by fit, what is contradicted, and which commitment carries the most weight untested.
5. **Set rivals side by side:** the results each explains, the results none explains, and the predictions on which they differ, since those are the decisive tests.
6. **Keep it current.** The standing is worked out again whenever sources are added, and a change is reported with what caused it. A theory is revised, narrowed or retired on the owner's word, with the reason, and its history is kept.

**Achieved when**

- For any topic, one command gives the theories held, their sources, and a table of commitments with their standing and the cards behind each.
- Adding a source that bears on a commitment moves its standing, and the next sync says so.
- A second reader, given the same sources blind, extracts the same theories and commitments at an agreement that has been measured and stated.
- A theory read only from one paper's own account of it is marked as such.

**Where the tooling stands (2.3.11)**

- *There:* the `framework::` line on each source (free text, linked to nothing); study designs; claim, model and assumption cards; the lines a theory needs (`commits::`, `predicts::`, a model's `input::`, `output::`, `parameter::`, `fitted_on::`, `tested_on::`, an assumption's standing) in a vault at format 2; the theory card with `explains::` and `conflicts_with::` set by a reader; `mesh.py theories` (the theory × finding matrix); the theory pass of `brain-mesh-discover`, done by hand; `report theories`.
- *Missing:* extraction of theories while a paper is added; a register that joins the sources' frameworks to theory cards; a standing worked out for each commitment; the recheck that reports a standing moving; a measured agreement between readers.

## 2. Propose new hypotheses, held to the same standard as predictions made from evidence

**The question it answers:** what should be tested next, and why should anyone believe it is worth the test?

**What it must do**

1. **State every proposed hypothesis as predictions in the form a theory's take:** the variable, its direction or value, the conditions, the assumptions it needs, and its basis: deduced from a named commitment or finding, carried by analogy from a named system, or read from a pattern across named cards.
2. **Check it against everything the brain holds before it is proposed.** Which observations already bear on it, agreeing or contradicting. It respects every evidence card, finding and concept fact, except where a contradiction on the register frees it. Whether it has been asked or answered: in the brain, in the unread works the brain cites, and in the literature, with the date of the search.
3. **Give it rivals:** what else would explain the same pattern, and the prediction on which each rival differs.
4. **Work out its standing by the same table** as a theory's commitment. A hypothesis read from a pattern in some data is not supported by those data: it is *fitted only* until it meets data it was not read from.
5. **Say what it would take:** the decisive test, the data or method that exists for it, whether it is in the owner's reach, and the fastest way to show it wrong.
6. **Rank by** how much would change if it held (what rests on it), how sharply it separates rivals, and reach.
7. **Keep it current:** registered before any test, rechecked when sources arrive, and its outcome carried back to the theory it came from.

**Achieved when**

- No hypothesis card lacks a prediction in the checked form, a rival and a standing.
- No hypothesis is proposed that an observation already in the brain contradicts, unless the proposal says so and why it stands.
- **Its proposals have been scored against results it had not seen.** Hold back the newest sources, propose hypotheses from the rest, and count how many of the held-back results they predicted, against the count for predictions drawn from the stated theories and against chance. This is the measure of whether the function works, and it is repeated as the method changes.

**Where the tooling stands (2.3.11)**

- *There:* the miners and `routes`, which raise signals for a reader to turn into proposals; the rule that evidence and concept facts are constraints; the hypothesis card with rivals; `hypothesis deepen`; `predicts::` in a vault at format 2; the novelty report and the outside checks; registration of an experiment's predictions before it runs; `origin:: claude`, which keeps the brain's own reading from counting as an independent group.
- *Missing:* a prediction in the checked form required of every hypothesis; a standing worked out for it; the fitted-only rule applied to hypotheses read from patterns; the held-back scoring.

---

## Further functions

Add the next function below with the next number, in the same form: the question it answers, what it must do, when it is achieved, where the tooling stands.
