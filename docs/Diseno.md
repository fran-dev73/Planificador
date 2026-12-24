# Planificador de Fábrica: diseño

Para: los agentes que implementan `src_new` y Fran. Versión del 22/12/2026. El uso (puesta en marcha, ficheros que se importan, día a día) está en [Manual-de-uso.md](Manual-de-uso.md).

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
                 SECUENCIACIÓN (línea × día, horas de la línea, formato, granel)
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
| Día laborable | `Calendar Management.IsNonworkingDay` sobre el calendario base del almacén de la configuración (`Location."Base Calendar Code"`) o, si no tiene, el de la empresa (`Company Information."Base Calendar Code"`), con sus cambios. Es el mismo que usan los plazos de BC (`Lead-Time Management`) |
| Almacén de planta | Propio: `PLF Configuracion."Almacen"` (uno solo) |
| Universo del plan | `Item."Clase de articulo"` = Prod. Propio, `"Estado Producto"` = Activo, `Blocked` = false y propio `"PLF Excluir Plan"` = false |
| Granel / producto propio / insumo | `Item."Clase de articulo"`: Granel / Prod. Propio / el resto |
| Fabricable | Clase Prod. Propio o Granel **y** `Item."Assembly BOM"` (FlowField) |
| Se compra (MPS no propone) | `Item."Replenishment System"` = Purchase |
| Stock | `Item.Inventory` con `"Location Filter"` = almacén |
| Stock en la distribuidora | `Item."PLF Stock DT"` (y `"PLF Fecha Stock DT"`), importado de su Excel: en BC no está en ningún almacén |
| Pedidos de venta pendientes | `Item."Qty. on Sales Order"` con `"Location Filter"` (en unidad base) |
| Compras pendientes | `Purchase Line`: Order, Type Item, `"Location Code"`, `"Outstanding Qty. (Base)"`, `"Expected Receipt Date"` |
| Fabricaciones abiertas | `Assembly Header` (Order): `"Item No."`, `"Location Code"`, `"Due Date"`, `"Starting Date"`, `"Remaining Quantity (Base)"`, `"Linea Fabricacion"` (AND, Code[3]), `"Tipo documento"` (AND) |
| Consumo de las fabricaciones abiertas | `Assembly Line`: Type Item, `"No."`, `"Due Date"`, `"Remaining Quantity (Base)"`, `"Location Code"`. Se lee la línea real, no se vuelve a explotar la L.M. |
| L.M. de lo que aún no es pedido de ensamblado | `BOM Component` (`"Parent Item No."`, Type Item, `"Quantity per"`, `"Unit of Measure Code"`) pasada a unidad base con `Unit of Measure Management.GetQtyPerUnitOfMeasure` |
| Stock fijo | `Item."Reordering Policy"` = Fixed Reorder Qty., `"Reorder Point"`, `"Reorder Quantity"` |
| Reposición de graneles e insumos | `"Safety Stock Quantity"`, `"Minimum Order Quantity"`, `"Order Multiple"`: de la `Stockkeeping Unit` del almacén si existe; si no, del `Item` |
| Plazos y fecha de pedido / inicio | `Lead-Time Management`: `PurchaseLeadTime`, `ManufacturingLeadTime`, `GetPlannedEndingDate`, `GetPlannedStartingDate` |
| Ventas históricas | `Item Ledger Entry`: `"Entry Type"` = Sale, `"Posting Date"`, `Quantity` (query propia) |
| Líneas de embotellado | Propia: `PLF Linea` (no bloqueadas); el código no puede ser más largo que `"Linea Fabricacion"` (lo comprueba la tabla al insertar y renombrar) |
| Minutos de una línea en un día | Iguales para todas las líneas: `PLF Configuracion` minutos de ese día de la semana × % útil (`PLF Calendario.MinutosDia`). 0 si el calendario de BC dice no laborable. Día de la semana con 0 minutos que el calendario abre para esa fecha concreta (cambio sin repetición, laborable): media de lunes a viernes (decisión 2) |
| Formato (línea, velocidad, seguridad/cobertura, fabricaciones anuales, límite de bajo pedido) | Propio: tabla `PLF Formato` + `Item."PLF Cod. Formato"` |
| Temporada de cada semana | Propio: `PLF Semana Temporada` (semana 1–53 → Alta/Baja) |
| Bajo pedido forzado/excluido | Propio: `Item."PLF Accion Bajo Pedido"` |
| Origen y orden en el día de un pedido de ensamblado | Propio: `Assembly Header."PLF Origen"`, `"PLF Orden Dia"` (el día es siempre su `"Due Date"`; `"PLF Con Dia"` está obsoleto) |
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
- **Stock inicial** = stock en el almacén + stock en la distribuidora (Node: AND + DT). La falta de pedidos de venta solo usa el del almacén (Node: stock AND).
- **Imputada (FI)** = Σ `Remaining Quantity (Base)` de sus pedidos de ensamblado abiertos en el almacén, por semana ISO de `Due Date`. Los **vencidos** (`Due Date` < hoy) no cuentan; se enseñan aparte como «Fab. vencida». Un pedido de ensamblado cuenta igual sea manual o del planificador (decisión de Fran del 22/12/2026).
- Orden de las políticas:
  1. **Se compra** → propuesta 0.
  2. **Stock fijo**: si el stock al empezar la semana < `Reorder Point` y la semana no está cancelada, se propone `Reorder Quantity`. Un pedido de ensamblado posterior no lo anula (Node).
  3. **Bajo pedido** (acción Forzada, o Automática con previsión anual < límite del formato): solo la primera semana. Se propone la falta = `Qty. on Sales Order` − max(stock, 0), si es > 0 y no hay un pedido de ensamblado **manual** en una semana posterior. Como en Node, la semana cancelada no se mira aquí.
  4. **Cobertura** (0 si la semana está cancelada o hay un pedido de ensamblado **manual** en una semana posterior): semanas de seguridad y de cobertura según la temporada (del formato o, si valen 0, de la configuración). Si Σprev(seguridad) > 0 y > stock, se propone max(lote mínimo, Σprev(cobertura) − stock). Lote mínimo = previsión anual / fabricaciones anuales del formato (divisor 1 si es 0).
- **Pedido de ensamblado posterior** (Node, `respeta_fp_anteriores`): uno con origen **Manual** sustituye lo que el plan proponía en las semanas anteriores (cobertura y bajo pedido); uno con origen **Planificador** (creado desde la secuenciación) no. En Node la secuenciación crea sus órdenes con `respeta_fp_anteriores = 1` y las manuales por defecto con 0.
- **Efectiva** = FI si la semana tiene FI; si no, la propuesta. **Stock siguiente** = stock + efectiva − previsión.
- **Pedido creado para una semana anterior** (no es de Node; decisión de Fran del 24/12/2026): el pedido de ensamblado que sale de la propuesta guarda su semana del plan («PLF Semana Plan»). Si vence en una semana posterior, cuenta para el stock en la de su vencimiento, y en las de en medio («Imputada Posterior») se suma al stock solo para decidir la propuesta: así no se propone dos veces lo mismo, y si falta más, se propone la diferencia (con su lote mínimo).
- Se guarda «Detalle propuesta»: el texto de la regla que decidió. Se ve bajo demanda.
- **Velocidad** (mismo resultado): la previsión y los pedidos de ensamblado abiertos del horizonte se leen una sola vez para todos los productos (dos lecturas en total, no dos por producto); la previsión anual y las semanas de seguridad y cobertura se suman en memoria (antes, dos consultas por semana y producto); cada formato se lee una vez; el pendiente de pedidos de venta solo se calcula en bajo pedido. Al recalcular todo, el stock del almacén y el pendiente de pedidos de venta de todos los productos salen de dos consultas agrupadas (queries 53001 `PLF Stock Producto` y 53002 `PLF Ventas Pendientes`), no de dos sumas por producto; la vista Plan usa la misma lectura de stock, lee la descripción y el formato de todos los productos de una vez y muestra la ventana de `PLF Progreso` mientras se monta (tras «Recalcular plan» la pestaña se vuelve a montar). `PLF Plan Semanal` ya no mantiene índices de sumas (SumIndexFields), que nadie usaba y encarecían cada línea guardada. Un producto sin previsión, stock, pedidos de ensamblado, propuesta ni semana cancelada en todo el horizonte no se graba (no hay nada que planificar; eran la mayoría de las ~280.000 líneas). Al acabar, «Recalcular plan» dice cuánto ha tardado y cuántos productos tienen plan. La pestaña Plan solo envía 13 semanas desde el foco (‹ › mueven una semana) y solo los productos con algo en esas semanas (previsión, pedidos de ensamblado, propuesta, stock negativo, cancelada o fabricación vencida).

