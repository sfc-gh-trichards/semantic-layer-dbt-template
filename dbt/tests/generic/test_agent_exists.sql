{# Fails when the agent this model deploys doesn't exist after the run. #}
{% test agent_exists(model) %}

{% call statement('show_agents', fetch_result=True) %}
    SHOW AGENTS LIKE '{{ model.identifier | upper }}' IN SCHEMA {{ model.database }}.{{ model.schema }}
{% endcall %}

{% set found = load_result('show_agents')['data'] | length %}

select 'agent {{ model }} does not exist' as error_message
where {{ found }} = 0

{% endtest %}
