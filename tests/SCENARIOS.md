# The ten science scenarios

Each scenario is a small brain in which the right answer is known beforehand. `tests/run.sh` builds each one and
checks that the tool gives that answer; a wrong answer fails the suite. Some scenarios need features that are not yet
built: what the release does is tested, and what waits is written here and is not tested. The fixture is the
demonstration brain: imprinted polymer films that lose binding capacity on heating in water and keep it in
acetonitrile, with one theory (swelling) and, where needed, a rival (thermal damage).

| No. | Scenario | The known answer | The release (2.0.2) | Waits on a later build |
|---|---|---|---|---|
| 1 | New data bears on an old theory | A prediction at 60 °C in acetonitrile is untested until a measurement under those conditions arrives | Given: a prediction counts as testable only when a measurement's conditions agree with its own. Before 2.0.2 any measurement of the variable counted, so the prediction was reported as tested by measurements in other conditions | Saying that the measured 1.1 contradicts the predicted 3.9, and marking the theory strained |
| 2 | A new theory contradicts data already held | The null result in acetonitrile separates the two theories: one explains it, the rival conflicts with it | Given, once the conflict is recorded on the theory card: the matrix shows E and C on that row, and the pair is no longer listed as unseparated | Finding the conflict from the rival's own prediction, with no one recording it |
| 3 | Two measurements that differ in conditions | 1.3 in water and 3.7 in acetonitrile are not a contradiction; the same two values in one solvent are | Given in full | nothing |
| 4 | Two competing models of the same data | Only the model tested on held-out films has been tested at all | Given: the model tested on its fitting data is named, the other is not | Comparing how well the two fit the shared held-out data |
| 5 | A model that could drop an assumption | The simpler model loses nothing the data can show | not built | Removing an assumption and showing what the model loses |
| 6 | A chain of mappings across spaces fails at one link | The failing link is named | not built | Composing mappings across spaces |
| 7 | Overlooked literature | A gap is not a research gap before the literature was searched | Given: a gap called confirmed with no search on record is flagged | Ranking what to read by what each work would test |
| 8 | Circular validation | A model tested on the data it was fitted on has not been tested | Given in full | nothing |
| 9 | A computational experiment runs to a result | The plan is fixed before the run, and the run is kept as a source | Given in full: an experiment with no plan is refused, the plan is sealed, and the run's output is anchored line by line | nothing |
| 10 | A theory is revised | The abandoned theory's card, verdicts and grading history remain | Given: the record is kept, and a status changed with no reason is flagged | Naming the theory that replaced it and carrying its verdicts over |

Counted: three given in full, five given as far as the release goes, two not built. The suite's last line of this
section fails if any of the eight gives a wrong answer or if the counts change without this table being changed.

When a later build adds what a row waits on, move the text from the last column into the test, and change the count
the test expects.
