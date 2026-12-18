# Planificador (MPS y secuenciación) — documentación del estado actual

Written for: equipo de desarrollo AL que retoma el proyecto o lo revisa.

## 1. Qué es

Extensión AL independiente para Business Central (runtime 17, target Cloud, plataforma 28.0, aplicación 28.5) que añade:

- **MPS (Master Production Schedule):** propuesta semanal de fabricación por producto, a partir de la previsión, las temporadas, los pedidos de ensamblado abiertos, el stock y los pedidos de venta.
- **MRP:** necesidades de material por componente y semana, explotando las fabricaciones del plan semanal por la lista de materiales de ensamblado (réplica de `mrp/mrp-calculator.js`). No usa la hoja de planificación ni las previsiones de producción estándar.
- **Secuenciación:** coloca las propuestas pendientes en las líneas de producción por día, con coste de cambio de formato y limpieza, y al aplicarla crea pedidos de ensamblado.

Rango de IDs: **52000–52999**. Namespace de todos los ficheros: `AntonioNadal.Planificador` (como `AntonioNadal.SGA` y `AntonioNadal.Produccion`).

### Origen

El proyecto es una adaptación a BC del Planificador de la aplicación Node de Proyecto Victor (`F:\Proyecto Victor\modules`), módulos **`mps`** y **`mrp`**. Los dos motores de cálculo que se replican están en `modules\planning`, que esos módulos usan.

| Objeto AL | Origen en Proyecto Victor | Notas |
|---|---|---|
| "PLN Gestion Plan MPS" | `mps/` (datos del plan semanal, FI imputadas), `planning/propuesta-calculator.js` (`calcularPropuestaProducto`, capas 2–5; la capa 1 no existe), `mrp/mrp-calculator.js` | Lee la previsión semanal propia, stock, pedidos de ensamblado y pedidos de venta. |
| Table «PLN Necesidad Material» (MRP) | `mrp/mrp-calculator.js` (`calcularMrpPuro`, `calcularNiveles`, cargadores) | Réplica del MRP semanal sin la L.M. efectiva de L7/L8, el precinto fiscal ni los tanques (puntos 17 y 18 de pendientes). |
| "PLN Secuenciador" | `planning/secuenciador.js` (`secuenciar`) | Motor puro. |
| "PLN Gestion Secuenciacion" | `planning/secuenciador-orchestrator.js`, `mps/secuenciacion-routes.js` | Al aplicar crea pedidos de ensamblado (FI). |

Lo que tienen `mps` y `mrp` y no está portado (informes Excel, cierres de semana y de OT, demandas internas, recepciones, insumos por día, etc.) queda fuera de esta primera versión.

## 2. Dependencias y entorno

| Elemento | Valor |
|---|---|
| Dependencia | Antonio Nadal (Base) — publisher Hierbas Tunel, id `2bf2a298-9fe3-4538-8d31-2cc8a57482b1`, versión mínima 1.1.0.0 |
| Símbolos | `.alpackages/Hierbas Tunel_Antonio Nadal (Base)_1.1.20261210.1.app` (copia de `F:\AL\AND_Planificador`, no versionada) |
| Compilador | `alc.exe` de la extensión AL 18.1.2842859 |
| Sandbox | `Fran` (launch.json, `dependencyPublishingOption: Ignore`: la base debe estar ya instalada) |

La app base (`AND_Planificador`) no se modifica desde este proyecto.

## 3. Estructura del código (`src/`)

26 ficheros. Compilan sin errores ni avisos.

### 3.1 Tablas

| Objeto | ID | Fichero | Uso |
|---|---|---|---|
| Table "PLN Config. MPS" | 52000 | PLNConfigMPS.Table.al | Configuración única (clave "Clave Primaria"): nombres de previsión, horizonte en semanas, defaults de seguridad y cobertura (alta y baja), categoría de granel, parámetros de secuenciación (ventana, buffer de capacidad, cambio de formato, limpieza, split de bloques). Tiene `GetSetup()`. |
| Table "PLN Formato" | 52001 | PLNFormato.Table.al | Formatos de envasado por producto: semanas de seguridad/cobertura, pedidos anuales, límite de bajo pedido, botellas por hora, línea asignada. |
| Table "PLN Plan Semanal" | 52003 | PLNPlanSemanal.Table.al | Plan semanal por producto, año y semana: previsión, temporada, FI importada, cantidad propuesta, efectiva, stock proyectado, cancelación de propuesta, fecha de cálculo. Se usa también como temporal en el cálculo. |
| Table "PLN Semana Temporada" | 52002 | PLNSemanaTemporada.Table.al | Semanas de temporada por producto. |
| Table "PLN Linea Secuenciacion" | 52004 | PLNLineaSecuenciacion.Table.al | Propuesta de secuenciación de un usuario: una línea por producto, colocada en línea y día. Se usa también como grupo temporal en el motor. |
| Table "PLN Hueco Secuenciacion" | 52005 | PLNHuecoSecuenciacion.Table.al | Hueco línea × día laborable: minutos útiles, ocupados, formato y granel del bloque. Temporal en el motor. |

