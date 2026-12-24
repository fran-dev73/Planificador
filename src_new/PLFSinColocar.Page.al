namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Lo que el tablero deja sin colocar en la semana, con el motivo y las cifras para arreglarlo, y de
/// dónde sale: la semana del plan que la propone, su regla y por qué (con las cifras del plan).
/// Solo consulta; se puede abrir en Excel.
/// </summary>
page 53011 "PLF Sin Colocar"
{
    Caption = 'Sin colocar en el tablero';
    PageType = List;
    SourceTable = "PLF Fabricacion";
    SourceTableTemporary = true;
    ApplicationArea = All;
    Editable = false;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            repeater(Lineas)
            {
                field("Motivo Sin Colocar"; Rec."Motivo Sin Colocar") { StyleExpr = 'Unfavorable'; }
                field(Tipo; Rec.Tipo) { }
                field(Origen; Rec.Origen) { }
                field("No. Documento"; Rec."No. Documento") { }
                field("No. Producto"; Rec."No. Producto") { }
                field("Descripcion Producto"; Rec."Descripcion Producto") { }
                field("Cantidad Base"; Rec."Cantidad Base") { }
                field("Cod. Formato"; Rec."Cod. Formato") { }
                field("Linea Formato"; Rec."Linea Formato") { }
                field(Linea; Rec.Linea) { }
                field("Botellas Hora"; Rec."Botellas Hora") { }
                field(Minutos; Rec.Minutos) { }
                field("Minutos Mejor Dia"; Rec."Minutos Mejor Dia") { }
                field("Minutos Libres"; Rec."Minutos Libres") { }
                field("Semanas Juntas"; Rec."Semanas Juntas") { }
                field("Detalle Motivo"; Rec."Detalle Motivo") { }
                // De dónde sale: la semana del plan que la propone y por qué, para comprobarlo.
                field(Lunes; Rec.Lunes) { }
                field("Regla Plan"; Rec."Regla Plan") { }
                field("Detalle Propuesta Plan"; Rec."Detalle Propuesta Plan") { }
                field("Falta Pedido Venta"; Rec."Falta Pedido Venta") { }
                field("Fecha Limite Pedido"; Rec."Fecha Limite Pedido") { }
                field(Deficit; Rec.Deficit) { }
                field(Puntuacion; Rec.Puntuacion) { }
            }
        }
    }

    /// <summary>
    /// Carga lo que se quiere enseñar (con sus filtros).
    /// </summary>
    procedure Cargar(var TempFabricacion: Record "PLF Fabricacion" temporary)
    begin
        Rec.Copy(TempFabricacion, true);
    end;
}
