# Cobertura del Planificador BC frente a Proyecto Victor

> **Instantánea del 2026-12-16, superada en parte.** El estado vigente está en [Pendiente-MPS-MRP.md](Pendiente-MPS-MRP.md). Desde el 2026-12-17 el MPS lee la previsión propia y el MRP es propio (sin previsión de producción ni hoja de planificación estándar).

Revisión del 2026-12-16. Compara `F:\Proyecto Victor\modules\mps`, `mrp` y `planning` (unas 42.000 líneas JS, sin tests) con `F:\AL\Planificador\src` (28 ficheros AL, unas 2.800 líneas). Se leyó el código de los dos lados. Los tests JS se usaron como especificación.

Estados: **Reproducido** · **Parcial** · **No reproducido** · **Estándar BC** (lo da BC de serie) · **No aplica** (infraestructura Node: rutas, caché, formatos de transporte).

## 1. Resumen

| Área | Estado |
|---|---|
| Cálculo de la propuesta semanal (capas 2–5, se compra, stock fijo, lote mínimo, previsión cíclica) | Reproducido, fiel a `propuesta-calculator.js` y sus tests |
| Motor de secuenciación (puntuación, coste de hueco, minutos, empates, semana 53) | Reproducido, fiel a `secuenciador.js` y sus tests |
| Orquestador de secuenciación (ventana, huecos, carga de FI previas, aplicar) | Reproducido con un error (ver 2.1) |
| MRP (necesidades de material por componente y semana) | Reproducido el 2026-12-17 (`mrp-calculator.js`), sin L7/L8, precinto fiscal ni tanques |
| Generación de la previsión (espejo, motor, ajustes, nuevas, sustitución, ABCDE, cuota AND/DT) | No reproducido |
| Ciclo de vida de las FI (cierre de pasadas, no realizada, recálculo al tocarlas, congelar la semana) | No reproducido |
| Cambios de formato y limpiezas como OT | No reproducido (solo como coste en el motor) |
| Semáforo de material, cantidad fabricable, prioridad de consumo, novedades | No reproducido |
| Informe diario de insumos y reparto por prioridad (mrp) | No reproducido |
| Vista semanal día × línea, demandas internas P1/P2/P3 | No reproducido |
| Excel, búsquedas, CRUD, numeración, concurrencia | Estándar BC / No aplica |

## 2. Diferencias en lo que ya está portado

### 2.1 Errores

1. **[Corregido 2026-12-16] Aplicar la secuenciación cancelaba propuestas anteriores.** Node crea la FI con `respeta_fp_anteriores = 1` (`mps/secuenciacion-routes.js:413`). `CreateAssemblyOrder` (`PLNGestionSecuenciacion.Codeunit.al:113-129`) deja "PLN Respeta Prop. Anteriores" a falso, y el recálculo posterior pone a 0 las propuestas de las semanas anteriores del producto. Confirmado en el código.

### 2.2 Diferencias de comportamiento

