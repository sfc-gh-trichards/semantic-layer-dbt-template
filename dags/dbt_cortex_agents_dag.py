"""Deploy and test the Cortex Agents after the semantic views they read.

Agents are cheap to redeploy: the materialization ALTERs the live version, so history
and grants survive. Run daily, or trigger it after merging an agent change.
"""
from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.bash import BashOperator

DBT = "cd /opt/airflow/dbt && dbt"
TARGET = "prod"

# agent model name: owner emails
AGENTS = {
    "orders_agent": ["core-bi@example.com"],
    "nps_agent": ["cx-analytics@example.com"],
}

with DAG(
    dag_id="dbt_cortex_agents",
    schedule="0 6 * * *",
    start_date=datetime(2026, 1, 1),
    catchup=False,
    max_active_runs=1,
    default_args={"retries": 1, "retry_delay": timedelta(minutes=10), "email_on_failure": True},
    tags=["dbt", "cortex_agents"],
) as dag:
    for agent_name, owners in AGENTS.items():
        deploy = BashOperator(
            task_id=f"deploy__{agent_name}",
            bash_command=f"{DBT} run --select {agent_name} --target {TARGET}",
            email=owners,
        )
        test = BashOperator(
            task_id=f"test__{agent_name}",
            bash_command=f"{DBT} test --select {agent_name} --target {TARGET}",
            email=owners,
        )
        deploy >> test