### 3.3 Secuenciación (codeunit Secuenciador puro + Gestion Secuenciacion)
- **Ventana**: N semanas desde la semana del siguiente día laborable; si la primera semana con pendiente es anterior, la ventana se alarga. Las propuestas empiezan mañana.
- **Grupos**: uno por producto con lo pendiente (propuesta − imputada > 0, sin cancelar) de las semanas de la ventana. Se guarda la semana más temprana, si hay falta de pedido de venta y si hay déficit (stock proyectado < 0). Un producto sin formato no es candidato (como Node: `p.formato_id IS NOT NULL`).
- **Huecos**: línea del formato × día con minutos > 0. Los pedidos de ensamblado con día y línea ocupan su hueco primero, en su orden: solo sus minutos (sin mínimo y sin cambios entre ellos, ya están hechos). Después las propuestas ya colocadas, como cualquier propuesta.
- **Formato del bloque**: lo fija la primera fabricación con formato que entra en el hueco (el primer pedido de ensamblado si lo hay); las siguientes no lo cambian, pagan su cambio contra él.
- **Minutos** = redondeo hacia arriba de cantidad / botellas por hora × 60; las propuestas con el mínimo por fabricación de la configuración, los pedidos de ensamblado sin mínimo.
- **Pedidos de venta primero** (decisión de Fran del 24/12/2026, no es de Node): el stock del almacén se gasta en los pedidos de venta por orden de fecha; la del primero que no cubre es la «Fecha Limite Pedido» del producto. La fecha es la de «Fecha que manda en los pedidos de venta» de la configuración (envío, entrega solicitada, prometida o planificada; vacía, la de envío). Lo que tiene fecha límite se coloca antes que lo demás, por esa fecha, en un día anterior a ella; si no cabe, el primer día con hueco, con el aviso «No llega al pedido». Una fecha pasada es la más urgente.
- **Lo que no cabe** en las semanas que se proponen va a la primera semana posterior con hueco (hasta 8 más). Al abrir una semana con algo para pedidos de venta, lo ya propuesto en ella que no es para pedidos se saca y se vuelve a colocar detrás; no se tocan los pedidos de ensamblado ni lo colocado a mano («Colocada a Mano»). «Hasta Lunes» es la última semana del plan que cubre cada propuesta: lo pendiente de las siguientes se propone al abrirlas.
- **Puntuación** = falta de pedido·p + déficit·p + (nº semanas juntas − 1)·p + cantidad/10000·p. Dentro de cada grupo (con pedido y a igual fecha, o sin pedido) se coloca de mayor a menor puntuación; a igual puntuación, por orden de entrada.
- **Minutos extra al entrar en un día**: otro formato que el del bloque suma el cambio de formato, más la limpieza si el granel cambia o no se sabe. El mismo formato no suma nada, aunque cambie el granel. Un hueco sin formato no cuesta: el cambio entre días queda fuera de la jornada.
- **Coste del hueco** = semanas de desplazamiento·p − agrupar granel (mismo granel) + saturación·p equilibrio. Si hay que partir el bloque se suma: penalización de partir + minutos extra / minutos por punto + penalización si no es urgente + p agrupar granel. Partir solo se permite si la configuración lo deja. Gana el hueco de menor coste; a igual coste, por semana, día y línea.
- Motivos para no colocar: **Sin línea**, **Sin velocidad**, **Sin capacidad**.
- **Crear pedidos de ensamblado**: uno por propuesta colocada (`Validate` Item No., Location Code, Due Date = día, Quantity; `"Linea Fabricacion"`, `PLF Orden Dia`, `PLF Origen` = Planificador, `"Tipo documento"` por la clase del producto). BC calcula la fecha de inicio y crea las líneas desde la L.M. Antes se pide `Confirm` explicando qué pasa con Sí y con No.

### 3.4 Material (codeunit Calculo Material): graneles, insumos y semáforo
Reglas de Node (`insumos-dia-calculator`, `propuestas-calculator`), con datos de BC.
- **Fabricaciones** (tabla `PLF Fabricacion` temporal):
  - pedidos de ensamblado abiertos que vencen **desde hoy** (`PLFFiltrarAbiertas`): los vencidos no cuentan (decisión de Fran del 24/12/2026: pedidos pasados son pasados). Un embotellado consume en su `Due Date`; una elaboración, en su `Starting Date`. El consumo sale de `Assembly Line`;
  - propuestas con día; las **sin día**, el **último laborable de su semana** (no antes de hoy);
  - lo pendiente del plan, **repartido a partes iguales entre lunes y viernes** (cantidad / 5, sin mirar festivos), solo los días del cálculo.
  Lo que no es pedido de ensamblado se explota con la L.M. en unidad base.
- **Qué se explota**: todo lo que se fabrica (`PLFFabricable`: producto propio o granel con L.M. de ensamblado), también un producto propio que va dentro de otro (un pack): se descuenta de su stock y lo que falta se fabrica ese mismo día, sin antelación. Niveles: el mayor con que se llega a cada componente, protegido contra ciclos; se procesa por nivel ascendente.
- **Stock**: todos los almacenes más el de la distribuidora (`Item.PLFStockMaterial`; Node suma todas las ubicaciones). Un stock negativo se arrastra pero no es físico.
- **Lectura**: una vez por cálculo, las fichas de almacén del almacén, todas las L.M. (una consulta) y los graneles; cualquier otro producto se lee al llegar a él (solo los que intervienen), y las líneas de cada pedido de ensamblado, al cargar ese pedido.
- **Entradas**: compras pendientes de **cualquier almacén** por `Expected Receipt Date`; sin fecha no cuentan; las anteriores a hoy (**vencidas**) cuentan en cantidad el primer día pero en el semáforo son **rojo**. Lo que se fabrica: sus pedidos de ensamblado abiertos no vencidos por `Due Date`, hasta el último día del cálculo.
- **Por componente y día, solo los días con movimiento**: saldo = stock + recepciones + producción − necesidad. En lo que se fabrica, lo que falta (**Neta**, sin stock de seguridad, mínimo ni múltiplo):
  1. lo cubre primero una elaboración abierta del mismo producto que **termina después** (regla PLAN-01: empezando por la que termina más tarde, se le resta a su producción; no se vuelve a proponer pero llega tarde: «Adelantado Orden», rojo);
  2. el resto se **fabrica** ese día («Fabricar») y el saldo queda en 0.
