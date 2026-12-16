"""Automated tests for the COVID-19 regressor (ml/main.py, ml/aggregator.py, ml/regressor.py).

Run from the repository root:
    pip install pytest scikit-learn pandas numpy matplotlib
    python3 -m pytest tests/ml -v

Notes
- Known defects are marked with xfail(strict=True): the suite stays green, but the
  test turns into an error as soon as the defect is fixed (then remove the mark).
- ml/main.py calls main() at import time (ML-01), so it is imported inside a
  temporary working directory with a non-interactive matplotlib backend.
"""
import importlib.util
import json
import os
import sys
from pathlib import Path

import matplotlib
matplotlib.use('Agg')
import numpy as np
import pandas as pd
import pytest

ML_DIR = Path(__file__).resolve().parents[2] / 'ml'
sys.path.insert(0, str(ML_DIR))

from aggregator import Aggregator          # noqa: E402
from regressor import BaseRegressor        # noqa: E402


# ----------------------------------------------------------------- fixtures
@pytest.fixture(scope='module')
def covid_module(tmp_path_factory):
    """Imports ml/main.py (which runs main() on import) in a temporary directory."""
    work = tmp_path_factory.mktemp('mlwork')
    csv = ML_DIR / 'covid_19_data.csv'
    (work / 'covid_19_data.csv').symlink_to(csv)
    old = Path.cwd()
    os.chdir(work)
    try:
        spec = importlib.util.spec_from_file_location('covid_main', ML_DIR / 'main.py')
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
    finally:
        os.chdir(old)
    mod.workdir = work
    return mod


def make_data(n_days=100, country='Testland', infected=None):
    """Synthetic data in the format of covid_19_data.csv, two provinces per day."""
    t = np.arange(n_days)
    inf = np.asarray(infected if infected is not None else 100 + 5 * t + 0.5 * t ** 2, dtype=float)
    dead = np.round(0.02 * inf)
    rec = np.round(0.30 * inf)
    confirmed = inf + dead + rec
    dates = pd.date_range('2020-03-01', periods=n_days).strftime('%m/%d/%Y')
    rows = []
    for p, share in (('A', 0.6), ('B', 0.4)):
        rows.append(pd.DataFrame({
            'SNo': 0, 'ObservationDate': dates, 'Province/State': p, 'Country/Region': country,
            'Last Update': '', 'Confirmed': confirmed * share, 'Deaths': dead * share,
            'Recovered': rec * share}))
    other = rows[0].copy()
    other['Country/Region'] = 'Otherland'
    other['Confirmed'] = 1.0
    return pd.concat(rows + [other], ignore_index=True)


@pytest.fixture
def reg(covid_module, tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)          # results/covid is written relative to cwd
    return covid_module.CovidRegressor(make_data())


# ------------------------------------------------------------- Aggregator
class Dummy(BaseRegressor):
    def regression(self, data, country):
        return 'ok'


def test_aggregator_register_and_get():
    a = Aggregator()
    d = Dummy('x')
    a.register(d)
    assert a.get('x') is d


def test_aggregator_get_unknown_returns_none():
    assert Aggregator().get('nope') is None


def test_aggregator_rejects_duplicate_alias():
    a = Aggregator()
    a.register(Dummy('x'))
    with pytest.raises(ValueError):
        a.register(Dummy('x'))


def test_aggregator_iterates_registered_regressors():
    a = Aggregator()
    items = [Dummy('a'), Dummy('b')]
    for i in items:
        a.register(i)
    assert list(a) == items


@pytest.mark.xfail(strict=True, reason='ML-03: Aggregator is its own iterator and is not reset, second loop is empty')
def test_aggregator_can_be_iterated_twice():
    a = Aggregator()
    a.register(Dummy('a'))
    assert list(a) == list(a)


def test_base_regressor_is_abstract():
    with pytest.raises(NotImplementedError):
        BaseRegressor('x').regression(None, 'x')


# ------------------------------------------------------------ aggregation
def test_aggregation_sums_provinces_and_computes_columns(reg):
    d = reg._aggregate_country_data('Testland')
    assert len(d) == 100
    assert d.index.is_monotonic_increasing
    assert np.allclose(d['Infected'], d['Confirmed'] - d['Deaths'] - d['Recovered'])
    assert np.allclose(d['Removed'], d['Deaths'] + d['Recovered'])
    assert np.isclose(d['Infected'].iloc[0], 100)          # 100 + 5*0 + 0.5*0


def test_aggregation_ignores_other_countries(reg):
    assert reg._aggregate_country_data('Testland')['Confirmed'].max() > 100


def test_aggregation_unknown_country(reg):
    with pytest.raises(ValueError):
        reg._aggregate_country_data('Atlantis')


# -------------------------------------------------------------- regression
def test_regression_returns_model_data_and_params(reg):
    model, daily, params = reg.regression(country='Testland')
    assert set(params) == {'Country', 'Variable', 'Polynomial Degree', 'RMSE', 'MAE'}
    assert params['Country'] == 'Testland' and params['Variable'] == 'Infected'
    assert params['Polynomial Degree'] == 2
    assert params['RMSE'] >= 0 and 0 <= params['MAE'] <= params['RMSE'] + 1e-9
    assert len(daily) == 100


