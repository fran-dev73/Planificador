namespace AntonioNadal.Planificador;

/// <summary>
/// Propuesta de secuenciación del usuario: «Generar» reparte en líneas y días lo pendiente del MPS;
/// «Aplicar» crea los pedidos de ensamblado.
/// </summary>
page 52004 "PLN Propuesta Secuenciacion"
{
    Caption = 'Propuesta de secuenciación';
    PageType = List;
    SourceTable = "PLN Linea Secuenciacion";
    SourceTableView = sorting("Id. Usuario", "Dia", "Linea", "Orden Dia");
    ApplicationArea = All;
    UsageCategory = Tasks;
    InsertAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Estado"; Rec."Estado")
                {
                    Editable = false;
                    StyleExpr = StatusStyle;
                }
                field("No. Producto"; Rec."No. Producto") { Editable = false; }
                field("Cod. Formato"; Rec."Cod. Formato") { Editable = false; }
                field("Granel"; Rec."Granel") { Editable = false; }
                field("Cantidad"; Rec."Cantidad") { Editable = false; }
                field("Linea"; Rec."Linea") { }
                field("Dia"; Rec."Dia") { }
                field("Orden Dia"; Rec."Orden Dia") { }
                field("Minutos"; Rec."Minutos") { Editable = false; }
                field("Semana Propuesta"; Rec."Semana Propuesta") { Editable = false; }
                field("No. Propuestas"; Rec."No. Propuestas") { Editable = false; }
                field("Falta Pedido"; Rec."Falta Pedido") { Editable = false; }
                field("Deficit Semana"; Rec."Deficit Semana") { Editable = false; }
                field("Desplazada"; Rec."Desplazada") { Editable = false; }
                field("Agregada"; Rec."Agregada") { Editable = false; }
                field("Bloque Partido"; Rec."Bloque Partido") { Editable = false; }
                field("Prioridad"; Rec."Prioridad") { Editable = false; }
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
                    SequencingMgt: Codeunit "PLN Gestion Secuenciacion";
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
                    SequencingMgt: Codeunit "PLN Gestion Secuenciacion";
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
        Rec.SetRange("Id. Usuario", UserId());
        Rec.FilterGroup(0);
    end;

    trigger OnAfterGetRecord()
    begin
        if Rec."Estado" = Rec."Estado"::Placed then
            StatusStyle := 'Favorable'
        else
            StatusStyle := 'Unfavorable';
    end;
}
