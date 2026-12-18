namespace ProyectoVictor.MPS;

using Microsoft.Assembly.Document;

pageextension 52001 "PVR Pedido Ensamblado MPS" extends "Assembly Order"
{
    layout
    {
        addlast(Control2)
        {
            field("PVR Respects Prev. Proposals"; Rec."PVR Respects Prev. Proposals")
            {
                ApplicationArea = All;
            }
            field("PVR Line No."; Rec."PVR Line No.")
            {
                ApplicationArea = All;
            }
            field("PVR Day Assigned"; Rec."PVR Day Assigned")
            {
                ApplicationArea = All;
            }
            field("PVR Sequence"; Rec."PVR Sequence")
            {
                ApplicationArea = All;
            }
        }
    }
}
