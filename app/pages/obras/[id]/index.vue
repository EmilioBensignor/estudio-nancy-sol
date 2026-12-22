<template>
  <div class="shell">
    <header class="page-header page-header--plain">
      <NuxtLink to="/" class="back">
        <svg width="14" height="14" viewBox="0 0 14 14" fill="none">
          <path d="M9 2L4 7l5 5" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" />
        </svg>
        Obras
      </NuxtLink>
      <div class="page-header__row">
        <div class="page-header__titles">
          <template v-if="cargando">
            <Skeleton width="240px" height="28px" />
            <Skeleton width="140px" height="15px" radius="4px" />
          </template>
          <template v-else>
            <h1 class="title">{{ obra.nombre_direccion }}</h1>
            <p class="obra-meta">
              {{ obra.cliente?.nombre }}
              <span class="dot" :class="'dot--' + obra.estado"></span>
              {{ obra.estado }}
            </p>
          </template>
        </div>
        <div class="page-header__actions">
          <NuxtLink :to="'/obras/' + (obra.slug || obra.id) + '/configuracion'" class="btn btn--secondary">Configuración</NuxtLink>
          <details ref="exportMenu" class="export-menu">
            <summary class="btn btn--primary" :aria-disabled="exportando">Exportar</summary>
            <div class="export-menu__panel">
              <button type="button" class="export-menu__item" @click="elegirExport('presupuesto')">Presupuesto</button>
              <template v-if="!soloHonorarios">
                <button type="button" class="export-menu__item" @click="elegirExport('presupuesto', 'totales')">Presupuesto solo con totales</button>
                <button type="button" class="export-menu__item" @click="elegirExport('presupuesto', 'ninguno')">Presupuesto sin valores</button>
              </template>
              <button type="button" class="export-menu__item" @click="elegirExport('cobros')">Pagos recibidos</button>
              <template v-if="!soloHonorarios">
                <button type="button" class="export-menu__item" @click="elegirExport('pagos')">Pagos a proveedores</button>
                <div class="export-menu__sep"></div>
                <span class="export-menu__label">Detalle de proveedor</span>
                <SelectField
                  v-model="proveedorReporteId"
                  :options="opcionesProveedor"
                  placeholder="Elegí proveedor"
                  @update:model-value="exportarProveedor"
                />
              </template>
            </div>
          </details>
        </div>
      </div>
    </header>

    <!-- Bloque de control contable (Excel, hoja Caja). Las 5 líneas deben sumar 0. -->
    <div v-if="!soloHonorarios" class="control">
      <div class="control__rows">
        <div class="control__row">
          <span class="control__label">Saldo a cobrar del cliente</span>
          <Skeleton v-if="cargando" width="120px" height="20px" />
          <span v-else class="control__value monto">{{ fmt(control.aCobrar) }}</span>
        </div>
        <div class="control__row">
          <span class="control__label">Saldo en caja</span>
          <Skeleton v-if="cargando" width="120px" height="20px" />
          <span v-else class="control__value monto">{{ fmt(control.saldoCaja) }}</span>
        </div>
        <div class="control__row">
          <span class="control__label">Deuda a proveedores</span>
          <Skeleton v-if="cargando" width="120px" height="20px" />
          <span v-else class="control__value monto">{{ fmt(control.deudaProveedores) }}</span>
        </div>
        <div class="control__row">
          <span class="control__label">Adicionales</span>
          <Skeleton v-if="cargando" width="120px" height="20px" />
          <span v-else class="control__value monto">{{ fmt(control.adicionales) }}</span>
        </div>
        <div class="control__row">
          <span class="control__label">Saldo de honorarios a retirar</span>
          <Skeleton v-if="cargando" width="120px" height="20px" />
          <span v-else class="control__value monto">{{ fmt(control.honorariosRetirar) }}</span>
        </div>
      </div>
      <div class="control__total" :class="cargando ? '' : (controlOk ? 'control__total--ok' : 'control__total--error')">
        <span class="control__label">
          Control
          <span v-if="!cargando && !controlOk" class="control__flag">SI NO ES 0 HAY ERROR</span>
        </span>
        <Skeleton v-if="cargando" width="120px" height="20px" />
        <span v-else class="control__value monto">{{ fmt(control.total) }}</span>
      </div>
    </div>

    <div class="tabs" role="tablist">
      <button v-for="t in tabs" :key="t.id" type="button" class="tab" :class="{ 'tab--active': tab === t.id }" @click="cambiarTab(t.id)">{{ t.label }}</button>
    </div>

    <div v-if="tab === 'caja'" class="tabpanel">
      <section class="panel">
        <div class="panel__head split">
          <span class="eyebrow">Movimientos</span>
          <button class="btn btn--primary btn--sm" @click="cajaFormOpen ? cancelarMov() : abrirAltaMov()">
            <svg width="13" height="13" viewBox="0 0 14 14" fill="none">
              <path v-if="cajaFormOpen" d="M1 7h12" stroke="currentColor" stroke-width="2" stroke-linecap="round" />
              <path v-else d="M7 1v12M1 7h12" stroke="currentColor" stroke-width="2" stroke-linecap="round" />
            </svg>
            {{ cajaFormOpen ? 'Cerrar' : 'Registrar movimiento' }}
          </button>
        </div>

        <form v-if="cajaFormOpen" class="mov-form" @submit.prevent="agregarMovimiento">
          <div class="field-group col-tipo">
            <label class="label">Tipo</label>
            <SelectField v-model="formMov.tipo" :options="opcionesTipo" placeholder="Seleccioná tipo" :invalid="!!errMov.tipo" @change="delete errMov.tipo" />
            <span v-if="errMov.tipo" class="field-error">{{ errMov.tipo }}</span>
          </div>
          <div v-if="esPago" class="field-group col-prov">
            <label class="label">Proveedor</label>
            <SelectField v-model="formMov.proveedorId" :options="opcionesProveedor" placeholder="Seleccioná proveedor" :invalid="!!errMov.proveedor" @change="delete errMov.proveedor" />
            <span v-if="errMov.proveedor" class="field-error">{{ errMov.proveedor }}</span>
          </div>
          <div class="field-group col-monto">
            <label class="label">Monto</label>
            <div class="monto-input">
              <MontoField v-model="formMov.monto" :class="{ 'field--error': errMov.monto }" placeholder="0" @input="delete errMov.monto" />
              <button type="button" class="moneda-toggle" :class="{ 'moneda-toggle--on': enDolares }" @click="enDolares = !enDolares">
                {{ enDolares ? 'US$' : '$' }}
              </button>
            </div>
            <span v-if="errMov.monto" class="field-error">{{ errMov.monto }}</span>
          </div>
          <div class="field-group col-fecha">
            <label class="label">Fecha</label>
            <DateField v-model="formMov.fecha" :invalid="!!errMov.fecha" @update:model-value="delete errMov.fecha" />
            <span v-if="errMov.fecha" class="field-error">{{ errMov.fecha }}</span>
          </div>
          <div v-if="enDolares" class="field-group col-medio">
            <label class="label">Valor dólar</label>
            <input v-model="formMov.tcManual" type="number" class="field field--num" :class="{ 'field--error': errMov.tcManual }" placeholder="Ej: 1200" @input="delete errMov.tcManual" />
            <span v-if="errMov.tcManual" class="field-error">{{ errMov.tcManual }}</span>
            <span v-else-if="equivPesos != null" class="field-hint">= {{ fmt(equivPesos) }}</span>
          </div>
          <div v-else class="field-group col-medio">
            <label class="label">Medio de pago</label>
            <SelectField v-model="formMov.medio" :options="opcionesMedio" placeholder="Seleccioná medio" :invalid="!!errMov.medio" @change="delete errMov.medio" />
            <span v-if="errMov.medio" class="field-error">{{ errMov.medio }}</span>
          </div>
          <div class="field-group col-submit">
            <button type="submit" class="btn btn--primary" :disabled="guardandoMov">{{ guardandoMov ? 'Guardando…' : (editandoId ? 'Guardar cambios' : 'Agregar movimiento') }}</button>
          </div>
        </form>

        <p v-if="!movimientos.length" class="estado-msg">Todavía no hay movimientos en esta obra.</p>
        <table v-else class="table table--caja">
          <thead>
            <tr>
              <th>Fecha</th>
              <th>Detalle</th>
              <th class="num">Monto</th>
              <th class="num">Saldo</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="m in movimientos" :key="m.id" :class="{ 'row--editando': editandoId === m.id }" :title="m.formula_monto ? `=${m.formula_monto}` : null">
              <td class="cell-date">{{ fmtFecha(m.fecha) }}</td>
              <td>
                <span class="cell-strong">{{ descMov(m) }}</span>
                <span v-if="m.medio_pago" class="cell-medio">{{ m.medio_pago }}</span>
              </td>
              <td class="num monto" :class="esPositivo(montoFirmado(m)) ? 'monto--pos' : 'monto--neg'">
                <template v-if="esUsd(m)">
                  {{ esPositivo(montoFirmado(m)) ? '+' : '' }}{{ fmtUsd(montoFirmadoOriginal(m)) }}
                  <span class="monto-equiv">{{ fmt(montoFirmado(m)) }}</span>
                </template>
                <template v-else>{{ esPositivo(montoFirmado(m)) ? '+' : '' }}{{ fmt(montoFirmado(m)) }}</template>
              </td>
              <td class="num monto cell-saldo">{{ fmt(m.saldo_acumulado_ars) }}</td>
              <td class="cell-acciones">
                <div class="cell-acciones__inner">
                <button type="button" class="icon-btn" title="Editar" @click="editarMov(m)">
                  <svg width="15" height="15" viewBox="0 0 16 16" fill="none">
                    <path d="M11.5 2.5l2 2L6 12l-2.5.5L4 10l7.5-7.5z" stroke="currentColor" stroke-width="1.3" stroke-linejoin="round" />
                  </svg>
                </button>
                <button type="button" class="icon-btn icon-btn--danger" title="Borrar" :disabled="borrandoId === m.id" @click="borrarMov(m)">
                  <svg width="15" height="15" viewBox="0 0 16 16" fill="none">
                    <path d="M3 4h10M6.5 4V3h3v1M5 4l.5 9h5L11 4" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round" />
                  </svg>
                </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </section>
    </div>

    <div v-else-if="tab === 'presupuesto'" class="tabpanel">
      <section ref="panelPresupuesto" class="panel panel--presupuesto">
        <div class="panel__head split">
          <span class="eyebrow">{{ soloHonorarios ? 'Honorarios' : 'Ítems del presupuesto' }}</span>
          <div class="panel__head-actions">
            <div class="zoom-select">
              <SelectField v-model="zoom" :options="opcionesZoom" />
            </div>
            <button type="button" class="btn btn--secondary btn--sm" @click="togglePantallaCompleta">
              {{ pantallaCompleta ? 'Salir de pantalla completa' : 'Pantalla completa' }}
            </button>
            <div v-if="!soloHonorarios" class="toggle-prov">
              <span>Proveedor en PDF</span>
              <button type="button" class="switch" :class="{ 'switch--on': mostrarProveedor }" role="switch" :aria-checked="mostrarProveedor" @click="mostrarProveedor = !mostrarProveedor">
                <span class="switch__knob"></span>
              </button>
            </div>
            <div v-if="!soloHonorarios" class="toggle-prov">
              <span>Subtotales en PDF</span>
              <button type="button" class="switch" :class="{ 'switch--on': mostrarSubtotales }" role="switch" :aria-checked="mostrarSubtotales" @click="mostrarSubtotales = !mostrarSubtotales">
                <span class="switch__knob"></span>
              </button>
            </div>
            <button class="btn btn--primary btn--sm" @click="itemFormOpen ? cancelarItem() : abrirAltaItem()">
              <svg width="13" height="13" viewBox="0 0 14 14" fill="none">
                <path v-if="itemFormOpen" d="M1 7h12" stroke="currentColor" stroke-width="2" stroke-linecap="round" />
                <path v-else d="M7 1v12M1 7h12" stroke="currentColor" stroke-width="2" stroke-linecap="round" />
              </svg>
              {{ itemFormOpen ? 'Cerrar' : 'Agregar ítem' }}
            </button>
          </div>
        </div>

        <form v-if="itemFormOpen" class="item-form" @submit.prevent="agregarItem">
          <!-- Rubro + proveedor (autocompleta rubro) -->
          <div v-if="!soloHonorarios" class="item-form__row item-form__row--2">
            <div class="field-group">
              <label class="label">Rubro</label>
              <RubroCombo v-model="formItem.rubro" placeholder="Ej: Albañilería" :invalid="!!errItem.rubro" @update:model-value="delete errItem.rubro" />
              <span v-if="errItem.rubro" class="field-error">{{ errItem.rubro }}</span>
            </div>
            <div class="field-group">
              <label class="label">Proveedor <span class="label-opt">(opcional)</span></label>
              <SelectField v-model="formItem.proveedorId" :options="opcionesProveedorOpt" placeholder="Sin asignar" @change="onProveedorItem" />
            </div>
          </div>

          <div v-if="modoVarios" class="varios">
            <div class="varios__fila">
              <span class="label">Detalle</span>
              <span class="label">{{ soloHonorarios ? 'Monto' : 'Valor final' }}</span>
            </div>
            <div v-for="(fila, i) in filasVarios" :key="fila.key" class="varios__fila">
              <input v-model="fila.detalle" :data-varios="`d${i}`" type="text" class="field" placeholder="Ej: Silla" @keydown.enter.prevent="enfocarVarios(`v${i}`)" />
              <MontoField v-model="fila.valor" :data-varios="`v${i}`" placeholder="0" @keydown.enter.prevent="siguienteFilaVarios(i)" />
              <button type="button" class="varios__quitar" aria-label="Quitar renglón" :disabled="filasVarios.length === 1" @click="filasVarios.splice(i, 1)">×</button>
            </div>
            <span v-if="errItem.varios" class="field-error">{{ errItem.varios }}</span>
            <p class="money-note">
              <span>Enter pasa al valor y después al renglón siguiente. Cada renglón se guarda como un ítem{{ soloHonorarios ? '' : ' del rubro' }}.</span>
              <span>Un renglón sin valor queda como título (ej: "Dormitorio de mujeres:"), sin sumar.</span>
            </p>
          </div>

          <!-- Números: la cuenta costo + adicional → valor final -->
          <div v-if="soloHonorarios && !modoVarios" class="item-form__row">
            <div class="field-group">
              <label class="label">Monto</label>
              <MontoField v-model="formItem.valor" :class="{ 'field--error': errItem.valor }" placeholder="0" @input="delete errItem.valor" />
              <span v-if="errItem.valor" class="field-error">{{ errItem.valor }}</span>
            </div>
          </div>
          <fieldset v-if="!soloHonorarios && !modoVarios" class="item-form__money">
            <div class="money-row">
              <div class="field-group">
                <label class="label">Costo del proveedor</label>
                <MontoField ref="costoInput" v-model="formItem.costo" placeholder="0" @input="sugerirFinal" />
              </div>

              <span class="money-op">+</span>

              <div class="field-group">
                <div class="label-row">
                  <label class="label">Adicional</label>
                  <button type="button" class="switch" :class="{ 'switch--on': formItem.adicionalOn }" role="switch" :aria-checked="formItem.adicionalOn" @click="toggleAdicional">
                    <span class="switch__knob"></span>
                  </button>
                </div>
                <MontoField v-model="formItem.adicional" :class="{ 'field--off': !formItem.adicionalOn }" placeholder="0" :disabled="!formItem.adicionalOn" @input="sugerirFinal" />
              </div>

              <span class="money-op">=</span>

              <div class="field-group">
                <label class="label">Valor final</label>
                <MontoField v-model="formItem.valor" :class="{ 'field--error': errItem.valor }" placeholder="0" @input="onValorInput" />
                <span v-if="errItem.valor" class="field-error">{{ errItem.valor }}</span>
              </div>
            </div>

            <p class="money-note">
              <span><strong>Costo</strong> y <strong>adicional</strong> son internos, nunca salen en el presupuesto del cliente.</span>
              <span>El <strong>valor final</strong> es lo que paga el cliente. Por defecto = costo + adicional ({{ fmt(presupuestoItem) }}).</span>
            </p>
          </fieldset>

          <!-- Detalle + notas -->
          <div v-if="!modoVarios" class="item-form__row">
            <div class="field-group">
              <label class="label">Detalle <span class="label-opt">(opcional)</span></label>
              <textarea v-model="formItem.detalle" rows="3" class="field field--area" :placeholder="soloHonorarios ? 'Ej: Pago a cuenta' : 'Ej: Demolición y contrapiso. Enter para otro renglón'"></textarea>
            </div>
            <div class="field-group">
              <label class="label">Notas <span class="label-opt">(opcional, interno)</span></label>
              <input v-model="formItem.notas" type="text" class="field" placeholder="Interno" />
            </div>
          </div>

          <div class="item-form__actions">
            <div v-if="!editandoItemId" class="toggle-prov">
              <span>Varios ítems</span>
              <button type="button" class="switch" :class="{ 'switch--on': modoVarios }" role="switch" :aria-checked="modoVarios" @click="modoVarios = !modoVarios">
                <span class="switch__knob"></span>
              </button>
            </div>
            <div v-if="!modoVarios" class="toggle-prov">
              <span>Suma al subtotal</span>
              <button type="button" class="switch" :class="{ 'switch--on': formItem.incluido }" role="switch" :aria-checked="formItem.incluido" @click="formItem.incluido = !formItem.incluido; delete errItem.valor">
                <span class="switch__knob"></span>
              </button>
            </div>
            <button type="submit" class="btn btn--primary" :disabled="guardandoItem">{{ guardandoItem ? 'Guardando…' : (editandoItemId ? 'Guardar cambios' : modoVarios ? 'Agregar ítems' : 'Agregar ítem') }}</button>
          </div>
        </form>

        <p v-if="!items.length" class="estado-msg">Todavía no hay ítems en el presupuesto.</p>
        <table v-else class="table" :style="{ zoom: zoom / 100 }">
          <thead>
            <tr>
              <th v-if="!soloHonorarios" style="width: 210px">Rubro</th>
              <th v-if="!soloHonorarios" style="width: 190px">Proveedor</th>
              <th>Detalle</th>
              <th class="num" style="width: 140px">{{ soloHonorarios ? 'Monto' : 'Valor final' }}</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            <template v-for="(fila, i) in filasPresupuesto" :key="fila.tipo === 'item' ? fila.it.id : `sub-${i}`">
              <tr v-if="fila.tipo === 'item'" :class="{ 'row--editando': editandoItemId === fila.it.id, 'row--repite': fila.repite, 'row--apagado': !fila.it.incluido }" :title="tituloFormulas(fila.it)">
                <td v-if="!soloHonorarios" class="cell-strong cell-nowrap">{{ fila.repite ? '' : fila.it.rubro?.nombre || '—' }}</td>
                <td v-if="!soloHonorarios" class="cell-muted cell-nowrap">{{ fila.repite ? '' : fila.it.proveedor?.nombre || '—' }}</td>
                <td class="cell-muted cell-lineas">{{ fila.it.detalle || '—' }}</td>
                <td class="num monto">{{ fila.it.incluido ? fmt(fila.it.valor_final_ars) : Number(fila.it.valor_final) ? fmt(fila.it.valor_final) : '—' }}</td>
                <td class="cell-acciones">
                  <div class="cell-acciones__inner">
                    <button type="button" class="switch" :class="{ 'switch--on': fila.it.incluido }" role="switch" :aria-checked="fila.it.incluido" :title="fila.it.incluido ? 'Suma al subtotal' : 'No suma al subtotal'" @click="toggleIncluido(fila.it)">
                      <span class="switch__knob"></span>
                    </button>
                    <button type="button" class="icon-btn" title="Editar" @click="editarItem(fila.it)">
                      <svg width="15" height="15" viewBox="0 0 16 16" fill="none">
                        <path d="M11.5 2.5l2 2L6 12l-2.5.5L4 10l7.5-7.5z" stroke="currentColor" stroke-width="1.3" stroke-linejoin="round" />
                      </svg>
                    </button>
                    <button type="button" class="icon-btn icon-btn--danger" title="Borrar" :disabled="borrandoItemId === fila.it.id" @click="borrarItem(fila.it)">
                      <svg width="15" height="15" viewBox="0 0 16 16" fill="none">
                        <path d="M3 4h10M6.5 4V3h3v1M5 4l.5 9h5L11 4" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round" />
                      </svg>
                    </button>
                  </div>
                </td>
              </tr>
              <tr v-else class="row--subtotal">
                <td class="cell-subtotal-label" colspan="3">Subtotal {{ fila.rubro }}</td>
                <td class="num monto">{{ fmt(fila.valor) }}</td>
                <td></td>
              </tr>
            </template>
          </tbody>
          <tfoot>
            <tr v-if="!sinHonorarios(obra)">
              <td :colspan="soloHonorarios ? 1 : 3" class="cell-total-label">Subtotal</td>
              <td class="num monto">{{ fmt(totalValorFinal) }}</td>
              <td></td>
            </tr>
            <tr v-if="!sinHonorarios(obra)">
              <td :colspan="soloHonorarios ? 1 : 3" class="cell-total-label">{{ labelHonorarios(obra) }}</td>
              <td class="num monto monto--accent">{{ fmt(totalHonorarios) }}</td>
              <td></td>
            </tr>
            <tr>
              <td :colspan="soloHonorarios ? 1 : 3" class="cell-total-label">Total</td>
              <td class="num monto cell-total">{{ fmt(totalPresupuesto) }}</td>
              <td></td>
            </tr>
            <template v-if="totalCobros">
              <tr>
                <td :colspan="soloHonorarios ? 1 : 3" class="cell-total-label">Pagado a cuenta</td>
                <td class="num monto monto--pos">{{ fmt(totalCobros) }}</td>
                <td></td>
              </tr>
              <tr>
                <td :colspan="soloHonorarios ? 1 : 3" class="cell-total-label">Saldo</td>
                <td class="num monto cell-total">{{ fmt(totalPresupuesto - totalCobros) }}</td>
                <td></td>
              </tr>
            </template>
          </tfoot>
        </table>

        <ConfirmDialog
          :open="!!itemABorrar"
          titulo="¿Borrar ítem?"
          mensaje="Esta acción no se puede deshacer."
          confirmarTexto="Borrar"
          :procesando="!!borrandoItemId"
          @confirmar="confirmarBorrarItem"
          @cerrar="itemABorrar = null"
        />
      </section>
    </div>

    <div v-else-if="tab === 'deuda'" class="tabpanel">
      <section class="panel">
        <div class="panel__head split">
          <span class="eyebrow">Proveedores</span>
          <div class="reparto__stats">
            <span class="reparto__stat">Presupuestado <strong class="monto">{{ fmt(deudaTotal) }}</strong></span>
            <span class="reparto__stat">Pagado <strong class="monto monto--pos">{{ fmt(pagadoTotal) }}</strong></span>
            <span class="reparto__stat">Debo <strong class="monto monto--neg">{{ fmt(deudaTotal - pagadoTotal) }}</strong></span>
            <div class="toggle-prov">
              <span>Comparar con presupuesto</span>
              <button type="button" class="switch" :class="{ 'switch--on': compararPresupuesto }" role="switch" :aria-checked="compararPresupuesto" @click="compararPresupuesto = !compararPresupuesto">
                <span class="switch__knob"></span>
              </button>
            </div>
          </div>
        </div>

        <p v-if="!deudaPorProveedor.length" class="estado-msg">Todavía no hay proveedores con presupuesto o pagos.</p>
        <table v-else class="table table--deuda">
          <thead>
            <tr>
              <th>Rubro</th>
              <th>Proveedor</th>
              <th>Detalle</th>
              <th class="num">Presupuestado</th>
              <th v-if="compararPresupuesto" class="num">Valor final</th>
              <th class="num">Pagado</th>
              <th class="num">Debo</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="f in filasProveedores" :key="f.key" :class="{ 'row--repite': f.repite, 'row--apagado': f.it && !f.it.incluido }" :title="f.it?.formula_costo ? `=${f.it.formula_costo}` : null">
              <td class="cell-strong cell-nowrap">{{ f.repite ? '' : f.rubro }}</td>
              <td class="cell-muted cell-nowrap">{{ f.repite ? '' : f.nombre }}</td>
              <td class="cell-muted cell-lineas">{{ f.it?.detalle || '—' }}</td>
              <td class="num monto">{{ f.it?.incluido ? fmt(f.it.valor_proveedor_ars) : '—' }}</td>
              <td v-if="compararPresupuesto" class="num monto">{{ f.it?.incluido ? fmt(f.it.valor_final_ars) : '—' }}</td>
              <td class="num monto monto--pos">{{ f.grupo ? fmt(f.grupo.pagado) : '' }}</td>
              <td class="num monto" :class="{ 'debo-exceso': f.grupo?.debo < 0 }">{{ f.grupo ? fmt(f.grupo.debo) : '' }}</td>
            </tr>
          </tbody>
          <tfoot>
            <tr>
              <td colspan="3" class="cell-total-label">Total</td>
              <td class="num monto">{{ fmt(deudaTotal) }}</td>
              <td v-if="compararPresupuesto" class="num monto">{{ fmt(totalValorFinal) }}</td>
              <td class="num monto monto--pos">{{ fmt(pagadoTotal) }}</td>
              <td class="num monto cell-total">{{ fmt(deudaTotal - pagadoTotal) }}</td>
            </tr>
          </tfoot>
        </table>
      </section>
    </div>

    <div v-else class="tabpanel">
      <section class="panel reparto">
        <div class="reparto__top">
          <span class="eyebrow">Reparto entre socias</span>
          <div class="reparto__stats">
            <span class="reparto__stat">Disponible <strong class="monto" :class="esPositivo(cvg.disponible_retiro_ars) ? 'monto--pos' : 'monto--neg'">{{ fmt(cvg.disponible_retiro_ars) }}</strong></span>
            <span class="reparto__stat">{{ labelHonorarios(obra) }} <strong class="monto">{{ fmt(cvg.ganancia_cobrada_ars) }}</strong></span>
          </div>
        </div>

        <div class="reparto__bars">
          <div v-for="soc in reparto" :key="soc.key" class="progress">
            <div class="progress__head">
              <span class="progress__name">{{ soc.nombre }} <span class="progress__target">{{ Math.round(soc.split * 100) }}%</span></span>
              <span class="progress__val monto">{{ fmt(soc.retirado) }} <span class="progress__target">/ {{ fmt(soc.target) }}</span></span>
            </div>
            <div class="progress__track"><div class="progress__fill" :class="`progress__fill--${soc.key}`" :style="{ width: soc.width }"></div></div>
          </div>
        </div>

        <p v-if="faltantes.length" class="reparto__note">Para emparejar, {{ textoFaltantes }}.</p>
        <p v-else class="reparto__note reparto__note--ok">Los retiros están emparejados según el reparto de la obra.</p>
      </section>

      <section class="panel">
        <div class="panel__head split">
          <span class="eyebrow">Retiros</span>
          <button class="btn btn--primary btn--sm" @click="retiroFormOpen ? cancelarRetiro() : abrirAltaRetiro()">
            <svg width="13" height="13" viewBox="0 0 14 14" fill="none">
              <path v-if="retiroFormOpen" d="M1 7h12" stroke="currentColor" stroke-width="2" stroke-linecap="round" />
              <path v-else d="M7 1v12M1 7h12" stroke="currentColor" stroke-width="2" stroke-linecap="round" />
            </svg>
            {{ retiroFormOpen ? 'Cerrar' : 'Registrar retiro' }}
          </button>
        </div>

        <form v-if="retiroFormOpen" class="mov-form" @submit.prevent="registrarRetiro">
          <div class="field-group">
            <label class="label">Total a retirar</label>
            <input v-model="formRetiro.total" type="number" class="field field--num" placeholder="0" @input="repartirTotal" />
            <span class="hint">Prellena según el reparto de la obra. Podés ajustar cada monto abajo.</span>
          </div>
          <div class="field-group">
            <label class="label">Fecha</label>
            <DateField v-model="formRetiro.fecha" :invalid="!!errRetiro.fecha" @update:model-value="delete errRetiro.fecha" />
            <span v-if="errRetiro.fecha" class="field-error">{{ errRetiro.fecha }}</span>
          </div>
          <div v-for="soc in sociasRetiro" :key="soc.key" class="field-group">
            <label class="label">{{ soc.nombre }}</label>
            <input v-model="formRetiro.montos[soc.key]" type="number" class="field field--num" :class="{ 'field--error': errRetiro.monto }" placeholder="0" @input="delete errRetiro.monto" />
          </div>
          <span v-if="errRetiro.monto" class="field-error field-error--full">{{ errRetiro.monto }}</span>
          <div class="field-group col-submit">
            <button type="submit" class="btn btn--primary" :disabled="guardandoRetiro">{{ guardandoRetiro ? 'Guardando…' : (editandoRetiroId ? 'Guardar cambios' : 'Registrar retiro') }}</button>
          </div>
        </form>

        <p v-if="!retiros.length" class="estado-msg">Todavía no hay retiros en esta obra.</p>
        <table v-else class="table">
          <thead>
            <tr>
              <th style="width: 92px">Fecha</th>
              <th v-for="soc in sociasRetiro" :key="soc.key" class="num">{{ soc.nombre }}</th>
              <th class="num" style="width: 150px">Total</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="r in retiros" :key="r.id" :class="{ 'row--editando': editandoRetiroId === r.id }">
              <td class="cell-date">{{ fmtFecha(r.fecha) }}</td>
              <td v-for="soc in sociasRetiro" :key="soc.key" class="num monto">{{ fmt(montoSocia(r, soc.key)) }}</td>
              <td class="num monto cell-saldo">{{ fmt(totalRetiro(r)) }}</td>
              <td class="cell-acciones">
                <div class="cell-acciones__inner">
                  <button type="button" class="icon-btn" title="Editar" @click="editarRetiro(r)">
                    <svg width="15" height="15" viewBox="0 0 16 16" fill="none">
                      <path d="M11.5 2.5l2 2L6 12l-2.5.5L4 10l7.5-7.5z" stroke="currentColor" stroke-width="1.3" stroke-linejoin="round" />
                    </svg>
                  </button>
                  <button type="button" class="icon-btn icon-btn--danger" title="Borrar" :disabled="borrandoRetiroId === r.id" @click="borrarRetiro(r)">
                    <svg width="15" height="15" viewBox="0 0 16 16" fill="none">
                      <path d="M3 4h10M6.5 4V3h3v1M5 4l.5 9h5L11 4" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round" />
                    </svg>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </section>
    </div>

    <!-- Documentos: ocultos en pantalla, solo aparece al imprimir el que está activo (Exportar) -->
    <div class="solo-print">
      <DocumentoPresupuesto
        v-if="docActivo === 'presupuesto'"
        :obra="obra"
        :items="itemsExport"
        :mostrar-proveedor="mostrarProveedor"
        :mostrar-subtotales="mostrarSubtotales"
        :montos="montosExport"
        :pagado="totalCobros"
      />
      <DocumentoReporte
        v-else-if="docActivo === 'cobros'"
        :obra="obra"
        titulo="Pagos recibidos"
        :columnas="[
          { key: 'fecha', label: 'Fecha' },
          { key: 'medio', label: 'Medio' },
          { key: 'monto', label: 'Monto', num: true },
        ]"
        :filas="filasCobros"
        :totales="[{ label: 'Total recibido', valor: totalCobros }]"
      />
      <DocumentoReporte
        v-else-if="docActivo === 'pagos'"
        :obra="obra"
        titulo="Pagos a proveedores"
        :columnas="[
          { key: 'fecha', label: 'Fecha' },
          { key: 'proveedor', label: 'Proveedor' },
          { key: 'medio', label: 'Medio' },
          { key: 'monto', label: 'Monto', num: true },
        ]"
        :filas="filasPagos"
        :totales="[{ label: 'Total pagado', valor: totalPagos }]"
      />
      <template v-else-if="docActivo === 'proveedor'">
        <DocumentoReporte
          :obra="obra"
          titulo="Detalle de proveedor · Presupuestado"
          :subtitulo="proveedorReporte?.nombre || ''"
          :columnas="[
            { key: 'rubro', label: 'Rubro' },
            { key: 'detalle', label: 'Detalle' },
            { key: 'monto', label: 'Monto', num: true },
          ]"
          :filas="itemsDelProveedor"
          :totales="[
            { label: 'Presupuestado', valor: presupuestadoProveedor },
            { label: 'Pagado', valor: pagadoProveedor },
            { label: 'Saldo', valor: presupuestadoProveedor - pagadoProveedor },
          ]"
        />
      </template>
    </div>
  </div>
