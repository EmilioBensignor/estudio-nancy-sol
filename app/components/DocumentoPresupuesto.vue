<template>
  <article class="doc" data-doc-presupuesto>
    <header class="doc__head">
      <div class="doc__estudio-names">
        <span class="doc__name">Nancy Bensignor · Solana Rutenberg</span>
      </div>
      <div class="doc__contacto">
        <span>bensignornancy@gmail.com</span>
        <span>solrutenberg@gmail.com</span>
      </div>
    </header>

    <section class="doc__bar">
      <span class="doc__date">{{ fechaEmision }}</span>
    </section>

    <section class="doc__obra">
      <div class="doc__field">
        <span class="doc__field-label">Obra</span>
        <span class="doc__field-value">{{ obra?.nombre_direccion }}</span>
      </div>
      <div class="doc__field">
        <span class="doc__field-label">Cliente</span>
        <span class="doc__field-value">{{ obra?.cliente?.nombre }}</span>
      </div>
    </section>

    <table class="doc__table">
      <thead>
        <tr class="doc__page-gap" aria-hidden="true"><th :colspan="totalColumnas"></th></tr>
        <tr>
          <th v-if="!soloHonorarios" class="col-rubro">Rubro</th>
          <th v-if="conProveedor" class="col-prov">Proveedor</th>
          <th class="col-detalle">Detalle</th>
          <th v-if="conTotales" class="col-num">{{ conValores ? 'Valor' : '' }}</th>
        </tr>
      </thead>
      <tbody>
        <template v-for="(fila, i) in filas" :key="fila.tipo === 'item' ? fila.it.id : `sub-${i}`">
          <tr v-if="fila.tipo === 'item'">
            <td v-if="!soloHonorarios" class="col-rubro">{{ fila.it.rubro?.nombre || '—' }}</td>
            <td v-if="conProveedor" class="col-prov">{{ fila.it.proveedor?.nombre || '—' }}</td>
            <td class="col-detalle">{{ fila.it.detalle }}</td>
            <td v-if="conTotales" class="col-num mono">{{ conValores && fila.it.incluido ? fmt(fila.it.valor_final_ars) : '' }}</td>
          </tr>
          <tr v-else class="doc__subtotal">
            <td :colspan="columnasTexto" class="doc__subtotal-label">Subtotal {{ fila.rubro }}</td>
            <td class="col-num mono">{{ fmt(fila.valor) }}</td>
          </tr>
        </template>
      </tbody>
      <tbody v-if="conTotales" class="doc__totales">
        <tr v-if="!sinHonorarios(obra)">
          <td :colspan="columnasTexto" class="doc__total-label">Subtotal</td>
          <td class="col-num mono">{{ fmt(totalValor) }}</td>
        </tr>
        <tr v-if="!sinHonorarios(obra)">
          <td :colspan="columnasTexto" class="doc__total-label">{{ labelHonorarios(obra) }}</td>
          <td class="col-num mono">{{ fmt(totalHonorarios) }}</td>
        </tr>
        <tr>
          <td :colspan="columnasTexto" class="doc__total-label">Total</td>
          <td class="col-num mono doc__total-value">{{ fmt(totalGeneral) }}</td>
        </tr>
        <template v-if="pagado">
          <tr>
            <td :colspan="columnasTexto" class="doc__total-label">Pagado a cuenta</td>
            <td class="col-num mono">{{ fmt(pagado) }}</td>
          </tr>
          <tr>
            <td :colspan="columnasTexto" class="doc__total-label">Saldo</td>
            <td class="col-num mono doc__total-value">{{ fmt(saldo) }}</td>
          </tr>
        </template>
      </tbody>
      <tfoot>
        <tr class="doc__page-gap" aria-hidden="true"><td :colspan="totalColumnas"></td></tr>
      </tfoot>
    </table>

    <section class="doc__notas">
      <p>HONORARIOS PROFESIONALES INCLUYEN: PROYECTO O ELABORACIÓN DE PROPUESTA, REALIZACIÓN DE CÓMPUTO Y PRESUPUESTO, REPLANTEO DE OBRA, ASESORAMIENTO EN GENERAL, DIRECCIÓN Y EJECUCIÓN</p>
      <p>DEBIDO A LA INESTABILIDAD DE PRECIOS, EL PRESUPUESTO PUEDE VARIAR</p>
      <p>NOTA 1. LOS VALORES SE AJUSTARAN LUEGO DEL REPLANTEO DE CADA GREMIO DE SER NECESARIO</p>
      <p>NOTA 2. FORMA DE PAGO: SE VERÁ SEGÚN CADA GREMIO</p>
      <p>NOTA 3: FORMA DE PAGO HONORARIOS: a convenir</p>
      <p>NOTA 4: LOS ENVÍOS, DE SER NECESARIOS, NO ESTAN INCLUIDOS.</p>
    </section>
  </article>
