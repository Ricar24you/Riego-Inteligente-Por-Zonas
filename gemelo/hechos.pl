% =============================================================
% hechos.pl  -  Gemelo digital del riego por zonas (escenario reducido)
% Vocabulario base del reto (gemelo/CONTEXTO_AGENTES.md): no se renombra.
% Todos los numeros de este archivo son SUPUESTOS de ejemplo, no cifras
% reales. Las decide el estudiante (ver PROBLEMA.md, "Supuestos").
% =============================================================

% bomba/1 es dinamico porque la interfaz deja cambiar el limite.
:- dynamic bomba/1, ahora/1.
% Se llenan en las situaciones 3, 4 y 5 (aun no se usan).
:- dynamic lectura/4, orden/3, evento/4.
:- discontiguous zona/2, requiere/2, prioridad/2.

% ahora(Minuto): minutos desde el inicio de la ventana nocturna.
% Es un hecho, no el reloj del sistema, para que las respuestas se repitan.
ahora(0).

% ventana(Inicio, Fin): minuto 0 equivale a las 22:00, 480 = 06:00.
ventana(0, 480).

% bomba(MaxZonasSimultaneas)
bomba(3).

% zona(Zona, Ramal): dos zonas del mismo ramal no riegan juntas.
zona(z1, a).   zona(z2, a).
zona(z3, b).   zona(z4, b).
zona(z5, c).   zona(z6, c).

% requiere(Zona, Minutos): dosis pendiente esta noche.
requiere(z1, 45).   requiere(z2, 30).
requiere(z3, 60).   requiere(z4, 45).
requiere(z5, 60).   requiere(z6, 45).

% prioridad(Zona, Nivel): alta | media | baja, la fija el dueno.
% No se usa en la Situacion 1; entra en la Situacion 2.
prioridad(z1, alta).    prioridad(z2, alta).
prioridad(z3, media).   prioridad(z4, media).
prioridad(z5, alta).    prioridad(z6, baja).
