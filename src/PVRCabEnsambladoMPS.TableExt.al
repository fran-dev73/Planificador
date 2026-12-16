namespace ProyectoVictor.MPS;

using Microsoft.Assembly.Document;
using Microsoft.Projects.Resources.Resource;

tableextension 52001 "PVR Cab. Ensamblado MPS" extends "Assembly Header"
{
    fields
    {
        field(52000; "PVR Respects Prev. Proposals"; Boolean)
        {
            Caption = 'Respeta propuestas anteriores';
            ToolTip = 'Especifica si el pedido deja en pie las propuestas MPS de las semanas anteriores. Si no se marca, las cancela.';
            DataClassification = CustomerContent;
        }
        field(52001; "PVR Line No."; Code[20])
        {
            Caption = 'Línea';
            ToolTip = 'Especifica la línea de embotellado (recurso) donde se fabrica el pedido.';
            DataClassification = CustomerContent;
            TableRelation = Resource where("PVR Production Line" = const(true));
        }
        field(52002; "PVR Day Assigned"; Boolean)
        {
            Caption = 'Con día';
            ToolTip = 'Especifica si la fecha inicial es el día de fabricación. Si no, el pedido solo está asignado a la semana y no ocupa capacidad de ningún día.';
            DataClassification = CustomerContent;
        }
        field(52003; "PVR Sequence"; Integer)
        {
            Caption = 'Orden en el día';
            ToolTip = 'Especifica la posición del pedido entre los de su línea y día.';
            DataClassification = CustomerContent;
            MinValue = 0;
        }
    }

    keys
    {
        key(PVRLineSequence; "PVR Line No.", "PVR Sequence")
        {
        }
    }
}
