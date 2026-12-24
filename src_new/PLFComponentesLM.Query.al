namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;

/// <summary>
/// Componentes de producto de las L.M. de ensamblado, con lo que hace falta de cada uno en una
/// sola lectura: cuántas unidades base tiene su unidad de medida (0 si no la tiene dada de alta) y
/// su clase de artículo. Se filtra por producto padre.
/// </summary>
query 53003 "PLF Componentes LM"
{
    Caption = 'Componentes de L.M. de ensamblado';
    QueryType = Normal;
    OrderBy = ascending(Parent_Item_No, Line_No);

    elements
    {
        dataitem(ComponenteLM; "BOM Component")
        {
            DataItemTableFilter = Type = const(Item);
            column(Parent_Item_No; "Parent Item No.") { }
            column(Line_No; "Line No.") { }
            column(No; "No.") { }
            column(Description; Description) { }
            column(Unit_of_Measure_Code; "Unit of Measure Code") { }
            column(Quantity_per; "Quantity per") { }
            dataitem(UdMedidaProducto; "Item Unit of Measure")
            {
                DataItemLink = "Item No." = ComponenteLM."No.", Code = ComponenteLM."Unit of Measure Code";
                SqlJoinType = LeftOuterJoin;
                column(Qty_per_Unit_of_Measure; "Qty. per Unit of Measure") { }
                dataitem(Componente; Item)
                {
                    DataItemLink = "No." = ComponenteLM."No.";
                    SqlJoinType = LeftOuterJoin;
                    column(Clase_de_articulo; "Clase de articulo") { }
                }
            }
        }
    }
}
