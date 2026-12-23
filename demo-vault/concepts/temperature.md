---
type: concept
aliases: ["Temperature", "T"]
updated: 2026-11-20
---
# Temperature

**Definition.** Temperature of the liquid in contact with the film during binding.

## What is known
- Both sources span 25 to 45 °C only; nothing is known outside that range.

## Relationships
- Raising it lowers **[[binding-capacity]]** in [[water|water]] ([[K001-capacity-falls-on-heating-in-water|finding K001]]) but not in [[acetonitrile|acetonitrile]] ([[X001-does-heat-or-solvent-uptake-lower-capacity|tension X001]]).
- Raising it increases **[[film-thickness]]** in water ([[P001-005-film-thickens-18-percent|Smith & Jones 2021]]).

## Where it appears
<!--AUTO:START-->
**Findings, tensions, gaps, hypotheses and experiments (6)**
- [[E001-heat-cool-cycle-two-solvents|E001 Heat-then-cool cycle in water and acetonitrile with one assay]] · done
- [[G001-is-capacity-loss-reversible-on-cooling|G001 Is the loss of binding capacity on heating in water reversible on cooling?]] · closed
- [[G002-no-thickness-data-in-acetonitrile|G002 Film thickness has never been measured in acetonitrile, so swelling is not ruled in or out there]] · confirmed
- [[H001-loss-is-reversible-swelling|H001 The loss of binding capacity on heating in water is reversible swelling, not damage]] · supported
- [[K001-capacity-falls-on-heating-in-water|K001 In water, binding capacity of the imprinted film for analyte X falls about threefold between 25 and 45 °C]] · probable
- [[X001-does-heat-or-solvent-uptake-lower-capacity|X001 Does heating itself lower binding capacity, or only heating in water?]] · explained

**Evidence: 16 cards from 3 sources** (observation 10, claim 3, cited 1, oddity 1, question 1)
Evidence published 2021 to 2026; newest: [[P003-own-2026-heat-cool-cycle-results|P003 Own result (2026) Heat-then-cool cycle in water and acetonitrile, experiment E001]] (2026). `mesh.py chronology temperature` checks what has a shelf life.
**Timeline:** 2020s: [[P001-smith-2021-temperature-binding-water|P001]] 2021 (7), [[P002-garcia-2023-binding-retained-acetonitrile|P002]] 2023 (5), [[P003-own-2026-heat-cool-cycle-results|P003]] 2026 (4). `mesh.py chronology temperature --arc` tells it year by year.
- [[P001-003-capacity-4-2-at-25c-water|Binding capacity for analyte X is 4.2 at 25 °C in water]] · observation
- [[P001-004-capacity-1-3-at-45c-water|Binding capacity for analyte X falls to 1.3 at 45 °C in water]] · observation
- [[P001-005-film-thickens-18-percent|The film thickens by 18% between 25 and 45 °C in water]] · observation
- [[P002-002-capacity-3-9-at-25c-acetonitrile|Binding capacity for analyte X is 3.9 at 25 °C in acetonitrile]] · observation
- [[P002-003-capacity-3-7-at-45c-acetonitrile|Binding capacity for analyte X is 3.7 at 45 °C in acetonitrile]] · observation
- [[P002-004-no-change-on-heating-in-acetonitrile|Heating from 25 to 45 °C does not change binding capacity in acetonitrile]] · observation
- [[P003-001-capacity-4-0-at-25c-water|Own films: binding capacity is 4.0 at 25 °C in water]] · observation
- [[P003-002-capacity-1-4-at-45c-water|Own films: binding capacity falls to 1.4 at 45 °C in water]] · observation
- [[P003-003-capacity-recovers-on-cooling|Own films: binding capacity recovers to 3.8 after cooling back to 25 °C in water]] · observation
- [[P003-004-capacity-3-9-at-25c-acetonitrile|Own films: binding capacity is 3.9 at 25 °C in acetonitrile by batch rebinding]] · observation
- [[P001-007-swelling-distorts-cavities|Swelling of the polymer network distorts the cavities and lowers binding capacity]] · claim
- [[P002-005-heat-alone-does-not-degrade-cavities|Temperature alone does not degrade the imprinted cavities]] · claim
- [[P002-006-water-uptake-causes-loss-in-water|The loss reported in water is suggested to come from water uptake, not heating]] · claim
- [[P001-011-reversibility-on-cooling-unknown|Whether the capacity loss reverses on cooling is unknown]] · question
- [[P001-006-transient-capacity-rise-at-35c|One film at 35 °C showed an unexplained transient rise in capacity]] · oddity
- [[P001-010-hydrogel-swelling-scales-with-temperature|Swelling is said to scale with temperature in hydrogels (Lee 2015)]] · cited

**Appears alongside:** [[binding-capacity]] (19) · [[imprinted-polymer-film]] (15) · [[solvent]] (14) · [[water]] (13) · [[analyte-x]] (10) · [[swelling]] (9) · [[acetonitrile]] (8) · [[batch-rebinding-assay]] (4) · [[film-thickness]] (3)

<!--AUTO:END-->

## Codes
- id:: temperature
- kind:: variable
- unit:: degC
- affects:: [[binding-capacity]] — tested: in water only, [[K001-capacity-falls-on-heating-in-water]], [[X001-does-heat-or-solvent-uptake-lower-capacity]]
- affects:: [[film-thickness]] — tested: [[P001-005-film-thickens-18-percent]]
