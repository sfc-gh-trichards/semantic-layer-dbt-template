{#
  semantic_view_create_or_alter

  Deploys a semantic view from a dbt model. The model body is the semantic view DDL
  (tables, relationships, facts, dimensions, metrics). Cortex Analyst extras go in
  config meta and are attached as the CA extension:

    meta = {
      "custom_instructions": "...",
      "verified_queries": [ {...}, ... ],
      "relationships": [ ... ],
    }

  CREATE OR ALTER keeps grants and history, so a redeploy never breaks consumers.
#}
{% materialization semantic_view_create_or_alter, default %}

  {%- set identifier = model['name'] -%}

  {%- set target_relation = api.Relation.create(
      database=database,
      schema=schema,
      identifier=identifier,
      type='view') -%}

  {{ run_hooks(pre_hooks, inside_transaction=False) }}

  {{ run_hooks(pre_hooks, inside_transaction=True) }}

  {%- set ca_items = [] -%}
  {%- if config.meta_get('relationships') -%}
      {%- do ca_items.append('"relationships": ' ~ (config.meta_get('relationships') | tojson)) -%}
  {%- endif -%}
  {%- if config.meta_get('verified_queries') -%}
      {%- do ca_items.append('"verified_queries": ' ~ (config.meta_get('verified_queries') | tojson)) -%}
  {%- endif -%}
  {%- if config.meta_get('custom_instructions') -%}
      {%- do ca_items.append('"custom_instructions": ' ~ (config.meta_get('custom_instructions') | tojson)) -%}
  {%- endif -%}

  {% call statement('main') -%}
    create or alter semantic view {{ target_relation }}

    {{ sql }}

    {% if config.meta_get('max_staleness') -%}
    max_staleness = '{{ config.meta_get("max_staleness") }}'
    {%- endif %}

    {% if ca_items -%}
    with extension (CA=$$
{
  {{ ca_items | join(',\n  ') | indent(2, true) }}
}
$$)
    {%- endif %}
  {%- endcall %}

  {{ run_hooks(post_hooks, inside_transaction=True) }}

  {{ adapter.commit() }}

  {{ run_hooks(post_hooks, inside_transaction=False) }}

  {{ return({'relations': [target_relation]}) }}

{% endmaterialization %}
