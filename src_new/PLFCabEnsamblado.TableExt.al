namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;

/// <summary>
/// Campos del planificador de fábrica en el pedido de ensamblado (origen, semana del plan y orden en el día), el
/// filtro de los pedidos de ensamblado abiertos que cuentan y el tipo de documento.
/// </summary>
tableextension 53001 "PLF Cab. Ensamblado" extends "Assembly Header"
{
    fields
    {
        field(53000; "PLF Con Dia"; Boolean)
        {
            Caption = 'Con día de fabricación';
            ToolTip = 'Especifica si la fecha de vencimiento es el día en que se fabrica en su línea. Ya no se usa: un pedido de ensamblado de embotellado siempre se fabrica el día de su vencimiento.';
            DataClassification = CustomerContent;
            ObsoleteState = Pending;
            ObsoleteReason = 'Un pedido de ensamblado de embotellado siempre se fabrica el día de su vencimiento.';
            ObsoleteTag = '1.0.0.1';
        }
        field(53001; "PLF Orden Dia"; Integer)
        {
            Caption = 'Orden en el día';
            ToolTip = 'Especifica la posición del pedido de ensamblado entre los de su línea y día. También da el orden en que toma material.';
            DataClassification = CustomerContent;
            MinValue = 0;
        }
        field(53003; "PLF Sin Dia"; Boolean)
        {
            Caption = 'Sin día de fabricación';
            ToolTip = 'Especifica si el pedido de ensamblado está en «Pendiente de día» del tablero: se fabrica en la semana de su vencimiento pero aún sin día ni orden en la línea. Toma el material el último laborable de esa semana.';
            DataClassification = CustomerContent;
        }
        field(53002; "PLF Origen"; Enum "PLF Origen Fabricacion")
        {
            Caption = 'Origen';
            ToolTip = 'Especifica si el pedido de ensamblado lo ha creado un usuario (manual) o el planificador. Uno manual sustituye lo que el plan proponía fabricar en las semanas anteriores, para no fabricar dos veces; uno del planificador no.';
            DataClassification = CustomerContent;
        }
        field(53004; "PLF Semana Plan"; Date)
        {
            Caption = 'Semana del plan';
            ToolTip = 'Especifica el lunes de la semana del plan para la que el planificador creó el pedido de ensamblado. Si vence en una semana posterior, el plan no vuelve a proponer lo mismo en las semanas de en medio.';
            DataClassification = CustomerContent;
            Editable = false;
        }
    }

    /// <summary>
    /// Filtra los pedidos de ensamblado abiertos que cuentan para el planificador: tipo pedido, del
    /// almacén, con cantidad pendiente y no vencidos (fecha de vencimiento desde la fecha de trabajo).
    /// Con HastaFecha vacía no hay fecha final.
    /// </summary>
    procedure PLFFiltrarAbiertas(CodAlmacen: Code[10]; DesdeFecha: Date; HastaFecha: Date)
    var
        PrimeraFecha: Date;
    begin
        PrimeraFecha := DesdeFecha;
        if PrimeraFecha < WorkDate() then
            PrimeraFecha := WorkDate();
        SetRange("Document Type", "Document Type"::Order);
        SetRange("Location Code", CodAlmacen);
        SetFilter("Remaining Quantity (Base)", '>0');
        if HastaFecha = 0D then
            SetFilter("Due Date", '>=%1', PrimeraFecha)
        else
            SetRange("Due Date", PrimeraFecha, HastaFecha);
    end;

    /// <summary>
    /// Pone el tipo de documento según la clase del producto: embotellado si es producto propio y
    /// elaboración si es granel.
    /// </summary>
    procedure PLFAsignarTipoDocumento()
    var
        Producto: Record Item;
    begin
        Producto.SetLoadFields("Clase de articulo");
        if not Producto.Get("Item No.") then
            exit;
        if Producto.PLFEsProductoPropio() then
            "Tipo documento" := "Tipo documento"::Embotellado
        else
            if Producto.PLFEsGranel() then
                "Tipo documento" := "Tipo documento"::Elaboracion;
    end;
}