### 3.2 Extensiones de tablas y páginas de BC

| Objeto | Extiende | Qué añade |
|---|---|---|
| TableExt "PLN Cab. Ensamblado MPS" (52001) | Assembly Header | Campos 52000–52003: respeta propuestas previas, línea, día asignado, secuencia. |
| TableExt "PLN Producto MPS" (52000) | Item | Campos del MPS del producto: incluir en MPS, código de formato. |
| PageExt "PLN Ficha Producto MPS" (52000) | Item Card | Acceso a los datos MPS del producto. |
| PageExt "PLN Pedido Ensamblado MPS" (52001) | Assembly Order | Campos y acciones de secuenciación sobre la FI. |

### 3.3 Páginas

| Objeto | ID | Uso |
|---|---|---|
| Page "PLN Config. MPS" | 52000 | Configuración (tarjeta sobre la tabla de setup). |
| Page "PLN Formatos" | 52001 | Lista de formatos. |
| Page "PLN Plan Semanal" | 52003 | Plan semanal del MPS. |
| Page "PLN Semanas Temporada" | 52002 | Semanas de temporada. |
| Page "PLN Propuesta Secuenciacion" | 52004 | Propuesta de secuenciación del usuario. |
| Page "PLN Planificador RC" | 52005 | Role Center del Planificador: menú propio (ver 3.7). |
| Page "PLN Necesidades Material" | 52020 | MRP: necesidades de material por componente y semana (ver 3.11). |

### 3.4 Codeunits

| Objeto | ID | Responsabilidad |
|---|---|---|
| "PLN Gestion Plan MPS" | 52001 | **Orquestación del MPS.** `RecalculateAll()`, `RecalculateItem(ItemNo)`, `ToggleProposalCancelled()`, `BuildHorizon()`. Reúne los datos de BC de cada producto (previsión con fallback cíclico, temporadas, FI abiertas, stock, pedidos de venta pendientes, bajo pedido, lote mínimo, stock fijo), calcula la propuesta (`CalculateProposal`, cálculo puro sobre temporales: compra, stock fijo, bajo pedido —capa 5— y capa 4) y guarda el plan. La previsión sale de «PLN Previsión Semanal» («Previsión total», con fallback cíclico de «Años atrás sin previsión»). Suscriptores: los pedidos de ensamblado recalculan su producto; un cambio en una L.M. de ensamblado reasigna el formato del padre y, si cambia, recalcula su MPS. Al ejecutarse desde la cola de proyectos recalcula todo. |
| "PLN Gestion Secuenciacion" | 52004 | **Orquestación de la secuenciación.** `GenerateProposal()` prepara ventana, huecos (calendario de la empresa), FI que ya ocupan línea y propuestas pendientes por producto; llama al motor y guarda la propuesta del usuario. `ApplyProposal()` crea un pedido de ensamblado por línea colocada y recalcula el MPS de esos productos. |
| "PLN Secuenciador" | 52003 | **Motor puro** de secuenciación: ordena grupos por puntuación y coloca cada uno en el hueco de menor coste. Sin cambiar cantidades. Réplica de `secuenciar` del prototipo. |

### 3.5 Enums

| Enum | ID | Valores / uso |
|---|---|---|
| "PLN Accion Bajo Pedido" | 52001 | Automatic, Force, Exclude: acción de la capa de bajo pedido. |
| "PLN Estado Lin. Secuenciacion" | 52002 | Placed, No Compatible Line, No Speed, No Capacity: estado de cada línea de la propuesta. |
| "PLN Temporada" | — | Low, High: temporada del producto (campo `Temporada` del plan semanal). |

