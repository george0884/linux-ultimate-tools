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
          marcados: 'ℹ En la demo no se instala ni se quita nada: en tu equipo, el script seguiría con lo marcado.', chau: ['¡Gracias por usar Linux Ultimate Tools!', '¡Nos vemos! Que la PC te ande joya', '¡Chau, che! Cualquier cosa, acá estamos'] },
    en: { opcion: 'Option', invalida: '❌ Invalid option', salir: 'Press Enter to open it again',
          cerrada: 'This option changes your system: it does not open in the demo. Install it to use it.',
          web: '🌐 It would open this very website in the browser 😉', nada: 'ℹ Nothing runs in the demo: on your computer, the script would do this.',
          volver: '🔙 Back', enter: '📌 Press Enter to go back...', marcar: '✍ Numbers to tick (0 or Enter = back): ', si: 'y = yes', no: 'n = no', sn: '✍ (y/n, 0 = back): ',
          marcados: 'ℹ Nothing is installed or removed in the demo: on your computer, the script would go on with what you ticked.', espanol: 'ℹ This screen is still in Spanish: the script is being translated in stages.', chau: ['Thanks for using Linux Ultimate Tools!', 'See you! May your PC run great', 'Bye, che! We\'re here if you need anything'] }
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
      var t = soloTexto(l), m = t.match(/^\s*(\d+|L)\)/) || t.match(/^\s*\[\s*(\d+)\] \[/);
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
      if (op === 'mate' || op === '🧉') { var b = document.getElementById('mate'); if (b) b.click(); return; }
      if (DEMO[op]) return entrar(op);
      if (op === '24') return mostrar(idioma === 'en' ? DEMO.menu_en : DEMO.menu, TXT[idioma].web, 'c');
      if (/^\d+$/.test(op) && +op >= 1 && +op <= 25) return cerrada(op);
    } else if (donde === 'idioma') {
      if (op === '1') idioma = 'es';
      if (op === '2') idioma = 'en';
      if (op === '0' || op === '1' || op === '2') return menu();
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
