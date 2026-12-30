
import json
from pathlib import Path

import pandas as pd


# roject directory
PROJECT_ROOT = Path(__file__).resolve().parent.parent

RAW_DIR = PROJECT_ROOT / "data" / "raw"


def inspect_file(filepath):

    # read JSON 
    with open(filepath, "r") as file:
        data = json.load(file)

    #convert to df
    df = pd.DataFrame(data)
    print("\n" + "=" * 70)
    print("FILE:", filepath.name)
    print("=" * 70)
    print("Number of rows:", len(df))
    print("Number of columns:", len(df.columns))

    print("\n--- COLUMN INFORMATION ---")

    summary = pd.DataFrame({
        "Data Type": df.dtypes.astype(str),
        "Missing Values": df.isnull().sum(),
        "Non-Null Values": df.notnull().sum()
    })

    print(summary.to_string())

    print("\n--- DUPLICATES ---")
    duplicate_df = df.astype(str)

    print(
        "Duplicate rows:",
        duplicate_df.duplicated().sum()
    )

    print("\n--- SAMPLE RECORD ---")

    if not df.empty:
        print(df.iloc[0].to_string())

    return df


def main():

    files = sorted(RAW_DIR.glob("*.json"))

    print("Number of JSON files:", len(files))

    total_records = 0

    for filepath in files:

        df = inspect_file(filepath)

        total_records += len(df)

    print("\n" + "=" * 70)
    print("TOTAL RECORDS:", total_records)
    print("=" * 70)


if __name__ == "__main__":
    main()
