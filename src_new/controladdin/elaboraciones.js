/* Vista Elaboraciones (se abre desde el tablero): un bloque por fabricación de la semana, por día y
   línea, con el granel que necesita y de dónde sale (stock, elaboración o nada) y si llega a tiempo.
   Clic: elegir (activa Abrir y Material). Doble clic: material. */
(function () {
  'use strict';
  var PLF = window.PLF;
  var el = PLF.el;
  var textoPlazo = { ok: '✓ a tiempo', justo: '◯ justo: termina el mismo día', tarde: '✗ llega tarde' };

  function punto(material) {
    var p = el('span', 'plf-punto plf-mat-' + material);
    p.title = PLF.textoMaterial[material] || '';
    return p;
  }

  /* Clic elige, doble clic abre el material. */
  function elegible(e, clave) {
    if (!clave) { return e; }
    e.dataset.clave = clave;
    e.classList.add('plf-ela-elegible');
    if (clave === PLF.seleccion()) { e.classList.add('plf-elegido'); }
    e.addEventListener('click', function (ev) {
      ev.stopPropagation();
      var todos = document.querySelectorAll('.plf-ela-elegible');
      for (var i = 0; i < todos.length; i++) { todos[i].classList.toggle('plf-elegido', todos[i] === e); }
      PLF.elegir(clave);
    });
    e.addEventListener('dblclick', function (ev) {
      ev.stopPropagation();
      PLF.accion('detallematerial', clave, 'Buscando el material…');
    });
    return e;
  }

  function cabecera(f) {
    var c = el('div', 'plf-ela-cab');
    c.appendChild(punto(f.material));
    c.appendChild(el('strong', 'plf-ela-dia', PLF.textoFecha(f.fecha) + ' · ' + (f.linea || 'sin línea')));
    c.appendChild(el('span', 'plf-ela-producto', f.producto + (f.descripcion ? ' ' + f.descripcion : '')));
    c.appendChild(el('span', '', PLF.numero(f.cantidad) + ' uds'));
    c.appendChild(el('span', 'plf-ela-tipo', f.tipo === 'pedido' ? 'Pedido ' + f.documento : PLF.textoTipo[f.tipo] || f.tipo));
    return elegible(c, f.clave);
  }

  function filaOrigen(o) {
    var fila = el('div', 'plf-ela-origen plf-ela-' + (o.plazo || o.tipo));
    var texto;
    if (o.tipo === 'stock') {
      texto = '← Stock';
    } else if (o.tipo === 'falta') {
      texto = '✗ Sin elaboración que lo cubra: faltan';
    } else {
      fila.appendChild(punto(o.material));
      texto = '← ' + (o.tipo === 'pedido' ? 'Elaboración ' + o.documento + ', termina ' : 'Elaboración propuesta para el ') + PLF.textoFecha(o.fecha);
    }
    fila.appendChild(el('span', '', texto));
    fila.appendChild(el('span', 'plf-ela-num', PLF.numero(o.cantidad, 2)));
    if (o.plazo) { fila.appendChild(el('span', 'plf-ela-plazo', textoPlazo[o.plazo])); }
    return elegible(fila, o.clave);
  }

  function dibujar(datos, contenedor) {
    var herramientas = el('div', 'plf-herramientas');
    herramientas.appendChild(PLF.boton('‹ Tablero', '', function () { PLF.cambiarVista('tablero'); }, false, 'Volver al tablero de la misma semana'));
    herramientas.appendChild(el('span', 'plf-ayuda', 'Cada embotellado de la semana con el granel que necesita y la elaboración de la que sale · Clic: elegir · Doble clic: material'));
    contenedor.appendChild(herramientas);

    var fabricaciones = (datos.fabricaciones || []).slice().sort(function (a, b) {
      return String(a.fecha).localeCompare(String(b.fecha)) || String(a.linea).localeCompare(String(b.linea));
    });
    if (!fabricaciones.length) {
      contenedor.appendChild(el('div', 'plf-vacio', 'Ninguna fabricación de esta semana necesita granel que se elabore.'));
      return;
    }
    var marco = el('div', 'plf-ela-marco plf-ajustar-alto');
    fabricaciones.forEach(function (f) {
      var bloque = el('div', 'plf-ela-bloque');
      bloque.appendChild(cabecera(f));
      f.graneles.forEach(function (g) {
        bloque.appendChild(el('div', 'plf-ela-granel', 'necesita ' + g.granel + (g.descripcion ? ' ' + g.descripcion : '') + ' · ' + PLF.numero(g.necesita, 2)));
        g.origenes.forEach(function (o) { bloque.appendChild(filaOrigen(o)); });
      });
      marco.appendChild(bloque);
    });
    contenedor.appendChild(marco);
  }

  PLF.vistas.elaboraciones = { titulo: 'Elaboraciones', dibujar: dibujar };
})();
