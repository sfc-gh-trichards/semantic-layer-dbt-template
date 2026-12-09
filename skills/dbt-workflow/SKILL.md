---
name: dbt-workflow
description: Build, test and validate a dbt change in this repo before opening a PR. Covers targets, scoped selection, dev-vs-prod comparison and adding a new semantic view or agent end to end. Triggers: "dbt build", "dbt run", "test my change", "add a semantic view", "add an agent", "compare prod vs dev".
---

# dbt workflow

## Targets

| Target | Database | Who runs it |
|---|---|---|
| `dev` | `SEMANTIC_LAYER_DEV` | You, from your machine |
| `prod` | `SEMANTIC_LAYER` | Airflow only. Never run prod by hand. |

dev and prod have the same schemas (`semantic_views`, `agents`), so a change is tested exactly as it will ship.

## Always scope the selection

```bash
cd dbt
dbt build --select orders_semantic_view --target dev     # one view + its tests
dbt build --select orders_semantic_view+1 --target dev   # and what reads it (its agent)
dbt build --select agents --target dev                   # a folder
```

Never run a bare `dbt build`, and never use `+` without a depth.

## Adding a semantic view

1. Write `models/semantic_views/<name>.sql` and `<name>.yml` (see the `semantic-view-authoring` skill).
2. `dbt build --select <name> --target dev` until it's green.
3. Add `"<name>": ["owner@company.com"]` to `dags/dbt_semantic_views_dag.py`.
4. Add the owner to `.github/CODEOWNERS`.
5. Open a PR (see the `pr-body` skill).

## Adding an agent

1. Write `models/agents/<name>.sql`. The body is the agent spec. Point tools at views with `{{ ref('<view>') }}`, so dbt builds the view first.
2. Use `models: orchestration: auto` unless you have a measured reason to pin a model.
3. Add it to `models/agents/agents.yml` with the `agent_exists` test.
4. `dbt build --select <name> --target dev`, then ask it three real questions.
5. Add it to `dags/dbt_cortex_agents_dag.py` and CODEOWNERS.

## Changing a definition

When you change a metric, compare dev to prod on the same window before the PR:

```sql
select 'prod' as env, * from semantic_view(semantic_layer.semantic_views.orders_semantic_view
  metrics order_items.total_net_demand dimensions order_items.order_week
  where order_items.order_date >= '2026-11-01')
union all
select 'dev', * from semantic_view(semantic_layer_dev.semantic_views.orders_semantic_view
  metrics order_items.total_net_demand dimensions order_items.order_week
  where order_items.order_date >= '2026-11-01')
order by order_week, env;
```

If the numbers move, say by how much and why in the PR. A definition change is a decision for the owner, not a side effect.

## Renaming a dimension or metric

Don't, unless the name is wrong. Agents, dashboards and saved questions use it. If you must, search the repo for the old name and update every reader in the same PR.