### 3.6 Permisos

`PLN MPS` (52000, asignable). Da RIMD sobre todas las tablas y X sobre tablas, codeunits, query y páginas del proyecto.

### 3.7 Menú del Planificador

Perfil **"PLN PLANIFICADOR MPS"** (rol *Planificador MPS*), con el Role Center "PLN Planificador RC" (52005). Se elige en *Mi configuración → Rol*, o el administrador lo asigna al usuario.

- **Barra de navegación:** Plan semanal MPS, Propuesta de secuenciación, Pedidos de ensamblado, Productos.
- **Menú Planificación:** Plan semanal MPS, Propuesta de secuenciación, Pedidos de ensamblado, Necesidades de material.
- **Menú Previsión:** Previsión semanal, Clasificación de la demanda, Ajustes de previsión, Previsión manual de nuevas, Salidas semanales, Correspondencias DT.
- **Menú Configuración:** Configuración MPS, Configuración previsión, Formatos, Temporadas por semana, Atributos de envase, Productos.
- **Líneas de fabricación:** no hay tabla propia ni recursos. La línea es el código de AND («Línea fabricación», L1, L2…): el formato la indica y el pedido de ensamblado la guarda en el campo «Línea fabricación» de AND. Las líneas del tablero y del secuenciador son las que tienen los formatos.
- **Acciones:** Recalcular MPS (ejecuta "PLN Gestion Plan MPS", que recalcula todo) y Recalcular previsión ("PLN Gestion Prevision").

El perfil no da permisos: el usuario necesita además el permission set "PLN MPS" y los permisos estándar de las páginas de BC enlazadas.

### 3.8 Previsión de demanda (réplica de Node)

Replica en BC la previsión de `F:\Proyecto Victor\modules` (motor y ajustes; el espejo solo como consulta). La especificación y las decisiones están en [Prevision-Node-Especificacion.md](Prevision-Node-Especificacion.md).

**Datos de entrada**
- **Salidas AND**: se calculan con los movimientos de producto de tipo Venta de este BC (ventas menos devoluciones), quitando las del *Cliente DT* de la configuración. Se agrupan por semana ISO y los negativos quedan a 0. La semana en curso no se escribe.
- **Salidas DT**: se importan de la hoja «Historico de salidas» del Excel de DT, columnas `CalendarYearWeek`, `Cod_prod_AND` y `Salidas_DT`. Una semana mal escrita o una clave repetida rechazan el fichero. Se reemplaza el DT del rango de semanas que trae el fichero.
- **Estado DT**: se importa de la hoja «EstadoProductos», columnas `CodProdAND`, `CodProdDT` y `EstadoDT`. El lado DT está activo si el estado es «Alta».
- **Estado AND**: es el campo «Estado Producto» del producto, que tiene que estar en Activo.
- **Universo**: productos de las clases de artículo configuradas. En BC no hay «otra fábrica» (sí en Node).
- **Calendario** (cambio del 2026-12-17): todo va por **semana ISO**, con las funciones de fecha de BC (`Date2DWY`/`DWY2Date`). La «semana BC» de Node (lunes a domingo cortada por el año civil) solo existe en el Excel de DT: al importarlo, cada semana se suma a la semana ISO de su primer día (ninguna cae entre dos ISO). Los días hábiles son de lunes a viernes menos los no laborables del calendario base de la empresa, que debe tener los festivos de Semana Santa de todos los años de historia. La Pascua se calcula (algoritmo de Gauss; BC no la trae). Días hábiles, Pascua y clave de perfil están en `PLN Perfil Prevision`; ya no existe `PLN Calendario Semanas`.

**Objetos**

| Tipo | Objetos |
|---|---|
| Tablas | 52006 Config. Prevision, 52007 Salida Semanal, 52008 Correspondencia DT, 52009 Prevision Semanal, 52010 Clasificacion Demanda, 52011 Prevision Manual, 52013 Ajuste Prevision, 52015 Forma Padrino |
| Codeunits | 52006 Salidas Prevision, 52007 Motor Prevision (pasada del motor, universo y espejo de una semana), 52008 Baseline Prevision (nivel, tendencia, perfil, base y patrón), 52009 Nuevas Prevision, 52010 Gestion Prevision (ajustes y espejo de consulta; su OnRun recalcula todo) |
| Páginas | 52006 Config. Prevision, 52007 Salidas Semanales, 52008 Correspondencias DT, 52009 Previsiones Semanales, 52010 Clasificaciones Demanda, 52011 Previsiones Manuales, 52013 Ajustes Prevision |
| Query | 52000 Salidas AND |
| Enums | 52003, 52004 y 52006 a 52012: método, método de celda, eje del ajuste, reparto, patrón, clase, origen y ventana de la cuota, estado de la previsión manual |

