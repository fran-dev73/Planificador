namespace ProyectoVictor.MPS;

enum 52001 "PVR Accion Bajo Pedido"
{
    Extensible = true;

    value(0; Automatic)
    {
        Caption = 'Automático';
    }
    value(1; Force)
    {
        Caption = 'Forzar bajo pedido';
    }
    value(2; Exclude)
    {
        Caption = 'Excluir de bajo pedido';
    }
}
