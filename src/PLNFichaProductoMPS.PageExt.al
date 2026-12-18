namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Campos del planificador en la ficha del producto.
/// </summary>
pageextension 52000 "PLN Ficha Producto MPS" extends "Item Card"
{
    layout
    {
        addafter(Planning)
        {
            group("PLN MPS")
            {
                Caption = 'MPS';

                field("PLN Excluir MPS"; Rec."PLN Excluir MPS")
                {
                    ApplicationArea = All;
                }
                field("PLN Cod. Formato"; Rec."PLN Cod. Formato")
                {
                    ApplicationArea = All;
                }
                field("PLN Atributo Envase"; Rec."PLN Atributo Envase")
                {
                    ApplicationArea = All;
                }
                field("PLN Accion Bajo Pedido"; Rec."PLN Accion Bajo Pedido")
                {
                    ApplicationArea = All;
                }
            }
        }
    }

    actions
    {
        addlast(processing)
        {
            action("PLN Asignar Formato")
            {
                ApplicationArea = All;
                Caption = 'Asignar formato';
                ToolTip = 'Calcula el formato del producto a partir de los atributos de la botella y la caja de su L.M. de ensamblado.';
                Image = BOM;

                trigger OnAction()
                var
                    Formato: Record "PLN Formato";
                begin
                    Formato.AsignarFormatos(Rec."No.", false);
                    CurrPage.Update(false);
                end;
            }
        }
    }
}
