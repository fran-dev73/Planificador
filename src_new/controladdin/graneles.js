/* Pestaña Graneles: por granel y día, necesidad, elaboraciones abiertas, qué elaborar y cuándo empezar.
   Se registra en PLF.vistas.graneles; el núcleo le pasa los datos de BC y el contenedor donde dibujar.
   Clic en una celda: elegirla (clave «granel|fecha»). Doble clic: quién consume el granel ese día. */
(function () {
  'use strict';

  var PLF = window.PLF;
  var el = PLF.el;

  var textoEstado = {
    hay: 'Cubierto', elaborar: 'Hay que elaborar', tarde: 'Hay que elaborar y el inicio ya ha pasado',
    falta: 'Falta granel'
  };
  // Filtro de la pantalla: dura mientras el planificador está abierto.
  var soloElaborar = false;
  var raizVista = null;

  function elegir(clave) {
    var celdas = raizVista ? raizVista.querySelectorAll('[data-clave]') : [];
    for (var i = 0; i < celdas.length; i++) {
      celdas[i].classList.toggle('plf-elegido', celdas[i].dataset.clave === clave);
    }
    PLF.elegir(clave);
  }

  function dato(celda, etiqueta, valor, clase) {
    var fila = el('div', 'plf-gra-dato' + (clase ? ' ' + clase : ''));
    fila.appendChild(el('span', 'plf-gra-etiqueta', etiqueta));
    fila.appendChild(el('span', 'plf-gra-valor', valor));
    celda.appendChild(fila);
  }

  function celdaDia(g, d) {
    var td = el('td', 'plf-gra-celda');
    if (!d) { return td; }
    var clave = g.producto + '|' + d.fecha;
    td.classList.add('plf-gra-' + d.estado);
    td.dataset.clave = clave;
    if (clave === PLF.seleccion()) { td.classList.add('plf-elegido'); }
    td.title = (textoEstado[d.estado] || '') + '\nClic: elegir · Doble clic: quién lo consume';
    if (d.necesidad) { dato(td, 'Necesidad', PLF.numero(d.necesidad, 2)); }
    if (d.elaboracionAbierta) { dato(td, 'Abierta', PLF.numero(d.elaboracionAbierta, 2)); }
    if (d.aElaborar) {
      dato(td, 'Elaborar', PLF.numero(d.aElaborar, 2), 'plf-gra-elaborar-dato');
      if (d.inicio) { dato(td, 'Empezar', PLF.textoFecha(d.inicio), 'plf-gra-inicio'); }
    }
    dato(td, 'Saldo', PLF.numero(d.saldo, 2), d.saldo < 0 ? 'plf-gra-negativo' : '');
    td.addEventListener('click', function () { elegir(clave); });
    td.addEventListener('dblclick', function () { PLF.accion('detalle', clave, 'Abriendo el detalle…'); });
    return td;
  }

  function hayQueElaborar(g) {
    return (g.dias || []).some(function (d) { return d.aElaborar > 0; }) || (g.empezarAntes || []).length > 0;
  }

  function dibujar(datos, contenedor) {
    raizVista = contenedor;
    var dias = datos.dias || [];
    var graneles = datos.graneles || [];

    var filtro = el('label', 'plf-gra-filtro');
    var casilla = el('input');
    casilla.type = 'checkbox';
    casilla.checked = soloElaborar;
    casilla.addEventListener('change', function () { soloElaborar = casilla.checked; PLF.redibujar(); });
    filtro.appendChild(casilla);
    filtro.appendChild(document.createTextNode(' Solo los graneles que hay que elaborar'));
    contenedor.appendChild(filtro);

    var visibles = graneles.filter(function (g) { return !soloElaborar || hayQueElaborar(g); });
    if (!visibles.length) {
      contenedor.appendChild(el('div', 'plf-vacio', graneles.length ? 'Ningún granel hay que elaborar esta semana.' : 'Ningún granel se necesita esta semana.'));
      return;
    }

    var tabla = el('table', 'plf-gra-tabla');
    var cab = el('tr');
    cab.appendChild(el('th', 'plf-gra-col-granel', 'Granel'));
    cab.appendChild(el('th', 'plf-gra-col-num', 'Stock'));
    dias.forEach(function (d) {
      cab.appendChild(el('th', d.laborable ? '' : 'plf-gra-cerrado', d.etiqueta));
    });
    cab.appendChild(el('th', 'plf-gra-col-num', 'Sobrante'));
    var thead = el('thead');
    thead.appendChild(cab);
    tabla.appendChild(thead);

    var cuerpo = el('tbody');
    visibles.forEach(function (g) {
      var porFecha = {};
      (g.dias || []).forEach(function (d) { porFecha[d.fecha] = d; });
      var tr = el('tr', hayQueElaborar(g) ? 'plf-gra-fila-elaborar' : '');
      var nombre = el('td', 'plf-gra-col-granel');
      nombre.appendChild(el('div', 'plf-gra-producto', g.producto));
      nombre.appendChild(el('div', 'plf-gra-descripcion', (g.descripcion || '') + (g.unidad ? ' · ' + g.unidad : '')));
      // Elaboraciones que hacen falta después del domingo pero hay que empezar esta semana.
      (g.empezarAntes || []).forEach(function (l) {
        nombre.appendChild(el('div', 'plf-gra-inicio', 'Empezar ' + PLF.textoFecha(l.inicio) + ': ' +
          PLF.numero(l.aElaborar, 2) + ' para el ' + PLF.textoFecha(l.fecha)));
      });
      tr.appendChild(nombre);
      tr.appendChild(el('td', 'plf-gra-col-num', PLF.numero(g.stock, 2)));
      dias.forEach(function (d) { tr.appendChild(celdaDia(g, porFecha[d.fecha])); });
      var sobrante = el('td', 'plf-gra-col-num' + (g.sobrante > 0 ? ' plf-gra-sobrante' : ''), g.sobrante > 0 ? PLF.numero(g.sobrante, 2) : '');
      if (g.sobrante > 0) { sobrante.title = 'Las elaboraciones abiertas dan más de lo que se necesita. No se reducen: revíselas.'; }
      tr.appendChild(sobrante);
      cuerpo.appendChild(tr);
    });
    tabla.appendChild(cuerpo);
    contenedor.appendChild(tabla);

    var leyenda = el('div', 'plf-gra-leyenda');
    ['hay', 'elaborar', 'tarde', 'falta'].forEach(function (e) {
      var elemento = el('span', 'plf-gra-leyenda-elem');
      elemento.appendChild(el('span', 'plf-gra-muestra plf-gra-' + e));
      elemento.appendChild(document.createTextNode(textoEstado[e]));
      leyenda.appendChild(elemento);
    });
    contenedor.appendChild(leyenda);
  }

  PLF.vistas.graneles = { titulo: 'Graneles', dibujar: dibujar };
})();
