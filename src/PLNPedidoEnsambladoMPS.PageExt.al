namespace AntonioNadal.Planificador;

using Microsoft.Assembly.Document;

/// <summary>
/// Campos del planificador en el pedido de ensamblado.
/// </summary>
pageextension 52001 "PLN Pedido Ensamblado MPS" extends "Assembly Order"
{
    layout
    {
        addlast(Control2)
        {
            field("PLN Respeta Prop. Anteriores"; Rec."PLN Respeta Prop. Anteriores")
            {
                ApplicationArea = All;
            }
            field("PLN Con Dia"; Rec."PLN Con Dia")
            {
                ApplicationArea = All;
            }
            field("PLN Orden Dia"; Rec."PLN Orden Dia")
            {
                ApplicationArea = All;
            }
            field("PLN Origen"; Rec."PLN Origen")
            {
                ApplicationArea = All;
            }
        }
    }
}
