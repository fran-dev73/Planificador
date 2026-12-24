namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Por qué una fabricación de la semana no está en ninguna celda del tablero.
/// </summary>
enum 53012 "PLF Motivo Sin Colocar"
{
    Extensible = false;

    value(0; Ninguno)
    {
        Caption = ' ';
    }
    value(1; FormatoSinLinea)
    {
        Caption = 'Formato sin línea';
    }
    value(2; LineaNoValida)
    {
        Caption = 'Línea del formato no válida';
    }
    value(3; PedidoOtraLinea)
    {
        Caption = 'Pedido con una línea que no es de embotellado';
    }
    value(4; SinVelocidad)
    {
        Caption = 'Formato sin velocidad';
    }
    value(5; SinMinutos)
    {
        Caption = 'Sin minutos de línea esta semana';
    }
    value(6; NoCabeEnUnDia)
    {
        Caption = 'No cabe en un día';
    }
    value(7; SinHueco)
    {
        Caption = 'Sin hueco esta semana';
    }
    value(8; Otro)
    {
        Caption = 'Otro';
    }
    value(9; CabeAhora)
    {
        Caption = 'Ahora cabe';
    }
}
