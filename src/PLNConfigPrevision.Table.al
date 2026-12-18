namespace AntonioNadal.Planificador;

using Microsoft.Sales.Customer;

/// <summary>
/// Configuración de la previsión de demanda (un único registro): años de historia, tendencia, cuota
/// DT, referencias nuevas y clasificación. Los días hábiles y festivos salen del calendario de BC.
/// </summary>
table 52006 "PLN Config. Prevision"
{
    Caption = 'Configuración previsión';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Clave Primaria"; Code[10])
        {
            Caption = 'Clave primaria';
            ToolTip = 'Especifica la clave primaria del registro de configuración.';
        }
        field(10; "Metodo Defecto"; Enum "PLN Metodo Prevision")
        {
            Caption = 'Método por defecto';
            ToolTip = 'Especifica el método con que se calcula la base de las referencias que no tienen un método fijado: espejo (lo vendido la misma semana del año anterior) o motor (nivel, tendencia y perfil).';
            InitValue = Engine;

            trigger OnValidate()
            begin
                if "Metodo Defecto" = "Metodo Defecto"::None then
                    FieldError("Metodo Defecto");
            end;
        }
        field(12; "Semanas Objetivo"; Integer)
        {
            Caption = 'Semanas a prever';
            ToolTip = 'Especifica cuántas semanas ISO, desde la semana en curso, se calculan.';
            MinValue = 1;
            MaxValue = 156;
            InitValue = 52;
        }
        field(13; "Cliente DT"; Code[20])
        {
            Caption = 'Cliente distribuidora (DT)';
            ToolTip = 'Especifica el cliente que representa a la distribuidora. Sus ventas no cuentan como salidas de AND: la salida de DT llega con su propio histórico.';
            TableRelation = Customer;
        }
        field(14; "Años Historico Salidas"; Integer)
        {
            Caption = 'Años de histórico de salidas';
            ToolTip = 'Especifica cuántos años completos anteriores al actual se calculan como salidas de AND desde los movimientos de producto.';
            MinValue = 1;
            InitValue = 4;
        }
        field(15; "Filtro Clase Articulo"; Text[100])
        {
            Caption = 'Filtro clase de artículo';
            ToolTip = 'Especifica qué clases de artículo son producto acabado y entran en la previsión, por ejemplo Prod. Propio|Prod. Externo.';
            InitValue = 'Prod. Propio';
        }
        field(20; "Phi Amortiguacion"; Decimal)
        {
            Caption = 'Amortiguación de la tendencia (phi)';
            ToolTip = 'Especifica qué parte de la tendencia medida se traslada al factor de nivel: 1 la traslada entera, 0 la ignora.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            InitValue = 0.5;
        }
        field(21; "Crecimiento Min"; Decimal)
        {
            Caption = 'Factor de nivel mínimo';
            ToolTip = 'Especifica el suelo del factor de nivel.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            InitValue = 0.5;
        }
        field(22; "Crecimiento Max"; Decimal)
        {
            Caption = 'Factor de nivel máximo';
            ToolTip = 'Especifica el techo del factor de nivel.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            InitValue = 2;
        }
        field(23; "Pesos Perfil"; Text[50])
        {
            Caption = 'Pesos del perfil por año';
            ToolTip = 'Especifica, separados por comas y del año más antiguo al más reciente, el peso de cada año en el perfil estacional.';
            InitValue = '1,2,3';
        }
        field(24; "Componer Tendencia"; Boolean)
        {
            Caption = 'Componer tendencia por años';
            ToolTip = 'Especifica si el factor de nivel se eleva a la distancia en años entre la semana prevista y el año del ancla.';
        }
        field(25; "Ancla Movil"; Boolean)
        {
            Caption = 'Ancla móvil';
            ToolTip = 'Especifica si el nivel es lo vendido en el último año móvil. Si no, se usa el último año civil completo cuando representa a la referencia.';
            InitValue = true;
        }
        field(26; "Tendencia Ventana Movil"; Boolean)
        {
            Caption = 'Tendencia en ventana móvil';
            ToolTip = 'Especifica si la tendencia compara los últimos bloques móviles de un año en vez de los años civiles.';
            InitValue = true;
        }
        field(27; "Perfil Ventana Movil"; Boolean)
        {
            Caption = 'Perfil de la ventana móvil';
            ToolTip = 'Especifica si el perfil semanal sale del último año móvil en vez de la media ponderada de los años civiles.';
            InitValue = true;
        }
        field(28; "Respetar Ceros Propios"; Boolean)
        {
            Caption = 'Respetar ceros propios';
            ToolTip = 'Especifica si una semana que la referencia vivió sin vender sigue a cero aunque el perfil del grupo tenga venta.';
            InitValue = true;
        }
        field(29; "Peso Perfil Grupo"; Decimal)
        {
            Caption = 'Peso del perfil del grupo';
            ToolTip = 'Especifica cuánto pesa el perfil de todas las referencias frente al perfil propio (0 a 1).';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            MaxValue = 1;
            InitValue = 0.05;
        }
        field(30; "Nivel Anualiza Max"; Decimal)
        {
            Caption = 'Anualización máxima del nivel';
            ToolTip = 'Especifica cuánto puede multiplicarse el nivel de una referencia que no ha vivido el año entero. Con 1 no se anualiza.';
            DecimalPlaces = 0 : 4;
            MinValue = 1;
            InitValue = 1;
        }
        field(31; "Semanas Antes Pascua"; Integer)
        {
            Caption = 'Semanas antes de Semana Santa';
            ToolTip = 'Especifica cuántas semanas antes de la de Semana Santa se tratan como semanas móviles de Pascua en el perfil.';
            MinValue = 0;
            InitValue = 2;
        }
        field(32; "Semanas Despues Pascua"; Integer)
        {
            Caption = 'Semanas después de Semana Santa';
            ToolTip = 'Especifica cuántas semanas después de la de Semana Santa se tratan como semanas móviles de Pascua en el perfil.';
            MinValue = 0;
            InitValue = 1;
        }
        field(40; "Ventana Cuota DT"; Enum "PLN Ventana Cuota DT")
        {
            Caption = 'Ventana de la cuota DT';
            ToolTip = 'Especifica de qué periodo sale la parte de DT: el último año móvil o toda la vida de la referencia.';
        }
        field(41; "Aviso Cuota DT Pt"; Decimal)
        {
            Caption = 'Aviso de cambio de cuota (puntos)';
            ToolTip = 'Especifica a partir de cuántos puntos de diferencia entre las dos ventanas se avisa de que la cuota de DT se ha movido.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 25;
        }
        field(42; "Cuota Baja A Cero"; Boolean)
        {
            Caption = 'Lado de baja fija la cuota';
            ToolTip = 'Especifica si, cuando solo un lado está activo, la cuota se lleva entera a ese lado en vez de perder la parte del lado de baja.';
        }
        field(50; "Umbral Frecuencia Regular"; Decimal)
        {
            Caption = 'Frecuencia mínima regular';
            ToolTip = 'Especifica la parte de semanas con venta a partir de la cual una referencia es regular y no intermitente.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            MaxValue = 1;
            InitValue = 0.5;
        }
        field(51; "Min Semanas Subserie"; Integer)
        {
            Caption = 'Semanas mínimas por temporada';
            ToolTip = 'Especifica cuántas semanas necesita una temporada para tener patrón propio.';
            MinValue = 0;
            InitValue = 10;
        }
        field(52; "Min Semanas Historia"; Integer)
        {
            Caption = 'Semanas mínimas con venta';
            ToolTip = 'Especifica con menos de cuántas semanas con venta se dobla el plazo para dejar de ser nueva.';
            MinValue = 0;
            InitValue = 8;
        }
        field(53; "Semanas Nueva"; Integer)
        {
            Caption = 'Semanas como nueva';
            ToolTip = 'Especifica durante cuántas semanas desde la primera venta se clasifica la referencia como nueva.';
            MinValue = 0;
            InitValue = 26;
        }
        field(54; "Umbral Declive"; Decimal)
        {
            Caption = 'Umbral de declive';
            ToolTip = 'Especifica el ratio interanual por debajo del cual, en los dos ratios, la referencia está en declive.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            InitValue = 0.75;
        }
        field(60; "Corte A"; Decimal)
        {
            Caption = 'Corte clase A';
            ToolTip = 'Especifica la parte acumulada del total que cubren las referencias de clase A.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            MaxValue = 1;
            InitValue = 0.5;
        }
        field(61; "Corte B"; Decimal)
        {
            Caption = 'Corte clase B';
            ToolTip = 'Especifica la parte acumulada del total que cubren las referencias de clase A y B.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            MaxValue = 1;
            InitValue = 0.8;
        }
        field(62; "Corte C"; Decimal)
        {
            Caption = 'Corte clase C';
            ToolTip = 'Especifica la parte acumulada del total que cubren las referencias de clase A, B y C.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            MaxValue = 1;
            InitValue = 0.95;
        }
        field(63; "Meses Clase E"; Integer)
        {
            Caption = 'Meses sin venta para clase E';
            ToolTip = 'Especifica cuántos meses sin venta pasan una referencia a la clase E.';
            MinValue = 1;
            InitValue = 12;
        }
        field(64; "Umbral CV Rojo"; Decimal)
        {
            Caption = 'Coeficiente de variación alto';
            ToolTip = 'Especifica el coeficiente de variación por encima del cual una referencia intermitente baja una clase.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            InitValue = 1.2;
        }
        field(70; "Meses Nueva"; Integer)
        {
            Caption = 'Meses hasta graduar una nueva';
            ToolTip = 'Especifica cuántos meses después de su arranque deja una referencia de ser nueva y pasa al motor.';
            MinValue = 1;
            InitValue = 12;
        }
        field(71; "Semanas Mezcla Graduacion"; Integer)
        {
            Caption = 'Semanas de mezcla al graduar';
            ToolTip = 'Especifica durante cuántas semanas antes de graduar se mezcla la previsión manual con la del motor.';
            MinValue = 0;
            InitValue = 8;
        }
        field(72; "Semanas Aviso Graduacion"; Integer)
        {
            Caption = 'Semanas de aviso de graduación';
            ToolTip = 'Especifica con cuántas semanas de antelación se avisa de que una referencia nueva va a graduar.';
            MinValue = 0;
            InitValue = 4;
        }
        field(73; "Padrino Min Claves"; Integer)
        {
            Caption = 'Semanas mínimas con peso del padrino';
            ToolTip = 'Especifica cuántas semanas con peso necesita la forma de un padrino para considerarse sólida.';
            MinValue = 0;
            InitValue = 26;
        }
        field(74; "Padrino Max Pico"; Decimal)
        {
            Caption = 'Pico máximo del padrino';
            ToolTip = 'Especifica qué parte del total puede concentrar la semana más fuerte del padrino sin avisar.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            MaxValue = 1;
            InitValue = 0.5;
        }
        field(75; "Padrino Min Ciclos"; Integer)
        {
            Caption = 'Ciclos mínimos del padrino';
            ToolTip = 'Especifica cuántos años completos de vida necesita el padrino para considerarse sólido.';
            MinValue = 0;
            InitValue = 2;
        }
        field(80; "Ajuste Factor Max"; Decimal)
        {
            Caption = 'Factor máximo de un ajuste';
            ToolTip = 'Especifica el mayor factor que puede tener un ajuste del planificador.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            InitValue = 10;
        }
        field(81; "Ajuste Vigencia Max"; Integer)
        {
            Caption = 'Vigencia máxima de un ajuste (semanas)';
            ToolTip = 'Especifica cuántas semanas puede durar como mucho un ajuste del planificador.';
            MinValue = 1;
            InitValue = 104;
        }
        field(82; "Ajuste Aviso Porcentaje"; Decimal)
        {
            Caption = 'Aviso de ajuste fuerte (%)';
            ToolTip = 'Especifica a partir de qué porcentaje de cambio un ajuste pide confirmación.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 50;
        }
        field(90; "Espejo Calculado El"; DateTime)
        {
            Caption = 'Espejo calculado el';
            ToolTip = 'Especifica cuándo se calculó el espejo por última vez.';
            Editable = false;
        }
        field(91; "Motor Calculado El"; DateTime)
        {
            Caption = 'Motor calculado el';
            ToolTip = 'Especifica cuándo se calculó el motor por última vez.';
            Editable = false;
        }
        field(92; "Ajustes Aplicados El"; DateTime)
        {
            Caption = 'Ajustes aplicados el';
            ToolTip = 'Especifica cuándo se aplicaron por última vez los ajustes a la previsión que lee el MPS.';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Clave Primaria")
        {
            Clustered = true;
        }
    }

    var
        PesosPerfilErr: Label 'Los pesos del perfil deben ser números positivos separados por comas, por ejemplo 1,2,3.';

    /// <summary>
    /// Devuelve los pesos del perfil por año, del más antiguo al más reciente.
    /// </summary>
    procedure GetPesosPerfil(var Pesos: List of [Decimal])
    var
        Parte: Text;
        Peso: Decimal;
    begin
        Clear(Pesos);
        foreach Parte in "Pesos Perfil".Split(',') do begin
            if not Evaluate(Peso, Parte.Trim(), 9) then
                Error(PesosPerfilErr);
            if Peso <= 0 then
                Error(PesosPerfilErr);
            Pesos.Add(Peso);
        end;
        if Pesos.Count() = 0 then
            Error(PesosPerfilErr);
    end;
}
