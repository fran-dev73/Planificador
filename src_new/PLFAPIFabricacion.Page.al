namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// API de solo lectura: Propuesta de secuenciación guardada, también lo que no se ha colocado.
/// </summary>
page 53057 "PLF API Fabricacion"
{
    Caption = 'Propuesta de secuenciación';
    EntityCaption = 'Propuesta de secuenciación';
    EntitySetCaption = 'Propuesta de secuenciación';
    AboutText = 'Propuesta de secuenciación guardada, también lo que no se ha colocado.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'fabricacion';
    EntitySetName = 'fabricaciones';
    SourceTable = "PLF Fabricacion";
    ODataKeyFields = SystemId;
    DataAccessIntent = ReadOnly;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Registros)
            {
                field(id; Rec.SystemId) { Caption = 'Id'; }
                field(noMov; Rec."No. Mov.") { }
                field(tipo; Rec.Tipo) { }
                field(origen; Rec.Origen) { }
                field(noDocumento; Rec."No. Documento") { }
                field(esElaboracion; Rec."Es Elaboracion") { }
                field(noProducto; Rec."No. Producto") { }
                field(cantidadBase; Rec."Cantidad Base") { }
                field(lunes; Rec.Lunes) { }
                field(codFormato; Rec."Cod. Formato") { }
                field(granel; Rec.Granel) { }
                field(linea; Rec.Linea) { }
                field(dia; Rec.Dia) { }
                field(ordenDia; Rec."Orden Dia") { }
                field(minutos; Rec.Minutos) { }
                field(estado; Rec.Estado) { }
                field(puntuacion; Rec.Puntuacion) { }
                field(faltaPedidoVenta; Rec."Falta Pedido Venta") { }
                field(fechaLimitePedido; Rec."Fecha Limite Pedido") { }
                field(deficit; Rec.Deficit) { }
                field(semanasJuntas; Rec."Semanas Juntas") { }
                field(hastaLunes; Rec."Hasta Lunes") { }
                field(colocadaAMano; Rec."Colocada a Mano") { }
                field(fecha; Rec.Fecha) { }
                field(ordenCola; Rec."Orden Cola") { }
                field(estadoMaterial; Rec."Estado Material") { }
                field(motivoSinColocar; Rec."Motivo Sin Colocar") { }
                field(detalleMotivo; Rec."Detalle Motivo") { }
                field(lineaFormato; Rec."Linea Formato") { }
                field(botellasHora; Rec."Botellas Hora") { }
                field(minutosMejorDia; Rec."Minutos Mejor Dia") { }
                field(minutosLibres; Rec."Minutos Libres") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
