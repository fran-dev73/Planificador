namespace AntonioNadal.Planificador;

/// <summary>
/// MRP: necesidades de material por componente y semana a partir del plan semanal. Se calcula al
/// abrir; arriba se elige qué fabricaciones usar y si ver solo lo que falta.
/// </summary>
page 52020 "PLN Necesidades Material"
{
    Caption = 'Necesidades de material';
    PageType = Worksheet;
    SourceTable = "PLN Necesidad Material";
    SourceTableTemporary = true;
    ApplicationArea = All;
    UsageCategory = Tasks;
    InsertAllowed = false;
    DeleteAllowed = false;
    LinksAllowed = false;

    layout
    {
        area(Content)
        {
            group(Opciones)
            {
                Caption = 'Opciones';

                field(OrigenField; Origen)
                {
                    Caption = 'Fabricaciones';
                    ToolTip = 'Especifica qué fabricaciones del plan semanal se explotan: la efectiva (la FI si la semana la tiene, si no la propuesta), solo las FI imputadas o solo la propuesta.';
                    trigger OnValidate()
                    begin
                        RecalcularMRP();
                    end;
                }
                field(SoloNetaField; SoloNeta)
                {
                    Caption = 'Solo semanas con necesidad neta';
                    ToolTip = 'Especifica si solo se muestran las semanas en que el componente tiene necesidad neta.';
                    trigger OnValidate()
                    begin
                        AplicarFiltro();
                    end;
                }
            }
            repeater(Necesidades)
            {
                Editable = false;

                field("No. Producto"; Rec."No. Producto") { }
                field(Descripcion; Rec.Descripcion) { }
                field(Nivel; Rec.Nivel) { }
                field(Fabricable; Rec.Fabricable) { }
                field(Anio; Rec.Anio) { }
                field(Semana; Rec.Semana) { }
                field("Lunes Semana"; Rec."Lunes Semana") { }
                field("Necesidad Bruta"; Rec."Necesidad Bruta") { }
                field(Recepciones; Rec.Recepciones) { }
                field("Stock Inicio"; Rec."Stock Inicio") { }
                field("Stock Cierre"; Rec."Stock Cierre") { }
                field("Necesidad Neta"; Rec."Necesidad Neta")
                {
                    StyleExpr = NetaStyle;
                }
                field("Cantidad Pedido"; Rec."Cantidad Pedido") { }
                field("Fecha Pedido"; Rec."Fecha Pedido") { }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Recalcular)
            {
                Caption = 'Recalcular';
                ToolTip = 'Vuelve a calcular las necesidades con el plan semanal, el stock y los pedidos de compra actuales.';
                Image = Refresh;

                trigger OnAction()
                begin
                    RecalcularMRP();
                end;
            }
        }
        area(Promoted)
        {
            actionref(Recalcular_Promoted; Recalcular) { }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.Calcular(Origen);
        Rec.SetCurrentKey(Nivel, "No. Producto", Anio, Semana);
    end;

    trigger OnAfterGetRecord()
    begin
        NetaStyle := '';
        if Rec."Necesidad Neta" > 0 then
            NetaStyle := 'Unfavorable';
    end;

    var
        Origen: Enum "PLN Origen MRP";
        SoloNeta: Boolean;
        NetaStyle: Text;

    local procedure RecalcularMRP()
    begin
        Rec.Calcular(Origen);
        AplicarFiltro();
    end;

    local procedure AplicarFiltro()
    begin
        Rec.SetCurrentKey(Nivel, "No. Producto", Anio, Semana);
        if SoloNeta then
            Rec.SetFilter("Necesidad Neta", '>0')
        else
            Rec.SetRange("Necesidad Neta");
        CurrPage.Update(false);
    end;
}
