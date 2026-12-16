# Bug list (tester)

Status of every item is written next to it. Possible values: Open, In progress, Fixed, Closed (not a bug).
Method: code reading of `sir/src/main.m`, Python checks of the datasets in `sir/src/data` and of the saved files in `sir/src/results`. The SIR script itself has not been run in MATLAB yet, so every item should be reproduced by the author of the code before fixing.

Automated tests for the solvers are in `tests/run_tests.m` (`solveSIS`, `solveSIR`).
Mathematics of the SIR system itself is correct: S+I+R = 1 holds to ~1e-16 in all saved results.

## Critical (result is wrong or the program crashes)

### BUG-01 Dates of the forecast do not match time `t`
- Status: **Fixed** (2026-12-17)
- Check (saved results: `forecast_date = starting_date + days(t - t(1))`, steps of dates and `t` now agree; confirm by a new run)
- File: `sir/src/main.m`, block `if historical ... step = ...; forecast_date = starting_date + days(1:step:...)`.
- Evidence (saved `results/*/results.json`): step of `t` vs step of `forecast_date`
  - COVID: 4.88 days vs 7-8 days; Ebola: 2.36 vs 4-5; SARS: 2.25 vs 1-2.
- Expected: `forecast_date = starting_date + days(t - t(1))`, so that both columns describe the same moment.

### BUG-02 COVID: recovered/dead counted twice
- Status: **Fixed** (2026-12-17)
- Check (code: `I0` and `I_real` for COVID now subtract R; confirm by a new run)
- File: `sir/src/main.m`, `historical` + `isCovid`.
- `I0 = Confirmed/N` uses cumulative confirmed cases (includes recovered and dead). The same people are then used as `R0 = (Deaths+Recovered)/N`, so `S0 = 1 - I0 - R0` is too small.
- Ebola and SARS subtract R; COVID does not. The same applies to `I_real` for COVID.
- Expected: `I0 = (Confirmed - Deaths - Recovered)/N`.

### BUG-03 Countries with several provinces break `ode45`
- Status: **In progress**
- Check (provinces are now handled, but beta/gamma are taken from the most populated province while `N` is the sum of all provinces (see BUG-10))
- File: `sir/src/data/covid/params.csv` (248 rows, 183 countries).
- China, France, United_Kingdom, Netherlands, Australia, Denmark have several rows. After filtering by country `N`, `gamma_used`, `beta_used` are vectors, not scalars.
- Reproduce: infection `covid`, historical `yes`, country `China`.
- Expected: one row per country (aggregate provinces) or an explicit choice of province.

### BUG-04 Country names differ between datasets
- Status: **Open** (not fixed for 30 countries, verified by `tests/check_data.py`)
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
- Verified after the coders' fix (`python3 tests/check_data.py`): the list offered to the user (`paramsWeekly.csv`) keeps names with `_` (only 5 names are renamed), while `params.csv` has `_` replaced by a space. Result: 31 names pass the "valid country" assert but have no beta/gamma row (e.g. `Costa_Rica`), and 30 valid names typed with spaces (`Costa Rica`) are rejected.

### BUG-05 Ebola: two different records for the same (country, date)
- Status: **Open**
- Check (still 106 duplicated (country, date) pairs in the data, nothing in the code removes them)
- File: `sir/src/data/ebola/ebola_2014_2016_clean.csv`: 106 pairs (country, date) for Guinea, Liberia, Sierra Leone appear twice, with different values (the rows are not identical).
- Example: Liberia, 2015-07-03 has 10666 cases / 4806 deaths and also 40 cases / 5 deaths. The big row looks like the cumulative total, the small one like a different kind of record (to be clarified with the author of the dataset).
- The code sums all rows of a date, so the small extra values are added to the cumulative total.
- Expected: decide which row is the real cumulative value (e.g. the maximum per country and date) and drop the others when loading the data.

### BUG-06 Wrong units in `I_real` (Ebola, SARS)
- Status: **Fixed** (2026-12-17)
- Check (code: `I_real = cases/N - R_real`; saved SARS `R_real` is not zero any more; confirm by a new run)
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

