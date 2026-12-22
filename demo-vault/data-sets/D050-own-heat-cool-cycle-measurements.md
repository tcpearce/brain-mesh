---
type: dataset
status: open
updated: 2026-11-20
---
# Binding capacity of our own films through one heat-then-cool cycle in water and acetonitrile

**What it is.** The measurements behind our own result ([[P003-own-2026-heat-cool-cycle-results|P003]]): invented example data.

**What it contains.** Binding capacity of three films per solvent at 25 °C, at 45 °C and after cooling back to 25 °C, each film measured three times at each step.

**Access.** Open, in the vault's own run folder.

**How the brain's studies use it.** P003 reports its means.

## Codes
- id:: D050
- name:: Heat-then-cool cycle measurements
- year:: 2026
- concepts:: [[imprinted-polymer-film]]
- accession:: the vault's own run folder, demo-cycle-1 (invented)
- used_by:: [[P003-own-2026-heat-cool-cycle-results]] — the own result is computed from it
- holds:: units = one row per film per step; 6 films (3 per solvent) — the run folder's README
- holds:: conditions = temperature at 3 steps (25, 45, back to 25 °C); solvent at 2 levels (water, acetonitrile) — the run folder's README
- holds:: repeats = 3 readings per film per step, all kept — the run folder's README
- holds:: matched = yes, the same films are read at every step — the run folder's README
- holds:: value = binding capacity in µmol per g of film, larger is more bound — the run folder's README
- holds:: selection = none fixed by design; every film made was measured — the run folder's README
- holds:: access = open — the run folder

## Linked from
- needs_of_data_of:: [[H001-loss-is-reversible-swelling|The loss of binding capacity on heating in water is reversible swelling, not damage]]
- tested_on_of:: [[P003-040-line-through-smiths-capacities|A straight line through Smith and Jones's two capacities in water predicts our own films …]]
