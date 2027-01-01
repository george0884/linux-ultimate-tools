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
          volver: '🔙 Volver', chau: ['¡Gracias por usar Linux Ultimate Tools!', '¡Nos vemos! Que la PC te ande joya', '¡Chau, che! Cualquier cosa, acá estamos'] },
    en: { opcion: 'Option', invalida: '❌ Invalid option', salir: 'Press Enter to open it again',
          cerrada: 'This option changes your system: it does not open in the demo. Install it to use it.',
          web: '🌐 It would open this very website in the browser 😉', nada: 'ℹ Nothing runs in the demo: on your computer, the script would do this.',
          volver: '🔙 Back', espanol: 'ℹ This screen is still in Spanish: the script is being translated in stages.', chau: ['Thanks for using Linux Ultimate Tools!', 'See you! May your PC run great', 'Bye, che! We\'re here if you need anything'] }
  };
  function esc(t) { return t.replace(/&/g, '&amp;').replace(/</g, '&lt;'); }
  // Cada línea con "N)" se puede tocar
  function lineas(html) {
    return html.split('\n').map(function (l) {
      var m = l.replace(/<[^>]+>/g, '').match(/^\s*(\d+|L)\)/);
      return m ? '<span class="demo-op" data-op="' + m[1] + '">' + l + '</span>' : l;
    }).join('\n');
  }
  function maximo(html) {
    var n = 0, re = /^\s*(\d+)\)/gm, t = html.replace(/<[^>]+>/g, ''), m;
    while ((m = re.exec(t))) n = Math.max(n, +m[1]);
    return n;
  }
  function mostrar(html, avisoTexto, clase) {
    pantalla.innerHTML = lineas(html);
    pregunta.textContent = donde === 'chau' ? TXT[idioma].salir + ' ' : '🔢 ' + TXT[idioma].opcion + ' (0-' + maximo(html) + '): ';
    aviso.textContent = avisoTexto || '';
    aviso.className = 'demo-aviso ' + (clase || '');
    term.scrollTop = 0;
  }
  function menu() { donde = 'menu'; mostrar(idioma === 'en' ? DEMO.menu_en : DEMO.menu); }
  function pantallaDe(n) { return (idioma === 'en' && DEMO[n + '_en']) || DEMO[n]; }
  function sub(n) { donde = n; mostrar(pantallaDe(n), idioma === 'en' && !DEMO[n + '_en'] ? TXT.en.espanol : '', 'd'); }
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
      if (DEMO[op]) return sub(op);
      if (op === '24') return mostrar(idioma === 'en' ? DEMO.menu_en : DEMO.menu, TXT[idioma].web, 'c');
      if (/^\d+$/.test(op) && +op >= 1 && +op <= 25) return cerrada(op);
    } else if (donde === 'idioma') {
      if (op === '1') idioma = 'es';
      if (op === '2') idioma = 'en';
      if (op === '0' || op === '1' || op === '2') return menu();
    } else {
      if (op === '0') return menu();
      if (donde !== 'cerrada' && /^\d+$/.test(op) && +op <= maximo(pantallaDe(donde))) return mostrar(pantallaDe(donde), TXT[idioma].nada, 'y');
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
