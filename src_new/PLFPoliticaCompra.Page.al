namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

/// <summary>
/// Política de compra de los insumos (lo que se compra: ni producto propio ni con L.M. de
/// ensamblado) con los campos de reaprovisionamiento del producto que lee la pestaña Insumos. Una
/// ficha de almacén del producto en el almacén del planificador manda sobre estos valores.
/// </summary>
page 53010 "PLF Politica Compra"
{
    Caption = 'Política de compra de insumos';
    PageType = List;
    SourceTable = Item;
    UsageCategory = Lists;
    ApplicationArea = All;
    Editable = false;
    CardPageId = "Item Card";

    layout
    {
        area(Content)
        {
            repeater(Insumos)
            {
                field("No."; Rec."No.") { }
                field(Description; Rec.Description) { }
                field("Clase de articulo"; Rec."Clase de articulo")
                {
                    ToolTip = 'Especifica la clase del producto.';
                }
                field("Vendor No."; Rec."Vendor No.") { }
                field("Reordering Policy"; Rec."Reordering Policy") { }
                field("Reorder Point"; Rec."Reorder Point") { }
                field("Reorder Quantity"; Rec."Reorder Quantity") { }
                field("Maximum Inventory"; Rec."Maximum Inventory") { }
                field("Safety Stock Quantity"; Rec."Safety Stock Quantity") { }
                field("Minimum Order Quantity"; Rec."Minimum Order Quantity") { }
                field("Order Multiple"; Rec."Order Multiple") { }
                field("Lead Time Calculation"; Rec."Lead Time Calculation") { }
                field("Purchasing Blocked"; Rec."Purchasing Blocked") { }
                field("Stockkeeping Unit Exists"; Rec."Stockkeeping Unit Exists") { }
            }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.FilterGroup(2);
        Rec.SetFilter("Clase de articulo", '<>%1', Rec."Clase de articulo"::"Prod. Propio");
        Rec.SetRange("Assembly BOM", false);
        Rec.FilterGroup(0);
    end;
}
