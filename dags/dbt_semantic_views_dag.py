"""Deploy and test every semantic view, one task each, so a failure emails that view's owner.

To add a semantic view: put its model in dbt/models/semantic_views/, then add one line here.
"""
from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.bash import BashOperator

DBT = "cd /opt/airflow/dbt && dbt"
TARGET = "prod"

# semantic view model name: owner emails (they get the failure alert)
SEMANTIC_VIEWS = {
    "orders_semantic_view": ["core-bi@example.com"],
    "nps_semantic_view": ["cx-analytics@example.com"],
}

with DAG(
    dag_id="dbt_semantic_views",
    schedule="@hourly",
    start_date=datetime(2026, 1, 1),
    catchup=False,
    max_active_runs=1,
    default_args={"retries": 1, "retry_delay": timedelta(minutes=10), "email_on_failure": True},
    tags=["dbt", "semantic_views"],
) as dag:
    for sv_name, owners in SEMANTIC_VIEWS.items():
        BashOperator(
            task_id=f"build_sv__{sv_name}",
            # build = deploy the view, then run its tests (each test is a SEMANTIC_VIEW() query).
            bash_command=f"{DBT} build --select {sv_name} --target {TARGET}",
            email=owners,
        )
