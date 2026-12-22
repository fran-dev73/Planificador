namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Formatos de embotellado: línea, velocidad, semanas de seguridad y cobertura, fabricaciones al año y límite de bajo pedido.
/// </summary>
page 53001 "PLF Formatos"
{
    Caption = 'Formatos';
    PageType = List;
    SourceTable = "PLF Formato";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(Lineas)
            {
                field("Codigo"; Rec."Codigo") { }
                field("Descripcion"; Rec."Descripcion") { }
                field("Linea"; Rec."Linea") { }
                field("Botellas Hora"; Rec."Botellas Hora") { }
                field("Sem. Seguridad Alta"; Rec."Sem. Seguridad Alta") { }
                field("Sem. Cobertura Alta"; Rec."Sem. Cobertura Alta") { }
                field("Sem. Seguridad Baja"; Rec."Sem. Seguridad Baja") { }
                field("Sem. Cobertura Baja"; Rec."Sem. Cobertura Baja") { }
                field("Fabricaciones Anuales"; Rec."Fabricaciones Anuales") { }
                field("Limite Bajo Pedido"; Rec."Limite Bajo Pedido") { }
            }
        }
    }
}
