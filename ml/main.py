import json

import numpy as np

import pandas as pd
from matplotlib import pyplot as plt
from sklearn.linear_model import Ridge
from sklearn.metrics import mean_squared_error, mean_absolute_error
from sklearn.preprocessing import PolynomialFeatures, StandardScaler
from sklearn.pipeline import make_pipeline

from aggregator import Aggregator
from constants import TRAIN_SPLIT_VAL
from mixins.plot import PlotMixin
from regressor import BaseRegressor
from pathlib import Path


class CovidRegressor(BaseRegressor, PlotMixin):
    def __init__(self, data, forecast_horizon=30, long_term=False):
        self.data = data
        super().__init__("covid")
        self.forecast_horizon = forecast_horizon
        self.long_term = long_term

    def _aggregate_country_data(self, country):

        country_data = self.data[
            self.data['Country/Region'] == country
            ].copy()

        if country_data.empty:
            raise ValueError(f"No data available for {country}")

        country_data['ObservationDate'] = pd.to_datetime(
            country_data['ObservationDate']
        )

        daily_data = (
            country_data
            .groupby('ObservationDate')[
                ['Confirmed', 'Deaths', 'Recovered']
            ]
            .sum()
            .sort_index()
        )

        daily_data['Infected'] = (
                daily_data['Confirmed']
                - daily_data['Deaths']
                - daily_data['Recovered']
        )

        daily_data['Removed'] = (
                daily_data['Deaths'] + daily_data['Recovered']
        )

        return daily_data
    def _save_predictions(
            self,
            daily_data,
            split,
            all_predictions,
            test_predictions,
            future_dates,
            future_predictions,
            country,
            target
    ):

        output_dir = Path("results/covid")
        output_dir.mkdir(parents=True, exist_ok=True)

        historical = pd.DataFrame({
            'ObservationDate': daily_data.index,
            'Actual': daily_data[target].values,
            'Predicted': all_predictions,
            'Dataset': [
                'Training' if i < split else 'Testing'
                for i in range(len(daily_data))
            ]
        })


        future = pd.DataFrame({
            'ObservationDate': future_dates,
            'Actual': None,
            'Predicted': future_predictions,
            'Dataset': 'Forecast'
        })

        predictions = pd.concat(
            [historical, future],
            ignore_index=True
        )

        predictions['ObservationDate'] = (
            pd.to_datetime(predictions['ObservationDate'])
            .dt.strftime('%Y-%m-%d')
        )
        temp = country[0].upper()
        country = temp + country[1:]

        filename = f"{country}_{target.lower()}_predictions.json"

        predictions.to_json(
            output_dir / filename,
            orient='records',
            indent=2
        )

    def _save_aggregation(self, daily_data, country):

        output_dir = Path("results/covid")
        output_dir.mkdir(parents=True, exist_ok=True)
        country = country.lower()
        temp = country[0].upper()
        country = temp + country[1:]

        filename = f"{country}_aggregation.json"

        export_data =daily_data.copy()
        export_data.index.name = 'ObservationDate'
        export_data = export_data.reset_index()
        export_data['ObservationDate'] = (
            export_data['ObservationDate'].dt.strftime('%Y-%m-%d')
        )

        export_data.to_json(
            output_dir / filename,
            orient='records',
            date_format='iso',
            indent=2)

    def plot_real_data(self, country):
        daily_data = self._aggregate_country_data(country)
        self._save_aggregation(daily_data, country)
        fig, (ax1, ax2, ax3) = plt.subplots(1, 3, figsize=(17, 7))
        daily_data['Confirmed'].plot(ax=ax3, color='blue')
        ax3.set_title('Confirmed Cases COVID-19: {}'.format(country))
        ax3.set_ylabel('Confirmed Cases')
        ax3.set_xlabel('Date')
        daily_data['Infected'].plot(ax=ax1, color='red')
        ax1.set_title('Currently infected COVID-19: {}'.format(country))
        ax1.set_ylabel('Infected')
        ax1.set_xlabel('Date')
        daily_data['Removed'].plot(ax=ax2, color='green')
        ax2.set_title('Removed COVID-19: {}'.format(country))
        ax2.set_ylabel('Removed')
        ax2.set_xlabel('Date')

        plt.tight_layout()
        plt.show()

    def regression(self, data=None, country=None,
                       target='Infected', degree=2,
                       forecast_horizon=None):

            if self.long_term:
                raise NotImplementedError(
                    "Logistic regression not implemented"
                )

            if country is None:
                raise ValueError("Country must be specified")

            if forecast_horizon is None:
                forecast_horizon = self.forecast_horizon

            daily_data = self._aggregate_country_data(country)

            self._save_aggregation(daily_data, country)

            if target not in daily_data.columns:
                raise ValueError("Target not in daily data")

            X = (
                    daily_data.index - daily_data.index[0]
            ).days.to_numpy().reshape(-1, 1)

            y = daily_data[target].values

            split = int(len(X) * TRAIN_SPLIT_VAL)

            if split < 2 or split >= len(X):
                raise ValueError("Not enough observations")

            X_train, X_test = X[:split], X[split:]
            y_train, y_test = y[:split], y[split:]

            model = make_pipeline(
                PolynomialFeatures(
                    degree=degree,
                    include_bias=False
                ),
                StandardScaler(),
                Ridge(alpha=1.0)
            )

            model.fit(X_train, y_train)

            predictions = model.predict(X_test)

            rmse = np.sqrt(
                mean_squared_error(y_test, predictions)
            )

            mae = mean_absolute_error(y_test, predictions)

            params = {
                'Country': country,
                'Variable': target,
                'Polynomial Degree': degree,
                'RMSE': float(rmse),
                'MAE': float(mae)
            }

            output_dir = Path("results/covid")
            output_dir.mkdir(parents=True, exist_ok=True)

            with open(output_dir / "params.json", "w") as json_file:
                json.dump(params, json_file, indent=4)

            all_predictions = model.predict(X)

            last_day = X[-1, 0]

            future_X = np.arange(
                last_day + 1,
                last_day + forecast_horizon + 1
            ).reshape(-1, 1)

            future_predictions = model.predict(future_X)

            future_dates = pd.date_range(
                start=daily_data.index[-1] + pd.Timedelta(days=1),
                periods=forecast_horizon
            )
            self._save_predictions(
                daily_data=daily_data,
                split=split,
                all_predictions=all_predictions,
                test_predictions=predictions,
                future_dates=future_dates,
                future_predictions=future_predictions,
                country=country,
                target=target
            )

            fig, ax = plt.subplots(figsize=(13, 7))

            ax.plot(
                daily_data.index,
                y,
                label='Actual data',
                color='blue'
            )

            ax.plot(
                daily_data.index,
                all_predictions,
                label='Polynomial regression',
                color='red'
            )

            ax.axvline(
                daily_data.index[split],
                linestyle='--',
                color='gray',
                label='Train/test boundary'
            )

            ax.plot(
                future_dates,
                future_predictions,
                linestyle='--',
                color='green',
                label='Forecast'
            )

            ax.set_title(f'{target} COVID-19 regression: {country}')
            ax.set_xlabel('Date')
            ax.set_ylabel('Number of persons')
            ax.legend()
            ax.grid(True)

            plt.xticks(rotation=45)
            plt.tight_layout()
            plt.show()

            return model, daily_data, params

def main():
 aggregator = Aggregator()
 data = pd.read_csv("covid_19_data.csv")
 aggregator.register(CovidRegressor(data))
 covid_reg  = aggregator.get("covid")
 covid_reg.regression(covid_reg.data, country='Japan', target='Removed')

main()






