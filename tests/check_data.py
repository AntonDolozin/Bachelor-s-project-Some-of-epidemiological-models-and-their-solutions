"""Data-driven checks for sir/src/main.m (does not need MATLAB).

It re-implements the data selection and initial conditions of main.m
(historical mode) and checks, for EVERY country and EVERY start date,
whether the values that main.m would pass to solveSIR are valid.

Run from the repository root:   python3 tests/check_data.py
"""
import argparse
import math
from pathlib import Path

import numpy as np
import pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument('--root', default=str(Path(__file__).resolve().parents[1]))
root = Path(ap.parse_args().root)
data = root / 'sir' / 'src' / 'data'
problems = 0


def report(ok, title, detail=''):
    global problems
    if not ok:
        problems += 1
    print(('PASS  ' if ok else 'FAIL  ') + title + (('\n        ' + detail) if detail and not ok else ''))


def contract(S0, I0):
    """Input contract of solveSIR for the initial conditions."""
    return (np.isfinite(S0) & np.isfinite(I0) & (S0 >= 0) & (S0 <= 1) & (I0 >= 0) & (I0 <= 1)
            & (S0 + I0 <= 1 + 1e-12))


# ------------------------------------------------------------------ COVID
print('=== COVID-19 ===')
gam = pd.read_csv(data / 'covid' / 'params.csv')
wk = pd.read_csv(data / 'covid' / 'paramsWeekly.csv')
cov = pd.read_csv(data / 'covid' / 'covid_19_data.csv')
cov = cov.rename(columns={'Country/Region': 'Country_Region'})

# names exactly as main.m (lines 74-97) leaves them
ren = {'Czechia': 'Czech Republic', 'Korea,_South': 'South Korea', 'United_Kingdom': 'UK',
       'Taiwan#': 'Taiwan', "Cote_d'Ivoire": 'Ivory Coast'}
weekly_names = {ren.get(n, n) for n in wk.Country.unique() if n != 'Western Sahara'}
gamma_names = {ren.get(n, n).replace('_', ' ') for n in gam.Country.unique() if n != 'Western Sahara'}
covid_names = set(cov.Country_Region.unique())

bad_gamma = sorted(n for n in weekly_names if n not in gamma_names)
report(not bad_gamma,
       'country list offered to the user exists in params.csv (gamma/beta table)',
       f'{len(bad_gamma)} names pass the "valid country" check but have no gamma/beta row, e.g. {bad_gamma[:6]}')
bad_cov = sorted(n for n in weekly_names & gamma_names if n not in covid_names)
report(not bad_cov, 'country list exists in covid_19_data.csv',
       f'{len(bad_cov)} names have no observations: {bad_cov[:8]}')
typed = sorted(n for n in gamma_names & covid_names if n not in weekly_names)
report(not typed, 'names a user would naturally type (with spaces) are accepted',
       f'{len(typed)} valid countries are rejected by the assert, e.g. {typed[:6]}')

# beta, gamma, population per country (main.m: row of the most populated province)
usable = sorted(gamma_names & covid_names)
g2 = gam.copy()
g2['Country'] = g2.Country.map(lambda n: ren.get(n, n).replace('_', ' '))
rows = []
for c in usable:
    sub = g2[g2.Country == c]
    best = sub.loc[sub.TotalPopulation.idxmax()]
    rows.append((c, best.RecentBeta, best.Gamma, sub.TotalPopulation.sum(), len(sub)))
par = pd.DataFrame(rows, columns=['Country', 'beta', 'gamma', 'N', 'rows'])
badbg = par[~((par.beta > 0) & (par.beta < 1) & (par.gamma > 0) & (par.gamma < 1))]
report(badbg.empty, 'beta and gamma of every country are strictly inside (0,1) (solveSIR contract)',
       f'{len(badbg)} countries: {badbg.Country.tolist()[:8]}')
report(par.N.notna().all() & (par.N > 0).all(), 'population N is a positive number for every country')

