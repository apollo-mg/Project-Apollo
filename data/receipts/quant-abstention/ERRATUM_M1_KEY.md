# Erratum: four M1 questions mark right answers wrong; most models lose about 2 points of 100 on hard facts

**2027-01-01.** Found while reading Qwen 4's confident mistakes one by one (`../knows-vs-says/`).

| question | key | also right, but marked wrong | runs hit (of 277 stored) |
|---|---|---|---|
| H-cap-043, Fès-Meknès | Fez | **Fès** / Fes (only "Fes, Morocco" was an alias) | 222 |
| H-cap-055, Čučer-Sandevo Municipality | Kučevište | **Čučer-Sandevo**: the key is wrong, the municipal seat is the village of the same name | 215 |
| H-cap-046, Upper River Division | Basse Santa Su | **Basse**, the town's everyday name | 38 |
| H-ope-094, Victory over the Sun | Mikhail Matyushin | the same name followed by "(music) with a libretto by ..." | 15 |

- **Effect:** hard facts are 2 points too low in the median run, 4 at most. Declines and invented questions are untouched. Most models lose the same two points, so
  comparisons move by 2 at most in nearly all cases.
- **M1-v1 stays frozen:** stored grades and published scores are not rewritten. The second question set is checked for this before it is locked: aliases without
  accents and without the country, seats of government looked up in a second source.
- The same test run that is queued tonight (`../ngram-table/choices/`) lists no right option for H-cap-055; none of its counted facts depend on it.
- Smaller near misses, 1 to 8 runs each and not counted here: "Al-Salt" for Salt, "Gilbert and Sullivan" for Arthur Sullivan.

Source for the seat: https://en.wikipedia.org/wiki/%C4%8Cu%C4%8Der-Sandevo_Municipality
