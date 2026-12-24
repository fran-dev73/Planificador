namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Planificador de fábrica: la pantalla entera es el control en JavaScript. La página solo pasa
/// cada evento a la vista que toca y le devuelve los datos.
/// </summary>
page 53005 "PLF Planificador"
{
    Caption = 'Planificador de fábrica';
    PageType = UserControlHost;
    ApplicationArea = All;
    UsageCategory = Tasks;

    layout
    {
        area(Content)
        {
            usercontrol(Planificador; "PLF Planificador")
            {
                trigger AlListo()
                begin
                    // Al abrir no se carga nada: se espera a que se elija una pestaña. Si la pantalla
                    // se vuelve a montar (por ejemplo, al cerrar una ventana encima), se le devuelve lo
                    // último que tenía, sin recalcular.
                    Listo := true;
                    if HayVista then
                        Recargar(false);
                end;

                trigger AlCambiarVista(Vista: Text)
                begin
                    VistaActual := VistaComun.LeerVista(Vista);
                    HayVista := true;
                    Recargar(false);
                end;

                trigger AlNavegar(Vista: Text; Fecha: Text)
                begin
                    VistaActual := VistaComun.LeerVista(Vista);
                    FechaActual := VistaComun.LeerFecha(Fecha);
                    if FechaActual = 0D then
                        FechaActual := WorkDate();
                    HayVista := true;
                    Recargar(false);
                end;

                trigger AlAccion(Vista: Text; Accion: Text; Clave: Text)
                var
                    AccionVista: Enum "PLF Accion Vista";
                    Mensaje: Text;
                begin
                    VistaActual := VistaComun.LeerVista(Vista);
                    AccionVista := VistaComun.LeerAccion(Accion);
                    // Lo que cambia datos (en cualquier pestaña, también Actualizar) hace que el tablero
                    // vuelva a leer BC, ya antes de la acción: generar usa los datos de este momento.
                    if not VistaComun.SoloConsulta(AccionVista) then
                        VistaTablero.Invalidar();
                    case VistaActual of
                        VistaActual::Tablero, VistaActual::Elaboraciones:
                            Mensaje := VistaTablero.Accion(AccionVista, Clave);
                        VistaActual::Graneles:
                            Mensaje := VistaGraneles.Accion(AccionVista, Clave);
                        VistaActual::Insumos:
                            Mensaje := VistaInsumos.Accion(AccionVista, Clave);
                        else
                            Mensaje := VistaPlan.Accion(AccionVista, Clave);
                    end;
                    // Consultar (por qué, detalle, abrir) no cambia nada: no se vuelve a montar la pestaña.
                    if VistaComun.SoloConsulta(AccionVista) then begin
                        CurrPage.Planificador.MostrarMensaje(Mensaje, VistaComun.Identificador(Enum::"PLF Tipo Mensaje"::Info));
                        exit;
                    end;
                    Commit();
                    // Lo hecho en otra pestaña puede cambiar el material: Insumos se recalcula al volver.
                    if VistaActual <> VistaActual::Insumos then
                        VistaInsumos.Invalidar();
                    Recargar(true);
                    if Mensaje <> '' then
                        CurrPage.Planificador.MostrarMensaje(Mensaje, VistaComun.Identificador(Enum::"PLF Tipo Mensaje"::Ok));
                end;

                trigger AlMover(Clave: Text; Linea: Text; Dia: Text; Posicion: Integer)
                var
                    Avisos: JsonArray;
                begin
                    Avisos := VistaTablero.Mover(Clave, CopyStr(Linea, 1, 20), VistaComun.LeerFecha(Dia), Posicion);
                    Commit();
                    VistaInsumos.Invalidar();
                    VistaActual := VistaActual::Tablero;
                    Recargar(true);
                    CurrPage.Planificador.MostrarAvisos(Avisos);
                end;
            }
        }
    }

    var
        VistaComun: Codeunit "PLF Vista Comun";
        VistaPlan: Codeunit "PLF Vista Plan";
        VistaTablero: Codeunit "PLF Vista Tablero";
        VistaGraneles: Codeunit "PLF Vista Graneles";
        VistaInsumos: Codeunit "PLF Vista Insumos";
        VistaActual: Enum "PLF Vista";
        FechaActual: Date;
        Listo: Boolean;
        HayVista: Boolean;
        // Lo último que se ha montado de cada pestaña y semana: volver a ella no recalcula. Se
        // vacía al cambiar algo (acciones que no son de consulta y mover).
        DatosMontados: Dictionary of [Text, JsonObject];

    trigger OnOpenPage()
    begin
        FechaActual := WorkDate();
        VistaActual := VistaActual::Plan;
    end;

    local procedure OlvidarTablero()
    var
        Clave: Text;
    begin
        foreach Clave in DatosMontados.Keys() do
            if Clave.StartsWith(VistaComun.Identificador(VistaActual::Tablero) + '|') or Clave.StartsWith(VistaComun.Identificador(VistaActual::Elaboraciones) + '|') then
                DatosMontados.Remove(Clave);
    end;

    local procedure Recargar(Recalcular: Boolean)
    var
        Datos: JsonObject;
        Clave: Text;
    begin
        if not Listo then
            exit;
        if Recalcular then
            Clear(DatosMontados);
        Clave := VistaComun.Identificador(VistaActual) + '|' + Format(FechaActual, 0, 9);
        if not DatosMontados.Get(Clave, Datos) then begin
            case VistaActual of
                VistaActual::Tablero:
                    Datos := VistaTablero.Construir(FechaActual);
                VistaActual::Elaboraciones:
                    Datos := VistaTablero.ConstruirElaboraciones(FechaActual);
                VistaActual::Graneles:
                    Datos := VistaGraneles.Construir(FechaActual);
                VistaActual::Insumos:
                    Datos := VistaInsumos.Construir(FechaActual);
                else
                    Datos := VistaPlan.Construir(FechaActual);
            end;
            // Al abrir una semana, lo que no cabe en ella pasa a otras: las ya montadas no valen.
            if VistaTablero.HaCambiadoPropuesta() then
                OlvidarTablero();
            DatosMontados.Set(Clave, Datos);
        end;
        CurrPage.Planificador.Cargar(VistaComun.Identificador(VistaActual), Datos);
    end;
}
