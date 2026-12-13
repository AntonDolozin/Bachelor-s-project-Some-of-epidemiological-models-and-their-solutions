# Bug list (tester)

Status of every item is written next to it. Possible values: Open, In progress, Fixed, Closed (not a bug).
Method: code reading of `sir/src/main.m`, Python checks of the datasets in `sir/src/data` and of the saved files in `sir/src/results`. The SIR script itself has not been run in MATLAB yet, so every item should be reproduced by the author of the code before fixing.

Automated tests for the solvers are in `tests/run_tests.m` (`solveSIS`, `solveSIR`).
Mathematics of the SIR system itself is correct: S+I+R = 1 holds to ~1e-16 in all saved results.

## Critical (result is wrong or the program crashes)

### BUG-01 Dates of the forecast do not match time `t`
- Status: **Open**
- File: `sir/src/main.m`, block `if historical ... step = ...; forecast_date = starting_date + days(1:step:...)`.
- Evidence (saved `results/*/results.json`): step of `t` vs step of `forecast_date`
  - COVID: 4.88 days vs 7-8 days; Ebola: 2.36 vs 4-5; SARS: 2.25 vs 1-2.
- Expected: `forecast_date = starting_date + days(t - t(1))`, so that both columns describe the same moment.

### BUG-02 COVID: recovered/dead counted twice
- Status: **Open**
- File: `sir/src/main.m`, `historical` + `isCovid`.
- `I0 = Confirmed/N` uses cumulative confirmed cases (includes recovered and dead). The same people are then used as `R0 = (Deaths+Recovered)/N`, so `S0 = 1 - I0 - R0` is too small.
- Ebola and SARS subtract R; COVID does not. The same applies to `I_real` for COVID.
- Expected: `I0 = (Confirmed - Deaths - Recovered)/N`.

### BUG-03 Countries with several provinces break `ode45`
- Status: **Open**
- File: `sir/src/data/covid/params.csv` (248 rows, 183 countries).
- China, France, United_Kingdom, Netherlands, Australia, Denmark have several rows. After filtering by country `N`, `gamma_used`, `beta_used` are vectors, not scalars.
- Reproduce: infection `covid`, historical `yes`, country `China`.
- Expected: one row per country (aggregate provinces) or an explicit choice of province.

### BUG-04 Country names differ between datasets
- Status: **Open**
- 36 countries from `paramsWeekly.csv` are not found in `covid_19_data.csv` (e.g. `Costa_Rica`, `Bosnia_and_Herzegovina`, `Burkina_Faso`, `El_Salvador`).
- The `assert(ismember(...))` accepts the country (it is in `paramsWeekly`), but then `covid_data` is filtered to zero rows.
- 30 of the 36 names match after replacing `_` with a space. The other 6 need a manual mapping (checked against `covid_19_data.csv`):
  - `Czechia` -> `Czech Republic`
  - `Korea,_South` -> `South Korea`
  - `Taiwan#` -> `Taiwan`
  - `Cote_d'Ivoire` -> `Ivory Coast`
  - `United_Kingdom` -> `UK`
  - `Western_Sahara` -> not present in `covid_19_data.csv`
- Expected: one normalised name mapping used by all datasets.

### BUG-05 Ebola: two different records for the same (country, date)
- Status: **Open**
- File: `sir/src/data/ebola/ebola_2014_2016_clean.csv`: 106 pairs (country, date) for Guinea, Liberia, Sierra Leone appear twice, with different values (the rows are not identical).
- Example: Liberia, 2015-07-03 has 10666 cases / 4806 deaths and also 40 cases / 5 deaths. The big row looks like the cumulative total, the small one like a different kind of record (to be clarified with the author of the dataset).
- The code sums all rows of a date, so the small extra values are added to the cumulative total.
- Expected: decide which row is the real cumulative value (e.g. the maximum per country and date) and drop the others when loading the data.

### BUG-06 Wrong units in `I_real` (Ebola, SARS)
- Status: **Open**
- `R_real` is already divided by `N`, and then it is subtracted from case counts: `I_real = (cases - R_real)/N`.
- For SARS the saved `actual_data.json` has `R_real = 0` for the whole series, which is suspicious (deaths/recovered not counted?).
- Expected: subtract counts from counts, divide by `N` once.

### BUG-07 Model and data differ by orders of magnitude
- Status: **Closed - not a bug (modelling limitation, explained by the author of the code)**
- Observation: in the saved results the peak of I(t) in the model differs from the real data
  - COVID 0.59 vs 0.006; Ebola 0.07 vs 0.002; SARS 0.57 vs ~4e-8.
- Explanation from the author: the model uses constant beta and gamma.
  - COVID: `historical` mode takes beta from late May 2021 even for an early start date, so I(t) grows faster than in reality. Using beta from the first days would be inaccurate as well.
  - SARS: beta and gamma come from Vancouver hospitals; the result shows the course of the epidemic without any measures (no isolation of patients).
  - Ebola: beta dropped sharply during the epidemic, so a static beta gives a very different curve.
- Follow-up (documentation, not code):
  - state this limitation in the report and in the README (the model with static parameters shows "what would happen without measures", it is not a forecast);
  - optional improvement for the maths part: `paramsWeekly.csv` already contains weekly beta for COVID, which is loaded but not used for the simulation.
- Note: the explanation does not cover the units problem in `I_real` and `R_real = 0` for SARS, that stays in BUG-06.

## Inherited from the old SIS skeleton (already fixed in `sis/src/main.m`)

- LEG-01 `iplot.LineWidth` and `rplot.LineWidth`: wrong case, MATLAB silently creates a struct, line width is not applied (`iPlot`, `rPlot`). **Status: Open.**
- LEG-02 Time span is parsed with `'%f,%f'`: input `0 10` crashes with index out of bounds on `tmp(2)`. **Status: Open.**
- LEG-03 Prompts say "within [0,1]" but asserts require the open interval (0,1). **Status: Open.**
- LEG-04 The gamma check reports "Beta must be a single number" (copy-paste). **Status: Open.**
- LEG-05 Y axis label "percentage (%)" while values are fractions in [0,1]. **Status: Open.**
- LEG-06 `S0` and `I0` are asked separately, there is no check `S0 + I0 <= 1`, so `R0 = 1 - S0 - I0` can be negative. **Status: Open.**

## Other defects of the SIR script

- EXT-01 In `historical` mode `time(1)` is an index into the array of dates, but it is not validated (0, non-integer, larger than the number of days). The same number is also used as the start of the ODE time. **Status: Open.**
- EXT-02 SARS: `S0` takes the row by `time(1)` (`CumulativeNumberOfCase_s_(time(1))`) instead of by `starting_date`; `R0` there is a count (not divided by `N`). **Status: Open.**

## Repository hygiene

- HYG-01 Generated files are committed: `sir/src/consts.mat`, `sir/src/results/*`. Add `.gitignore` or keep them only as reference output for regression tests. **Status: Open.**
- HYG-02 Large data file `covid_19_data.csv` (22 MB) and literature PDFs (~84 MB) in the repository. **Status: Open.**
- HYG-03 `parser.m` and `README.md` are empty, `lit/README.asv` (MATLAB autosave) is committed, changelog entry `[2026-11]` is empty. **Status: Open.**