### BUG-08 Ebola: for many start dates I0 = 0, the saved result is a flat line
- Status: **Open**
- Saved `results/ebola/results.json`: `I = 0` on the whole run, `S` and `R` constant, while `actual_data.json` shows a real epidemic.
- Cause (confirmed with `tests/check_data.py`): for `start > ceil(1/gamma)` the code takes `previous_date = start - 8 days` and uses `sum(cases on previous_date)`. The Ebola dates are irregular, so this date often does not exist and the sum is 0; then `R0 = cases/N` and `I0 = cases/N - R0 = 0`. This happens for 91 of 259 start dates in each of the three countries.
- The code also disagrees with its own comment ("R(t) = C(t - tau)"): it uses `R0 = C(t) - C(t - tau)`.
- Since `solveSIR` accepts `I0 = 0`, this is not rejected, it silently simulates "no epidemic".
- Expected: take the nearest existing date (or interpolate), fix the formula of `R0`, warn when `I0 = 0`.

### BUG-09 Wrong table used in country-name mapping
- Status: **Open**
- `sir/src/main.m`, line ~74: `covid_data.Country(strcmp('Mainland China', covid_data_weekly.Country)) = ...` - `covid_data` has the column `Country_Region` (not `Country`) and the logical index comes from another table (`covid_data_weekly`, 1943 rows).
- Line ~85: `covid_data_gamma.Country(strcmp('Taiwan#', covid_data_weekly.Country))` - index from `covid_data_weekly` is applied to `covid_data_gamma` (248 rows).
- Reproduce: infection `covid`, any country (the lines are executed on loading the data).
- Expected: use the same table for the condition and for the assignment; rename `Mainland China` in `covid_data.Country_Region`.

### BUG-10 Provinces: beta/gamma and N come from different sets
- Status: **Open**
- For a country with several provinces `beta_used` and `gamma_used` are taken from the most populated province, but `N = sum(TotalPopulation)` of all provinces.
- Expected: either aggregate beta/gamma for the whole country or use `N` of the same province.

### NOTE-01 Different input contract of the two solvers
- Status: **To discuss with the coders**
- `solveSIS` accepts beta, gamma, I0 in the closed interval [0,1]; `solveSIR` accepts S0, I0 in [0,1] but beta and gamma only in the open interval (0,1). The manual input in both `main.m` still asks for "strictly between 0 and 1".
- `tests/run_tests.m` follows the current behaviour of the solvers (16 tests).

### BUG-11 COVID: gamma = 1 and beta > 1 in `params.csv` are rejected by `solveSIR`
- Status: **Open**
- 13 rows of `params.csv` (10 countries in historical mode, e.g. Botswana, Eritrea, Fiji, Grenada, Guinea-Bissau, Papua New Guinea, Seychelles, South Sudan) have `Gamma = 1.0` exactly (looks like the upper bound of the fitting procedure) and some have `RecentBeta` > 1 (Papua New Guinea 4.89, South Sudan 4.18, Sierra Leone 3.27).
- `solveSIR` requires beta and gamma strictly inside (0,1), so the historical mode stops with an error for these countries.
- Expected: decide whether such fits are valid (a value on the boundary of the search interval usually means that the fit failed) and either exclude these countries from the list or relax the check.

### BUG-12 COVID: Deaths + Recovered > Confirmed gives negative I0
- Status: **Open**
- For 11 countries some dates have `I0 < 0` (e.g. Peru 32 dates, Luxembourg 5, El Salvador 4, Suriname 4). `solveSIR` rejects such values and the program stops.
- The same negative values appear in the regressor (ML-06).
- Expected: handle the data inconsistency (clip at 0 with a warning, or skip the dates) and show a clear message.

### BUG-13 SARS: missing population and duplicated rows
- Status: **Open**
- `Republic of Ireland`, `Republic of Korea` and `Taiwan, China` do not exist in `pop.csv` (`Ireland`, `Korea, Rep.`; no Taiwan), so `N` is empty.
- `China` has two rows for 2003-04-12 (1309 and 62 cases), so the `Date == starting_date` selections return vectors.
- Thailand: on 2 dates `Recovered + Deaths > Cases` (negative I0).

## Inherited from the old SIS skeleton (already fixed in `sis/src/main.m`)

