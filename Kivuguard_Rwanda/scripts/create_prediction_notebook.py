import json
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parents[1]

notebook_dir = BASE_DIR / "notebooks"
notebook_dir.mkdir(exist_ok=True)

def markdown(content):
    return {
        "cell_type": "markdown",
        "metadata": {},
        "source": content.splitlines(keepends=True)
    }

def code(content):
    return {
        "cell_type": "code",
        "metadata": {},
        "execution_count": None,
        "outputs": [],
        "source": content.splitlines(keepends=True)
    }

notebook = {
    "cells": [
        markdown(
            "# KivuGuard Rwanda\n"
            "## Weather Predictive Analytics\n"
            "**Student:** Pacifique Iradukunda\n\n"
            "**Student ID:** 29752\n\n"
            "Comparison of Moving Average and Random Forest."
        ),

        markdown(
            "## 1. Dataset and Methodology\n"
            "- Source: Open-Meteo historical weather\n"
            "- Historical records: 263,040\n"
            "- Training records: 219,120\n"
            "- Testing records: 43,800\n"
            "- Training period: 2020–2024\n"
            "- Testing period: 2025\n"
            "- Target: Hourly wind gusts (km/h)\n"
            "- Features: Historical lags, hour and month\n"
            "- Rubavu and Rutsiro share an ERA5 grid point."
        ),

        code(
            "import pandas as pd\n"
            "import matplotlib.pyplot as plt\n"
            "from pathlib import Path\n"
            "from IPython.display import display, Image\n\n"
            "base = Path.cwd()\n"
            "if base.name == 'notebooks':\n"
            "    base = base.parent\n"
            "path = base / 'data' / 'predictions'\n"
            "results = pd.read_csv(path / 'model_evaluation.csv')\n"
            "display(results)"
        ),

        markdown("## 2. Model Performance Comparison"),

        code(
            "results.set_index('model')[['mae', 'rmse']].plot(kind='bar')\n"
            "plt.title('Prediction Model Comparison')\n"
            "plt.ylabel('Error (km/h)')\n"
            "plt.xticks(rotation=0)\n"
            "plt.tight_layout()\n"
            "plt.show()"
        ),

        markdown("## 3. Actual versus Predicted Wind Gusts"),

        code(
            "display(Image(filename=str(path / 'prediction_comparison.png')))"
        ),

        markdown("## 4. Best Performing Model"),

        code(
            "best = results.sort_values('rmse').iloc[0]\n"
            "print('Best model:', best['model'])\n"
            "print('MAE:', round(best['mae'], 4))\n"
            "print('RMSE:', round(best['rmse'], 4))\n"
            "print('R-squared:', round(best['r_squared'], 4))"
        ),

        markdown(
            "## 5. Conclusion\n"
            "Random Forest performed better than Moving Average.\n\n"
            "- Random Forest MAE: 1.7563 km/h\n"
            "- Random Forest RMSE: 2.5646 km/h\n"
            "- Random Forest R-squared: 0.8398\n"
            "- Total stored predictions: 87,600\n\n"
            "These are historical one-hour-ahead evaluations, "
            "not operational safety forecasts. "
            "The results must not be used to authorize fishing trips."
        )
    ],

    "metadata": {
        "kernelspec": {
            "display_name": "Python 3",
            "language": "python",
            "name": "python3"
        },
        "language_info": {
            "name": "python"
        }
    },

    "nbformat": 4,
    "nbformat_minor": 4
}

output = notebook_dir / "weather_prediction.ipynb"

with open(output, "w", encoding="utf-8") as file:
    json.dump(notebook, file, indent=2)

print("Notebook created successfully")
print(output)