# Pendiente de MPS y MRP en Business Central

Lista de trabajo del 2026-12-16, revisada el 2026-12-17. Alcance: MPS y MRP, con la previsión que los alimenta. **Criterio: Node es la referencia**; se replica en BC lo que hace Node.

Para cada punto: qué hace en Node, cómo está en BC y cómo replicarlo. Las opciones del tipo «dejarlo en Node» o «usar otra lógica del estándar» quedan descartadas por ese criterio; se mantienen solo como contexto.

Ya resuelto (2026-12-16): la FI creada por la secuenciación ya no cancela propuestas anteriores; el plan se recalcula al crear, modificar, registrar o borrar un pedido de ensamblado; la falta de unidad de palé ya no para el recálculo.

Hecho después (2026-12-16, sin probar en el sandbox): tablero de fabricación con semáforo de material por cola de consumo (apartado 3.9 de [Documentacion-Planificador.md](Documentacion-Planificador.md)) y asignación automática de formatos (apartado 3.10). Cubren en parte los puntos 8, 9 y 10 y el 13.

Hecho el 2026-12-17 (sin probar en el sandbox): el MPS lee la previsión semanal propia, sin la previsión de producción estándar, y hay MRP propio (réplica de `mrp/mrp-calculator.js`, apartado 3.11 de la documentación) en lugar de la previsión de componentes en la hoja de planificación. Los puntos 15 y 22 dejan de aplicar.

## Estado y prioridad (2026-12-17)

| Prioridad | Puntos | Motivo |
|---|---|---|
| 1. Probar | 13 (cargar formatos), paridad con Node | Antes de construir más: cargar datos y comparar MPS, MRP y secuenciador con Node sobre los mismos datos. |
| 2. Falsean cifras | 1, 12 | Las FI pasadas siguen imputadas y la capa 5 se calcula agregada. |
| 3. Baratos | 3, 4 | Reglas del alta de FI y línea por defecto. |
| 4. Decisión de modelo | 5–7, 19 | Cambios y limpiezas como OT reales o solo coste; elaboración de granel. |
| 5. Mejoras de pantalla | 2, 8, 9, 10, 11, 14 | Adherencia, carga, KPIs, semáforo completo, plan maestro, demandas internas. |
| 6. Informes de compras | 16, 17, 18, 20, 21, 23 | Candidatos más claros a aplazar. |

### Paridad del motor (prueba)
- **Node:** `planning/secuenciador.js` y `planning/propuesta-calculator.js`.
- **BC:** réplicas sin comparar nunca con los mismos datos.
- **Qué hacer:** fijar una semana, cargar los mismos datos y comparar propuesta del MPS y colocación del secuenciador línea a línea.

---

## 0. Previsión semanal (replicar la de Node)

Especificación completa en [Prevision-Node-Especificacion.md](Prevision-Node-Especificacion.md).

- **Node:** calcula por producto × semana ISO, separando AND y DT:
  - **espejo**: lo vendido la misma semana del año anterior;
  - **motor**: nivel anual móvil × factor de tendencia × forma semanal con Pascua y días hábiles, más el reparto AND/DT por cuota y las referencias nuevas con previsión manual y mezcla hasta su graduación;
  - **ajustes del planificador** por referencia, familia, formato o global, con vigencia.

  Un interruptor elige espejo o motor. El MPS lee AND + DT con el fallback cíclico.
- **BC (implementado el 2026-12-16, sin probar en el sandbox):** todo lo anterior está replicado. Ver el apartado 3.8 de [Documentacion-Planificador.md](Documentacion-Planificador.md).
  - Salidas AND desde los movimientos de BC, sin el cliente DT; salidas y estado DT importados del Excel.
  - Espejo, motor, cuota, bajas, nuevas con previsión manual y padrino, y clasificación de segmentos y ABCDE.
  - Ajustes sobre la base del motor; el MPS lee la «Previsión total» de la previsión semanal (fuente fija: el motor). Desde el 2026-12-17 ya no se publica en la previsión de producción estándar.
- **Queda por validar:**
  - probar en el sandbox y comparar con Node sobre los mismos datos;
  - revisar los supuestos tomados sin `shared/`: redondeo del factor, día de negocio y métodos exentos de ajustes amplios.
