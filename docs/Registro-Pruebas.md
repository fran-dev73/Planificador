# Registro de pruebas del Planificador de Fábrica

Pruebas pedidas, en orden de fecha. Cada entrada recoge qué se quería comprobar, los pasos y el resultado cuando se conoce. La más reciente va al final.

Estados: **Pendiente** · **OK** · **Falla** (con el motivo).

---

## 2026-12-22 · Primera puesta en marcha

**Objetivo:** que las cuatro pestañas del planificador salgan con datos de BC.

**Pasos:**
1. Configuración del planificador: almacén, grupo de recursos de las líneas, semanas de seguridad y cobertura, «Cliente DT».
2. Recursos de tipo máquina del grupo (código de 3 caracteres como máximo) con su capacidad en horas.
3. Formatos con su línea y botellas por hora; productos con su formato.
4. Importar las ventas de la distribuidora (Excel DT) y revisar en «Productos de la distribuidora» sus referencias de producto (cliente distribuidora).
5. Recalcular previsión y recalcular plan.
6. Elegir el perfil «Planificador de fábrica» (Mi configuración → Rol) y abrir el planificador desde el área de trabajo: Plan, Tablero, Graneles e Insumos.

**Resultado:** Pendiente.

---

## 2026-12-22 · Previsión

**Objetivo:** que la previsión salga de las ventas reales (propias sin el cliente DT, más las de DT) y de los ajustes vigentes, y que llegue 52 semanas más la cobertura aunque el horizonte sea corto.

**Pasos:** recalcular previsión; comparar en «Previsiones semanales» la venta de un producto con la del mismo periodo del año anterior (filtrando movimientos de producto); poner un ajuste con factor y otro con cantidad anual (producto nuevo) y recalcular; con «Semanas horizonte» = 12, comprobar que hay previsión de 52 semanas o más.

**Resultado:** Pendiente.

---

## 2026-12-22 · Plan y aviso de desactualizado

**Objetivo:** reglas por semana (se compra, cancelada, stock fijo, pedido de ensamblado manual, bajo pedido, cobertura) y el aviso «Plan desactualizado».

**Pasos:**
1. Recalcular plan y revisar «Por qué» en varias casillas.
2. Con «Recalcular al cambiar un pedido de ensamblado» = No: cambiar la fecha de un pedido de ensamblado → el plan sale desactualizado.
3. Con Sí: el mismo cambio recalcula ese producto.
4. Recalcular la previsión → el plan sale desactualizado.
5. Cancelar y recuperar una semana.
6. Un usuario sin el permission set del planificador edita un pedido de ensamblado del almacén sin error.

**Resultado:** Pendiente.

---

## 2026-12-22 · Tablero de secuenciación

**Objetivo:** generar la propuesta común, moverla y crear los pedidos de ensamblado.

**Pasos:** generar propuesta (con una ya hecha, debe preguntar); mover tarjetas entre días y dentro de la celda; intentar mover a otra línea (debe dar error); revisar avisos de capacidad, cambios de formato y limpiezas; crear pedidos de ensamblado y comprobar línea, fecha y orden; lo que no tenía día vuelve al plan.

**Resultado:** Pendiente.

---

## 2026-12-22 · Graneles e insumos

**Objetivo:** que se vea qué granel elaborar y cuándo empezar, y qué insumos pedir y cuándo.

**Pasos:** en Graneles, revisar una celda «elaborar» con su fecha de inicio (plazo de fabricación del producto) y crear la elaboración de esa celda; en Insumos, «Solo con falta», revisar la fecha de pedido (plazo de compra) y «Quién lo consume»; un granel sin L.M. debe salir en Insumos.

**Resultado:** Pendiente.
