namespace ProyectoVictor.MPS;

using Microsoft.Inventory.Item;

pageextension 52000 "PVR Ficha Producto MPS" extends "Item Card"
{
    layout
    {
        addafter(Planning)
        {
            group("PVR MPS")
            {
                Caption = 'MPS';

                field("PVR Include in MPS"; Rec."PVR Include in MPS")
                {
                    ApplicationArea = All;
                }
                field("PVR Format Code"; Rec."PVR Format Code")
                {
                    ApplicationArea = All;
                }
                field("PVR Accion Bajo Pedido"; Rec."PVR Accion Bajo Pedido")
                {
                    ApplicationArea = All;
                }
                field("PVR Fixed Stock"; Rec."PVR Fixed Stock")
                {
                    ApplicationArea = All;
                }
                field("PVR Fixed Stock Min. Pallets"; Rec."PVR Fixed Stock Min. Pallets")
                {
                    ApplicationArea = All;
                    Editable = Rec."PVR Fixed Stock";
                }
                field("PVR Fixed Stock Prod. Pallets"; Rec."PVR Fixed Stock Prod. Pallets")
                {
                    ApplicationArea = All;
                    Editable = Rec."PVR Fixed Stock";
                }
            }
        }
    }
}
