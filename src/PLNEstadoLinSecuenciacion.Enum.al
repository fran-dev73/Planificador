namespace ProyectoVictor.MPS;

enum 52002 "PVR Estado Lin. Secuenciacion"
{
    Extensible = true;

    value(0; Placed)
    {
        Caption = 'Colocada';
    }
    value(1; "No Compatible Line")
    {
        Caption = 'Formato sin línea';
    }
    value(2; "No Speed")
    {
        Caption = 'Formato sin velocidad';
    }
    value(3; "No Capacity")
    {
        Caption = 'Sin hueco con capacidad';
    }
}
