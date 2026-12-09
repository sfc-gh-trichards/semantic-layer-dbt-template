{#
  cortex_agent

  Deploys a Cortex Agent from a dbt model. The model body is the agent specification
  (YAML). Reference semantic views with ref() so dbt builds them first.

  Config meta:
    agent_display_name  shown in Snowflake Intelligence (default: model name)
    agent_comment       stored on the agent
    agent_role          optional role to create the agent with; the session role is
                        restored afterwards

  The first run creates the agent. Later runs ALTER the live version, so the agent
  keeps its history, grants and thread links.
#}
{% materialization cortex_agent, default %}

  {# this is already resolved from the target, the model's config and generate_schema_name. #}
  {%- set target_relation = api.Relation.create(
      database=this.database,
      schema=this.schema,
      identifier=this.identifier) -%}

  {%- set agent_role = config.meta_get('agent_role') -%}
  {%- set agent_comment = config.meta_get('agent_comment', default='Managed by dbt') -%}
  {%- set agent_display_name = config.meta_get('agent_display_name', default=this.identifier) -%}

  {{ run_hooks(pre_hooks, inside_transaction=False) }}

  {%- if agent_role %}
  {# Remember the session role so USE ROLE doesn't leak into the next model on this thread. #}
  {% call statement('capture_role', fetch_result=True) -%}
    SELECT CURRENT_ROLE() AS role_name
  {%- endcall %}
  {%- set original_role = load_result('capture_role')['data'][0][0] -%}
  {% call statement('set_role') -%}
    USE ROLE {{ agent_role }}
  {%- endcall %}
  {%- endif %}

  {# adapter.get_relation doesn't see agents, so check with SHOW AGENTS. #}
  {%- call statement('check_agent_exists', fetch_result=True) -%}
    SHOW AGENTS LIKE '{{ target_relation.identifier }}' IN SCHEMA {{ target_relation.database }}.{{ target_relation.schema }}
  {%- endcall -%}
  {%- set agent_exists = load_result('check_agent_exists')['data'] | length > 0 -%}

  {{ run_hooks(pre_hooks, inside_transaction=True) }}

  {%- if agent_exists -%}
  {% call statement('alter_comment') -%}
    ALTER AGENT {{ target_relation }} SET COMMENT = '{{ agent_comment }}'
  {%- endcall %}

  {% call statement('alter_profile') -%}
    ALTER AGENT {{ target_relation }} SET PROFILE = '{"display_name": "{{ agent_display_name }}"}'
  {%- endcall %}

  {% call statement('main') -%}
    ALTER AGENT {{ target_relation }} MODIFY LIVE VERSION SET SPECIFICATION =
    $$
{{ sql }}
    $$
  {%- endcall %}

  {%- else -%}
  {% call statement('main') -%}
    CREATE AGENT {{ target_relation }}
    COMMENT = '{{ agent_comment }}'
    PROFILE = '{"display_name": "{{ agent_display_name }}"}'
    FROM SPECIFICATION
    $$
{{ sql }}
    $$
  {%- endcall %}
  {%- endif -%}

  {# Post-hooks (e.g. GRANT USAGE ON AGENT) run as the role that owns the agent. #}
  {{ run_hooks(post_hooks, inside_transaction=True) }}

  {{ adapter.commit() }}

  {{ run_hooks(post_hooks, inside_transaction=False) }}

  {%- if agent_role %}
  {# Jinja has no try/finally: if a statement above fails, the session stays on agent_role. #}
  {% call statement('reset_role') -%}
    USE ROLE "{{ original_role }}"
  {%- endcall %}
  {%- endif %}

  {{ return({'relations': [target_relation]}) }}

{% endmaterialization %}
