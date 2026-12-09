# %% [markdown]
# # 4. Ask questions about approved Oracle views with Gemini
# 
# This notebook discovers views visible to the Oracle user, lets Gemini turn a natural-language question into a constrained query plan, builds a parameterized read-only aggregate query, and can ask Gemini to summarize the result.
# 
# ## Privacy and safety
# 
# - Review the view names and columns, then explicitly allow only safe aggregate views in `APPROVED_VIEWS`.
# - The generated query returns aggregates and group labels, never household/person-level records or identifier columns. Small groups below the threshold are suppressed.
# - The question and approved-view schema are sent to the Gemini API. Aggregate query results are sent to Gemini by default; set `GEMINI_SEND_AGGREGATES=false` to keep them local. Household-level rows are never sent.
# - Gemini Interactions use `store=False`. `GEMINI_API_KEY` is loaded from the project-root `.env` file and is never printed or placed in prompts. No model request runs until you execute the relevant cells.

# %%
# Oracle and Gemini credentials are loaded from the project-root .env below.
# The model defaults to Gemini 3.5 Flash-Lite, which has free-tier pricing.

# %%
import json
import os
import re
from decimal import Decimal, InvalidOperation
from pathlib import Path
import oracledb
import pandas as pd
from google import genai
from google.genai._interactions_errors import APIStatusError
from dotenv import load_dotenv

project_candidates = [Path.cwd(), *Path.cwd().parents]
PROJECT_ROOT = next((path for path in project_candidates if (path / 'csv').is_dir()), None)
if PROJECT_ROOT is None:
    raise FileNotFoundError('Could not find the project root (expected a csv folder).')
load_dotenv(PROJECT_ROOT / '.env', override=False)

ORACLE_DSN = os.getenv('ORACLE_DSN', 'localhost:1521/XEPDB1')
ORACLE_USER = os.getenv('ORACLE_USER', 'EICV7')
ORACLE_PASSWORD = os.getenv('ORACLE_PASSWORD')
GEMINI_API_KEY = os.getenv('GEMINI_API_KEY')
GEMINI_MODEL = os.getenv('GEMINI_MODEL', 'gemini-3.5-flash-lite')

SEND_AGGREGATES_TO_GEMINI = os.getenv('GEMINI_SEND_AGGREGATES', 'true').lower() == 'true'
MIN_GROUP_SIZE = 5

if not all([ORACLE_DSN, ORACLE_USER, ORACLE_PASSWORD]):
    raise RuntimeError('Set ORACLE_DSN, ORACLE_USER, and ORACLE_PASSWORD in the environment.')

if not GEMINI_API_KEY:
    raise RuntimeError('GEMINI_API_KEY is missing. Add it to the project-root .env file, then restart the kernel.')

gemini_client = genai.Client(api_key=GEMINI_API_KEY)

print('Configuration loaded. Secret values are not displayed.')

# %%
connection = oracledb.connect(user=ORACLE_USER, password=ORACLE_PASSWORD, dsn=ORACLE_DSN)
def query_dataframe(sql, connection):
    with connection.cursor() as cursor:
        cursor.execute(sql)
        columns = [description[0] for description in cursor.description]
        return pd.DataFrame(cursor.fetchall(), columns=columns)

identity = query_dataframe(
    "SELECT USER AS CONNECTED_USER, SYS_CONTEXT('USERENV', 'CON_NAME') AS PDB FROM DUAL",
    connection,
)
display(identity)

catalog_sql = '''
SELECT v.view_name, c.column_name, c.data_type
FROM user_views v
JOIN user_tab_columns c ON c.table_name = v.view_name
ORDER BY v.view_name, c.column_id
'''
view_columns = query_dataframe(catalog_sql, connection)
view_summary = (
    view_columns.groupby('VIEW_NAME', as_index=False)
    .agg(column_count=('COLUMN_NAME', 'count'), columns=('COLUMN_NAME', lambda values: ', '.join(values)))
)
display(view_summary)

