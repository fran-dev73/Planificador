namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Ajustes de la previsión por producto, familia o todos: factor o cantidad anual, por semanas y por lado (venta propia o distribuidora).
/// </summary>
page 53004 "PLF Ajustes Prevision"
{
    Caption = 'Ajustes de previsión';
    PageType = List;
    SourceTable = "PLF Ajuste Prevision";
    ApplicationArea = All;
    UsageCategory = Lists;

    layout
    {
        area(Content)
        {
            repeater(Lineas)
            {
                field("No. Mov."; Rec."No. Mov.") { }
                field("Eje"; Rec."Eje") { }
                field("Codigo"; Rec."Codigo") { }
                field("Desde Fecha"; Rec."Desde Fecha") { }
                field("Hasta Fecha"; Rec."Hasta Fecha") { }
                field("Aplica Propia"; Rec."Aplica Propia") { }
                field("Aplica DT"; Rec."Aplica DT") { }
                field("Factor"; Rec."Factor") { }
                field("Cantidad Anual"; Rec."Cantidad Anual") { }
                field("Motivo"; Rec."Motivo") { }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(RecalcularPrevision)
            {
                Caption = 'Recalcular previsión';
                ToolTip = 'Recalcula la previsión de todos los productos del plan con las ventas hasta la semana pasada y los ajustes vigentes.';
                Image = Calculate;

                trigger OnAction()
                var
                    MotorPrevision: Codeunit "PLF Motor Prevision";
                    Mensaje: Text;
                begin
                    Mensaje := MotorPrevision.RecalcularConfirmando();
                    if Mensaje <> '' then
                        Message(Mensaje);
                    CurrPage.Update(false);
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                actionref(RecalcularPrevision_Promoted; RecalcularPrevision) { }
            }
        }
    }
}