**Flujo de «Recalcular previsión»**
1. Se calculan las salidas de AND.
2. **Motor**:
   - se calculan el arranque, el nivel del año móvil y el factor de tendencia (bloques móviles o años civiles, según la configuración);
   - perfil propio por clave de semana o de Pascua, mezclado con el perfil del grupo;
   - base por semana ISO y reparto AND/DT con la cuota DT;
   - se apagan los lados de baja;
   - patrón de demanda y clase ABCDE;
   - las referencias nuevas usan la previsión manual (por temporada o con la forma del padrino) y se mezclan con el motor antes de graduar.

   El método de cada referencia es el de la configuración o el que tenga fijado en la clasificación.
3. **Ajustes**: la cifra final es la base del motor por el factor del ajuste que manda en cada lado. Una semana sin base del motor queda a 0 (campo «Tiene base»). Manda el eje más concreto: referencia, familia («Tipo Familia»), formato y global. Las semanas con previsión manual solo admiten ajustes de su referencia. La cifra queda en «Previsión total» de la propia tabla y el MPS la lee de ahí, como Node (sin pasar por las previsiones de producción estándar). La acción «Aplicar ajustes» rehace solo este paso.

**Fuente**: siempre el motor (decisión de Fran del 2026-12-16). No hay interruptor ni libro de cambios de fuente.

**Espejo** (solo consulta): la acción *Calcular espejo* de la previsión semanal rellena las columnas de espejo con lo que salió la misma semana del año anterior, para compararlo con el motor. No forma parte del recálculo ni cambia lo que lee el MPS.

**Supuestos marcados** (el código de `shared/` de Node no estaba disponible):
- el redondeo de la cifra ajustada es de 2 decimales;
- el día de negocio es la fecha de trabajo;
- son exentas de ajustes amplios las semanas con método manual o de mezcla.

**Diferencias conocidas**:
- en el Pareto ABCDE, los empates exactos se ordenan por número de producto descendente (Node lo hace ascendente);
- un coeficiente de variación sin dato se guarda como -1.

### 3.9 Tablero de fabricación (kanban)

Prueba con datos reales paso a paso: [Guia-Prueba-Planificador.md](Guia-Prueba-Planificador.md).

Pantalla visual de la semana: filas = líneas de embotellado, columnas = «Pendiente de día» + los días de la semana. Menú: Planificación → Tablero de fabricación.

**Objetos**
- Página 52016 «PLN Tablero Fabricacion» con el control add-in «PLN Tablero Fabricacion» (`src/controladdin/tablero.js`, `tablero.css`, `inicio.js`).
- Codeunit 52013 «PLN Tablero Fabricacion»: carga las tarjetas, arma el JSON del tablero, mueve tarjetas, calcula avisos y el semáforo de material (detalle en la página 52017).
- Tablas temporales 52016 «PLN Tarjeta Fabricacion» y 52017 «PLN Material Fabricacion».
- Enums 52013 «Origen Fabricacion» (Forzada (manual) / Planificador), 52014 «Tipo Tarjeta», 52015 «Estado Material».
- Campo 52004 «PLN Origen» en la cabecera de ensamblado.

**Tarjetas** (cada una es una fabricación)
- Pedido de ensamblado forzado (manual): borde naranja.
- Pedido de ensamblado del planificador: borde azul.
- Propuesta de secuenciación sin aplicar: discontinuo azul claro.
- Necesidad del MPS sin cubrir (Fab. Propuesta > Fab. Imputada, sin propuesta): discontinuo gris.
- Los productos sin formato o sin línea no aparecen.

**Mover**
- Solo dentro de la línea del formato del producto; a otra línea da error. No se puede soltar en «Pendiente».
- Pedido: cambia la fecha de inicio, fija el día y el orden en la celda; el `Modify(true)` recalcula el MPS del producto.
- Propuesta: cambia el hueco de la línea de secuenciación y reordena.
- Necesidad: crea el pedido de ensamblado (origen Planificador) en ese día.
- Avisos al mover: día pasado, después de su semana de necesidad, falta de material, capacidad superada, día no laborable, más de un formato o más de un granel en la celda.