# %%
# First run sql files/04_create_analysis_view.sql, then rerun the view-discovery cell.
# This allowlisted view excludes direct household/cluster identifiers and
# consumption amounts; the notebook query builder only permits aggregates.
APPROVED_VIEWS = ['EICV7_ANALYSIS_V']

IDENTIFIER_COLUMN = re.compile(r'(?:^|_)(?:HHID|PID|PERSON_ID|HOUSEHOLD_ID|NAME|PHONE|EMAIL|ADDRESS|SOURCE_ROW)(?:_|$)', re.IGNORECASE)
IDENTIFIER_TYPES = {'BLOB', 'CLOB', 'NCLOB', 'LONG', 'RAW', 'LONG RAW'}

catalog = {}
for view_name in APPROVED_VIEWS:
    rows = view_columns.loc[view_columns['VIEW_NAME'] == view_name.upper()]
    if rows.empty:
        raise ValueError(f'Approved view not visible to this Oracle user: {view_name}')
    safe_rows = rows.loc[
        ~rows['COLUMN_NAME'].str.upper().str.contains(IDENTIFIER_COLUMN)
        & ~rows['DATA_TYPE'].str.upper().isin(IDENTIFIER_TYPES)
    ]
    catalog[view_name.upper()] = {
        row.COLUMN_NAME.upper(): row.DATA_TYPE.upper()
        for row in safe_rows.itertuples(index=False)
    }

if not catalog:
    print('No approved views yet. Review view_summary and set APPROVED_VIEWS before using NLP.')
else:
    print('Approved views and safe columns:', catalog)

# %%
def gemini_chat(messages, json_output=False, response_schema=None):
    system_instruction = '\n\n'.join(
        str(message['content']) for message in messages if message.get('role') == 'system'
    )
    input_text = '\n\n'.join(
        f"{message.get('role', 'user').upper()}:\n{message['content']}"
        for message in messages if message.get('role') != 'system'
    )
    if not input_text:
        raise ValueError('Provide at least one non-system message for Gemini.')

    options = {
        'model': GEMINI_MODEL,
        'input': input_text,
        'store': False,
    }
    if system_instruction:
        options['system_instruction'] = system_instruction
    if json_output:
        if response_schema is None:
            raise ValueError('A response schema is required for JSON output.')
        options['response_format'] = {
            'type': 'text',
            'mime_type': 'application/json',
            'schema': response_schema,
        }

    try:
        interaction = gemini_client.interactions.create(**options)
    except APIStatusError as error:
        if error.status_code == 401:
            raise RuntimeError('Gemini rejected GEMINI_API_KEY (HTTP 401). Add a valid Gemini Developer API key to the project-root .env file, then restart the kernel.') from None
        if error.status_code == 404:
            raise RuntimeError(f'Gemini model {GEMINI_MODEL!r} is unavailable (HTTP 404). Choose a model available to this API key.') from None
        if error.status_code == 429:
            raise RuntimeError('Gemini rate or quota limit reached (HTTP 429). Wait for the quota window to reset, then retry.') from None
        raise RuntimeError(f'Gemini API returned HTTP {error.status_code}. Check the API key permissions, project status, and request.') from None
    if not interaction.output_text:
        raise RuntimeError('Gemini returned an empty response.')
    return interaction.output_text