</template>

<script setup>
// Documento imprimible del presupuesto para el cliente.
// SOLO columnas F–K (rubro, detalle, valor, honorarios, total). Nunca costo ni ganancia.
// Se renderiza oculto en el detalle de obra; al imprimir (@media print) queda solo esta hoja.
import { fmtArs as fmt, agruparPorRubro, labelHonorarios, sinHonorarios } from '~/composables/useFormato'

const props = defineProps({
  obra: { type: Object, default: null },
  items: { type: Array, default: () => [] },
  mostrarProveedor: { type: Boolean, default: false },
  mostrarSubtotales: { type: Boolean, default: false },
  // 'todos': valor por ítem y totales. 'totales': solo el pie. 'ninguno': sin ningún monto.
  montos: { type: String, default: 'todos' },
  // Cobros del cliente en ARS: si hay, el pie suma "Pagado a cuenta" y "Saldo"
  pagado: { type: Number, default: 0 },
})

const soloHonorarios = computed(() => !!props.obra?.solo_honorarios)
const conProveedor = computed(() => props.mostrarProveedor && !soloHonorarios.value)
const columnasTexto = computed(() => (soloHonorarios.value ? 1 : 2) + Number(conProveedor.value))
const conValores = computed(() => props.montos === 'todos')
const conTotales = computed(() => props.montos !== 'ninguno')

// La view devuelve los items por fecha; para agrupar por rubro hay que ordenarlos
// primero (si no, un rubro intercalado parte el grupo y el subtotal da mal).
const itemsOrdenados = computed(() =>
  [...props.items].sort(
    (a, b) =>
      (soloHonorarios.value && (a.created_at || '').localeCompare(b.created_at || '')) ||
      (a.rubro?.nombre || '').localeCompare(b.rubro?.nombre || '') ||
      (a.created_at || '').localeCompare(b.created_at || ''),
  ),
)

// Filas con subtotal por rubro intercalado; sin subtotales queda solo la lista de items.
const filas = computed(() =>
  props.mostrarSubtotales && conValores.value && !soloHonorarios.value
    ? agruparPorRubro(itemsOrdenados.value)
    : itemsOrdenados.value.map((it) => ({ tipo: 'item', it })),
)

const totalColumnas = computed(() => columnasTexto.value + Number(conTotales.value))

const hoy = new Date()
const fechaEmision = `${String(hoy.getDate()).padStart(2, '0')}/${String(hoy.getMonth() + 1).padStart(2, '0')}/${hoy.getFullYear()}`

const totalGeneral = computed(() => props.items.reduce((a, i) => a + Number(i.total_ars || 0), 0))
const totalHonorarios = computed(() => props.items.reduce((a, i) => a + Number(i.honorario_ars || 0), 0))
const totalValor = computed(() => props.items.reduce((a, i) => a + Number(i.valor_final_ars || 0), 0))
const saldo = computed(() => totalGeneral.value - props.pagado)
</script>

