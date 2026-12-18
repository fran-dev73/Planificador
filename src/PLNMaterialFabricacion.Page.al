namespace AntonioNadal.Planificador;

/// <summary>
/// Material de una fabricación por componente o, filtrada por un componente, qué fabricaciones lo
/// usan.
/// </summary>
page 52017 "PLN Material Fabricacion"
{
    Caption = 'Material de la fabricación';
    PageType = List;
    SourceTable = "PLN Material Fabricacion";
    SourceTableTemporary = true;
    ApplicationArea = All;
    Editable = false;

    layout
    {
        area(Content)
        {
            field(TituloField; Titulo)
            {
                Caption = 'Fabricación';
                ToolTip = 'Especifica el producto, la cantidad y el día de la fabricación.';
                Editable = false;
            }
            repeater(Lines)
            {
                field("No. Documento"; Rec."No. Documento") { }
                field("No. Componente"; Rec."No. Componente")
                {
                    StyleExpr = LineStyle;
                }
                field(Descripcion; Rec.Descripcion) { }
                field("Fecha Necesidad"; Rec."Fecha Necesidad") { }
                field(Necesario; Rec.Necesario) { }
                field("Stock Real"; Rec."Stock Real") { }
                field("A Fecha"; Rec."A Fecha") { }
                field("Con Recepciones"; Rec."Con Recepciones") { }
                field(Falta; Rec.Falta)
                {
                    StyleExpr = LineStyle;
                }
                field(Estado; Rec.Estado)
                {
                    StyleExpr = LineStyle;
                }
            }
        }
    }

    var
        Titulo: Text;
        LineStyle: Text;

    trigger OnAfterGetRecord()
    begin
        LineStyle := EstiloMaterial(Rec.Estado);
    end;

    /// <summary>
    /// Estilo del semáforo de material, compartido con la disponibilidad de material.
    /// </summary>
    procedure EstiloMaterial(EstadoMaterial: Enum "PLN Estado Material"): Text
    begin
        case EstadoMaterial of
            EstadoMaterial::Available:
                exit('Favorable');
            EstadoMaterial::Incoming:
                exit('Ambiguous');
            EstadoMaterial::ToElaborate:
                exit('Attention');
            EstadoMaterial::Short:
                exit('Unfavorable');
        end;
        exit('Standard');
    end;

    /// <summary>
    /// Carga el detalle que se va a mostrar.
    /// </summary>
    procedure SetData(var TempMaterial: Record "PLN Material Fabricacion" temporary; NewTitulo: Text)
    begin
        Titulo := NewTitulo;
        Rec.Copy(TempMaterial, true);
    end;
}