- **Semanas ISO en lugar de la semana BC (2026-12-17):** BC trabaja todo por semana ISO con su calendario; la semana BC solo se convierte al importar el Excel de DT. Por eso la previsión no cuadrará al céntimo con Node en las semanas del cambio de año. **Dudas para el futuro:**
  - **Semana 53:** solo existe algunos años, así que su clave de perfil (`w53`) casi no tiene historia y hoy toma el peso neutro (la media). Decidir si vale como la 52, la media de 52 y 1, u otra regla. El espejo ya la reparte (media 52 y 1).
  - **Años de 52 y 53 semanas:** el modo «años civiles» del nivel y los ratios interanuales suman años ISO, y uno de 53 semanas vende ~2 % más. Decidir si se corrige por semanas o por días hábiles.

---

## MPS

### 1. Cierre de FI pasadas y estados «no realizada» / «cancelada»
- **Node** (`mps/cierre-fis-pasadas.js`, `mps-ot-routes.js`): cada hora pasa a «no realizada» las FI planificadas ya pasadas (con día: día < hoy; sin día: viernes < hoy). Dejan de contar como imputada sin borrarlas y se recalcula.
- **BC (en parte, 2026-12-17):** un embotellado vencido (fecha de vencimiento anterior a la fecha de trabajo) ya no entra en ningún cálculo: ni imputada del MPS (su semana vuelve a tener propuesta), ni secuenciación, ni semáforo, ni elaboraciones.
- **Falta:** no hay estado «no realizada» / «cancelada» ni histórico; el pedido sigue abierto hasta que alguien lo registre, lo mueva o lo borre.
- **Opciones:** B) campo de estado MPS en el pedido + tarea en cola de proyectos que lo aplique y lo excluya de la imputada; A) procedimiento: borrar o reprogramar las no hechas (se pierde el histórico).

### 2. Congelar la semana cerrada (adherencia al plan)
- **Node** (`mps/cierre-semana-plan.js`): al cerrar la semana guarda la imputada (también lo no realizado) y lo fabricado real (refresco a 28 días) para medir el cumplimiento.
- **BC:** las semanas pasadas se quedan con el último cálculo; nada se congela.
- **Opciones:** B) campos de cierre en "PLN Plan Semanal" y tarea semanal que lea lo registrado (movimientos de ensamblado); C) dejar el informe de adherencia en Node.

### 3. Reglas del alta de FI
- **Node** (`mps/alta-fecha-pasada.js`, `mps-fi-routes.js`): línea por defecto del formato y validación línea-formato; día laborable 1–5; fecha pasada solo con confirmación (y nace «hecha»); cantidad ≥ 0; ayuda con stock proyectado y previsión.
- **BC:** «Línea fabricación» (campo de AND) sin valor por defecto ni validación; se acepta cualquier fecha.
- **Opciones:** B) validaciones en la extensión de "Assembly Header" (OnValidate de producto, línea y fecha); la ayuda se puede hacer como FactBox con el plan del producto.

### 4. FI sin línea
- **Node** (`mps/fis-sin-linea-fix.js`, `sin-linea-datos.js`): cron que pone a la FI sin línea la de su formato y, si no puede, explica el motivo (precintado, comprable, formato sin línea).
- **BC:** solo los estados «sin línea» / «sin velocidad» en la secuenciación.
- **Opciones:** B) se resuelve casi solo con el punto 3 (línea por defecto al validar el producto) + una lista filtrada de FI sin línea.

### 5. Cambios de formato automáticos
- **Node** (`mps/cambios-formato-auto.js`): crea y borra solos los cambios entre FI consecutivas de una celda (y el de fin de día). Distingue «solo caja» 0,5 h de «completo» 1 h, respeta los manuales y renumera.
- **BC:** solo existe como coste dentro del motor (120 min fijos): no aparece en el tablero ni descuenta capacidad del día.
- **Opciones:** B) tabla propia de OT no productivas (cambio/limpieza) por línea y día, regenerada al aplicar la secuenciación y al mover FI; A) no modelarlo y reservar el tiempo como capacidad menor de la línea.

### 6. Limpiezas de granel automáticas
- **Node** (`mps/limpiezas-granel-auto.js`): crea y borra limpiezas entre FI con graneles distintos, saltando las OT no productivas.
- **BC:** solo coste en el motor.
- **Opciones:** igual que el punto 5 (la misma tabla).

### 7. Cierre de cambios y limpiezas
- **Node** (`mps/cierre-ots-auto.js`): de noche marca «hecha» si ese día y línea hubo una FI finalizada, si no «no realizada».
- **BC:** no aplica sin los puntos 5–6.
- **Opciones:** B) en la misma tarea del punto 1.

