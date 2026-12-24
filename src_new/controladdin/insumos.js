/* Pestaña Insumos: por insumo y semana, necesidad, recepciones, neta, a pedir y fecha de pedido.
   Se registra en PLF.vistas.insumos; el núcleo le pasa los datos de BC y el contenedor donde dibujar.
   Usa la parrilla, el buscador y la leyenda de plan.js. */
(function () {
  'use strict';
  var PLF = window.PLF;
  var escapar = PLF.escapar;

  var busqueda = '';
  var soloFalta = true;

  function numeroOVacio(valor) {
    return valor ? escapar(PLF.numero(valor, 2)) : '';
  }

  function cabeceraInsumo(i, hoy) {
    var otros = [i.clase, i.unidad, i.proveedor ? 'Prov. ' + i.proveedor : ''].filter(function (x) { return x; });
    var h = '<div class="plf-fila-titulo"><b>' + escapar(i.producto) + '</b></div>' +
      '<div class="plf-fila-desc">' + escapar(i.descripcion) + '</div>' +
      '<div class="plf-fila-datos">' + escapar(otros.join(' · ')) + '</div>' +
      '<div class="plf-fila-datos">Stock ' + escapar(PLF.numero(i.stock, 2)) +
      (i.stockSeguridad ? ' · Seg. ' + escapar(PLF.numero(i.stockSeguridad, 2)) : '') +
      (i.directiva ? ' · ' + escapar(i.directiva) : '') + '</div>';
    if (i.primeraFalta) {
      h += '<div class="plf-fila-datos plf-txt-falta">Falta ' + escapar(PLF.textoFecha(i.primeraFalta)) +
        (i.fechaPedido ? ' · <span class="' + (i.fechaPedido < hoy ? 'plf-tarde' : '') + '">pedir ' +
          escapar(PLF.textoFecha(i.fechaPedido)) + '</span>' : '') + '</div>';
    }
    return h;
  }

  function celdaInsumo(fila, lunes) {
    var c = fila.celdas[lunes];
    if (!c) { return null; }
    var clases = [];
    if (c.neta > 0) { clases.push('plf-con-falta'); }
    if (lunes === fila.primeraFalta) { clases.push('plf-primera-falta'); }
    if (c.recepciones) { clases.push('plf-con-recepcion'); }
    return {
      clase: clases.join(' '),
      lineas: [
        numeroOVacio(c.bruta),
        c.recepciones ? '<span class="plf-txt-recepcion">' + numeroOVacio(c.recepciones) + '</span>' : '',
        '<span class="plf-txt-stock">' + escapar(PLF.numero(c.existenciasInicio, 2)) + '</span>',
        c.neta > 0 ? '<span class="plf-txt-falta">' + numeroOVacio(c.neta) + '</span>' : '',
        c.aPedir ? '<b>' + numeroOVacio(c.aPedir) + '</b>' +
          (c.fechaPedido ? ' <span class="plf-txt-fecha' + (c.fechaPedido < fila.hoy ? ' plf-tarde' : '') + '">' +
            escapar(PLF.textoFecha(c.fechaPedido)) + '</span>' : '') : ''
      ]
    };
  }

  function tabla(datos) {
    var filas = [];
    var hoy = datos.hoy || '';
    var insumos = datos.insumos || [];
    insumos.forEach(function (i) {
      if (soloFalta && !i.primeraFalta) { return; }
      if (!PLF.casa(busqueda, i.producto, i.descripcion)) { return; }
      var celdas = {};
      (i.celdas || []).forEach(function (c) { celdas[c.lunes] = c; });
      filas.push({ clave: i.producto, cabecera: cabeceraInsumo(i, hoy), celdas: celdas, primeraFalta: i.primeraFalta, hoy: hoy });
    });
    var vacio = 'No hay insumos con necesidad en el horizonte.';
    if (insumos.length) { vacio = soloFalta ? 'Ningún insumo tiene falta' + (busqueda ? ' con esa búsqueda.' : '.') : 'Ningún insumo casa con la búsqueda.'; }
    return PLF.parrilla({
      nombre: 'insumos',
      titulo: 'Insumo',
      semanas: datos.semanas || [],
      foco: datos.periodo ? datos.periodo.desde : '',
      rotulos: ['Necesidad', 'Recepciones', 'Stock inicio', 'Neta', 'A pedir'],
      filas: filas,
      celda: celdaInsumo,
      dobleClic: { accion: 'detalle', texto: 'Buscando quién lo consume…' },
      vacio: vacio
    });
  }

  PLF.vistas.insumos = {
    titulo: 'Insumos',
    dibujar: function (datos, contenedor) {
      var herramientas = PLF.el('div', 'plf-herramientas');
      var hueco = PLF.el('div', 'plf-hueco-tabla');
      function rehacer() {
        hueco.innerHTML = '';
        hueco.appendChild(tabla(datos));
      }
      herramientas.appendChild(PLF.buscador(busqueda, 'Buscar insumo…', function (texto) {
        busqueda = texto;
        rehacer();
      }));
      var etiqueta = PLF.el('label', 'plf-casilla-filtro');
      var marca = PLF.el('input');
      marca.type = 'checkbox';
      marca.checked = soloFalta;
      marca.addEventListener('change', function () {
        soloFalta = marca.checked;
        rehacer();
      });
      etiqueta.appendChild(marca);
      etiqueta.appendChild(document.createTextNode(' Solo con falta'));
      herramientas.appendChild(etiqueta);
      var ayuda = PLF.el('span', 'plf-ayuda', 'Clic: elegir semana · Doble clic: quién lo consume');
      if (datos.tiempos) { ayuda.title = 'Tiempo del cálculo (ms): ' + datos.tiempos; }
      herramientas.appendChild(ayuda);
      herramientas.appendChild(PLF.leyenda([
        ['plf-con-falta', 'Falta'],
        ['plf-primera-falta', 'Primera falta'],
        ['plf-con-recepcion', 'Llega compra'],
        ['plf-tarde', 'Fecha de pedido pasada']
      ]));
      contenedor.appendChild(herramientas);
      hueco.appendChild(tabla(datos));
      contenedor.appendChild(hueco);
    }
  };
})();
