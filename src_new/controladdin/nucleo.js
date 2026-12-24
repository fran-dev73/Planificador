/* Núcleo del planificador de fábrica: pestañas, barra de periodo y de acciones, aviso de plan
   desactualizado, mensajes, avisos y utilidades comunes.
   Cada pestaña se registra en otro fichero:
     PLF.vistas[nombre] = { titulo: 'Plan', dibujar: function (datos, contenedor) { ... } };
   «datos» es el JSON que manda BC (sobre común + datos de la vista) y «contenedor» el div donde
   la vista se dibuja. La vista usa PLF.elegir(clave) para marcar el elemento elegido, que activa
   las acciones que lo necesitan, y PLF.accion / PLF.mover para pedir cambios a BC. */
(function () {
  'use strict';

  // BC crea el div controlAddIn; si aún no existe, se crea para no quedar en blanco.
  var raiz = document.getElementById('controlAddIn');
  if (!raiz) {
    raiz = document.createElement('div');
    raiz.id = 'controlAddIn';
    (document.body || document.documentElement).appendChild(raiz);
  }

  var PLF = window.PLF = window.PLF || {};
  PLF.vistas = PLF.vistas || {};

  var ordenVistas = ['plan', 'tablero', 'graneles', 'insumos'];
  var titulosVistas = { plan: 'Plan', tablero: 'Tablero', graneles: 'Graneles', insumos: 'Insumos', elaboraciones: 'Elaboraciones' };
  // Vistas que no tienen pestaña propia: se abren desde otra, que queda marcada.
  var pestanaDe = { elaboraciones: 'tablero' };
  var claveOscuro = 'plfOscuro';

  var estado = {
    // Se abre sin pestaña: no se calcula nada hasta que se elige una.
    vista: '',
    datos: {},
    seleccion: null,
    ocupado: false,
    esperando: false,
    mensaje: null,
    avisos: null,
    oscuro: leerPreferencia(claveOscuro, '0') === '1',
    turno: 0
  };

  // ---------- Utilidades para las vistas ----------

  function el(etiquetaHtml, clase, texto) {
    var e = document.createElement(etiquetaHtml);
    if (clase) { e.className = clase; }
    if (texto !== undefined && texto !== null) { e.textContent = texto; }
    return e;
  }

  function invocar(nombre, argumentos) {
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(nombre, argumentos || []);
  }

  function leerPreferencia(clave, porDefecto) {
    try {
      var valor = window.localStorage.getItem(clave);
      return valor === null ? porDefecto : valor;
    } catch (e) {
      return porDefecto;
    }
  }

  function guardarPreferencia(clave, valor) {
    try { window.localStorage.setItem(clave, valor); } catch (e) { /* sin almacenamiento: dura hasta cerrar */ }
  }

  /* Número con formato español; decimales por defecto 0. */
  function numero(valor, decimales) {
    var d = decimales === undefined ? 0 : decimales;
    return Number(valor || 0).toLocaleString('es-ES', { minimumFractionDigits: 0, maximumFractionDigits: d });
  }

  /* De «aaaa-mm-dd» a fecha de JavaScript (hora local). */
  function leerFecha(texto) {
    if (!texto) { return null; }
    var p = String(texto).split('-');
    return new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]));
  }

  var nombresDia = ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'];

  /* De «aaaa-mm-dd» a «lun 22/12». */
  function textoFecha(texto) {
    var f = leerFecha(texto);
    if (!f) { return ''; }
    return nombresDia[f.getDay()] + ' ' + f.getDate() + '/' + (f.getMonth() + 1);
  }

  PLF.el = el;
  PLF.boton = boton;
  PLF.numero = numero;
  PLF.leerFecha = leerFecha;
  PLF.textoFecha = textoFecha;

  /* Los marcos con desplazamiento propio (clase plf-ajustar-alto) ocupan lo que queda de pantalla
     por debajo de ellos: tras dibujar la vista y al cambiar el tamaño. */
  PLF.ajustarAlto = function () {
    var marcos = raiz.querySelectorAll('.plf-ajustar-alto');
    for (var i = 0; i < marcos.length; i++) {
      marcos[i].style.maxHeight = Math.max(240, window.innerHeight - marcos[i].getBoundingClientRect().top - 8) + 'px';
    }
  };
  window.addEventListener('resize', PLF.ajustarAlto);

  /* Elige un elemento de la vista (o ninguno con null) y activa las acciones que lo necesitan. */
  PLF.elegir = function (clave) {
    estado.seleccion = clave || null;
    redibujarBarra();
  };

  /* Abre otra vista (también las que no tienen pestaña, como elaboraciones) en la misma semana. */
  PLF.cambiarVista = function (vista) { cambiarVista(vista); };

  PLF.seleccion = function () {
    return estado.seleccion;
  };

  /* Pide a BC una acción de la vista actual con la clave dada. */
  PLF.accion = function (id, clave, textoEspera) {
    pedir('AlAccion', [estado.vista, id, clave || ''], textoEspera);
  };

  /* Pide a BC mover una fabricación del tablero. Día vacío: quitarle el día. */
  PLF.mover = function (clave, linea, dia, posicion) {
    pedir('AlMover', [clave, linea || '', dia || '', posicion || 0], 'Moviendo…');
  };

  /* Vuelve a dibujar la vista actual con los datos que ya tiene. */
  PLF.redibujar = function () {
    dibujar();
  };

  // ---------- Peticiones a BC ----------

  function pedir(nombre, argumentos, textoEspera) {
    if (estado.ocupado) { return; }
    estado.ocupado = true;
    estado.esperando = true;
    estado.mensaje = { texto: textoEspera || 'Cargando…', tipo: 'info' };
    dibujar();
    // Si BC da un error no llega respuesta: se vuelven a habilitar los botones pasado un rato.
    var turno = ++estado.turno;
    setTimeout(function () {
      if (estado.ocupado && turno === estado.turno) {
        estado.ocupado = false;
        estado.esperando = false;
        estado.mensaje = null;
        dibujar();
      }
    }, 20000);
    invocar(nombre, argumentos);
  }

  function cambiarVista(vista) {
    if (vista === estado.vista || estado.ocupado) { return; }
    estado.vista = vista;
    estado.seleccion = null;
    estado.avisos = null;
    pedir('AlCambiarVista', [vista], 'Cargando ' + tituloVista(vista).toLowerCase() + '…');
  }

  function navegar(fecha) {
    estado.seleccion = null;
    pedir('AlNavegar', [estado.vista, fecha || '']);
  }

  function cambiarOscuro() {
    estado.oscuro = !estado.oscuro;
    guardarPreferencia(claveOscuro, estado.oscuro ? '1' : '0');
    dibujar();
  }

  // ---------- Dibujo ----------

  function boton(texto, clase, alPulsar, desactivado, titulo) {
    var b = el('button', 'plf-btn' + (clase ? ' ' + clase : ''), texto);
    b.type = 'button';
    b.disabled = !!desactivado || estado.ocupado;
    if (titulo) { b.title = titulo; }
    b.addEventListener('click', alPulsar);
    return b;
  }

  function tituloVista(nombre) {
    var vista = PLF.vistas[nombre];
    return vista && vista.titulo ? vista.titulo : titulosVistas[nombre];
  }

  /* Cabecera en una sola fila: pestañas, barra de periodo y acciones, fecha del cálculo y modo oscuro. */
  function cabecera(datos) {
    var c = el('div', 'plf-cabecera');
    var pestanas = el('div', 'plf-pestanas');
    ordenVistas.forEach(function (nombre) {
      var p = boton(tituloVista(nombre), 'plf-pestana' + (nombre === (pestanaDe[estado.vista] || estado.vista) ? ' plf-activa' : ''), function () {
        cambiarVista(nombre);
      });
      pestanas.appendChild(p);
    });
    c.appendChild(pestanas);
    if (estado.vista) { c.appendChild(barra(datos)); }
    var derecha = el('div', 'plf-cabecera-derecha');
    if (datos && datos.calculadoEl) {
      var calculado = new Date(datos.calculadoEl);
      var fecha = el('span', 'plf-calculado', 'Calculado ' + calculado.toLocaleString('es-ES', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' }));
      fecha.title = 'Plan calculado: ' + calculado.toLocaleString('es-ES');
      derecha.appendChild(fecha);
    }
    derecha.appendChild(boton(estado.oscuro ? '☀' : '☾', 'plf-btn-icono', cambiarOscuro, false,
      estado.oscuro ? 'Pasar a modo claro' : 'Pasar a modo oscuro'));
    c.appendChild(derecha);
    return c;
  }

  function barra(datos) {
    var b = el('div', 'plf-barra');
    b.id = 'plf-barra';
    var periodo = (datos && datos.periodo) || {};
    var nav = el('div', 'plf-nav');
    nav.appendChild(boton('‹', 'plf-btn-icono', function () { navegar(periodo.anterior); }, !periodo.anterior, 'Anterior'));
    nav.appendChild(el('span', 'plf-periodo', periodo.etiqueta || ''));
    nav.appendChild(boton('›', 'plf-btn-icono', function () { navegar(periodo.siguiente); }, !periodo.siguiente, 'Siguiente'));
    var selector = el('input', 'plf-fecha');
    selector.type = 'date';
    selector.value = periodo.desde || '';
    selector.title = 'Ir al periodo de este día';
    selector.disabled = estado.ocupado;
    selector.addEventListener('change', function () { if (selector.value) { navegar(selector.value); } });
    nav.appendChild(selector);
    nav.appendChild(boton('Hoy', '', function () { navegar(''); }, false, 'Ir al periodo de hoy'));
    b.appendChild(nav);

    var acciones = el('div', 'plf-acciones');
    ((datos && datos.acciones) || []).forEach(function (a) {
      var falta = a.requiereSeleccion && !estado.seleccion;
      acciones.appendChild(boton(a.texto, a.requiereSeleccion ? '' : 'plf-btn-principal', function () {
        PLF.accion(a.id, a.requiereSeleccion ? estado.seleccion : '', a.texto + '…');
      }, falta, falta ? 'Elija primero un elemento con un clic' : a.texto));
    });
    b.appendChild(acciones);
    return b;
  }

  function redibujarBarra() {
    var actual = document.getElementById('plf-barra');
    if (actual) { actual.parentNode.replaceChild(barra(estado.datos[estado.vista]), actual); }
  }

  /* Aviso de espera: círculo girando y el texto debajo. */
  function espera(texto) {
    var e = el('div', 'plf-espera');
    e.appendChild(el('span', 'plf-girando'));
    e.appendChild(el('span', '', texto));
    return e;
  }

  /* Mientras se espera a BC el texto va con el círculo sobre el contenido, no en la barra. */
  function zonaMensaje() {
    var conMensaje = estado.mensaje && !estado.esperando;
    var m = el('div', 'plf-mensaje' + (conMensaje ? ' plf-msg-' + estado.mensaje.tipo : ''));
    m.textContent = conMensaje ? estado.mensaje.texto : '';
    return m;
  }

  function zonaAvisos() {
    var z = el('div', 'plf-avisos');
    if (estado.avisos === null) { return z; }
    if (!estado.avisos.length) {
      z.className = 'plf-avisos plf-avisos-ok';
      z.textContent = 'Hecho sin avisos.';
      return z;
    }
    z.className = 'plf-avisos plf-avisos-alerta';
    z.appendChild(el('strong', '', 'Avisos:'));
    var lista = el('ul');
    estado.avisos.forEach(function (a) {
      var texto = typeof a === 'string' ? a : a.texto;
      var donde = [];
      if (a && a.linea) { donde.push(a.linea); }
      if (a && a.dia) { donde.push(textoFecha(a.dia)); }
      lista.appendChild(el('li', '', (donde.length ? donde.join(' · ') + ': ' : '') + texto));
    });
    z.appendChild(lista);
    return z;
  }

  function dibujar() {
    try {
      dibujarTodo();
    } catch (e) {
      errorGrave('La pantalla no se ha podido dibujar: ' + (e && e.message ? e.message : e));
    }
  }

  function dibujarTodo() {
    raiz.innerHTML = '';
    raiz.classList.toggle('plf-oscuro', estado.oscuro);
    var datos = estado.datos[estado.vista];
    var app = el('div', 'plf-app');
    app.appendChild(cabecera(datos));
    if (!estado.vista) {
      app.appendChild(el('div', 'plf-vacio', 'Elija una pestaña para empezar.'));
      raiz.appendChild(app);
      return;
    }
    if (datos && datos.desactualizado) {
      app.appendChild(el('div', 'plf-desactualizado', 'Plan desactualizado: recalcule. Hay cambios en pedidos de ensamblado o en el stock posteriores al último cálculo.'));
    }
    app.appendChild(zonaMensaje());
    app.appendChild(zonaAvisos());
    var zona = el('div', 'plf-zona');
    var contenedor = el('div', 'plf-contenido' + (estado.ocupado && datos ? ' plf-atenuado' : ''));
    zona.appendChild(contenedor);
    if (estado.esperando || !datos) {
      var texto = (estado.esperando && estado.mensaje && estado.mensaje.texto) || 'Cargando ' + tituloVista(estado.vista).toLowerCase() + '…';
      var capa = el('div', 'plf-capa-espera');
      capa.appendChild(espera(texto));
      zona.appendChild(capa);
    }
    app.appendChild(zona);
    raiz.appendChild(app);

    if (!datos) { return; }
    var vista = PLF.vistas[estado.vista];
    if (!vista || typeof vista.dibujar !== 'function') {
      contenedor.appendChild(el('div', 'plf-vacio plf-msg-error', 'La pestaña ' + estado.vista + ' no está disponible.'));
      return;
    }
    vista.dibujar(datos, contenedor);
    PLF.ajustarAlto();
  }

  function errorGrave(texto) {
    raiz.innerHTML = '';
    raiz.appendChild(el('div', 'plf-vacio plf-msg-error', texto));
  }

  // ---------- Procedimientos que llama BC ----------

  window.Cargar = function (vista, datos) {
    try {
      var d = typeof datos === 'string' ? JSON.parse(datos) : datos;
      estado.datos[vista] = d;
      if (vista !== estado.vista) {
        estado.vista = vista;
        estado.seleccion = null;
      }
      estado.ocupado = false;
      if (estado.esperando) {
        estado.mensaje = null;
        estado.esperando = false;
      }
      dibujar();
    } catch (e) {
      errorGrave('No se han podido leer los datos de BC: ' + (e && e.message ? e.message : e));
    }
  };

  window.MostrarMensaje = function (texto, tipo) {
    estado.ocupado = false;
    estado.esperando = false;
    estado.mensaje = texto ? { texto: texto, tipo: tipo || 'info' } : null;
    dibujar();
  };

  window.MostrarAvisos = function (avisos) {
    estado.ocupado = false;
    estado.avisos = avisos || [];
    dibujar();
  };

  // ---------- Arranque ----------

  /* Lo llama inicio.js: avisa a BC de que está listo. */
  PLF.iniciar = function () {
    window.onerror = function (mensajeError) { errorGrave('Error en la pantalla: ' + mensajeError); };
    dibujar();
    // BC no calcula nada al abrir; si la pantalla se vuelve a montar, BC devuelve lo que tenía.
    invocar('AlListo', []);
  };
})();