</template>

<script setup>
import { fmtArs as fmt, fmtUsd, fmtFecha, agruparPorRubro, labelHonorarios, sinHonorarios } from '~/composables/useFormato'
import { SOCIAS, sociasDeObra } from '~/composables/useSocias'

const route = useRoute()
const db = useDb()
// La URL puede traer slug o UUID. Tras cargar la obra, obraId pasa a ser el UUID real
// (todas las queries de caja/items/retiros filtran por obra_id real).
let obraId = route.params.id

// Tabs internos: Caja / Presupuesto / Retiros
const tab = ref('caja')
const tabs = computed(() => {
  if (soloHonorarios.value) {
    return [
      { id: 'presupuesto', label: 'Honorarios' },
      { id: 'caja', label: 'Caja' },
      ...(retiros.value.length ? [{ id: 'retiros', label: 'Retiros' }] : []),
    ]
  }
  return [
    { id: 'caja', label: 'Caja' },
    { id: 'presupuesto', label: 'Presupuesto' },
    { id: 'deuda', label: 'Proveedores' },
    { id: 'retiros', label: 'Retiros' },
  ]
})

// ─── Estado cargado de la DB ───────────────────────────────────────────────
const obra = ref({ id: obraId, nombre_direccion: '', estado: 'activa', cliente: null })
const soloHonorarios = computed(() => !!obra.value.solo_honorarios)
const controlRaw = ref(null)
const movimientos = ref([])
const items = ref([])
const retiros = ref([])
const convergencia = ref(null)
const proveedores = ref([])
const cargando = ref(true)