- **Elaboraciones de granel** (lotes): por granel, en orden de día, cada lote empieza en un día con algo que fabricar y recoge los días hasta **«Días que se juntan en una elaboración»** después (configuración, 7 por defecto, como Node). La cantidad es la suma («A Elaborar», en el primer día del lote) y el inicio, el más temprano de sus días: **necesidad − antelación**, hacia atrás hasta un laborable. Antelación = `"Lead Time Calculation"` de la ficha de almacén o del producto; si no tiene, **«Días de antelación de una elaboración»** (configuración, 1 por defecto: el global de Node). El lote consume sus componentes en su inicio (cascada). Si ya hay una abierta ese día, al crearla se le suma la cantidad. Nunca se reduce ni se borra una abierta; lo sobrante se avisa.
- **Horizonte**: Graneles y Tablero calculan hasta el domingo + días que se juntan + la mayor antelación de los graneles + los días no laborables seguidos tras el domingo (máx. 14), como Node. Graneles enseña la semana y, aparte («empezarAntes»), los lotes que hacen falta después del domingo pero hay que empezar esta semana; «Crear elaboraciones» crea los que empiezan hasta el domingo.
- **Semáforo** (cola de cada día: elaboraciones, pedidos por `PLF Orden Dia` y nº de documento, propuestas, pendiente):
  1. físico de días anteriores (stock y producción ya terminada) → **verde**; lo que termina el mismo día que hace falta no llega (**rojo**);
  2. compras que llegan **antes** del día → **naranja**; compras vencidas → **rojo**;
  3. lo que se fabrica ese día → el estado de esa fabricación propuesta: todo su material en casa → **lila** («falta elaborar»); depende de una compra → **naranja**; le falta algo → **rojo**;
  4. el resto → **rojo**. Un resto de hasta min(0,5; 1 % de lo que consume) no cuenta (tolerancia de Node).
  Cada fabricación toma el peor color de sus consumos. Sin L.M. → «sin L.M.».
- **Insumos / compras** (por semana ISO, a partir de los días; los métodos de compra de Node con la **directiva de reaprovisionamiento** de BC, de la ficha de almacén o, si no hay, del producto: `Item.PLFPoliticaReposicion`):
  - Sin directiva, Lote a lote o Pedido (Node `bajo_pedido`, el único que usa Node hoy): si el saldo baja del stock de seguridad (0 si no tiene), Neta = lo que falta hasta él.
  - Cant. fija pedido (Node `foq`): si baja del punto de pedido, Neta = cantidad de pedido.
  - Cant. máxima (Node `min_max`): si baja del punto de pedido, Neta = inventario máximo − saldo.
  - A pedir = Neta subida a cantidad mínima y múltiplo; llega el primer día de la semana en que baja («Fecha Recepcion»); fecha de pedido = `GetPlannedStartingDate` con los plazos de BC. Lo pedido cuenta en las semanas siguientes.
  - Node `cobertura` y `por_periodo` no tienen equivalente en BC y nadie los usa; el colchón de Node en semanas de demanda tampoco (BC lo tiene en unidades).
  - **Proponer compras** (acción de Insumos): deja en la hoja de demanda de la configuración (plantilla y sección, que se vacía antes) una línea por insumo y semana con A pedir > 0 (producto, almacén, cantidad en unidad base, fecha de vencimiento = recepción, aceptar mensaje de acción) y abre la hoja; «Realizar mensajes de acción» de BC crea los pedidos de compra con el proveedor del producto.
  - Los productos que se fabrican no salen en insumos.
  - **Excel de la política desde Node**: `docs/Extraer-reaprovisionamiento-Node.py` genera `PLN-REAPROV.xlsx` (hoja «Producto», paquete PLN-REAPROV, tabla 27): directiva, punto de pedido, cantidad de pedido, inventario máximo, cantidad mínima, múltiplo, plazo y bloqueado compra de cada insumo, resueltos como Node (global > tipo > producto), más el proveedor preferente y su lote mínimo como información.
- **Velocidad** (mismo resultado): las compras pendientes y los pedidos de ensamblado abiertos se leen una sola vez al empezar (no una consulta por componente); la antelación de los graneles, con dos lecturas (fichas de almacén y graneles) y guardada para el resto del cálculo; el reparto del día recorre solo los consumos de ese componente y día (clave `Cola` de `PLF Consumo Material`: componente, fecha, orden en la cola, documento), no todas las fabricaciones del día, con esa clave puesta una sola vez para todo el cálculo; cada componente se lee una vez con su política, y el stock de todos los componentes (todos los almacenes) sale de una sola consulta agrupada (`PLF Calculo Plan.StockTodosAlmacenes`, query 53001) más su stock de la distribuidora. La L.M. de cada producto se lee con una sola consulta (query 53003 `PLF Componentes LM`: componente, unidades base de su unidad de medida y su clase), sin leer cada componente aparte; también el granel de un producto (`PLFGranel`). Las líneas de un pedido de ensamblado se leen enteras antes de añadir sus consumos, para no cortar la lectura. En la secuenciación de cada carga, los productos que ya están en la propuesta se descartan antes de calcular sus datos; lo que falta para los pedidos de venta sale de dos consultas para todos (`ProductosFaltaVentas`) y lo ya propuesto de cada producto, de una lectura de la propuesta (no una suma por producto). La ventana de progreso se refresca como mucho una vez por segundo.
- **Diferencias que quedan** con Node: el lote de granel consume sus componentes en su inicio (Node cuenta la cantidad el día de la necesidad y usa el inicio solo como corte del color: el semáforo sale igual); el físico de una elaboración abierta ya terminada cuenta verde (Node le da el color de los insumos de esa orden en su arranque); la antelación de una cadena granel → granel se encadena por fechas de inicio, no se acumula por ruta.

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
| 53001 | PLF Formato | Formato: línea (`PLF Linea`), botellas/hora, semanas de seguridad/cobertura alta/baja, fabricaciones anuales, límite de bajo pedido |
| 53002 | PLF Semana Temporada | Semana 1–53 → temporada |
| 53003 | PLF Prevision Semanal | Producto × semana: base del motor, factor, previsión final, «tiene ajuste» |
| 53004 | PLF Ajuste Prevision | Eje, código, desde/hasta semana, factor, cantidad anual, motivo |
| 53005 | PLF Plan Semanal | MPS producto × semana (persistente; también temporal en el cálculo) |
| 53006 | PLF Fabricacion | Propuestas de secuenciación (persistentes) y, como temporal, la lista unificada de fabricaciones con estado de material |
| 53007 | PLF Hueco Linea | Temporal: línea × día, capacidad, ocupado, formato y granel del bloque |
| 53008 | PLF Necesidad Material | Temporal: componente × fecha con bruta, entradas, saldo, a elaborar/pedir, fecha de inicio/pedido, nivel y clase |
| 53012 | PLF Linea | Línea de embotellado: código, descripción, bloqueada |
| 53009 | PLF Consumo Material | Temporal: fabricación × componente con necesidad, tramo cubierto (físico/compra/elaborar/falta) y estado |

**Extensiones**
| ID | Nombre | Responsabilidad |
|---|---|---|
| tableext 53000 | PLF Producto (Item) | `PLF Cod. Formato`, `PLF Accion Bajo Pedido`, `PLF Excluir Plan`; universo, clase, L.M. a unidad base, granel del producto, parámetros SKU/Item |
| tableext 53001 | PLF Cab. Ensamblado (Assembly Header) | `PLF Orden Dia`, `PLF Origen` (`PLF Con Dia` obsoleto); filtros de abiertas/no vencidas y tipo de documento |
| pageext 53000 | PLF Ficha Producto (Item Card) | Grupo «Planificador de fábrica» con los tres campos |

**Enums**: 53000 PLF Temporada (Baja, Alta) · 53001 PLF Accion Bajo Pedido (Automatica, Forzada, Excluida) · 53002 PLF Tipo Fabricacion (Pedido, Propuesta, Pendiente) · 53003 PLF Estado Secuenciacion (Pendiente, Colocada, Sin linea, Sin velocidad, Sin capacidad) · 53004 PLF Origen Fabricacion (Manual, Planificador) · 53005 PLF Estado Material (Hay, Compra, Elaborar, Falta, Sin LM) · 53006 PLF Eje Ajuste (Producto, Familia, Todos) · 53008 PLF Vista (Plan, Tablero, Graneles, Insumos) · 53009 PLF Accion Vista (las acciones de las cuatro pestañas) · 53010 PLF Estado Granel (Hay, Elaborar, Tarde, Falta) · 53011 PLF Tipo Mensaje (Info, Ok, Error).

