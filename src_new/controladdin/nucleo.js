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
  var titulosVistas = { plan: 'Plan', tablero: 'Tablero', graneles: 'Graneles', insumos: 'Insumos' };
  var claveVista = 'plfVista';
  var claveOscuro = 'plfOscuro';

  var estado = {
    vista: leerPreferencia(claveVista, 'plan'),
    datos: {},
    seleccion: null,
    ocupado: false,
    esperando: false,
    mensaje: null,
    avisos: null,
    oscuro: leerPreferencia(claveOscuro, '0') === '1',
    cargado: false,
    turno: 0
  };
  if (ordenVistas.indexOf(estado.vista) < 0) { estado.vista = 'plan'; }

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
  PLF.numero = numero;
  PLF.leerFecha = leerFecha;
  PLF.textoFecha = textoFecha;

  /* Elige un elemento de la vista (o ninguno con null) y activa las acciones que lo necesitan. */
  PLF.elegir = function (clave) {
    estado.seleccion = clave || null;
    redibujarBarra();
  };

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
    guardarPreferencia(claveVista, vista);
    pedir('AlCambiarVista', [vista]);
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

  function cabecera(datos) {
    var c = el('div', 'plf-cabecera');
    var pestanas = el('div', 'plf-pestanas');
    ordenVistas.forEach(function (nombre) {
      var p = boton(tituloVista(nombre), 'plf-pestana' + (nombre === estado.vista ? ' plf-activa' : ''), function () {
        cambiarVista(nombre);
      });
      pestanas.appendChild(p);
    });
    c.appendChild(pestanas);
    var derecha = el('div', 'plf-cabecera-derecha');
    if (datos && datos.calculadoEl) {
      derecha.appendChild(el('span', 'plf-calculado', 'Plan calculado: ' + new Date(datos.calculadoEl).toLocaleString('es-ES')));
    }
    derecha.appendChild(boton(estado.oscuro ? '☀ Claro' : '☾ Oscuro', '', cambiarOscuro, false,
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

  function zonaMensaje() {
    var m = el('div', 'plf-mensaje' + (estado.mensaje ? ' plf-msg-' + estado.mensaje.tipo : ''));
    m.textContent = estado.mensaje ? estado.mensaje.texto : '';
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
    if (datos && datos.desactualizado) {
      app.appendChild(el('div', 'plf-desactualizado', 'Plan desactualizado: recalcule. Hay cambios en pedidos de ensamblado o en el stock posteriores al último cálculo.'));
    }
    app.appendChild(barra(datos));
    app.appendChild(zonaMensaje());
    app.appendChild(zonaAvisos());
    var contenedor = el('div', 'plf-contenido');
    app.appendChild(contenedor);
    raiz.appendChild(app);

    if (!datos) {
      contenedor.appendChild(el('div', 'plf-vacio', 'Cargando…'));
      return;
    }
    var vista = PLF.vistas[estado.vista];
    if (!vista || typeof vista.dibujar !== 'function') {
      contenedor.appendChild(el('div', 'plf-vacio plf-msg-error', 'La pestaña ' + estado.vista + ' no está disponible.'));
      return;
    }
    vista.dibujar(datos, contenedor);
  }

  function errorGrave(texto) {
    raiz.innerHTML = '';
    raiz.appendChild(el('div', 'plf-vacio plf-msg-error', texto));
  }

  // ---------- Procedimientos que llama BC ----------

  window.Cargar = function (vista, datos) {
    estado.cargado = true;
    try {
      var d = typeof datos === 'string' ? JSON.parse(datos) : datos;
      estado.datos[vista] = d;
      if (vista !== estado.vista) {
        estado.vista = vista;
        estado.seleccion = null;
        guardarPreferencia(claveVista, vista);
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

  /* Lo llama inicio.js: avisa a BC de que está listo y pide la pestaña guardada. */
  PLF.iniciar = function () {
    window.onerror = function (mensajeError) { errorGrave('Error en la pantalla: ' + mensajeError); };
    dibujar();
    invocar('AlListo', []);
    estado.ocupado = true;
    estado.esperando = true;
    invocar('AlCambiarVista', [estado.vista]);
    setTimeout(function () {
      if (!estado.cargado) {
        errorGrave('BC no ha enviado los datos en 30 segundos. Si BC ha mostrado un error, páselo; si no, cierre y vuelva a abrir el planificador.');
      }
    }, 30000);
  };
})();
