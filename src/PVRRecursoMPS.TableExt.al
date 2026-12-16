namespace ProyectoVictor.MPS;

using Microsoft.Projects.Resources.Resource;

tableextension 52002 "PVR Recurso MPS" extends Resource
{
    fields
    {
        field(52000; "PVR Production Line"; Boolean)
        {
            Caption = 'Línea de embotellado';
            ToolTip = 'Especifica si el recurso es una línea de embotellado que usa el secuenciador. Las líneas bloqueadas no reciben fabricación.';
            DataClassification = CustomerContent;
        }
    }
}
