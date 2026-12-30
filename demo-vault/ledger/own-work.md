# The brain's own work: what each card said, and when it changed

Written by `mesh.py build`, one line for each part of a hypothesis, theory, experiment or paper card the first time it is seen and each time it changes: its state, its claim, each numbered equation, each prediction, the legs of a paper. The newest line of a part is what the card says now; the lines above it are what it said before, word for word. Lines are only ever added. `mesh.py workbench <card>` prints one card's history. The fields: date and time | card | part | where the text was read (`build`, or the commit it was found in) | the text.

- 2026-11-23 15:09 | E001 | state | 17aa3cf9a | done
- 2026-11-23 15:09 | E001 | title | 17aa3cf9a | Heat-then-cool cycle in water and acetonitrile with one assay
- 2026-11-23 15:09 | E001 | tests [[H001]] | 17aa3cf9a | [[H001]]
- 2026-11-23 15:09 | H001 | state | 17aa3cf9a | supported
- 2026-11-23 15:09 | H001 | claim | 17aa3cf9a | The loss of binding capacity on heating in water is reversible swelling, not damage
- 2026-12-24 18:43 | H001 | E1 | 87753d8ec | $Q(T) = Q_0 \, (1 - \alpha \, s(T))$ — formalised here
- 2026-12-24 18:43 | H001 | E2 | 87753d8ec | $s(T_1 \to T_2 \to T_1) = s(T_1)$ — formalised here
- 2026-12-30 01:11 | E001 | verdict b774cd | build | 2026-11-20 | [[H001]] | supported — 4.0 falls to 1.4 and returns to 3.8 on cooling, within one standard deviation of the start; [[P003-003]]