def test_regression_fits_quadratic_trend(reg):
    # RMSE is measured on the last 30% of the days (extrapolation). Ridge(alpha=1) on
    # standardised features shrinks the coefficients, so even an exact quadratic trend
    # gives about 8% error; the limit 15% only detects a broken fit.
    _, daily, params = reg.regression(country='Testland', degree=2)
    assert params['RMSE'] / daily['Infected'].mean() < 0.15


def test_regression_degree_one_fits_linear_data(covid_module, tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    r = covid_module.CovidRegressor(make_data(infected=100 + 10 * np.arange(100)))
    _, daily, params = r.regression(country='Testland', degree=1)
    assert params['RMSE'] / daily['Infected'].mean() < 0.03


def test_regression_writes_json_files(reg, tmp_path):
    reg.regression(country='Testland')
    out = tmp_path / 'results' / 'covid'
    pred = json.loads((out / 'Testland_infected_predictions.json').read_text())
    agg = json.loads((out / 'Testland_aggregation.json').read_text())
    assert (out / 'params.json').exists()
    sets = [r['Dataset'] for r in pred]
    assert sets.count('Training') == 70 and sets.count('Testing') == 30     # split 0.7
    assert sets.count('Forecast') == 30                                      # default horizon
    assert len(agg) == 100 and {'Confirmed', 'Deaths', 'Recovered', 'Infected', 'Removed'} <= set(agg[0])


def test_forecast_horizon_argument_and_dates(reg, tmp_path):
    reg.regression(country='Testland', forecast_horizon=7)
    pred = json.loads((tmp_path / 'results' / 'covid' / 'Testland_infected_predictions.json').read_text())
    fc = [r for r in pred if r['Dataset'] == 'Forecast']
    assert len(fc) == 7
    last_real = pd.Timestamp('2020-03-01') + pd.Timedelta(days=99)
    assert fc[0]['ObservationDate'] == (last_real + pd.Timedelta(days=1)).strftime('%Y-%m-%d')
    assert fc[-1]['ObservationDate'] == (last_real + pd.Timedelta(days=7)).strftime('%Y-%m-%d')


def test_target_removed_gets_its_own_file(reg, tmp_path):
    reg.regression(country='Testland', target='Removed')
    assert (tmp_path / 'results' / 'covid' / 'Testland_removed_predictions.json').exists()


@pytest.mark.parametrize('kwargs', [
    dict(country=None),
    dict(country='Atlantis'),
    dict(country='Testland', target='Nonsense'),
])
def test_regression_invalid_input(reg, kwargs):
    with pytest.raises(ValueError):
        reg.regression(**kwargs)


def test_regression_too_few_observations(covid_module, tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    r = covid_module.CovidRegressor(make_data(n_days=2))
    with pytest.raises(ValueError):
        r.regression(country='Testland')


def test_long_term_mode_not_implemented(covid_module, tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    r = covid_module.CovidRegressor(make_data(), long_term=True)
    with pytest.raises(NotImplementedError):
        r.regression(country='Testland')


@pytest.mark.xfail(strict=True, reason='ML-04: polynomial extrapolation can forecast a negative number of people')
def test_forecast_is_never_negative(covid_module, tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    t = np.arange(100)
    r = covid_module.CovidRegressor(make_data(infected=np.maximum(5000 - 0.4 * t ** 2, 0) + 10))
    r.regression(country='Testland', degree=2, forecast_horizon=60)
    pred = json.loads((tmp_path / 'results' / 'covid' / 'Testland_infected_predictions.json').read_text())
    assert min(r_['Predicted'] for r_ in pred if r_['Dataset'] == 'Forecast') >= 0


@pytest.mark.parametrize('degree', [0, -1])
def test_invalid_degree_is_rejected_with_value_error(reg, degree):
    with pytest.raises(ValueError, match='degree'):
        reg.regression(country='Testland', degree=degree)


# ----------------------------------------------------------- real dataset
def test_main_ran_on_import_and_produced_japan_file(covid_module):
    f = covid_module.workdir / 'results' / 'covid' / 'Japan_removed_predictions.json'
    assert f.exists()
    rows = json.loads(f.read_text())
    assert {r['Dataset'] for r in rows} == {'Training', 'Testing', 'Forecast'}


def test_real_data_provinces_are_summed_per_day(covid_module):
    r = covid_module.CovidRegressor(pd.read_csv(ML_DIR / 'covid_19_data.csv'))
    d = r._aggregate_country_data('Mainland China')
    assert d.index.is_unique and d.index.is_monotonic_increasing
    assert d['Confirmed'].iloc[-1] > 50000


@pytest.mark.xfail(strict=True, reason='ML-06: the data contain days where Deaths + Recovered > Confirmed, so Infected is negative')
def test_real_data_infected_is_never_negative(covid_module):
    r = covid_module.CovidRegressor(pd.read_csv(ML_DIR / 'covid_19_data.csv'))
    countries = ['Peru', 'Luxembourg', 'El Salvador']
    assert all((r._aggregate_country_data(c)['Infected'] >= 0).all() for c in countries)
