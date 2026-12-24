/* Pestaña Plan: semanas del horizonte y, por producto, previsión, pedidos de ensamblado, propuesta y stock.
   Se registra en PLF.vistas.plan; el núcleo le pasa los datos de BC y el contenedor donde dibujar.
   Aquí vive también PLF.parrilla, la tabla fila × semana con cabecera y columnas fijas que usan
   Plan e Insumos (este fichero se carga antes que insumos.js). */
(function () {
  'use strict';
  var PLF = window.PLF;

  // ---------- Parrilla fila × semana, común a Plan e Insumos ----------

  var memoria = {}; // por vista: desplazamiento y semana enfocada, para no perder el sitio al recargar

  function escapar(texto) {
    return String(texto === undefined || texto === null ? '' : texto).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }
  PLF.escapar = escapar;

  /* Busca el elemento con clave más cercano al pulsado. */
  function conClave(elemento, marco) {
    var e = elemento;
    while (e && e !== marco) {
      if (e.getAttribute && e.getAttribute('data-clave') !== null) { return e; }
      e = e.parentNode;
    }
    return null;
  }

  /* Marca el elemento elegido dentro del marco (y desmarca el anterior). */
  function marcar(marco, clave) {
    var elegidos = marco.querySelectorAll('.plf-elegido');
    var i;
    for (i = 0; i < elegidos.length; i++) { elegidos[i].classList.remove('plf-elegido'); }
    if (!clave) { return; }
    var todos = marco.querySelectorAll('[data-clave]');
    for (i = 0; i < todos.length; i++) {
      if (todos[i].getAttribute('data-clave') === clave) { todos[i].classList.add('plf-elegido'); return; }
    }
  }

  /* Tabla fila × semana. Opciones:
       nombre      vista dueña (para recordar el desplazamiento)
       titulo      texto de la esquina
       semanas     [{lunes, etiqueta, temporada}]
       foco        lunes de la semana a enseñar
       rotulos     textos de las líneas de cada casilla
       filas       [{clave, cabecera (html)}]
       celda       function (fila, lunes) -> {clase, lineas: [html]} o null
       dobleClic   {accion, texto}: acción con la clave de la casilla
       vacio       texto si no hay filas
     Un clic en la cabecera de fila elige «clave|»; en una casilla, «clave|lunes». */
  PLF.parrilla = function (o) {
    var m = memoria[o.nombre] || (memoria[o.nombre] = {});
    var marco = PLF.el('div', 'plf-parrilla-marco plf-ajustar-alto');
    var rotulos = '<div>' + o.rotulos.map(escapar).join('</div><div>') + '</div>';
    var h = ['<table class="plf-parrilla"><thead><tr><th class="plf-fija plf-fija-1">', escapar(o.titulo),
      '</th><th class="plf-fija plf-fija-2"></th>'];
    o.semanas.forEach(function (s) {
      h.push('<th class="plf-semana', s.lunes === o.foco ? ' plf-foco' : '', s.temporada === 'alta' ? ' plf-alta' : '',
        '" data-lunes="', s.lunes, '">', escapar(s.etiqueta), '<div class="plf-subtitulo">',
        escapar(PLF.textoFecha(s.lunes)), s.temporada === 'alta' ? ' · alta' : '', '</div></th>');
    });
    h.push('</tr></thead><tbody>');
    o.filas.forEach(function (f) {
      h.push('<tr><th class="plf-fija plf-fija-1 plf-cab-fila" data-clave="', escapar(f.clave + '|'), '">', f.cabecera,
        '</th><td class="plf-fija plf-fija-2 plf-rotulos">', rotulos, '</td>');
      o.semanas.forEach(function (s) {
        var c = o.celda(f, s.lunes) || { clase: 'plf-sin-dato', lineas: [] };
        h.push('<td class="plf-casilla ', c.clase || '', s.lunes === o.foco ? ' plf-foco' : '',
          '" data-clave="', escapar(f.clave + '|' + s.lunes), '">');
        c.lineas.forEach(function (l) { h.push('<div>', l === '' ? '&nbsp;' : l, '</div>'); });
        h.push('</td>');
      });
      h.push('</tr>');
    });
    if (!o.filas.length) {
      h.push('<tr><td class="plf-vacio" colspan="', o.semanas.length + 2, '">', escapar(o.vacio), '</td></tr>');
    }
    h.push('</tbody></table>');
    marco.innerHTML = h.join('');
    marcar(marco, PLF.seleccion());

    marco.addEventListener('click', function (ev) {
      var e = conClave(ev.target, marco);
      if (!e) { return; }
      var clave = e.getAttribute('data-clave');
      marcar(marco, clave);
      PLF.elegir(clave);
    });
    if (o.dobleClic) {
      marco.addEventListener('dblclick', function (ev) {
        var e = conClave(ev.target, marco);
        if (e) { PLF.accion(o.dobleClic.accion, e.getAttribute('data-clave'), o.dobleClic.texto); }
      });
    }
    marco.addEventListener('scroll', function () {
      m.arriba = marco.scrollTop;
      m.izquierda = marco.scrollLeft;
    });

    // Al cambiar de semana se lleva la semana a la vista; si no, se vuelve donde estaba. Antes, el
    // marco toma su alto (también el que se rehace al buscar).
    setTimeout(function () {
      PLF.ajustarAlto();
      marco.scrollTop = m.arriba || 0;
      if (m.foco === o.foco) {
        marco.scrollLeft = m.izquierda || 0;
        return;
      }
      m.foco = o.foco;
      var columna = marco.querySelector('thead th.plf-foco');
      var fijas = marco.querySelectorAll('thead th.plf-fija');
      var ancho = 0;
      var i;
      for (i = 0; i < fijas.length; i++) { ancho += fijas[i].offsetWidth; }
      marco.scrollLeft = columna ? Math.max(0, columna.offsetLeft - ancho) : 0;
    }, 0);
    return marco;
  };

  /* Barra propia de una vista: buscador y lo que la vista añada. «al cambiar» se llama con el texto. */
  PLF.buscador = function (valor, ayuda, alCambiar) {
    var entrada = PLF.el('input', 'plf-buscador');
    entrada.type = 'search';
    entrada.placeholder = ayuda;
    entrada.value = valor || '';
    entrada.addEventListener('input', function () { alCambiar(entrada.value); });
    return entrada;
  };

  /* Si la fila casa con el texto buscado (código o descripción, sin distinguir mayúsculas). */
  PLF.casa = function (busqueda, producto, descripcion) {
    if (!busqueda) { return true; }
    var b = busqueda.toLowerCase();
    return String(producto || '').toLowerCase().indexOf(b) >= 0 || String(descripcion || '').toLowerCase().indexOf(b) >= 0;
  };

  /* Leyenda de colores: [[clase, texto]]. */
  PLF.leyenda = function (elementos) {
    var l = PLF.el('div', 'plf-leyenda');
    elementos.forEach(function (e) {
      var item = PLF.el('span', 'plf-leyenda-item');
      item.appendChild(PLF.el('span', 'plf-muestra ' + e[0]));
      item.appendChild(document.createTextNode(e[1]));
      l.appendChild(item);
    });
    return l;
  };

  // ---------- Vista Plan ----------

  var politicas = { cobertura: 'Cobertura', stockfijo: 'Stock fijo', bajopedido: 'Bajo pedido', compra: 'Se compra' };
  var busqueda = '';

  function numeroOVacio(valor) {
    return valor ? escapar(PLF.numero(valor)) : '';
  }

  function cabeceraProducto(p) {
    var h = '<div class="plf-fila-titulo"><b>' + escapar(p.producto) + '</b>' +
      '<span class="plf-politica plf-politica-' + escapar(p.politica) + '">' + escapar(politicas[p.politica] || p.politica) + '</span></div>' +
      '<div class="plf-fila-desc">' + escapar(p.descripcion) + '</div>' +
      '<div class="plf-fila-datos">Stock ' + escapar(PLF.numero(p.stock)) +
      (p.vencida ? ' · <span class="plf-vencida">Vencida ' + escapar(PLF.numero(p.vencida)) + '</span>' : '') + '</div>';
    if (p.formato || p.linea) {
      h += '<div class="plf-fila-datos">' + escapar([p.formato, p.linea].filter(function (x) { return x; }).join(' · ')) + '</div>';
    }
    return h;
  }

  function celdaPlan(fila, lunes) {
    var c = fila.celdas[lunes];
    if (!c) { return null; }
    var clases = [];
    if (c.existenciasInicio < 0) { clases.push('plf-negativo'); }
    if (c.imputada) { clases.push('plf-con-imputada'); }
    if (c.propuesta && !c.imputada) { clases.push('plf-con-propuesta'); }
    if (c.cancelada) { clases.push('plf-cancelada'); }
    var propuesta = numeroOVacio(c.propuesta);
    if (c.cancelada) {
      propuesta = '<span class="plf-txt-cancelada">' + (propuesta || 'cancelada') + '</span>';
    } else if (propuesta && c.imputada) {
      propuesta = '<span class="plf-no-cuenta">' + propuesta + '</span>';
    } else if (propuesta) {
      propuesta = '<span class="plf-txt-propuesta">' + propuesta + '</span>';
    }
    return {
      clase: clases.join(' '),
      lineas: [
        numeroOVacio(c.prevision),
        c.imputada ? '<span class="plf-txt-imputada">' + numeroOVacio(c.imputada) + '</span>' : '',
        propuesta,
        '<span class="plf-txt-stock">' + escapar(PLF.numero(c.existenciasInicio)) + '</span>'
      ]
    };
  }

  function tabla(datos) {
    var filas = [];
    (datos.productos || []).forEach(function (p) {
      if (!PLF.casa(busqueda, p.producto, p.descripcion)) { return; }
      var celdas = {};
      (p.celdas || []).forEach(function (c) { celdas[c.lunes] = c; });
      filas.push({ clave: p.producto, cabecera: cabeceraProducto(p), celdas: celdas });
    });
    return PLF.parrilla({
      nombre: 'plan',
      titulo: 'Producto',
      semanas: datos.semanas || [],
      foco: datos.periodo ? datos.periodo.desde : '',
      rotulos: ['Previsión', 'Ped. ensamblado', 'Propuesta', 'Stock inicio'],
      filas: filas,
      celda: celdaPlan,
      dobleClic: { accion: 'porque', texto: 'Por qué…' },
      vacio: (datos.productos || []).length ? 'Ningún producto casa con la búsqueda.' : 'No hay plan calculado: pulse «Recalcular plan».'
    });
  }

  PLF.vistas.plan = {
    titulo: 'Plan',
    dibujar: function (datos, contenedor) {
      var herramientas = PLF.el('div', 'plf-herramientas');
      var hueco = PLF.el('div', 'plf-hueco-tabla');
      herramientas.appendChild(PLF.buscador(busqueda, 'Buscar producto…', function (texto) {
        busqueda = texto;
        hueco.innerHTML = '';
        hueco.appendChild(tabla(datos));
      }));
      herramientas.appendChild(PLF.el('span', 'plf-ayuda', 'Clic: elegir semana · Doble clic: por qué'));
      herramientas.appendChild(PLF.leyenda([
        ['plf-con-imputada', 'En pedidos de ensamblado'],
        ['plf-con-propuesta', 'Propuesta'],
        ['plf-cancelada', 'Cancelada'],
        ['plf-negativo', 'Stock negativo']
      ]));
      contenedor.appendChild(herramientas);
      hueco.appendChild(tabla(datos));
      contenedor.appendChild(hueco);
    }
  };
})();
