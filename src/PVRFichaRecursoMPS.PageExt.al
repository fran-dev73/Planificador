namespace ProyectoVictor.MPS;

using Microsoft.Projects.Resources.Resource;

pageextension 52002 "PVR Ficha Recurso MPS" extends "Resource Card"
{
    layout
    {
        addlast(General)
        {
            field("PVR Production Line"; Rec."PVR Production Line")
            {
                ApplicationArea = All;
            }
        }
    }
}