**Valores en la pantalla.** Todo lo que distingue tipos, estados, pestañas o acciones es un enum en AL; en el JSON y en los eventos del control viaja como su identificador: el nombre del valor en minúsculas, sin espacios ni signos (`"Sin LM"` → `sinlm`, `"Stock fijo"` → `stockfijo`, `DetalleMaterial` → `detallematerial`). La conversión está solo en `PLF Vista Comun` (`Identificador`, `LeerVista`, `LeerAccion`).

**Codeunits**
| ID | Nombre | Responsabilidad |
|---|---|---|
| 53000 | PLF Calendario | Semana ISO, laborable, Pascua y clave de perfil, líneas (`PLF Linea`) y minutos por línea y día |
| 53001 | PLF Motor Prevision | Ventas → base → ajustes → `PLF Prevision Semanal`; `OnRun` = recalcular (cola de proyectos) |
| 53002 | PLF Calculo Plan | MPS: horizonte, cálculo por producto, cancelar semana, detalle, ¿desactualizado?; `OnRun` = recalcular todo |
| 53003 | PLF Secuenciador | Motor puro: puntuación, minutos, coste y colocación |
| 53004 | PLF Gestion Secuenciacion | Ventana, grupos, huecos, guardar propuesta, mover, crear pedidos de ensamblado (embotellado y elaboración) |
| 53005 | PLF Calculo Material | Pasada diaria multinivel: graneles, insumos, semáforo; crear elaboraciones; fecha de pedido |
| 53006 | PLF Vista Plan | JSON y acciones de la pestaña Plan |
| 53007 | PLF Vista Tablero | JSON, mover y acciones de la pestaña Tablero |
| 53008 | PLF Vista Graneles | JSON y acciones de la pestaña Graneles |
| 53009 | PLF Vista Insumos | JSON y acciones de la pestaña Insumos |
| 53011 | PLF Lector Excel | Pedir un Excel, sus hojas, leer una hoja, buscar columna por cabecera, valor de celda y número; la usan todas las importaciones |
| 53012 | PLF Configuracion Inicial | Exporta e importa la configuración inicial (acciones «Exportar / Importar configuración inicial» de la Configuración); también carga, tal cual, los ficheros de la extensión anterior |

**Páginas**: 53000 PLF Configuracion (Card) · 53001 PLF Formatos · 53002 PLF Semanas Temporada · 53003 PLF Previsiones Semanales (consulta) · 53004 PLF Ajustes Prevision · 53005 PLF Planificador (aloja el control add-in y pasa los eventos a la Vista que toca) · 53006 PLF Detalle Material (sobre la temporal de consumo, bajo demanda) · 53009 PLF Lineas.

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

**Plan**: `semanas[{lunes, etiqueta, temporada}]`, `productos[{producto, descripcion, formato, linea, politica:"cobertura|stockfijo|bajopedido|compra", stock, vencida, celdas[{lunes, prevision, imputada, propuesta, efectiva, existenciasInicio, cancelada}]}]`. Acciones: `recalcular`, `recalcularprevision`, `cancelarsemana` (clave `producto|lunes`), `porque` (clave), `abrirpedidos` (clave).

**Tablero**: `lineas[{codigo, descripcion}]`, `dias[{fecha, etiqueta, laborable, pasado}]`, `celdas[{linea, dia, capacidadMin, ocupadoMin, avisos[]}]`, `tarjetas[{clave, tipo:"pedido|propuesta", origen:"manual|planificador", documento, producto, descripcion, cantidad, minutos, linea, dia, orden, formato, granel, material:"hay|compra|elaborar|falta|sinlm", tarde}]`, `sinColocar[{clave, producto, cantidad, motivo}]`, `hayPropuesta`. Clave de tarjeta: `<tipo>:<nº>`, con el tipo como nº del enum `PLF Tipo Fabricacion` (0 pedido de ensamblado + su nº, 1 propuesta + su nº de mov.); la construye y la lee solo `PLF Fabricacion` (`ClaveTarjeta`, `LeerClaveTarjeta`) y la busca `PLF Gestion Secuenciacion.BuscarFabricacion`. Acciones: `generar`, `crearpedidos`, `actualizar`, `abrir`, `detallematerial`, `porque`.

**Graneles**: `dias[{fecha, etiqueta, laborable}]`, `graneles[{producto, descripcion, unidad, stock, dias[{fecha, necesidad, elaboracionAbierta, aElaborar, inicio, saldo, estado}], sobrante}]`. Acciones: `crearelaboraciones` (clave `granel|fecha`, o vacía = todas las de la vista), `abrir` (documento), `detalle` (clave `granel|fecha` → quién lo consume).

**Insumos**: `semanas[{lunes, etiqueta}]`, `insumos[{producto, descripcion, clase, unidad, proveedor, stock, stockSeguridad, primeraFalta, fechaPedido, celdas[{lunes, bruta, recepciones, existenciasInicio, neta, aPedir, fechaPedido}]}]`. La JS filtra «solo con falta». Acciones: `detalle` (clave `producto|lunes` → fabricaciones que lo piden), `abrircompras` (líneas de compra pendientes del producto).

---

## 6. Configuración (PLF Configuracion) y valores por defecto

| Grupo | Campo | Por defecto |
|---|---|---|
| General | Almacén | — (obligatorio) |
| General | Semanas horizonte (0 = semanas del año ISO) | 0 |
| Plan | Sem. seguridad alta / baja, Sem. cobertura alta / baja (si el formato no las tiene) | — (obligatorias) |
| Previsión | Semanas historia | 156 |
| Previsión (avanzado) | Amortiguación tendencia · Crecimiento mín. · máx. · Peso perfil grupo · Semanas antes/después Pascua | 0,5 · 0,5 · 2 · 0,05 · 2 / 1 |
| Secuenciación | Fecha que manda en los pedidos de venta | Fecha de envío |
| Secuenciación | Semanas ventana · % capacidad útil · Min. mínimos por fabricación | 3 · 90 · 30 |
| Secuenciación | Min. cambio de formato · Min. limpieza · Permitir partir bloque | 120 · 30 · Sí |
| Material | Días que se juntan en una elaboración · Días de antelación de una elaboración (sin plazo en la ficha) · Semanas del cálculo de insumos (0 = todo el horizonte) | 7 · 1 · 0 |
| Material | Plantilla y sección de la hoja de demanda (propuesta de compra) | — |
| Secuenciación (avanzado) | Pesos: falta de pedido · déficit · agrupar granel · equilibrio · lote grande · desplazar semana · agregar producto | 100 · 80 · 30 · 20 · 10 · 15 · 25 |
| Secuenciación (avanzado) | Penaliz. partir · Min. por punto · Penaliz. no urgente | 50 · 10 · 30 |
| Sistema (no editable) | Previsión calculada el · Plan calculado el | — |

Lo que sale de BC no se configura: calendario, festivos, plazos, stock de seguridad, cantidad mínima, múltiplo y stock fijo.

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
procedure ProductosFaltaVentas(var FechaFalta: Dictionary of [Code[20], Date])
procedure DetallePropuesta(NoProducto: Code[20]; Lunes: Date): Text
procedure Desactualizado(): Boolean
// PLF Gestion Secuenciacion
procedure GenerarPropuesta(): Text
procedure ProponerSemana(Lunes: Date): Boolean
procedure Mover(Clave: Text; Linea: Code[20]; Dia: Date; Posicion: Integer) Avisos: List of [Text]
procedure CrearPedidosPropuesta(): Text
procedure CrearPedidoEnsamblado(NoProducto: Code[20]; CantidadBase: Decimal; Dia: Date; Linea: Code[20]; OrdenDia: Integer; LunesPlan: Date): Code[20]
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

Dependencias: A, B, C y D solo se tocan por firmas fijadas (B lee la tabla 53003; C lee 53005 y llama a `ProductosFaltaVentas`; D llama a `CargarFabricaciones` y `CrearPedidoEnsamblado`). E solo usa firmas.

---

## 8. Decisiones (cerradas por Fran el 22/12/2026)

