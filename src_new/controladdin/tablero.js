/* Pestaña Tablero: líneas × días con capacidad, pedidos de ensamblado y propuestas; arrastrar y
   soltar. Se registra en PLF.vistas.tablero; el núcleo le pasa los datos de BC y el contenedor
   donde dibujar. Clic: elegir la tarjeta (activa Abrir, Material y Por qué). Doble clic: abrir.
   Punto de color: detalle de material. Una tarjeta solo se mueve dentro de su línea; soltarla en
   «Pendiente de día» le quita el día. */
(function () {
  'use strict';

  var PLF = window.PLF;
  var el = PLF.el;

  var textoTipo = { pedido: 'Pedido de ensamblado', propuesta: 'Propuesta' };
  var textoOrigen = { manual: 'Manual', planificador: 'Planificador' };
  var textoMaterial = {
    hay: 'Hay material', compra: 'Llega compra a tiempo', elaborar: 'Falta elaborar granel',
    falta: 'Falta material', sinlm: 'Sin lista de materiales o sin calcular'
  };

  // Lo que se está arrastrando: clave, línea y si tiene día.
  var arrastre = null;
  var raizVista = null;

  function elementoTarjeta(t) {
    var tarjeta = el('div', 'plf-tab-tarjeta plf-tab-' + t.tipo + ' plf-tab-' + t.origen);
    tarjeta.draggable = true;
    tarjeta.dataset.clave = t.clave;
    if (t.clave === PLF.seleccion()) { tarjeta.classList.add('plf-elegido'); }
    tarjeta.title = textoTipo[t.tipo] + ' · ' + textoOrigen[t.origen] + (t.documento ? ' · ' + t.documento : '') +
      '\n' + t.producto + ' ' + (t.descripcion || '') +
      '\nFormato ' + (t.formato || '—') + (t.granel ? ' · Granel ' + t.granel : '') +
      '\nClic: elegir · Doble clic: abrir · Punto: material';

    var cabecera = el('div', 'plf-tab-tarjeta-cab');
    var punto = el('span', 'plf-punto plf-tab-punto plf-mat-' + t.material);
    punto.title = (textoMaterial[t.material] || '') + '\nClic: detalle de material';
    punto.addEventListener('click', function (ev) {
      ev.stopPropagation();
      PLF.accion('detalleMaterial', t.clave, 'Abriendo el material…');
    });
    cabecera.appendChild(punto);
    cabecera.appendChild(el('span', 'plf-tab-producto', t.producto));
    cabecera.appendChild(el('span', 'plf-tab-etiqueta', t.tipo === 'pedido' ? textoOrigen[t.origen] : textoTipo[t.tipo]));
    tarjeta.appendChild(cabecera);
    tarjeta.appendChild(el('div', 'plf-tab-descripcion', t.descripcion || ''));
    var pie = el('div', 'plf-tab-tarjeta-pie');
    pie.appendChild(el('span', '', PLF.numero(t.cantidad) + ' uds'));
    pie.appendChild(el('span', '', PLF.numero(t.minutos) + ' min'));
    tarjeta.appendChild(pie);
    if (t.tarde) { tarjeta.appendChild(el('div', 'plf-tab-tarde', 'Después de su semana')); }

    // Un clic elige sin redibujar, para no perder el doble clic.
    tarjeta.addEventListener('click', function () { elegir(t.clave); });
    tarjeta.addEventListener('dblclick', function () { PLF.accion('abrir', t.clave, 'Abriendo…'); });
    tarjeta.addEventListener('dragstart', function (ev) {
      arrastre = { clave: t.clave, linea: t.linea, conDia: !!t.dia };
      ev.dataTransfer.effectAllowed = 'move';
      ev.dataTransfer.setData('text/plain', t.clave);
      setTimeout(function () { tarjeta.classList.add('plf-tab-arrastrando'); }, 0);
      resaltarDestinos(true);
    });
    tarjeta.addEventListener('dragend', function () {
      tarjeta.classList.remove('plf-tab-arrastrando');
      resaltarDestinos(false);
      arrastre = null;
    });
    return tarjeta;
  }

  /* Marca el elemento elegido (tarjeta o fila de «sin colocar») y avisa al núcleo. */
  function elegir(clave) {
    var elementos = raizVista ? raizVista.querySelectorAll('[data-clave]') : [];
    for (var i = 0; i < elementos.length; i++) {
      elementos[i].classList.toggle('plf-elegido', elementos[i].dataset.clave === clave);
    }
    PLF.elegir(clave);
  }

  /* Se puede soltar en la misma línea: en un día, o en «Pendiente de día» si la tarjeta tiene día. */
  function puedeSoltar(celda) {
    return !!arrastre && celda.dataset.linea === arrastre.linea && (celda.dataset.dia !== '' || arrastre.conDia);
  }

  function resaltarDestinos(activar) {
    if (!raizVista) { return; }
    var celdas = raizVista.querySelectorAll('.plf-tab-celda');
    for (var i = 0; i < celdas.length; i++) {
      var valida = puedeSoltar(celdas[i]);
      celdas[i].classList.toggle('plf-tab-destino', activar && valida);
      celdas[i].classList.toggle('plf-tab-no-destino', activar && !valida);
    }
  }

  /* Posición dentro de la celda: delante de la primera tarjeta cuyo centro queda por debajo. */
  function posicionSoltar(celda, y) {
    var tarjetas = celda.querySelectorAll('.plf-tab-tarjeta:not(.plf-tab-arrastrando)');
    for (var i = 0; i < tarjetas.length; i++) {
      var r = tarjetas[i].getBoundingClientRect();
      if (y < r.top + r.height / 2) { return i; }
    }
    return tarjetas.length;
  }

  function elementoCelda(linea, dia, infoCelda) {
    var celda = el('div', 'plf-tab-celda');
    celda.dataset.linea = linea;
    celda.dataset.dia = dia ? dia.fecha : '';
    if (!dia) {
      celda.classList.add('plf-tab-pendiente');
      celda.title = 'Suelte aquí una fabricación para quitarle el día';
    } else {
      if (!infoCelda || infoCelda.capacidadMin <= 0) { celda.classList.add('plf-tab-cerrado'); }
      if (dia.pasado) { celda.classList.add('plf-tab-pasado'); }
      celda.appendChild(elementoCarga(infoCelda));
      if (infoCelda && infoCelda.avisos && infoCelda.avisos.length) {
        celda.classList.add('plf-tab-aviso');
        var avisos = el('div', 'plf-tab-avisos-celda', '⚠ ' + infoCelda.avisos.join(' · '));
        avisos.title = infoCelda.avisos.join('\n');
        celda.appendChild(avisos);
      }
    }
    celda.addEventListener('dragover', function (ev) {
      if (puedeSoltar(celda)) { ev.preventDefault(); ev.dataTransfer.dropEffect = 'move'; }
    });
    celda.addEventListener('drop', function (ev) {
      ev.preventDefault();
      if (!puedeSoltar(celda)) { return; }
      var clave = arrastre.clave;
      var posicion = dia ? posicionSoltar(celda, ev.clientY) : 0;
      arrastre = null;
      PLF.mover(clave, linea, dia ? dia.fecha : '', posicion);
    });
    return celda;
  }

  /* Barra de capacidad: ocupado / capacidad en minutos. */
  function elementoCarga(c) {
    var carga = el('div', 'plf-tab-carga');
    var capacidad = c ? c.capacidadMin : 0;
    var ocupado = c ? c.ocupadoMin : 0;
    if (capacidad > 0) {
      var porcentaje = Math.round(ocupado * 100 / capacidad);
      carga.textContent = PLF.numero(ocupado) + ' / ' + PLF.numero(capacidad) + ' min (' + porcentaje + '%)';
      carga.classList.toggle('plf-tab-exceso', ocupado > capacidad);
      var barra = el('div', 'plf-tab-barra-cap');
      var relleno = el('div', 'plf-tab-relleno' + (ocupado > capacidad ? ' plf-tab-exceso' : ''));
      relleno.style.width = Math.min(porcentaje, 100) + '%';
      barra.appendChild(relleno);
      carga.appendChild(barra);
    } else if (ocupado > 0) {
      carga.textContent = PLF.numero(ocupado) + ' min sin capacidad';
      carga.classList.add('plf-tab-exceso');
    } else {
      carga.textContent = 'Sin capacidad';
    }
    return carga;
  }

  function leyenda() {
    var l = el('div', 'plf-tab-leyenda');
    [['plf-tab-pedido plf-tab-manual', 'Pedido de ensamblado manual'],
     ['plf-tab-pedido plf-tab-planificador', 'Pedido de ensamblado del planificador'],
     ['plf-tab-propuesta plf-tab-planificador', 'Propuesta (aún sin pedido de ensamblado)']].forEach(function (x) {
      var e = el('span', 'plf-tab-leyenda-elem');
      e.appendChild(el('span', 'plf-tab-muestra ' + x[0]));
      e.appendChild(document.createTextNode(x[1]));
      l.appendChild(e);
    });
    ['hay', 'compra', 'elaborar', 'falta', 'sinlm'].forEach(function (m) {
      var e = el('span', 'plf-tab-leyenda-elem');
      e.appendChild(el('span', 'plf-punto plf-mat-' + m));
      e.appendChild(document.createTextNode(textoMaterial[m]));
      l.appendChild(e);
    });
    return l;
  }

  function listaSinColocar(sinColocar) {
    var z = el('div', 'plf-tab-sin-colocar');
    z.appendChild(el('strong', '', 'Sin colocar esta semana (' + sinColocar.length + ')'));
    var lista = el('ul');
    sinColocar.forEach(function (s) {
      var li = el('li', '', s.producto + ' · ' + PLF.numero(s.cantidad) + ' uds · ' + s.motivo);
      li.dataset.clave = s.clave;
      li.title = 'Clic: elegir · Doble clic: abrir';
      if (s.clave === PLF.seleccion()) { li.classList.add('plf-elegido'); }
      li.addEventListener('click', function () { elegir(s.clave); });
      li.addEventListener('dblclick', function () { PLF.accion('abrir', s.clave, 'Abriendo…'); });
      lista.appendChild(li);
    });
    z.appendChild(lista);
    return z;
  }

  function dibujar(datos, contenedor) {
    raizVista = contenedor;
    arrastre = null;
    var lineas = datos.lineas || [];
    var dias = datos.dias || [];
    var tarjetas = datos.tarjetas || [];
    var sinColocar = datos.sinColocar || [];

    if (!lineas.length) {
      contenedor.appendChild(el('div', 'plf-vacio', 'No hay líneas de embotellado. Ponga en la configuración el grupo de recursos de las líneas y su capacidad en los recursos.'));
      return;
    }
    if (!tarjetas.length) {
      contenedor.appendChild(el('div', 'plf-tab-pista', 'No hay fabricaciones esta semana. Cambie de semana o pulse Generar propuesta.'));
    }

    var celdasInfo = {};
    (datos.celdas || []).forEach(function (c) { celdasInfo[c.linea + '|' + c.dia] = c; });

    var rejilla = el('div', 'plf-tab-rejilla');
    rejilla.style.gridTemplateColumns = '120px 190px repeat(' + dias.length + ', minmax(170px, 1fr))';
    rejilla.appendChild(el('div', 'plf-tab-esquina', (datos.periodo && datos.periodo.etiqueta) || ''));
    rejilla.appendChild(el('div', 'plf-tab-cab-dia', 'Pendiente de día'));
    dias.forEach(function (d) {
      var h = el('div', 'plf-tab-cab-dia' + (d.laborable ? '' : ' plf-tab-cerrado') + (d.pasado ? ' plf-tab-pasado' : ''), d.etiqueta);
      h.appendChild(el('div', 'plf-tab-cab-sub', d.laborable ? (d.pasado ? 'Pasado' : 'Laborable') : 'No laborable'));
      rejilla.appendChild(h);
    });

    var indiceCeldas = {};
    lineas.forEach(function (l) {
      var cab = el('div', 'plf-tab-cab-linea');
      cab.appendChild(el('div', 'plf-tab-cod-linea', l.codigo));
      if (l.descripcion) { cab.appendChild(el('div', 'plf-tab-desc-linea', l.descripcion)); }
      rejilla.appendChild(cab);
      var pendiente = elementoCelda(l.codigo, null, null);
      rejilla.appendChild(pendiente);
      indiceCeldas[l.codigo + '|'] = pendiente;
      dias.forEach(function (d) {
        var c = elementoCelda(l.codigo, d, celdasInfo[l.codigo + '|' + d.fecha]);
        rejilla.appendChild(c);
        indiceCeldas[l.codigo + '|' + d.fecha] = c;
      });
    });

    // BC manda las tarjetas por línea, día y orden: se añaden en ese orden.
    tarjetas.forEach(function (t) {
      var celda = indiceCeldas[t.linea + '|' + (t.dia || '')];
      if (celda) { celda.appendChild(elementoTarjeta(t)); }
    });

    contenedor.appendChild(rejilla);
    if (sinColocar.length) { contenedor.appendChild(listaSinColocar(sinColocar)); }
    contenedor.appendChild(leyenda());
  }

  PLF.vistas.tablero = { titulo: 'Tablero', dibujar: dibujar };
})();
