# Planificador de Fábrica: diseño

Para: los agentes que implementan `src_new` y Fran. Versión del 22/12/2026.

**Objetivo.** Saber qué necesita la planta, sobre los datos de BC: qué embotellar y cuándo (plan y tablero), qué granel elaborar, cuánto y cuándo, y qué insumos faltan y cuándo hay que comprarlos. Las reglas de cálculo salen de Node y la solución está hecha con objetos de BC. Las pantallas son 100 % JS.

**Identidad.** Prefijo **PLF** en objetos y en los campos de tableext. Namespace `AntonioNadal.PlanificadorFabrica`. IDs 53000–53999. Debe poder convivir con `Planificador` (PLN, 52000–52999).

---

## 1. Flujo de punta a punta

```
Movs. producto (ventas) ──► PREVISIÓN (motor) ──► PLF Prevision Semanal (producto × semana ISO)
                                                         │
Stock, pedidos de venta, pedidos de ensamblado abiertos ─┤
Parámetros de reposición del producto, formato ──────────┤
                                                         ▼
                                    MPS ──► PLF Plan Semanal (producto × semana: propuesta, imputada, stock proyectado)
                                                         │  lo pendiente = propuesta − imputada
                                                         ▼
                 SECUENCIACIÓN (línea × día, capacidad del recurso, formato, granel)
                     ──► PLF Fabricacion (propuestas con día y línea) ──► [Crear] Pedidos de ensamblado (Embotellado)
                                                         │
     Fabricaciones = pedidos de ensamblado abiertos + propuestas con día + lo pendiente del plan sin día
                                                         ▼
     CÁLCULO DE MATERIAL (una sola pasada por día y por nivel)
        ├─ GRANELES: saldo diario por granel → qué elaborar, cuánto y qué día ──► [Crear] Pedidos de ensamblado (Elaboración)
        ├─ INSUMOS: necesidad, recepciones y neto por semana → cuánto comprar y fecha de pedido (plazos de BC)
        └─ SEMÁFORO de cada fabricación (hay / llega compra / falta elaborar / falta)
```

Un único cálculo de material da las tres respuestas: graneles, insumos y semáforo. Así no se contradicen entre sí.

---

## 2. Datos de entrada y de dónde salen

| Dato | Origen en BC (estándar salvo que diga «propio») |
|---|---|
| Hoy | `WorkDate()` |
| Semanas, días, semana ISO | Tabla virtual `Date`, `Date2DWY`/`DWY2Date` |
| Día laborable | `Calendar Management.IsNonworkingDay` sobre `Company Information."Base Calendar Code"` (con sus cambios) |
| Almacén de planta | Propio: `PLF Configuracion."Almacen"` (uno solo) |
| Universo del plan | `Item."Clase de articulo"` = Prod. Propio, `"Estado Producto"` = Activo, `Blocked` = false y propio `"PLF Excluir Plan"` = false |
| Granel / producto propio / insumo | `Item."Clase de articulo"`: Granel / Prod. Propio / el resto |
| Fabricable | Clase Prod. Propio o Granel **y** `Item."Assembly BOM"` (FlowField) |
| Se compra (MPS no propone) | `Item."Replenishment System"` = Purchase |
| Stock | `Item.Inventory` con `"Location Filter"` = almacén |
| Pedidos de venta pendientes | `Item."Qty. on Sales Order"` con `"Location Filter"` (en unidad base) |
| Compras pendientes | `Purchase Line`: Order, Type Item, `"Location Code"`, `"Outstanding Qty. (Base)"`, `"Expected Receipt Date"` |
| Fabricaciones abiertas | `Assembly Header` (Order): `"Item No."`, `"Location Code"`, `"Due Date"`, `"Starting Date"`, `"Remaining Quantity (Base)"`, `"Linea Fabricacion"` (AND, Code[3]), `"Tipo documento"` (AND) |
| Consumo de las fabricaciones abiertas | `Assembly Line`: Type Item, `"No."`, `"Due Date"`, `"Remaining Quantity (Base)"`, `"Location Code"`. Se lee la línea real, no se vuelve a explotar la L.M. |
| L.M. de lo que aún no es pedido de ensamblado | `BOM Component` (`"Parent Item No."`, Type Item, `"Quantity per"`, `"Unit of Measure Code"`) pasada a unidad base con `Unit of Measure Management.GetQtyPerUnitOfMeasure` |
| Stock fijo | `Item."Reordering Policy"` = Fixed Reorder Qty., `"Reorder Point"`, `"Reorder Quantity"` |
| Reposición de graneles e insumos | `"Safety Stock Quantity"`, `"Minimum Order Quantity"`, `"Order Multiple"`: de la `Stockkeeping Unit` del almacén si existe; si no, del `Item` |
| Plazos y fecha de pedido / inicio | `Lead-Time Management`: `PurchaseLeadTime`, `ManufacturingLeadTime`, `GetPlannedEndingDate`, `GetPlannedStartingDate` |
| Ventas históricas | `Item Ledger Entry`: `"Entry Type"` = Sale, `"Posting Date"`, `Quantity` (query propia) |
| Líneas de embotellado | `Resource` (`Type` = Machine, `"Resource Group No."` = grupo de la configuración); código ≤ 3 caracteres para que quepa en `"Linea Fabricacion"` |
| Minutos de una línea en un día | `Resource.Capacity` (FlowField sobre `Res. Capacity Entry`) con `"Date Filter"` = día, × 60 × % útil; 0 si el calendario de la empresa dice no laborable |
| Formato (línea, velocidad, seguridad/cobertura, fabricaciones anuales, límite de bajo pedido) | Propio: tabla `PLF Formato` + `Item."PLF Cod. Formato"` |
| Temporada de cada semana | Propio: `PLF Semana Temporada` (semana 1–53 → Alta/Baja) |
| Bajo pedido forzado/excluido | Propio: `Item."PLF Accion Bajo Pedido"` |
| Origen y orden en el día de un pedido de ensamblado | Propio: `Assembly Header."PLF Origen"`, `"PLF Con Dia"`, `"PLF Orden Dia"` |
| Semana cancelada por el planificador | Propio: `PLF Plan Semanal."Propuesta Cancelada"` |

No se usan ni Production Forecast, ni la hoja de planificación, ni `Item Availability Forms Mgt` (la pasada propia la sustituye para que todo cuadre).

---

## 3. Reglas de cálculo

### 3.1 Previsión (codeunit Motor Prevision)
1. Serie semanal ISO por producto del universo: −`Quantity` de los movimientos de venta (ventas menos devoluciones), negativos a 0. No se escribe la semana en curso. La historia son las «Semanas historia» de la configuración.
2. **Nivel** = suma de las últimas 52 semanas. **Tendencia**: G2 = últimas 52 / 52 anteriores y G1 = 52 anteriores / las 52 de antes, solo si el producto ya vendía. G = (G1 + 2·G2)/3, o la que exista. Factor = acotar(1 + amortiguación·(G − 1), crecimiento mín., crecimiento máx.).
3. **Perfil**: peso de cada clave de semana = venta / días hábiles de esa semana en las últimas 52. Clave `w<semana>` o, alrededor de la Pascua, `p-2…p+1` (Pascua por Gauss, en `PLF Calendario`). Cuota = peso · hábiles / Σ del año, mezclada con el perfil del grupo (peso configurable). Un cero estructural propio no se mezcla.
4. **Base** = nivel · factor · cuota, redondeada a 2 decimales y ≥ 0, en **todas** las semanas del horizonte.
5. **Ajuste** (`PLF Ajuste Prevision`): manda el eje más concreto (Producto > Familia [`Item."Tipo Familia"`] > Todos), con vigencia desde/hasta la semana. Un factor multiplica la base. Una «Cantidad anual» > 0 sustituye la base por esa cantidad repartida con el perfil del grupo: es lo que se usa para productos nuevos.

