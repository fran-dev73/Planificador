/* Tablero de fabricación: filas = líneas, columnas = Pendiente + días de la semana. */
(function () {
  var root = document.getElementById('controlAddIn');
  var board = null;
  var dragKey = null;
  var dragLine = null;

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) { e.className = cls; }
    if (text !== undefined && text !== null) { e.textContent = text; }
    return e;
  }

  function invoke(name, args) {
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(name, args);
  }

  function fmtQty(q) {
    return Number(q).toLocaleString('es-ES', { maximumFractionDigits: 0 });
  }

  var kindLabel = { order: 'Pedido', proposal: 'Propuesta', need: 'Necesidad MPS' };
  var originLabel = { manual: 'Forzada', planner: 'Planificador' };
  var materialLabel = { ok: 'Hay material', incoming: 'Llega compra a tiempo', elaborate: 'Falta elaborar granel', short: 'Falta material', none: 'Sin lista de materiales' };

  function cardElement(c) {
    var card = el('div', 'pln-card pln-' + c.kind + ' pln-' + c.origin);
    card.draggable = true;
    card.dataset.key = c.key;
    card.dataset.line = c.line;
    card.title = kindLabel[c.kind] + ' · ' + originLabel[c.origin] + (c.doc ? ' · ' + c.doc : '') +
      '\n' + c.item + ' ' + c.description + '\nFormato ' + c.format + (c.bulk ? ' · Granel ' + c.bulk : '') +
      '\nDoble clic: abrir · Punto: material';

    var head = el('div', 'pln-card-head');
    var dot = el('span', 'pln-dot pln-mat-' + c.material);
    dot.title = materialLabel[c.material] + (c.material === 'none' ? '' : '\nSe pueden fabricar ' + c.canAtDate + ' a fecha y ' + c.canWithReceipts + ' con recepciones');
    dot.addEventListener('click', function (ev) { ev.stopPropagation(); invoke('OnOpenMaterial', [c.key]); });
    head.appendChild(dot);
    head.appendChild(el('span', 'pln-item', c.item));
    head.appendChild(el('span', 'pln-badge', c.kind === 'order' ? originLabel[c.origin] : kindLabel[c.kind]));
    card.appendChild(head);
    card.appendChild(el('div', 'pln-desc', c.description));
    var foot = el('div', 'pln-card-foot');
    foot.appendChild(el('span', '', fmtQty(c.qty) + ' uds'));
    foot.appendChild(el('span', '', c.minutes + ' min'));
    card.appendChild(foot);
    if (c.late) { card.appendChild(el('div', 'pln-late', 'Después de su semana')); }

    card.addEventListener('dblclick', function () { invoke('OnOpenCard', [c.key]); });
    card.addEventListener('dragstart', function (ev) {
      dragKey = c.key;
      dragLine = c.line;
      ev.dataTransfer.effectAllowed = 'move';
      ev.dataTransfer.setData('text/plain', c.key);
      setTimeout(function () { card.classList.add('pln-dragging'); }, 0);
      highlightRow(c.line, true);
    });
    card.addEventListener('dragend', function () {
      card.classList.remove('pln-dragging');
      highlightRow(dragLine, false);
      dragKey = null;
      dragLine = null;
    });
    return card;
  }

  function highlightRow(line, on) {
    var cells = root.querySelectorAll('.pln-cell');
    for (var i = 0; i < cells.length; i++) {
      var ok = cells[i].dataset.line === line && cells[i].dataset.day !== '';
      cells[i].classList.toggle('pln-drop-ok', on && ok);
      cells[i].classList.toggle('pln-drop-no', on && !ok);
    }
  }

  function dropIndex(cell, y) {
    var cards = cell.querySelectorAll('.pln-card:not(.pln-dragging)');
    for (var i = 0; i < cards.length; i++) {
      var r = cards[i].getBoundingClientRect();
      if (y < r.top + r.height / 2) { return i; }
    }
    return cards.length;
  }

  function cellElement(lineCode, day) {
    var cell = el('div', 'pln-cell');
    cell.dataset.line = lineCode;
    cell.dataset.day = day ? day.date : '';
    if (!day) {
      cell.classList.add('pln-pending');
    } else {
      if (day.capacity <= 0) { cell.classList.add('pln-closed'); }
      if (day.past) { cell.classList.add('pln-past'); }
      cell.addEventListener('dragover', function (ev) {
        if (dragKey && dragLine === lineCode) { ev.preventDefault(); ev.dataTransfer.dropEffect = 'move'; }
      });
      cell.addEventListener('drop', function (ev) {
        ev.preventDefault();
        if (!dragKey || dragLine !== lineCode) { return; }
        var key = dragKey;
        invoke('OnMove', [key, lineCode, day.date, dropIndex(cell, ev.clientY)]);
      });
    }
    return cell;
  }

  function render() {
    root.innerHTML = '';
    if (!board) { return; }
    var wrap = el('div', 'pln-board');
    var banner = el('div', 'pln-banner');
    banner.id = 'pln-banner';
    wrap.appendChild(banner);

    var grid = el('div', 'pln-grid');
    grid.style.gridTemplateColumns = '120px 190px repeat(' + board.days.length + ', minmax(170px, 1fr))';
    grid.appendChild(el('div', 'pln-corner', board.weekLabel));
    grid.appendChild(el('div', 'pln-dayhead', 'Pendiente de día'));
    board.days.forEach(function (d) {
      var h = el('div', 'pln-dayhead' + (d.capacity <= 0 ? ' pln-closed' : ''), d.label);
      h.appendChild(el('div', 'pln-cap', d.capacity > 0 ? d.capacity + ' min' : 'No laborable'));
      grid.appendChild(h);
    });

    var cellIndex = {};
    board.lines.forEach(function (l) {
      var lh = el('div', 'pln-linehead');
      lh.appendChild(el('div', 'pln-linecode', l.code));
      lh.appendChild(el('div', 'pln-linename', l.name));
      grid.appendChild(lh);
      var pending = cellElement(l.code, null);
      grid.appendChild(pending);
      cellIndex[l.code + '|'] = pending;
      board.days.forEach(function (d) {
        var c = cellElement(l.code, d);
        var load = el('div', 'pln-load');
        c.appendChild(load);
        grid.appendChild(c);
        cellIndex[l.code + '|' + d.date] = c;
      });
    });

    var used = {};
    board.cards.forEach(function (c) {
      var cell = cellIndex[c.line + '|' + c.day];
      if (!cell) { return; }
      cell.appendChild(cardElement(c));
      if (c.day) { used[c.line + '|' + c.day] = (used[c.line + '|' + c.day] || 0) + c.minutes; }
    });

    board.lines.forEach(function (l) {
      board.days.forEach(function (d) {
        var cell = cellIndex[l.code + '|' + d.date];
        var u = used[l.code + '|' + d.date] || 0;
        var load = cell.querySelector('.pln-load');
        if (d.capacity > 0) {
          var pct = Math.round(u * 100 / d.capacity);
          load.textContent = u + ' / ' + d.capacity + ' min (' + pct + '%)';
          load.classList.toggle('pln-over', u > d.capacity);
          var bar = el('div', 'pln-bar');
          var fill = el('div', 'pln-fill' + (u > d.capacity ? ' pln-over' : ''));
          fill.style.width = Math.min(pct, 100) + '%';
          bar.appendChild(fill);
          load.appendChild(bar);
        } else if (u > 0) {
          load.textContent = u + ' min en día no laborable';
          load.classList.add('pln-over');
        }
      });
    });

    (board.cellWarnings || []).forEach(function (w) {
      var cell = cellIndex[w.line + '|' + w.day];
      if (!cell) { return; }
      cell.classList.add('pln-warn');
      cell.title = (cell.title ? cell.title + '\n' : '') + w.text;
    });

    wrap.appendChild(grid);
    var legend = el('div', 'pln-legend');
    [['pln-order pln-manual', 'Pedido forzado'], ['pln-order pln-planner', 'Pedido del planificador'],
     ['pln-proposal pln-planner', 'Propuesta de secuenciación (sin crear)'], ['pln-need pln-planner', 'Necesidad MPS sin día']]
      .forEach(function (x) {
        var item = el('span', 'pln-legend-item');
        item.appendChild(el('span', 'pln-swatch ' + x[0]));
        item.appendChild(document.createTextNode(x[1]));
        legend.appendChild(item);
      });
    [['ok', 'Hay material'], ['incoming', 'Llega compra'], ['elaborate', 'Falta elaborar'], ['short', 'Falta material'], ['none', 'Sin L.M.']].forEach(function (x) {
      var item = el('span', 'pln-legend-item');
      item.appendChild(el('span', 'pln-dot pln-mat-' + x[0]));
      item.appendChild(document.createTextNode(x[1]));
      legend.appendChild(item);
    });
    wrap.appendChild(legend);
    root.appendChild(wrap);
  }

  window.LoadBoard = function (data) {
    board = data;
    render();
  };

  window.ShowWarnings = function (warnings) {
    var banner = document.getElementById('pln-banner');
    if (!banner) { return; }
    banner.innerHTML = '';
    if (!warnings || !warnings.length) {
      banner.className = 'pln-banner pln-banner-ok';
      banner.textContent = 'Movimiento hecho sin avisos.';
      return;
    }
    banner.className = 'pln-banner pln-banner-warn';
    banner.appendChild(el('strong', '', 'Avisos del movimiento:'));
    var ul = el('ul');
    warnings.forEach(function (w) { ul.appendChild(el('li', '', w)); });
    banner.appendChild(ul);
  };
})();
