/* Pestaña Tablero: líneas × días con capacidad, pedidos de ensamblado y propuestas; arrastrar y
   soltar. Se registra en PLF.vistas.tablero; el núcleo le pasa los datos de BC y el contenedor
   donde dibujar. Clic: elegir la tarjeta (activa Abrir, Material y Por qué). Doble clic: material que necesita y por qué.
   Punto de color: detalle de material. Una tarjeta solo se mueve dentro de su línea; soltar una
   tarjeta en «Pendiente de día» la deja sin día (propuesta o pedido de ensamblado, como Node). */
(function () {
  'use strict';

  var PLF = window.PLF;
  var el = PLF.el;

  var textoTipo = { pedido: 'Pedido de ensamblado', propuesta: 'Propuesta' };
  var textoOrigen = { manual: 'Manual', planificador: 'Planificador' };
  var textoMaterial = {
    hay: 'Hay material', compra: 'Llega compra a tiempo', posible: 'Posible: lo cubre un pedido de granel ya planificado si se termina a tiempo',
    elaborar: 'Falta elaborar granel',
    falta: 'Falta material', sinlm: 'Sin lista de materiales o sin calcular'
  };

  // Lo que se está arrastrando: clave, línea y si se puede desprogramar (tiene día).
  var arrastre = null;
  var raizVista = null;
  // Panel lateral abierto ('' o 'sinColocar') y desplazamiento de la rejilla: se
  // conservan al redibujar (tras mover, abrir un panel o cambiar de semana).
  var panelAbierto = '';
  var desplazamiento = { x: 0, y: 0 };

  function elementoTarjeta(t) {
    var tarjeta = el('div', 'plf-tab-tarjeta plf-tab-' + t.tipo + ' plf-tab-' + t.origen);
    tarjeta.draggable = true;
    tarjeta.dataset.clave = t.clave;
    if (t.clave === PLF.seleccion()) { tarjeta.classList.add('plf-elegido'); }
    tarjeta.title = textoTipo[t.tipo] + ' · ' + textoOrigen[t.origen] + (t.documento ? ' · ' + t.documento : '') +
      '\n' + t.producto + ' ' + (t.descripcion || '') +
      '\nFormato ' + (t.formato || '—') + (t.granel ? ' · Granel ' + t.granel : '') +
      (t.fechaPedido ? '\nHace falta para un pedido de venta del ' + PLF.textoFecha(t.fechaPedido) : '') +
      '\nClic: elegir · Doble clic: material y por qué · Punto: material';

    var cabecera = el('div', 'plf-tab-tarjeta-cab');
    var punto = el('span', 'plf-punto plf-tab-punto plf-mat-' + t.material);
    punto.title = (textoMaterial[t.material] || '') + '\nClic: detalle de material';
    punto.addEventListener('click', function (ev) {
      ev.stopPropagation();
      PLF.accion('detallematerial', t.clave, 'Abriendo el material…');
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
    if (t.noLlega) { tarjeta.appendChild(el('div', 'plf-tab-tarde', 'No llega al pedido del ' + PLF.textoFecha(t.fechaPedido))); }
    if (t.tarde) { tarjeta.appendChild(el('div', 'plf-tab-tarde', 'Después de su semana')); }

    // Un clic elige sin redibujar, para no perder el doble clic.
    tarjeta.addEventListener('click', function () { elegir(t.clave); });
    tarjeta.addEventListener('dblclick', function () { PLF.accion('detallematerial', t.clave, 'Buscando el material…'); });
    tarjeta.addEventListener('dragstart', function (ev) {
      // Todo lo que tiene día se puede dejar sin día (propuestas y pedidos de ensamblado, como Node).
      arrastre = { clave: t.clave, linea: t.linea, desprogramable: !!t.dia };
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

  /* Se puede soltar en la misma línea: en un día, o en «Pendiente de día» si tiene día. */
  function puedeSoltar(celda) {
    return !!arrastre && celda.dataset.linea === arrastre.linea && (celda.dataset.dia !== '' || arrastre.desprogramable);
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

  /* Línea entre dos tarjetas seguidas: amarilla si cambia el formato, azul si hay que limpiar (otro
     granel o desconocido, como los avisos de la celda) y, si coinciden, un tercio azul. */
  function anadirCambio(celda, anterior, t) {
    var textos = [];
    var clase = 'plf-tab-cambio';
    if (anterior.formato !== t.formato) {
      textos.push('Cambio de formato: ' + (anterior.formato || '—') + ' → ' + (t.formato || '—'));
      clase += ' plf-tab-formato';
    }
    if (!t.granel || anterior.granel !== t.granel) {
      textos.push('Limpieza por cambio de granel: ' + (anterior.granel || '—') + ' → ' + (t.granel || '—'));
      clase += ' plf-tab-limpieza';
    }
    if (!textos.length) { return; }
    var cambio = el('div', clase);
    cambio.title = textos.join('\n');
    celda.appendChild(cambio);
  }

  function elementoCelda(linea, dia, infoCelda) {
    var celda = el('div', 'plf-tab-celda');
    celda.dataset.linea = linea;
    celda.dataset.dia = dia ? dia.fecha : '';
    if (!dia) {
      celda.classList.add('plf-tab-pendiente');
      celda.title = 'Fabricaciones de esta semana sin día. Suelte aquí una tarjeta para dejarla sin día';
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

  /* Leyenda siempre visible encima de la rejilla: línea de la ficha (tipo) y punto (material). El
     tiempo que tardó en montarse la semana, en su tooltip. */
  function leyenda(tiempos) {
    var l = el('div', 'plf-tab-leyenda');
    if (tiempos) { l.title = 'Tiempo al montar la semana: ' + tiempos; }
    l.appendChild(PLF.boton('Elaboraciones ›', 'plf-tab-btn-elab', function () { PLF.cambiarVista('elaboraciones'); }, false,
      'Qué elaboración de granel cubre a cada fabricación de la semana'));
    l.appendChild(el('strong', '', 'Línea de la ficha:'));
    [['plf-tab-pedido plf-tab-manual', 'Pedido de ensamblado manual'],
     ['plf-tab-pedido plf-tab-planificador', 'Pedido de ensamblado del planificador'],
     ['plf-tab-propuesta plf-tab-planificador', 'Propuesta (aún sin pedido de ensamblado)']].forEach(function (x) {
      var e = el('span', 'plf-tab-leyenda-elem');
      e.appendChild(el('span', 'plf-tab-muestra ' + x[0]));
      e.appendChild(document.createTextNode(x[1]));
      l.appendChild(e);
    });
    var aviso = el('span', 'plf-tab-leyenda-elem');
    aviso.appendChild(el('span', 'plf-tab-muestra plf-tab-muestra-aviso'));
    aviso.appendChild(document.createTextNode('Celda con marco naranja: tiene avisos (⚠, p. ej. exceso de capacidad)'));
    l.appendChild(aviso);
    [['plf-tab-formato', 'Cambio de formato'], ['plf-tab-limpieza', 'Limpieza (otro granel)'],
     ['plf-tab-formato plf-tab-limpieza', 'Las dos cosas']].forEach(function (x) {
      var e = el('span', 'plf-tab-leyenda-elem');
      e.appendChild(el('span', 'plf-tab-cambio plf-tab-muestra-cambio ' + x[0]));
      e.appendChild(document.createTextNode(x[1]));
      l.appendChild(e);
    });
    l.appendChild(el('strong', 'plf-tab-leyenda-grupo', 'Punto de material:'));
    ['hay', 'compra', 'posible', 'elaborar', 'falta', 'sinlm'].forEach(function (m) {
      var e = el('span', 'plf-tab-leyenda-elem');
      e.appendChild(el('span', 'plf-punto plf-mat-' + m));
      e.appendChild(document.createTextNode(textoMaterial[m]));
      l.appendChild(e);
    });
    return l;
  }

  function listaSinColocar(sinColocar) {
    var z = el('div', 'plf-tab-sin-colocar');
    // Cuántos hay de cada motivo; el detalle completo, en la acción «Detalle sin colocar».
    var porMotivo = {};
    sinColocar.forEach(function (s) { porMotivo[s.tipoMotivo] = (porMotivo[s.tipoMotivo] || 0) + 1; });
    z.appendChild(el('div', 'plf-tab-sin-resumen', Object.keys(porMotivo).map(function (m) { return m + ': ' + porMotivo[m]; }).join(' · ')));
    var lista = el('ul');
    sinColocar.forEach(function (s) {
      var li = el('li', '', s.producto + (s.descripcion ? ' ' + s.descripcion : '') + ' · ' + PLF.numero(s.cantidad) + ' uds · ' + s.tipoMotivo + ': ' + s.motivo);
      li.dataset.clave = s.clave;
      li.title = (s.origen ? 'Origen: ' + s.origen + '\n' : '') + 'Clic: elegir · Doble clic: abrir' + (s.lineaFormato ? ' · Arrástrelo a un día de la línea ' + s.lineaFormato + ' para colocarlo' : '');
      if (s.clave === PLF.seleccion()) { li.classList.add('plf-elegido'); }
      li.addEventListener('click', function () { elegir(s.clave); });
      // Se coloca a mano arrastrándolo a su línea (la de su formato); una propuesta también a «Pendiente de día».
      if (s.lineaFormato) {
        li.draggable = true;
        li.addEventListener('dragstart', function (ev) {
          arrastre = { clave: s.clave, linea: s.lineaFormato, desprogramable: s.tipo === 'propuesta' };
          ev.dataTransfer.effectAllowed = 'move';
          ev.dataTransfer.setData('text/plain', s.clave);
          resaltarDestinos(true);
        });
        li.addEventListener('dragend', function () { resaltarDestinos(false); arrastre = null; });
      }
      li.addEventListener('dblclick', function () { PLF.accion('abrir', s.clave, 'Abriendo…'); });
      lista.appendChild(li);
    });
    z.appendChild(lista);
    return z;
  }

  /* Botón de la esquina que abre o cierra un panel lateral. */
  function botonPanel(nombre, texto, clase, titulo) {
    return PLF.boton(texto, clase + (panelAbierto === nombre ? ' plf-activa' : ''), function () {
      panelAbierto = panelAbierto === nombre ? '' : nombre;
      PLF.redibujar();
    }, false, titulo);
  }

  /* Panel a la derecha de la rejilla con lo sin colocar (se arrastra desde aquí). */
  function panel(sinColocar) {
    var p = el('div', 'plf-tab-panel');
    var cab = el('div', 'plf-tab-panel-cab');
    cab.appendChild(el('strong', '', 'Sin colocar esta semana (' + sinColocar.length + ')'));
    cab.appendChild(botonPanel(panelAbierto, '✕', 'plf-btn-icono', 'Cerrar'));
    p.appendChild(cab);
    p.appendChild(listaSinColocar(sinColocar));
    return p;
  }

  function dibujar(datos, contenedor) {
    raizVista = contenedor;
    arrastre = null;
    var lineas = datos.lineas || [];
    var dias = datos.dias || [];
    var tarjetas = datos.tarjetas || [];
    var sinColocar = datos.sinColocar || [];

    if (!lineas.length) {
      contenedor.appendChild(el('div', 'plf-vacio', 'No hay líneas de embotellado. Dé de alta las líneas en Configuración → Líneas de embotellado.'));
      return;
    }
    if (datos.conCalendario === false) {
      contenedor.appendChild(el('div', 'plf-desactualizado', datos.calendario));
    }
    if (!tarjetas.length) {
      contenedor.appendChild(el('div', 'plf-tab-pista', 'No hay fabricaciones esta semana. Cambie de semana o pulse Generar propuesta.'));
    }

    if (panelAbierto === 'sinColocar' && !sinColocar.length) { panelAbierto = ''; }

    var celdasInfo = {};
    (datos.celdas || []).forEach(function (c) { celdasInfo[c.linea + '|' + c.dia] = c; });

    // «Pendiente de día» solo es ancha si tiene algo; estrecha sigue admitiendo soltar.
    var hayPendientes = tarjetas.some(function (t) { return !t.dia; });
    var rejilla = el('div', 'plf-tab-rejilla');
    rejilla.style.gridTemplateColumns = '72px ' + (hayPendientes ? '150px' : '44px') + ' repeat(' + dias.length + ', minmax(160px, 1fr))';
    // La esquina abre el panel de lo sin colocar (si hay).
    var esquina = el('div', 'plf-tab-esquina');
    if (sinColocar.length) {
      esquina.appendChild(botonPanel('sinColocar', '⚠ ' + sinColocar.length, 'plf-tab-btn-aviso',
        sinColocar.length + ' sin colocar esta semana: ver la lista y arrastrarlas a su línea'));
    }
    rejilla.appendChild(esquina);
    var cabPendiente = el('div', 'plf-tab-cab-dia', hayPendientes ? 'Pendiente de día' : 'Pte.');
    cabPendiente.title = 'Pendiente de día: fabricaciones de esta semana sin día';
    rejilla.appendChild(cabPendiente);
    dias.forEach(function (d) {
      var h = el('div', 'plf-tab-cab-dia' + (d.laborable ? '' : ' plf-tab-cerrado') + (d.pasado ? ' plf-tab-pasado' : ''), d.etiqueta);
      h.appendChild(el('div', 'plf-tab-cab-sub', d.laborable ? (d.pasado ? 'Pasado' : 'Laborable') : 'No laborable'));
      h.title = datos.calendario || '';
      rejilla.appendChild(h);
    });

    var indiceCeldas = {};
    lineas.forEach(function (l) {
      var cab = el('div', 'plf-tab-cab-linea');
      cab.appendChild(el('div', 'plf-tab-cod-linea', l.codigo));
      if (l.descripcion) {
        cab.appendChild(el('div', 'plf-tab-desc-linea', l.descripcion));
        cab.title = l.codigo + ' · ' + l.descripcion;
      }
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

    // BC manda las tarjetas por línea, día y orden: se añaden en ese orden, con una línea
    // donde hay que cambiar de formato o limpiar (lo que no tiene día no tiene orden).
    var anterior = null;
    tarjetas.forEach(function (t) {
      var celda = indiceCeldas[t.linea + '|' + (t.dia || '')];
      if (!celda) { return; }
      if (t.dia && anterior && anterior.linea === t.linea && anterior.dia === t.dia) { anadirCambio(celda, anterior, t); }
      celda.appendChild(elementoTarjeta(t));
      anterior = t;
    });

    // La rejilla se desplaza dentro de su marco, que ocupa el resto de la pantalla (días y líneas fijos).
    var marco = el('div', 'plf-tab-marco plf-ajustar-alto');
    var desplazable = el('div', 'plf-tab-desplazable');
    desplazable.appendChild(rejilla);
    desplazable.addEventListener('scroll', function () {
      desplazamiento = { x: desplazable.scrollLeft, y: desplazable.scrollTop };
    });
    marco.appendChild(desplazable);
    if (panelAbierto) { marco.appendChild(panel(sinColocar)); }
    contenedor.appendChild(leyenda(datos.tiempos));
    contenedor.appendChild(marco);
    // Tras tomar su alto (el núcleo lo ajusta al acabar de dibujar).
    setTimeout(function () {
      desplazable.scrollLeft = desplazamiento.x;
      desplazable.scrollTop = desplazamiento.y;
    }, 0);
  }

  // Textos del punto de material y del tipo, que reutiliza la vista de elaboraciones.
  PLF.textoMaterial = textoMaterial;
  PLF.textoTipo = textoTipo;
  PLF.textoOrigen = textoOrigen;
  PLF.vistas.tablero = { titulo: 'Tablero', dibujar: dibujar };
})();
