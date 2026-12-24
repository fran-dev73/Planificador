namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Sales.Document;

/// <summary>
/// Pendiente de servir de los pedidos de venta de cada producto y fechas, en su unidad base, en una
/// sola lectura (sumado, lo mismo que «Qty. on Sales Order» del producto). Se filtra por almacén.
/// </summary>
query 53002 "PLF Ventas Pendientes"
{
    Caption = 'Pendiente de pedidos de venta por producto';
    QueryType = Normal;

    elements
    {
        dataitem(LinVenta; "Sales Line")
        {
            DataItemTableFilter = "Document Type" = const(Order), Type = const(Item);

            filter(Location_Code; "Location Code") { }
            column(No; "No.") { }
            column(Shipment_Date; "Shipment Date") { }
            column(Requested_Delivery_Date; "Requested Delivery Date") { }
            column(Promised_Delivery_Date; "Promised Delivery Date") { }
            column(Planned_Delivery_Date; "Planned Delivery Date") { }
            column(Outstanding_Qty_Base; "Outstanding Qty. (Base)")
            {
                Method = Sum;
            }
        }
    }
}
