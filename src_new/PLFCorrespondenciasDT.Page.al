namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Código y estado de cada producto en la distribuidora, importados de su Excel.
/// </summary>
page 53007 "PLF Correspondencias DT"
{
    Caption = 'Productos en la distribuidora';
    PageType = List;
    SourceTable = "PLF Correspondencia DT";
    ApplicationArea = All;
    UsageCategory = Lists;

    layout
    {
        area(Content)
        {
            repeater(Lineas)
            {
                field("No. Producto"; Rec."No. Producto") { }
                field("Descripcion Producto"; Rec."Descripcion Producto") { }
                field("Cod. Producto DT"; Rec."Cod. Producto DT") { }
                field("De Alta"; Rec."De Alta") { }
                field("Importado El"; Rec."Importado El") { }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ImportarEstadoDT)
            {
                Caption = 'Importar productos de la distribuidora';
                ToolTip = 'Importa del Excel de la distribuidora el código de cada producto y si está de alta. Añade o actualiza; no borra los que no vienen en el fichero.';
                Image = ImportExcel;

                trigger OnAction()
                var
                    MotorPrevision: Codeunit "PLF Motor Prevision";
                begin
                    MotorPrevision.ImportarEstadoDT();
                    CurrPage.Update(false);
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                actionref(ImportarEstadoDT_Promoted; ImportarEstadoDT) { }
            }
        }
    }
}
