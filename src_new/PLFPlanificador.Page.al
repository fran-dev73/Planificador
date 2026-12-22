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
                    Listo := true;
                end;

                trigger AlCambiarVista(Vista: Text)
                begin
                    VistaActual := Vista;
                    Recargar();
                end;

                trigger AlNavegar(Vista: Text; Fecha: Text)
                begin
                    VistaActual := Vista;
                    FechaActual := VistaComun.LeerFecha(Fecha);
                    if FechaActual = 0D then
                        FechaActual := WorkDate();
                    Recargar();
                end;

                trigger AlAccion(Vista: Text; Accion: Text; Clave: Text)
                var
                    Mensaje: Text;
                begin
                    VistaActual := Vista;
                    case VistaActual of
                        TableroTok:
                            Mensaje := VistaTablero.Accion(Accion, Clave);
                        GranelesTok:
                            Mensaje := VistaGraneles.Accion(Accion, Clave);
                        InsumosTok:
                            Mensaje := VistaInsumos.Accion(Accion, Clave);
                        else
                            Mensaje := VistaPlan.Accion(Accion, Clave);
                    end;
                    Commit();
                    Recargar();
                    if Mensaje <> '' then
                        CurrPage.Planificador.MostrarMensaje(Mensaje, OkTok);
                end;

                trigger AlMover(Clave: Text; Linea: Text; Dia: Text; Posicion: Integer)
                var
                    Avisos: JsonArray;
                begin
                    Avisos := VistaTablero.Mover(Clave, CopyStr(Linea, 1, 20), VistaComun.LeerFecha(Dia), Posicion);
                    Commit();
                    VistaActual := TableroTok;
                    Recargar();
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
        VistaActual: Text;
        FechaActual: Date;
        Listo: Boolean;
        TableroTok: Label 'tablero', Locked = true;
        GranelesTok: Label 'graneles', Locked = true;
        InsumosTok: Label 'insumos', Locked = true;
        PlanTok: Label 'plan', Locked = true;
        OkTok: Label 'ok', Locked = true;

    trigger OnOpenPage()
    begin
        FechaActual := WorkDate();
        VistaActual := PlanTok;
    end;

    local procedure Recargar()
    var
        Datos: JsonObject;
    begin
        if not Listo then
            exit;
        case VistaActual of
            TableroTok:
                Datos := VistaTablero.Construir(FechaActual);
            GranelesTok:
                Datos := VistaGraneles.Construir(FechaActual);
            InsumosTok:
                Datos := VistaInsumos.Construir(FechaActual);
            else begin
                VistaActual := PlanTok;
                Datos := VistaPlan.Construir(FechaActual);
            end;
        end;
        CurrPage.Planificador.Cargar(VistaActual, Datos);
    end;
}
