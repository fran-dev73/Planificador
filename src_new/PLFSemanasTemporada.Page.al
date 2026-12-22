namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Temporada (alta o baja) de cada semana del año.
/// </summary>
page 53002 "PLF Semanas Temporada"
{
    Caption = 'Semanas de temporada';
    PageType = List;
    SourceTable = "PLF Semana Temporada";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(Lineas)
            {
                field("Semana"; Rec."Semana") { }
                field("Temporada"; Rec."Temporada") { }
            }
        }
    }
}
