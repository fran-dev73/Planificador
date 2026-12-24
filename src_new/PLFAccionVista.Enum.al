namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Acción de una pestaña del planificador. En la pantalla se identifica con su nombre en minúsculas (PLF Vista Comun).
/// </summary>
enum 53009 "PLF Accion Vista"
{
    Extensible = false;

    value(0; Recalcular)
    {
        Caption = 'Recalcular plan';
    }

    value(1; RecalcularPrevision)
    {
        Caption = 'Recalcular previsión';
    }

    value(2; CancelarSemana)
    {
        Caption = 'Cancelar o recuperar semana';
    }

    value(3; PorQue)
    {
        Caption = 'Por qué esta cantidad';
    }

    value(4; AbrirPedidos)
    {
        Caption = 'Pedidos de ensamblado';
    }

    value(5; Generar)
    {
        Caption = 'Generar propuesta';
    }

    value(6; CrearPedidos)
    {
        Caption = 'Crear pedidos de ensamblado';
    }

    value(7; Actualizar)
    {
        Caption = 'Actualizar';
    }

    value(8; Abrir)
    {
        Caption = 'Abrir';
    }

    value(9; DetalleMaterial)
    {
        Caption = 'Material';
    }

    value(10; CrearElaboraciones)
    {
        Caption = 'Crear elaboraciones';
    }

    value(11; Detalle)
    {
        Caption = 'Quién lo consume';
    }

    value(12; AbrirCompras)
    {
        Caption = 'Compras pendientes';
    }

    value(13; ProponerCompras)
    {
        Caption = 'Proponer compras';
    }

    value(14; SinColocar)
    {
        Caption = 'Detalle sin colocar';
    }

    value(15; PendientePlan)
    {
        Caption = 'Lo pendiente del plan';
    }
}
