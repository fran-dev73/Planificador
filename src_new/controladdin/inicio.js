/* Arranque del planificador. BC titula el marco del control como «Complemento»: se le pone el
   nombre de la página (si el navegador lo permite), y el núcleo avisa a BC y pide la pestaña guardada. */
document.title = 'Planificador de fábrica';
try {
  if (window.frameElement) { window.frameElement.title = document.title; }
} catch (e) { /* Marco de otro origen: se queda el título de BC. */ }
PLF.iniciar();
