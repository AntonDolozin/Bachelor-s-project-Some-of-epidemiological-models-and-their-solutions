# Manual test protocol for MATLAB (issues #2 and #3)

What cannot be automated: `sir/src/main.m` asks for input and draws figures.
Everything else is automated (`run_tests`, `python3 tests/check_data.py`, `python3 -m pytest tests/ml`).

How to run: in MATLAB `cd sir/src`, then run `main`. The prompts come in this order:
infection -> `yes`/`no` (historical) -> country -> time span -> (only for `no`) beta, gamma, I0, S0.
After every run you can type checks in the Command Window (the variables stay in the workspace).
Fill in the last column: PASS / FAIL + one line (error text, line number, screenshot name).

## Part A. Are the fixes sufficient (issue #2: BUG-01, 02, 03, 04, 06)

| # | Inputs (in order) | Expected | Result |
|---|---|---|---|
| A0 | `covid`, `yes`, `Japan`, `100,300` | Runs without error. If it stops at line ~74 or ~85 (`covid_data.Country(...)`, `Taiwan#`) -> BUG-09 confirmed | |
| A1 (BUG-01) | same as A0, then type `max(abs(days(forecast_date - forecast_date(1)) - (t - t(1))))` | about 0 (dates agree with t) | |
| A2 (BUG-02) | same as A0, then `[I0 R0 S0 S0+I0+R0]` and `(sum(covid_data.Confirmed(covid_data.ObservationDate==starting_date)) - sum(covid_data.Deaths(covid_data.ObservationDate==starting_date)) - sum(covid_data.Recovered(covid_data.ObservationDate==starting_date)))/N` | `I0 >= 0`, sum = 1, the second value equals `I0` | |
| A3 (BUG-03) | `covid`, `yes`, `China`, `100,300`, then `isscalar(beta_used) && isscalar(gamma_used) && isscalar(N)` | 1 (true), no crash. Note which province gives beta and gamma (BUG-10) | |
| A4 (BUG-03) | repeat A3 for `France`, `UK`, `Netherlands`, `Australia`, `Denmark` | no crash | |
| A5 (BUG-04) | repeat A0 with country `Costa_Rica` | Expected by code reading: passes the assert, then fails (no gamma/beta row) -> FAIL | |
| A6 (BUG-04) | repeat A0 with `Costa Rica` | Expected by code reading: "Enter a valid country." -> FAIL | |
| A7 (BUG-04) | repeat A0 with `Czech Republic`, `Czechia`, `South Korea`, `Taiwan`, `Ivory Coast`, `Western Sahara`, `US` | note which are accepted and which run to the end | |
| A8 (BUG-11) | `covid`, `yes`, `Botswana`, `100,300` and `Papua New Guinea` | Expected: error from solveSIR (gamma = 1 / beta > 1) | |
| A9 (BUG-06) | `sars`, `yes`, `Canada`, `10,80`, then `max(R_real)` and `max(I_real)` | `R_real` is not 0; `I_real + R_real` equals cumulative cases / N | |
| A10 (BUG-06) | `ebola`, `yes`, `Liberia`, `20,200`, then `max(I_real)` | positive, small (about 1e-3) | |
| A11 (BUG-08) | `ebola`, `yes`, `Liberia`, `50,300`, then `max(I) > I0` | Expected by data analysis: I0 = 0 and a flat line -> FAIL | |
| A12 (BUG-13) | `sars`, `yes`, `Taiwan, China` and `Republic of Korea` | Expected: error (no population) | |
| A13 (LEG-02) | any run, time span typed as `100 300` | Expected: error `Index exceeds ...` (still not fixed in SIR) | |
| A14 (EXT-01) | any run, time span `0,300`, then `1.5,300`, then `99999,100000` | `0` should be rejected (not a valid index), `1.5` and `99999` rejected with a message | |

When all lines are filled: BUG-01, 02, 03, 06 can be set to Fixed in `BUGS.md` (only if A1, A2, A3/A4, A9/A10 pass).

## Part B. Phase portrait (issue #3)

Look at the figure "Phase potrait" (two plots) and "Model and real data". For every run check:

1. top plot: grey direction field only inside the triangle S + I <= 1, no arrows outside;
2. purple curve starts at the green circle (S0, I0) and ends at the red circle; it never leaves the triangle;
3. dotted magenta vertical line at S = gamma/beta: visible when beta > gamma, outside the axes (not visible) when beta < gamma, and no error;
4. legend has 5 entries and each one matches its object;
5. bottom plot: one coloured curve for every pair (S0, I0) from `consts.m` with S0 + I0 <= 1, black dot at each start;
6. title shows the right S0, I0, beta, gamma;
7. the figure does not freeze and no warning appears in the Command Window.

| # | Inputs (in order) | What is special | Result |
|---|---|---|---|
| B1 | `sars`, `no`, `Canada`, `0,200`, `0.5`, `0.2`, `0.01`, `0.99` | classic epidemic (R0 = 2.5); I peaks where S = 0.4 | |
| B2 | same, beta `0.2`, gamma `0.5` | R0 < 1, I only falls; threshold line outside the axes | |
| B3 | same, beta `0.3`, gamma `0.3` | R0 = 1, very slow decay | |
| B4 | same, beta `0.9`, gamma `0.1`, I0 `0.001`, S0 `0.999` | strong epidemic | |
| B5 | same, beta `0.99`, gamma `0.99` | maximal allowed values | |
| B6 | same, time `0,1` | very short span: the red marker is not an equilibrium (PHASE-01) | |
| B7 | same as B1, but I0 `0.6`, S0 `0.6` | S0 + I0 > 1 -> clear error message from solveSIR | |
| B8 | same as B1, but I0 `1`, S0 `0.5` | error (S0 + I0 > 1) | |
| B9 | same as B1, but I0 `0.01`, S0 `1` | S0 + I0 > 1 by 0.01 -> error | |
| B10 | same as B1, but I0 `0.01`, S0 `0.5` | R0 = 0.49 at the start (many recovered) | |
| B11 | `covid`, `yes`, `Japan`, `100,300` | historical beta, gamma are small; title formatting (PHASE-02) | |
| B12 | `ebola`, `yes`, `Sierra Leone`, `30,300` | historical mode, beta 0.325 | |
| B13 | `sars`, `yes`, `Canada`, `10,80` | historical mode | |
| B14 | `covid`, `no`, `Japan`, `0.5,100`, `0.5`, `0.2`, `0.01`, `0.99` | PHASE-03: fractional start in a non-historical run | |

Automated part (already passes, 20 tests): the same S0, I0 pairs as in `consts.m` for five (beta, gamma) pairs.