### 3.2 MPS (codeunit Calculo Plan) por producto y semana del horizonte
- **Stock inicial** = stock en el almacén.
- **Imputada (FI)** = Σ `Remaining Quantity (Base)` de sus pedidos de ensamblado abiertos en el almacén, por semana ISO de `Due Date`. Los **vencidos** (`Due Date` < hoy) no cuentan; se enseñan aparte como «Fab. vencida». Un pedido de ensamblado cuenta igual sea manual o del planificador (decisión de Fran del 22/12/2026).
- Orden de las políticas:
  1. **Se compra** → propuesta 0.
  2. **Stock fijo**: si el stock al empezar la semana < `Reorder Point` y la semana no está cancelada, se propone `Reorder Quantity`.
  3. **Bajo pedido** (acción Forzada, o Automática con previsión anual < límite del formato): solo la primera semana. Se propone la falta = `Qty. on Sales Order` − max(stock, 0), si es > 0 y no hay FI posterior que cancele.
  4. **Cobertura**: semanas de seguridad y de cobertura según la temporada (del formato o, si valen 0, de la configuración). Si Σprev(seguridad) > 0 y > stock, se propone max(lote mínimo, Σprev(cobertura) − stock). Lote mínimo = previsión anual / fabricaciones anuales del formato (divisor 1 si es 0).
- **Efectiva** = FI si la semana tiene FI; si no, la propuesta. **Stock siguiente** = stock + efectiva − previsión.
- Se guarda «Detalle propuesta»: el texto de la regla que decidió. Se ve bajo demanda.

### 3.3 Secuenciación (codeunit Secuenciador puro + Gestion Secuenciacion)
- **Ventana**: N semanas desde la semana del siguiente día laborable; si la primera semana con pendiente es anterior, la ventana se alarga. Las propuestas empiezan mañana.
- **Grupos**: uno por producto con lo pendiente (propuesta − imputada > 0, sin cancelar) de las semanas de la ventana. Se guarda la semana más temprana, si hay falta de pedido de venta y si hay déficit (stock proyectado < 0).
- **Huecos**: línea del formato × día con minutos > 0. Los pedidos de ensamblado con día y línea ya ocupan su hueco (minutos y formato/granel del bloque), igual que las propuestas ya colocadas.
- **Minutos** = redondeo hacia arriba de cantidad / botellas por hora × 60, con el mínimo por fabricación de la configuración.
- **Puntuación** = falta de pedido·p + déficit·p + (nº semanas juntas − 1)·p + cantidad/10000·p. Se coloca de mayor a menor puntuación; a igual puntuación, por orden de entrada.
- **Minutos extra al entrar en un día**: otro formato suma el cambio de formato, más la limpieza si el granel cambia o no se sabe. El mismo formato con otro granel suma solo la limpieza. El cambio entre días no cuesta.
- **Coste del hueco** = semanas de desplazamiento·p − agrupar granel (mismo granel) + saturación·p equilibrio. Si hay que partir el bloque se suma: penalización de partir + minutos extra / minutos por punto + penalización si no es urgente + p agrupar granel. Partir solo se permite si la configuración lo deja. Gana el hueco de menor coste; a igual coste, por semana, día y línea.
- Motivos para no colocar: **Sin línea**, **Sin velocidad**, **Sin capacidad**.
- **Crear pedidos de ensamblado**: uno por propuesta colocada (`Validate` Item No., Location Code, Due Date = día, Quantity; `"Linea Fabricacion"`, `PLF Con Dia`, `PLF Orden Dia`, `PLF Origen` = Planificador, `"Tipo documento"` por la clase del producto). BC calcula la fecha de inicio y crea las líneas desde la L.M. Antes se pide `Confirm` explicando qué pasa con Sí y con No.

### 3.4 Material (codeunit Calculo Material): graneles, insumos y semáforo
- **Fabricaciones** (tabla `PLF Fabricacion` temporal):
  - pedidos de ensamblado abiertos no vencidos: su consumo sale de `Assembly Line` por su `Due Date`;
  - propuestas con día;
  - lo pendiente del plan aún sin día, con fecha el lunes de su semana.
  Lo que no es pedido de ensamblado se explota con la L.M. en unidad base.
- **Niveles**: el mayor nivel con que se llega a cada componente, protegido contra ciclos. Se procesa por nivel ascendente.
- **Cola de consumo** dentro de cada día: elaboraciones primero, después por `PLF Orden Dia` y después por nº de documento. Las propuestas y lo pendiente van detrás de los pedidos de ensamblado del mismo día.
- **Por componente y día, solo los días con movimiento**:
  - Disponible = saldo físico arrastrado (stock y lo que producen las fabricaciones de ese día o anteriores).
  - Se cubre con: 1) el físico → **verde**; 2) compras con `Expected Receipt Date` **anterior** al día y no usadas → **naranja**; 3) si es granel, lo que se propone elaborar → **lila**; 4) el resto → **rojo**.
  - Cada fabricación toma el peor color de sus componentes. Sin L.M. → «sin L.M.».
- **Graneles** (por día):
  - Donde el saldo + elaboraciones abiertas < necesidad + stock de seguridad, se propone elaborar la diferencia ese día, subida a cantidad mínima y múltiplo (tamaño de tanque).
  - Una elaboración por granel y día: si ya hay una abierta ese día, solo se propone la diferencia. Nunca se reduce ni se borra; lo sobrante se avisa.
  - La fecha de inicio se calcula con `ManufacturingLeadTime`.
  - Lo propuesto para elaborar genera demanda de sus componentes en su fecha de inicio (cascada).
- **Insumos** (por semana ISO, a partir de los días):
  - Neta = bruta + stock de seguridad − (stock + recepciones), ≥ 0.
  - A pedir = neta subida a cantidad mínima y múltiplo.
  - Fecha de pedido = `GetPlannedStartingDate` para tenerlo el primer día de la semana con falta.
  - Los productos acabados no salen en insumos.

### 3.5 Reglas de Node que NO se traen
| Regla / pieza | Por qué |
|---|---|
| Espejo (copia del año anterior), sustituciones, ABCDE/segmentos, cuota y estado DT | Decisión ya cerrada o solo informativo; el año anterior se consulta filtrando BC. DT, ver decisión 1 |
| Fallback cíclico de previsión (Y−1, Y−2) | El motor escribe todas las semanas del horizonte |
| «Hecho pendiente de BC» | En BC lo registrado ya es stock |
| Órdenes de cambio de formato y de limpieza como documentos | En BC solo cuentan como minutos en el hueco |
| Prioridad de consumo editable aparte | La da el orden del tablero (`Due Date` + `PLF Orden Dia`) |
| Precintado fiscal, L.M. efectiva, tanques autoabastecidos, «otra fábrica» | No existen en el BC de AND o están pendientes en src |
| Reparto de demanda de granel por línea, insumos exclusivos, cantidad fabricable con todas sus variantes | Informes, no son necesarios para saber qué necesita la planta |
| Cierres de semana, snapshots, cachés, Excel, demandas internas, recepciones por Excel, bloqueo optimista | Infraestructura; BC ya tiene documentos, registro y concurrencia |
| Asignación automática de formato por atributos de envase | Ver decisión 4 |
| Creación automática de elaboraciones al tocar un embotellado (suscriptor) | Se cambia por propuesta + acción «Crear elaboraciones». Así no hay efectos ocultos y no choca con src si conviven |

