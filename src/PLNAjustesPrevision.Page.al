namespace AntonioNadal.Planificador;

page 52013 "PLN Ajustes Prevision"
{
    Caption = 'Ajustes de previsión';
    PageType = List;
    SourceTable = "PLN Ajuste Prevision";
    ApplicationArea = All;
    UsageCategory = Lists;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("No. Mov."; Rec."No. Mov.") { }
                field("Eje"; Rec."Eje") { }
                field("No. Producto"; Rec."No. Producto") { }
                field("Familia"; Rec."Familia") { }
                field("Cod. Formato"; Rec."Cod. Formato") { }
                field("Aplica AND"; Rec."Aplica AND") { }
                field("Factor AND"; Rec."Factor AND") { }
                field("Aplica DT"; Rec."Aplica DT") { }
                field("Factor DT"; Rec."Factor DT") { }
                field("Desde Año"; Rec."Desde Año") { }
                field("Desde Semana"; Rec."Desde Semana") { }
                field("Hasta Año"; Rec."Hasta Año") { }
                field("Hasta Semana"; Rec."Hasta Semana") { }
                field("Activo"; Rec."Activo") { }
                field("Motivo"; Rec."Motivo") { }
                field("Creado Por"; Rec."Creado Por") { }
                field("Creado El"; Rec."Creado El") { }
            }
        }
    }
}
