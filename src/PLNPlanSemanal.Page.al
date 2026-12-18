namespace AntonioNadal.Planificador;

/// <summary>
/// Plan semanal del MPS por producto y semana. Desde aquí se recalcula, se cancela o restaura la
/// propuesta de una semana y se abre el MRP.
/// </summary>
page 52003 "PLN Plan Semanal"
{
    Caption = 'Plan semanal MPS';
    PageType = List;
    SourceTable = "PLN Plan Semanal";
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Weeks)
            {
                field("No. Producto"; Rec."No. Producto") { }
                field("Anio"; Rec."Anio") { }
                field("Semana"; Rec."Semana") { }
                field("Lunes Semana"; Rec."Lunes Semana") { }
                field("Temporada"; Rec."Temporada") { }
                field("Prevision"; Rec."Prevision") { }
                field("Stock Proyectado Inicio"; Rec."Stock Proyectado Inicio") { }
                field("Fab. Propuesta"; Rec."Fab. Propuesta") { }
                field("Fab. Imputada"; Rec."Fab. Imputada") { }
                field("Fab. Efectiva"; Rec."Fab. Efectiva") { }
                field("Propuesta Cancelada"; Rec."Propuesta Cancelada") { }
                field("FI Cancela Anteriores"; Rec."FI Cancela Anteriores") { }
                field("Bajo Pedido"; Rec."Bajo Pedido") { }
                field("Stock Fijo"; Rec."Stock Fijo") { }
                field("Se Compra"; Rec."Se Compra") { }
                field("Lote Minimo"; Rec."Lote Minimo") { }
                field("Calculado El"; Rec."Calculado El") { }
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
                    MPSPlanMgt: Codeunit "PLN Gestion Plan MPS";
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
                    MPSPlanMgt: Codeunit "PLN Gestion Plan MPS";
                begin
                    MPSPlanMgt.RecalculateItem(Rec."No. Producto");
                end;
            }
            action(MaterialNeeds)
            {
                Caption = 'Necesidades de material';
                ToolTip = 'Abre el MRP: las necesidades de material por componente y semana que salen de este plan.';
                Image = ItemAvailability;
                RunObject = page "PLN Necesidades Material";
            }
            action(ToggleCancelled)
            {
                Caption = 'Cancelar / restaurar propuesta';
                ToolTip = 'Cancela la propuesta de la semana seleccionada, o la restaura si ya estaba cancelada, y recalcula el producto.';
                Image = Cancel;

                trigger OnAction()
                var
                    MPSPlanMgt: Codeunit "PLN Gestion Plan MPS";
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
            actionref(MaterialNeeds_Promoted; MaterialNeeds) { }
        }
    }
}
