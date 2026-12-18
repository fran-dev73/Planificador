namespace AntonioNadal.Planificador;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;

/// <summary>
/// Campos y funciones del planificador en el pedido de ensamblado: origen y orden en el día, tipo
/// de documento según la clase del producto (Embotellado o Elaboración) y el filtro que deja fuera
/// los embotellados vencidos.
/// </summary>
tableextension 52001 "PLN Cab. Ensamblado MPS" extends "Assembly Header"
{
    fields
    {
        field(52000; "PLN Respeta Prop. Anteriores"; Boolean)
        {
            Caption = 'Respeta propuestas anteriores';
            ToolTip = 'Especifica si el pedido de ensamblado deja en pie las propuestas MPS de las semanas anteriores. Si no se marca, las cancela.';
            DataClassification = CustomerContent;
        }
        field(52002; "PLN Con Dia"; Boolean)
        {
            Caption = 'Con día';
            ToolTip = 'Especifica si la fecha inicial es el día de fabricación. Si no, el pedido de ensamblado solo está asignado a la semana y no ocupa capacidad de ningún día.';
            DataClassification = CustomerContent;
        }
        field(52003; "PLN Orden Dia"; Integer)
        {
            Caption = 'Orden en el día';
            ToolTip = 'Especifica la posición del pedido de ensamblado entre los de su línea y día.';
            DataClassification = CustomerContent;
            MinValue = 0;
        }
        field(52004; "PLN Origen"; Enum "PLN Origen Fabricacion")
        {
            Caption = 'Origen';
            ToolTip = 'Especifica si la fabricación la ha forzado un usuario o viene del planificador (secuenciación o necesidad del MPS).';
            DataClassification = CustomerContent;
        }
    }

    /// <summary>
    /// Deja fuera los pedidos de ensamblado vencidos (fecha de vencimiento anterior a la fecha
    /// de trabajo). Un embotellado vencido no entra en ningún cálculo del planificador.
    /// </summary>
    procedure PLNFiltrarNoVencidos()
    begin
        SetFilter("Due Date", '>=%1', WorkDate());
    end;

    /// <summary>
    /// Si es un embotellado vencido: no entra en ningún cálculo del planificador.
    /// </summary>
    procedure PLNEsEmbotelladoVencido(): Boolean
    begin
        exit(("Tipo documento" = "Tipo documento"::Embotellado) and ("Due Date" < WorkDate()));
    end;

    /// <summary>
    /// Tipo de documento según el producto: embotellado si es producto propio, elaboración si es granel.
    /// </summary>
    procedure PLNAsignarTipoDocumento()
    var
        Item: Record Item;
    begin
        Item.SetLoadFields("Clase de articulo");
        if not Item.Get("Item No.") then
            exit;
        case Item."Clase de articulo" of
            Item."Clase de articulo"::"Prod. Propio":
                "Tipo documento" := "Tipo documento"::Embotellado;
            Item."Clase de articulo"::Granel:
                "Tipo documento" := "Tipo documento"::Elaboracion;
        end;
    end;
}
