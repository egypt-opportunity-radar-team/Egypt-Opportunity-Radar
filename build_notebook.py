"""Validate that the final notebooks are present."""
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
python_notebook = BASE_DIR / "notebooks" / "egypt_opportunity_radar_notebook_v2.ipynb"
sql_notebook = BASE_DIR / "notebooks" / "Egypt_Opportunity_Radar_SQL_Analysis.ipynb"

for notebook in (python_notebook, sql_notebook):
    if not notebook.exists():
        raise FileNotFoundError(f"Required notebook is missing: {notebook.name}")

print("Both final notebooks are present; no files were overwritten.")