**Material (semáforo, réplica simplificada de Node `disponibilidad-lm.js`)**
- Cola de consumo: pedidos de ensamblado abiertos con «Tipo documento» Elaboración o Embotellado (los vacíos quedan fuera), por día de inicio; dentro del día, las elaboraciones primero y luego por «Orden día». Mover una tarjeta en el tablero cambia su prioridad de consumo.
- Cada pedido se lleva el stock (almacenes de «Filtro almacenes stock») que dejan los anteriores. Lo que falta lo tapan las compras que llegan **antes** del día (no vencidas) y aún no usadas. El granel (categoría de granel) no se compra: lo aportan las elaboraciones de ese día o anteriores.
- Colores: verde (hay), naranja (llega compra a tiempo), lila (falta elaborar granel), rojo (falta). El pedido toma el peor de sus componentes.
- Cifras: «Fabricable a fecha» (con lo que le queda) y «Fabricable con recepciones». En el detalle por componente: Real, A fecha, Con recepciones, Falta y Estado.
- Propuestas y necesidades del MPS (aún no son pedido) siguen con la comprobación simple: disponible proyectado a su fecha.
- Página 52019 «Disponibilidad de material» (menú Planificación): la cola completa con su semáforo, el componente que bloquea, el detalle de material, las fabricaciones del componente y el pedido.
- Todo el cálculo está en el codeunit 52013 (`CalcularColaMaterial`).

**Limitaciones**
- Los pedidos creados antes de existir el campo «PLN Origen» figuran como forzados (manual).

### 3.10 Asignación automática de formatos (réplica de Node)

El formato de los productos propios se calcula a partir de su L.M. de ensamblado (Assembly BOM estándar), como en Node (`asignacion-formato.js`). Solo los «Prod. Propio» llevan formato.

**Datos**
- Tabla 52018 «PLN Atributo Envase» (página 52018, menú Configuración → Atributos de envase): tipo (botella o caja), código y descripción; la clave es tipo + código, con los mismos números de Node (el 1 de botella y el 1 de caja son atributos distintos). Agrupa los envases equivalentes.
- Producto: campo «Atributo envase» (52006). Solo en botellas y cajas. Guarda el código; si es de botella o de caja lo dice la categoría del producto (Configuración MPS).
- Formato: «Atributo botella» y «Atributo caja». La pareja no se puede repetir. Sin caja, el formato es sin caja (DRUM, IBC). Sin botella, el formato no se asigna automáticamente (comodín).
- Configuración MPS, grupo «Asignación de formatos»: «Categoría botella» y «Categoría caja» (qué componentes son botella y caja) y «Formato sin asignar» (el comodín, sin línea).

**Reglas** (para cada producto propio)
1. Se toman los atributos de todas las botellas y cajas de su L.M. de ensamblado.
2. Se busca el primer formato, por código, cuya botella esté entre ellos y cuya caja también; si la L.M. no tiene caja con atributo, solo casa un formato sin caja.
3. Si nada casa, va al formato sin asignar.

**Cuándo se calcula**
- Automático: al insertar, modificar o borrar una línea de la L.M. de ensamblado se reasigna el formato del producto; si cambia y el producto está en el MPS, se recalcula su plan.
- Formatos → «Asignar formatos»: todos los productos propios (tras cambiar atributos o formatos).
- Ficha del producto → «Asignar formato»: solo ese producto.
- Formatos → «Productos sin formato»: propios activos sin formato o con el comodín.
- Atributos de envase → «Envases sin atributo»: botellas y cajas de las L.M. de los propios activos que aún no tienen atributo.
- La asignación sobrescribe el «Cód. formato» puesto a mano.
- La lógica vive en la tabla «PLN Formato» (`AsignarFormatos`, `MostrarProductosSinFormato`).

