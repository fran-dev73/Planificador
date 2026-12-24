namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Ventana de progreso de un proceso largo: qué paso está haciendo, barra, cuántos lleva de
/// cuántos, tiempo que lleva y estimación de lo que le queda (por el ritmo de lo ya hecho en el
/// paso). Sin interfaz (cola de proyectos) no hace nada. Se refresca como mucho dos veces por
/// segundo para no frenar el proceso.
/// </summary>
codeunit 53013 "PLF Progreso"
{
    var
        Ventana: Dialog;
        Abierta: Boolean;
        Inicio: DateTime;
        InicioPaso: DateTime;
        UltimaActualizacion: DateTime;
        Total: Integer;
        Hechos: Integer;
        PasoActual: Text;
        // Lo que ha tardado cada paso, para saber dónde se va el tiempo.
        TiemposPasos: TextBuilder;
        VentanaTxt: Label '#1##########################################\\#2##########################################\@3@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@\#4##########################################\#5##########################################', Comment = '#1 = proceso, #2 = paso, @3 = barra de avance, #4 = hechos de total, #5 = tiempo que lleva y que queda';
        HechosTxt: Label '%1 de %2', Comment = '%1 = elementos hechos, %2 = total de elementos';
        TiempoTxt: Label 'Lleva %1. Queda aprox. %2.', Comment = '%1 = tiempo transcurrido, %2 = tiempo estimado que falta';
        TiempoSinEstimarTxt: Label 'Lleva %1. Calculando lo que queda...', Comment = '%1 = tiempo transcurrido';

    /// <summary>
    /// Abre la ventana con el título del proceso.
    /// </summary>
    procedure Abrir(Titulo: Text)
    begin
        if not GuiAllowed() then
            exit;
        Ventana.Open(VentanaTxt);
        Abierta := true;
        Inicio := CurrentDateTime();
        Ventana.Update(1, Titulo);
    end;

    /// <summary>
    /// Empieza un paso: su texto y cuántos elementos tiene (0 si no se sabe; entonces solo se ve
    /// el tiempo que lleva).
    /// </summary>
    procedure Paso(Texto: Text; TotalPaso: Integer)
    begin
        if not Abierta then
            exit;
        AnotarPaso();
        PasoActual := Texto;
        Total := TotalPaso;
        Hechos := 0;
        InicioPaso := CurrentDateTime();
        Ventana.Update(2, Texto);
        Mostrar();
    end;

    /// <summary>
    /// Cuenta un elemento hecho del paso.
    /// </summary>
    procedure Avanzar()
    begin
        if not Abierta then
            exit;
        Hechos += 1;
        if Hechos > Total then
            Total := Hechos;
        if (CurrentDateTime() - UltimaActualizacion < 1000) and (Hechos < Total) then
            exit;
        Mostrar();
    end;

    procedure Cerrar()
    begin
        if not Abierta then
            exit;
        AnotarPaso();
        Ventana.Close();
        Abierta := false;
    end;

    /// <summary>
    /// Lo que ha tardado cada paso desde que se abrió la ventana.
    /// </summary>
    procedure Tiempos(): Text
    begin
        exit(TiemposPasos.ToText());
    end;

    local procedure AnotarPaso()
    var
        TiempoPasoTxt: Label '%1: %2. ', Comment = '%1 = paso, %2 = tiempo que ha tardado';
    begin
        if PasoActual <> '' then
            TiemposPasos.Append(StrSubstNo(TiempoPasoTxt, PasoActual, Round(CurrentDateTime() - InicioPaso, 100)));
        PasoActual := '';
    end;

    local procedure Mostrar()
    var
        Transcurrido: Duration;
        Queda: Duration;
    begin
        UltimaActualizacion := CurrentDateTime();
        Transcurrido := Round(UltimaActualizacion - Inicio, 1000);
        if (Total <= 0) or (Hechos = 0) then begin
            Ventana.Update(3, 0);
            Ventana.Update(4, '');
            Ventana.Update(5, StrSubstNo(TiempoSinEstimarTxt, Transcurrido));
            exit;
        end;
        Queda := Round((UltimaActualizacion - InicioPaso) / Hechos * (Total - Hechos), 1000);
        Ventana.Update(3, Round(Hechos / Total * 10000, 1));
        Ventana.Update(4, StrSubstNo(HechosTxt, Hechos, Total));
        Ventana.Update(5, StrSubstNo(TiempoTxt, Transcurrido, Queda));
    end;
}
