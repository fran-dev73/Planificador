namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Planificador de fábrica entero en JavaScript: pestañas Plan, Tablero, Graneles e Insumos, barra
/// de periodo y de acciones, avisos y mensajes. BC solo da los datos y hace los cambios.
/// </summary>
controladdin "PLF Planificador"
{
    Scripts = 'src_new/controladdin/nucleo.js',
        'src_new/controladdin/plan.js',
        'src_new/controladdin/tablero.js',
        'src_new/controladdin/elaboraciones.js',
        'src_new/controladdin/graneles.js',
        'src_new/controladdin/insumos.js';
    StartupScript = 'src_new/controladdin/inicio.js';
    StyleSheets = 'src_new/controladdin/planificador.css';
    RequestedHeight = 720;
    MinimumHeight = 400;
    VerticalStretch = true;
    VerticalShrink = true;
    HorizontalStretch = true;
    HorizontalShrink = true;

    /// <summary>
    /// El control está listo para recibir datos.
    /// </summary>
    event AlListo();

    /// <summary>
    /// Se ha elegido otra pestaña: plan, tablero, graneles o insumos.
    /// </summary>
    event AlCambiarVista(Vista: Text);

    /// <summary>
    /// Se pide ver el periodo de la fecha (aaaa-mm-dd) en la vista. Vacía: el de hoy.
    /// </summary>
    event AlNavegar(Vista: Text; Fecha: Text);

    /// <summary>
    /// Se ha pulsado una acción de la vista, con la clave del elemento elegido (vacía si no hay).
    /// </summary>
    event AlAccion(Vista: Text; Accion: Text; Clave: Text);

    /// <summary>
    /// Se ha soltado una fabricación del tablero en una línea, un día (vacío: quitar el día) y una
    /// posición dentro de la celda.
    /// </summary>
    event AlMover(Clave: Text; Linea: Text; Dia: Text; Posicion: Integer);

    /// <summary>
    /// Dibuja la vista con sus datos.
    /// </summary>
    procedure Cargar(Vista: Text; Datos: JsonObject);

    /// <summary>
    /// Muestra los avisos del último cambio: cada uno {linea, dia, texto}.
    /// </summary>
    procedure MostrarAvisos(Avisos: JsonArray);

    /// <summary>
    /// Muestra un mensaje en la barra: tipo ok, info o error.
    /// </summary>
    procedure MostrarMensaje(Texto: Text; Tipo: Text);
}
