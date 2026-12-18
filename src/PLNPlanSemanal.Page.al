namespace ProyectoVictor.MPS;

page 52003 "PVR Plan Semanal"
{
    Caption = 'Plan semanal MPS';
    PageType = List;
    SourceTable = "PVR Plan Semanal";
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Weeks)
            {
                field("Item No."; Rec."Item No.") { }
                field(Year; Rec.Year) { }
                field("Week No."; Rec."Week No.") { }
                field("Week Start Date"; Rec."Week Start Date") { }
                field(Season; Rec.Season) { }
                field(Forecast; Rec.Forecast) { }
                field("Projected Start Stock"; Rec."Projected Start Stock") { }
                field("Proposed Qty."; Rec."Proposed Qty.") { }
                field("Imputed Qty."; Rec."Imputed Qty.") { }
                field("Effective Qty."; Rec."Effective Qty.") { }
                field("Proposal Cancelled"; Rec."Proposal Cancelled") { }
                field("Imputed Cancels Previous"; Rec."Imputed Cancels Previous") { }
                field("Make-to-Order"; Rec."Make-to-Order") { }
                field("Fixed Stock"; Rec."Fixed Stock") { }
                field(Purchased; Rec.Purchased) { }
                field("Minimum Lot"; Rec."Minimum Lot") { }
                field("Last Calculated"; Rec."Last Calculated") { }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(RecalculateAll)
            {
                Caption = 'Recalcular todo';
                ToolTip = 'Recalcula la propuesta de todos los productos del MPS.';
                Image = Calculate;

                trigger OnAction()
                var
                    MPSPlanMgt: Codeunit "PVR Gestion Plan MPS";
                begin
                    MPSPlanMgt.RecalculateAll();
                end;
            }
            action(RecalculateItem)
            {
                Caption = 'Recalcular producto';
                ToolTip = 'Recalcula la propuesta del producto de la línea seleccionada.';
                Image = Refresh;

                trigger OnAction()
                var
                    MPSPlanMgt: Codeunit "PVR Gestion Plan MPS";
                begin
                    MPSPlanMgt.RecalculateItem(Rec."Item No.");
                end;
            }
            action(GenerateComponentForecast)
            {
                Caption = 'Generar previsión de componentes';
                ToolTip = 'Vuelve a escribir la previsión de componentes MPS a partir de la propuesta actual, para que la hoja de planificación calcule las necesidades de material.';
                Image = Forecast;

                trigger OnAction()
                var
                    MPSComponentForecast: Codeunit "PVR Prevision Componentes MPS";
                begin
                    MPSComponentForecast.Generate();
                end;
            }
            action(ToggleCancelled)
            {
                Caption = 'Cancelar / restaurar propuesta';
                ToolTip = 'Cancela la propuesta de la semana seleccionada, o la restaura si ya estaba cancelada, y recalcula el producto.';
                Image = Cancel;

                trigger OnAction()
                var
                    MPSPlanMgt: Codeunit "PVR Gestion Plan MPS";
                begin
                    MPSPlanMgt.ToggleProposalCancelled(Rec);
                end;
            }
        }
        area(Promoted)
        {
            actionref(RecalculateAll_Promoted; RecalculateAll) { }
            actionref(RecalculateItem_Promoted; RecalculateItem) { }
            actionref(ToggleCancelled_Promoted; ToggleCancelled) { }
            actionref(GenerateComponentForecast_Promoted; GenerateComponentForecast) { }
        }
    }
}
