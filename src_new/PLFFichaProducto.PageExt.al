namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

/// <summary>
/// Campos del planificador de fábrica en la ficha del producto.
/// </summary>
pageextension 53000 "PLF Ficha Producto" extends "Item Card"
{
    layout
    {
        addafter(Planning)
        {
            group("PLF Planificador")
            {
                Caption = 'Planificador de fábrica';

                field("PLF Cod. Formato"; Rec."PLF Cod. Formato")
                {
                    ApplicationArea = All;
                }
                field("PLF Accion Bajo Pedido"; Rec."PLF Accion Bajo Pedido")
                {
                    ApplicationArea = All;
                }
                field("PLF Excluir Plan"; Rec."PLF Excluir Plan")
                {
                    ApplicationArea = All;
                }
                field("PLF Stock DT"; Rec."PLF Stock DT")
                {
                    ApplicationArea = All;
                }
                field("PLF Fecha Stock DT"; Rec."PLF Fecha Stock DT")
                {
                    ApplicationArea = All;
                }
            }
        }
    }
}