async function cargarObra() {
  obra.value = await db.getObra(obraId)
  obraId = obra.value.id
  if (soloHonorarios.value) tab.value = 'presupuesto'
}
async function cargarControl() {
  controlRaw.value = await db.getControl(obraId)
}
async function cargarMovimientos() {
  movimientos.value = await db.getMovimientos(obraId)
}
async function cargarItems() {
  items.value = await db.getItems(obraId)
}
async function cargarRetiros() {
  retiros.value = await db.getRetiros(obraId)
}
async function cargarConvergencia() {
  convergencia.value = await db.getConvergencia(obraId)
}

onMounted(async () => {
  try {
    await cargarObra()
    await Promise.all([cargarControl(), cargarMovimientos(), cargarItems(), cargarRetiros(), cargarConvergencia()])
    proveedores.value = await db.getProveedores()
  } catch (e) {
    console.error(e)
  } finally {
    cargando.value = false
  }
})

// Bloque de control contable (Excel, hoja Caja filas 170-175). Control debe dar 0.
const control = computed(() => ({
  aCobrar: Number(controlRaw.value?.saldo_a_cobrar ?? 0),
  saldoCaja: Number(controlRaw.value?.saldo_caja ?? 0),
  deudaProveedores: Number(controlRaw.value?.deuda_proveedores ?? 0),
  adicionales: Number(controlRaw.value?.adicionales ?? 0),
  honorariosRetirar: Number(controlRaw.value?.honorarios_a_retirar ?? 0),
  total: Number(controlRaw.value?.control ?? 0),
}))
// Control redondeado: tolera centavos de redondeo (la flag salta solo si hay diferencia real)
const controlOk = computed(() => Math.abs(control.value.total) < 1)