0. **Todos los datos salen de BC; el planificador solo guarda configuración** (Fran, 23/12/2026). Lo propio que queda y por qué: configuración y ajustes (53000 Configuración, 53001 Formato, 53012 Línea, 53002 Semana temporada, 53004 Ajuste previsión); la venta de la distribuidora al mercado (53011, dato externo que no existe en BC, de su Excel); y resultados del cálculo (53003 Previsión semanal, 53005 Plan semanal, 53006 propuestas del tablero; lo que se fabrica acaba en pedidos de ensamblado de BC). L.M., productos, stock, ventas, compras, pedidos de ensamblado, plazos, calendario y el código de producto en la distribuidora (referencias de producto) son de BC. Antes de crear una tabla propia, buscar dónde lo guarda BC.

1. **Distribuidora (DT): se importa su Excel, como en src.** La previsión separa dos lados: propio (ventas de BC menos lo vendido al «Cliente DT» de la configuración) y DT (venta real de la distribuidora al mercado, importada del Excel). Hace falta: «Cliente DT» en la configuración, sus referencias de producto de BC (código DT; de baja = fecha final pasada) y la importación de salidas DT. Se toma de F:\AL\Planificador\src (PLNSalidasPrevision ImportarSalidasDT/ImportarEstadoDT, PLNCorrespondenciaDT, PLNSalidaSemanal) reprogramado al mínimo. La previsión final = propio + DT; el ajuste puede aplicarse a cada lado. Un lado de baja da 0. Bloque A.
2. **Líneas en tabla propia `PLF Linea`; minutos por día en la configuración** (Fran, 23/12/2026). BC no tiene las líneas; antes eran recursos de BC y se quitó «Grupo de recursos de las líneas». El código no puede ser más largo que `"Linea Fabricacion"`. Capacidad, sobre la lógica de Node (`cargarSlots`): los minutos son por día de la semana y comunes a todas las líneas (campos «Minutos de línea los lunes» … «domingos» de la configuración; Node: `capacidad_dia_1_min` … `_7_min` = 465 L–J, 405 V, 0 S–D; por defecto 480 L–V y 0 S–D). Festivos y vacaciones de Node = día no laborable del calendario de BC → 0. `laborable_extra` de Node = cambio del calendario (personalizado del almacén/empresa o base) para esa fecha, sin repetición y laborable → si ese día de la semana tiene 0 minutos, la media de lunes a viernes. Útiles = minutos × «% de la capacidad que se fabrica», hacia abajo. El plan (qué producir) no usa capacidad, como en Node; solo la secuenciación y el tablero. Requisito: un calendario base con sábado y domingo no laborables (Node los da por no laborables sin excepción).
3. **Recálculo de las dos maneras.** Campo de configuración «Recalcular al cambiar un pedido de ensamblado» (por defecto No).
   - Sí: un suscriptor a Assembly Header (insert/modify/delete, solo tipo Order y almacén de la configuración) recalcula el plan de ese producto.
   - No: no se recalcula, pero se marca el plan como desactualizado.
   - En ambos casos, cualquier cambio manual (pedidos de ensamblado o movimientos de producto posteriores al último cálculo) hace que las vistas avisen «Plan desactualizado: recalcule» en la cabecera. También el botón y la cola de proyectos.
4. **Formato del producto a mano** en la ficha (sin asignación automática por atributos en la v1). Excepción: la carga inicial (codeunit 53012) lo calcula una vez para los productos propios sin formato con los atributos de envase del Excel PLN-FORMATOS; los atributos no se guardan.
5. **Propuesta de secuenciación común**, no por usuario.

**Convivencia con src.** Si las dos extensiones están en la misma empresa, los suscriptores de src (recalcular MPS, elaboración automática de granel) también actúan sobre los pedidos de ensamblado que cree PLF. Probar PLF en otra empresa o con src desinstalada.

---

## 9. Estado del bloque 0

Hecho el 22/12/2026. Compila con CodeCop, UICop y PerTenantExtensionCop: 0 errores, 0 avisos. JS validado de sintaxis.