### 8. Vista semanal de carga día × línea
- **Node** (`mps/mps-semanal-repository.js`, `ot-orden.js`): minutos disponibles por calendario, tiempo productivo y no productivo, % de uso, operarios; arrastrar y reordenar en la celda.
- **BC (en parte, 2026-12-16):** el tablero de fabricación (control add-in) muestra línea × día, arrastra y reordena en la celda; la capacidad de cada día de la semana es configurable.
- **Falta:** % de uso, tiempo productivo frente a no productivo y operarios por celda.

### 9. Propuesta de secuenciación completa
- **Node** (`planning/secuenciador.js` `computarKpis`/`recontarPropuesta`, `mps/secuenciacion-routes.js`): KPIs de uso por línea y desplazadas/partidas, recuento al mover una ficha, validación de línea compatible y capacidad, histórico de propuestas aplicadas o descartadas.
- **BC (en parte, 2026-12-16):** el tablero muestra la propuesta sin aplicar, la genera y la aplica, y al mover valida la línea del formato.
- **Falta:** KPIs por línea (uso, desplazadas, partidas); en la página de propuesta una línea colocada a mano no se aplica (solo las de estado «colocada»); sin histórico de propuestas aplicadas o descartadas.

### 10. Semáforo de material por FI
- **Node** (`mps/disponibilidad-lm.js`, `cantidad-fabricable.js`, `prioridad-consumo.js`, `snapshot-disponibilidad-lm.js`): color por FI (verde, naranja, rojo, lila) en su orden de consumo, multinivel con graneles y órdenes de elaboración, compras a tiempo o vencidas; cantidad fabricable «a fecha» y «con recepciones»; orden de consumo editable; novedades diarias.
- **BC (en parte, 2026-12-16):** cola de consumo de los pedidos de ensamblado con color, «fabricable a fecha» y «con recepciones», detalle por componente y página «Disponibilidad de material» (codeunit 52013, `CalcularColaMaterial`).
- **Falta:** propuestas y necesidades del MPS siguen con la comprobación simple; orden de consumo editable; novedades diarias.

### 11. Plan maestro completo
- **Node** (`mps/mps-repository.js`, `mps-routes.js`): coberturas en semanas, stock por lado AND/DT, valor de la FP cancelada, ventas de las últimas 4 semanas, vista matriz producto × semana, borrar las FI planificadas de un producto.
- **BC:** lista plana producto × semana; cancelar no guarda el valor anterior.
- **Opciones:** B) campos calculados en el plan + página matriz; guardar el valor cancelado; acción de borrar FI.

### 12. Falta de pedidos (Capa 5) pedido a pedido
- **Node** (`pedidos-calculator`): falta calculada pedido a pedido, solo con fecha y con conversión de unidades.
- **BC:** agregado de lo pendiente de venta menos stock; pedidos sin filtrar por almacén y stock sí. Puede dar una propuesta distinta de Node.
- **Opciones:** B) recorrer las líneas de venta por fecha y aplicar el mismo filtro de almacén.

### 13. Asignación automática de formato
- **Node** (`planning/asignacion-formato.js`): formato del producto deducido de la L.M. (atributos de botella + caja), incluido PRECINTADO-FISCAL.
- **BC (implementado el 2026-12-16, sin probar en el sandbox):** apartado 3.10 de [Documentacion-Planificador.md](Documentacion-Planificador.md). Sin el formato de precintado.
- **Queda:** cargar los datos de `datos/`, completar la línea de los formatos sin línea y comparar la asignación con Node.

### 14. Demandas internas P1/P2/P3
- **Node** (`mps/demandas-internas-*`): material a sacar a línea por día y línea (P1 graneles no fabricables, P2 cierre y etiquetado, P3 botellas y cajas) con stock cronológico, y Excel de 5 hojas.
- **BC:** solo las líneas de componentes y el picking de ensamblado.
- **Opciones:** A) picking de almacén estándar por pedido de ensamblado; B) informe agregado; C) Node.

---

## MRP

### 15. ~~Verificar el consumo de la previsión de componentes~~ (no aplica desde el 2026-12-17)
- Ya no se escribe previsión de componentes ni se usa la hoja de planificación: el MRP es propio (apartado 3.11 de la documentación), así que no hay consumo de previsión que verificar.