- LEG-01 `iplot.LineWidth` and `rplot.LineWidth`: wrong case, MATLAB silently creates a struct, line width is not applied (`iPlot`, `rPlot`). **Status: Open** (still in `sir/src/main.m`, lines ~376 and ~383).
- LEG-02 Time span is parsed with `'%f,%f'`: input `0 10` crashes with index out of bounds on `tmp(2)`. **Status: Open.**
- LEG-03 Prompts say "within [0,1]" but asserts require the open interval (0,1). **Status: Open.**
- LEG-04 The gamma check reports "Beta must be a single number" (copy-paste). **Status: Open.**
- LEG-05 Y axis label "percentage (%)" while values are fractions in [0,1]. **Status: Open.**
- LEG-06 `S0` and `I0` are asked separately, there is no check `S0 + I0 <= 1`, so `R0 = 1 - S0 - I0` can be negative. **Status: Fixed** (the check S0+I0<=1 is inside `solveSIR`).

## Other defects of the SIR script

- EXT-01 In `historical` mode `time(1)` is an index into the array of dates, but it is not validated (0, non-integer, larger than the number of days). The same number is also used as the start of the ODE time. **Status: In progress** (asserts for NaN, non-integer and out-of-range were added, but `time(1) = 0` is still accepted and 0 is not a valid index).
- EXT-02 SARS: `S0` takes the row by `time(1)` (`CumulativeNumberOfCase_s_(time(1))`) instead of by `starting_date`; `R0` there is a count (not divided by `N`). **Status: In progress** (`R0` is now divided by `N`, but `S0` and `I0` still index the rows by `time(1)`).

## Phase portrait (sir/src/main.m, GitHub issue #3)

Mathematical checks of the trajectories are automated in `tests/run_tests.m` (invariant I + S - (gamma/beta) ln S, triangle S+I <= 1, threshold S = gamma/beta, direction field). All pass for the initial conditions from `consts.m` and for R0 < 1, R0 = 1, R0 > 1. The plotting itself must be checked by eye, see `tests/MANUAL_TESTS.md`, part B.

- PHASE-01 The red marker is labelled "equilibrium" (`[S_n, I_n] - equilibrium`) but it is drawn at the last computed point `(S(end), I(end))`; it is an equilibrium only if the time span is long enough (the same problem as in the old SIS marker). **Status: Open.**
- PHASE-02 Titles use `%.2f` for beta and gamma, so small values are shown as `0.00` (COVID beta = 1.2e-7 for Botswana, 0.087 is shown as 0.09). **Status: Open (cosmetic).**
- PHASE-03 In `non-historical` mode the same date checks are applied to the time span (`time(1)` must be an integer not larger than the number of observation dates) although no data are used. **Status: Open (to be confirmed by a run).**

## ML regressor (ml/, GitHub issue #7)

Automated tests: `python3 -m pytest tests/ml -v` (23 passed, 3 xfail = known defects).

- ML-01 `ml/main.py` calls `main()` at import (no `if __name__ == "__main__":`): importing the module runs a regression on Japan, writes files and opens a figure. **Status: Open.**
- ML-03 `Aggregator` is its own iterator and is never reset: the second `for` loop over the same object is empty (xfail test). **Status: Open.**
- ML-04 Polynomial extrapolation can forecast a negative number of infected people (xfail test). **Status: Open (limitation of the method, needs a clip at 0 or another model).**
- ML-06 In `covid_19_data.csv` there are days with Deaths + Recovered > Confirmed, so `Infected` is negative (xfail test, same data problem as BUG-12). **Status: Open.**
- Observation: Ridge(alpha=1) on standardised features shrinks the coefficients; for an exactly quadratic trend the error on the test part (extrapolation) is about 8%.

## Repository hygiene

- HYG-01 Generated files are committed: `sir/src/consts.mat`, `sir/src/results/*`. Add `.gitignore` or keep them only as reference output for regression tests. **Status: Open.**
- HYG-02 Large data file `covid_19_data.csv` (22 MB) and literature PDFs (~84 MB) in the repository. **Status: Open.**
- HYG-03 `parser.m` and `README.md` are empty, `lit/README.asv` (MATLAB autosave) is committed, changelog entry `[2026-11]` is empty. **Status: Open.**
