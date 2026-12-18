namespace AntonioNadal.Planificador;

/// <summary>
/// Previsión manual de las referencias nuevas.
/// </summary>
page 52011 "PLN Previsiones Manuales"
{
    Caption = 'Previsión manual de nuevas';
    PageType = List;
    SourceTable = "PLN Prevision Manual";
    ApplicationArea = All;
    UsageCategory = Lists;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("No. Producto"; Rec."No. Producto") { }
                field("Descripcion Producto"; Rec."Descripcion Producto") { }
                field("Activa"; Rec."Activa") { }
                field("Cantidad Anual AND"; Rec."Cantidad Anual AND") { }
                field("Cantidad Anual DT"; Rec."Cantidad Anual DT") { }
                field("Reparto"; Rec."Reparto") { }
                field("Peso Alta"; Rec."Peso Alta") { }
                field("Peso Baja"; Rec."Peso Baja") { }
                field("No. Padrino"; Rec."No. Padrino") { }
                field("Motivo"; Rec."Motivo") { }
                field("Forma Fijada El"; Rec."Forma Fijada El") { }
                field("Forma Ciclos"; Rec."Forma Ciclos") { }
                field("Forma Tendencia Descontada"; Rec."Forma Tendencia Descontada") { }
                field("Forma Factor Nivel"; Rec."Forma Factor Nivel") { }
                field("Creado Por"; Rec."Creado Por") { }
                field("Creado El"; Rec."Creado El") { }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(FijarForma)
            {
                Caption = 'Fijar forma del padrino';
                ToolTip = 'Copia la forma semanal actual del padrino en la previsión manual. La forma queda fija aunque el padrino cambie después.';
                Image = Copy;

                trigger OnAction()
                var
                    GestionPrevision: Codeunit "PLN Gestion Prevision";
                begin
                    GestionPrevision.FijarFormaPadrino(Rec);
                    CurrPage.Update(false);
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                Caption = 'Proceso';

                actionref(FijarForma_Promoted; FijarForma) { }
            }
        }
    }
}