---

## 4. Objetos (40)

**Tablas**
| ID | Nombre | Responsabilidad |
|---|---|---|
| 53000 | PLF Configuracion | Configuración única; `LeerConfiguracion()` la crea con valores por defecto si no existe |
| 53001 | PLF Formato | Formato: línea (Resource), botellas/hora, semanas de seguridad/cobertura alta/baja, fabricaciones anuales, límite de bajo pedido |
| 53002 | PLF Semana Temporada | Semana 1–53 → temporada |
| 53003 | PLF Prevision Semanal | Producto × semana: base del motor, factor, previsión final, «tiene ajuste» |
| 53004 | PLF Ajuste Prevision | Eje, código, desde/hasta semana, factor, cantidad anual, motivo |
| 53005 | PLF Plan Semanal | MPS producto × semana (persistente; también temporal en el cálculo) |
| 53006 | PLF Fabricacion | Propuestas de secuenciación (persistentes) y, como temporal, la lista unificada de fabricaciones con estado de material |
| 53007 | PLF Hueco Linea | Temporal: línea × día, capacidad, ocupado, formato y granel del bloque |
| 53008 | PLF Necesidad Material | Temporal: componente × fecha con bruta, entradas, saldo, a elaborar/pedir, fecha de inicio/pedido, nivel y clase |
| 53009 | PLF Consumo Material | Temporal: fabricación × componente con necesidad, tramo cubierto (físico/compra/elaborar/falta) y estado |

**Extensiones**
| ID | Nombre | Responsabilidad |
|---|---|---|
| tableext 53000 | PLF Producto (Item) | `PLF Cod. Formato`, `PLF Accion Bajo Pedido`, `PLF Excluir Plan`; universo, clase, L.M. a unidad base, granel del producto, parámetros SKU/Item |
| tableext 53001 | PLF Cab. Ensamblado (Assembly Header) | `PLF Con Dia`, `PLF Orden Dia`, `PLF Origen`; filtros de abiertas/no vencidas y tipo de documento |
| pageext 53000 | PLF Ficha Producto (Item Card) | Grupo «Planificador de fábrica» con los tres campos |

**Enums**: 53000 PLF Temporada (Baja, Alta) · 53001 PLF Accion Bajo Pedido (Automatica, Forzada, Excluida) · 53002 PLF Tipo Fabricacion (Pedido, Propuesta, Pendiente) · 53003 PLF Estado Secuenciacion (Pendiente, Colocada, Sin linea, Sin velocidad, Sin capacidad) · 53004 PLF Origen Fabricacion (Manual, Planificador) · 53005 PLF Estado Material (Hay, Compra, Elaborar, Falta, Sin LM) · 53006 PLF Eje Ajuste (Producto, Familia, Todos).

**Codeunits**
| ID | Nombre | Responsabilidad |
|---|---|---|
| 53000 | PLF Calendario | Semana ISO, laborable, Pascua y clave de perfil, líneas (recursos) y minutos por línea y día |
| 53001 | PLF Motor Prevision | Ventas → base → ajustes → `PLF Prevision Semanal`; `OnRun` = recalcular (cola de proyectos) |
| 53002 | PLF Calculo Plan | MPS: horizonte, cálculo por producto, cancelar semana, detalle, ¿desactualizado?; `OnRun` = recalcular todo |
| 53003 | PLF Secuenciador | Motor puro: puntuación, minutos, coste y colocación |
| 53004 | PLF Gestion Secuenciacion | Ventana, grupos, huecos, guardar propuesta, mover, crear pedidos de ensamblado (embotellado y elaboración) |
| 53005 | PLF Calculo Material | Pasada diaria multinivel: graneles, insumos, semáforo; crear elaboraciones; fecha de pedido |
| 53006 | PLF Vista Plan | JSON y acciones de la pestaña Plan |
| 53007 | PLF Vista Tablero | JSON, mover y acciones de la pestaña Tablero |
| 53008 | PLF Vista Graneles | JSON y acciones de la pestaña Graneles |
| 53009 | PLF Vista Insumos | JSON y acciones de la pestaña Insumos |

**Páginas**: 53000 PLF Configuracion (Card) · 53001 PLF Formatos · 53002 PLF Semanas Temporada · 53003 PLF Previsiones Semanales (consulta) · 53004 PLF Ajustes Prevision · 53005 PLF Planificador (aloja el control add-in y pasa los eventos a la Vista que toca) · 53006 PLF Detalle Material (sobre la temporal de consumo, bajo demanda).

**Otros**: query 53000 PLF Ventas Producto (ILE Sale por producto y fecha, suma de Quantity) · permissionset 53000 PLF Planificador · controladdin «PLF Planificador».

No hay Role Center: las páginas llevan `UsageCategory`. No hay codeunit de instalación: lo cubre `LeerConfiguracion()`. No hay suscriptores a tablas estándar (ver decisión 3).

---

## 5. Contrato AL ↔ JS

**Un solo control add-in con cuatro pestañas** (Plan, Tablero, Graneles, Insumos) en una sola página. Se cambia de pestaña sin recargar y se navega entre vistas. La pestaña elegida se guarda en `localStorage`. Ficheros JS: `inicio.js`, `nucleo.js` (pestañas, barra, mensajes, utilidades, `PLF.vistas[...]`), `plan.js`, `tablero.js`, `graneles.js`, `insumos.js`, `planificador.css`.

**Procedimientos (AL → JS)**
- `Cargar(Vista: Text; Datos: JsonObject)`
- `MostrarAvisos(Avisos: JsonArray)`: cada aviso `{linea?, dia?, texto}`
- `MostrarMensaje(Texto: Text; Tipo: Text)`: tipo ok, info o error

**Eventos (JS → AL)**
- `AlListo()`
- `AlCambiarVista(Vista: Text)`
- `AlNavegar(Vista: Text; Fecha: Text)`: aaaa-mm-dd; vacío = la de hoy
- `AlAccion(Vista: Text; Accion: Text; Clave: Text)`
- `AlMover(Clave: Text; Linea: Text; Dia: Text; Posicion: Integer)`: solo en Tablero; Dia vacío = quitar el día

Las confirmaciones las hace AL con `Confirm` y el detalle se abre en BC (mensaje o página 53006).

**Sobre común a las cuatro vistas**
```json
{ "vista":"plan", "hoy":"2026-12-22", "calculadoEl":"2026-12-22T07:00:00Z", "desactualizado":false,
  "periodo":{"desde":"…","hasta":"…","anterior":"…","siguiente":"…","etiqueta":"2026-W52"},
  "acciones":[{"id":"recalcular","texto":"Recalcular","requiereSeleccion":false}] }
```

**Plan**: `semanas[{lunes, etiqueta, temporada}]`, `productos[{producto, descripcion, formato, linea, politica:"cobertura|stockFijo|bajoPedido|compra", stock, vencida, celdas[{lunes, prevision, imputada, propuesta, efectiva, existenciasInicio, cancelada}]}]`. Acciones: `recalcular`, `recalcularPrevision`, `cancelarSemana` (clave `producto|lunes`), `porQue` (clave), `abrirPedidos` (clave).