// Monto firmado en ARS de un movimiento (cobro +, pago -), para la columna Monto
function montoFirmado(m) {
  const ars = Number(m.monto) * Number(m.tipo_cambio)
  return m.tipo === 'cobro_cliente' ? ars : -ars
}
// ¿El movimiento fue cargado en dólares?
function esUsd(m) {
  return m.moneda === 'USD'
}
// Monto firmado en la moneda original (USD), para mostrar como valor principal
function montoFirmadoOriginal(m) {
  const monto = Number(m.monto)
  return m.tipo === 'cobro_cliente' ? monto : -monto
}
// Detalle = acción + a quién. Cobro queda solo ("Cobro": el cliente es siempre el
// mismo en la obra); pago suma el proveedor ("Pago · Corralon Loyola").
function descMov(m) {
  if (m.tipo === 'pago_proveedor') return `Pago · ${m.proveedor?.nombre || 'Proveedor'}`
  if (m.tipo === 'cobro_cliente') return 'Cobro'
  return 'Retiro'
}

const fechaHoy = new Date().toISOString().split('T')[0]

// Options para los SelectField
const opcionesTipo = [
  { value: 'cobro_cliente', label: 'Cobro del cliente' },
  { value: 'pago_proveedor', label: 'Pago a proveedor' },
]
const opcionesMedio = [
  { value: 'transferencia', label: 'Transferencia' },
  { value: 'efectivo', label: 'Efectivo' },
]
const opcionesProveedor = computed(() => proveedores.value.map((p) => ({ value: p.id, label: p.nombre })))
const opcionesProveedorOpt = computed(() => [{ value: '', label: 'Sin asignar' }, ...opcionesProveedor.value])

const formMovVacio = () => ({ tipo: '', proveedorId: '', monto: '', moneda: 'ARS', tcManual: '', medio: '', fecha: fechaHoy })
const formMov = reactive(formMovVacio())
const esPago = computed(() => formMov.tipo === 'pago_proveedor')
const cajaFormOpen = ref(false)
const guardandoMov = ref(false)
// Id del movimiento en edición; null = alta nueva
const editandoId = ref(null)
const enDolares = computed({
  get: () => formMov.moneda === 'USD',
  set: (v) => {
    formMov.moneda = v ? 'USD' : 'ARS'
    // USD siempre es efectivo: fijar el medio y limpiar su error.
    if (v) { formMov.medio = 'efectivo'; delete errMov.medio }
  },
})

// TC efectivo del form: ARS=1; USD=valor del dólar ingresado para ese cobro.
// No hay fallback por obra: el dólar solo se carga al cobrar en USD, para pasarlo a pesos.
function tcFormMov() {
  if (formMov.moneda === 'ARS') return 1
  const manual = Number(formMov.tcManual)
  return manual > 0 ? manual : null
}
// Equivalente en pesos del monto del form, para previsualizar mientras se carga
const equivPesos = computed(() => {
  const tc = tcFormMov()
  const monto = evaluarFormula(formMov.monto)
  if (formMov.moneda !== 'USD' || !tc || !(monto > 0)) return null
  return monto * tc
})

