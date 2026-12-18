namespace AntonioNadal.Planificador;

/// <summary>
/// Tipos de botella y de caja con los que se forman los formatos.
/// </summary>
page 52018 "PLN Atributos Envase"
{
    Caption = 'Atributos de envase';
    PageType = List;
    SourceTable = "PLN Atributo Envase";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(Atributos)
            {
                field(Tipo; Rec.Tipo) { }
                field(Codigo; Rec.Codigo) { }
                field(Descripcion; Rec.Descripcion) { }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(EnvasesSinAtributo)
            {
                Caption = 'Envases sin atributo';
                ToolTip = 'Muestra las botellas y cajas de las L.M. de ensamblado de los productos propios activos que aún no tienen atributo.';
                Image = ItemLines;

                trigger OnAction()
                begin
                    Rec.MostrarEnvasesSinAtributo();
                end;
            }
        }
        area(Promoted)
        {
            actionref(EnvasesSinAtributo_Promoted; EnvasesSinAtributo) { }
        }
    }
}
