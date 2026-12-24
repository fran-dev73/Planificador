namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Líneas de embotellado.
/// </summary>
page 53009 "PLF Lineas"
{
    Caption = 'Líneas de embotellado';
    PageType = List;
    SourceTable = "PLF Linea";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(Lineas)
            {
                field(Codigo; Rec.Codigo) { }
                field(Descripcion; Rec.Descripcion) { }
                field(Bloqueada; Rec.Bloqueada) { }
            }
        }
    }
}