**Carga inicial desde Node**
- Formatos → «Paquete de configuración» crea el paquete `PLN-FORMATOS` (atributos, formatos y atributo de los productos, en ese orden).
- Los datos están en `datos/` (generados de `Formatos.csv` y `Atributo.csv` de Node): `1-AtributosEnvase.csv`, `2-Formatos.csv`, `3-ProductosAtributo.csv`. Se exporta el paquete a Excel, se pegan las columnas en su hoja y se importa.
- El código del formato es el id de Node con 3 cifras (001…): la asignación toma el primer formato por código, como Node por id. El formato 086 es el comodín «SIN-FORMATO-ASIGNADO» (ponerlo en «Formato sin asignar»). PRECINTADO-FISCAL no se carga.
- La línea: el id de Node 1–7 se carga como L1–L7. Los formatos con id 12381 (MARTEL 1,5L, DRUM, IBC, MINIPACK) y la HIERBAS 3L GRIFO quedan sin línea, a completar.
- La descripción del atributo es la del primer formato que lo usa; los atributos sin formato quedan sin descripción.

**Precinta** (dato de Fran): los productos tipo 1 (código acabado en 1, nacional) llevan precinta; los tipo 2 (exportación) no la llevan pero se pueden precintar si hace falta. No afecta al formato de los propios.

### 3.11 MRP (réplica de Node)

Réplica de `mrp/mrp-calculator.js` (`calcularMrpPuro`). Sustituye a la previsión de componentes en la hoja de planificación estándar (decisión del 2026-12-17: se migra lo de Node, sin la planificación estándar).

**Objetos**
- Tabla temporal 52019 «PLN Necesidad Material»: componente × semana del horizonte. Toda la lógica está en la tabla (`Calcular(Origen)`).
- Página 52020 «Necesidades de material» (menú Planificación y acción del Plan semanal MPS). Se calcula al abrirla y con «Recalcular»; no se guarda nada.
- Enum 52017 «PLN Origen MRP»: Efectiva (FI si la semana la tiene, si no la propuesta), Imputada, Propuesta.

**Cálculo**
1. Horizonte: el del MPS (`BuildHorizon`).
2. Fabricaciones: el plan semanal de los productos del universo del MPS, con la cantidad del origen elegido, explotadas a su L.M. de ensamblado (cantidad por en unidad base).
3. Niveles: el mayor nivel con que se llega a cada componente desde los productos del MPS (protegido contra ciclos). Se procesa por nivel ascendente.
4. Por componente y semana: stock disponible = stock + recepciones de la semana; necesidad neta = bruta − disponible (≥ 0); stock de cierre = disponible − bruta (≥ 0).
5. Cascada: si el componente es **fabricable** (decisión de Fran del 2026-12-17: «Clase de articulo» Prod. Propio o Granel, con L.M. de ensamblado), su necesidad neta pasa a sus componentes en la misma semana. En un granel es lo que hay que elaborar (pedido de ensamblado de tipo Elaboración); en un producto propio, lo que hay que embotellar. El resto (materias primas, productos externos) se compra y no cascadea. No se mira el sistema de reposición de BC.
6. Los productos acabados no salen en el MRP aunque sean componente de otro (es de insumos). Acabado = «Clase de articulo» Prod. Propio (decisión de Fran del 2026-12-17; en Node también lo es el Prod. externo). Las fabricaciones que se explotan son las del plan semanal de los productos del universo del MPS.

**Universo del MPS** (decisión de Fran del 2026-12-17): productos propios («Clase de articulo» = Prod. Propio), activos, no bloqueados y sin «Excluir de MPS». Una sola definición, en la extensión de Item (`PLNFiltrarUniversoMPS`, `PLNEnUniversoMPS`), que usan el MPS y el MRP. Sustituye al antiguo «Incluir en MPS».

**Datos de BC**
- Almacén: el «Almacén MRP» de la Configuración MPS (grupo MRP), obligatorio (decisión de Fran del 2026-12-17; Node suma todas las ubicaciones).
- Stock: inventario del componente en ese almacén.
- Recepciones: pedidos de compra a ese almacén, lo pendiente en unidad base, por semana ISO de la fecha de recepción esperada; fuera del horizonte no cuentan.

**No replicado todavía**: L.M. efectiva de L7/L8 y precinto fiscal (punto 17), tanques autoabastecidos (punto 18), plazo de entrega (Node también usa plazo 0).

### 3.12 Elaboraciones de granel

Codeunit 52012 «PLN Elaboracion Granel» (instancia única). Decisión de Fran del 2026-12-17.

