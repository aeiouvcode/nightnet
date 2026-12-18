/* A keyboard user must be able to reach every control this game has, and a sighted touch user must
 * see no change.
 *
 * The keys already work: main.gd reads WASD and the arrow keys for movement, Space for shooting,
 * M for mute, and Space or Enter to start. What was missing is that a screen reader, and a
 * keyboard user who does not already know the bindings, had exactly one element to land on - the
 * canvas - and no way to find the controls by name.
 *
 * This is a visually hidden strip of buttons, one per control, each of which sends the real key
 * events the game already listens for. It is not a second input path: it presses the same keys a
 * keyboard user would, so nothing can drift from the game's own behaviour. The strip is clipped to
 * a single pixel and absolutely positioned, so it takes no space and paints nothing.
 *
 * The buttons are real <button> elements, so Tab reaches them, Enter and Space activate them, and
 * each carries a name a screen reader can read.
 */
(function () {
  var CONTROLS = [
    { name: 'Start game', code: 'Space', key: ' ', hold: 60 },
    { name: 'Move up', code: 'KeyW', key: 'w', hold: 450 },
    { name: 'Move down', code: 'KeyS', key: 's', hold: 450 },
    { name: 'Move left', code: 'KeyA', key: 'a', hold: 450 },
    { name: 'Move right', code: 'KeyD', key: 'd', hold: 450 },
    { name: 'Shoot, hold to charge and release', code: 'Space', key: ' ', hold: 350 },
    { name: 'Mute', code: 'KeyM', key: 'm', hold: 60 }
  ];

  function press(code, key, hold) {
    // --noforward is the negative control: the button keeps its stop and its name and forwards
    // nothing, which is the failure this whole file exists to catch.
    if (window.__kbNoForward) { (window.__kbNoForwarded = window.__kbNoForwarded || []).push(code); return; }
    // THE TARGET IS THE CANVAS, because that is where the engine listens: index.js registers its
    // key handlers with GodotEventListeners.add(GodotConfig.canvas, "keydown"/"keyup") and on the
    // hidden IME element, and nowhere else - there is no listener on window or document. An event
    // dispatched on window therefore never reaches the game at all, and dispatching it on both
    // window and document delivered it twice to anything that did listen on window. One event, on
    // the canvas, bubbling, is what a real key press looks like.
    var target = document.getElementById('canvas') || document.body;
    var down = new KeyboardEvent('keydown', { code: code, key: key, bubbles: true, cancelable: true });
    target.dispatchEvent(down);
    setTimeout(function () {
      var up = new KeyboardEvent('keyup', { code: code, key: key, bubbles: true, cancelable: true });
      target.dispatchEvent(up);
    }, hold);
  }

  function build() {
    var host = document.createElement('div');
    host.id = 'kb-controls';
    host.setAttribute('role', 'group');
    host.setAttribute('aria-label', 'Game controls');
    host.style.cssText = 'position:absolute;width:1px;height:1px;margin:-1px;padding:0;border:0;' +
      'overflow:hidden;clip:rect(0 0 0 0);clip-path:inset(50%);white-space:nowrap;';
    CONTROLS.forEach(function (c) {
      var b = document.createElement('button');
      b.type = 'button';
      b.textContent = c.name;
      b.setAttribute('aria-label', c.name);
      b.addEventListener('click', function (e) { e.stopPropagation(); press(c.code, c.key, c.hold); });
      host.appendChild(b);
    });
    // Placed BEFORE the canvas on purpose: the engine keeps Tab inside the canvas once it has
    // focus, so a strip appended after it would be unreachable. First in the document, a keyboard
    // user meets the controls before the canvas can take the key.
    document.body.insertBefore(host, document.body.firstChild);
  }

  // The engine keeps Tab inside the canvas once it has focus: measured, the keydown reaches the
  // page with defaultPrevented true and focus never moves, so a keyboard user who lands on the
  // canvas cannot leave it. This hands Tab back to the control strip while the canvas has focus.
  // Capture phase, so it runs before the engine's own handler.
  addEventListener('keydown', function (e) {
    if (e.key !== 'Tab') return;
    var cv = document.getElementById('canvas');
    if (!cv || document.activeElement !== cv) return;
    var bs = document.querySelectorAll('#kb-controls button');
    if (!bs.length) return;
    e.preventDefault();
    e.stopPropagation();
    (e.shiftKey ? bs[bs.length - 1] : bs[0]).focus();
  }, true);

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', build);
  else build();
})();