function abrirAltaMov() {
  editandoId.value = null
  Object.assign(formMov, formMovVacio())
  Object.keys(errMov).forEach((k) => delete errMov[k])
  cajaFormOpen.value = true
}
function editarMov(m) {
  editandoId.value = m.id
  Object.assign(formMov, {
    tipo: m.tipo,
    proveedorId: m.proveedor_id || '',
    monto: m.formula_monto ?? String(m.monto),
    moneda: m.moneda,
    tcManual: m.moneda === 'USD' ? String(m.tipo_cambio) : '',
    medio: m.medio_pago || '',
    fecha: m.fecha,
  })
  Object.keys(errMov).forEach((k) => delete errMov[k])
  cajaFormOpen.value = true
}
function cancelarMov() {
  editandoId.value = null
  Object.assign(formMov, formMovVacio())
  Object.keys(errMov).forEach((k) => delete errMov[k])
  cajaFormOpen.value = false
}

const errMov = reactive({})
async function agregarMovimiento() {
  Object.keys(errMov).forEach((k) => delete errMov[k])
  if (!formMov.tipo) errMov.tipo = 'Elegí el tipo.'
  if (esPago.value && !formMov.proveedorId) errMov.proveedor = 'Elegí el proveedor.'
  if (!(evaluarFormula(formMov.monto) > 0)) errMov.monto = 'Ingresá un monto mayor a cero.'
  if (!formMov.fecha) errMov.fecha = 'Elegí la fecha.'
  if (!enDolares.value && !formMov.medio) errMov.medio = 'Elegí el medio de pago.'
  const tc = tcFormMov()
  if (tc == null) errMov.tcManual = 'Ingresá el valor del dólar.'
  if (Object.keys(errMov).length) return

  guardandoMov.value = true
  try {
    const payload = {
      obra_id: obraId,
      tipo: formMov.tipo,
      proveedor_id: esPago.value ? formMov.proveedorId : null,
      monto: evaluarFormula(formMov.monto),
      formula_monto: formulaDe(formMov.monto),
      moneda: formMov.moneda,
      tipo_cambio: tc,
      medio_pago: formMov.medio,
      fecha: formMov.fecha,
    }
    if (editandoId.value) {
      await db.actualizarMovimiento(editandoId.value, payload)
    } else {
      await db.crearMovimiento(payload)
    }
    editandoId.value = null
    Object.assign(formMov, formMovVacio())
    cajaFormOpen.value = false
    await Promise.all([cargarMovimientos(), cargarControl(), cargarConvergencia()])
  } catch (e) {
    errMov.monto = 'No se pudo guardar. Reintentá.'
    console.error(e)
  } finally {
    guardandoMov.value = false
  }
}

const borrandoId = ref(null)
async function borrarMov(m) {
  if (!confirm('¿Borrar este movimiento? No se puede deshacer.')) return
  borrandoId.value = m.id
  try {
    await db.eliminarMovimiento(m.id)
    if (editandoId.value === m.id) cancelarMov()
    await Promise.all([cargarMovimientos(), cargarControl(), cargarConvergencia()])
  } catch (e) {
    console.error(e)
  } finally {
    borrandoId.value = null
  }
}

function esPositivo(n) {
  return Number(n) >= 0
}

// Ordenado por rubro, proveedor y orden de carga para leer agrupado. No afecta los totales.
const itemsOrdenados = computed(() =>
  [...items.value].sort(
    (a, b) =>
      (soloHonorarios.value && (a.created_at || '').localeCompare(b.created_at || '')) ||
      (a.rubro?.nombre || '').localeCompare(b.rubro?.nombre || '') ||
      (a.proveedor?.nombre || '').localeCompare(b.proveedor?.nombre || '') ||
      (a.created_at || '').localeCompare(b.created_at || ''),
  ),
)

// Filas de la tabla con subtotal por rubro intercalado. Si un ítem repite el rubro y el
// proveedor del renglón anterior, no se vuelven a mostrar (repite: true).
const filasPresupuesto = computed(() =>
  (soloHonorarios.value ? itemsOrdenados.value.map((it) => ({ tipo: 'item', it })) : agruparPorRubro(itemsOrdenados.value)).map((fila, i, filas) => {
    const prev = filas[i - 1]
    const repite =
      !soloHonorarios.value &&
      fila.tipo === 'item' &&
      prev?.tipo === 'item' &&
      prev.it.rubro_id === fila.it.rubro_id &&
      prev.it.proveedor_id === fila.it.proveedor_id
    return { ...fila, repite }
  }),
)

// Presupuesto: totales desde las columnas derivadas de la view
const totalPresupuesto = computed(() => items.value.reduce((a, i) => a + Number(i.total_ars || 0), 0))
const totalHonorarios = computed(() => items.value.reduce((a, i) => a + Number(i.honorario_ars || 0), 0))
const totalValorFinal = computed(() => items.value.reduce((a, i) => a + Number(i.valor_final_ars || 0), 0))

// Deuda por proveedor + rubro: presupuestado (costo de los items) - pagado (movimientos al proveedor).
// Items sin proveedor caen en "Sin asignar". El pagado es por proveedor (los movimientos no tienen
// rubro): se atribuye a la primera fila de ese proveedor para no duplicarlo.
const deudaPorProveedor = computed(() => {
  const map = new Map()
  const get = (nombre, rubro) => {
    const key = `${nombre}|${rubro}`
    if (!map.has(key)) map.set(key, { nombre, rubro, presupuestado: 0, pagado: 0 })
    return map.get(key)
  }
  for (const it of items.value) {
    const nombre = it.proveedor?.nombre || 'Sin asignar'
    const rubro = it.rubro?.nombre || '—'
    get(nombre, rubro).presupuestado += Number(it.valor_proveedor_ars || 0)
  }
  const pagadoPorProveedor = new Map()
  for (const m of movimientos.value) {
    if (m.tipo !== 'pago_proveedor') continue
    const nombre = m.proveedor?.nombre
    if (!nombre) continue
    pagadoPorProveedor.set(nombre, (pagadoPorProveedor.get(nombre) || 0) + Number(m.monto) * Number(m.tipo_cambio))
  }
  const filas = [...map.values()]
  for (const [nombre, pagado] of pagadoPorProveedor) {
    const primera = filas.find((f) => f.nombre === nombre)
    if (primera) primera.pagado += pagado
    else filas.push({ nombre, rubro: '—', presupuestado: 0, pagado })
  }
  return filas
    .map((p) => ({ ...p, debo: p.presupuestado - p.pagado }))
    .sort((a, b) => a.rubro.localeCompare(b.rubro) || a.nombre.localeCompare(b.nombre))
})
const deudaTotal = computed(() => deudaPorProveedor.value.reduce((a, p) => a + p.presupuestado, 0))
const pagadoTotal = computed(() => deudaPorProveedor.value.reduce((a, p) => a + p.pagado, 0))

// Tab Proveedores renglón por ítem, como el presupuesto. Pagado y Debo son por proveedor + rubro
// (los pagos no tienen ítem), así que van en el primer renglón del grupo. Los proveedores con
// pagos y sin ítems quedan al final con su propio renglón.
const compararPresupuesto = ref(false)
const filasProveedores = computed(() => {
  const grupos = new Map(deudaPorProveedor.value.map((g) => [`${g.nombre}|${g.rubro}`, g]))
  const filas = itemsOrdenados.value.map((it, i, arr) => {
    const nombre = it.proveedor?.nombre || 'Sin asignar'
    const rubro = it.rubro?.nombre || '—'
    const prev = arr[i - 1]
    const repite = !!prev && prev.rubro_id === it.rubro_id && prev.proveedor_id === it.proveedor_id
    return { key: it.id, it, nombre, rubro, repite, grupo: repite ? null : grupos.get(`${nombre}|${rubro}`) }
  })
  for (const g of deudaPorProveedor.value) {
    if (!g.presupuestado && !filas.some((f) => f.grupo === g)) filas.push({ key: `pago-${g.nombre}`, nombre: g.nombre, rubro: g.rubro, repite: false, grupo: g })
  }
  return filas
})

// Pantalla completa del presupuesto (Fullscreen API): mismo panel, sigue siendo editable.
const panelPresupuesto = ref(null)
const pantallaCompleta = ref(false)
function togglePantallaCompleta() {
  if (document.fullscreenElement) document.exitFullscreen()
  else panelPresupuesto.value?.requestFullscreen()
}
function onFullscreenChange() {
  pantallaCompleta.value = !!document.fullscreenElement
}
onMounted(() => document.addEventListener('fullscreenchange', onFullscreenChange))
onUnmounted(() => document.removeEventListener('fullscreenchange', onFullscreenChange))

// Zoom de la tabla del presupuesto, como en el Excel. Se recuerda en este navegador.
const opcionesZoom = [50, 75, 90, 100, 125, 150, 200].map((n) => ({ value: n, label: `${n}%` }))
const zoom = ref(100)
onMounted(() => {
  try {
    zoom.value = Number(localStorage.getItem('zoomPresupuesto')) || 100
  } catch {}
})
watch(zoom, (v) => {
  try {
    localStorage.setItem('zoomPresupuesto', String(v))
  } catch {}
})

const itemFormOpen = ref(false)
const costoInput = ref(null)
const editandoItemId = ref(null)
// Si el presupuesto exportado/visualizado muestra la columna proveedor.
const mostrarProveedor = ref(false)
// Interno siempre muestra subtotales por rubro; el switch controla solo el PDF.
const mostrarSubtotales = ref(false)
// Qué montos lleva el PDF, según la opción elegida en Exportar: 'todos' | 'totales' | 'ninguno'.
const montosExport = ref('todos')
// costo = valor proveedor [interno]; adicional = sobreprecio sobre el costo (switch);
// valor presupuesto = costo + adicional; valor final = lo que paga el cliente (default = presupuesto).
const formItemVacio = () => ({ proveedorId: '', rubro: '', detalle: '', costo: '', adicionalOn: false, adicional: '', valor: '', notas: '', incluido: true })
const formItem = reactive(formItemVacio())
const guardandoItem = ref(false)
const errItem = reactive({})

// Valor presupuesto = costo + adicional (el adicional solo cuenta si el switch está activo).
const presupuestoItem = computed(() => {
  const costo = evaluarFormula(formItem.costo) || 0
  const adicional = formItem.adicionalOn ? (evaluarFormula(formItem.adicional) || 0) : 0
  return costo + adicional
})

