namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Ledger;

/// <summary>
/// Venta de cada producto por día (ventas menos devoluciones, en negativo como en los movimientos
/// de producto), ordenada por producto y fecha. Se filtra por fecha y por cliente.
/// </summary>
query 53000 "PLF Ventas Producto"
{
    Caption = 'Ventas por producto y día';
    QueryType = Normal;
    OrderBy = ascending(Item_No, Posting_Date);

    elements
    {
        dataitem(MovProducto; "Item Ledger Entry")
        {
            DataItemTableFilter = "Entry Type" = const(Sale);

            filter(Source_No; "Source No.") { }
            column(Item_No; "Item No.") { }
            column(Posting_Date; "Posting Date") { }
            column(Quantity; Quantity)
            {
                Method = Sum;
            }
        }
    }
}