**Tablero**: `lineas[{codigo, descripcion}]`, `dias[{fecha, etiqueta, laborable, pasado}]`, `celdas[{linea, dia, capacidadMin, ocupadoMin, avisos[]}]`, `tarjetas[{clave, tipo:"pedido|propuesta", origen:"manual|planificador", documento, producto, descripcion, cantidad, minutos, linea, dia, orden, formato, granel, material:"hay|compra|elaborar|falta|sinlm", tarde}]`, `sinColocar[{clave, producto, cantidad, motivo}]`, `hayPropuesta`. Clave de tarjeta: `P:<nº pedido de ensamblado>` o `S:<nº mov>`. Acciones: `generar`, `crearPedidos`, `actualizar`, `abrir`, `detalleMaterial`, `porQue`.

**Graneles**: `dias[{fecha, etiqueta, laborable}]`, `graneles[{producto, descripcion, unidad, stock, dias[{fecha, necesidad, elaboracionAbierta, aElaborar, inicio, saldo, estado}], sobrante}]`. Acciones: `crearElaboraciones` (clave `granel|fecha`, o vacía = todas las de la vista), `abrir` (documento), `detalle` (clave `granel|fecha` → quién lo consume).

**Insumos**: `semanas[{lunes, etiqueta}]`, `insumos[{producto, descripcion, clase, unidad, proveedor, stock, stockSeguridad, primeraFalta, fechaPedido, celdas[{lunes, bruta, recepciones, existenciasInicio, neta, aPedir, fechaPedido}]}]`. La JS filtra «solo con falta». Acciones: `detalle` (clave `producto|lunes` → fabricaciones que lo piden), `abrirCompras` (líneas de compra pendientes del producto).

---

## 6. Configuración (PLF Configuracion) y valores por defecto

| Grupo | Campo | Por defecto |
|---|---|---|
| General | Almacén | — (obligatorio) |
| General | Semanas horizonte (0 = semanas del año ISO) | 0 |
| Plan | Sem. seguridad alta / baja, Sem. cobertura alta / baja (si el formato no las tiene) | — (obligatorias) |
| Previsión | Semanas historia | 156 |
| Previsión (avanzado) | Amortiguación tendencia · Crecimiento mín. · máx. · Peso perfil grupo · Semanas antes/después Pascua | 0,5 · 0,5 · 2 · 0,05 · 2 / 1 |
| Secuenciación | Grupo de recursos de las líneas | — (obligatorio, decisión 2) |
| Secuenciación | Semanas ventana · % capacidad útil · Min. mínimos por fabricación | 3 · 90 · 30 |
| Secuenciación | Min. cambio de formato · Min. limpieza · Permitir partir bloque | 120 · 30 · Sí |
| Secuenciación (avanzado) | Pesos: falta de pedido · déficit · agrupar granel · equilibrio · lote grande · desplazar semana · agregar producto | 100 · 80 · 30 · 20 · 10 · 15 · 25 |
| Secuenciación (avanzado) | Penaliz. partir · Min. por punto · Penaliz. no urgente | 50 · 10 · 30 |
| Sistema (no editable) | Previsión calculada el · Plan calculado el | — |

Lo que sale de BC no se configura: calendario, festivos, capacidad por día (recurso), plazos, stock de seguridad, cantidad mínima, múltiplo y stock fijo.

---

## 7. Bloques de implementación

**Bloque 0 (primero y en serie).** Todas las tablas, enums, tableext y pageext; `PLF Calendario`; `PLF Configuracion` (tabla y página) y el permission set; el control add-in, `inicio.js`, `nucleo.js` y `planificador.css`; la página 53005 con el despacho a las Vistas; las codeunits 53001–53009 con las firmas públicas de abajo y el cuerpo vacío. Compila sin avisos.

| Bloque | Ficheros |
|---|---|
| A Previsión | Codeunit 53001, Query 53000, páginas 53003 y 53004, métodos de la tabla 53004 |
| B Plan (MPS) | Codeunit 53002, páginas 53001 y 53002 |
| C Secuenciación | Codeunits 53003 y 53004 |
| D Material | Codeunit 53005, página 53006 |
| E1 Pantallas Plan/Insumos | Codeunits 53006 y 53009, `plan.js`, `insumos.js` |
| E2 Pantallas Tablero/Graneles | Codeunits 53007 y 53008, `tablero.js`, `graneles.js` |

Firmas fijadas en el bloque 0:
```al
// PLF Calendario
procedure LunesSemana(Fecha: Date): Date
procedure ClaveSemana(Fecha: Date): Integer
procedure SemanasAnioIso(Anio: Integer): Integer
procedure EsLaborable(Fecha: Date): Boolean
procedure SiguienteLaborable(Fecha: Date): Date
procedure DiasHabilesSemana(Lunes: Date): Decimal
procedure ClavePerfil(Lunes: Date): Text
procedure Lineas(var ListaLineas: List of [Code[20]])
procedure MinutosLinea(Linea: Code[20]; Fecha: Date): Integer
procedure LunesDeClave(Clave: Integer): Date          // añadida en el bloque 0
procedure EtiquetaSemana(Fecha: Date): Text           // añadida en el bloque 0: «2026-W52»
// PLF Configuracion (tabla)
procedure LeerConfiguracion()
// PLF Producto (Item)
procedure PLFFiltrarUniverso()
procedure PLFEnUniverso(): Boolean
procedure PLFEsGranel(): Boolean
procedure PLFEsProductoPropio(): Boolean
procedure PLFFabricable(): Boolean
procedure PLFGranel(): Code[20]
procedure PLFComponentesBase(var TempComponente: Record "BOM Component" temporary)
procedure PLFParametrosReposicion(CodAlmacen: Code[10]; var StockSeguridad: Decimal; var CantidadMinima: Decimal; var Multiplo: Decimal)
// PLF Cab. Ensamblado (Assembly Header)
procedure PLFFiltrarAbiertas(CodAlmacen: Code[10]; DesdeFecha: Date; HastaFecha: Date)
procedure PLFAsignarTipoDocumento()
// PLF Motor Prevision
procedure RecalcularTodo()
procedure ImportarSalidasDT()                          // añadida (decisión 1): pide el Excel
procedure ImportarEstadoDT()                           // añadida (decisión 1): pide el Excel
// PLF Calculo Plan
procedure RecalcularTodo()
procedure RecalcularProducto(NoProducto: Code[20])
procedure CambiarCancelada(NoProducto: Code[20]; Lunes: Date)
procedure ConstruirHorizonte(var TempSemana: Record "PLF Plan Semanal" temporary)
procedure FaltaPedidosVenta(NoProducto: Code[20]): Decimal
procedure DetallePropuesta(NoProducto: Code[20]; Lunes: Date): Text
procedure Desactualizado(): Boolean
// PLF Gestion Secuenciacion
procedure GenerarPropuesta(): Text
procedure ProponerSemana(Lunes: Date): Boolean
procedure Mover(Clave: Text; Linea: Code[20]; Dia: Date; Posicion: Integer) Avisos: List of [Text]
procedure CrearPedidosPropuesta(): Text
procedure CrearPedidoEnsamblado(NoProducto: Code[20]; CantidadBase: Decimal; Dia: Date; Linea: Code[20]; OrdenDia: Integer): Code[20]
procedure CargarFabricaciones(DesdeFecha: Date; HastaFecha: Date; var TempFabricacion: Record "PLF Fabricacion" temporary)
// PLF Calculo Material
procedure Calcular(DesdeFecha: Date; HastaFecha: Date; var TempFabricacion: Record "PLF Fabricacion" temporary; var TempNecesidad: Record "PLF Necesidad Material" temporary; var TempConsumo: Record "PLF Consumo Material" temporary)
procedure ResumenSemanal(var TempNecesidad: Record "PLF Necesidad Material" temporary; var TempSemana: Record "PLF Necesidad Material" temporary)
procedure CrearElaboraciones(var TempNecesidad: Record "PLF Necesidad Material" temporary): Text
procedure FechaPedido(NoProducto: Code[20]; Fabricable: Boolean; FechaNecesidad: Date): Date
// Cada PLF Vista *
procedure Construir(Fecha: Date): JsonObject
procedure Accion(IdAccion: Text; Clave: Text): Text     // cambiada: devuelve el mensaje para la pantalla ('' = nada)
// PLF Vista Tablero (además)
procedure Mover(Clave: Text; Linea: Code[20]; Dia: Date; Posicion: Integer): JsonArray   // avisos {linea, dia, texto}
// PLF Vista Comun (codeunit 53010, añadida en el bloque 0)
procedure Sobre(Vista: Text; Desde: Date; Hasta: Date; Anterior: Date; Siguiente: Date; Etiqueta: Text) Datos: JsonObject
procedure SobreSemana(Vista: Text; Fecha: Date): JsonObject
procedure AnadirAccion(var Datos: JsonObject; Id: Text; Texto: Text; RequiereSeleccion: Boolean)
procedure TextoFecha(Fecha: Date): Text
procedure LeerFecha(Texto: Text): Date
```

