import os

# make sure the folders exist before anything tries to write into them
os.makedirs("data/raw", exist_ok=True)
os.makedirs("data/processed", exist_ok=True)

from src.data_generator import run_data_generation
from src.data_cleaner import run_data_cleaning
from src.oee_calculator import run_oee_analysis
from src.db_loader import load_all_tables, run_analytics_queries, export_query_results
from src.dashboard_exporter import run_dashboard_export

# this file just runs the whole pipeline start to finish, one step at a time

print("Phase 1: generating fake production data")
datasets = run_data_generation(save_dir="data/raw")

print("Phase 2: cleaning data and running OEE analysis")
cleaned_data = run_data_cleaning(
    data_dir="data/raw",
    save_dir="data/processed"
)
oee_results = run_oee_analysis(
    cleaned_data,
    save_dir="data/processed"
)

print("Phase 3: loading into postgres and running sql queries")
load_all_tables(cleaned_data)
query_results = run_analytics_queries()
export_query_results(query_results, save_dir="data/processed")

print("Phase 4: exporting csv files for the power bi dashboard")
run_dashboard_export(cleaned_data, save_dir="data/processed")

print("Pipeline finished.")