| Gravedad | Diferencia | Node | BC |
|---|---|---|---|
| Alta | Origen de la previsión | Plan resuelto (motor o espejo, ajustes, manual, sustitución) | Entradas de previsión de producción de BC tal cual; si no son semanales, el fallback cíclico descuadra la previsión anual, el bajo pedido automático y el lote mínimo |
| — | Qué cuenta como imputada | FI planificada, en curso y finalizada **hasta que BC registra su ensamblado** (`health/borde-corte.js`) | Pendiente de los pedidos abiertos. Equivalente: no es una diferencia real |
| — | Recálculo al tocar una FI | Recalcula el producto en cada alta, movimiento o borrado | **Corregido 2026-12-16**: suscriptores en "Assembly Header" |
| Media | Falta de pedidos (Capa 5) | Pedido a pedido (`pedidos-calculator`) | Agregado; los pedidos no se filtran por almacén y el stock sí |
| Media | Propuesta de secuenciación | KPIs por línea, recuento, validación al mover | Solo colocadas y sin colocar; línea, día y orden editables sin validar; una ficha colocada a mano no se aplica |
| ~~Media~~ | ~~MRP: previsión de componentes compartidos~~ (no aplica desde el 2026-12-17) | Explosión propia | Por verificar en el sandbox: si las líneas de ensamblado consumen la previsión de componentes de la misma semana, la FI de un producto se come la previsión de otro y se planifica de menos |
| ~~Media~~ | ~~MRP: configuración de fabricación~~ (no aplica desde el 2026-12-17) | — | No se valida que la previsión vigente sea la de componentes ni la política lote a lote, sin seguridad y con plazo 0 |
| — | Unidad de palé ausente | Ignora el stock fijo | **Corregido 2026-12-16**: también lo ignora |
| Baja | Calendario | Excepciones propias | Calendario base de BC; no lee los cambios personalizados de la empresa |
| Baja | Capacidad por defecto | 465 min L–J, 405 V | 480 L–V |
| Baja | Desempate de grupos | `producto_id` numérico | Nº de producto alfanumérico |
| Baja | Cantidad de la FI | Entera | Decimal |
| ~~Baja~~ | ~~Previsión de componentes~~ (no aplica desde el 2026-12-17) | Prorrateada en los laborables; FI sin día, el último laborable | Entera el lunes; FI sin día, en su fecha de inicio |

## 3. Funcionalidad no reproducida, por prioridad

1. **Previsión** (`planning`) — **se queda en Node** por decisión del 2026-12-16: espejo, motor y método, cuota AND/DT, clase ABCDE, previsión manual de nuevas con padrino, sustitución, ajustes con vigencia, foto semanal.
2. **Ciclo de vida de las FI** (`mps`): recálculo al tocarlas, cierre de pasadas («no realizada»; sin día, al pasar el viernes), estados «no realizada» y «cancelada», congelar la semana para la adherencia, alta con fecha pasada, línea por defecto del formato, día 1–5.
3. **Semáforo de material** (`mps/disponibilidad-lm`, `cantidad-fabricable`, `prioridad-consumo`, `snapshot-disponibilidad-lm`).
4. **Informe diario de insumos** (`mrp/insumos-dia-*`, `reparto-dia`): saldo por día, semáforo de 4 colores, rotura física y total, reparto por prioridad, tanques de agua, órdenes de elaboración de granel.
5. **Cambios de formato y limpiezas como OT** (`cambios-formato-auto`, `limpiezas-granel-auto`, `cierre-ots-auto`).
6. **Vista semanal día × línea** (`mps-semanal-repository`) y reordenación en la celda (`ot-orden`).
7. **L.M. efectiva por FI en L7/L8 y precinto fiscal** (`fi-lm-datos`, `mrp-calculator`).
8. **Plan maestro completo** (`mps-repository`): coberturas en semanas, stock AND/DT, valor de la FP cancelada, ventas recientes, borrar las FI planificadas de un producto.
9. **Demandas internas P1/P2/P3**, **potencial bajo pedido**, **pedidos en falta por insumo**, **asignación automática de formato**, **insumos exclusivos**.

La lista de trabajo detallada de MPS y MRP, con opciones, está en [Pendiente-MPS-MRP.md](Pendiente-MPS-MRP.md).

## 4. Lo que cubre el estándar de BC

- Excel de listas («Abrir en Excel»), búsqueda de OT, numeración, concurrencia.
- ~~Neteo y cascada de componentes: hoja de planificación~~: desde el 2026-12-17 lo hace el MRP propio.
- Recepciones pendientes: «Líneas de compra» filtradas (sin el rojo de atrasadas).
- Stock al registrar el ensamblado, que hace innecesario «hechas pendientes de BC».
- L.M. por niveles y disponibilidad: «Disponibilidad producto por nivel de L.M.» y «por evento» (sin colores ni orden de consumo).