// El valor final sigue al presupuesto (costo + adicional) hasta que el usuario lo
// edite a mano: ahí queda fijo (precio especial al cliente).
const valorEditado = ref(false)

function toggleAdicional() {
  formItem.adicionalOn = !formItem.adicionalOn
  if (!formItem.adicionalOn) formItem.adicional = ''
  sugerirFinal()
}
// Sugerir valor final = presupuesto, salvo que el usuario ya lo haya editado.
function sugerirFinal() {
  if (!valorEditado.value && presupuestoItem.value > 0) {
    formItem.valor = String(presupuestoItem.value)
  }
}
// Marca el valor final como editado manualmente (deja de auto-sugerirse).
function onValorInput() {
  valorEditado.value = formItem.valor !== ''
  delete errItem.valor
  sugerirFinal()
}

// Al elegir proveedor, autocompletar el rubro si el proveedor tiene uno.
function onProveedorItem() {
  const p = proveedores.value.find((x) => x.id === formItem.proveedorId)
  if (p?.rubro?.nombre) {
    formItem.rubro = p.rubro.nombre
    delete errItem.rubro
  }
}

const modoVarios = ref(false)
let keyVarios = 0
const filaVariosVacia = () => ({ key: keyVarios++, detalle: '', valor: '' })
const filasVarios = ref([filaVariosVacia()])

function enfocarVarios(id) {
  nextTick(() => document.querySelector(`[data-varios="${id}"]`)?.focus())
}
function siguienteFilaVarios(i) {
  if (i === filasVarios.value.length - 1) filasVarios.value.push(filaVariosVacia())
  enfocarVarios(`d${i + 1}`)
}

async function guardarVarios() {
  Object.keys(errItem).forEach((k) => delete errItem[k])
  const filas = filasVarios.value.filter((f) => f.detalle.trim() || evaluarFormula(f.valor))
  if (!soloHonorarios.value && !formItem.rubro.trim()) errItem.rubro = 'Elegí o escribí un rubro.'
  if (!filas.length) errItem.varios = 'Cargá al menos un renglón.'
  if (Object.keys(errItem).length) return

  guardandoItem.value = true
  try {
    const rubroId = await db.resolverRubroId(formItem.rubro)
    for (const f of filas) {
      const valor = evaluarFormula(f.valor) || 0
      const formula = formulaDe(f.valor)
      await db.crearItem({
        obra_id: obraId,
        fecha: fechaHoy,
        rubro_id: rubroId,
        proveedor_id: formItem.proveedorId || null,
        detalle: f.detalle.trim() || null,
        valor_proveedor: valor,
        valor_presupuesto: valor,
        valor_final: valor,
        formula_costo: formula,
        formula_final: formula,
        moneda: 'ARS',
        moneda_proveedor: 'ARS',
        incluido: valor !== 0,
      })
    }
    filasVarios.value = [filaVariosVacia()]
    enfocarVarios('d0')
    await Promise.all([cargarItems(), cargarControl(), cargarConvergencia()])
  } catch (e) {
    errItem.varios = 'No se pudo guardar. Revisá la tabla y reintentá.'
    console.error(e)
  } finally {
    guardandoItem.value = false
  }
}

function abrirAltaItem() {
  editandoItemId.value = null
  filasVarios.value = [filaVariosVacia()]
  Object.assign(formItem, formItemVacio())
  valorEditado.value = false
  Object.keys(errItem).forEach((k) => delete errItem[k])
  itemFormOpen.value = true
}
function editarItem(it) {
  editandoItemId.value = it.id
  modoVarios.value = false
  const adicional = Number(it.valor_presupuesto) - Number(it.valor_proveedor)
  Object.assign(formItem, {
    proveedorId: it.proveedor_id || '',
    rubro: it.rubro?.nombre || '',
    detalle: it.detalle || '',
    costo: it.formula_costo ?? String(it.valor_proveedor ?? ''),
    adicionalOn: adicional !== 0,
    adicional: it.formula_adicional ?? (adicional === 0 ? '' : String(adicional)),
    valor: it.formula_final ?? String(it.valor_final ?? ''),
    notas: it.notas || '',
    incluido: it.incluido,
  })
  valorEditado.value = Number(it.valor_final) !== Number(it.valor_presupuesto)
  Object.keys(errItem).forEach((k) => delete errItem[k])
  itemFormOpen.value = true
}
function cancelarItem() {
  editandoItemId.value = null
  Object.assign(formItem, formItemVacio())
  valorEditado.value = false
  Object.keys(errItem).forEach((k) => delete errItem[k])
  itemFormOpen.value = false
}

async function agregarItem() {
  if (modoVarios.value && !editandoItemId.value) return guardarVarios()
  Object.keys(errItem).forEach((k) => delete errItem[k])
  if (!soloHonorarios.value && !formItem.rubro.trim()) errItem.rubro = 'Elegí o escribí un rubro.'
  if (formItem.incluido && !(evaluarFormula(formItem.valor) > 0)) errItem.valor = 'Ingresá un valor mayor a cero.'
  if (Object.keys(errItem).length) return

  guardandoItem.value = true
  try {
    const rubroId = await db.resolverRubroId(formItem.rubro)
    const final = evaluarFormula(formItem.valor) || 0
    const costo = soloHonorarios.value ? final : evaluarFormula(formItem.costo) || 0
    const presupuesto = soloHonorarios.value ? final : presupuestoItem.value
    const payload = {
      rubro_id: rubroId,
      proveedor_id: formItem.proveedorId || null,
      detalle: formItem.detalle.trim() || null,
      valor_proveedor: costo,
      valor_presupuesto: presupuesto,
      valor_final: final,
      formula_costo: formulaDe(soloHonorarios.value ? formItem.valor : formItem.costo),
      formula_adicional: !soloHonorarios.value && formItem.adicionalOn ? formulaDe(formItem.adicional) : null,
      formula_final: formulaDe(formItem.valor),
      notas: formItem.notas.trim() || null,
      moneda: 'ARS',
      moneda_proveedor: 'ARS',
      incluido: formItem.incluido,
    }
    const esAlta = !editandoItemId.value
    if (esAlta) {
      await db.crearItem({ obra_id: obraId, fecha: fechaHoy, ...payload })
    } else {
      await db.actualizarItem(editandoItemId.value, payload)
    }
    // En un alta el form queda abierto con el mismo rubro y proveedor, para cargar la
    // siguiente tarea del mismo gremio de corrido.
    const { rubro, proveedorId } = formItem
    editandoItemId.value = null
    Object.assign(formItem, formItemVacio(), esAlta ? { rubro, proveedorId } : {})
    valorEditado.value = false
    itemFormOpen.value = esAlta
    if (esAlta) nextTick(() => costoInput.value?.focus())
    await Promise.all([cargarItems(), cargarControl(), cargarConvergencia()])
  } catch (e) {
    errItem.valor = 'No se pudo guardar. Reintentá.'
    console.error(e)
  } finally {
    guardandoItem.value = false
  }
}

// Tooltip del renglón con las fórmulas del ítem. En "varios ítems" costo y final comparten fórmula.
function tituloFormulas(it) {
  const lineas = [
    it.formula_costo && it.formula_costo !== it.formula_final && `Costo: =${it.formula_costo}`,
    it.formula_adicional && `Adicional: =${it.formula_adicional}`,
    it.formula_final && `Valor final: =${it.formula_final}`,
  ].filter(Boolean)
  return lineas.length ? lineas.join('\n') : null
}

async function toggleIncluido(it) {
  try {
    await db.actualizarItem(it.id, { incluido: !it.incluido })
    await Promise.all([cargarItems(), cargarControl(), cargarConvergencia()])
  } catch (e) {
    console.error(e)
  }
}

const borrandoItemId = ref(null)
const itemABorrar = ref(null)
function borrarItem(it) {
  itemABorrar.value = it
}
async function confirmarBorrarItem() {
  const it = itemABorrar.value
  if (!it) return
  borrandoItemId.value = it.id
  try {
    await db.eliminarItem(it.id)
    if (editandoItemId.value === it.id) cancelarItem()
    await Promise.all([cargarItems(), cargarControl(), cargarConvergencia()])
    itemABorrar.value = null
  } catch (e) {
    console.error(e)
  } finally {
    borrandoItemId.value = null
  }
}

// ─── Retiros: convergencia al reparto de la obra ───────────────────────────
// Socias con columna en la tabla/form: las activas en la obra + las que ya tengan retiros.
const sociasRetiro = computed(() => {
  const activas = sociasDeObra(obra.value).map((s) => s.key)
  return SOCIAS.filter((s) => activas.includes(s.key) || retiros.value.some((r) => Number(r[`monto_${s.key}`])))
})
function montoSocia(r, key) {
  return Number(r[`monto_${key}`] || 0) * Number(r.tipo_cambio)
}
function totalRetiro(r) {
  return SOCIAS.reduce((a, s) => a + montoSocia(r, s.key), 0)
}
const cvg = computed(() => ({
  ganancia_cobrada_ars: Number(convergencia.value?.ganancia_cobrada_ars ?? 0),
  disponible_retiro_ars: Number(convergencia.value?.disponible_para_retirar_ars ?? 0),
}))
// Por socia activa: split, retirado y target (= ganancia cobrada × split).
const reparto = computed(() => {
  const activas = sociasDeObra(obra.value)
  return activas.map((s) => {
    // Sin override: reparto parejo entre las activas.
    const split = Number(obra.value[`split_${s.key}_override`] ?? 1 / activas.length)
    const retirado = retiros.value.reduce((a, r) => a + montoSocia(r, s.key), 0)
    const target = cvg.value.ganancia_cobrada_ars * split
    const width = (target ? Math.min(100, Math.max(0, (retirado / target) * 100)) : 0) + '%'
    return { ...s, split, retirado, target, width }
  })
})
// Para emparejar: la que más retiró respecto de su split marca el ritmo; al resto le falta
// llegar a ese mismo ritmo (ritmo × split − retirado).
const faltantes = computed(() => {
  const conSplit = reparto.value.filter((s) => s.split)
  const ritmo = Math.max(0, ...conSplit.map((s) => s.retirado / s.split))
  return conSplit
    .map((s) => ({ nombre: s.nombre, falta: Math.round(ritmo * s.split - s.retirado) }))
    .filter((s) => Math.sign(s.falta) === 1)
})
const textoFaltantes = computed(() => faltantes.value.map((f) => `${f.nombre} debería retirar ${fmt(f.falta)} más`).join(' y '))

