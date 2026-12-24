namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Utilities;
using System.IO;
using System.Utilities;

/// <summary>
/// Lectura de ficheros subidos por el usuario: pide el fichero una vez; si es Excel da sus hojas, lee
/// cada hoja en un Excel Buffer y busca columnas y valores; si no, lo da como texto. La usan todas
/// las importaciones.
/// </summary>
codeunit 53011 "PLF Lector Excel"
{
    var
        Fichero: Codeunit "Temp Blob";
        NombreFicheroPedido: Text;
        FiltroExcelTok: Label 'Excel (*.xlsx)|*.xlsx', Locked = true;
        ExtensionExcelTok: Label '.xlsx', Locked = true;
        HojaNoEncontradaErr: Label 'El fichero no tiene la hoja «%1».', Comment = '%1 = nombre de la hoja';
        ColumnaNoEncontradaErr: Label 'La hoja «%1» no tiene la columna «%2».', Comment = '%1 = hoja, %2 = columna';
        NumeroInvalidoErr: Label 'Hoja «%1», fila %2: «%3» no es un número. No se ha importado nada.', Comment = '%1 = hoja, %2 = fila, %3 = texto de la celda';

    /// <summary>
    /// Pide el fichero Excel y lo guarda para leer sus hojas. Falso si se cancela.
    /// </summary>
    procedure PedirFichero(Titulo: Text): Boolean
    begin
        exit(PedirFichero(Titulo, FiltroExcelTok));
    end;

    /// <summary>
    /// Pide un fichero con el filtro dado (p. ej. Excel o JSON) y lo guarda. Falso si se cancela.
    /// </summary>
    procedure PedirFichero(Titulo: Text; Filtro: Text): Boolean
    var
        FicheroEntrada: InStream;
        CopiaSalida: OutStream;
    begin
        if not UploadIntoStream(Titulo, '', Filtro, NombreFicheroPedido, FicheroEntrada) then
            exit(false);
        Clear(Fichero);
        Fichero.CreateOutStream(CopiaSalida);
        CopyStream(CopiaSalida, FicheroEntrada);
        exit(true);
    end;

    /// <summary>
    /// Si el fichero pedido es un Excel (.xlsx).
    /// </summary>
    procedure EsExcel(): Boolean
    begin
        exit(NombreFicheroPedido.ToLower().EndsWith(ExtensionExcelTok));
    end;

    /// <summary>
    /// El fichero pedido como texto UTF-8 (para los que no son Excel, como un JSON).
    /// </summary>
    procedure TextoFichero() Texto: Text
    var
        Entrada: InStream;
    begin
        Fichero.CreateInStream(Entrada, TextEncoding::UTF8);
        Entrada.Read(Texto);
    end;

    /// <summary>
    /// Pide el fichero y lee la hoja (o la de su otro nombre). Falso si se cancela.
    /// </summary>
    procedure AbrirHoja(var TempExcel: Record "Excel Buffer" temporary; Titulo: Text; NombreHoja: Text; OtroNombre: Text): Boolean
    begin
        if not PedirFichero(Titulo) then
            exit(false);
        if not LeerHoja(TempExcel, NombreHoja) then
            if (OtroNombre = NombreHoja) or not LeerHoja(TempExcel, OtroNombre) then
                Error(HojaNoEncontradaErr, NombreHoja);
        exit(true);
    end;

    /// <summary>
    /// Nombres de las hojas del fichero pedido, en su orden.
    /// </summary>
    procedure Hojas() Nombres: List of [Text]
    var
        TempExcel: Record "Excel Buffer" temporary;
        TempNombreHoja: Record "Name/Value Buffer" temporary;
        HojaEntrada: InStream;
    begin
        Fichero.CreateInStream(HojaEntrada);
        TempExcel.GetSheetsNameListFromStream(HojaEntrada, TempNombreHoja);
        if TempNombreHoja.FindSet() then
            repeat
                Nombres.Add(TempNombreHoja.Value);
            until TempNombreHoja.Next() = 0;
    end;

    /// <summary>
    /// Lee una hoja del fichero pedido en TempExcel (que vacía antes). Falso si no existe.
    /// </summary>
    procedure LeerHoja(var TempExcel: Record "Excel Buffer" temporary; NombreHoja: Text): Boolean
    begin
        TempExcel.Reset();
        TempExcel.DeleteAll();
        if not IntentarAbrirHoja(TempExcel, NombreHoja) then
            exit(false);
        TempExcel.ReadSheet();
        exit(true);
    end;

    [TryFunction]
    local procedure IntentarAbrirHoja(var TempExcel: Record "Excel Buffer" temporary; NombreHoja: Text)
    var
        HojaEntrada: InStream;
    begin
        Fichero.CreateInStream(HojaEntrada);
        TempExcel.OpenBookStream(HojaEntrada, NombreHoja);
    end;

    /// <summary>
    /// Columna cuya cabecera (en la fila dada) es el nombre, sin distinguir mayúsculas. Error si no está.
    /// </summary>
    procedure BuscarColumna(var TempExcel: Record "Excel Buffer" temporary; NombreHoja: Text; FilaCabecera: Integer; NombreColumna: Text): Integer
    begin
        TempExcel.Reset();
        TempExcel.SetRange("Row No.", FilaCabecera);
        if TempExcel.FindSet() then
            repeat
                if TempExcel."Cell Value as Text".Trim().ToLower() = NombreColumna.ToLower() then begin
                    TempExcel.Reset();
                    exit(TempExcel."Column No.");
                end;
            until TempExcel.Next() = 0;
        Error(ColumnaNoEncontradaErr, NombreHoja, NombreColumna);
    end;

    procedure UltimaFila(var TempExcel: Record "Excel Buffer" temporary): Integer
    begin
        TempExcel.Reset();
        if TempExcel.FindLast() then
            exit(TempExcel."Row No.");
    end;

    procedure ValorCelda(var TempExcel: Record "Excel Buffer" temporary; Fila: Integer; Columna: Integer): Text
    begin
        if TempExcel.Get(Fila, Columna) then
            exit(TempExcel."Cell Value as Text".Trim());
        exit('');
    end;

    /// <summary>
    /// Número de una celda: con punto decimal (como lo guarda Excel) o en formato español. Vacía: 0.
    /// Error con la hoja y la fila si no es un número.
    /// </summary>
    procedure ValorDecimal(var TempExcel: Record "Excel Buffer" temporary; NombreHoja: Text; Fila: Integer; Columna: Integer): Decimal
    var
        Valor: Text;
        Numero: Decimal;
    begin
        Valor := ValorCelda(TempExcel, Fila, Columna);
        if Valor = '' then
            exit(0);
        if not Evaluate(Numero, Valor, 9) then
            if not Evaluate(Numero, Valor) then
                Error(NumeroInvalidoErr, NombreHoja, Fila, Valor);
        exit(Numero);
    end;
}