<style scoped>
/* Documento A4 (210mm ≈ 794px a 96dpi) */
.doc {
  max-width: 794px;
  margin: 0 auto;
  background: #fff;
  padding: 56px 56px 48px;
  color: #1c1a17;
  font-family: 'DM Sans', system-ui, sans-serif;
  font-size: 13px;
  line-height: 1.5;
}

.doc__head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  padding-bottom: 20px;
  border-bottom: 2px solid #1c1a17;
}
.doc__estudio-names { display: flex; flex-direction: column; gap: 4px; }
.doc__name { font-size: 18px; font-weight: 600; letter-spacing: -0.01em; }
.doc__contacto {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: 2px;
  font-size: 11.5px;
  color: #6b6860;
  padding-top: 2px;
}

/* Fecha del documento */
.doc__bar {
  display: flex;
  justify-content: flex-end;
  padding: 16px 0 0;
}
.doc__date { font-size: 13px; font-variant-numeric: tabular-nums; color: #45423c; }

.doc__obra { display: flex; gap: 48px; padding: 20px 0 26px; }
.doc__field { display: flex; flex-direction: column; gap: 4px; }
.doc__field-label { font-size: 11px; font-weight: 600; text-transform: uppercase; letter-spacing: 0.07em; color: #6b6860; }
.doc__field-value { font-size: 15px; font-weight: 500; }

.doc__table { width: 100%; border-collapse: collapse; }
.doc__table th {
  text-align: left;
  font-size: 11px;
  font-weight: 600;
  text-transform: uppercase;
  letter-spacing: 0.05em;
  color: #6b6860;
  padding: 0 10px 9px;
  border-bottom: 1px solid #d8d4cc;
  white-space: nowrap;
}
.doc__table td { padding: 12px 10px; border-bottom: 1px solid #ece9e3; vertical-align: top; font-size: 13px; }
.col-num { text-align: right; color: #45423c; }
.doc__table th.col-num { text-align: right; }
.col-rubro { width: 17%; font-weight: 600; color: #1c1a17; }
.col-prov { width: 16%; color: #45423c; }
.col-detalle { color: #45423c; white-space: pre-line; }
.col-total { font-weight: 600; color: #1c1a17; }
.mono { font-variant-numeric: tabular-nums; white-space: nowrap; }

.doc__table tr { break-inside: avoid; }
.doc__table .doc__totales td { padding: 16px 10px; border-top: 2px solid #1c1a17; border-bottom: none; }
.doc__total-label { font-size: 12px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.08em; }
.doc__total-value { font-size: 18px; font-weight: 700; letter-spacing: -0.01em; }

.doc__subtotal td { font-weight: 600; color: #1c1a17; }
.doc__subtotal-label { text-align: right; font-weight: 500; color: #6b6860; }

.doc__notas {
  margin-top: 36px;
  padding-top: 22px;
  border-top: 1px solid #d8d4cc;
  font-size: 11.5px;
  color: #45423c;
  line-height: 1.6;
}
/* El texto viene en mayúsculas del Excel; se muestra en caja normal con
   inicial mayúscula, sin alterar el contenido literal. */
.doc__notas p { text-transform: lowercase; }
.doc__notas p::first-letter { text-transform: uppercase; }
.doc__notas p + p { margin-top: 5px; }

/* Al imprimir: @page tiene margin 0 (oculta headers del navegador), así que
   el documento aporta su propio margen de hoja con padding. */
/* La hoja no tiene margen (@page margin 0), así que el thead y el tfoot, que el navegador
   repite en cada hoja, llevan una fila vacía que hace de margen arriba y abajo. En la primera
   hoja el margin-top negativo compensa la fila de arriba. */
.doc__page-gap { display: none; }

@media print {
  .doc__page-gap { display: table-row; }
  .doc__page-gap th, .doc__page-gap td { height: 16mm; padding: 0; border: none; }
  .doc__table { margin-top: -16mm; }
  .doc {
    max-width: none;
    margin: 0;
    padding: 18mm 16mm;
  }
}
</style>