const retiroFormOpen = ref(false)
const guardandoRetiro = ref(false)
const editandoRetiroId = ref(null)
// Total a retirar + reparto editable: al tipear el total, prellena según el split de la obra.
const formRetiroVacio = () => ({ total: '', montos: {}, fecha: fechaHoy })
const formRetiro = reactive(formRetiroVacio())
function repartirTotal() {
  const t = Number(formRetiro.total) || 0
  const activas = reparto.value
  let asignado = 0
  activas.forEach((s, i) => {
    // La última se lleva el resto para que la suma dé exacto el total.
    const monto = i === activas.length - 1 ? t - asignado : Math.round(t * s.split * 100) / 100
    asignado += monto
    formRetiro.montos[s.key] = t ? String(monto) : ''
  })
  delete errRetiro.monto
}
const errRetiro = reactive({})

function abrirAltaRetiro() {
  editandoRetiroId.value = null
  Object.assign(formRetiro, formRetiroVacio())
  Object.keys(errRetiro).forEach((k) => delete errRetiro[k])
  retiroFormOpen.value = true
}
function editarRetiro(r) {
  editandoRetiroId.value = r.id
  Object.assign(formRetiro, {
    total: String(SOCIAS.reduce((a, s) => a + (Number(r[`monto_${s.key}`]) || 0), 0)),
    montos: Object.fromEntries(SOCIAS.map((s) => [s.key, String(Number(r[`monto_${s.key}`]) || 0)])),
    fecha: r.fecha,
  })
  Object.keys(errRetiro).forEach((k) => delete errRetiro[k])
  retiroFormOpen.value = true
}
function cancelarRetiro() {
  editandoRetiroId.value = null
  Object.assign(formRetiro, formRetiroVacio())
  Object.keys(errRetiro).forEach((k) => delete errRetiro[k])
  retiroFormOpen.value = false
}

async function registrarRetiro() {
  Object.keys(errRetiro).forEach((k) => delete errRetiro[k])
  const montos = Object.fromEntries(SOCIAS.map((s) => [`monto_${s.key}`, Number(formRetiro.montos[s.key]) || 0]))
  if (!Object.values(montos).some((m) => Math.sign(m) === 1)) errRetiro.monto = 'Ingresá un monto para al menos una persona.'
  if (!formRetiro.fecha) errRetiro.fecha = 'Elegí la fecha.'
  if (Object.keys(errRetiro).length) return

  guardandoRetiro.value = true
  try {
    const payload = {
      fecha: formRetiro.fecha,
      ...montos,
      moneda: 'ARS',
      tipo_cambio: 1,
    }
    if (editandoRetiroId.value) {
      await db.actualizarRetiro(editandoRetiroId.value, payload)
    } else {
      await db.crearRetiro({ obra_id: obraId, ...payload })
    }
    editandoRetiroId.value = null
    Object.assign(formRetiro, formRetiroVacio())
    retiroFormOpen.value = false
    await Promise.all([cargarRetiros(), cargarConvergencia(), cargarControl(), cargarMovimientos()])
  } catch (e) {
    errRetiro.monto = 'No se pudo guardar. Reintentá.'
    console.error(e)
  } finally {
    guardandoRetiro.value = false
  }
}

const borrandoRetiroId = ref(null)
async function borrarRetiro(r) {
  if (!confirm('¿Borrar este retiro? No se puede deshacer.')) return
  borrandoRetiroId.value = r.id
  try {
    await db.eliminarRetiro(r.id)
    if (editandoRetiroId.value === r.id) cancelarRetiro()
    await Promise.all([cargarRetiros(), cargarConvergencia(), cargarControl(), cargarMovimientos()])
  } catch (e) {
    console.error(e)
  } finally {
    borrandoRetiroId.value = null
  }
}

// Exportar: arma el documento oculto correspondiente y dispara el diálogo de
// guardar PDF del navegador. docActivo decide cuál .solo-print se muestra.
const itemsExport = ref([])
const exportando = ref(false)
const docActivo = ref('presupuesto')
const proveedorReporteId = ref('')

// Reportes de pagos derivados de los movimientos ya cargados.
const cobros = computed(() =>
  [...movimientos.value]
    .filter((m) => m.tipo === 'cobro_cliente')
    .sort((a, b) => a.fecha.localeCompare(b.fecha)),
)
const pagosProveedores = computed(() =>
  [...movimientos.value]
    .filter((m) => m.tipo === 'pago_proveedor')
    .sort((a, b) => a.fecha.localeCompare(b.fecha)),
)

// Monto en ARS de un movimiento (USD ya viene con tipo_cambio cargado al mover).
function montoArs(m) {
  return Number(m.monto) * Number(m.tipo_cambio)
}
// El medio se guarda en minúscula ("efectivo"); se muestra capitalizado.
function fmtMedio(medio) {
  return medio ? medio.charAt(0).toUpperCase() + medio.slice(1) : '—'
}

const filasCobros = computed(() =>
  cobros.value.map((m) => ({
    fecha: fmtFecha(m.fecha),
    medio: fmtMedio(m.medio_pago),
    monto: montoArs(m),
  })),
)
const filasPagos = computed(() =>
  pagosProveedores.value.map((m) => ({
    fecha: fmtFecha(m.fecha),
    proveedor: m.proveedor?.nombre || '—',
    medio: fmtMedio(m.medio_pago),
    monto: montoArs(m),
  })),
)
const totalCobros = computed(() => cobros.value.reduce((a, m) => a + montoArs(m), 0))
const totalPagos = computed(() => pagosProveedores.value.reduce((a, m) => a + montoArs(m), 0))

// Detalle de un proveedor: sus items presupuestados + sus pagos + saldo.
const proveedorReporte = computed(() => proveedores.value.find((p) => p.id === proveedorReporteId.value) || null)
const itemsDelProveedor = computed(() =>
  items.value
    .filter((it) => it.proveedor_id === proveedorReporteId.value)
    .map((it) => ({ rubro: it.rubro?.nombre || '—', detalle: it.detalle || '—', monto: Number(it.valor_proveedor_ars || 0) })),
)
const pagosDelProveedor = computed(() =>
  pagosProveedores.value
    .filter((m) => m.proveedor_id === proveedorReporteId.value)
    .map((m) => ({ fecha: fmtFecha(m.fecha), medio: fmtMedio(m.medio_pago), monto: montoArs(m) })),
)
const presupuestadoProveedor = computed(() => itemsDelProveedor.value.reduce((a, r) => a + r.monto, 0))
const pagadoProveedor = computed(() => pagosDelProveedor.value.reduce((a, r) => a + r.monto, 0))

async function exportarDoc(tipo) {
  if (exportando.value) return
  exportando.value = true
  docActivo.value = tipo
  const tituloOriginal = document.title
  const base = obra.value?.slug || obra.value?.nombre_direccion || 'reporte'
  const sufijo = {
    presupuesto: { todos: 'presupuesto', totales: 'presupuesto-totales', ninguno: 'presupuesto-sin-valores' }[montosExport.value],
    cobros: 'pagos-recibidos',
    pagos: 'pagos-proveedores',
    proveedor: `proveedor-${proveedorReporte.value?.nombre || ''}`,
  }[tipo]
  try {
    if (tipo === 'presupuesto') itemsExport.value = await db.getPresupuestoCliente(obraId)
    document.title = `${base}-${sufijo}`
    await nextTick()
    window.print()
  } catch (e) {
    console.error(e)
  } finally {
    document.title = tituloOriginal
    exportando.value = false
  }
}
// Compat: el botón del presupuesto sigue llamando exportar().
const exportar = () => exportarDoc('presupuesto')

const exportMenu = ref(null)
function cerrarMenu() {
  if (exportMenu.value) exportMenu.value.open = false
}
// Cerrar el menú al hacer click fuera de él.
function onClickFuera(e) {
  if (exportMenu.value?.open && !exportMenu.value.contains(e.target)) cerrarMenu()
}
onMounted(() => document.addEventListener('click', onClickFuera))
onBeforeUnmount(() => document.removeEventListener('click', onClickFuera))
function elegirExport(tipo, montos = 'todos') {
  cerrarMenu()
  montosExport.value = montos
  exportarDoc(tipo)
}
function exportarProveedor(id) {
  if (!id) return
  cerrarMenu()
  exportarDoc('proveedor')
}

// Al cambiar de tab: conservar lo escrito, pero limpiar errores y cerrar forms abiertos
function cambiarTab(id) {
  tab.value = id
  Object.keys(errMov).forEach((k) => delete errMov[k])
  Object.keys(errItem).forEach((k) => delete errItem[k])
  Object.keys(errRetiro).forEach((k) => delete errRetiro[k])
  cajaFormOpen.value = false
  itemFormOpen.value = false
  retiroFormOpen.value = false
}
</script>

<style scoped>
/* Documentos de export: ocultos en pantalla, el @media print global los muestra */
.solo-print { display: none; }

/* Menú de exportación (details/summary nativo estilado como dropdown) */
.export-menu { position: relative; }
.export-menu > summary { list-style: none; cursor: pointer; }
.export-menu > summary::-webkit-details-marker { display: none; }
.export-menu[open] > summary { background: var(--accent-hover, var(--accent)); }
.export-menu__panel {
  width: 260px;
  display: flex;
  flex-direction: column;
  gap: 4px;
  position: absolute;
  top: calc(100% + 6px);
  right: 0;
  z-index: 20;
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: var(--radius-lg);
  box-shadow: var(--shadow);
  padding: 8px;
}
.export-menu__item {
  width: 100%;
  text-align: left;
  background: none;
  border: none;
  border-radius: var(--radius-sm);
  font-size: 15px;
  color: var(--ink);
  cursor: pointer;
  padding: 9px 12px;
}
.export-menu__item:hover { background: var(--surface-raised); color: var(--accent); }
.export-menu__sep { border-top: 1px solid var(--border-subtle); margin: 4px 0; }
.export-menu__label {
  font-size: 12px;
  text-transform: uppercase;
  letter-spacing: 0.04em;
  color: var(--ink-muted);
  padding: 4px 12px 2px;
}

