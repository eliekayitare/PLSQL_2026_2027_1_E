"""Step 6C: prepare private survey CSV for Oracle staging.
Run from the project folder or from scripts/. No survey cleaning is done here.
"""
from pathlib import Path
import hashlib
import pandas as pd

# Locate the project data folder relative to this script.
project = Path(__file__).resolve().parent.parent
folder = project / 'data'


def read_survey(filename, prefix, district, identifier, gender):
    # Find the Stata file even if the ZIP contains nested folders.
    files = list((folder / 'nisr').rglob(filename))
    if len(files) != 1:
        raise ValueError(f'Expected exactly one {filename}, found {len(files)}')

    columns = [identifier, prefix + '012', prefix + '005',
               prefix + '024', district, prefix + '025', prefix + '106',
               prefix + '485a', prefix + '485b', prefix + '021', prefix + '022']
    data = pd.read_stata(files[0], columns=columns, convert_categoricals=False)
    data.columns = ['source_key', 'age', 'survey_weight', 'province_id',
                    'district_id', 'residence_code', 'education_code',
                    'drinking_frequency', 'drinking_quantity', 'cluster_id', 'stratum_id']

    # Pseudonymize respondent keys; retain duplicates for Oracle to detect.
    # Missing identifiers stay missing. Gender is included in the key namespace.
    def private_key(value):
        if pd.isna(value) or not str(value).strip():
            return None
        return hashlib.sha256((gender + ':' + str(value).strip()).encode('utf-8')).hexdigest()

    data['source_key'] = data['source_key'].apply(private_key)
    data.insert(0, 'gender', gender)
    print(f'{filename}: {len(data):,} rows')
    print('  Missing drinking frequency:', data['drinking_frequency'].isna().sum())
    print('  Missing drinking quantity:', data['drinking_quantity'].isna().sum())
    return data


women = read_survey('RWIR91FL.dta', 'v', 'sdistrict', 'caseid', 'F')
men = read_survey('RWMR91FL.dta', 'mv', 'smdistrict', 'mcaseid', 'M')
combined = pd.concat([women, men], ignore_index=True)
# Keep original numeric codes and raw weights; blank fields represent missing values.
# Integer-valued floats are exported without .0 for straightforward Oracle staging.
output = folder / 'rwanda_survey_raw.csv'
combined.to_csv(output, index=False, float_format='%.15g')
print('\nTotal CSV rows:', len(combined))
print('Columns:', len(combined.columns))
print('Saved:', output)
print('No rows removed. Keep this CSV private.')
