{#
  Fails when a SEMANTIC_VIEW() query returns no rows. Write one per metric family:
  if a definition breaks, or the data behind it goes stale, the build fails and the
  owner gets the email.
#}
{% test test_semantic_view(model, dimensions, metrics, view_where) %}

{% set dimensions = dimensions | default([]) %}
{% set metrics = metrics | default([]) %}
{% set view_where = view_where | default('1 = 1') %}

{%- if metrics | length > 0 -%}
WITH source_data AS (
    SELECT * FROM semantic_view(
        {{ model }}
        dimensions {{ dimensions | join(', ') }}
        metrics {{ metrics | join(', ') }}
        where {{ view_where }}
    )
    LIMIT 1
)
{%- else -%}
WITH source_data AS (
    SELECT * FROM semantic_view(
        {{ model }}
        dimensions {{ dimensions | join(', ') }}
        where {{ view_where }}
    )
    LIMIT 1
)
{%- endif -%}
select
  'Query returned zero rows' as error_message
where not exists (
  select 1 from source_data
)

{% endtest %}
