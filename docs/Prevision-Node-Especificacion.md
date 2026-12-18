# Previsión semanal de Node: especificación para replicarla en BC

Fuente: `F:\Proyecto Victor\modules\planning` (y `planning\demanda`), `modules\import`. Leído el 2026-12-16. Rutas relativas a `planning\` salvo que se indique.
**No están en el repo** `shared/*` (semana BC, ISO, Pascua, horizonte, día de negocio, `prevision-plan.js`) ni `docs/PREVISION_DEMANDA.md`: lo marcado **[deducido]** sale de usos y tests.

---

## 1. Resultado que consume el MPS

Por **producto × año ISO × semana ISO**, en unidades (botellas), separado en **AND** y **DT**. El MPS usa `AND + DT`.

`cargarPrevisiones` (`propuesta-cargadores.js:381-408`) lee el horizonte y 3 años atrás. Si falta la fila de una semana, busca la misma semana en el año anterior, hasta 3 años atrás; un 0 explícito cuenta como dato. **Esto ya está replicado en BC** (`LoadForecast` / `GetCyclicForecast`).

Cifra final de cada celda y cada lado (`shared/prevision-plan.js` [deducido]):

```
base  = fuente "espejo"            → espejo
        fuente "motor" y la celda tiene baseline en los dos lados → baseline del motor
        fuente "motor" sin baseline → espejo  (origen "espejo_sin_baseline")
final = base × factor del ajuste del planificador (si lo hay)
```

## 2. Las dos numeraciones de semana

- **Semana BC**: de lunes a domingo, **recortada por el año civil**. La semana 1 va del 1 de enero al primer domingo. Un año tiene 53 semanas, o 54 si es bisiesto y empieza en domingo. Es la numeración del histórico de salidas. **En BC no se usa desde el 2026-12-17:** todo va por semana ISO y la semana BC solo se convierte al importar el Excel de DT.
- **Semana ISO**: es la de la previsión, el plan y los ajustes.
- **Correspondencia**: cada semana BC pertenece a la semana ISO de su primer día (verificado en 2008-2040: ninguna semana BC se parte entre dos ISO). Una semana ISO = 1 o 2 trozos BC; por ejemplo, la ISO 2026-W01 = BC 2025-W53 + BC 2026-W1 (`espejo-semanas.js:110-158`).
- **Día de negocio**: fecha en hora de Madrid [deducido].

## 3. Datos de entrada

| Dato | Hoy en Node | Origen | Uso |
|---|---|---|---|
| Salidas semanales AND y DT | `planning.salida_semanal` (producto, año BC, semana BC, cantidad_and, cantidad_dt) | Excel de BC, hoja «Historico de salidas»: `CalendarYearWeek` (AAAA-S), `Cod_prod_AND`, `Salidas_AND`, `Salidas_DT` | Espejo y motor |
| Productos | `master.producto`: tipo, estado_bc, es_otra_fabrica, valoracion_existencias, coste_estandar, coste_unitario, familia | Hoja «Productos» | Universo, coste (ABCDE) |
| Correspondencia AND/DT | `master.correspondencia_and_dt`: código AND, código DT, estado_and, estado_dt | Hoja «EstadoProductos» | Actividad por lado |
| Primera venta | `sales.factura` / `factura_linea` (FVAN, F, FVTN, sin abonos) | Histórico de facturas de BC | Arranque del motor |
| Temporada por semana | `config.calendario_temporada` | Hoja «Datos partida», A-B | **Ya existe en BC**: "PLN Semana Temporada" |
| Festivos | `config.calendario_laboral` | Node [deducido]. **En BC: calendario base de la empresa** (decisión 2026-12-16) | Días hábiles |
| Parámetros | `config.parametro` | Node | Ver §9 |

Reglas de la importación de salidas (`import/salidas-historico-importer.js`):
- se descartan las filas sin código (subtotales);
- los negativos se ponen a 0 por lado;
- AND = DT = 0 no se guarda;
- fuera las referencias desconocidas o de otra fábrica;
- **la semana BC en curso no se escribe** (solo semanas cuyo último día ya pasó);
- se reescribe el rango de semanas del fichero.

**Otra fábrica**: prefijos 260, 261, T o 9, o categorías V-ENO, V-FIT o V-DEP (configurable en `config.producto_filtro_otra_fabrica`).

## 4. Espejo (`prevision-calculator.js`)

- **Horizonte**: desde la semana ISO del día de negocio. Su longitud es `horizonte_plan_semanas`; en modo `auto` son las semanas ISO del año.
- **Universo del espejo**: producto acabado, no de otra fábrica, y además `estado_bc='Activo'` **o** con correspondencia `estado_dt='Alta'` (`universo-espejo.js`).
- **Actividad por lado** (`:100-111`):
  - AND activo = `estado_bc='Activo'` y (sin correspondencia o `estado_and='Activo'`);
  - DT activo = `estado_dt='Alta'`.
- **Cálculo**: `espejo(Y, Wiso) = Σ salidas BC del año anterior que forman la ISO equivalente × peso`, por lado.
  - Emparejado por número ISO (`espejo-semanas.js:176-226`), con N semanas ISO en el destino y M en el origen:
    - N = M: identidad, peso 1.
    - Destino con W53 y origen sin ella: W53 = 0,5 × W52 + 0,5 × W1.
    - Destino sin W53 y origen con ella: W52 = 0,5 × W52 + 0,5 × W53.
  - Los trozos BC de una ISO se suman con el mismo peso. Pesos con 6 decimales.
- Sin salidas, la cifra es 0. El lado inactivo vale 0 (método `cero_inactivo`). Se redondea a 2 decimales.
- **Retirada**: los productos que salen del universo pasan a 0 desde la semana en curso, sin borrar la fila.

## 5. Motor (`demanda/sombra-runner.js`)

Se ejecuta en pasada completa sobre el universo, porque el ABCDE es un Pareto global. **Universo**: producto acabado, no de otra fábrica, con al menos una salida. Sin ningún año completo de histórico, lanza error.

Orden: **baseline → cuota AND/DT → lado inactivo a 0 → sustitución → nuevas**.

### 5.1 Calendario y forma
- **Días hábiles** = lunes a viernes menos festivos. Se usa `max(1, hábiles)`.
- **Clave de perfil**: `p-2…p+1` alrededor de la semana de Pascua (algoritmo de Gauss); fuera de esa ventana, `w<semana BC>`.

### 5.2 Nivel y tendencia (`baseline-calculator.js`)
- **Arranque** = lo más antiguo entre la primera semana con salida > 0 y la primera venta facturada.
- **N** = semanas BC del último año del eje.
- **nivelMóvil** = suma de las últimas N semanas (es el `volumen_anual`). Con `ancla_movil=1`, nivelBase = nivelMóvil.
- **Factor de tendencia**:
  - Tres bloques de N semanas hacia atrás: g2 = bloque0 / bloque1, g1 = bloque1 / bloque2. Cada ratio solo cuenta si la referencia ya existía al empezar el bloque y la suma es > 0.
  - g = (g1 + 2·g2) / 3, o el ratio que exista, o 1.
  - **factor = clamp(1 + φ·(g − 1), crec_min, crec_max)**, con φ = 0,5 y límites [0,5 ; 2,0].
- La anualización existe en el código, pero **está apagada** (su mando no se carga).

### 5.3 Forma semanal
- **Perfil propio**, sobre las últimas N semanas:
  - rate = cantidad / hábiles;
  - peso(clave) = rate / Σrate (solo semanas con venta);
  - una clave vivida sin venta = **cero estructural** (peso 0).
- Una clave sin peso propio toma el de los mismos días del año anterior y, si tampoco hay, el **peso neutro** (Σpesos / nº de claves observadas).
- **Perfil del grupo**: el mismo cálculo sobre la suma de todo el universo.
- **Cuota de la semana** = 0,95 × cuota propia + 0,05 × cuota del grupo, con cuota = peso × hábiles ISO / Σ del año objetivo. En un cero estructural queda 0.

### 5.4 Baseline
- **baseline(celda) = nivelBase × factor × cuota**, redondeada a 2 decimales y nunca negativa. La suma del año objetivo es igual al nivel.

### 5.5 Cuota AND/DT (`cuota-calculator.js`)
- **Cuota DT** = ΣDT / Σ(AND + DT) de las últimas N semanas (si no hay dato, de toda la existencia).
- **Prioridad**: override del usuario > cuota medida > sin dato (todo a AND).
- **Reparto**: AND = round2(total × (1 − q)), DT = total − AND.
- **Aviso** (no cambia el número): si la cuota de las dos ventanas difiere ≥ 25 puntos.

### 5.6 Lado inactivo
El lado inactivo pasa a 0 (`motor_cero_inactivo`). Lo que tenía se pierde: no pasa al otro lado.

### 5.7 Sustitución (`sustitucion-calculator.js`) — no se replica en BC (decisión del 2026-12-17)
- **Regla**: la nueva A sustituye a la vieja B con un porcentaje entre 0,001 y 100, desde una fecha (que se convierte a semana ISO) y con una rampa de 0 a 104 semanas. La suma de las reglas de una misma vieja no puede pasar de 100 % (si pasa, se recorta a prorrata).
- **Trasvase** por celda y lado:
  - mover = round2(baselineBruta_B × pct/100 × rampa), con rampa = min(1, (k+1)/n) y k = semanas desde el inicio; con n = 0 el corte es seco;
  - A suma y B resta. Si el lado de B está inactivo no se resta, pero A sí suma.
  - El resultado nunca es negativo.

### 5.8 Referencias nuevas (`nuevas-calculator.js`)
- **Graduación** = arranque + 12 meses, en semana BC. Es nueva mientras la graduación sea posterior a hoy.
- **Con previsión manual** (cantidad anual AND y DT; reparto `temporada` o `padrino`):
  - La cifra anual se reparte **entera en cada año ISO** del horizonte.
  - *Temporada*: peso(w) = P_temp × hábiles(w) / Σ hábiles de la temporada; la semana sin temporada es «baja».
  - *Padrino*: la forma de la baseline del padrino, fijada al guardar.
  - El residuo de redondeo va a la semana de más peso.
  - **Mezcla**: α = 1 si faltan ≥ 8 semanas para graduar, d/8 entre medias y 0 desde la graduación. **celda = α·manual + (1−α)·motor**.
- **Sin manual**: se queda la cifra del motor (`motor_nueva_sin_decidir`).
- **Avisos**:
  - graduación: entre 1 y 4 semanas antes;
  - padrino poco fiable: menos de 26 claves, un pico ≥ 50 % o menos de 2 ciclos.

### 5.9 Clasificación (informativa, no cambia el número)
- **Segmentos** (`segmentos-calculator.js`): nueva / en declive / regular / intermitente, por año y por temporada; CV y frecuencia.
- **ABCDE** (`abcde-calculator.js`):
  - Pareto de valor = volumen anual × coste (coste estándar si la valoración es Estándar; si no, coste unitario). Cortes: A 50 %, B 80 %, C 95 %.
  - E = 52 semanas o más sin venta.
  - Si es intermitente con CV > 1,2, baja un escalón.
  - Se puede fijar la clase a mano. Hay una bandeja de cambios.

## 6. Ajustes del planificador (`ajuste-calculator.js`, `ajuste-resolver.js`, `prevision-ajuste-routes.js`)

- **Ajuste**: eje (`referencia`, `familia`, `formato` o `global`) + su valor; un factor AND y un factor DT entre 0 y 10, con 4 decimales (vacío = no toca ese lado); vigencia en semanas ISO (máximo 104); motivo.
- **Precedencia por lado**: referencia > familia > formato > global. **No se componen**: gana el más específico.
- **Celda exenta**: si la celda viene de previsión manual o de mezcla, en ese lado no se aplican familia, formato ni global.
- **Validaciones**:
  - no puede empezar antes de la semana en curso;
  - no puede solaparse con otro del mismo eje y valor que comparta lado;
  - si |factor − 1| > 50 %, pide confirmación;
  - una referencia no puede tener a la vez previsión manual y ajuste de referencia.
- **Estados**: programado, vigente, vencido o anulado. Solo se anula lo no empezado. Lo empezado se cierra (hasta = semana anterior) y de él solo se edita `hasta` y el motivo.
- **Objetivo anual → factor**: factor = (objetivo − vendido − hueco) / previsión restante del año. Es una calculadora que guarda un ajuste de referencia.
- **Vista previa** antes de guardar: totales, top 20 referencias, quién entra o sale de bajo pedido, cambios de lote mínimo, celdas exentas, etc.
- Solo se aplica desde la semana en curso; el pasado no se reescribe.

## 7. Interruptor de fuente (`prevision-fuente.js`)

- Hay un libro de cambios espejo ↔ motor; manda el último. Encender el motor exige motivo.
- **Con fuente espejo, ni la previsión manual ni las sustituciones llegan al plan.** Los ajustes sí, con cualquiera de las dos fuentes.

## 8. Cuándo se recalcula

| Evento | Qué recalcula |
|---|---|
| Importación de productos, correspondencia o salidas | espejo → motor → propuesta MPS |
| Importación de calendario o facturas | motor → propuesta |
| Botón «Recalcular previsión» | espejo → motor → propuesta |
| Cambio de fuente o de método de una referencia | motor → propuesta |
| Guardar un ajuste | ajustes → propuesta |
| Previsión manual, sustitución, cuota o clase | nada; se aplica en la siguiente pasada |
| Cron diario | foto semanal de la previsión (`prevision-snapshot.js`), para medir aciertos; el MPS no la lee |

No hay cron que recalcule la previsión.

## 9. Parámetros (valor por defecto)

- **Línea base**:
  - φ 0,5 · crecimiento mínimo 0,5 y máximo 2,0;
  - pesos de perfil 1,2,3;
  - componer tendencia 0 · ancla móvil 1 · tendencia en ventana móvil 1 · perfil en ventana móvil 1 · respetar ceros propios 1;
  - peso del perfil del grupo 0,05.
- **Cuota**: aviso 25 puntos · baja a cero 0 · ventana `movil`.
- **Segmentos**: frecuencia regular 0,5 · mínimo de semanas de subserie 10 · mínimo de semanas de historia 8 · semanas de nueva 26 · umbral de declive 0,75.
- **ABCDE**: cortes 0,50 / 0,80 / 0,95 · 12 meses sin venta para E · CV rojo 1,2.
- **Nuevas**: 12 meses para graduar · mezcla 8 semanas · aviso 4 semanas.
- **Método global**: `motor`, fijo (por referencia se puede poner `espejo`).
- **Horizonte**: `horizonte_plan_semanas` (`auto` = semanas del año ISO).

## 9 bis. Qué va a configuración en BC y qué queda en código

Criterio (2026-12-16): **nunca hardcodear configuraciones**. Lo que es lógico que sea configuración va a configuración, con el valor de Node como valor por defecto. Lo que BC ya sabe (semanas del año, días, festivos, hoy) se obtiene de su calendario. En código quedan solo las fórmulas.

### Configuración (tabla de configuración de la previsión, una por función)

| Grupo | Dato | Valor por defecto (Node) |
|---|---|---|
| General | Semanas de horizonte (0 = semanas ISO del año) | 0 (auto). Ya existe en "PLN Config. MPS" |
| General | Años atrás del fallback cíclico | 3. **Hecho**: "Anios Fallback Prevision" en la configuración MPS |
| General | Fuente de la previsión del plan | Espejo / Motor, con libro de cambios (motivo obligatorio al encender el motor) |
| General | Método por defecto | Motor (sobrescribible por referencia) |
| Universo | Filtro de productos de otra fábrica (prefijos de código) | 260*, 261*, T*, 9* |
| Universo | Filtro de categorías de otra fábrica | V-ENO, V-FIT, V-DEP |
| DT | Cliente DT (para las referencias cruzadas) | — (a rellenar) |
| Motor: nivel y tendencia | Amortiguación φ | 0,5 |
| Motor: nivel y tendencia | Crecimiento mínimo / máximo | 0,5 / 2,0 |
| Motor: nivel y tendencia | Pesos por año del perfil | 1, 2, 3 |
| Motor: nivel y tendencia | Componer tendencia por años | No |
| Motor: nivel y tendencia | Ancla móvil / tendencia en ventana móvil / perfil en ventana móvil / respetar ceros propios | Sí / Sí / Sí / Sí |
| Motor: nivel y tendencia | Techo de anualización | 1 (apagada, como en Node) |
| Motor: forma | Peso del perfil del grupo | 0,05 |
| Motor: forma | Ventana de Pascua (semanas antes / después) | 2 / 1 |
| Cuota AND/DT | Ventana de medida | Móvil (o Existencia) |
| Cuota AND/DT | Puntos de diferencia para avisar | 25 |
| Cuota AND/DT | Poner a cero el lado de baja en la cuota | No |
| Segmentos | Frecuencia mínima para «regular» | 0,5 |
| Segmentos | Mínimo de semanas de subserie / de historia | 10 / 8 |
| Segmentos | Semanas para «nueva» | 26 |
| Segmentos | Umbral de declive | 0,75 |
| ABCDE | Cortes A / B / C | 50 % / 80 % / 95 % |
| ABCDE | Meses sin venta para E | 12 |
| ABCDE | CV de intermitencia (degradar) | 1,2 |
| Nuevas | Meses hasta graduar | 12 |
| Nuevas | Semanas de mezcla / de aviso | 8 / 4 |
| Nuevas | Salud del padrino: mínimo de claves / pico máximo / mínimo de ciclos | 26 / 50 % / 2 |
| Ajustes | Factor máximo | 10 |
| Ajustes | Vigencia máxima (semanas) | 104 |
| Ajustes | Desviación que pide confirmación | 50 % |
| Sustitución | Rampa máxima (semanas) | 104 |
| Puntería | Semanas de correlación (máx. 104) | 4 |

### Lo que da BC de serie (no es configuración propia)

- **Semanas del año, días y semanas ISO**: calendario de BC (tabla virtual `Date`). Ya se usa para el horizonte «auto».
- **Festivos y días hábiles**: calendario base de la empresa (Información de empresa) con sus cambios.
- **«Hoy» / día de negocio**: fecha de trabajo de BC (`WorkDate`), en la zona horaria del usuario.
- **Correspondencia de códigos DT**: referencias de producto de tipo Cliente.
- **Coste para ABCDE**: el coste estándar o el unitario del producto, según su método de valoración.

### Reglas en código (no configurables)

- Correspondencia entre semana BC (recortada por año civil) e ISO, construida sobre las semanas y días del calendario de BC (W53, trozos, pesos).
- Fecha de Pascua (algoritmo de Gauss).
- Fórmulas del motor, cuota, sustitución, mezcla de nuevas y ajustes, y su orden.
- Redondeos (2 decimales en las celdas; 4 en factores; 6 en pesos).
- Reglas de la importación de salidas (filas sin código, negativos, semana en curso).

## 10. Decisiones tomadas (2026-12-16)

- **AND** = la empresa de BC en la que trabaja el planificador. **DT** = la empresa distribuidora a la que AND sirve material.
- **Festivos** = calendario de BC (calendario base de la empresa, con sus cambios), no una tabla propia.
- **Salidas DT** = ventas de DT a sus clientes (la demanda final que AND abastece). DT está hoy en **NAV 2016, fuera del entorno de BC**; en el futuro estará en el mismo entorno.
- **Códigos DT ↔ AND** = **referencias cruzadas** (en BC: «Referencias de producto», tipo Cliente, cliente = DT).

### Origen de cada dato en BC (cerrado el 2026-12-16)

**AND: del BC donde se ejecuta el planificador.**
- **Salidas AND por semana** = Σ de los movimientos de producto de tipo **Venta** (ventas y devoluciones, cada una con su signo), **excluido el cliente DT**, agrupados por fecha de registro en la semana BC del calendario. En unidad base.
  - Las ventas de AND a DT no se cuentan porque no reflejan cuándo distribuye DT; su demanda real son las ventas de DT a sus clientes.
  - Más adelante pueden servir para comparar, pero por ahora no se usan.
  - Se aplican las reglas de Node: si una semana sale negativa por lado se pone a 0, y la semana en curso no entra.
- Histórico: el de BC es suficiente para AND. No hace falta cargar años anteriores.
- Estado AND = campo «Estado Producto» del producto. Producto acabado = «Clase de articulo» y categoría. Familia = «Tipo Familia». Primera venta = facturas de venta registradas. Coste = el del producto.
- **Cliente DT**: campo de configuración. Se usa para excluir sus ventas y para las referencias cruzadas.

**DT: del Excel de NAV 2016, que se mantiene.**
- Hoja «Historico de salidas»: se toman `CalendarYearWeek`, `Cod_prod_AND` y `Salidas_DT`. La columna `Salidas_AND` se ignora, porque AND sale de BC. Se aplican las reglas de importación de Node.
- Hoja «EstadoProductos»: se toman `CodProdAND` y `EstadoDT` (DT activo si vale `Alta`).
- La correspondencia de códigos ya viene resuelta en el Excel (código AND), así que no hace falta traducir. Las referencias cruzadas de AND quedan para cuando DT esté en el mismo entorno.

## 11. Dudas abiertas

1. **`shared/` de Node** (ver la lista de abajo).
2. ~~`Salidas_AND`~~: resuelto (ver «Origen de cada dato en BC»).
3. **Bordes BC/ISO**: la graduación cuenta semanas BC contra la celda ISO.
4. **Festivos de años pasados**: Node solo tenía 2026-2027, así que en el histórico solo descontaba fines de semana. Con el calendario de BC se descontarán también los festivos que tenga el calendario, y el resultado puede diferir algo de Node en esos años.
5. **Correspondencia AND/DT**: en Node no se borran las filas que desaparecen de la hoja; en BC habrá que decidir de dónde se lee (ver punto 2).
6. Sin `shared/` siguen sin confirmar: el redondeo de `aplicarFactor`, la fuente por defecto con el libro vacío, si la vista final filtra por universo y la zona horaria del día de negocio.

### Ficheros de `shared/` que hacen falta

**Imprescindibles para la previsión:**

| Fichero | Funciones usadas | Para qué |
|---|---|---|
| `semana-bc.js` | numeroSemanasBc, rangoSemanaBc, semanaBcDeFecha | Numeración BC (53/54 semanas, recorte civil) |
| `iso-week.js` | isoWeekFromDate, isoWeeksInYear, mondayOfIsoWeek, nextWeeks, previousWeeks, semanaDesdeSegura | Semanas ISO y horizonte |
| `pascua.js` | fechaPascuaIso | Claves de Pascua del perfil |
| `dia-negocio.js` | diaDeNegocio, semanaDeNegocio, semanaIsoDeDia, anioDeNegocio, SQL_HOY_NEGOCIO… | «Hoy» y la semana en curso (zona horaria, hora de corte) |
| `horizonte.js` | leerHorizonteEfectivo | Longitud del horizonte |
| `prevision-plan.js` | previsionPlanSql, leerFuenteVigente, sqlCeldaConMotor, previsionAnualPlanSql, leerVentanaPlan, FUENTES_PLAN | **Regla final espejo/motor/ajuste** que lee el MPS |
| `semanas-salida.js` | semanasBcCompletas, leerSemanasBcCompletas, claveSemana | Qué semana BC está «completa» |
| `parametro-numero.js` | numParametro, pesosParametro | Lectura y validación de parámetros |
| `sql-fragments.js` | candadoSoloFabricaSql, universoPrioridadSql, stockActualTotalSql… | Universo («otra fábrica») y stock |
| `constants.js` | HORIZONTE_DEFAULT, CLASE_ARTICULO | Valores por defecto |
| `procedencia-prevision.js`, `punteria-calculator.js` | — | Origen de la cifra y medición de aciertos (informativos) |

**Para MPS y MRP** (verificar lo ya portado y lo pendiente):

| Fichero | Para qué |
|---|---|
| `bajo-pedido.js` | Regla de bajo pedido automático y efectivo (hoy deducida en BC) |
| `fabricable.js` | «Se compra» / fabricable / precintable |
| `corte-imputada.js` | Qué FI cuenta como imputada |
| `dia-laborable.js` | Laborables y último laborable de la semana |
| `cobertura.js` | Coberturas en semanas |
| `uom-botellas.js` | Conversión a botellas |
| `lm-efectiva.js`, `bom-loader.js` | L.M. efectiva (L7/L8, precinto) |
| `semaforo-material.js`, `suministro-elaboracion.js`, `recepcion-vencida.js`, `tanque-autoabastecido.js` | Semáforo e informe de insumos |
| `cambio-fin-dia.js`, `tipos-ot.js`, `estado-ot.js`, `lote.js`, `motivo-sin-linea.js`, `poblaciones-ot.js`, `registro-bc.js`, `registro-bc-datos.js`, `clase-articulo.js` | OT, estados y registro en BC |

**No hacen falta** (infraestructura de Node): db, auth-guards, error-reply, sin-comentarios, log-consola, env, optimistic-lock, app-lock, auditoria*, excel-seguro, reintento-*, dominio-logger, fixtures-pruebas, acciones-permiso, comerciales-routes, cif, vendedor-baja, dia-en-utc-detector, texto-fuente, recalculo.

Lo más sencillo es copiar la carpeta `shared/` entera junto a `modules/`.
