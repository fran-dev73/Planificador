namespace AntonioNadal.Planificador;

/// <summary>
/// Parte visual (JavaScript) del tablero de fabricación: dibuja líneas × días y permite arrastrar y
/// soltar.
/// </summary>
controladdin "PLN Tablero Fabricacion"
{
    Scripts = 'src/controladdin/tablero.js';
    StartupScript = 'src/controladdin/inicio.js';
    StyleSheets = 'src/controladdin/tablero.css';
    RequestedHeight = 720;
    MinimumHeight = 400;
    VerticalStretch = true;
    VerticalShrink = true;
    HorizontalStretch = true;
    HorizontalShrink = true;

    /// <summary>
    /// El control está listo para recibir datos.
    /// </summary>
    event OnReady();

    /// <summary>
    /// Se ha soltado una fabricación en una línea y día, en la posición Index de la celda.
    /// </summary>
    event OnMove(CardKey: Text; LineNo: Text; DayText: Text; Index: Integer);

    /// <summary>
    /// Se ha pedido abrir el documento de una fabricación.
    /// </summary>
    event OnOpenCard(CardKey: Text);

    /// <summary>
    /// Se ha pedido el detalle de material de una fabricación.
    /// </summary>
    event OnOpenMaterial(CardKey: Text);

    /// <summary>
    /// Dibuja el tablero con los datos de la semana.
    /// </summary>
    procedure LoadBoard(Data: JsonObject);

    /// <summary>
    /// Muestra los avisos del último movimiento.
    /// </summary>
    procedure ShowWarnings(Warnings: JsonArray);
}
