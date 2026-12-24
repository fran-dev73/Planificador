namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Ledger;

/// <summary>
/// Stock de cada producto (suma de la cantidad de sus movimientos de producto), en una sola
/// lectura. Se filtra por almacén.
/// </summary>
query 53001 "PLF Stock Producto"
{
    Caption = 'Stock por producto';
    QueryType = Normal;

    elements
    {
        dataitem(MovProducto; "Item Ledger Entry")
        {
            filter(Location_Code; "Location Code") { }
            column(Item_No; "Item No.") { }
            column(Quantity; Quantity)
            {
                Method = Sum;
            }
        }
    }
}
