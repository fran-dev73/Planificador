namespace AntonioNadal.Planificador;

/// <summary>
/// Tablero de fabricación de una semana: líneas × días con sus fabricaciones. Se arrastran a otro
/// día de su línea; al soltar se recalcula el MPS y se muestran los avisos. Doble clic abre el
/// documento; el punto de color, el material.
/// </summary>
page 52016 "PLN Tablero Fabricacion"
{
    Caption = 'Tablero de fabricación';
    PageType = Card;
    ApplicationArea = All;
    UsageCategory = Tasks;
    LinksAllowed = false;

    layout
    {
        area(Content)
        {
            group(WeekGroup)
            {
                Caption = 'Semana';

                field(WeekStartField; WeekStart)
                {
                    Caption = 'Semana del';
                    ToolTip = 'Especifica un día de la semana que se muestra. El tablero empieza en su lunes.';

                    trigger OnValidate()
                    begin
                        Reload();
                    end;
                }
            }
            usercontrol(Board; "PLN Tablero Fabricacion")
            {
                trigger OnReady()
                begin
                    BoardReady := true;
                    Reload();
                end;

                trigger OnMove(CardKey: Text; LineNo: Text; DayText: Text; Index: Integer)
                var
                    Warnings: List of [Text];
                    WarningsArray: JsonArray;
                    Warning: Text;
                    Day: Date;
                begin
                    Evaluate(Day, DayText, 9);
                    Warnings := TableroFabricacion.MoveCard(CardKey, CopyStr(LineNo, 1, 20), Day, Index);
                    Commit();
                    Reload();
                    foreach Warning in Warnings do
                        WarningsArray.Add(Warning);
                    CurrPage.Board.ShowWarnings(WarningsArray);
                end;

                trigger OnOpenCard(CardKey: Text)
                begin
                    TableroFabricacion.OpenCard(CardKey);
                end;

                trigger OnOpenMaterial(CardKey: Text)
                begin
                    TableroFabricacion.OpenMaterial(CardKey);
                end;
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(PreviousWeek)
            {
                Caption = 'Semana anterior';
                ToolTip = 'Muestra la semana anterior.';
                Image = PreviousSet;

                trigger OnAction()
                begin
                    WeekStart := WeekStart - 7;
                    Reload();
                end;
            }
            action(NextWeek)
            {
                Caption = 'Semana siguiente';
                ToolTip = 'Muestra la semana siguiente.';
                Image = NextSet;

                trigger OnAction()
                begin
                    WeekStart := WeekStart + 7;
                    Reload();
                end;
            }
            action(Refresh)
            {
                Caption = 'Actualizar';
                ToolTip = 'Vuelve a leer las fabricaciones, la capacidad y el material.';
                Image = Refresh;

                trigger OnAction()
                begin
                    Reload();
                end;
            }
            action(GenerateSequencing)
            {
                Caption = 'Generar secuenciación';
                ToolTip = 'Coloca automáticamente las fabricaciones pendientes del MPS en días y líneas. Quedan como propuesta hasta aplicarla.';
                Image = CalculatePlan;

                trigger OnAction()
                var
                    GestionSecuenciacion: Codeunit "PLN Gestion Secuenciacion";
                begin
                    GestionSecuenciacion.GenerateProposal();
                    Reload();
                end;
            }
            action(ApplySequencing)
            {
                Caption = 'Aplicar propuesta';
                ToolTip = 'Crea un pedido de ensamblado por cada propuesta colocada en el tablero.';
                Image = Approve;

                trigger OnAction()
                var
                    GestionSecuenciacion: Codeunit "PLN Gestion Secuenciacion";
                begin
                    GestionSecuenciacion.ApplyProposal();
                    Reload();
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                Caption = 'Proceso';

                actionref(PreviousWeek_Promoted; PreviousWeek) { }
                actionref(NextWeek_Promoted; NextWeek) { }
                actionref(Refresh_Promoted; Refresh) { }
                actionref(GenerateSequencing_Promoted; GenerateSequencing) { }
                actionref(ApplySequencing_Promoted; ApplySequencing) { }
            }
        }
    }

    var
        TableroFabricacion: Codeunit "PLN Tablero Fabricacion";
        WeekStart: Date;
        BoardReady: Boolean;

    trigger OnOpenPage()
    begin
        WeekStart := WorkDate();
    end;

    local procedure Reload()
    begin
        WeekStart := WeekStart - Date2DWY(WeekStart, 1) + 1;
        if BoardReady then
            CurrPage.Board.LoadBoard(TableroFabricacion.BuildBoard(WeekStart));
    end;
}
