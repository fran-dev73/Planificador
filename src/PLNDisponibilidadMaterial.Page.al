namespace AntonioNadal.Planificador;

using Microsoft.Assembly.Document;

/// <summary>
/// Cola de consumo de material: los pedidos de ensamblado abiertos en el orden en que gastan
/// material, con su semáforo, cuánto se puede fabricar y qué componente falta.
/// </summary>
page 52019 "PLN Disponibilidad Material"
{
    Caption = 'Disponibilidad de material';
    PageType = List;
    SourceTable = "PLN Tarjeta Fabricacion";
    SourceTableTemporary = true;
    SourceTableView = sorting(Dia, Embotellado, "Orden Dia");
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Cola)
            {
                field(Dia; Rec.Dia) { }
                field(Embotellado; Rec.Embotellado) { }
                field("No. Documento"; Rec."No. Documento") { }
                field("No. Producto"; Rec."No. Producto") { }
                field(Descripcion; Rec.Descripcion) { }
                field(Linea; Rec.Linea) { }
                field(Cantidad; Rec.Cantidad) { }
                field(Material; Rec.Material)
                {
                    StyleExpr = MaterialStyle;
                }
                field("Fabricable A Fecha"; Rec."Fabricable A Fecha") { }
                field("Fabricable Con Recep."; Rec."Fabricable Con Recep.") { }
                field("Componente Bloquea"; Rec."Componente Bloquea")
                {
                    StyleExpr = MaterialStyle;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Detalle)
            {
                Caption = 'Material';
                ToolTip = 'Muestra el material de la fabricación por componente: real, a fecha, con recepciones y lo que falta.';
                Image = ItemAvailability;

                trigger OnAction()
                begin
                    TempMaterial.SetRange("No. Documento", Rec."No. Documento");
                    TableroFabricacion.ShowDetail(TempMaterial, Rec);
                    TempMaterial.Reset();
                end;
            }
            action(PorComponente)
            {
                Caption = 'Fabricaciones del componente';
                ToolTip = 'Muestra todas las fabricaciones que usan el componente que bloquea esta, en su orden de consumo.';
                Image = Components;

                trigger OnAction()
                var
                    MaterialPage: Page "PLN Material Fabricacion";
                begin
                    Rec.TestField("Componente Bloquea");
                    TempMaterial.SetRange("No. Componente", Rec."Componente Bloquea");
                    MaterialPage.SetData(TempMaterial, Rec."Componente Bloquea");
                    MaterialPage.RunModal();
                    TempMaterial.Reset();
                end;
            }
            action(Pedido)
            {
                Caption = 'Pedido de ensamblado';
                ToolTip = 'Abre el pedido de ensamblado.';
                Image = Document;

                trigger OnAction()
                var
                    AssemblyHeader: Record "Assembly Header";
                begin
                    AssemblyHeader.Get(AssemblyHeader."Document Type"::Order, Rec."No. Documento");
                    Page.Run(Page::"Assembly Order", AssemblyHeader);
                end;
            }
            action(Actualizar)
            {
                Caption = 'Actualizar';
                ToolTip = 'Vuelve a calcular la cola de consumo.';
                Image = Refresh;

                trigger OnAction()
                begin
                    Cargar();
                    CurrPage.Update(false);
                end;
            }
        }
        area(Promoted)
        {
            actionref(Detalle_Promoted; Detalle) { }
            actionref(PorComponente_Promoted; PorComponente) { }
            actionref(Pedido_Promoted; Pedido) { }
            actionref(Actualizar_Promoted; Actualizar) { }
        }
    }

    var
        TempMaterial: Record "PLN Material Fabricacion" temporary;
        TableroFabricacion: Codeunit "PLN Tablero Fabricacion";
        EstiloPage: Page "PLN Material Fabricacion";
        MaterialStyle: Text;

    trigger OnOpenPage()
    begin
        Cargar();
    end;

    trigger OnAfterGetRecord()
    begin
        MaterialStyle := EstiloPage.EstiloMaterial(Rec.Material);
    end;

    local procedure Cargar()
    begin
        TableroFabricacion.CalcularColaMaterial(Rec, TempMaterial);
        Rec.SetCurrentKey(Dia, Embotellado, "Orden Dia");
        if Rec.FindFirst() then;
    end;
}