def query_plan_response_schema():
    columns = sorted({column for view_columns in catalog.values() for column in view_columns})
    return {
        'type': 'object',
        'properties': {
            'view': {'type': 'string', 'enum': sorted(catalog)},
            'group_by': {
                'type': 'array', 'maxItems': 5,
                'items': {'type': 'string', 'enum': columns},
            },
            'metrics': {
                'type': 'array', 'minItems': 1, 'maxItems': 5,
                'items': {
                    'type': 'object',
                    'properties': {
                        'column': {'type': 'string', 'enum': ['*', *columns]},
                        'aggregation': {'type': 'string', 'enum': ['COUNT', 'SUM', 'AVG', 'MIN', 'MAX']},
                    },
                    'required': ['column', 'aggregation'],
                    'additionalProperties': False,
                },
            },
            'filters': {
                'type': 'array', 'maxItems': 5,
                'items': {
                    'type': 'object',
                    'properties': {
                        'column': {'type': 'string', 'enum': columns},
                        'operator': {'type': 'string', 'enum': ['=', '<>', '>', '>=', '<', '<=', 'LIKE', 'IS NULL', 'IS NOT NULL']},
                        'value': {'type': ['string', 'number', 'boolean']},
                    },
                    'required': ['column', 'operator'],
                    'additionalProperties': False,
                },
            },
            'limit': {'type': 'integer', 'minimum': 1, 'maximum': 50},
        },
        'required': ['view', 'group_by', 'metrics', 'filters', 'limit'],
        'additionalProperties': False,
    }


def draft_query_plan(question):
    if not catalog:
        raise RuntimeError('Approve at least one reviewed aggregate view first.')
    schema = [
        {'view': view_name, 'columns': [{'name': name, 'type': kind} for name, kind in columns.items()]}
        for view_name, columns in catalog.items()
    ]
    instructions = (
        'Create a read-only aggregate query plan as JSON only. Do not write SQL. '
        'Use only the supplied view and columns. Return keys view, group_by, metrics, filters, limit. '
        'Each metric has column and aggregation from COUNT, SUM, AVG, MIN, MAX. '
        'Each filter has column, operator from =, <>, >, >=, <, <=, LIKE, IS NULL, IS NOT NULL, and value when needed. '
        'Never request identifier columns or row-level records. Keep limit at or below 50.'
    )
    content = gemini_chat([
        {'role': 'system', 'content': instructions},
        {'role': 'user', 'content': json.dumps({'question': question, 'schema': schema})},
    ], json_output=True, response_schema=query_plan_response_schema())
    return json.loads(content)


def quote_column(column, column_types):
    name = str(column).upper()
    if name not in column_types or not re.fullmatch(r'[A-Z][A-Z0-9_$#]{0,127}', name):
        raise ValueError(f'Column is not in the approved view schema: {column}')
    return f'v."{name}"'


