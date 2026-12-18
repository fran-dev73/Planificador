namespace AntonioNadal.Planificador;

/// <summary>
/// Clasificación de la demanda de cada referencia (patrón y clase ABCDE). Aquí se fija a mano el
/// método o la cuota DT de una referencia.
/// </summary>
page 52010 "PLN Clasificaciones Demanda"
{
    Caption = 'Clasificación de la demanda';
    PageType = List;
    SourceTable = "PLN Clasificacion Demanda";
    ApplicationArea = All;
    UsageCategory = Lists;
    InsertAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("No. Producto"; Rec."No. Producto") { }
                field("Descripcion Producto"; Rec."Descripcion Producto") { }
                field("Metodo Fijado"; Rec."Metodo Fijado") { }
                field("Cuota DT Fijada"; Rec."Cuota DT Fijada") { }
                field("Cuota DT Fija"; Rec."Cuota DT Fija") { }
                field("Clase Calculada"; Rec."Clase Calculada") { }
                field("Clase Anterior"; Rec."Clase Anterior") { }
                field("Degradada"; Rec."Degradada") { }
                field("Sin Coste"; Rec."Sin Coste") { }
                field("Patron Anual"; Rec."Patron Anual") { }
                field("Patron Alta"; Rec."Patron Alta") { }
                field("Patron Baja"; Rec."Patron Baja") { }
                field("Aviso Declive"; Rec."Aviso Declive") { }
                field("Volumen Anual"; Rec."Volumen Anual") { }
                field("Valor Anual"; Rec."Valor Anual") { }
                field("Frecuencia"; Rec."Frecuencia") { }
                field("CV Anual"; Rec."CV Anual") { }
                field("Semanas Con Venta"; Rec."Semanas Con Venta") { }
                field("Semanas Sin Venta"; Rec."Semanas Sin Venta") { }
                field("Arranque Anio"; Rec."Arranque Anio") { }
                field("Arranque Semana"; Rec."Arranque Semana") { }
                field("Ciclos Existencia"; Rec."Ciclos Existencia") { }
                field("Nivel Base"; Rec."Nivel Base") { }
                field("Factor Nivel"; Rec."Factor Nivel") { }
                field("Factor Origen"; Rec."Factor Origen") { }
                field("Perfil Origen"; Rec."Perfil Origen") { }
                field("Cuota DT"; Rec."Cuota DT") { }
                field("Cuota DT Origen"; Rec."Cuota DT Origen") { }
                field("Cuota DT Contraste"; Rec."Cuota DT Contraste") { }
                field("Aviso Cuota DT"; Rec."Aviso Cuota DT") { }
                field("DT Venta Sin Alta"; Rec."DT Venta Sin Alta") { }
                field("Es Nueva"; Rec."Es Nueva") { }
                field("Graduacion Anio"; Rec."Graduacion Anio") { }
                field("Graduacion Semana"; Rec."Graduacion Semana") { }
                field("Aviso Graduacion"; Rec."Aviso Graduacion") { }
                field("Estado Manual"; Rec."Estado Manual") { }
                field("Metodo Efectivo"; Rec."Metodo Efectivo") { }
                field("Calculada El"; Rec."Calculada El") { }
            }
        }
    }
}