/* Bloque de control contable (réplica del Excel): 5 saldos + fila Control que cierra en 0 */
.control {
  margin: 0 0 28px;
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: var(--radius-lg);
  overflow: hidden;
}
.control__rows { display: flex; flex-direction: column; }
.control__row {
  display: flex; justify-content: space-between; align-items: center; gap: 16px;
  border-bottom: 1px solid var(--border-subtle);
  padding: 13px 22px;
}
.control__label { font-size: 15px; color: var(--ink); }
.control__value { font-size: 16px; }
.control__total {
  display: flex; justify-content: space-between; align-items: center; gap: 16px;
  background: var(--accent-subtle);
  padding: 15px 22px;
}
.control__total .control__label { font-weight: 700; text-transform: uppercase; letter-spacing: 0.03em; font-size: 14px; }
.control__total .control__value { font-size: 18px; font-weight: 600; }
.control__total--ok { background: var(--positive-bg); color: var(--positive); }
.control__total--ok .control__value { color: var(--positive); }
.control__total--error { background: var(--negative-bg); color: var(--negative); }
.control__total--error .control__value { color: var(--negative); }
.control__flag {
  margin-left: 10px; font-size: 12px; font-weight: 600; letter-spacing: 0;
  text-transform: none; color: var(--negative);
}

/* Equivalente en pesos debajo del monto en USD (columna Monto) */
.monto-equiv { display: block; font-size: 13px; color: var(--ink-muted); margin-top: 2px; }
/* Equivalente en pesos previsualizado bajo el campo Valor dólar */
.field-hint { font-size: 13px; color: var(--ink-muted); margin-top: 4px; }

/* Acciones por fila (editar / borrar) */
.cell-acciones { width: 1%; white-space: nowrap; text-align: right; }
.cell-acciones__inner { display: inline-flex; align-items: center; gap: 4px; }
.icon-btn {
  display: flex; align-items: center; justify-content: center;
  background: transparent; border: none; color: var(--ink-muted);
  cursor: pointer; transition: color 150ms var(--ease-out); padding: 6px;
}
.zoom-select { width: 96px; }
.zoom-select :deep(.field) { height: 36px; font-size: 14px; }
.panel--presupuesto:fullscreen { overflow-y: auto; border-radius: 0; border: none; }
.table .icon-btn { padding: 2px 5px; }
.icon-btn:hover { color: var(--ink); }
.icon-btn--danger:hover { color: var(--negative); }
.icon-btn:disabled { opacity: 0.4; cursor: default; }
.row--editando { background: var(--accent-subtle); }

.tabs { display: flex; gap: 4px; border-bottom: 1px solid var(--border); margin-bottom: 24px; }
.tab {
  position: relative;
  padding: 14px 22px 16px;
  background: transparent;
  border: none;
  font-family: inherit;
  font-size: 16px;
  font-weight: 600;
  color: var(--ink-muted);
  cursor: pointer;
  transition: color 150ms var(--ease-out);
}
.tab::after {
  content: ''; position: absolute; left: 22px; right: 22px; bottom: -1px; height: 2px;
  background: var(--accent); border-radius: 2px; transform: scaleX(0);
  transition: transform 200ms var(--ease-out);
}
.tab:hover { color: var(--ink); }
.tab--active { color: var(--accent); }
.tab--active::after { transform: scaleX(1); }

.tabpanel { display: flex; flex-direction: column; gap: 16px; }

.reparto { padding: 20px 22px; display: flex; flex-direction: column; gap: 18px; }
.reparto__top { display: flex; align-items: baseline; justify-content: space-between; gap: 20px; flex-wrap: wrap; }
.reparto__stats { display: flex; gap: 24px; }
.reparto__stat { font-size: 13px; color: var(--ink-muted); }
.reparto__stat strong { margin-left: 6px; font-size: 16px; font-weight: 500; color: var(--ink); }
.reparto__bars { display: flex; flex-direction: column; gap: 16px; }
.reparto__bars .progress { padding: 0; }
.reparto__bars .progress + .progress { border-top: none; }
.progress__target { color: var(--ink-faint); }
.reparto__note {
  padding: 11px 14px;
  background: var(--warning-bg);
  border-radius: var(--radius-sm);
  font-size: 14px;
  color: var(--warning);
}
.reparto__note strong { font-weight: 600; }
.reparto__note--ok { background: var(--positive-bg); color: var(--positive); }

.panel__head.split { display: flex; align-items: center; justify-content: space-between; }
.panel__head-actions { display: flex; align-items: center; gap: 16px; }
.toggle-prov { display: flex; align-items: center; gap: 8px; font-size: 13px; color: var(--ink-muted); user-select: none; }
.btn--sm { height: 36px; padding: 0 14px; font-size: 14px; }

.mov-form {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 16px 20px;
  padding: 18px;
  border-bottom: 1px solid var(--border-subtle);
}
.col-submit { grid-column: 1 / -1; display: flex; align-items: flex-end; justify-content: flex-end; }
.field-group--full { grid-column: 1 / -1; }
.field-error--full { grid-column: 1 / -1; margin-top: -8px; }

/* Monto con toggle de moneda integrado */
.monto-input { position: relative; display: flex; }
.monto-input .field { width: 100%; padding-right: 52px; }
.moneda-toggle {
  position: absolute;
  top: 50%;
  right: 5px;
  transform: translateY(-50%);
  min-width: 42px;
  height: 30px;
  background: var(--surface-raised);
  border: 1px solid var(--border);
  border-radius: var(--radius-sm);
  font-family: var(--font-mono);
  font-size: 14px;
  font-weight: 500;
  color: var(--ink-muted);
  cursor: pointer;
  transition: background 120ms var(--ease-out), color 120ms var(--ease-out);
}
.moneda-toggle--on { background: var(--accent); border-color: var(--accent); color: var(--surface); }

/* Switch de Adicional (label + toggle en la misma fila) */
.label-row { display: flex; justify-content: space-between; align-items: center; margin-bottom: 8px; }
.label-row .label { margin-bottom: 0; }

/* Form de ítem de presupuesto */
.item-form {
  display: flex;
  flex-direction: column;
  gap: 18px;
  padding: 18px;
  border-bottom: 1px solid var(--border-subtle);
}
.item-form__row { display: grid; grid-template-columns: 1fr; gap: 16px 20px; }
.item-form__row--2 { grid-template-columns: 1fr 1fr; }

/* Debo negativo = se pagó de más, hay que pedirle al cliente. Resaltado fuerte. */
.debo-exceso { color: var(--negative); font-weight: 700; }

/* La cuenta: costo + adicional = valor final, en una tira con operadores */
.item-form__money {
  display: flex;
  flex-direction: column;
  gap: 12px;
  background: var(--surface-raised);
  border: 1px solid var(--border-subtle);
  border-radius: var(--radius);
  padding: 16px;
  margin: 0;
}
.money-row {
  display: grid;
  grid-template-columns: 1fr auto 1fr auto 1fr;
  align-items: end;
  gap: 12px;
}
.money-op {
  font-family: var(--font-mono);
  font-size: 18px;
  color: var(--ink-faint);
  padding-bottom: 11px;
}
.field--off { color: var(--ink-faint); background: var(--surface-raised); }
.money-note {
  display: flex;
  flex-direction: column;
  gap: 3px;
  font-size: 13px;
  color: var(--ink-muted);
  line-height: 1.4;
}
.money-note strong { color: var(--ink); font-weight: 600; }
.item-form__actions { display: flex; justify-content: flex-end; align-items: center; gap: 20px; }
.varios { display: flex; flex-direction: column; gap: 8px; }
.varios__fila { display: grid; grid-template-columns: 1fr 200px 32px; align-items: center; gap: 12px; }
.varios__quitar { height: 32px; border: none; background: none; color: var(--ink-faint); font-size: 20px; cursor: pointer; }
.varios__quitar:hover:not(:disabled) { color: var(--negative); }
.varios__quitar:disabled { opacity: 0.3; cursor: default; }

.cell-strong { font-weight: 600; color: var(--ink); }
.cell-nowrap { white-space: nowrap; }
.cell-muted { color: var(--ink-muted); }
.cell-lineas { white-space: pre-line; }
.field--area { field-sizing: content; height: auto; min-height: 88px; max-height: 320px; padding: 10px 13px; line-height: 1.45; resize: none; }
.cell-medio { display: block; font-size: 13px; color: var(--ink-faint); text-transform: capitalize; margin-top: 2px; }
.table tfoot td { padding: 10px 14px; border-top: 1px solid var(--border); background: var(--surface-raised); }
.cell-total-label { font-size: 12px; font-weight: 600; text-transform: uppercase; letter-spacing: 0.05em; color: var(--ink-muted); }
.cell-total { font-weight: 600; font-size: 16px; color: var(--ink); }
.row--apagado td:not(.cell-acciones) { opacity: 0.45; }
/* Subtotal como suma, no como título: sin fondo, alineado a la derecha junto al monto */
.row--subtotal td { font-weight: 600; }
.table tbody tr:has(+ .row--repite) td { border-bottom-color: transparent; }
.cell-subtotal-label { text-align: right; font-weight: 500; color: var(--ink-muted); }

@media (max-width: 560px) {
  .mov-form { grid-template-columns: 1fr; }
  .item-form__row--2 { grid-template-columns: 1fr; }
  .money-row { grid-template-columns: 1fr; }
  .money-op { display: none; }
}
</style>
