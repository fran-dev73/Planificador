namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;
using System.IO;
using System.Utilities;

/// <summary>
/// Carga la historia de ventas de la previsión por semana ISO: calcula las salidas de AND desde los
/// movimientos de BC (ventas menos devoluciones, sin las ventas a la distribuidora) e importa del
/// Excel de la distribuidora sus salidas y el estado de sus productos.
/// </summary>
codeunit 52006 "PLN Salidas Prevision"
{
    var
        SalidasExcelTok: Label 'Historico de salidas', Locked = true;
        SalidasExcelAliasTok: Label 'HistoricoSalidas', Locked = true;
        EstadoExcelTok: Label 'EstadoProductos', Locked = true;
        ColSemanaTok: Label 'CalendarYearWeek', Locked = true;
        ColProductoTok: Label 'Cod_prod_AND', Locked = true;
        ColSalidasDTTok: Label 'Salidas_DT', Locked = true;
        ColCodANDTok: Label 'CodProdAND', Locked = true;
        ColCodDTTok: Label 'CodProdDT', Locked = true;
        ColEstadoDTTok: Label 'EstadoDT', Locked = true;
        SeleccionarFicheroLbl: Label 'Seleccione el fichero Excel';
        FiltroExcelTok: Label 'Excel (*.xlsx)|*.xlsx', Locked = true;
        HojaNoEncontradaErr: Label 'El fichero no tiene la hoja «%1».', Comment = '%1 = nombre de la hoja';
        ColumnaNoEncontradaErr: Label 'La hoja «%1» no tiene la columna «%2».', Comment = '%1 = hoja, %2 = columna';
        SemanaInvalidaErr: Label 'Fila %1: la semana «%2» no es una semana válida (AAAA-S). No se ha importado nada.', Comment = '%1 = fila, %2 = texto de la semana';
        CantidadInvalidaErr: Label 'Fila %1: la cantidad «%2» no es un número. No se ha importado nada.', Comment = '%1 = fila, %2 = texto';
        ClaveRepetidaErr: Label 'Fila %1: el producto %2 en la semana %3 está repetido. No se ha importado nada.', Comment = '%1 = fila, %2 = producto, %3 = semana';
        SalidasANDMsg: Label 'Salidas AND calculadas: %1 semanas con salida de %2 a %3.', Comment = '%1 = celdas, %2 = semana desde, %3 = semana hasta';
        SalidasDTMsg: Label 'Salidas DT importadas: %1 celdas. Productos desconocidos: %2. Filas sin código: %3. Semanas en curso o futuras omitidas: %4.', Comment = '%1 = celdas, %2 = desconocidos, %3 = sin código, %4 = omitidas';
        EstadoDTMsg: Label 'Estados DT importados: %1 productos. Productos desconocidos: %2.', Comment = '%1 = importados, %2 = desconocidos';

    /// <summary>
    /// Recalcula las salidas de AND desde los movimientos de producto: los años
    /// configurados hacia atrás y el año en curso hasta la semana anterior a la de
    /// hoy. Las ventas al cliente DT no cuentan; los negativos quedan a 0.
    /// </summary>
    procedure CalcularSalidasAND(ShowMessage: Boolean)
    var
        ConfigPrevision: Record "PLN Config. Prevision";
        SalidaSemanal: Record "PLN Salida Semanal";
        SalidasAND: Query "PLN Salidas AND";
        PorCelda: Dictionary of [Text, Decimal];
        Celda: Text;
        Partes: List of [Text];
        Cantidad: Decimal;
        Desde: Date;
        Hasta: Date;
        Clave: Integer;
        Celdas: Integer;
    begin
        if not ConfigPrevision.Get() then
            ConfigPrevision.Init();
        Desde := DWY2Date(1, 1, Date2DWY(WorkDate(), 3) - ConfigPrevision."Años Historico Salidas");
        Hasta := DWY2Date(1, Date2DWY(WorkDate(), 2), Date2DWY(WorkDate(), 3)) - 1;

        SalidasAND.SetRange(Posting_Date, Desde, Hasta);
        if ConfigPrevision."Cliente DT" <> '' then
            SalidasAND.SetFilter(Source_No, '<>%1', ConfigPrevision."Cliente DT");
        SalidasAND.Open();
        while SalidasAND.Read() do
            if SalidasAND.Item_No <> '' then begin
                Celda := SalidasAND.Item_No + '|' + Format(ClaveSemana(SalidasAND.Posting_Date));
                if PorCelda.Get(Celda, Cantidad) then
                    PorCelda.Set(Celda, Cantidad - SalidasAND.Quantity)
                else
                    PorCelda.Add(Celda, -SalidasAND.Quantity);
            end;
        SalidasAND.Close();

        SalidaSemanal.SetRange(Anio, Date2DWY(Desde, 3), Date2DWY(Hasta, 3));
        SalidaSemanal.ModifyAll("Cantidad AND", 0);

        foreach Celda in PorCelda.Keys() do begin
            Cantidad := PorCelda.Get(Celda);
            if Cantidad > 0 then begin
                Partes := Celda.Split('|');
                Evaluate(Clave, Partes.Get(2));
                UpsertSalida(CopyStr(Partes.Get(1), 1, 20), Clave, true, Cantidad);
                Celdas += 1;
            end;
        end;
        DeleteEmptyRows();

        if ShowMessage then
            Message(SalidasANDMsg, Celdas, Desde, Hasta);
    end;

    /// <summary>
    /// Pide el Excel de la distribuidora e importa sus salidas.
    /// </summary>
    procedure ImportarSalidasDTDesdeFichero()
    var
        FicheroInStream: InStream;
        FileName: Text;
    begin
        if not UploadIntoStream(SeleccionarFicheroLbl, '', FiltroExcelTok, FileName, FicheroInStream) then
            exit;
        ImportarSalidasDT(FicheroInStream, true);
    end;

    /// <summary>
    /// Importa la hoja «Historico de salidas»: columnas CalendarYearWeek (AAAA-S),
    /// Cod_prod_AND y Salidas_DT. Cada semana del Excel se suma a la semana ISO de su
    /// primer día. Una semana mal escrita o una fila repetida rechazan el fichero
    /// entero. Reemplaza el DT del rango de semanas del fichero; la semana en curso
    /// y las futuras no se escriben.
    /// </summary>
    procedure ImportarSalidasDT(FicheroInStream: InStream; ShowMessage: Boolean)
    var
        TempExcelBuffer: Record "Excel Buffer" temporary;
        SalidaSemanal: Record "PLN Salida Semanal";
        Item: Record Item;
        PorCelda: Dictionary of [Text, Decimal];
        Leidas: Dictionary of [Text, Boolean];
        Celda: Text;
        Partes: List of [Text];
        SemanaTexto: Text;
        CodProducto: Code[20];
        Cantidad: Decimal;
        Acumulado: Decimal;
        PrimerDia: Date;
        ColSemana: Integer;
        ColProducto: Integer;
        ColCantidad: Integer;
        Fila: Integer;
        UltimaFila: Integer;
        Clave: Integer;
        MinClave: Integer;
        MaxClave: Integer;
        SemanaHoy: Integer;
        Desconocidos: Integer;
        SinCodigo: Integer;
        Omitidas: Integer;
        Celdas: Integer;
    begin
        OpenSheet(TempExcelBuffer, FicheroInStream, SalidasExcelTok, SalidasExcelAliasTok);
        ColSemana := FindColumn(TempExcelBuffer, SalidasExcelTok, ColSemanaTok);
        ColProducto := FindColumn(TempExcelBuffer, SalidasExcelTok, ColProductoTok);
        ColCantidad := FindColumn(TempExcelBuffer, SalidasExcelTok, ColSalidasDTTok);
        UltimaFila := LastRow(TempExcelBuffer);
        SemanaHoy := ClaveSemana(WorkDate());
        MinClave := 0;
        MaxClave := 0;

        for Fila := 2 to UltimaFila do begin
            CodProducto := CopyStr(CellValue(TempExcelBuffer, Fila, ColProducto), 1, MaxStrLen(CodProducto));
            SemanaTexto := CellValue(TempExcelBuffer, Fila, ColSemana);
            if CodProducto = '' then begin
                if SemanaTexto <> '' then
                    SinCodigo += 1;
            end else begin
                if not PrimerDiaSemanaExcel(SemanaTexto, PrimerDia) then
                    Error(SemanaInvalidaErr, Fila, SemanaTexto);
                if Leidas.ContainsKey(CodProducto + '|' + SemanaTexto) then
                    Error(ClaveRepetidaErr, Fila, CodProducto, SemanaTexto);
                Leidas.Add(CodProducto + '|' + SemanaTexto, true);
                Clave := ClaveSemana(PrimerDia);
                Cantidad := ParseDecimal(CellValue(TempExcelBuffer, Fila, ColCantidad), Fila);
                if Cantidad < 0 then
                    Cantidad := 0;
                if (MinClave = 0) or (Clave < MinClave) then
                    MinClave := Clave;
                if Clave > MaxClave then
                    MaxClave := Clave;
                Celda := CodProducto + '|' + Format(Clave);
                if PorCelda.Get(Celda, Acumulado) then
                    PorCelda.Set(Celda, Acumulado + Cantidad)
                else
                    PorCelda.Add(Celda, Cantidad);
            end;
        end;
        if MaxClave >= SemanaHoy then
            MaxClave := ClaveSemana(WorkDate() - 7);

        if MinClave <> 0 then begin
            SalidaSemanal.SetCurrentKey(Anio, Semana);
            SalidaSemanal.SetRange(Anio, MinClave div 100, MaxClave div 100);
            SalidaSemanal.SetFilter("Cantidad DT", '<>0');
            if SalidaSemanal.FindSet(true) then
                repeat
                    Clave := SalidaSemanal.Anio * 100 + SalidaSemanal.Semana;
                    if (Clave >= MinClave) and (Clave <= MaxClave) then begin
                        SalidaSemanal."Cantidad DT" := 0;
                        SalidaSemanal.Modify();
                    end;
                until SalidaSemanal.Next() = 0;
        end;

        Item.SetLoadFields("No.");
        foreach Celda in PorCelda.Keys() do begin
            Partes := Celda.Split('|');
            Evaluate(Clave, Partes.Get(2));
            CodProducto := CopyStr(Partes.Get(1), 1, MaxStrLen(CodProducto));
            if Clave >= SemanaHoy then
                Omitidas += 1
            else
                if not Item.Get(CodProducto) then
                    Desconocidos += 1
                else
                    if PorCelda.Get(Celda) > 0 then begin
                        UpsertSalida(CodProducto, Clave, false, PorCelda.Get(Celda));
                        Celdas += 1;
                    end;
        end;
        DeleteEmptyRows();

        if ShowMessage then
            Message(SalidasDTMsg, Celdas, Desconocidos, SinCodigo, Omitidas);
    end;

    /// <summary>
    /// Pide el Excel de estados de la distribuidora y lo importa.
    /// </summary>
    procedure ImportarEstadoDTDesdeFichero()
    var
        FicheroInStream: InStream;
        FileName: Text;
    begin
        if not UploadIntoStream(SeleccionarFicheroLbl, '', FiltroExcelTok, FileName, FicheroInStream) then
            exit;
        ImportarEstadoDT(FicheroInStream, true);
    end;

    /// <summary>
    /// Importa la hoja «EstadoProductos» (CodProdAND, CodProdDT, EstadoDT). Añade
    /// o actualiza; no borra correspondencias que no vengan en el fichero.
    /// </summary>
    procedure ImportarEstadoDT(FicheroInStream: InStream; ShowMessage: Boolean)
    var
        TempExcelBuffer: Record "Excel Buffer" temporary;
        CorrespondenciaDT: Record "PLN Correspondencia DT";
        Item: Record Item;
        CodProducto: Code[20];
        ColAND: Integer;
        ColDT: Integer;
        ColEstado: Integer;
        Fila: Integer;
        Importados: Integer;
        Desconocidos: Integer;
    begin
        OpenSheet(TempExcelBuffer, FicheroInStream, EstadoExcelTok, EstadoExcelTok);
        ColAND := FindColumn(TempExcelBuffer, EstadoExcelTok, ColCodANDTok);
        ColDT := FindColumn(TempExcelBuffer, EstadoExcelTok, ColCodDTTok);
        ColEstado := FindColumn(TempExcelBuffer, EstadoExcelTok, ColEstadoDTTok);
        Item.SetLoadFields("No.");
        for Fila := 2 to LastRow(TempExcelBuffer) do begin
            CodProducto := CopyStr(CellValue(TempExcelBuffer, Fila, ColAND), 1, MaxStrLen(CodProducto));
            if CodProducto <> '' then
                if not Item.Get(CodProducto) then
                    Desconocidos += 1
                else begin
                    if not CorrespondenciaDT.Get(CodProducto) then begin
                        CorrespondenciaDT.Init();
                        CorrespondenciaDT."No. Producto" := CodProducto;
                        CorrespondenciaDT.Insert();
                    end;
                    CorrespondenciaDT."Cod. Producto DT" := CopyStr(CellValue(TempExcelBuffer, Fila, ColDT), 1, MaxStrLen(CorrespondenciaDT."Cod. Producto DT"));
                    CorrespondenciaDT."Estado DT" := CopyStr(CellValue(TempExcelBuffer, Fila, ColEstado), 1, MaxStrLen(CorrespondenciaDT."Estado DT"));
                    CorrespondenciaDT."Importado El" := CurrentDateTime();
                    CorrespondenciaDT.Modify();
                    Importados += 1;
                end;
        end;
        if ShowMessage then
            Message(EstadoDTMsg, Importados, Desconocidos);
    end;

    local procedure ClaveSemana(Fecha: Date): Integer
    begin
        exit(Date2DWY(Fecha, 3) * 100 + Date2DWY(Fecha, 2));
    end;

    local procedure UpsertSalida(CodProducto: Code[20]; Clave: Integer; EsAND: Boolean; Cantidad: Decimal)
    var
        SalidaSemanal: Record "PLN Salida Semanal";
    begin
        if not SalidaSemanal.Get(CodProducto, Clave div 100, Clave mod 100) then begin
            SalidaSemanal.Init();
            SalidaSemanal."No. Producto" := CodProducto;
            SalidaSemanal.Anio := Clave div 100;
            SalidaSemanal.Semana := Clave mod 100;
            SalidaSemanal.Insert();
        end;
        if EsAND then
            SalidaSemanal."Cantidad AND" := Cantidad
        else
            SalidaSemanal."Cantidad DT" := Cantidad;
        SalidaSemanal.Modify();
    end;

    local procedure DeleteEmptyRows()
    var
        SalidaSemanal: Record "PLN Salida Semanal";
    begin
        SalidaSemanal.SetRange("Cantidad AND", 0);
        SalidaSemanal.SetRange("Cantidad DT", 0);
        if not SalidaSemanal.IsEmpty() then
            SalidaSemanal.DeleteAll();
    end;

    /// <summary>
    /// Primer día de una semana del Excel de la distribuidora (AAAA-S): semanas de
    /// lunes a domingo cortadas por el año civil; la 1 va del 1 de enero al primer
    /// domingo. Cada una cae entera dentro de una semana ISO.
    /// </summary>
    local procedure PrimerDiaSemanaExcel(SemanaTexto: Text; var PrimerDia: Date): Boolean
    var
        Partes: List of [Text];
        Enero1: Date;
        PrimerDomingo: Date;
        Year: Integer;
        Week: Integer;
    begin
        Partes := SemanaTexto.Trim().Split('-');
        if Partes.Count() <> 2 then
            exit(false);
        if StrLen(Partes.Get(1)) <> 4 then
            exit(false);
        if not Evaluate(Year, Partes.Get(1)) then
            exit(false);
        if not Evaluate(Week, Partes.Get(2)) then
            exit(false);
        if (Year < 1900) or (Week < 1) then
            exit(false);
        Enero1 := DMY2Date(1, 1, Year);
        PrimerDomingo := Enero1 + 7 - Date2DWY(Enero1, 1);
        if Week = 1 then
            PrimerDia := Enero1
        else
            PrimerDia := PrimerDomingo + 1 + 7 * (Week - 2);
        exit(PrimerDia <= DMY2Date(31, 12, Year));
    end;

    local procedure ParseDecimal(Valor: Text; Fila: Integer): Decimal
    var
        Cantidad: Decimal;
    begin
        if Valor = '' then
            exit(0);
        if not Evaluate(Cantidad, Valor) then
            if not Evaluate(Cantidad, Valor, 9) then
                Error(CantidadInvalidaErr, Fila, Valor);
        exit(Cantidad);
    end;

    local procedure OpenSheet(var TempExcelBuffer: Record "Excel Buffer" temporary; FicheroInStream: InStream; SheetName: Text; AliasName: Text)
    var
        TempBlob: Codeunit "Temp Blob";
        CopiaOutStream: OutStream;
    begin
        TempBlob.CreateOutStream(CopiaOutStream);
        CopyStream(CopiaOutStream, FicheroInStream);
        if not TryOpenSheet(TempExcelBuffer, TempBlob, SheetName) then
            if (AliasName = SheetName) or not TryOpenSheet(TempExcelBuffer, TempBlob, AliasName) then
                Error(HojaNoEncontradaErr, SheetName);
        TempExcelBuffer.ReadSheet();
    end;

    [TryFunction]
    local procedure TryOpenSheet(var TempExcelBuffer: Record "Excel Buffer" temporary; var TempBlob: Codeunit "Temp Blob"; SheetName: Text)
    var
        HojaInStream: InStream;
    begin
        TempBlob.CreateInStream(HojaInStream);
        TempExcelBuffer.OpenBookStream(HojaInStream, SheetName);
    end;

    local procedure FindColumn(var TempExcelBuffer: Record "Excel Buffer" temporary; SheetName: Text; ColumnName: Text): Integer
    begin
        TempExcelBuffer.Reset();
        TempExcelBuffer.SetRange("Row No.", 1);
        if TempExcelBuffer.FindSet() then
            repeat
                if TempExcelBuffer."Cell Value as Text".Trim().ToLower() = ColumnName.ToLower() then
                    exit(TempExcelBuffer."Column No.");
            until TempExcelBuffer.Next() = 0;
        Error(ColumnaNoEncontradaErr, SheetName, ColumnName);
    end;

    local procedure LastRow(var TempExcelBuffer: Record "Excel Buffer" temporary): Integer
    begin
        TempExcelBuffer.Reset();
        if TempExcelBuffer.FindLast() then
            exit(TempExcelBuffer."Row No.");
    end;

    local procedure CellValue(var TempExcelBuffer: Record "Excel Buffer" temporary; Fila: Integer; Columna: Integer): Text
    begin
        if TempExcelBuffer.Get(Fila, Columna) then
            exit(TempExcelBuffer."Cell Value as Text".Trim());
        exit('');
    end;
}
