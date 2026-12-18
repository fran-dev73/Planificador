namespace ProyectoVictor.MPS;

page 52004 "PVR Propuesta Secuenciacion"
{
    Caption = 'Propuesta de secuenciación';
    PageType = List;
    SourceTable = "PVR Linea Secuenciacion";
    SourceTableView = sorting("User ID", "Assigned Date", "Line No.", Sequence);
    ApplicationArea = All;
    UsageCategory = Tasks;
    InsertAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(Status; Rec.Status)
                {
                    Editable = false;
                    StyleExpr = StatusStyle;
                }
                field("Item No."; Rec."Item No.") { Editable = false; }
                field("Format Code"; Rec."Format Code") { Editable = false; }
                field("Bulk Item No."; Rec."Bulk Item No.") { Editable = false; }
                field(Quantity; Rec.Quantity) { Editable = false; }
                field("Line No."; Rec."Line No.") { }
                field("Assigned Date"; Rec."Assigned Date") { }
                field(Sequence; Rec.Sequence) { }
                field(Minutes; Rec.Minutes) { Editable = false; }
                field("Origin Week Start Date"; Rec."Origin Week Start Date") { Editable = false; }
                field("Proposal Count"; Rec."Proposal Count") { Editable = false; }
                field("Sales Shortage"; Rec."Sales Shortage") { Editable = false; }
                field("Week Deficit"; Rec."Week Deficit") { Editable = false; }
                field(Displaced; Rec.Displaced) { Editable = false; }
                field(Aggregated; Rec.Aggregated) { Editable = false; }
                field("Block Split"; Rec."Block Split") { Editable = false; }
                field(Score; Rec.Score) { Editable = false; }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Generate)
            {
                Caption = 'Generar propuesta';
                ToolTip = 'Coloca en línea y día las propuestas MPS pendientes de la ventana y sustituye la propuesta anterior del usuario.';
                Image = CalculatePlan;

                trigger OnAction()
                var
                    SequencingMgt: Codeunit "PVR Gestion Secuenciacion";
                begin
                    SequencingMgt.GenerateProposal();
                    CurrPage.Update(false);
                end;
            }
            action(Apply)
            {
                Caption = 'Aplicar';
                ToolTip = 'Crea un pedido de ensamblado por cada fabricación colocada, en su línea y día, recalcula el MPS de esos productos, regenera la previsión de componentes y borra la propuesta.';
                Image = Approve;

                trigger OnAction()
                var
                    SequencingMgt: Codeunit "PVR Gestion Secuenciacion";
                begin
                    if not Confirm(ApplyQst) then
                        exit;
                    SequencingMgt.ApplyProposal();
                    CurrPage.Update(false);
                end;
            }
        }
        area(Promoted)
        {
            actionref(Generate_Promoted; Generate) { }
            actionref(Apply_Promoted; Apply) { }
        }
    }

    var
        StatusStyle: Text;
        ApplyQst: Label '¿Crear los pedidos de ensamblado de las fabricaciones colocadas?';

    trigger OnOpenPage()
    begin
        Rec.FilterGroup(2);
        Rec.SetRange("User ID", UserId());
        Rec.FilterGroup(0);
    end;

    trigger OnAfterGetRecord()
    begin
        if Rec.Status = Rec.Status::Placed then
            StatusStyle := 'Favorable'
        else
            StatusStyle := 'Unfavorable';
    end;
}
