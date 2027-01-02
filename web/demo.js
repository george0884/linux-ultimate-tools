// Demo del menú en la web: pantallas reales del script (demo-pantallas.js), sin ejecutar nada.
// Se escribe el número y Enter, o se toca la opción. Sin JavaScript, la sección muestra el menú quieto.
(function () {
  var term = document.getElementById('demo-terminal');
  if (!term || typeof DEMO === 'undefined') return;
  var pantalla = term.querySelector('.demo-pantalla');
  var linea = term.querySelector('.demo-linea');
  var entrada = term.querySelector('input');
  var pregunta = term.querySelector('.demo-pregunta');
  var aviso = term.querySelector('.demo-aviso');
  var idioma = document.documentElement.lang === 'en' ? 'en' : 'es', donde = 'menu';
  var TXT = {
    es: { opcion: 'Opción', invalida: '❌ Opción inválida', salir: 'Presiona Enter para volver a abrirlo',
          cerrada: 'Esta opción cambia tu sistema: en la demo no se abre. Instálalo para usarla.',
          web: '🌐 Abriría esta misma web en el navegador 😉', nada: 'ℹ En la demo no se ejecuta nada: en tu equipo, el script haría esto.',
          volver: '🔙 Volver', enter: '📌 Presiona Enter para volver...', marcar: '✍ Números para marcar (0 o Enter = volver): ', si: 's = sí', no: 'n = no', sn: '✍ (s/n, 0 = volver): ',
          marcados: 'ℹ En la demo no se instala ni se quita nada: en tu equipo, el script seguiría con lo marcado.',
          tema: '✓ Colores cambiados en la demo: en tu equipo quedan guardados para todo el script.', chau: ['¡Gracias por usar Linux Ultimate Tools!', '¡Nos vemos! Que la PC te ande joya', '¡Chau, che! Cualquier cosa, acá estamos'] },
    en: { opcion: 'Option', invalida: '❌ Invalid option', salir: 'Press Enter to open it again',
          cerrada: 'This option changes your system: it does not open in the demo. Install it to use it.',
          web: '🌐 It would open this very website in the browser 😉', nada: 'ℹ Nothing runs in the demo: on your computer, the script would do this.',
          volver: '🔙 Back', enter: '📌 Press Enter to go back...', marcar: '✍ Numbers to tick (0 or Enter = back): ', si: 'y = yes', no: 'n = no', sn: '✍ (y/n, 0 = back): ',
          marcados: 'ℹ Nothing is installed or removed in the demo: on your computer, the script would go on with what you ticked.',
          tema: '✓ Colors changed in the demo: on your computer they are saved for the whole script.', espanol: 'ℹ This screen is still in Spanish: the script is being translated in stages.', chau: ['Thanks for using Linux Ultimate Tools!', 'See you! May your PC run great', 'Bye, che! We\'re here if you need anything'] }
  };
  // El texto de un pedazo de pantalla, sin etiquetas (lo da el navegador: no se ejecuta ni se inserta nada)
  var lector = window.DOMParser ? new DOMParser() : null;
  function soloTexto(html) {
    return lector ? lector.parseFromString('<pre>' + html + '</pre>', 'text/html').body.textContent : '';
  }
  function esc(t) { return t.replace(/&/g, '&amp;').replace(/</g, '&lt;'); }
  // Cada línea con "N)" se puede tocar
  function lineas(html) {
    return html.split('\n').map(function (l) {
      var t = soloTexto(l), m = t.match(/^\s*(\d+|L|T)\)/) || t.match(/^\s*\[\s*(\d+)\] \[/);
      return m ? '<span class="demo-op" data-op="' + m[1] + '">' + l + '</span>' : l;
    }).join('\n');
  }
  function maximo(html) {
    var n = 0, re = /^\s*(?:(\d+)\)|\[\s*(\d+)\] \[)/gm, t = soloTexto(html), m;
    while ((m = re.exec(t))) n = Math.max(n, +(m[1] || m[2]));
    return n;
  }
  // Tipo de pantalla: «sn» (pregunta sí/no al final), «lista» (para marcar) o «menu» (opciones numeradas)
  function tipo(html) {
    var t = soloTexto(html).trim(), u = t.split('\n').pop();
    if (/\((s\/n|y\/n)[^)]*\):?\s*$/.test(u)) return 'sn';
    if (/^\s*\[\s*\d+\] \[/m.test(t)) return 'lista';
    return 'menu';
  }
  var actual = '', clase_ = '';
  function mostrar(html, avisoTexto, clase) {
    actual = html;
    var tp = donde === 'chau' ? 'chau' : tipo(html), cuerpo = html, preg;
    if (tp === 'sn') {
      preg = TXT[idioma].sn;
      cuerpo = html + '\n\n  <span class="demo-op" data-op="s"><span class="c">[' + esc(TXT[idioma].si) +
        ']</span></span>   <span class="demo-op" data-op="n"><span class="c">[' + esc(TXT[idioma].no) + ']</span></span>';
    } else if (tp === 'lista') preg = TXT[idioma].marcar;
    else if (tp === 'chau') preg = TXT[idioma].salir + ' ';
    else if (!maximo(html) && donde !== 'menu') preg = TXT[idioma].enter + ' ';
    else preg = '🔢 ' + TXT[idioma].opcion + ' (0-' + maximo(html) + '): ';
    pantalla.innerHTML = lineas(cuerpo);
    pregunta.textContent = preg;
    aviso.textContent = avisoTexto || '';
    aviso.className = 'demo-aviso ' + (clase || '');
    term.scrollTop = 0;
  }
  var pila = [];
  function menu() { donde = 'menu'; pila = []; mostrar(idioma === 'en' ? DEMO.menu_en : DEMO.menu); }
  function pantallaDe(n) { return (idioma === 'en' && DEMO[n + '_en']) || DEMO[n]; }
  function sub(n) { donde = n; mostrar(pantallaDe(n), idioma === 'en' && !DEMO[n + '_en'] ? TXT.en.espanol : '', 'd'); }
  function entrar(n) { pila.push(donde); sub(n); }
  function atras() { var p = pila.pop(); if (!p || p === 'menu') return menu(); sub(p); }
  // Marca o desmarca los números de una lista (como el script: se escriben los que se quieren cambiar)
  function marcar(nums) {
    var hubo = false;
    nums.forEach(function (n) {
      var re = new RegExp('(\\[\\s*' + n + '\\](?:<[^>]+>)*\\s*\\[)([ x])(\\])');
      if (re.test(actual)) { hubo = true; actual = actual.replace(re, function (_, a, b, c) { return a + (b === 'x' ? ' ' : 'x') + c; }); }
    });
    if (hubo) mostrar(actual);
    return hubo;
  }
  function cerrada(n) {
    donde = 'cerrada';
    mostrar('<span class="y">🔒 ' + esc(TXT[idioma].cerrada) + '</span>\n\n  <span class="c"> 0)</span> ' + TXT[idioma].volver);
  }
  function idiomas() {
    donde = 'idioma';
    mostrar('<span class="c">🌐 Idioma / Language</span>\n\n' +
      '  <span class="c"> 1)</span> Español' + (idioma === 'es' ? '  ✓' : '') + '\n' +
      '  <span class="c"> 2)</span> English' + (idioma === 'en' ? '  ✓' : '') + '\n\n' +
      '  <span class="c"> 0)</span> ' + (idioma === 'en' ? '↩️ Back' : '↩️ Volver'));
  }
  // Opción T: los colores del script. Los mismos temas que el script (DEMO.temas sale de él); en la demo cambian
  // los colores de esta terminal mientras la página está abierta
  var T = DEMO.temas, tema = 'clasico', elegido = {};
  var CLASICO = { bg: '#16161e', fg: '#c0caf5', r: '#f7768e', g: '#9ece6a', y: '#e0af68', bl: '#7aa2f7', p: '#bb9af7', c: '#7dcfff' };
  function c256(n) {
    var v = [0, 95, 135, 175, 215, 255], b = ['#000', '#cd0000', '#00cd00', '#cdcd00', '#0000ee', '#cd00cd', '#00cdcd', '#e5e5e5',
      '#7f7f7f', '#f00', '#0f0', '#ff0', '#5c5cff', '#f0f', '#0ff', '#fff'], g;
    n = +n;
    if (n < 16) return b[n];
    if (n < 232) { n -= 16; return 'rgb(' + v[Math.floor(n / 36)] + ',' + v[Math.floor(n / 6) % 6] + ',' + v[n % 6] + ')'; }
    g = 8 + (n - 232) * 10;
    return 'rgb(' + g + ',' + g + ',' + g + ')';
  }
  function fila(lista, id) { for (var i = 0; i < lista.length; i++) if (lista[i][0] === id) return lista[i]; return null; }
  // Los colores de un tema, igual que ut_theme_apply en el script (null: los de siempre)
  function paleta(spec) {
    var t = fila(T.temas, spec), x, f, l, m, claro, fg, a, gris = CLASICO.fg;
    if (t) spec = t[3];
    if (spec === 'monocromo') return { r: gris, g: gris, y: gris, bl: gris, p: gris, c: gris, negrita: true };
    if (spec === 'contraste') return { bg: c256(16), fg: c256(15), r: c256(196), g: c256(46), y: c256(226), bl: c256(45), p: c256(207), c: c256(51), negrita: true };
    x = spec.split(' '); f = fila(T.fondos, x[0]); l = fila(T.letras, x[1]); m = fila(T.matices, x[2]);
    if (!f || !l || !m) return null;
    claro = f[4] === '1'; fg = l[3] || (f[3] ? (claro ? 235 : 252) : ''); a = (claro ? m[4] : m[3]).split(' ');
    return { bg: f[3] ? c256(f[3]) : '', fg: fg ? c256(fg) : '', r: c256(claro ? 160 : 203), g: c256(claro ? 28 : 114),
             y: c256(claro ? 136 : 221), c: c256(a[0]), bl: c256(a[1]), p: c256(a[2]) };
  }
  function aplicar(spec) {
    var p = paleta(spec);
    ['bg', 'fg', 'r', 'g', 'y', 'bl', 'p', 'c'].forEach(function (k) {
      if (p && p[k]) term.style.setProperty('--t-' + k, p[k]); else term.style.removeProperty('--t-' + k);
    });
    term.classList.toggle('demo-negrita', !!(p && p.negrita));
    tema = spec;
  }
  // Una muestra del tema con sus propios colores
  function muestra(spec) {
    var p = paleta(spec) || CLASICO, fg = p.fg || CLASICO.fg, w = T.txt[idioma].muestra;
    function s(col, txt, b) { return '<span style="color:' + (col || fg) + (b ? ';font-weight:700' : '') + '">' + txt + '</span>'; }
    return '<span style="background:' + (p.bg || CLASICO.bg) + ';color:' + fg + '"> ' + s(p.c, esc(w[0]), true) + ' ' +
      s(p.bl, esc(w[1])) + ' ' + s(p.p, esc(w[2])) + ' ' + esc(w[3]) + ' ' + s(p.g, '✓') + ' ' + s(p.y, '⚠', true) + ' ' +
      s(p.r, '✗', p.negrita) + ' </span>';
  }
  // Rellena hasta n lugares (Array.from cuenta la bandera y los acentos como en la terminal)
  function pad(t, n) { return t + new Array(Math.max(1, n - Array.from(t).length + 1)).join(' '); }
  function num(i) { return '  <span class="c">' + (i < 10 ? ' ' : '') + i + ')</span> '; }
  function volver() { return '\n' + num(0) + (idioma === 'en' ? '↩️ Back' : '↩️ Volver'); }
  function temas(avisoTexto) {
    var x = T.txt[idioma], w = Array.from(x.titulo).length + 1, izq = Math.floor((66 - w) / 2), h;
    donde = 'temas';
    h = '<span class="c b">╔' + new Array(67).join('═') + '╗\n║' + new Array(izq + 1).join(' ') + esc(x.titulo) +
      new Array(66 - izq - w + 1).join(' ') + '║\n╚' + new Array(67).join('═') + '╝</span>\n\n  ' + esc(x.expl1) + '\n  ' +
      esc(x.expl2) + '\n\n';
    T.temas.forEach(function (t, i) {
      h += num(i + 1) + esc(pad(idioma === 'en' ? t[2] : t[1], 34)) + ' ' + muestra(t[0]) + (tema === t[0] || tema === t[3] ? ' ✓' : '') + '\n';
    });
    h += '\n' + num(T.temas.length + 1) + esc(x.pers) + (/ /.test(tema) && !T.temas.some(function (t) { return t[3] === tema; }) ? ' ✓' : '') + '\n' + volver();
    mostrar(h, avisoTexto, 'g');
  }
  function paso(k) {
    var lista = [T.fondos, T.letras, T.matices][k - 1], h = '<span class="c b">' + esc(T.txt[idioma]['paso' + k]) + '</span>\n\n';
    donde = 'paso' + k;
    lista.forEach(function (r, i) {
      var spec = k === 1 ? r[0] + ' auto celeste' : k === 2 ? elegido.f + ' ' + r[0] + ' celeste' : elegido.f + ' ' + elegido.l + ' ' + r[0];
      h += num(i + 1) + esc(pad(idioma === 'en' ? r[2] : r[1], 30)) + ' ' + muestra(spec) + '\n';
    });
    mostrar(h + volver());
  }
  function confirmar() {
    var x = T.txt[idioma], f = fila(T.fondos, elegido.f), l = fila(T.letras, elegido.l);
    donde = 'confirma';
    mostrar('  ' + esc(x.asi) + ' ' + muestra(elegido.f + ' ' + elegido.l + ' ' + elegido.m) + '\n\n' +
      (f[3] && l[4] && f[4] === l[4] ? '  <span class="y">⚠ ' + esc(x.casi) + '</span>\n\n' : '') + esc(x.usar) + (idioma === 'en' ? ' (y/n):' : ' (s/n):'));
  }
  function chau() {
    donde = 'chau';
    var f = TXT[idioma].chau[Math.floor(Math.random() * 3)];
    mostrar('\n<span class="g">✅ ' + esc(f) + '</span> 🧉\n  <span class="d">' +
      (idioma === 'en' ? 'Found it useful? Give it a ⭐ at' : '¿Te sirvió? Dale una ⭐ en') + ' github.com/george0884/linux-ultimate-tools</span>\n');
  }
  function elegir(op) {
    op = String(op).trim();
    if (donde === 'chau') return menu();
    if (donde === 'menu') {
      if (op === '0') return chau();
      if (/^l$/i.test(op)) return idiomas();
      if (/^t$/i.test(op)) return temas();
      if (op === 'mate' || op === '🧉') { var b = document.getElementById('mate'); if (b) b.click(); return; }
      if (DEMO[op]) return entrar(op);
      if (op === '24') return mostrar(idioma === 'en' ? DEMO.menu_en : DEMO.menu, TXT[idioma].web, 'c');
      if (/^\d+$/.test(op) && +op >= 1 && +op <= 25) return cerrada(op);
    } else if (donde === 'idioma') {
      if (op === '1') idioma = 'es';
      if (op === '2') idioma = 'en';
      if (op === '0' || op === '1' || op === '2') return menu();
    } else if (donde === 'temas') {
      if (op === '0' || op === '') return menu();
      if (/^\d+$/.test(op) && +op >= 1 && +op <= T.temas.length) { aplicar(T.temas[+op - 1][0]); return temas(TXT[idioma].tema); }
      if (+op === T.temas.length + 1) { elegido = {}; return paso(1); }
    } else if (/^paso/.test(donde)) {
      var k = +donde.slice(4), lista = [T.fondos, T.letras, T.matices][k - 1];
      if (op === '0' || op === '') return temas();
      if (/^\d+$/.test(op) && +op >= 1 && +op <= lista.length) {
        elegido['flm'.charAt(k - 1)] = lista[+op - 1][0];
        return k < 3 ? paso(k + 1) : confirmar();
      }
    } else if (donde === 'confirma') {
      if (/^(s|si|sí|y|yes)$/i.test(op)) { aplicar(elegido.f + ' ' + elegido.l + ' ' + elegido.m); return temas(TXT[idioma].tema); }
      if (/^(n|no|0|)$/i.test(op)) return temas();
    } else if (donde === 'cerrada') {
      if (op === '0') return menu();
    } else {
      var tp = tipo(actual);
      if (tp === 'sn') {
        if (/^(s|si|sí|y|yes)$/i.test(op)) return mostrar(actual, TXT[idioma].nada, 'y');
        if (/^(n|no|0|)$/i.test(op)) return atras();
      } else if (tp === 'lista') {
        if (op === '0') return atras();
        if (op === '') return /\[x\]/.test(actual) ? mostrar(actual, TXT[idioma].marcados, 'y') : atras();
        var nums = op.split(/[\s,]+/).filter(function (x) { return /^\d+$/.test(x); });
        if (nums.length && marcar(nums)) return;
      } else {
        if (op === '0' || op === '') return atras();
        if (DEMO[donde + '.' + op]) return entrar(donde + '.' + op);
        if (/^\d+$/.test(op) && +op <= maximo(actual)) return mostrar(actual, TXT[idioma].nada, 'y');
      }
    }
    aviso.textContent = TXT[idioma].invalida;
    aviso.className = 'demo-aviso r';
  }
  entrada.addEventListener('keydown', function (e) {
    if (e.key === 'Enter') { e.preventDefault(); var v = entrada.value; entrada.value = ''; elegir(v); }
  });
  term.addEventListener('click', function (e) {
    var op = e.target.closest && e.target.closest('.demo-op');
    if (op) elegir(op.getAttribute('data-op'));
    else if (donde === 'chau') elegir('');
    if (!window.getSelection || !String(window.getSelection())) entrada.focus({ preventScroll: true });
  });
  linea.hidden = false;
  menu();
})();
