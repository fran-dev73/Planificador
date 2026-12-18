# MRP, MPS y secuenciador: de dónde sale cada dato

Alcance: los tres motores (`PLN Gestion Plan MPS`, `PLN Necesidad Material`, `PLN Gestion Secuenciacion` + `PLN Secuenciador`), con la previsión propia como entrada del MPS. Criterio: primero lo que da BC; lo propio solo donde BC no tiene equivalente.

## Datos

| Dato | Origen | Dónde se usa |
|---|---|---|
| Almacén | `Almacen MRP` de la configuración (único) | Los tres motores y el tablero |
| Día de fabricación | BC: `Due Date` del pedido de ensamblado | MPS (fabricación imputada), secuenciador, tablero, elaboraciones |
| Stock | BC: `Inventory` del producto en el almacén MRP | MPS, MRP, tablero |
| Pedidos de venta pendientes | BC: `Qty. on Sales Order` del producto en el almacén MRP | MPS (bajo pedido), secuenciador (falta de pedido) |
| Compras pendientes | BC: líneas de compra, `Outstanding Qty. (Base)` por `Expected Receipt Date` | MRP, tablero |
| Fabricaciones abiertas | BC: pedidos de ensamblado (embotellados y elaboraciones) y sus líneas | Los tres |
| L.M. | BC: L.M. de ensamblado, con la unidad de medida del componente | MRP, tablero, formato |
| Comprado o fabricado | BC: `Replenishment System` | MPS |
| Stock fijo | BC: política `Fixed Reorder Qty.` con `Reorder Point` y `Reorder Quantity` (unidad base) | MPS |
| Reposición de componentes | BC: `Safety Stock Quantity`, `Minimum Order Quantity`, `Order Multiple`, `Lead Time Calculation` | MRP (necesidad neta, cantidad a pedir, fecha de pedido) |
| Calendario laboral | BC: calendario base de la empresa | Secuenciador |
| Previsión semanal | Propio: `PLN Prevision Semanal` (motor de previsión) | MPS |
| Temporadas | Propio: `PLN Semana Temporada` | MPS |
| Formato: seguridad y cobertura, fabricaciones al año, límite bajo pedido, línea, velocidad | Propio: `PLN Formato`, valores por defecto en `PLN Config. MPS` | MPS, secuenciador |
| Minutos por día y pesos del secuenciador | Propio: `PLN Config. MPS` | Secuenciador |
| Bajo pedido forzado o excluido | Propio: campo del producto | MPS |

## Decidido

- Previsión propia alimentada por el motor; nada de previsión de producción ni hoja de planificación de BC.
- Formato propio; línea como código de texto en el formato; capacidad en la configuración.
- Embotellados y elaboraciones con una sola función de creación de pedido de ensamblado.
- Stock fijo y parámetros de reposición en los campos estándar del producto (18/12/2026). Se han quitado `PLN Stock Fijo`, `PLN Stock Fijo Min. Palets`, `PLN Stock Fijo Fab. Palets`, `Unidad Palet` y `Filtro Almacenes Stock`.

## Pendiente

1. **Bajo pedido.** BC tiene ensamblar contra pedido (crea el pedido de ensamblado desde el pedido de venta). Cambia el proceso; de momento se queda la regla propia.