**Ficheros en `src_new\`**
| Fichero | Objeto |
|---|---|
| PLFConfiguracion.Table.al / .Page.al | table 53000 / page 53000 PLF Configuracion (`LeerConfiguracion()`; grupos General, Plan, Previsión, Secuenciación, «Ajustes avanzados», «Últimos cálculos») |
| PLFFormato.Table.al / PLFFormatos.Page.al | table 53001 / page 53001 (la línea se relaciona con `PLF Linea`) |
| PLFSemanaTemporada.Table.al / PLFSemanasTemporada.Page.al | table 53002 / page 53002 |
| PLFPrevisionSemanal.Table.al / PLFPrevisionesSemanales.Page.al | table 53003 / page 53003 (no editable) |
| PLFAjustePrevision.Table.al / PLFAjustesPrevision.Page.al | table 53004 / page 53004 |
| PLFPlanSemanal.Table.al | table 53005 |
| PLFFabricacion.Table.al | table 53006 |
| PLFHuecoLinea.Table.al | table 53007 (`TableType = Temporary`) |
| PLFNecesidadMaterial.Table.al | table 53008 (`TableType = Temporary`) |
| PLFConsumoMaterial.Table.al / PLFDetalleMaterial.Page.al | table 53009 (`TableType = Temporary`) / page 53006 con `Cargar(var TempConsumo)` |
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
- Tabla 53011 **PLF Salida DT** (`"No. Producto"`, `Lunes`, `Cantidad` con SIFT). La venta propia no se guarda: sale de los movimientos de producto. El código del producto en la distribuidora y si está de alta están en las **referencias de producto** de BC (tipo Cliente, «Cliente DT» de la configuración; de baja = fecha final pasada); la tabla 53010 y la página 53007 propias se eliminaron el 23/12/2026.
- Configuración: además de la sección 6, `"Cliente DT"`, `"Recalcular Al Cambiar"` (por defecto No) y `"Plan Desactualizado"` (sistema; para marcar el plan cuando un pedido de ensamblado cambia y no se recalcula, decisión 3, también al borrar, que no deja rastro).
- Las semanas se guardan por **lunes** (`Date`), no por clave año·semana: `PLF Prevision Semanal`, `PLF Plan Semanal`, `PLF Salida DT`. El ajuste usa `"Desde Fecha"`/`"Hasta Fecha"` (cualquier día de la semana; vacía = sin fin).
- Codeunit 53010 **PLF Vista Comun**: el sobre común (sección 5) y las fechas aaaa-mm-dd, para que las cuatro vistas no lo repitan.
- `PLF Calendario`: añadidas `LunesDeClave(Clave)` y `EtiquetaSemana(Fecha)`; `Lineas` renombra su parámetro a `ListaLineas` (no puede llamarse como el método). `Lineas` lee `PLF Linea` (la longitud del código la comprueba la tabla). `DiasHabilesSemana` devuelve como mínimo 1.
- Vistas: `Accion(IdAccion: Text; Clave: Text): Text` devuelve el mensaje que la página manda a `MostrarMensaje` (tipo ok). `PLF Vista Tablero.Mover(...)` devuelve los avisos como `JsonArray`.
- `PLF Motor Prevision`: `ImportarSalidasDT()` e `ImportarEstadoDT()` sin parámetros (piden el fichero).
- `PLFFiltrarAbiertas` filtra Order, almacén, `"Remaining Quantity (Base)"` > 0 y `"Due Date"` desde max(DesdeFecha, WorkDate) hasta HastaFecha (vacía = sin fin).

**Notas para los bloques**
- `PLF Fabricacion`: `Fecha` es la fecha en que consume material (día, vencimiento o lunes) y `"Orden Cola"` el orden dentro de esa fecha (clave `Cola`); `Dia` solo se rellena si tiene día. Clave `LineaDia` con SIFT de `Minutos`.
- Contrato JS: el núcleo pinta pestañas, cabecera (plan calculado, modo oscuro), aviso de desactualizado, barra (anterior/etiqueta/siguiente, fecha, Hoy, y las `acciones` del JSON) y mensajes/avisos. Las acciones con `requiereSeleccion` mandan `PLF.seleccion()`; las demás mandan clave vacía. Utilidades para las vistas: `PLF.el`, `PLF.numero`, `PLF.leerFecha`, `PLF.textoFecha`, `PLF.elegir(clave)`, `PLF.seleccion()`, `PLF.accion(id, clave, textoEspera)`, `PLF.mover(clave, linea, dia, posicion)`, `PLF.redibujar()`. Clases comunes: `plf-vacio`, `plf-elegido`, `plf-punto` + `plf-mat-<estado>`.
- Arranque: `inicio.js` llama a `PLF.iniciar()`, que solo lanza `AlListo`: no se calcula nada hasta que se elige una pestaña («Elija una pestaña para empezar»). Si la pantalla se vuelve a montar (por ejemplo, al cerrar una ventana modal encima), `AlListo` devuelve lo último que tenía sin recalcular. La página guarda lo montado de cada pestaña y fecha (`DatosMontados`): volver a una pestaña o semana ya vista no recalcula; se vacía con cualquier acción que no sea de consulta (incluida «Actualizar», que ahora tienen las cuatro pestañas) y al mover. El tablero guarda en sus instancias de `PLF Calendario`, `PLF Gestion Secuenciacion` y `PLF Calculo Material` lo leído de BC (configuración, calendario, productos y formatos; stock, fichas de almacén, antelación de graneles, L.M. y líneas de los pedidos de ensamblado, que `PLF Calculo Material.LeerDatos` lee una vez con una lectura por tabla): mover solo vuelve a leer propuestas, plan y entradas (compras y pedidos de ensamblado). La página llama a `PLF Vista Tablero.Invalidar` (nuevas instancias) antes de cualquier acción que no sea de consulta, en cualquier pestaña, también «Actualizar» y antes de generar. Insumos guarda su cálculo de material en `PLF Vista Insumos` y lo reutiliza al cambiar de semana y en «Quién lo consume»; se recalcula con «Actualizar», con «Proponer compras» y tras cualquier acción en otra pestaña (`Invalidar`). `PLF Calculo Material.Calcular` muestra la ventana de `PLF Progreso` (leer, consumos por fabricación, reparto por componente); la página solo carga datos en `AlCambiarVista`/`AlNavegar`/`AlAccion`/`AlMover`. Las acciones que solo consultan (`PLF Vista Comun.SoloConsulta`: por qué, detalle de material, abrir, compras y pedidos) no vuelven a montar la pestaña: solo se enseña su mensaje.

### 9.E1 Pantallas Plan e Insumos

- **Periodo = foco dentro del horizonte.** Plan e Insumos enseñan todas las semanas del horizonte (`PLF Calculo Plan.ConstruirHorizonte`). `periodo` es la semana de la fecha pedida, llevada dentro del horizonte; `anterior`/`siguiente` mueven el foco una semana (vacíos en los extremos). La JS desplaza la parrilla hasta `periodo.desde` y la resalta.
- `semanas[]` lleva también `temporada` en Insumos (mismo constructor que Plan).
- `PLF Vista Plan` tiene dos procedimientos públicos que usa también `PLF Vista Insumos`: `SobreHorizonte(Vista, Fecha): JsonObject` (sobre + `semanas`) y `LeerClave(Clave, ExigirSemana, var NoProducto, var Lunes)` (clave `producto|lunes`). Si otra vista los necesita, conviene pasarlos a `PLF Vista Comun`.
- Claves: clic en una casilla = `producto|lunes`; clic en la cabecera de la fila = `producto|` (sirve para `abrirpedidos`, `detalle` de todo el horizonte y `abrircompras`; `cancelarsemana` y `porque` piden semana).
- `recalcularprevision` pregunta (Confirm) si recalcula también el plan; Sí = previsión y plan, No = solo previsión.
- Insumos: `primeraFalta` = primera semana con `neta` > 0 y `fechaPedido` la de esa semana. No salen los graneles (`Es Granel`) ni los productos propios. `detalle` recalcula el material y abre `PLF Detalle Material` filtrado por componente (y semana); `abrircompras` abre «Líneas de compra» (pedido, producto, almacén, pendiente > 0). `abrirpedidos` abre «Pedidos de ensamblado» del producto en el almacén.
- JS: `plan.js` define utilidades que reutiliza `insumos.js` (se carga antes): `PLF.parrilla(opciones)` (tabla fila × semana con cabecera y dos columnas fijas, selección, doble clic y memoria de desplazamiento), `PLF.buscador`, `PLF.casa`, `PLF.leyenda`, `PLF.escapar`. Estilos en `planificador.css`, bloques «Plan» e «Insumos».

### 9.A Bloque A: Previsión

Hecho el 22/12/2026. Compila sin avisos. Ficheros: `PLFMotorPrevision.Codeunit.al`, `PLFVentasProducto.Query.al` (nueva), páginas 53003, 53004 y 53007, y métodos de las tablas 53004, 53010 y 53011.
- **Historia**: venta semanal de los productos del universo desde «Semanas historia» atrás hasta la semana pasada, en una temporal de `PLF Prevision Semanal` («Base Propia» = venta propia de la query, sin el «Cliente DT»; «Base DT» = `PLF Salida DT`). Semanas negativas a 0. La línea con producto vacío es el grupo (suma del universo, los dos lados).
- **Por lado** (propio y DT, cada uno con su serie): nivel, tendencia (bloques de 52 semanas, solo si ya vendía al empezar el bloque y la historia llega) y perfil = venta / días hábiles de cada semana del año móvil vivida; las no vividas, peso medio. Cada semana prevista toma el peso de la semana del año móvil con su misma clave de perfil (`ClavePerfil`) o, si no está, de su mismo número de semana. Cuota = peso · hábiles / Σ del año ISO, mezclada con el grupo salvo cero propio.
- **Ajustes**: `PLF Ajuste Prevision.BuscarVigente` (eje más concreto, vigencia, lado; a igual eje, el nº mayor). Factor × base, o «Cantidad anual» repartida con el perfil del grupo del año. DT de baja o sin correspondencia → lado DT a 0.
- Las semanas son las de `PLF Calculo Plan.ConstruirHorizonte` (una sola definición del horizonte). Se borra toda `PLF Prevision Semanal` y se vuelve a escribir; «Previsión calculada el» al terminar.
- **Excel DT** (como en src): hoja «Historico de salidas» (`CalendarYearWeek`, `Cod_prod_AND`, `Salidas_DT`; cada semana del Excel va a la ISO de su primer día; reemplaza el rango del fichero; no importa la semana en curso ni futuras; semana mal escrita o fila repetida rechazan el fichero) . Los productos de la distribuidora no se importan: son las referencias de producto (Item Reference) de tipo Cliente del «Cliente DT»; de alta = referencia vigente hoy (`Item.PLFDeAltaEnDT`). «Productos de la distribuidora» en Previsiones semanales las abre (`PLF Motor Prevision.AbrirProductosDT`). Stock: hoja «Paletizados_StockProdAcab» (`RefProdAcabadoAND`, `InventarioBotellas DT`, en unidad base), como en Node; celda vacía no cambia el producto, 0 sí; se exporta en el mismo formato (`PLF Motor Prevision.ImportarStockDT`/`ExportarStockDT`, acciones en Previsiones semanales).
- **Procedimientos públicos nuevos**: `PLF Motor Prevision.RecalcularConfirmando(): Text` (pregunta explicando Sí/No y devuelve el mensaje; lo usan las páginas y puede usarlo `recalcularprevision` de la Vista Plan); `PLF Ajuste Prevision.BuscarVigente(NoProducto; Familia; Lunes; EsDT): Boolean`; `Item.PLFDeAltaEnDT(ClienteDT): Boolean`, `PLFGuardarReferenciaDT(ClienteDT; CodProductoDT; EstaDeAlta)` y `PLFFiltrarReferenciasDT`; `PLF Salida DT.Sumar(NoProducto; LunesSemana; Cantidad)`.
- **Cambio en la tabla 53004**: `Codigo` relaciona con `Item` o `"Familia Producto"` según el eje y se valida (vacío en Todos); cambiar el eje vacía el código; «hasta» no puede ser anterior a «desde».

### 9.B Bloque B: Plan (MPS)

Hecho el 22/12/2026. `PLFCalculoPlan.Codeunit.al` compila sin avisos; las páginas 53001 y 53002 no cambian (los ToolTip están en sus tablas).
- **Cálculo por producto**: el plan del producto se borra y se vuelve a escribir; antes se guardan sus semanas canceladas en una temporal y se reponen. `RecalcularTodo` hace lo mismo para todos (los productos que salen del universo pierden su plan) y anota «Plan calculado el» con la hora de **antes** de calcular y quita «Plan desactualizado».
- **Previsión anual** (bajo pedido automático y lote mínimo) = `CalcSums` de `PLF Prevision Semanal` en las semanas del horizonte, como Node (`previsionAnual`). Bajo pedido automático solo si el límite del formato es > 0.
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
- Tablero, `tarjetas[]`: van ordenadas por línea, día y orden; `dia` vacío = columna «Pendiente de día»: propuestas sin día de la semana vista (por `Fecha`, el lunes de la semana en que se desprogramaron o su semana del plan) y pedidos de ensamblado sin día (`Assembly Header."PLF Sin Dia"`, como las FI con `dia_asignado = 0` de Node). Cualquier tarjeta con día se puede soltar en «Pendiente de día»: el pedido de ensamblado pasa a vencer el último laborable de su semana, pierde el orden y no ocupa capacidad; toma el material ese día detrás de los que tienen día (Node: final de su semana). Al soltarlo en un día vuelve a tener día. Doble clic en una tarjeta: la página «Detalle de material» de esa fabricación (lo que consume y con qué se cubre) con, arriba, por qué se fabrica esa cantidad (el «Por qué» del plan de cada semana que junta). `tarde` solo en propuestas colocadas después de su semana. Los pedidos de ensamblado vencidos no salen (no entran en las fabricaciones).
- Tablero, `sinColocar[{clave, tipo, producto, descripcion, cantidad, tipoMotivo, motivo, lineaFormato}]`: lo de la semana que no va a ninguna celda. `tipoMotivo` es el caption del enum 53012 `PLF Motivo Sin Colocar` (formato sin línea, línea del formato no válida, pedido con una línea que no es de embotellado, formato sin velocidad, sin minutos de línea esta semana, no cabe en un día, sin hueco esta semana) y `motivo` el detalle con las cifras: minutos que necesita (cantidad / botellas por hora), minutos útiles del mejor día y minutos libres de la línea del formato el día con más hueco desde mañana (útiles − tarjetas). «Sin capacidad» del secuenciador se precisa en: sin minutos (ningún día tiene minutos), no cabe en un día (necesita más que el mejor día) o sin hueco (cabría, pero los días ya están ocupados); si ahora hay un día con minutos libres suficientes, «ahora cabe» (al generar no cabía: generar o arrastrar). La pantalla los muestra en un panel a la derecha (botón «⚠ n» de la esquina; la leyenda va siempre visible encima de la rejilla), con cuántos hay de cada motivo; la acción «Detalle sin colocar» (consulta) abre la página 53011 `PLF Sin Colocar` con todas las cifras (exportable a Excel). Las cifras van en campos 60-65 de `PLF Fabricacion`, solo usados en temporal. Se pueden arrastrar a su línea para colocarlos a mano.
- Tablero, acciones: `crearpedidos` solo se envía si hay propuesta colocada. `abrir` de una propuesta enseña sus datos en un mensaje de BC; `porque` enseña `DetallePropuesta` de cada semana que junta la propuesta (de un pedido de ensamblado, la de su semana de vencimiento). `detallematerial` usa el cálculo de material de la última carga de la vista (la página guarda la instancia de la codeunit).
- Tablero: el semáforo de una propuesta se toma de `TempFabricacion.Get(nº propuesta)` (CargarFabricaciones conserva el número de la propuesta guardada).
- Graneles: `estado` = `hay` | `elaborar` | `tarde` (hay que elaborar y la fecha de inicio ya ha pasado) | `falta` (saldo negativo sin elaboración propuesta). Solo vienen los días con movimiento de cada granel; `sobrante` = suma de la semana. `stock` = inventario actual en el almacén.
- Graneles, acciones: `crearelaboraciones` aparece dos veces (sin selección = todas las de la semana; con selección = la celda `granel|fecha`); `abrir` recibe `granel|fecha` (no el documento) y abre la lista de pedidos de ensamblado de ese granel con vencimiento ese día; `detalle` abre la página 53006 con los consumos del granel ese día.
- El material de ambas vistas se calcula desde hoy hasta el domingo de la semana vista; una semana pasada sale vacía.

### 9.C Bloque C: Secuenciación
Hecho el 22/12/2026 (`PLFSecuenciador.Codeunit.al`, `PLFGestionSecuenciacion.Codeunit.al`). Compila sin avisos en estos ficheros.
- **Cambio compartido**: `PLF Fabricacion` tiene una clave nueva `Prioridad` (`Puntuacion`, `"No. Mov."`) para colocar de mayor a menor puntuación con `SetAscending`.
- `PLF Secuenciador` (sin base de datos; la configuración llega por parámetro): `Secuenciar(var TempFabricacion; var TempHueco; Configuracion)`, `CalcularMinutos(Cantidad; BotellasHora; ConMinimo; Configuracion)` (0 sin velocidad; sin mínimo para pedidos de ensamblado) y `Ocupar(var TempHueco; TempFabricacion; Configuracion): Integer` (suma minutos y, si no es pedido de ensamblado, el cambio de formato/limpieza contra el formato del bloque; la primera con formato fija `Formato Bloque`/`Granel Bloque`; devuelve el orden en el día). `PLF Gestion Secuenciacion.OcuparHuecos` ocupa primero los pedidos y después las propuestas.
- **Orden en la celda único** para pedidos de ensamblado (`PLF Orden Dia`) y propuestas (`Orden Dia`). `Mover` renumera la celda 1..n con la movida en `Posicion` (desde 0); solo a la línea del formato del producto (si no, error). Avisos: día pasado, propuesta más tarde que su semana, línea sin capacidad o capacidad superada (con cambios y limpiezas). Mover un pedido de ensamblado valida `"Due Date"` (el plan queda desactualizado por la decisión 3).
- `GenerarPropuesta` pregunta si ya hay propuesta (se pierde lo movido a mano). `CrearPedidosPropuesta` crea con el orden de la propuesta, recalcula el plan de esos productos (si «Recalcular al cambiar» está activo ya lo hace el suscriptor) y borra toda la propuesta; lo que no tenía día vuelve a ser pendiente del plan. `CrearPedidoEnsamblado` con `OrdenDia` = 0 y línea lo pone al final de la celda.
- `CargarFabricaciones` vacía `TempFabricacion` y carga: la propuesta guardada (con día por su día; **sin día también**, por `Fecha` = lunes de la semana en que está pendiente, con su motivo en `Estado`), conservando su `"No. Mov."`; los pedidos de ensamblado abiertos no vencidos (embotellados y elaboraciones) y, salvo que se pida sin él (Insumos por defecto), lo pendiente del plan que la propuesta no cubre, numerados detrás de la última propuesta. La cobertura: la suma de la propuesta del producto (`CalcSums`) se descuenta de sus semanas pendientes desde la actual, en orden. Lo que no tiene día lleva `Fecha` = lunes, y no antes de `DesdeFecha`. `"Orden Cola"`: elaboración 0, pedido de ensamblado `PLF Orden Dia` + 1, propuesta y pendiente detrás del último pedido de ensamblado de su fecha.

### 9.F Unión de los bloques (22/12/2026)

Compila todo junto (45 ficheros AL): 0 errores, 0 avisos con CodeCop, UICop y PerTenantExtensionCop. JS validado.

- **Sobre del horizonte y clave producto|lunes** pasan de `PLF Vista Plan` a `PLF Vista Comun` (`SobreHorizonte`, `LeerClave`), que es donde viven las piezas comunes de las vistas.
- **Recalcular previsión** desde el Plan usa `PLF Motor Prevision.RecalcularConfirmando`, la misma pregunta que en las páginas de previsión. Mientras recalcula muestra la ventana de `PLF Progreso` (codeunit 53013, reutilizable para cualquier proceso largo): paso, barra, hechos de total, tiempo que lleva y estimación de lo que queda por el ritmo del paso; sin interfaz no hace nada. La usan también «Recalcular plan» (`PLF Calculo Plan.RecalcularTodo`: preparar y producto a producto) y «Generar propuesta» (`GenerarPropuesta`: leer el plan, preparar productos, capacidad, colocar fabricación a fabricación en `PLF Secuenciador.Secuenciar`, guardar). En la carga del Tablero (`ProponerSemana`) no se abre. Al preparar los grupos, «falta para pedidos de venta» solo se calcula de los que tienen formato. Ya no recalcula el plan a la vez: el plan queda «desactualizado» y se recalcula con su acción.
- **Plan desactualizado** también cuando «Previsión calculada el» es posterior a «Plan calculado el».
- **Previsión y horizonte:** el motor escribe la previsión de las semanas del horizonte (`PLF Calculo Plan.ConstruirHorizonte`). Como en Node (`sumarPrevision`), las semanas de seguridad y de cobertura se cortan en la última semana del horizonte.
- **Insumos** incluye los graneles que se compran (sin L.M.); solo quita los productos propios. El detalle usa `Cargar(TempConsumo, TempFabricacion)` y dice qué pedido de ensamblado o elaboración consume.
- **Tablero:** las elaboraciones propuestas por el cálculo de material no salen como tarjetas (el tablero lee las propuestas de la tabla, no de la temporal).
- **Pedido de ensamblado manual** (Fran, 22/12/2026): cuenta igual que cualquier otro, en el plan y en el material. Se quita la regla que cancelaba las propuestas de las semanas anteriores a un pedido de ensamblado manual. El origen solo se usa para enseñarlo en el tablero.
- **Pedidos de ensamblado abiertos con fecha pasada** (Fran, 22/12/2026): no cuentan ni en el plan ni en el material ni en el tablero; solo se enseñan como «Fab. vencida» en el Plan.
- **Perfil y área de trabajo** (22/12/2026): perfil «PLF PLANIFICADOR FABRICA» con la página 53008 «PLF Planificador RC». Arriba, el planificador (Plan, Tablero, Graneles, Insumos), las previsiones y los pedidos de ensamblado; debajo, consultar y configurar; acciones «1. Recalcular previsión» y «2. Recalcular plan». `PLF Motor Prevision` al ejecutarla un usuario pregunta antes de sustituir la previsión; desde la cola de proyectos recalcula sin preguntar.

### Carga inicial (codeunit 53012 PLF Configuracion Inicial)
- **Exportar configuración inicial**: un JSON con la misma forma que el de la extensión anterior (`tablas` → `id` y `registros` por nº de campo, valores en formato XML), así que lo vuelve a leer «Importar configuración inicial», aquí o en otra empresa. **Regla (Fran, 23/12/2026): va todo lo que es configuración inicial o afecta a los cálculos**; al crear una tabla o un campo así, o al leer un campo nuevo de BC en un cálculo, añadirlo en el mismo cambio. Tablas y campos salen de `TablasConfiguracion` y `CamposTabla`, las mismas al exportar y al importar; el orden de las tablas es el de importación (lo que otra tabla valida va antes).
  | Qué | Tabla | Qué va |
  |---|---|---|
  | Calendario | Base Calendar, Base Calendar Change, Customized Calendar Change | Todo |
  | | Company Information | Calendario base |
  | | Location | El almacén de la configuración: calendario base y tiempos de manipulación de entrada y salida |
  | Plazos | Inventory Setup | Plazo de seguridad por defecto y tiempos de manipulación |
  | | Vendor | Plazo y calendario base |
  | Planificador | PLF Configuracion, PLF Linea, PLF Formato, PLF Semana Temporada, PLF Ajuste Prevision | Todos los campos, menos el estado (últimos cálculos, «Plan desactualizado») y el nº automático de los ajustes (se reconocen por eje, código, fechas y venta) |
  | Productos | Item | Todos: clase, estado, tipo de familia, bloqueado, sistema de reposición, proveedor, directiva, punto y cantidad de pedido, stock de seguridad, cantidad mínima, múltiplo, plazo, plazo de seguridad y los campos PLF |
  | | Stockkeeping Unit | Del almacén de la configuración: los mismos parámetros que el producto |
  | | Item Vendor | Plazo |
  | | Item Reference | Las del cliente distribuidora (código DT, fechas inicial y final) |

  Al importar: se busca cada registro por su clave y solo se escribe lo que cambia. Productos, proveedores, almacén, empresa y configuración de inventario solo se actualizan; fichas de almacén y proveedores de producto se crean si el producto existe. Los campos de BC se validan (en el orden de la lista); las tablas del planificador se copian tal cual. No van las L.M. (son la definición del producto) ni los movimientos (histórico, stock, pedidos).
- Lee los Excel de paquetes RapidStart de la extensión anterior sin tocarlos. Cada hoja se reconoce por A1 (paquete) y C1 (tabla); las columnas, por la cabecera de la fila 3. Hojas desconocidas se saltan; un error no deja nada importado.
- **PLN-FORMATOS**, hoja 52001: crea o actualiza `PLF Formato` (código, descripción, línea, botellas/hora, semanas de seguridad y cobertura alta/baja, fabricaciones al año, límite de bajo pedido). Da de alta en `PLF Linea` las líneas que no existen (sin minutos) y dice cuántas. Hoja 27 (atributo de envase de botellas y cajas): solo en memoria. Con las dos, a cada producto propio **sin** formato se le pone el formato cuya pareja botella-caja casa con los componentes de su L.M. Como el Excel no dice qué componente es botella y cuál caja, casa si un componente tiene el atributo de botella y otro distinto el de caja (formato sin caja: la L.M. tiene un solo componente con atributo). Si casan varios formatos no se asigna (se cuentan como dudosos). Hoja 52018 (atributos): no se usa.
- **PLN-BAJOPEDIDO**: `Item."PLF Accion Bajo Pedido"` («Forzar bajo pedido» → Forzada, «Excluir de bajo pedido» → Excluida, «Automático» → Automática).
- **PLN-STOCKFIJO**: `Item."Reordering Policy"`, `"Reorder Point"`, `"Reorder Quantity"` con `Validate`.
- **ConfiguracionPlanificador.json** (acción «Descargar configuración base» de la Configuración MPS antigua; registros por nº de campo en formato XML): 52000 Config. MPS → almacén (70), horizonte, semanas por defecto, minutos de línea por día (50–56) y ajustes de secuenciación (los minutos se redondean). 52006 Config. Prevision → cliente DT, años de histórico × 52 = semanas de historia, tendencia, perfil del grupo y Pascua. 52001 Formato → igual que la hoja del Excel (misma rutina `GuardarFormato`). 52002 Semana Temporada → `PLF Semana Temporada`. Se valida cada campo.

## APIs de consulta (MCP)

Páginas API de solo lectura `PLF API *` (53050-53066), publicador `tunel`, grupo `planificador`, versión `v1.0`: las tablas propias y lo de BC que usan los cálculos (productos, fichas de almacén, unidades, ensamblado, L.M., compras y ventas pendientes). Sirven para revisar datos desde el servidor MCP de BC.