### 16. Informe diario de insumos con semáforo
- **Node** (`mrp/insumos-dia-calculator.js`, `insumos-dia-datos.js`, `insumos-dia-excel.js`, `reparto-dia.js`): saldo por día y nivel con y sin compras; semáforo de 4 colores; rotura física y total con fecha; reparto de un insumo escaso entre consumidores por prioridad; atribución a línea; Excel.
- **BC:** el MRP propio es semanal; no hay eje diario, semáforo, reparto ni atribución.
- **Opciones:** B) informe AL (grande); C) mantenerlo en Node leyendo BC — es la herramienta diaria de compras.

### 17. L.M. efectiva por FI (L7/L8) y precinto fiscal
- **Node** (`mps/fi-lm-datos.js`, `mrp/mrp-calculator.js`): en las líneas de precintado y desprecintado la L.M. de la FI se ajusta (resta del plan y añade sus componentes directos); demanda de precinto fiscal según la línea.
- **BC:** las FI y el MRP propio usan la L.M. de ensamblado del producto, sin el ajuste de L7/L8 ni el precinto fiscal.
- **Opciones:** B) al asignar línea L7/L8, rehacer las líneas del pedido de ensamblado con la regla y llevar el mismo ajuste al MRP propio; A) L.M. alternativas por producto (variante) si la regla es fija.

### 18. Recursos autoabastecidos (tanques de agua)
- **Node:** agua de ósmosis con capacidad y reposición diaria; no se compra.
- **BC:** el MRP propio la trata como un componente más: con poco stock saldría necesidad neta.
- **Opciones:** B) replicar el tanque de Node en el MRP (capacidad y reposición diaria); A) excluir esos productos del MRP.

### 19. Órdenes de elaboración de granel
- **Node:** elaboración en depósito con arranque (demanda), fin (suministro) y antelación, en calendario.
- **BC:** sin modelo (el semáforo marca «lila» la falta de granel, pero nada lo planifica); el MRP propio cascadea un granel si tiene L.M. de ensamblado y no se compra, pero no crea órdenes ni tiene plazos.
- **Implementado el 2026-12-17 (sin probar en el sandbox), apartado 3.12 de la documentación. Decisión de Fran:**
  - **Qué se cubre:** todos los pedidos de ensamblado de tipo **Embotellado** (los genere el MPS, la secuenciación, el tablero o una persona).
  - **Cálculo por granel, día a día por fecha de vencimiento:** disponible = stock de granel + elaboraciones abiertas que vencen ese día o antes − granel pendiente de los embotellados que vencen ese día o antes. Si queda negativo, se elabora **la diferencia**: primero se usa el stock.
  - **Stock:** la elaboración suma al registrarse y el embotellado descuenta al registrarse; mientras tanto cuentan como entradas y salidas previstas en su fecha.
  - **Una elaboración por granel y día:** pedido de ensamblado de tipo **Elaboración** que vence ese día; si ya existe, se aumenta. Las existentes cuentan como stock previsto y nunca se reducen.
  - **Cuándo:** automático al crear, cambiar o borrar un embotellado.
  - **Aviso:** al mover un embotellado, si en el día de origen queda granel elaborado sin usar.
  - **Granel:** «Clase de articulo» = Granel; el semáforo deja la «Categoría granel» y usa la clase.
  - **Supuesto:** el stock de granel se mira en el «Almacén MRP».

### 20. Potencial bajo pedido
- **Node** (`mrp/potencial-bp-datos.js`): previsión no fabricada de productos bajo pedido × probabilidad de venta, como demanda potencial de insumos.
- **BC:** no llega a ninguna previsión ni informe.
- **Opciones:** B) segundo cálculo del MRP propio con las fabricaciones potenciales (informativo).

### 21. Pedidos de venta bloqueados por insumo
- **Node** (`mrp/pedidos-falta-routes.js`): qué pedidos de venta en falta bloquea cada insumo y cuáles salvaría una compra a tiempo.
- **BC:** no existe; capaz de prometer trabaja por línea de venta.
- **Opciones:** B) informe que una falta de venta → FI → componente; C) Node.

### 22. ~~Reparto temporal de la previsión de componentes~~ (no aplica desde el 2026-12-17)
- Con el MRP propio semanal, igual que el de Node, no hay previsión de componentes que repartir. El reparto por días es parte del informe diario de insumos (punto 16).

### 23. Detalle de componente con su origen
- **Node** (`mrp/mrp-routes.js`): para un componente, qué productos acabados y qué FI/FP generan su demanda, con compras abiertas; modos «imputada» y «propuesta».
- **BC:** el MRP propio da la necesidad del componente, pero no qué productos acabados ni qué FI/FP la generan.
- **Opciones:** B) desde «Necesidades de material», detalle que explote el plan semanal por la L.M. hasta el componente.
