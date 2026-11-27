import os
import pandas as pd
from sqlalchemy import URL, create_engine, inspect


PASSWORD = os.getenv("MYSQL_PASSWORD")
if not PASSWORD:
    raise RuntimeError("Set the MYSQL_PASSWORD environment variable before running this script.")

EXISTING_DB = "healthcare_portfolio"
DATA_DIR = r"C:\Users\Khali\Downloads\MIMIC_dataset"

engine = create_engine(
    URL.create(
        "mysql+pymysql",
        username="root",
        password=PASSWORD,
        host="localhost",
        port=3306,
        database=EXISTING_DB,
    )
)
inspector = inspect(engine)


tables = ["patients", "admissions", "d_labitems", "labevents"]

for table in tables:
    if inspector.has_table(table):
        print(f"⏭️ Skipping '{table}': table already exists in '{EXISTING_DB}'.")
        continue

    csv_path = os.path.join(DATA_DIR, f"{table}.csv")
    gz_path = os.path.join(DATA_DIR, f"{table}.csv.gz")
    file_path = csv_path if os.path.exists(csv_path) else gz_path

    if not os.path.exists(file_path):
        print(f"⚠️ Skipping '{table}': file not found in {DATA_DIR}")
        continue

    print(f"🚀 Importing '{table}' from {os.path.basename(file_path)}...")

    # Stream in 50,000-row chunks to keep memory usage low
    for i, chunk in enumerate(
        pd.read_csv(file_path, chunksize=50000, low_memory=False)
    ):
        chunk = chunk.where(pd.notnull(chunk), None)
        write_mode = "replace" if i == 0 else "append"

        chunk.to_sql(
            name=table,
            con=engine,
            if_exists=write_mode,
            index=False,
            method="multi",
        )
        print(f"   ✓ Loaded {(i + 1) * len(chunk):,} rows into '{table}'...")

    print(f"✅ Finished importing '{table}'!\n")

print("🎉 Database sync complete.")
