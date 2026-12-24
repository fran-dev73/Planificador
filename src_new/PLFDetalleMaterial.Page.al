namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Detalle de material bajo demanda: qué consume cada fabricación y con qué se cubre.
/// </summary>
page 53006 "PLF Detalle Material"
{
    Caption = 'Detalle de material';
    // Hoja: la cabecera enseña, si se da, por qué se fabrica; debajo, el material.
    PageType = Worksheet;
    SourceTable = "PLF Consumo Material";
    ApplicationArea = All;
    UsageCategory = None;
    SourceTableTemporary = true;
    Editable = false;

    layout
    {
        area(Content)
        {
            group(MotivoGrupo)
            {
                Caption = 'Por qué se fabrica esta cantidad';
                Visible = HayMotivo;

                field(MotivoCalculo; Motivo)
                {
                    Caption = 'Motivo';
                    ToolTip = 'Especifica la regla del plan y las cantidades que han decidido fabricar esta cantidad, semana a semana.';
                    MultiLine = true;
                    ShowCaption = false;
                }
            }
            repeater(Lineas)
            {
                field("No. Mov. Fabricacion"; Rec."No. Mov. Fabricacion")
                {
                    Visible = false;
                }
                field(TipoFabricacion; TempFabricaciones.Tipo)
                {
                    Caption = 'Fabricación';
                    ToolTip = 'Especifica si la fabricación es un pedido de ensamblado, una propuesta o lo pendiente del plan aún sin día.';
                }
                field(DocumentoFabricacion; TempFabricaciones."No. Documento")
                {
                    Caption = 'Nº pedido de ensamblado';
                    ToolTip = 'Especifica el pedido de ensamblado de la fabricación, si ya lo es.';
                }
                field(ProductoFabricacion; TempFabricaciones."No. Producto")
                {
                    Caption = 'Producto fabricado';
                    ToolTip = 'Especifica el producto que fabrica la fabricación.';
                }
                field(DescripcionFabricacion; TempFabricaciones."Descripcion Producto")
                {
                    Caption = 'Descripción producto fabricado';
                    ToolTip = 'Especifica la descripción del producto que fabrica la fabricación.';
                }
                field("No. Componente"; Rec."No. Componente") { }
                field("Descripcion Componente"; Rec."Descripcion Componente") { }
                field("Fecha"; Rec."Fecha") { }
                field("Estado"; Rec."Estado") { }
                field("Nivel"; Rec."Nivel") { }
                field("Necesidad"; Rec."Necesidad") { }
                field("Cubierto Stock"; Rec."Cubierto Stock") { }
                field("Cubierto Compra"; Rec."Cubierto Compra") { }
                field("Cubierto Planificado"; Rec."Cubierto Planificado") { }
                field("Cubierto Elaborar"; Rec."Cubierto Elaborar") { }
                field("Falta"; Rec."Falta") { }

            }
        }
    }

    var
        TempFabricaciones: Record "PLF Fabricacion" temporary;
        Motivo: Text;
        HayMotivo: Boolean;

    trigger OnAfterGetRecord()
    begin
        if TempFabricaciones.Get(Rec."No. Mov. Fabricacion") then
            TempFabricaciones.CalcFields("Descripcion Producto")
        else
            Clear(TempFabricaciones);
    end;

    /// <summary>
    /// Carga en la página el consumo de material que se quiere enseñar (con sus filtros).
    /// </summary>
    procedure Cargar(var TempConsumo: Record "PLF Consumo Material" temporary)
    begin
        Rec.Copy(TempConsumo, true);
    end;

    /// <summary>
    /// Título de la página y por qué se fabrica, para el detalle de una sola fabricación.
    /// </summary>
    procedure PonerMotivo(Titulo: Text; TextoMotivo: Text)
    begin
        CurrPage.Caption(Titulo);
        Motivo := TextoMotivo;
        HayMotivo := Motivo <> '';
    end;

    /// <summary>
    /// Carga el consumo de material que se quiere enseñar (con sus filtros) y las fabricaciones del
    /// mismo cálculo, para ver qué fabricación consume cada línea.
    /// </summary>
    procedure Cargar(var TempConsumo: Record "PLF Consumo Material" temporary; var TempFabricacion: Record "PLF Fabricacion" temporary)
    begin
        Rec.Copy(TempConsumo, true);
        TempFabricaciones.Copy(TempFabricacion, true);
        TempFabricaciones.Reset();
    end;
}
