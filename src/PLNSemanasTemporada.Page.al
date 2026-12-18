namespace AntonioNadal.Planificador;

/// <summary>
/// Semanas de temporada alta. Las que no están en la lista son de temporada baja.
/// </summary>
page 52002 "PLN Semanas Temporada"
{
    Caption = 'Temporadas por semana';
    PageType = List;
    SourceTable = "PLN Semana Temporada";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(Weeks)
            {
                field("Semana"; Rec."Semana") { }
                field("Temporada"; Rec."Temporada") { }
            }
        }
    }
}
