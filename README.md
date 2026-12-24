# brain-mesh

A method and tooling for building a **second brain from science papers** with Claude, as a Zettelkasten vault of interlinked markdown cards that you browse in Obsidian. The brain is meant for doing new science: proposing experiments, designing them and judging their outcomes.

This repository is the single source of truth for the method. Claude sessions load it through a small synced skill, so a change made here reaches every session.

![The concept network built from three olfaction papers, in Obsidian's graph view](docs/concept-network.webp)

*The concept network Claude built from three olfaction papers, shown in Obsidian's graph view. Pointing at a concept lights up every card that links to it.*

## How to use it well

You talk to Claude; Claude runs the tooling. This section says what to ask for, in what order, and what makes each step pay off. The commands are shown so you can see what happens and run them yourself when you want to.

### The loop

```mermaid
flowchart LR
    A[1 Add papers] --> B[2 Weave them in]
    B --> C[3 Find what is missing]
    C -->|papers to read| A
    B --> D[4 Mine for ideas]
    C --> D
    D --> E[5 Test ideas]
    E -->|your results| A
    B --> F[6 Write and check]
```

Papers go in, and each one is woven into what the brain already holds. The brain then shows what is missing (which sends you to more papers) and what might be true (which sends you to experiments). Your own results come back in as sources, exactly like papers. Writing draws on all of it.

| Stage | Ask Claude | Skill | Main commands |
|---|---|---|---|
| Set up, once | "Start a brain mesh vault on …" | `brain-mesh-setup` | `init`, `sync` |
| 1 Add papers | "Add this paper" (attach the PDF and its supplementary files); "Add these eight as a batch" | `brain-mesh-add-paper`, `brain-mesh-batch` | `anchor`, `refs`, `cite`, `split`, `check`, `staged`, `adopt` |
| 2 Weave them in | Done as part of adding. To go back over old papers: "Scan all sources for concepts" | `brain-mesh-add-paper`, `brain-mesh-concept-scan` | `scan`, `contradictions`, `place`, `independence`, `build` |
| 3 Find what is missing | "What are the key gaps on …? What should I read next?"; "Focus the reading on this gap and that finding"; "Index what we cite but have not read" | `brain-mesh-gaps`, `brain-mesh-capture`, `brain-mesh-citation-index` | `capture`, `gaps`, `gapsdoc`, `matrix`, `cite`, `literature` |
| 4 Mine for ideas | "Run a discovery session on …"; "What is in reach with what I have?"; "Run a discovery campaign on …"; "What is missing from the brain on …? What would other fields bring?" | `brain-mesh-discover`, `brain-mesh-beyond`, `brain-mesh-campaign` | `zoom`, `routes`, `profile`, `outside`, `beyond`, `discover`, `facts`, `dismiss`, `obvious`, `campaign` |
| 5 Test ideas | "Turn that into a hypothesis and design the experiment"; later "Here are my results" | `brain-mesh-experiment` | `matrix`, `impact`, `hypothesis deepen`, `experiment sweep/new/register/run` |
| 6 Write and check | "Write the background on … from the brain"; "Audit this draft against the brain" | `brain-mesh-write` | `table`, `draft` |
| Decide what next | "Give me a frontier map"; "Why do these results disagree?"; "Is this idea new?"; "What changed this week?" | `brain-mesh-report` | `report` |
| Keep it healthy | "Run housekeeping" | `brain-mesh-housekeeping` | `health`, `sample` |

Every session starts and ends with one command, `python3 tools/mesh.py sync` (`python` on Windows). It pulls, rebuilds, commits and pushes.

### Best practice in brief

What the tests of the method on a working vault (about 120 papers, 2,400 cited works indexed from their abstracts, 220 conclusions) have settled. Each line is expanded in the stage it belongs to.

**Meshing**

1. **PDF and supplement together, a few central papers first,** then batches of five to eight with one agent per paper. The merge sets the pace.
2. **Agents write only their own files.** Split any parallel job into blocks that share no file, check by script that no item is in two blocks, and let one session do everything shared. Fetch from the network in one script before the agents start, so they never compete for a service.
3. **No build or sync while an agent is writing.** Between waves, check the changed files and commit them by path; build, check and sync once, after the last wave.
4. **Record at reading time the lines two readers agree on:** what a model was fitted on and tested on, the kind of test, which assumptions were tested, the space a number was measured in, a count, the stimulus set. They cost nothing while the page is open and cannot be recovered reliably later from the cards alone.
5. **A second reader for anything that will be relied on:** a contradiction, a verdict that a work contradicts or answers a card, a high-priority paper's cards.
6. **New concepts, priorities and the placing of concepts are yours.** Decide proposals when `sync` shows them; they are cheap to decide early and costly to untangle late.

**Knowledge discovery**

7. **State the relations your concept cards only imply.** Claude reads each pair of concepts that a fact or several papers' cards join (`relations`), proposes the relation with its basis, and you accept by number (`relations --waiting`). The searches for chains of effects read only stated relations. Links from a concept card's text to the concepts it names are made by `build`; `interlink` lists the doubtful ones.
8. **Let the open questions choose the reading.** Index what the brain cites, read those abstracts against every conclusion, keep the verdicts, and read next what `capture` ranks highest (stage 3a). A queue ordered by citations misses half of the works that contradict or answer a conclusion.
9. **Read abstracts against the conclusions in full, not by matching concepts.** Matching by shared concepts showed readers 0.44 of the works a full read found bearing on a card, and 0.33 of those that narrowed, contradicted or answered it.
10. **An abstract is a lead, never evidence.** Nothing on a finding, gap, hypothesis, tension or contradiction changes until the source is carded. What an abstract earns a work is its place in the queue.
11. **"Nothing bears on it" means no reader found anything.** Two readers of the same abstracts each flagged many works the other did not. Before a gap is called a research gap, it has been through the full read, a search of the works citing your sources, and a logged search of the open literature.
12. **Check the cited literature before designing anything.** In that vault half of the gap cards were answered in part, and most findings gained a condition they did not state, by works the brain already cited and had not read.
13. **Focus when you have a question.** Name the cards (`capture plan K014 G003`) and the reading, the searches and the ranking are confined to them.

### Set up, once

- **One vault per research topic,** in its own private GitHub repository. Publisher PDFs stay out of anything shared.
- **Write the scope first,** in the Overview of `MAP.md`: what is in, what is out, what the brain is for. A stated scope is what later lets a gap be called a gap.
- **Put your standing rules in the vault's `CLAUDE.md`,** below the generated part: every agent reads it at the start of every session. Example: "generic statistics terms are low priority".
- **Browse in Obsidian.** Start at `MAP`, follow a concept hub, and open a paper's marked PDF: every card is a highlight on the page, and unhighlighted text has no card. Marked PDFs are built on your computer by `build` rather than kept in git; highlights and notes you add to one are saved beside it in a small text file that git does carry.

### 1. Add papers

- **Start with the few papers your question turns on,** one at a time, so the vocabulary settles. Then add batches of five to eight, one agent per paper. The merge sets the pace, not the reading.
- **Supply the supplementary material with the PDF.** What is missing is recorded as missing, and methods are usually there.
- **Say which papers matter.** Priority (high, normal, low) sets the depth of everything: a high paper is read panel by panel, verified by a second agent, and more of its references are recommended.
- **Decide proposed concepts quickly.** Agents propose new concepts and you decide them. `staged` prints a numbered review list (also kept in `ledger/proposals.md`, readable in Obsidian), sorted by four rules the tooling enforces. A proposal that numbers or conditions hang on stays a variable. One that three or more papers name is adopted. Any other gets no concept of its own: its cards are filed under a parent concept and the word stays in the prose. And every adoption carries a parent link (a kind of, or a part of, a concept you already have), which is what keeps the ontology from going flat. The list shows the evidence for each (cards, papers, value lines, papers that name it) and the parent proposed. Answer by number: "accept all except 3 and 7, put 12 under odorant, reject 15". A shared vocabulary is what links one paper to the next, so a proposal left undecided costs you links: its cards reach no hub. The tooling will not let them pile up. Every `sync` ends, and `health` opens, with how many wait, and past a ceiling (30 unless you set `proposal_ceiling` in `MESH.json`) no new paper is started until you have answered.
- **Expect, for each paper:** evidence cards (one statement each, with its page), a claims card (what the paper says it showed, against what its evidence carries), a study profile (question, design, sample, framework), reference cards for what it cites, and cards for its data sets and code.

### 2. Weave them in

This step connects the new paper to everything already in the brain. It is part of adding a paper, and `check` keeps warning until it is done.

1. **Concept scan** (`scan P012`): every concept the brain holds is looked for across the paper, so facts mentioned in passing are carded too, each with the works the paper cites for it.
2. **Contradictions** (`contradictions propose`, `contradictions review`): the paper is read, as a pass, for what cannot hold with what the brain holds, where it tests, corrects or criticises another work; each clash is graded by one definition (conflict, scope difference or none) and proposed, and counts only once a second reader confirms it. Never smooth one over: contradictions are where new theories and experiments come from, and scope differences point at what moderates a result.
3. **Placement** (`place P012`): each result supports or counts against a finding, and every open gap, tension, contradiction and hypothesis the paper bears on gets a recorded decision.
4. **Grading** (`independence`): findings are graded on independent groups of sources. Two papers from one group, or on one data set, count once.
5. **Hubs:** each concept card gains what the paper adds, and every relation says how far it is causal: tested, correlational, proposed or inferred.

After you adopt or hand-make a concept, run `scan <concept>` to find it in the papers already in the brain.

### 3. Find what is missing

`gaps` scans for candidates; most are not worth a card. Each one kept climbs a ladder, one rung at a time:

1. **Extraction gap:** the answer is in a paper you already hold. Re-read it for that question.
2. **Brain gap:** the literature has it, the brain does not. It goes on the reading list.
3. **Research gap:** a logged search finds nothing. Only now is it a gap to do science on.

`gaps --ranked` (2.2.0) puts the gap cards, the routes, the grid's unmapped pairs and `beyond` into one list of
questions, the same need once, each with where it came from and where it stands; housekeeping (a definition, a unit
conversion) is in `health`, and nothing built on a mere condition such as dose or preparation is put forward. Before
a gap is called open it is checked (`stated`, `grep`, the abstracts on file, `outside`) and challenged by a second
reader who sees only its statement and its test.

Skipping a rung is the usual mistake: proposing an experiment that page 7 of a paper in the vault already answers. `ledger/reading-queue.md` ranks what to read next: the papers every skill suggested (`queue add`, the one route in), the recent works citing your sources (`forward`, from OpenAlex), and the works your sources cite, by how much each bears on your gaps, tensions and high-priority cards. It is generated in full, and `sync` ends with a line saying how current it is. Read from the top, then go back to stage 1.

### 3a. Let the open questions choose the reading

The reading queue used to follow citations: what your papers cite, and who cites them. From 2.3.4 it follows the brain's own conclusions. The works to read and card next are those that would most change a finding, a gap, a hypothesis, a tension or a recorded contradiction (`brain-mesh-capture`).

1. **Index what the brain cites.** Each cited work gets its abstract and a few lines saying what it claims (`literature --unindexed`, `brain-mesh-citation-index`).
2. **Read the abstracts against every conclusion.** `literature --batch --out <dir> --since <date of the last check>` writes the indexed works as batches of up to 600. Each agent takes one batch and a block of 10 to 16 synthesis cards, reads the whole batch (not only the works that share a concept or a word with a card), then the abstracts that could bear, and reports a verdict for each work and card: supports, contradicts, narrows or answers; for a contradiction, which side it is on, a difference of scope, or a third result. Readers write nothing in the vault.
3. **Keep the verdicts.** `literature judge --from <report> --by <reader>` records them in `ledger/literature-verdicts.md`; `literature record --all --read "<what was read>"` writes each card's last-checked line from them. A second reader judges whatever contradicts or answers a card before it is relied on.
4. **Rank.** `capture` orders the unread works by what reading them would change: a contradiction or an answer counts most, then a narrowing or a scope condition, then a side taken in a contradiction, then support for a finding that rests on one source. A work that is not independent of the card's sources counts half, a high-priority card double. Every score is shown with the cards and the reader's notes behind it.
5. **Focus.** `capture K014` ranks only what bears on that finding; `capture G003 X002 H007` on that combination; `capture --kind gap` on every gap. `capture plan <cards>` prints, for each, the result that would move it, its ready search queries, and where each of three pools stands: the works you cite, the works that cite your sources (`forward`), and the open literature (searched with those queries, the abstracts judged the same way and recorded by DOI). `capture status` is the same for every open card.
6. **Queue, card, re-check.** `capture --apply` puts the top works into the reading queue with the reason for each card. Unless you name the papers, the next ones to add come from the top of that ranking. After carding, `discover --recheck`, then update the cards the paper bears on.

Measured on a working vault: reading one abstract against about 220 synthesis cards costs about 9,000 tokens (blocks of cards × batches of works, each agent a few minutes); the ranked list for a single card, `literature --against <card>`, holds about four fifths of what the full read finds in its first 125 works and is for work on that one card.

### 4. Mine for ideas

Discovery looks for what the brain implies and no paper states. It finds the open needs in the brain (a contradiction, a gap, an oddity, an untested assumption, a thinly supported finding, a ceiling nobody has explained), matches each to a way a paper makes a contribution, marks whether you could do it, and checks it against what lies outside the brain. Everything it shows is a prompt for you to judge, worked out afresh from the cards at every call.

**What to ask Claude**

| You want | Ask | Claude runs |
|---|---|---|
| A first session | "Interview me for my research profile, then run a discovery session" | `profile`, `zoom`, `routes` |
| Ideas on one topic | "Run a discovery session on odour intensity" | `zoom`, `routes topic:<slug>` |
| What you could start now | "What is in reach with what I have? What is one ingredient short?" | `routes --reach in` |
| One kind of contribution | "Which findings most need replicating?" "Where would a new method move most?" | `routes --route replication`, `--route new-method` |
| To know whether an idea is new | "Check V003 outside the brain" | `outside V003` |
| What the brain is missing | "What does the brain lack on receptor coding? Compare it with Wikipedia and the MeSH terms" | `beyond terms`, `beyond wiki`, `beyond probe` |
| Tools from other fields | "What would other fields bring to G004?" | `outside G004`, `beyond pointers`, `beyond judge … tool` |
| What new papers changed | "What did the last batch change?" | `discover --recheck` |
| More from discovery | "What would let discovery see more?" | `routes --readiness` |
| What any competent reader would already propose | "What is obvious on this topic? I want to beat it" | `obvious topic:<slug>` |
| A big push on one question | "Run a discovery campaign on odour intensity, three agents, three rounds" | `campaign init/check/meeting/close` |

**Before the first session.** Five things decide how good every later session is.

1. **Finish weaving the papers in.** Run discovery on a brain that is integrated, never on half-added papers.
2. **Set priority** on the few concepts, gaps and papers your work turns on. Priority is what `zoom` ranks by first.
3. **Give your research profile.** Tell Claude which of the brain's techniques, organisms and preparations you have, which you could reach through a partner and which are out; the kinds of study you run; the data you can get; what you bring from outside the field; where you could apply a finding. It takes a few minutes (`python tools/mesh.py profile` lists what to ask about, most used first) and is kept in `PROFILE.md`. Without it nothing can be ranked by what you could do. Update it when your lab changes.
4. **Read `routes --readiness`.** It lists each thing discovery reads from the cards, how much of it is coded, and which routes that limits. A low line is housekeeping that pays: conditions written as `when::` codes, methods linked to their technique, results that name the data set they use, a definition card for a much-used variable.
5. **Run `beyond terms` and `beyond pointers`.** A term the papers use and the brain has no concept for is invisible to every step below.

**A session, step by step.** One topic per session works better than a sweep of the whole brain.

1. **`zoom`** shows the topics, hottest first: your priorities, then open contradictions, tensions and gaps, then fresh signals; once you have a profile, each topic also shows how many routes are in reach. Pick your focus, or the hottest topic not explored lately.
2. **`routes topic:<slug>`** is the agenda, best first, in about 1,500 tokens. Each opportunity reads like this:

   ```
   4. resolve-contradiction: V003 [contradiction, open] The paper says ... · topic:odour-intensity
      has: measured or derived on 2 of 2 cards · conditions recorded on 1 of 1 observations · data available: D004 (open)
      missing: nothing works on it · no hypothesis or registered prediction
      not coded: not checked outside the brain (`mesh.py outside V003`)
      reach: in reach (reanalysis of D004 (open))
      next: propose a seed or hypothesis that takes it up · proof it would need: each side reproduced ...
   ```

   `has` is what the cards already show, `missing` what they show is absent, and `not coded` what they do not say either way. `reach` is the best of three ways of doing the work: from the published record alone, by reanalysing data the cards use, or by measuring again with a technique and in a system your profile has. An opportunity marked `ONE INGREDIENT SHORT` is the best prompt there is.
3. **Verify the best three to five on their cards.** The tooling read only the coded lines. Claude opens the need (`zoom <id>`), lists the facts on its concepts (`facts`), and reads the page for anything a decision will rest on.
4. **Supply the missing ingredient where that is cheap:** a lens pass over a paper already held, a definition card, a link to the data set.
5. **Check outside the brain.** `outside <need>` gives the questions, one for each ingredient the brain lacks. Claude answers first from what it knows of the field, then searches the literature, and records what came back with its date. The last question is always the cross-field one: said without this field's words, what kind of problem is this, and what do other fields use for it?
6. **Hear the proposals.** Three to seven, each naming its route, its ingredients, its reach, what the outside check found and the proof it would need. Accept, reject with the reason (`dismiss`), or leave for later. Only what you accept is written, as a seed, a hypothesis, a gap or a theory card.
7. **Record.** `zoom topic:<slug> --explored "<what was done>"` so the next session starts somewhere new, and `routes --record` so the next batch of papers can show what it moved.

**The twenty routes.** `routes --list` describes each with its ingredients; `routes --route <name>` keeps one.

| Kind of contribution | Routes | What the brain must already hold |
|---|---|---|
| Recombining what is published | `resolve-contradiction`, `unification`, `joining-literatures`, `pooling`, `framework` | independent groups, measured results, definitions that agree, conditions recorded |
| Established means, well aimed | `fill-gap`, `decisive-test`, `mechanism`, `extension`, `replication`, `scale` | a gap whose literature was searched, rival accounts, a technique that measures the variable, data you can get |
| A borrowed means | `tool-transfer`, `concept-transfer` | a technique or formalism used elsewhere in the brain, kept from outside it, or brought by you |
| Surprise | `new-phenomenon`, `overturn-assumption`, `existence-proof` | an oddity nobody explains, an assumption much rests on, a statement that something cannot be done |
| A new means | `new-method`, `new-model`, `new-resource` | a technique with recorded limits, a score no method gets past, data the field lacks |
| Outward | `translation` | a probable or established finding, and an application you named |

Seven need no new data: `unification`, `joining-literatures`, `pooling`, `framework`, `scale`, `concept-transfer` and `new-model`.

**Looking beyond the brain.** The steps above can only work on what the brain can name. `beyond` compares the brain with something outside it and sorts every name into one of four places: a concept already; in the papers' text with no concept (a hole to fill: propose a concept or add an alias); only in the titles of cited works (reading); nowhere in the brain (out of scope, a paper to find, or a tool from another field).

| Compare the brain with | Command | Needs |
|---|---|---|
| The papers' own words | `beyond terms [topic:<slug>]` | nothing |
| The papers' own pointers to other fields, and to what a question would take | `beyond pointers` | nothing |
| Wikipedia: a concept's neighbours, links between concepts the brain does not connect, the family a technique belongs to | `beyond wiki <concept or topic:<slug>> [--family]` | a network (pages are cached in the vault and sync) |
| Any list of names: Claude's own map of a topic, MeSH headings, a review's headings | `beyond probe … --frame "<where from>"` | a literature connector or web search |
| A review's reference list, related or citing articles | `beyond works … --frame "<where from>"` | the same |

Compare each topic once, when you first mine it. Claude records every verdict (`beyond judge`: skip, concept, alias, lead or tool), so nothing is raised twice, and a tool kept from another field shows up in `routes` and in `outside <need>` from then on. `python tools/mesh.py beyond` lists what has been compared and which topics never were.

**After new papers.** Nothing above is stored as a result, so it all moves when the brain does. `discover --recheck`, run at the end of every paper or batch, reports three things:

- **Your earlier ideas:** which seeds, theories and rejected signals the new evidence strengthened, weakened, dissolved or reopened.
- **The routes:** opportunities the papers brought, ingredients that arrived or went, what came into reach, since the last `routes --record`.
- **Beyond the brain:** a lead or an outside tool that a paper now names, and a term you set aside that twice as many papers now use.

Then run `beyond terms` again: a shared term appears only once two papers use it.

**It stays readable as it grows.** `zoom`, `routes`, `ask`, `find` and `facts` print to a budget. A concept hub lists its first cards by title and links a generated page (`index/hubs/`) for the rest; `build` and `check` count warnings by kind once there are more than forty and keep every line in `index/check.txt`; `gaps` and a bare `discover` print the head of each section. `--all` or `--full` prints everything. Figure and equation crops are WebP, about a fifth of the size of PNG; `crops --convert` converts the PNG crops of an older vault and rewrites their embeds. `build` and `check` keep what they work out from files that have not changed (a workbook's cells, a data file's numbers, where each concept is named in each source) in `index/.scratch/cache/` on your computer, so adding a paper costs the work for that paper; a twelve-source vault builds in about four seconds.

**What makes it work**

- **Signals are prompts, not findings.** The rank orders prompts; it does not measure worth.
- **Proposals must respect the evidence** (`facts <concept>`). One may go against a card only where a logged contradiction covers that card.
- **"Not coded" is not "missing".** It means the cards do not say. Often the paper does, and a lens pass settles it.
- **Out of reach is not untrue.** Those opportunities stay on the books (`routes --reach out`) as work for a collaborator.
- **Outside knowledge is a lead.** What Claude knows, what a search finds and what Wikipedia says go onto a card only when the paper is in the brain. "Nothing found" is recorded with where and when, never as "nobody has done this".
- **A name not found is only a name not found.** Before treating something as absent, check its other names; and check that `beyond wiki` read the right article.
- **Reject with a reason** (`dismiss`). A rejected signal stays away until a new paper bears on it.
- **Record conditions as codes.** Species, preparation, method and level of organisation written as conditions can be mined across; left in the prose, they cannot.

**Single miners.** `routes` gathers the signals of all twenty-two miners under the route each feeds. Turn to one miner when you want more of one kind (`discover bridges --focus topic:<slug>`), and work them in this order, since scores do not compare across miners:

| Order | Miners | What they settle |
|---|---|---|
| 1 Check the ground | `contradictions`, `definitions`, `constraints`, `links` | Are the clashes logged? Do the sources mean the same thing by a term and measure it the same way? Do the numbers agree across papers? |
| 2 Explain disagreements | `moderators`, then a read through the open contradictions | What differs between the two sides: a condition, a method, a definition? |
| 3 Extend what holds | `transfer`, `implied`, `bridges`, `analogies` | What is established here and untried there; what follows from chaining effects; which concepts nobody has put together |
| 4 Stress the structure | `assumptions`, `oddities`, `genealogy`, `theories`, `cornerstones`, `mechanism`, `limits` | What everything rests on; what nobody has explained; which rival accounts nothing separates; what one group alone holds up; what was never tested by intervention; what is said to be impossible |
| 5 Look at the means | `tools`, `unify`, `recognised`, `bottlenecks`, `ceilings`, `data` | A technique never brought to a question; one driver behind several outcomes; gaps the field already agrees on; where a new method or model would move most; open data nobody else has used |

**When one session is not enough: a campaign.** A discovery session is one pass with you in the loop. A campaign is the
heavy version, worth it when a question matters enough to spend a few hours of agent time on: three to six agents work the
same scope in parallel, each with **one lens** (recombiner, mechanist, sceptic, transferer, datascout, instrumentalist), meet
every round to share what they found, and compete on proposals that **blind referees** score — no agent scores its own lens.

| Step | Command | What happens |
|---|---|---|
| Scope it | `campaign init <name> --scope topic:<slug>` — or `--sources P004,P005` for a **follow-on** from named papers | writes the campaign folder, one brief per agent, the referee and verifier briefs, and `OBVIOUS.md` |
| Read `OBVIOUS.md` first | `obvious topic:<slug>` | what any competent reader would propose next, from the brain itself. Every proposal must name its nearest entry and **differ in kind, not degree** |
| Each round | agents work, then `campaign check`, then `campaign meeting <n>` | the scoreboard, the credit, the ranked download requests, and the steers you give |
| Close it | `campaign close` | `REPORT.md`: the slate by impact, informative nulls, download requests by value over effort, **what would unlock most**, where agents converged independently |

Four rules make the result worth reading: **nothing enters the brain without you** (agents write only in the campaign folder,
and you accept or reject the slate); **ideas compete but information does not** (a proposal cannot score on anything not
shared at a meeting first); **a proof of concept is sealed before its code runs**; and **outside knowledge is a lead** until
its source is carded, so a web find aims a proposal and never becomes a card.

Expect three to seven proposals, each with its route, its ingredients, its novelty verdict against the literature, its proof
of concept and what it would take. A proposal you want carried out is promoted straight into a study, below.

### 5. Test ideas

An accepted idea becomes a hypothesis with its rivals and its predictions written down; the best experiment is the one whose
result differs depending on which side of a contradiction, or which rival theory, is right. Five commands carry it from a
claim to a documented result, and each one is there because of a way studies go wrong.

| | Command | Why |
|---|---|---|
| 1 | `hypothesis deepen <H###> --write` | A hypothesis written from the cards that prompted it is connected to a handful of them, and the brain usually already holds what would refute it. This files **every pertinent card** under how it can bear on the claim — evidence, other routes to the same outcome, findings it must agree with, confounds, open disputes with the evidence on both sides, data and code. Every line arrives unjudged: read each card, say how it bears, then rewrite the rationale, the rivals and the predictions against what you found |
| 2 | `experiment sweep` / `experiment new <H###>` | Scaffolds the study with eighteen dimensions of the ontology written into it, so no heading of the brain is left unturned. A campaign proposal you accepted goes straight in with `--from-proposal <id>` |
| 3 | fill in the card | Data (which data-set card, which subset, which split), Code, **Analysis plan** (one primary statistic, named secondaries, a threshold), leakage controls, a pipeline null, predictions **per rival**, and a decision rule |
| 4 | `experiment register <E###>` | Checksums the analysis plan, the predictions and the decision rule into the ledger **before anything runs**. Move one of them afterwards and `check` errors until the change is written as an amendment |
| 5 | `experiment run <E###> --from <folder>` | Turns the finished run into a sealed own-result source: code copied and checksummed, a manifest of every file, the commit, the environment, and the **complete output anchored line by line**, so every card from the run cites the line its number came from, exactly as a card from a paper cites a paragraph |

Then card the result against those lines and write the outcome. A run is judged against the registered predictions, not
against what the numbers suggest afterwards, and the findings, gaps and contradictions it touches are regraded. Results from
the bench come back the same way: carded like a paper (`brain-mesh-add-paper`, **Own results**).

### 6. Write and check

- **Evidence tables:** `table <concept or finding>` gives one row per result with the study, its design and sample, the conditions, the limits and the page.
- **Writing from the brain:** a review or a background section organised by theme, each claim traced to a card and a page, said as strongly as the evidence and no more.
- **Auditing a draft:** `draft <file>` lists what to check in your own text, sentence by sentence: numbers against the cards, causal wording against what was tested, citations the brain knows only second-hand, and claims a logged contradiction bears on. Claude then gives each claim a verdict (supported, overstated, contradicted, not in the brain) and a corrected draft. Do it before anything is submitted.

### Reports: deciding what to do next

`python3 tools/mesh.py report <kind>` assembles one dated document in `reports/`, every line linked to its cards; Claude then writes a short reading at the top. `MAP` links the latest of each kind.

| Report | The question | Run it |
|---|---|---|
| `frontier` | Where is a discovery most likely? | Before choosing what to work on, read or bid for |
| `contradictions` | Why do these results disagree, and what would settle it? | Before designing an experiment |
| `theories` | Which account is winning? | Once rival explanations exist |
| `causal` | What is known to cause what, and how do we know? | Before claiming a mechanism |
| `robustness` | What do we believe on thin evidence? | Before building on a finding, and before writing |
| `methods` | What could be done with what already exists? | When planning methods or looking for a reanalysis |
| `novelty "<idea>"` | Is this idea new? | Before proposing a study or promoting an idea |
| `changes` | What moved in the brain? | After every batch, and when coming back after time away |

A report is a snapshot: run it again when the brain changes, and never treat it as a source.

### How often

| When | What |
|---|---|
| Every session | `sync` first and last; its `build` makes the connections that need no judgement (finished handovers, concepts named in indexed abstracts' titles and claims, concepts a card already names at its passage), and its last lines count what is left to read and to mesh; a session that adopted concepts runs `sweep` before it ends |
| Once, and when your lab changes | The research profile (`profile`) |
| Every paper or batch | Stages 1 and 2, then `discover --recheck` (your earlier ideas, the routes and the leads from outside that the papers moved) and `report changes`; the new reference cards indexed from their abstracts and `forward` for the new papers, before `sync` |
| After cited works are indexed | The full read of the new abstracts against every conclusion (`literature --batch --since`), the verdicts recorded (`literature judge --from`, `literature record`), then `capture` and the top of its ranking queued |
| Every five to ten papers, or monthly | `health`, `gaps`, the reading queue, `report frontier` and `report robustness`; a discovery session on the hottest topic; `beyond terms`, and that topic compared with an outside map; `routes --readiness` |
| When a question is worth a few hours of agent time | A campaign on it (`campaign init … close`), after reading `obvious` on the same scope |
| Now and then | An audit: `sample P012 10` puts ten cards beside their source text, to check meaning rather than typing |
| Before an experiment | `report contradictions` and `report novelty` on the idea; discovery on the question; a hypothesis with rivals, **deepened against the whole brain** (`hypothesis deepen`); the study swept from the ontology (`experiment new`) and sealed (`experiment register`) before anything runs |
| Before submitting text | `draft` |
| Weekly, unattended | A scheduled maintenance run: `sync` (which resolves those connections and commits them), then `health` and `gaps`, reporting what needs judgement and changing nothing else |

### What to expect at each size

A rough guide; it depends on how closely the papers bear on one another.

| Papers | What pays off |
|---|---|
| 1 to 3 | Claims against evidence within each paper, contradictions, definitions, evidence tables, draft audits. Most gaps are reading-list gaps. From discovery: `beyond pointers`, and a first comparison with an outside map to see what the papers leave out. |
| 5 to 20 | Findings with independent support, tensions and their moderators, numbers pooled across papers, transfer, research gaps that survive a search. `routes` starts to pay: resolving contradictions, pooling, extension, replication, reanalysis of open data. `beyond terms` finds the shared vocabulary the brain has no concept for. |
| 20 and up | Bridges, chains of effects, rival theories against the findings, analogies, batches and scheduled passes. The routes that need breadth: joining literatures, unification, decisive tests, tools and concepts carried across. |

### Asking the brain

Ask Claude a question about your field and it answers from the brain with `python tools/mesh.py ask "<the question>"`. In one call, within about 2,500 tokens, that returns the brain's conclusions on the question with their grades, the hub facts, the relations with their basis, the most relevant evidence cards and what was not read in full, each line carrying a card id. Claude opens only the cards the answer needs.

To explore rather than answer, Claude uses `python tools/mesh.py zoom`. It shows the brain as a hierarchy, revealed on a need-to-know basis: the topics first (groups of concepts that appear together), ranked by your priorities, their open contradictions and gaps, and the signals the miners find in them; then one topic, one concept, one finding or contradiction, one evidence card and its page, each level in about 1,000 tokens. Discovery runs top-down: the hottest topic, the routes inside it only, a shortlist for you, and a note of the branch explored so the next session starts somewhere new.

Whether something is known has three answers (2.2.0): **known**, with up to three cards quoted word for word
(`quote`); **partly known**, with the part stated and the part not; **not known**, only after a second search in other
words (`grep`, `stated`) and a look at the abstracts on file. An abstract is what the brain knows of, never what it
holds. A session that must not change the vault runs with `BRAIN_MESH_READ_ONLY=1`, and every recording command takes
`--dry-run`.

Both keep a session's context small however large the brain grows. The commands rank and trim their output too: `find` shows the 25 most relevant hits, `show` cuts long generated lists, `table` shows the 25 most relevant rows, and each says how many more there are. Claude never reads a hub or `index/` whole, and hands wide sweeps (a full discovery pass, a scan of many papers, the audit of a long draft) to subagents that report back only their conclusions.

### Habits that pay

1. **Check the page.** Every card links to its place in the PDF. Open it whenever a value or a wording matters.
2. **Use priority to steer.** Set high the few concepts, papers and gaps your work turns on, each with a reason, and review them when your question changes. Only you set priority. The same goes for your research profile: it says what you can do, and only you say it.
3. **Count groups, not papers,** and say how far each relation is causal.
4. **Log contradictions** rather than settling them informally.
5. **Climb the gap ladder** before calling anything unknown. "Not in the brain" is not "not in the literature".
6. **Put your own results, talks and notes in as sources,** so nothing enters without provenance.
7. **Edit the prose freely in Obsidian;** leave the generated parts alone, and tell Claude afterwards so the coded lines can be brought into step.
8. **Keep one writer at a time,** and pause automatic syncing in Obsidian while a batch runs.
9. **Read next what would change the most.** Take the next papers from the top of `capture`, or focus it on the cards your question turns on.
10. **Keep the verdicts.** A reader's judgement of an unread work against a card goes into the ledger (`literature judge`), not only into a report.

## What is here

**What it is for.** `skills/brain-mesh/PRIORITIES.md` lists the functions a brain must be able to perform for discovery, in order of priority, and how far the tooling meets each: first, extracting the theories a field holds and saying how each stands against the evidence; second, proposing new hypotheses held to the same standard as predictions made from evidence; third, keeping every conclusion calibrated against the evidence as the brain grows; then measuring explanatory power in numbers, keeping the theory corpus consistent (theory against data in both directions, theory against theory, rivals for one phenomenon, model against model), finding and reading what theories, tensions, hypotheses and experiments need, carrying every prediction to an experiment, and carrying what beats the benchmark to a new paper. It also holds the owner's principles for theories, hypotheses and experiments: theories from the literature are never deleted and are the benchmark, and the brain's own hypotheses, accounts and experiments are kept apart from them. **All work on a brain aligns with that file and is optimised against it:** a session says which function a piece of work serves before doing it.

| Path | What it is |
|---|---|
| `skills/brain-mesh/SKILL.md` | The map: card families, ids, grades, links, navigation, rules. Read first, by every session. |
| `skills/brain-mesh/FORMATS.md` | The card formats: every card type's sections and Codes, evidence types, link keys, citations, priority, the PDF rules. Read before writing or changing a card. |
| `skills/brain-mesh-access/SKILL.md` | Read every session, by any agent: syncing with GitHub, navigating and answering, adding your own material, editing, retiring and deleting cards. |
| `skills/brain-mesh-setup/SKILL.md` | Starting a vault, tooling, Obsidian, sharing, upgrading. |
| `skills/brain-mesh-add-paper/SKILL.md` | Adding a paper or an own result: anchor, references, extract, duplicate rules, link, verify, integrate, update the hubs. Lens passes. |
| `skills/brain-mesh-batch/SKILL.md` | Adding many papers at once: prepare, extract with one agent per paper in parallel, merge. |
| `skills/brain-mesh-concept-scan/SKILL.md` | Scanning chosen or all sources for every concept in the brain, carding each new fact with the works the paper cites for it, adding missing citations, updating the hubs. |
| `skills/brain-mesh-write/SKILL.md` | Writing from the brain (a literature review, a background section, evidence tables) with every claim traced to a card and page, and auditing a draft against the brain claim by claim. |
| `skills/brain-mesh-report/SKILL.md` | Dated reports assembled from the cards: frontier map, contradiction dossier, theory scorecard, causal map, robustness audit, methods and data landscape, novelty check, what-changed digest. |
| `skills/brain-mesh-capture/SKILL.md` | Discovery-driven capture: readers judge unread works against the synthesis cards, their verdicts are kept, and the works to read next are ranked by what reading them would change, on every card or on those named. |
| `skills/brain-mesh-gaps/SKILL.md` | Finding key gaps, hunting papers that fill them, the research-gaps document. |
| `skills/brain-mesh-prior-art/SKILL.md` | Whether the literature already answers an open question: the search agenda, a search plan aimed at an answer, the record of each search, and no experiment on an unsearched question. |
| `skills/brain-mesh-citation-index/SKILL.md` | Indexing the works the brain cites but has not read: one abstract each, what it claims, and where the brain rests on unread literature. Every synthesis card is checked by a full read of the works newly indexed (`literature --batch`); `literature --against <card>` ranks them for work on one card, a list about four fifths complete at 125 works. |
| `skills/brain-mesh-experiment/SKILL.md` | Specifying a study from a sweep of the whole ontology, sealing its analysis plan and predictions before it runs, sealing the finished run with its code, data checksums, environment and line-anchored output, and judging every registered prediction. |
| `skills/brain-mesh-campaign/SKILL.md` | Discovery campaigns, on a topic or as a follow-on from named papers: competing agents with one lens each, hourly meetings, blind referees and a verifier, the list of what is already obvious, credibility checks, registered proofs of concept on open data, download requests, a slate ranked by impact with what would unlock the rest. |
| `skills/brain-mesh-discover/SKILL.md` | Discovery sessions with the user: topics by need to know, routes to a contribution, the research profile, checks outside the brain, the miners; theory, analogy and seed cards; rechecking them as sources arrive. |
| `skills/brain-mesh-beyond/SKILL.md` | Finding what the ontology lacks by comparing it with something outside it: the sources' own words, Wikipedia, MeSH, a review, the literature around the sources, and the tools other fields use for the same kind of problem. |
| `skills/brain-mesh-housekeeping/SKILL.md` | Health report, merges, corrections and retractions, audits, edits made in Obsidian. |
| `tools/mesh.py` | The tooling. One file, Python 3.8+, standard library plus PyMuPDF for PDFs (and, optionally, Pillow for small figure crops). `python3 tools/mesh.py help` lists the commands. |
| `loader/SKILL.md` | The small skill that is synced to Claude. It clones or pulls this repository and routes to the right document. |
| `demo-vault/` | A complete small vault built from invented papers. Open the folder in Obsidian and start at `MAP`. |
| `tests/run.sh` | Tests for the tooling. |
| `VERSION`, `CHANGELOG.md` | Version of the method and tooling. |

## How far a result can be trusted, and what relates two spaces

Seven lines, written while a paper is open because they cannot be recovered later without reading it again (2.3.0), say
what a value was counted over (`n::`), the paper's stimulus or sample sets (`panel::`), what a model was fitted and tested
on and how (`fitted_on::`, `tested_on::`, `test_kind::`), whether an assumption is tested (`tested::`), and, where the
vault names spaces, which space a quantity lives in (`measured_in::`). Three more are optional, and no card owes them: how a parameter was set (`parameter::`), and what a card measured between two spaces or of one
(`space_map::`, in a typed form since 2.3.2, and `space_geometry::`, typed since 2.3.7, where `check` also warns of a dimension larger than its data can hold). Five commands read them: `tests`, `pool <variable>`, `spaces map`,
`spaces geometry` and `spaces measured` (2.3.1: what has been measured in each space, beside what only mentions it). A missing line means "not stated". The discovery miners do not read them.

## Keeping conclusions in step with the evidence

A theory, hypothesis, finding, tension, contradiction or gap is judged against the evidence when it is written, and then papers keep arriving. From 2.3.14 each of them states, in an `expects::` line, what a measurement of which quantity would show for it and against it; `mesh.py calibrate` pairs each line with the evidence cards that name that quantity and every condition of the line (a card that leaves a condition unnamed is a possible pair, listed and never owed), and with the evidence the card links in its own text; a reader judges each pair once (the tool never does), a pair is reopened only when one side changes, and the standing of every conclusion is worked out from the judgements: against the literature, and on a line of its own with the brain's own results, so that a theory always shows how it stands in the field. A theory or hypothesis also takes, through the findings it says it explains or conflicts with, the evidence those findings rest on. `health` and `sync` say what is owed, `calibrate digest <P###>` hands the reader of a new paper only the conclusions its results bear on, `calibrate data` says what each new result did to the theories (it separates rivals, all predict it, one forbids it, none accounts for it), and `calibrate run` is the scheduled procedure, with a budget.

## The map of a field: spaces and transformations

Optional, and the vault owner's own statement. A field's subject often passes through a chain of representations: for smell, odours in the world, molecules, what reaches the receptor, receptor responses, neural activity, percepts, words and behaviour. `mesh.py spaces define` names them, `spaces set` places each concept in one (everything under it in the hierarchy follows), and a concept about the mapping between two is marked as that. Every space has the same seven properties (its items, axes, distance, nominal and effective dimension, geometry, statistics) and every transformation the same twelve (selectivity, linearity, invariance and so on). `mesh.py spaces grid` then prints the whole frame with the cards in each cell as measured, asserted and open, and "nothing named" where the brain holds no concept: a gap with an address. `sync` and `health` say when concepts are in no space, `build` writes each concept's place on its card, and nothing is stored beyond lines on concept cards and two lists in `MESH.json`.

## The ideas in one paragraph

Every note is a card with a permanent id and a meaningful name. An evidence card holds one statement from one source, written for a person first and repeated underneath as codes that Claude and the tooling can traverse. Concept cards are the hubs you browse; they grow with every paper. Links are typed, carry a reason, and are mirrored onto both cards. Findings, tensions and gaps are built on evidence, and hypotheses and experiments on those. The source PDF is the ground truth: the original is sealed with a checksum, and a marked copy shows every card as a highlight on the page it came from. Each paper gets a claims card (its main claim and up to five sub-claims, linked to its evidence and to the findings they feed), every data set and code base a study uses gets its own card, and every work the sources cite gets a reference card with BibTeX, and the brain suggests what to read next: works cited by several of its sources, and works cited where its gaps and tensions rest. You steer its effort with a priority on any card (high, normal, low): a high card draws deeper treatment to everything one link away.

## Installing

In Claude, the synced `brain-mesh` skill does the loading. By hand:

```bash
git clone https://github.com/tcpearce/brain-mesh.git && cd brain-mesh
pip install pymupdf pillow                          # Pillow is optional: it makes figure crops WebP instead of PNG
bash tests/run.sh                                   # should end with ALL TESTS PASSED
python3 tools/mesh.py init ../my-vault "My topic brain" "One-line topic"
```

Vaults do not live in this repository. Each vault is its own folder, or its own private repository, with a `CLAUDE.md` that tells any agent working in a clone (Claude Code, say) to follow `brain-mesh-access` and sync with GitHub first and last, because it holds your papers and your unpublished thinking. Publisher PDFs and their extracted text should stay out of anything shared.

## Changing the method

1. Open an issue saying what goes wrong or is missing (`gh issue create -R tcpearce/brain-mesh`).
2. `git fetch`, and branch from the newest release: `origin/main`, or the branch of an open release pull request the change builds on. Several sessions release in parallel, so a branch made from a stale clone collides.
3. Edit the document under `skills/`, or `tools/mesh.py`.
4. **A new structure goes in with its maintenance plan.** If the change makes the tooling keep something new (a file under `ledger/` or `index/`, a setting in `MESH.json`, a line on a card), add an entry to `STRUCTURES` in `tools/mesh.py` in the same change: where it is stored, what writes it, what checks it, what reminds a session when work on it is owed, where it is documented, what happens to it on a merge, a retirement or an upgrade, the test that covers it, and what the weekly scheduled run reports about it (`structures --weekly` is the list a scheduled run follows). Write the reminder and the skill text the entry points at. "none needed: <why>" is an answer; an empty field is not. `python3 tools/mesh.py structures --verify`, which the tests run, refuses a structure no entry names. A new card line also needs its entry in `MARKERS`, the registry of card lines just above `STRUCTURES` (which cards it sits on, the form of its value, what it records, what reads and writes it); `schema --markers` prints it, and `structures --verify` refuses a line the code writes or FORMATS.md documents that has none. Validated and tested is not maintained: proposals piled up to 109, and concepts sat in no space, because nothing reminded anyone. A change that would re-read or re-code cards already in a vault needs a sealed pilot first: the owner's pass marks and the sample sealed with `mesh.py pilot seal` before anything is scored, the result recorded with `pilot score` whichever way it falls (`brain-mesh-housekeeping`, Sealing a pilot).
5. Run `bash tests/run.sh`. A change to a miner, to `routes`, to `health` or to `check` is also run through `bash tests/scale.sh`, which builds a synthetic vault of 400 sources and holds those commands to their time and memory budgets (`tests/scale. GitHub runs it too, on every pull request and every push to `main` (`.github/workflows/tests.yml`); a pull request whose run is red is not merged. Add a test for anything new that the tooling enforces. On Windows, `python3` must be a Python with PyMuPDF, and `PYTHONUTF8=1` is set by the script.
6. Number the release from what is on GitHub, not from the clone: raise the version in `VERSION` and in `tools/mesh.py` together, above every version on `origin/main` and on open release branches, and add an entry to `CHANGELOG.md`. Run `python3 tools/mesh.py upgrade demo-vault` and rebuild it.
7. Push the branch and open a pull request whose commit or description says `fixes #N`. The owner merges it; never merge it yourself.

Each Claude session picks the change up at its next pull. A vault picks up new tooling with `python3 tools/mesh.py upgrade <vault>` run from this repository, followed by `build` in the vault. The loader skill only needs re-saving in Claude if this repository moves or is renamed.

The documents here are followed by Claude as instructions, so keep write access to this repository to people you trust.
