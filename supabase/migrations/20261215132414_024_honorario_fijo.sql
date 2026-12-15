-- Honorario con monto fijo por obra (pedido de Nancy para Paraguay), en ARS.
-- null = honorario por porcentaje, como hasta ahora.
alter table obras
  add column if not exists honorario_fijo numeric check (honorario_fijo > 0);

-- Mismas columnas que la 023. El monto fijo se prorratea entre los ítems según su valor
-- final, así Control, saldos y retiros (que suman honorario_ars) lo toman sin cambios.
create or replace view v_presupuesto_items with (security_invoker = on) as
select
  pi.id,
  pi.obra_id,
  pi.fecha,
  pi.proveedor_id,
  pi.rubro_id,
  pi.detalle,
  pi.valor_proveedor,
  pi.moneda_proveedor,
  pi.tc_proveedor,
  pi.valor_presupuesto,
  pi.moneda,
  pi.tc_item,
  pi.valor_final,
  pi.notas,
  pi.created_at,
  obra.honorario_override,
  obra.tipo_cambio_fallback,
  t.tc_item_efectivo,
  t.tc_proveedor_efectivo,
  pi.valor_proveedor * t.tc_proveedor_efectivo * t.f as valor_proveedor_ars,
  pi.valor_presupuesto * t.tc_item_efectivo * t.f as valor_presupuesto_ars,
  pi.valor_final * t.tc_item_efectivo * t.f as valor_final_ars,
  pi.valor_final * t.tc_item_efectivo * h.hon * t.f as honorario_ars,
  pi.valor_final * t.tc_item_efectivo * (1 + h.hon) * t.f as total_ars,
  (pi.valor_final * t.tc_item_efectivo * (1 + h.hon) - pi.valor_proveedor * t.tc_proveedor_efectivo) * t.f as ganancia_ars,
  (pi.valor_presupuesto * t.tc_item_efectivo - pi.valor_proveedor * t.tc_proveedor_efectivo) * t.f as adicional_ars,
  pi.incluido,
  pi.formula_costo,
  pi.formula_adicional,
  pi.formula_final
from presupuesto_items pi
join obras obra on obra.id = pi.obra_id
cross join settings sett
cross join lateral (
  select
    case when pi.moneda = 'ARS' then 1::numeric
      else coalesce(nullif(pi.tc_item, 0), obra.tipo_cambio_fallback) end as tc_item_efectivo,
    case when pi.moneda_proveedor = 'ARS' then 1::numeric
      else coalesce(nullif(pi.tc_proveedor, 0), obra.tipo_cambio_fallback) end as tc_proveedor_efectivo,
    pi.incluido::int as f
) t
-- Con monto fijo, la tasa es la que hace que la suma de los ítems incluidos dé ese monto.
-- Va por subconsulta y no por window para no depender de los filtros de quien consulta.
cross join lateral (
  select case
    when obra.honorario_fijo is null then coalesce(obra.honorario_override, sett.honorario_default)
    else coalesce(obra.honorario_fijo / nullif((
      select sum(x.valor_final * case when x.moneda = 'ARS' then 1::numeric
        else coalesce(nullif(x.tc_item, 0), obra.tipo_cambio_fallback) end)
      from presupuesto_items x
      where x.obra_id = obra.id and x.incluido
    ), 0), 0)
  end as hon
) h;