Dependencias: A, B, C y D solo se tocan por firmas fijadas (B lee la tabla 53003; C lee 53005 y llama a `FaltaPedidosVenta`; D llama a `CargarFabricaciones` y `CrearPedidoEnsamblado`). E solo usa firmas.

---

## 8. Decisiones (cerradas por Fran el 22/12/2026)

1. **Distribuidora (DT): se importa su Excel, como en src.** La previsión separa dos lados: propio (ventas de BC menos lo vendido al «Cliente DT» de la configuración) y DT (venta real de la distribuidora al mercado, importada del Excel). Hace falta: «Cliente DT» en la configuración, tabla de correspondencia de productos DT ↔ producto (con su estado de alta/baja en la distribuidora) y la importación de salidas DT. Se toma de F:\AL\Planificador\src (PLNSalidasPrevision ImportarSalidasDT/ImportarEstadoDT, PLNCorrespondenciaDT, PLNSalidaSemanal) reprogramado al mínimo. La previsión final = propio + DT; el ajuste puede aplicarse a cada lado. Un lado de baja da 0. Bloque A.
2. **Líneas = recursos de BC** (Machine, grupo de recursos de la configuración, capacidad en «Capacidad del recurso»). Código ≤ 3 caracteres.
3. **Recálculo de las dos maneras.** Campo de configuración «Recalcular al cambiar un pedido de ensamblado» (por defecto No).
   - Sí: un suscriptor a Assembly Header (insert/modify/delete, solo tipo Order y almacén de la configuración) recalcula el plan de ese producto.
   - No: no se recalcula, pero se marca el plan como desactualizado.
   - En ambos casos, cualquier cambio manual (pedidos de ensamblado o movimientos de producto posteriores al último cálculo) hace que las vistas avisen «Plan desactualizado: recalcule» en la cabecera. También el botón y la cola de proyectos.
4. **Formato del producto a mano** en la ficha (sin asignación automática por atributos en la v1).
5. **Propuesta de secuenciación común**, no por usuario.

**Convivencia con src.** Si las dos extensiones están en la misma empresa, los suscriptores de src (recalcular MPS, elaboración automática de granel) también actúan sobre los pedidos de ensamblado que cree PLF. Probar PLF en otra empresa o con src desinstalada.

---

## 9. Estado del bloque 0

Hecho el 22/12/2026. Compila con CodeCop, UICop y PerTenantExtensionCop: 0 errores, 0 avisos. JS validado de sintaxis.

