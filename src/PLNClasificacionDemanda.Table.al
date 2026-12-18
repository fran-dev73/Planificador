namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Clasificación de cada referencia que calcula la previsión: patrón de demanda y clase ABCDE. Aquí
/// el planificador puede fijar a mano el método (espejo o motor) o la cuota DT de una referencia.
/// </summary>
table 52010 "PLN Clasificacion Demanda"
{
    Caption = 'Clasificación de la demanda';
    DataClassification = CustomerContent;
    LookupPageId = "PLN Clasificaciones Demanda";
    DrillDownPageId = "PLN Clasificaciones Demanda";

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto.';
            TableRelation = Item;
        }
        field(5; "Metodo Fijado"; Enum "PLN Metodo Prevision")
        {
            Caption = 'Método fijado';
            ToolTip = 'Especifica el método que el planificador fija para esta referencia. En blanco se usa el método por defecto de la configuración.';
        }
        field(6; "Cuota DT Fijada"; Boolean)
        {
            Caption = 'Cuota DT fijada';
            ToolTip = 'Especifica si la parte de DT de esta referencia la fija el planificador en vez de medirse en el histórico.';
        }
        field(7; "Cuota DT Fija"; Decimal)
        {
            Caption = 'Cuota DT fija';
            ToolTip = 'Especifica la parte de DT que fija el planificador, de 0 a 1.';
            DecimalPlaces = 0 : 6;
            MinValue = 0;
            MaxValue = 1;
        }
        field(10; "Clase Calculada"; Enum "PLN Clase Demanda")
        {
            Caption = 'Clase';
            ToolTip = 'Especifica la clase ABCDE: A, B y C por valor (o volumen si no hay coste) acumulado; D el resto; E sin venta en los meses configurados.';
            Editable = false;
        }
        field(11; "Clase Anterior"; Enum "PLN Clase Demanda")
        {
            Caption = 'Clase anterior';
            ToolTip = 'Especifica la clase del cálculo anterior.';
            Editable = false;
        }
        field(12; Degradada; Boolean)
        {
            Caption = 'Degradada';
            ToolTip = 'Especifica si la clase ha bajado un escalón por ser intermitente con mucha variación.';
            Editable = false;
        }
        field(13; "Sin Coste"; Boolean)
        {
            Caption = 'Sin coste';
            ToolTip = 'Especifica si la referencia no tiene coste y se ha clasificado por volumen.';
            Editable = false;
        }
        field(20; "Patron Anual"; Enum "PLN Patron Demanda")
        {
            Caption = 'Patrón anual';
            ToolTip = 'Especifica el patrón de demanda de la serie entera.';
            Editable = false;
        }
        field(21; "Patron Alta"; Enum "PLN Patron Demanda")
        {
            Caption = 'Patrón temporada alta';
            ToolTip = 'Especifica el patrón de demanda en las semanas de temporada alta.';
            Editable = false;
        }
        field(22; "Patron Baja"; Enum "PLN Patron Demanda")
        {
            Caption = 'Patrón temporada baja';
            ToolTip = 'Especifica el patrón de demanda en las semanas de temporada baja.';
            Editable = false;
        }
        field(23; "Aviso Declive"; Boolean)
        {
            Caption = 'En declive';
            ToolTip = 'Especifica si la referencia cae en los dos ratios interanuales.';
            Editable = false;
        }
        field(30; "Volumen Anual"; Decimal)
        {
            Caption = 'Volumen anual';
            ToolTip = 'Especifica las unidades del último año móvil.';
            DecimalPlaces = 0 : 2;
            Editable = false;
        }
        field(31; "Valor Anual"; Decimal)
        {
            Caption = 'Valor anual';
            ToolTip = 'Especifica el volumen anual por el coste del producto.';
            DecimalPlaces = 0 : 2;
            Editable = false;
        }
        field(32; Frecuencia; Decimal)
        {
            Caption = 'Frecuencia';
            ToolTip = 'Especifica la parte de semanas con venta.';
            DecimalPlaces = 0 : 4;
            Editable = false;
        }
        field(33; "CV Anual"; Decimal)
        {
            Caption = 'Coeficiente de variación';
            ToolTip = 'Especifica el coeficiente de variación de la serie semanal.';
            DecimalPlaces = 0 : 2;
            Editable = false;
        }
        field(34; "Semanas Con Venta"; Integer)
        {
            Caption = 'Semanas con venta';
            ToolTip = 'Especifica cuántas semanas de la serie tienen venta.';
            Editable = false;
        }
        field(35; "Semanas Sin Venta"; Integer)
        {
            Caption = 'Semanas desde la última venta';
            ToolTip = 'Especifica cuántas semanas han pasado desde la última venta. Con -1 no hay ninguna.';
            Editable = false;
        }
        field(40; "Arranque Anio"; Integer)
        {
            Caption = 'Año de arranque';
            ToolTip = 'Especifica el año de la primera salida de la referencia.';
            Editable = false;
        }
        field(41; "Arranque Semana"; Integer)
        {
            Caption = 'Semana de arranque';
            ToolTip = 'Especifica la semana ISO de la primera salida de la referencia.';
            Editable = false;
        }
        field(42; "Ciclos Existencia"; Integer)
        {
            Caption = 'Años completos de vida';
            ToolTip = 'Especifica cuántos años completos ha vivido la referencia desde su arranque.';
            Editable = false;
        }
        field(43; "Nivel Base"; Decimal)
        {
            Caption = 'Nivel base';
            ToolTip = 'Especifica el nivel anual del que parte el motor.';
            DecimalPlaces = 0 : 2;
            Editable = false;
        }
        field(44; "Factor Nivel"; Decimal)
        {
            Caption = 'Factor de nivel';
            ToolTip = 'Especifica el factor de tendencia que aplica el motor.';
            DecimalPlaces = 0 : 4;
            Editable = false;
        }
        field(45; "Factor Origen"; Text[30])
        {
            Caption = 'Origen del factor';
            ToolTip = 'Especifica de dónde sale el factor de nivel: tendencia, sin ratios, arranque corto o ancla móvil.';
            Editable = false;
        }
        field(46; "Perfil Origen"; Text[30])
        {
            Caption = 'Origen del perfil';
            ToolTip = 'Especifica si el perfil semanal es propio o plano.';
            Editable = false;
        }
        field(50; "Cuota DT"; Decimal)
        {
            Caption = 'Cuota DT';
            ToolTip = 'Especifica la parte de DT con que se reparte la base del motor.';
            DecimalPlaces = 0 : 6;
            Editable = false;
        }
        field(51; "Cuota DT Origen"; Enum "PLN Origen Cuota DT")
        {
            Caption = 'Origen de la cuota DT';
            ToolTip = 'Especifica de dónde sale la cuota DT.';
            Editable = false;
        }
        field(52; "Cuota DT Contraste"; Decimal)
        {
            Caption = 'Cuota DT de contraste';
            ToolTip = 'Especifica la cuota DT en la otra ventana, con la que se compara.';
            DecimalPlaces = 0 : 6;
            Editable = false;
        }
        field(53; "Aviso Cuota DT"; Boolean)
        {
            Caption = 'Aviso cuota DT';
            ToolTip = 'Especifica si la cuota DT se ha movido más de los puntos configurados entre las dos ventanas.';
            Editable = false;
        }
        field(54; "DT Venta Sin Alta"; Boolean)
        {
            Caption = 'DT vende sin estar de alta';
            ToolTip = 'Especifica si la distribuidora tiene ventas de la referencia pero no la tiene de alta.';
            Editable = false;
        }
        field(60; "Es Nueva"; Boolean)
        {
            Caption = 'Nueva';
            ToolTip = 'Especifica si la referencia todavía no ha graduado.';
            Editable = false;
        }
        field(61; "Graduacion Anio"; Integer)
        {
            Caption = 'Año de graduación';
            ToolTip = 'Especifica el año en que la referencia deja de ser nueva.';
            Editable = false;
        }
        field(62; "Graduacion Semana"; Integer)
        {
            Caption = 'Semana de graduación';
            ToolTip = 'Especifica la semana ISO en que la referencia deja de ser nueva.';
            Editable = false;
        }
        field(63; "Aviso Graduacion"; Boolean)
        {
            Caption = 'Gradúa pronto';
            ToolTip = 'Especifica si la referencia gradúa dentro de las semanas de aviso configuradas.';
            Editable = false;
        }
        field(64; "Estado Manual"; Enum "PLN Estado Manual Nueva")
        {
            Caption = 'Previsión de nueva';
            ToolTip = 'Especifica si la referencia nueva tiene previsión manual o la decide el motor.';
            Editable = false;
        }
        field(70; "Metodo Efectivo"; Enum "PLN Metodo Prevision")
        {
            Caption = 'Método efectivo';
            ToolTip = 'Especifica el método con que se ha calculado la referencia.';
            Editable = false;
        }
        field(80; "Calculada El"; DateTime)
        {
            Caption = 'Calculada el';
            ToolTip = 'Especifica cuándo se calculó la clasificación.';
            Editable = false;
        }
        field(90; "Descripcion Producto"; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción del producto.';
            FieldClass = FlowField;
            CalcFormula = lookup(Item.Description where("No." = field("No. Producto")));
            Editable = false;
        }
    }

    keys
    {
        key(PK; "No. Producto")
        {
            Clustered = true;
        }
        key(Valor; "Valor Anual")
        {
        }
    }
}