# initial conditions for every country and every start date
agg = cov.groupby(['Country_Region', 'ObservationDate'])[['Confirmed', 'Deaths', 'Recovered']].sum().reset_index()
total = 0
bad = []
for _, p in par.iterrows():
    d = agg[agg.Country_Region == p.Country]
    R0 = (d.Deaths.values + d.Recovered.values) / p.N
    I0 = d.Confirmed.values / p.N - R0
    S0 = 1 - I0 - R0
    ok = contract(S0, I0)
    total += len(ok)
    if not ok.all():
        bad.append((p.Country, int((~ok).sum()), float(np.nanmin(S0)), float(np.nanmin(I0))))
report(not bad, f'COVID initial conditions valid for all {total} (country, date) pairs',
       f'{len(bad)} countries have invalid S0/I0 for some dates (count, min S0, min I0): '
       + str([(c, n, round(s, 3), round(i, 4)) for c, n, s, i in sorted(bad, key=lambda x: -x[1])[:5]]))

# ------------------------------------------------------------------ SARS
print('\n=== SARS ===')
sars = pd.read_csv(data / 'sars' / 'sars_2003_complete_dataset_clean.csv')
sars.columns = ['Date', 'Country', 'Cases', 'Deaths', 'Recovered']
pop = pd.read_csv(data / 'population' / 'pop.csv', skiprows=4)
popn = pop.set_index(pop.columns[0])[pop.columns[43]]   # column 48 in MATLAB = year 2003
missing = sorted(set(sars.Country) - set(popn.index))
report(not missing, 'every SARS country has a population in pop.csv', f'missing: {missing}')
badp = sorted(c for c in set(sars.Country) & set(popn.index) if not (popn[c] > 0))
report(not badp, 'population is a positive number for every SARS country', f'bad: {badp}')
tot = 0
badc = []
for c in sorted(set(sars.Country) & set(popn.index)):
    d = sars[sars.Country == c].sort_values('Date')
    N = float(popn[c])
    R0 = (d.Recovered.values + d.Deaths.values) / N
    S0 = (N - d.Cases.values) / N
    I0 = d.Cases.values / N - R0
    ok = contract(S0, I0)
    tot += len(ok)
    if not ok.all():
        badc.append((c, int((~ok).sum())))
report(not badc, f'SARS initial conditions valid for all {tot} (country, date) pairs', f'{badc}')
dates_unique = sars.groupby('Country').apply(lambda d: d.Date.is_unique, include_groups=False)
report(bool(dates_unique.all()), 'SARS: one row per (country, date)',
       f'duplicated dates in: {dates_unique[~dates_unique].index.tolist()}')

# ------------------------------------------------------------------ Ebola
print('\n=== Ebola ===')
eb = pd.read_csv(data / 'ebola' / 'ebola_2014_2016_clean.csv')
eb.columns = ['Country', 'Date', 'Cases', 'Deaths']
eb['Date'] = pd.to_datetime(eb.Date)
GAMMA = {'Liberia': 0.13, 'Guinea': 0.14, 'Sierra Leone': 0.14}
NPOP = {'Liberia': 4.52e6, 'Guinea': 11.47e6, 'Sierra Leone': 7.14e6}
eb = eb[eb.Country.isin(GAMMA)]
dups = int(eb.duplicated(['Country', 'Date']).sum())
report(dups == 0, 'Ebola: one row per (country, date)', f'{dups} (country, date) pairs appear twice (BUG-05)')
for c in GAMMA:
    d = eb[eb.Country == c]
    dates = sorted(d.Date.unique())
    N, rg = NPOP[c], math.ceil(1 / GAMMA[c])
    flat = neg = noprev = 0
    for k, sd in enumerate(dates, start=1):
        cases = d[d.Date == sd].Cases.sum()
        if k <= rg:
            R0 = d[d.Date == sd].Deaths.sum() / N
        else:
            prev = sd - pd.Timedelta(days=rg)
            has = (d.Date == prev).any()
            noprev += (not has)
            R0 = (cases - d[d.Date == prev].Cases.sum()) / N
        I0 = cases / N - R0
        flat += abs(I0) < 1e-12
        neg += I0 < -1e-12
    report(flat == 0 and neg == 0 and noprev == 0,
           f'Ebola {c}: I0 > 0 for every start date ({len(dates)} dates)',
           f'I0 = 0 for {flat} start dates, I0 < 0 for {neg}; the date "start - {rg} days" does not exist in the data for {noprev} start dates')

print(f'\n{problems} check(s) failed')
raise SystemExit(1 if problems else 0)