**Ficheros en `src_new\`**
| Fichero | Objeto |
|---|---|
| PLFConfiguracion.Table.al / .Page.al | table 53000 / page 53000 PLF Configuracion (`LeerConfiguracion()`; grupos General, Plan, Previsión, Secuenciación, «Ajustes avanzados», «Últimos cálculos») |
| PLFFormato.Table.al / PLFFormatos.Page.al | table 53001 / page 53001 (la línea valida que el código quepa en `"Linea Fabricacion"`) |
| PLFSemanaTemporada.Table.al / PLFSemanasTemporada.Page.al | table 53002 / page 53002 |
| PLFPrevisionSemanal.Table.al / PLFPrevisionesSemanales.Page.al | table 53003 / page 53003 (no editable) |
| PLFAjustePrevision.Table.al / PLFAjustesPrevision.Page.al | table 53004 / page 53004 |
| PLFPlanSemanal.Table.al | table 53005 |
| PLFFabricacion.Table.al | table 53006 |
| PLFHuecoLinea.Table.al | table 53007 (`TableType = Temporary`) |
| PLFNecesidadMaterial.Table.al | table 53008 (`TableType = Temporary`) |
| PLFConsumoMaterial.Table.al / PLFDetalleMaterial.Page.al | table 53009 (`TableType = Temporary`) / page 53006 con `Cargar(var TempConsumo)` |
| PLFCorrespondenciaDT.Table.al / PLFCorrespondenciasDT.Page.al | table 53010 PLF Correspondencia DT / page 53007 PLF Correspondencias DT (decisión 1) |
| PLFSalidaDT.Table.al | table 53011 PLF Salida DT (decisión 1) |
| PLFProducto.TableExt.al | tableextension 53000 (Item), procedimientos implementados |
| PLFCabEnsamblado.TableExt.al | tableextension 53001 (Assembly Header), procedimientos implementados |
| PLFFichaProducto.PageExt.al | pageextension 53000 (Item Card) |
| PLFTemporada, PLFAccionBajoPedido, PLFTipoFabricacion, PLFEstadoSecuenciacion, PLFOrigenFabricacion, PLFEstadoMaterial, PLFEjeAjuste, PLFPoliticaPlan (.Enum.al) | enums 53000–53007 |
| PLFCalendario.Codeunit.al | codeunit 53000, completa |
| PLFMotorPrevision, PLFCalculoPlan, PLFSecuenciador, PLFGestionSecuenciacion, PLFCalculoMaterial (.Codeunit.al) | codeunits 53001–53005, firmas con cuerpo vacío |
| PLFVistaPlan, PLFVistaTablero, PLFVistaGraneles, PLFVistaInsumos (.Codeunit.al) | codeunits 53006–53009: `Construir` devuelve el sobre de la semana; `Accion` vacía |
| PLFVistaComun.Codeunit.al | codeunit 53010 PLF Vista Comun, completa |
| PLFPlanificador.Page.al | page 53005 PLF Planificador (UserControlHost, UsageCategory Tasks) |
| PLFPlanificador.ControlAddIn.al | controladdin «PLF Planificador» |
| PLFPlanificador.PermissionSet.al | permissionset 53000 PLF Planificador |
| controladdin\nucleo.js, inicio.js, planificador.css | núcleo completo |
| controladdin\plan.js, tablero.js, graneles.js, insumos.js | vistas mínimas («pendiente») |

**Añadido o cambiado respecto a las secciones 4–7**
- Enum 53007 **PLF Politica Plan** (Cobertura, Stock fijo, Bajo pedido, Compra): campo `Politica` del plan semanal, para el `politica` del JSON de Plan.
- Tablas 53010 **PLF Correspondencia DT** (`"No. Producto"` PK, `"Cod. Producto DT"`, `"De Alta"` booleano, `"Importado El"`) y 53011 **PLF Salida DT** (`"No. Producto"`, `Lunes`, `Cantidad` con SIFT). La venta propia no se guarda: sale de los movimientos de producto. Página 53007 PLF Correspondencias DT.
- Configuración: además de la sección 6, `"Cliente DT"`, `"Recalcular Al Cambiar"` (por defecto No) y `"Plan Desactualizado"` (sistema; para marcar el plan cuando un pedido de ensamblado cambia y no se recalcula, decisión 3, también al borrar, que no deja rastro).
- Las semanas se guardan por **lunes** (`Date`), no por clave año·semana: `PLF Prevision Semanal`, `PLF Plan Semanal`, `PLF Salida DT`. El ajuste usa `"Desde Fecha"`/`"Hasta Fecha"` (cualquier día de la semana; vacía = sin fin).
- Codeunit 53010 **PLF Vista Comun**: el sobre común (sección 5) y las fechas aaaa-mm-dd, para que las cuatro vistas no lo repitan.
- `PLF Calendario`: añadidas `LunesDeClave(Clave)` y `EtiquetaSemana(Fecha)`; `Lineas` renombra su parámetro a `ListaLineas` (no puede llamarse como el método). `Lineas` da error si falta el grupo de recursos o un código tiene más caracteres que `"Linea Fabricacion"`. `DiasHabilesSemana` devuelve como mínimo 1.
- Vistas: `Accion(IdAccion: Text; Clave: Text): Text` devuelve el mensaje que la página manda a `MostrarMensaje` (tipo ok). `PLF Vista Tablero.Mover(...)` devuelve los avisos como `JsonArray`.
- `PLF Motor Prevision`: `ImportarSalidasDT()` e `ImportarEstadoDT()` sin parámetros (piden el fichero).
- `PLFFiltrarAbiertas` filtra Order, almacén, `"Remaining Quantity (Base)"` > 0 y `"Due Date"` desde max(DesdeFecha, WorkDate) hasta HastaFecha (vacía = sin fin).

**Notas para los bloques**
- `PLF Fabricacion`: `Fecha` es la fecha en que consume material (día, vencimiento o lunes) y `"Orden Cola"` el orden dentro de esa fecha (clave `Cola`); `Dia` solo se rellena si tiene día. Clave `LineaDia` con SIFT de `Minutos`.
- Contrato JS: el núcleo pinta pestañas, cabecera (plan calculado, modo oscuro), aviso de desactualizado, barra (anterior/etiqueta/siguiente, fecha, Hoy, y las `acciones` del JSON) y mensajes/avisos. Las acciones con `requiereSeleccion` mandan `PLF.seleccion()`; las demás mandan clave vacía. Utilidades para las vistas: `PLF.el`, `PLF.numero`, `PLF.leerFecha`, `PLF.textoFecha`, `PLF.elegir(clave)`, `PLF.seleccion()`, `PLF.accion(id, clave, textoEspera)`, `PLF.mover(clave, linea, dia, posicion)`, `PLF.redibujar()`. Clases comunes: `plf-vacio`, `plf-elegido`, `plf-punto` + `plf-mat-<estado>`.
- Arranque: `inicio.js` llama a `PLF.iniciar()`, que lanza `AlListo` y después `AlCambiarVista` con la pestaña guardada; la página solo carga datos en `AlCambiarVista`/`AlNavegar`/`AlAccion`/`AlMover`.

### 9.E1 Pantallas Plan e Insumos

- **Periodo = foco dentro del horizonte.** Plan e Insumos enseñan todas las semanas del horizonte (`PLF Calculo Plan.ConstruirHorizonte`). `periodo` es la semana de la fecha pedida, llevada dentro del horizonte; `anterior`/`siguiente` mueven el foco una semana (vacíos en los extremos). La JS desplaza la parrilla hasta `periodo.desde` y la resalta.
- `semanas[]` lleva también `temporada` en Insumos (mismo constructor que Plan).
- `PLF Vista Plan` tiene dos procedimientos públicos que usa también `PLF Vista Insumos`: `SobreHorizonte(Vista, Fecha): JsonObject` (sobre + `semanas`) y `LeerClave(Clave, ExigirSemana, var NoProducto, var Lunes)` (clave `producto|lunes`). Si otra vista los necesita, conviene pasarlos a `PLF Vista Comun`.
- Claves: clic en una casilla = `producto|lunes`; clic en la cabecera de la fila = `producto|` (sirve para `abrirPedidos`, `detalle` de todo el horizonte y `abrirCompras`; `cancelarSemana` y `porQue` piden semana).
- `recalcularPrevision` pregunta (Confirm) si recalcula también el plan; Sí = previsión y plan, No = solo previsión.
- Insumos: `primeraFalta` = primera semana con `neta` > 0 y `fechaPedido` la de esa semana. No salen los graneles (`Es Granel`) ni los productos propios. `detalle` recalcula el material y abre `PLF Detalle Material` filtrado por componente (y semana); `abrirCompras` abre «Líneas de compra» (pedido, producto, almacén, pendiente > 0). `abrirPedidos` abre «Pedidos de ensamblado» del producto en el almacén.
- JS: `plan.js` define utilidades que reutiliza `insumos.js` (se carga antes): `PLF.parrilla(opciones)` (tabla fila × semana con cabecera y dos columnas fijas, selección, doble clic y memoria de desplazamiento), `PLF.buscador`, `PLF.casa`, `PLF.leyenda`, `PLF.escapar`. Estilos en `planificador.css`, bloques «Plan» e «Insumos».

### 9.A Bloque A: Previsión

Hecho el 22/12/2026. Compila sin avisos. Ficheros: `PLFMotorPrevision.Codeunit.al`, `PLFVentasProducto.Query.al` (nueva), páginas 53003, 53004 y 53007, y métodos de las tablas 53004, 53010 y 53011.
- **Historia**: venta semanal de los productos del universo desde «Semanas historia» atrás hasta la semana pasada, en una temporal de `PLF Prevision Semanal` («Base Propia» = venta propia de la query, sin el «Cliente DT»; «Base DT» = `PLF Salida DT`). Semanas negativas a 0. La línea con producto vacío es el grupo (suma del universo, los dos lados).
- **Por lado** (propio y DT, cada uno con su serie): nivel, tendencia (bloques de 52 semanas, solo si ya vendía al empezar el bloque y la historia llega) y perfil = venta / días hábiles de cada semana del año móvil vivida; las no vividas, peso medio. Cada semana prevista toma el peso de la semana del año móvil con su misma clave de perfil (`ClavePerfil`) o, si no está, de su mismo número de semana. Cuota = peso · hábiles / Σ del año ISO, mezclada con el grupo salvo cero propio.
- **Ajustes**: `PLF Ajuste Prevision.BuscarVigente` (eje más concreto, vigencia, lado; a igual eje, el nº mayor). Factor × base, o «Cantidad anual» repartida con el perfil del grupo del año. DT de baja o sin correspondencia → lado DT a 0.
- Las semanas son las de `PLF Calculo Plan.ConstruirHorizonte` (una sola definición del horizonte). Se borra toda `PLF Prevision Semanal` y se vuelve a escribir; «Previsión calculada el» al terminar.
- **Excel DT** (como en src): hoja «Historico de salidas» (`CalendarYearWeek`, `Cod_prod_AND`, `Salidas_DT`; cada semana del Excel va a la ISO de su primer día; reemplaza el rango del fichero; no importa la semana en curso ni futuras; semana mal escrita o fila repetida rechazan el fichero) y hoja «EstadoProductos» (`CodProdAND`, `CodProdDT`, `EstadoDT` = «Alta»).
- **Procedimientos públicos nuevos**: `PLF Motor Prevision.RecalcularConfirmando(): Text` (pregunta explicando Sí/No y devuelve el mensaje; lo usan las páginas y puede usarlo `recalcularPrevision` de la Vista Plan); `PLF Ajuste Prevision.BuscarVigente(NoProducto; Familia; Lunes; EsDT): Boolean`; `PLF Correspondencia DT.DeAltaEnDT(NoProducto): Boolean` y `Actualizar(NoProducto; CodProductoDT; EstaDeAlta)`; `PLF Salida DT.Sumar(NoProducto; LunesSemana; Cantidad)`.
- **Cambio en la tabla 53004**: `Codigo` relaciona con `Item` o `"Familia Producto"` según el eje y se valida (vacío en Todos); cambiar el eje vacía el código; «hasta» no puede ser anterior a «desde».

### 9.B Bloque B: Plan (MPS)

Hecho el 22/12/2026. `PLFCalculoPlan.Codeunit.al` compila sin avisos; las páginas 53001 y 53002 no cambian (los ToolTip están en sus tablas).
- **Cálculo por producto**: el plan del producto se borra y se vuelve a escribir; antes se guardan sus semanas canceladas en una temporal y se reponen. `RecalcularTodo` hace lo mismo para todos (los productos que salen del universo pierden su plan) y anota «Plan calculado el» con la hora de **antes** de calcular y quita «Plan desactualizado».
- **Previsión anual** (bajo pedido automático y lote mínimo) = `CalcSums` de `PLF Prevision Semanal` en las 52 semanas desde el inicio del horizonte, sea cual sea el horizonte. Bajo pedido automático solo si el límite del formato es > 0.
- **Stock fijo** = `"Reordering Policy"` Fixed Reorder Qty. **y** `"Reorder Quantity"` > 0.
- Orden por semana: se compra → cancelada → stock fijo → bajo pedido → cobertura. La cancelada se respeta en todas las reglas (también bajo pedido); el pedido de ensamblado manual no anula el stock fijo.
- Seguridad y cobertura: las semanas con decimales se redondean hacia arriba; la suma se hace con `CalcSums` sobre una copia compartida de la temporal del producto.
- «Detalle propuesta» lleva la regla y sus cantidades, y si la semana tiene pedidos de ensamblado lo añade (son lo que cuenta para el stock).
- **Decisión 3**: suscriptores a Assembly Header (insert, modify —también el producto/almacén anterior si cambian— y delete) en la propia codeunit. Con «Recalcular al cambiar» recalcula el producto y, si el plan estaba al día sin contar ese pedido de ensamblado, adelanta «Plan calculado el»; si no, marca «Plan desactualizado». Lleva `InherentPermissions` sobre las tablas PLF para no bloquear a quien edita pedidos de ensamblado sin el permission set del planificador (probar con un usuario sin él).
- `Desactualizado()`: marca, nunca calculado, pedido de ensamblado del almacén con `SystemModifiedAt` posterior o último movimiento de producto del almacén (`FindLast` por la clave) con `SystemCreatedAt` posterior.
- La fabricación vencida no la da esta codeunit: ya la suma `PLF Vista Plan`.

### 9.D Bloque D: Material
Hecho el 22/12/2026 (`PLFCalculoMaterial.Codeunit.al`, `PLFDetalleMaterial.Page.al`). Compila sin avisos en estos ficheros.
- `Calcular`: si `TempFabricacion` llega vacía la carga con `CargarFabricaciones(Desde, Hasta)`. El cálculo empieza en max(`DesdeFecha`, hoy): para que el saldo sea real hay que pasar hoy. Pone en cada fabricación `Fecha` (como pronto ese primer día) y `"Orden Cola"` (elaboraciones, pedidos de ensamblado, propuestas, pendiente; dentro, `"Orden Dia"`), así que `"Orden Cola"` lo decide este bloque.
- **Elaboraciones propuestas**: se añaden a `TempFabricacion` como `Tipo` = Propuesta, `"Es Elaboracion"` = true, sin línea ni día, `Fecha` = fecha de inicio, `Lunes` = semana de la necesidad. Las vistas del tablero deben filtrarlas (`"Es Elaboracion"`). Su consumo de componentes va a `TempConsumo` como el de cualquier fabricación. Cada `Calcular` borra las de la pasada anterior.
- Niveles: fila por componente en una temporal de `PLF Necesidad Material` con fecha vacía; L.M. leídas una vez en una temporal de `BOM Component`; ciclos cortados con la ruta en curso. Los productos propios no son componentes del cálculo (su demanda es su fabricación). Fabricable en `PLF Necesidad Material` = producto propio o granel con L.M.
- Por día del componente: `"Existencias Inicio"`, `Neta` = bruta + seguridad − (inicio + recepciones + producción), `Saldo` = inicio + recepciones + producción + a elaborar − bruta. Compras atrasadas cuentan el primer día. `Produccion` = elaboraciones abiertas del granel. En granel con elaboración abierta ese día la propuesta no sube a la cantidad mínima (solo múltiplo). `Sobrante` (menor exceso sobre la seguridad desde la primera elaboración abierta, tope lo abierto) va en la **última** fila del granel.
- Semáforo: cola por día con físico (verde), compras llegadas **antes** del día y no usadas (naranja), granel propuesto ese día (lila), resto (rojo). Estado de la fabricación = peor de sus consumos; sin consumos = «Sin L.M.».
- `ResumenSemanal`: solo filas con `Fabricable` = false (incluye graneles que se compran: la vista decide). A pedir por semana con mínimo y múltiplo; lo pedido suma al stock de las semanas siguientes. `"Fecha Pedido"` = `FechaPedido` del primer día de la semana en que el saldo baja de la seguridad.
- `CrearElaboraciones` respeta los filtros de `TempNecesidad` (para crear solo `granel|fecha`): si ese día ya hay una elaboración abierta del granel le suma la cantidad (`Validate(Quantity)`); si no, `CrearPedidoEnsamblado(granel, cantidad, día, '', 0)`. Confirm con Sí/No explicados.
- Página 53006: nueva sobrecarga `Cargar(var TempConsumo; var TempFabricacion)` que enseña tipo, pedido de ensamblado y producto de la fabricación de cada línea. Usarla en los `detalle` de Graneles, Insumos y Tablero.

### 9.E2 Pantallas Tablero y Graneles

Hecho el 22/12/2026: codeunits 53007 y 53008, `tablero.js`, `graneles.js` y los bloques `/* Tablero */` y `/* Graneles */` de `planificador.css`. Compila sin avisos en estos ficheros; JS validado.

**Cambios y precisiones del contrato JSON**
- Tablero, `dias[]`: los no laborables solo salen si tienen fabricaciones. `etiqueta` = «lun 22/12».
- Tablero, `celdas[].avisos[]`: textos (no objetos): capacidad superada, fabricaciones sin capacidad, nº de cambios de formato y nº de limpiezas (cambio de granel o granel desconocido) en el orden del día.
- Tablero, `tarjetas[]`: van ordenadas por línea, día y orden; `dia` vacío = columna «Pendiente de día» (pedido de ensamblado sin `PLF Con Dia` o propuesta a la que se le quitó el día). `tarde` solo en propuestas colocadas después de su semana. Los pedidos de ensamblado vencidos no salen (no entran en las fabricaciones).
- Tablero, `sinColocar[]`: propuestas de la semana (por `Lunes`) con estado Sin línea / Sin velocidad / Sin capacidad (`motivo` = caption del estado) y fabricaciones cuya línea no es una línea de embotellado («Sin línea»). Se pueden elegir y abrir.
- Tablero, acciones: `crearPedidos` solo se envía si hay propuesta colocada. `abrir` de una propuesta enseña sus datos en un mensaje de BC; `porQue` enseña `DetallePropuesta` de cada semana que junta la propuesta (de un pedido de ensamblado, la de su semana de vencimiento). `detalleMaterial` usa el cálculo de material de la última carga de la vista (la página guarda la instancia de la codeunit).
- Tablero: el semáforo de una propuesta se toma de `TempFabricacion.Get(nº propuesta)` (CargarFabricaciones conserva el número de la propuesta guardada).
- Graneles: `estado` = `hay` | `elaborar` | `tarde` (hay que elaborar y la fecha de inicio ya ha pasado) | `falta` (saldo negativo sin elaboración propuesta). Solo vienen los días con movimiento de cada granel; `sobrante` = suma de la semana. `stock` = inventario actual en el almacén.
- Graneles, acciones: `crearElaboraciones` aparece dos veces (sin selección = todas las de la semana; con selección = la celda `granel|fecha`); `abrir` recibe `granel|fecha` (no el documento) y abre la lista de pedidos de ensamblado de ese granel con vencimiento ese día; `detalle` abre la página 53006 con los consumos del granel ese día.
- El material de ambas vistas se calcula desde hoy hasta el domingo de la semana vista; una semana pasada sale vacía.

### 9.C Bloque C: Secuenciación
Hecho el 22/12/2026 (`PLFSecuenciador.Codeunit.al`, `PLFGestionSecuenciacion.Codeunit.al`). Compila sin avisos en estos ficheros.
- **Cambio compartido**: `PLF Fabricacion` tiene una clave nueva `Prioridad` (`Puntuacion`, `"No. Mov."`) para colocar de mayor a menor puntuación con `SetAscending`.
- `PLF Secuenciador` (sin base de datos; la configuración llega por parámetro): `Secuenciar(var TempFabricacion; var TempHueco; Configuracion)`, `CalcularMinutos(Cantidad; BotellasHora; Configuracion)` (0 sin velocidad) y `Ocupar(var TempHueco; TempFabricacion; Configuracion): Integer` (suma minutos más cambio de formato/limpieza, deja último formato/granel y devuelve el orden en el día). Las fabricaciones ya colocadas ocupan su hueco con `Ocupar`, igual que las nuevas.
- **Orden en la celda único** para pedidos de ensamblado (`PLF Orden Dia`) y propuestas (`Orden Dia`). `Mover` renumera la celda 1..n con la movida en `Posicion` (desde 0); solo a la línea del formato del producto (si no, error). Avisos: día pasado, propuesta más tarde que su semana, línea sin capacidad o capacidad superada (con cambios y limpiezas). Mover un pedido de ensamblado valida `"Due Date"` (el plan queda desactualizado por la decisión 3).
- `GenerarPropuesta` pregunta si ya hay propuesta (se pierde lo movido a mano). `CrearPedidosPropuesta` crea con el orden de la propuesta, recalcula el plan de esos productos (si «Recalcular al cambiar» está activo ya lo hace el suscriptor) y borra toda la propuesta; lo que no tenía día vuelve a ser pendiente del plan. `CrearPedidoEnsamblado` con `OrdenDia` = 0 y línea lo pone al final de la celda.
- `CargarFabricaciones` vacía `TempFabricacion` y carga: la propuesta guardada (con día por su día; **sin día también**, por su semana, con su motivo en `Estado`), conservando su `"No. Mov."`; los pedidos de ensamblado abiertos no vencidos (embotellados y elaboraciones) y lo pendiente del plan que la propuesta no cubre, numerados detrás de la última propuesta. La cobertura: la suma de la propuesta del producto (`CalcSums`) se descuenta de sus semanas pendientes desde la actual, en orden. Lo que no tiene día lleva `Fecha` = lunes, y no antes de `DesdeFecha`. `"Orden Cola"`: elaboración 0, pedido de ensamblado `PLF Orden Dia` + 1, propuesta y pendiente detrás del último pedido de ensamblado de su fecha.

### 9.F Unión de los bloques (22/12/2026)

Compila todo junto (45 ficheros AL): 0 errores, 0 avisos con CodeCop, UICop y PerTenantExtensionCop. JS validado.

- **Sobre del horizonte y clave producto|lunes** pasan de `PLF Vista Plan` a `PLF Vista Comun` (`SobreHorizonte`, `LeerClave`), que es donde viven las piezas comunes de las vistas.
- **Recalcular previsión** desde el Plan usa `PLF Motor Prevision.RecalcularConfirmando`, la misma pregunta que en las páginas de previsión. Ya no recalcula el plan a la vez: el plan queda «desactualizado» y se recalcula con su acción.
- **Plan desactualizado** también cuando «Previsión calculada el» es posterior a «Plan calculado el».
- **Previsión más allá del horizonte:** el motor escribe la previsión de `PLF Calculo Plan.ConstruirHorizontePrevision`: el horizonte, como mínimo 52 semanas, más las semanas de cobertura más largas (configuración y formatos). El plan lee la cobertura de `PLF Prevision Semanal` (no solo de las semanas del horizonte), así que las últimas semanas del horizonte cubren entero y la previsión anual siempre son 52 semanas.
- **Insumos** incluye los graneles que se compran (sin L.M.); solo quita los productos propios. El detalle usa `Cargar(TempConsumo, TempFabricacion)` y dice qué pedido de ensamblado o elaboración consume.
- **Tablero:** las elaboraciones propuestas por el cálculo de material no salen como tarjetas (el tablero lee las propuestas de la tabla, no de la temporal).
- **Pedido de ensamblado manual** (Fran, 22/12/2026): cuenta igual que cualquier otro, en el plan y en el material. Se quita la regla que cancelaba las propuestas de las semanas anteriores a un pedido de ensamblado manual. El origen solo se usa para enseñarlo en el tablero.
- **Pedidos de ensamblado abiertos con fecha pasada** (Fran, 22/12/2026): no cuentan ni en el plan ni en el material ni en el tablero; solo se enseñan como «Fab. vencida» en el Plan.
- **Perfil y área de trabajo** (22/12/2026): perfil «PLF PLANIFICADOR FABRICA» con la página 53008 «PLF Planificador RC». Arriba, el planificador (Plan, Tablero, Graneles, Insumos), las previsiones y los pedidos de ensamblado; debajo, consultar y configurar; acciones «1. Recalcular previsión» y «2. Recalcular plan». `PLF Motor Prevision` al ejecutarla un usuario pregunta antes de sustituir la previsión; desde la cola de proyectos recalcula sin preguntar.