def build_aggregate_query(plan):
    view_name = str(plan.get('view', '')).upper()
    if view_name not in catalog or not re.fullmatch(r'[A-Z][A-Z0-9_$#]{0,127}', view_name):
        raise ValueError('The plan must use a view from APPROVED_VIEWS.')
    column_types = catalog[view_name]
    dimensions = plan.get('group_by', [])
    metrics = plan.get('metrics', [])
    filters = plan.get('filters', [])
    limit = plan.get('limit', 20)
    if not isinstance(dimensions, list) or not isinstance(metrics, list) or not isinstance(filters, list):
        raise ValueError('group_by, metrics, and filters must be JSON arrays.')
    if type(limit) is not int or not 1 <= limit <= 50:
        raise ValueError('The plan limit must be an integer from 1 through 50.')
    if not metrics:
        raise ValueError('The plan must request at least one aggregate metric.')
    if len(dimensions) > 5 or len(metrics) > 5 or len(filters) > 5:
        raise ValueError('Plans are limited to five dimensions, metrics, and filters.')

    select_parts = [f'{quote_column(column, column_types)} AS "{str(column).upper()}"' for column in dimensions]
    group_parts = [quote_column(column, column_types) for column in dimensions]
    allowed_aggregations = {'COUNT', 'SUM', 'AVG', 'MIN', 'MAX'}
    numeric_types = {'NUMBER', 'FLOAT', 'BINARY_FLOAT', 'BINARY_DOUBLE', 'INTEGER', 'DECIMAL'}
    for index, metric in enumerate(metrics, start=1):
        aggregation = str(metric.get('aggregation', '')).upper()
        column = str(metric.get('column', '')).upper()
        if aggregation not in allowed_aggregations:
            raise ValueError(f'Unsupported aggregate: {aggregation}')
        if aggregation == 'COUNT' and column == '*':
            expression = 'COUNT(*)'
        else:
            quoted = quote_column(column, column_types)
            if aggregation in {'SUM', 'AVG'} and column_types[column] not in numeric_types:
                raise ValueError(f'{aggregation} requires a numeric column: {column}')
            expression = f'{aggregation}({quoted})'
        select_parts.append(f'{expression} AS "METRIC_{index}"')

    select_parts.append('COUNT(*) AS "ROW_COUNT"')
    where_parts = []
    binds = {}
    allowed_operators = {'=', '<>', '>', '>=', '<', '<=', 'LIKE', 'IS NULL', 'IS NOT NULL'}
    text_types = {'CHAR', 'NCHAR', 'VARCHAR2', 'NVARCHAR2'}
    for index, condition in enumerate(filters, start=1):
        column = str(condition.get('column', '')).upper()
        operator = str(condition.get('operator', '')).upper()
        if operator not in allowed_operators:
            raise ValueError(f'Unsupported filter operator: {operator}')
        quoted = quote_column(column, column_types)
        if operator in {'IS NULL', 'IS NOT NULL'}:
            where_parts.append(f'{quoted} {operator}')
            continue
        if operator == 'LIKE' and column_types[column] not in text_types:
            raise ValueError('LIKE filters are allowed only for text columns.')
        bind_name = f'b{index}'
        value = condition.get('value')
        if value is None:
            raise ValueError('Comparison filters require a non-null value.')
        if column_types[column] in numeric_types:
            try:
                value = Decimal(str(value))
            except InvalidOperation as error:
                raise ValueError(f'Filter for {column} must be numeric.') from error
        else:
            value = str(value)
        binds[bind_name] = value
        where_parts.append(f'{quoted} {operator} :{bind_name}')

    sql = 'SELECT ' + ', '.join(select_parts) + f' FROM "{view_name}" v'
    if where_parts:
        sql += ' WHERE ' + ' AND '.join(where_parts)
    if group_parts:
        sql += ' GROUP BY ' + ', '.join(group_parts)
    sql += f' FETCH FIRST {limit} ROWS ONLY'
    return sql, binds

# %%
# Example: edit this question to ask about an approved aggregate view.
QUESTION = 'Compare the average household weight by province.'
plan = draft_query_plan(QUESTION)
display(plan)

# %%
# Inspect the generated SQL and bind values before running the read-only aggregate query.
safe_sql, bind_values = build_aggregate_query(plan)
print(safe_sql)
print('Bind names:', list(bind_values))

with connection.cursor() as cursor:
    cursor.execute(safe_sql, bind_values)
    result_rows = cursor.fetchall()
    result_columns = [description[0] for description in cursor.description]
aggregate_results = pd.DataFrame(result_rows, columns=result_columns)

if 'ROW_COUNT' in aggregate_results:
    aggregate_results = aggregate_results.loc[aggregate_results['ROW_COUNT'] >= MIN_GROUP_SIZE].copy()
display(aggregate_results)

# %%
if 'aggregate_results' not in globals():
    raise RuntimeError('Run the aggregate query cell above before this summary cell; it creates aggregate_results.')
elif aggregate_results.empty:
    print('No results remain after small-group suppression; ask a broader question.')
elif not SEND_AGGREGATES_TO_GEMINI:
    print('Aggregate results remain local because GEMINI_SEND_AGGREGATES=false.')
else:
    summary = gemini_chat([
        {
            'role': 'system',
            'content': 'Summarize the provided results in Kinyarwanda.',
        },
        {
            'role': 'user',
            'content': json.dumps({
                'question': QUESTION,
                'view': plan['view'],
                'aggregates': aggregate_results.to_dict(orient='records'),
            }, default=str),
        },
    ])
    print(summary)

# Close the database connection when finished with this notebook.
connection.close()


