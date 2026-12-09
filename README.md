# Semantic layer with dbt, Airflow and Cortex Agents

A small template for running a semantic layer the way Snowflake's Product Data Science team ran it: semantic views and Cortex Agents are dbt models, Airflow deploys them, and every view has one owner.

There are no "BI tables" that people query. There's only the semantic layer. Claude, Snowflake Intelligence, BI tools and apps all read the same semantic views, so they all get the same number.

## What's in here

```
.github/
  CODEOWNERS                    one owner per semantic view and agent
  pull_request_template.md
dbt/
  dbt_project.yml
  profiles.yml.example          dev and prod differ only by database
  macros/
    materializations/
      semantic_view_create_or_alter.sql   deploys a semantic view (+ verified queries, instructions)
      cortex_agent.sql                    deploys a Cortex Agent from its YAML spec
    generate_schema_name.sql
  tests/generic/
    test_semantic_view.sql      fails if a SEMANTIC_VIEW() query returns no rows
    test_agent_exists.sql
  models/
    sources.yml
    semantic_views/             orders_semantic_view, nps_semantic_view (+ .yml tests)
    agents/                     orders_agent, nps_agent
dags/
  dbt_semantic_views_dag.py     one task per view, failures email its owner
  dbt_cortex_agents_dag.py      deploy, then test, each agent
skills/                         agent skills for working in this repo
  semantic-view-authoring/
  dbt-workflow/
  pr-body/
```

## How it works

A semantic view is a dbt model whose body is the semantic view DDL:

```sql
{{ config(
    materialized="semantic_view_create_or_alter",
    meta={"custom_instructions": "...", "verified_queries": [...]}
) }}

tables ( order_items as {{ source('commerce', 'fact_order_item') }} primary key (...) )
facts ( ... )
dimensions ( ... )
metrics ( order_items.total_net_demand as sum(order_items.net_demand_amount) )
```

An agent is a dbt model whose body is the agent spec. It points at its view with `ref()`, so dbt always builds the view first:

```yaml
tool_resources:
  nps:
    semantic_view: "{{ ref('nps_semantic_view') }}"
```

Airflow runs `dbt build --select <view>` for each view every hour, and the agents once a day. Each task emails the view's owner when it fails. The tests are real `SEMANTIC_VIEW()` queries, so a broken definition or stale data fails the build.

Both materializations update in place (`CREATE OR ALTER` for views, `ALTER AGENT ... MODIFY LIVE VERSION` for agents), so a redeploy keeps grants and history.

## Try it

```bash
cp dbt/profiles.yml.example ~/.dbt/profiles.yml    # fill in account, user, roles
cd dbt
dbt build --target dev --vars '{source_database: ANALYTICS, source_schema: MARTS, agent_warehouse: ANALYTICS_WH}'
```

The two examples expect these tables in `source_database.source_schema`:

| Table | Grain | Columns the views use |
|---|---|---|
| `fact_order_item` | order line | `order_ref_num`, `line_item_id`, `order_date`, `selling_site_id`, `channel`, `device_type`, `order_type`, `net_demand`, `contribution_margin_less_fixed_costs` |
| `fact_nps_response` | order × survey | `order_ref_num`, `source`, `survey_label`, `is_primary_survey`, `response_date`, `order_date`, `nps_score`, `driver_category`, `channel`, `device_type` |
| `fact_post_order` | order | `order_ref_num`, `order_date`, `selling_site_id`, `dc_cd`, `order_type`, `is_wrong_item`, `is_late_delivery`, `has_return`, `has_cs_contact`, `return_reason`, `contact_reason` |
| `dim_site` | site | `site_id`, `site_name` |

Rename to match your tables; only the `sources.yml` and the right side of each `AS` should need to change.

## Adding a semantic view

1. Add `models/semantic_views/<name>.sql` and `<name>.yml` with at least one `test_semantic_view`.
2. `dbt build --select <name> --target dev`.
3. Add one line to `dags/dbt_semantic_views_dag.py` with the owner's email.
4. Add one line to `.github/CODEOWNERS`.

That's the whole process. The skills in `skills/` walk an agent (or a person) through it.

## Keeping it current

Once the semantic layer covers the main tables, turn off direct table access for people and tools. Then whatever someone asks that the layer can't answer is the to-do list. We ran a weekly job that read the last week of questions and SQL, found what no semantic view covered, and opened a PR adding it for the owner to review. That's how the layer kept up with how people actually used the data.

## Notes

- This is the pattern from before dbt Projects on Snowflake and DCM. It needs dbt-core 1.10+ and dbt-snowflake, run anywhere (Airflow here).
- The sample data in the examples is fictional.
- Licensed under Apache 2.0 (see `LICENSE`).
