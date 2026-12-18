namespace AntonioNadal.Planificador;

/// <summary>
/// Código y estado de cada producto en la distribuidora. «Importar estados» los carga del Excel de
/// DT.
/// </summary>
page 52008 "PLN Correspondencias DT"
{
    Caption = 'Correspondencias DT';
    PageType = List;
    SourceTable = "PLN Correspondencia DT";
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
                field("Cod. Producto DT"; Rec."Cod. Producto DT") { }
                field("Estado DT"; Rec."Estado DT") { }
                field("Importado El"; Rec."Importado El") { }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ImportarEstados)
            {
                Caption = 'Importar estados DT';
                ToolTip = 'Importa la hoja EstadoProductos del Excel de la distribuidora.';
                Image = ImportExcel;

                trigger OnAction()
                var
                    SalidasPrevision: Codeunit "PLN Salidas Prevision";
                begin
                    SalidasPrevision.ImportarEstadoDTDesdeFichero();
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                Caption = 'Proceso';

                actionref(ImportarEstados_Promoted; ImportarEstados) { }
            }
        }
    }
}