- **Disparo:** al modificar con trigger un pedido de ensamblado de tipo **Embotellado** (alta desde página o desde la secuenciación y el tablero, cambio de fecha, cantidad...). No durante su registro (eventos `OnBeforePost` / `OnAfterFinalizePost` de «Assembly-Post»).
- **Cálculo por cada granel del embotellado** («Clase de articulo» = Granel), día a día por fecha de vencimiento: stock del «Almacén MRP» + elaboraciones abiertas (tipo Elaboración) − lo pendiente de los embotellados. Donde queda negativo se elabora la diferencia ese día.
- **Una elaboración por granel y día:** si hay una abierta (estado Abierto) que vence ese día en el almacén MRP, se aumenta; si no, se crea (`CreateElaborationOrder` en «PLN Gestion Secuenciacion»: tipo Elaboración, origen Planificador, almacén MRP, vencimiento ese día). Nunca se reduce ni se borra.
- **Stock:** la elaboración suma al registrarse y el embotellado descuenta al registrarse.
- **Aviso:** al mover un embotellado (página o tablero), si en su día de origen hay granel elaborado, se avisa de lo que quedará sin usar.
- **Tipo documento:** los pedidos de ensamblado que crea el planificador lo rellenan por la clase del producto: Embotellado si es producto propio, Elaboración si es granel (`PLNAsignarTipoDocumento` en la extensión de «Assembly Header»).
- El granel se identifica en todo el planificador (semáforo, secuenciación, MRP, elaboraciones) por «Clase de articulo» = Granel; la antigua «Categoría granel» de la configuración ya no existe.
- **Embotellados vencidos** (fecha de vencimiento anterior a la fecha de trabajo): no entran en ningún cálculo — ni en la imputada del MPS, ni en la secuenciación, ni en el semáforo, ni en las elaboraciones (decisión de Fran del 2026-12-17). Definido en la extensión de «Assembly Header» (`PLNFiltrarNoVencidos`, `PLNEsEmbotelladoVencido`).
- **Límite:** solo se recalcula al cambiar la cabecera del embotellado, no al editar a mano una línea de componente.

## 4. Flujos principales

**Recalcular el MPS**
1. `PLN Gestion Plan MPS.RecalculateAll()` (o `RecalculateItem`).
2. Por producto: construye el horizonte (`BuildHorizon`) con previsión, temporada, FI, stock, pedidos de venta.
3. `CalculateProposal()` rellena propuesta, fabricación efectiva y stock proyectado.
4. Se guarda en "PLN Plan Semanal".

**Secuenciar**
1. `GenerateProposal()`: ventana de `Sec. Semanas Ventana`, huecos línea × día, carga de FI ya colocadas, grupos pendientes por producto.
2. `PLN Secuenciador.Sequence()`: calcula la puntuación de cada grupo, los ordena (mayor prioridad primero, empate por entrada) y los coloca en el hueco de menor coste (empate: semana, día, línea).
3. Se guarda la propuesta del usuario en "PLN Linea Secuenciacion".
4. `ApplyProposal()`: crea las FI en los huecos elegidos y recalcula el MPS de esos productos.

## 5. Estado del proyecto

**Hecho**
- Objetos MPS, secuenciación y extensiones de BC del punto 3.
- Compila con `alc.exe` sin errores ni avisos.
- Repositorio: `https://github.com/fran-dev73/Planificador`
  - `main` (`ac81ce0`): esqueleto de la extensión (app.json, .gitignore, .vscode/settings.json).
  - `Desarrollo` (`5f8f67d`): primer commit con `src/`, sobre `main`.

**Pendiente / a revisar**
- **Alcance frente al origen:** decidir qué más de `mps` y `mrp` se porta (ver «Origen»).
- **Pruebas:** no hay tests automatizados en el repo; la validación actual es de compilación y de uso en sandbox.
- **Publicación:** el sandbox `Fran` necesita tener instalada la app base antes de publicar.

## 6. Convenciones aplicadas

- Etiquetas con sufijo `Err`, `Msg` o `Qst` (comprobado en el código; no hay todavía `Lbl` ni `Txt`).
- Lógica de negocio en codeunits y tablas; las páginas solo llaman.
- Datos de cálculo en registros temporales (`temporary`).
- `ToolTip` en los campos de las extensiones de Item y Assembly Header (comprobado).
- Sin verificar todavía: `ToolTip` en todos los campos de las tablas propias y `Comment` en cada `%1`.
- Pendiente: pasar CodeCop/UICop/PerTenantExtensionCop con `/analyzer:` (la compilación actual no los ejecuta).
