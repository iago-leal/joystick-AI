/*
  Tela do editor de atalhos. Só desenha o estado que chega do joystick-AI (`EditorPage`) e devolve cada clique como
  pedido (`EditorRequest`); nenhuma regra de atalho fica aqui. Nunca monta marcação a partir de texto.
*/
(function () {
  'use strict';

  var $ = function (id) { return document.getElementById(id); };
  var state = null;
  var groupShown = null;      // grupo de teclas aberto na montagem
  var recording = false;
  var confirming = null;      // 'restore' ou 'modifier'
  var tab = 'shortcuts';      // ou 'palette'
  var dragged = null;         // item da paleta sendo arrastado
  var selection = '';         // botão e camada do último desenho

  function post(message) { window.webkit.messageHandlers.editor.postMessage(JSON.stringify(message)); }
  function send(op, fields) { post(Object.assign({ op: op }, fields || {})); }

  function node(tag, options, children) {
    var element = document.createElement(tag);
    options = options || {};
    if (options.text !== undefined) { element.textContent = options.text; }
    if (options.className) { element.className = options.className; }
    if (options.disabled) { element.disabled = true; }
    if (options.key) { element.setAttribute('data-key', options.key); }
    if (tag === 'button') { element.type = 'button'; }
    if (options.pressed !== undefined) { element.setAttribute('aria-pressed', String(options.pressed)); }
    if (options.onClick) { element.addEventListener('click', options.onClick); }
    (children || []).forEach(function (child) { if (child) { element.appendChild(child); } });
    return element;
  }

  function button(text, onClick, options) {
    return node('button', Object.assign({ text: text, onClick: onClick, key: text }, options || {}));
  }

  function field(key, value, placeholder, onInput) {
    var input = node('input', { key: key });
    input.type = 'text';
    input.value = value;
    input.placeholder = placeholder;
    input.setAttribute('aria-label', placeholder);
    input.addEventListener('input', function () { onInput(input.value); });
    return input;
  }

  function choices(options, op, prefix) {
    return node('div', { className: 'row' }, options.map(function (option) {
      return button(option.name, function () { send(op, { id: option.id }); },
        { className: option.selected ? 'selected' : '', pressed: option.selected, key: prefix + option.id });
    }));
  }

  function toggle(text, on, onClick) {
    return button(text, onClick, { className: 'toggle' + (on ? ' on' : ''), pressed: on });
  }

  /* Redesenha sem perder o foco do teclado nem a rolagem. */
  function replace(container, children) {
    var active = document.activeElement;
    var caret = active && active.tagName === 'INPUT' ? active.selectionStart : null;
    var key = active && container.contains(active) ? active.getAttribute('data-key') : null;
    var top = container.scrollTop;
    container.replaceChildren.apply(container, children.filter(Boolean));
    container.scrollTop = top;
    if (key) {
      var again = Array.prototype.find.call(container.querySelectorAll('[data-key]'), function (item) {
        return item.getAttribute('data-key') === key;
      });
      if (again) {
        again.focus({ preventScroll: true });
        if (caret !== null && again.tagName === 'INPUT') { again.setSelectionRange(caret, caret); }
      }
    }
  }

  /* ---------- painel ---------- */

  function modifierSection(panel) {
    if (confirming === 'modifier') {
      return [
        node('p', { text: 'A camada deste botão e as ações dela serão removidas.' }),
        node('div', { className: 'row' }, [
          button('Cancelar', function () { confirming = null; draw(); }),
          button('Remover', function () { confirming = null; send('setModifier', { on: false }); }, { className: 'primary' })
        ])
      ];
    }
    var parts = [toggle('Este botão é modificador', panel.isModifier, function () {
      if (panel.isModifier) { confirming = 'modifier'; draw(); } else { send('setModifier', { on: true }); }
    })];
    if (panel.isModifier) {
      parts.push(node('p', { text: 'Enquanto segurado, mantém apertadas:' }), choices(panel.heldKeys, 'toggleHeldKey', 'held-'));
    }
    return parts;
  }

  function chordSection(chord) {
    var names = chord.groups.map(function (group) { return group.name; });
    if (names.indexOf(groupShown) < 0) {
      var own = chord.groups.find(function (group) { return group.keys.some(function (key) { return key.selected; }); });
      groupShown = (own || chord.groups[0]).name;
    }
    var shown = chord.groups.find(function (group) { return group.name === groupShown; });
    return [
      node('div', { className: 'row' }, [
        node('span', { className: 'chord', text: chord.display }),
        button(recording ? 'Aperte as teclas…' : 'Gravar pelo teclado', function () { recording = !recording; draw(); },
          { className: recording ? 'selected' : '', key: 'record' })
      ]),
      recording ? node('p', { className: 'quiet', text: 'Atalhos que o Omarchy já usa, como Super+Espaço, não chegam aqui. Monte-os abaixo.' }) : null,
      toggle('Repetir enquanto segurado', chord.repeats, function () { send('setRepeat', { on: !chord.repeats }); }),
      node('h2', { text: 'Montar' }),
      choices(chord.modifiers, 'toggleChordModifier', 'mod-'),
      node('div', { className: 'row' }, names.map(function (name) {
        return button(name, function () { groupShown = name; draw(); },
          { className: 'toggle' + (name === groupShown ? ' on' : ''), pressed: name === groupShown });
      })),
      choices(shown.keys, 'pickKey', 'key-')
    ];
  }

  function textSection(text) {
    var input = field('text', text.text, 'Texto que o botão vai digitar', function (value) { send('setText', { text: value }); });
    return [input, toggle('Apertar Enter no fim', text.pressEnter, function () { send('setPressEnter', { on: !text.pressEnter }); })];
  }

  function drawPanel(panel) {
    var parts = [node('h1', { text: panel.title })];
    panel.problems.forEach(function (problem) { parts.push(node('p', { className: 'problem', text: problem })); });
    if (panel.fixed) {
      parts.push(node('p', { text: panel.fixed }));
    } else {
      parts = parts.concat(modifierSection(panel));
      if (panel.kinds.length) { parts.push(choices(panel.kinds, 'setKind', 'kind-')); }
      if (panel.inherited) { parts.push(node('p', { text: panel.inherited })); }
      if (panel.chord) { parts = parts.concat(chordSection(panel.chord)); }
      if (panel.system) { parts.push(choices(panel.system, 'setSystem', 'system-')); }
      if (panel.text) { parts = parts.concat(textSection(panel.text)); }
      if (panel.hasForbiddenAction) {
        parts.push(button('Remover a ação deste botão na camada', function () { send('removeAction'); }, { className: 'primary' }));
      }
      if (panel.note) { parts.push(node('p', { className: 'quiet', text: panel.note })); }
    }
    replace($('panel'), parts);
  }

  /* ---------- paleta ---------- */

  function paletteRow(item, index, count) {
    var label = field('label-' + index, item.label, 'Rótulo (opcional)', function (value) { send('setPaletteLabel', { index: index, text: value }); });
    var text = field('text-' + index, item.text, 'Texto digitado', function (value) { send('setPaletteText', { index: index, text: value }); });
    label.classList.add('label');
    text.classList.add('text');
    var grip = node('span', { className: 'grip', text: '≡' });
    grip.draggable = true;
    grip.title = 'Arraste para mudar de lugar';
    var enter = toggle('Enter', item.pressEnter, function () { send('setPaletteEnter', { index: index, on: !item.pressEnter }); });
    enter.setAttribute('data-key', 'enter-' + index);
    var act = function (symbol, title, op, fields, disabled) {
      var element = button(symbol, function () { send(op, fields); }, { disabled: disabled, key: title + index });
      element.title = title;
      element.setAttribute('aria-label', title);
      return element;
    };
    var row = node('div', { className: 'item' + (item.problems.length ? ' bad' : '') }, [
      grip, node('span', { className: 'number', text: String(index + 1) }), label, text, enter,
      act('↑', 'Mover para cima', 'movePaletteItem', { index: index, to: index - 1 }, index === 0),
      act('↓', 'Mover para baixo', 'movePaletteItem', { index: index, to: index + 1 }, index === count - 1),
      act('✕', 'Remover', 'removePaletteItem', { index: index })
    ].concat(item.problems.map(function (problem) { return node('span', { className: 'problem', text: problem }); })));
    grip.addEventListener('dragstart', function (event) {
      dragged = index;
      event.dataTransfer.setData('text/plain', String(index));
      event.dataTransfer.effectAllowed = 'move';
    });
    grip.addEventListener('dragend', function () { dragged = null; });
    row.addEventListener('dragover', function (event) {
      if (dragged === null) { return; }
      event.preventDefault();
      row.classList.add('over');
    });
    row.addEventListener('dragleave', function () { row.classList.remove('over'); });
    row.addEventListener('drop', function (event) {
      event.preventDefault();
      row.classList.remove('over');
      if (dragged !== null && dragged !== index) { send('movePaletteItem', { index: dragged, to: index }); }
      dragged = null;
    });
    return row;
  }

  function drawPalette(palette) {
    var count = palette.items.length;
    replace($('palette'), [
      node('p', { className: 'quiet', text: palette.note }),
      node('div', { className: 'row' }, [
        node('span', { text: count + ' de ' + palette.limit + ' itens' }),
        button('Incluir no topo', function () { send('insertPaletteItem', { index: 0 }); })
      ])
    ].concat(palette.items.map(function (item, index) { return paletteRow(item, index, count); }), [
      node('div', { className: 'row' }, [button('Incluir no fim', function () { send('insertPaletteItem', { index: count }); })])
    ]));
  }

  /* ---------- figura ---------- */

  function drawFigure() {
    var page = $('figure').contentWindow;
    if (!state || !page || !page.figure) { return; }
    // Permite quebrar a linha depois de cada «+» do acorde.
    var buttons = state.figure.buttons.map(function (item) {
      return Object.assign({}, item, { summary: item.summary.replace(/\+(?=\S)/g, '+​') });
    });
    page.figure.render(Object.assign({}, state.figure, { buttons: buttons }));
  }

  $('figure').addEventListener('load', function () {
    var inner = $('figure').contentDocument;
    ['../theme.css', '../figure-theme.css'].forEach(function (href) {
      var link = inner.createElement('link');
      link.rel = 'stylesheet';
      link.href = href;
      inner.head.appendChild(link);
    });
    drawFigure();
  });

  /* A figura tem 830 × 620 px fixos; aqui ela encolhe ou cresce para caber. */
  function fit() {
    if (tab !== 'shortcuts') { return; }
    var narrow = window.innerWidth < 1000;
    document.body.classList.toggle('narrow', narrow);
    var room = narrow ? window.innerWidth - 40 : window.innerWidth * 0.57;
    var scale = room / 830;
    if (!narrow) { scale = Math.min(scale, Math.max(0.5, document.querySelector('main').clientHeight / 620)); }
    $('figure').style.transform = 'scale(' + scale + ')';
    $('figure-box').style.width = 830 * scale + 'px';
    $('figure-box').style.height = 620 * scale + 'px';
  }
  window.addEventListener('resize', fit);

  /* ---------- tela ---------- */

  function drawFooter() {
    var parts;
    if (confirming === 'restore') {
      parts = [
        node('span', { text: 'Voltar todos os botões ao padrão e gravar agora?' }),
        button('Cancelar', function () { confirming = null; draw(); }),
        button('Restaurar e gravar', function () { confirming = null; send('restoreDefaults'); }, { className: 'primary' })
      ];
    } else {
      var count = state.problemCount;
      parts = [
        button('Salvar', function () { send('save'); }, { className: 'primary', disabled: !state.canSave }),
        button('Descartar', function () { send('discard'); }, { disabled: !state.dirty }),
        count ? node('span', { className: 'problem', text: count === 1 ? '1 problema impede salvar' : count + ' problemas impedem salvar' })
          : state.dirty ? node('span', { className: 'quiet', text: 'Alterações não salvas' }) : null,
        button('Restaurar padrão', function () { confirming = 'restore'; draw(); }, { className: 'right' })
      ];
    }
    replace($('footer'), parts);
  }

  function draw() {
    var now = state.panel.button + ' ' + state.figure.layer;
    if (now !== selection) {
      selection = now;
      groupShown = null;
      recording = false;
      if (state.identifying) { tab = 'shortcuts'; }
      if (confirming === 'modifier') { confirming = null; }
      $('panel').scrollTop = 0;
    }
    if (!state.panel.chord) { recording = false; }
    replace($('tabs'), [['shortcuts', 'Atalhos'], ['palette', 'Paleta']].map(function (item) {
      return button(item[1], function () { tab = item[0]; draw(); }, { className: tab === item[0] ? 'selected' : '', pressed: tab === item[0] });
    }));
    $('layers').hidden = document.querySelector('main').hidden = tab !== 'shortcuts';
    $('palette').hidden = tab !== 'palette';
    replace($('layers'), [node('span', { text: 'Camada' }), choices(state.layers, 'selectLayer', 'layer-')]);
    $('charge').textContent = state.charge.text;
    $('charge').className = state.charge.low ? 'low' : '';
    $('identify').classList.toggle('on', state.identifying);
    $('identify').setAttribute('aria-pressed', String(state.identifying));
    $('identify').textContent = state.identifying ? 'Aperte um botão do controle' : 'Identificar pelo controle';
    replace($('notices'), state.notices.map(function (notice) {
      return node('div', { className: 'notice' + (notice.isError ? ' error' : '') }, [node('span', { text: notice.text })].concat(
        notice.actions.map(function (action) {
          return button(action.title, function () { send(action.op); }, { className: action.primary ? 'primary' : '' });
        })));
    }));
    if (tab === 'palette') { drawPalette(state.palette); } else { drawPanel(state.panel); }
    drawFooter();
    drawFigure();
    fit();
  }

  $('identify').addEventListener('click', function () { send('identify', { on: !state.identifying }); });
  $('start').addEventListener('click', function () { post({ start: true }); });
  document.addEventListener('contextmenu', function (event) { event.preventDefault(); });

  /* ---------- gravação pelo teclado ---------- */

  var KEYS = {
    Minus: 'minus', Equal: 'equal', BracketLeft: 'leftBracket', BracketRight: 'rightBracket', Backslash: 'backslash',
    Semicolon: 'semicolon', Quote: 'quote', Comma: 'comma', Period: 'period', Slash: 'slash', Backquote: 'grave',
    Enter: 'return', NumpadEnter: 'return', Tab: 'tab', Space: 'space', Backspace: 'delete', Delete: 'forwardDelete', Escape: 'escape',
    ArrowUp: 'upArrow', ArrowDown: 'downArrow', ArrowLeft: 'leftArrow', ArrowRight: 'rightArrow',
    Home: 'home', End: 'end', PageUp: 'pageUp', PageDown: 'pageDown'
  };

  function keyName(code) {
    var match = /^(?:Key([A-Z])|Digit([0-9])|(F(?:[1-9]|1[0-2])))$/.exec(code);
    if (match) { return (match[1] || match[2] || match[3]).toLowerCase(); }
    return Object.prototype.hasOwnProperty.call(KEYS, code) ? KEYS[code] : null;
  }

  window.addEventListener('keydown', function (event) {
    if (!recording) { return; }
    event.preventDefault();
    event.stopPropagation();
    var name = keyName(event.code);
    if (!name || event.repeat) { return; }
    var modifiers = [];
    if (event.ctrlKey) { modifiers.push('control'); }
    if (event.altKey) { modifiers.push('option'); }
    if (event.shiftKey) { modifiers.push('shift'); }
    if (event.metaKey) { modifiers.push('command'); }
    recording = false;
    groupShown = null;
    send('recordChord', { id: name, modifiers: modifiers });
  }, true);
  /* Espaço e Enter também acionam o botão em foco ao soltar. */
  window.addEventListener('keyup', function (event) { if (recording) { event.preventDefault(); } }, true);

  window.editor = {
    receive: function (page) { state = page; $('offline').hidden = true; $('app').hidden = false; draw(); },
    offline: function () { state = null; $('app').hidden = true; $('offline').hidden = false; },
    selectButton: function (id) { send('selectButton', { id: id }); }
  };
  post({ ready: true });
}());
