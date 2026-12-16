namespace ProyectoVictor.MPS;

page 52002 "PVR Semanas Temporada"
{
    Caption = 'Temporadas por semana';
    PageType = List;
    SourceTable = "PVR Semana Temporada";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(Weeks)
            {
                field("Week No."; Rec."Week No.") { }
                field(Season; Rec.Season) { }
            }
        }
    }
}
