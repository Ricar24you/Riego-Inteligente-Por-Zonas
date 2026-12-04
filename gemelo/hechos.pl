% =============================================================
% hechos.pl  -  Gemelo digital del riego por zonas (escenario reducido)
% Vocabulario base del reto (gemelo/CONTEXTO_AGENTES.md): no se renombra.
% Todos los numeros de este archivo son SUPUESTOS de ejemplo, no cifras
% reales (ver SUPUESTOS.md). Del problema original solo vienen: bomba de
% 3 zonas a la vez, ventana de 8 horas y ETo de ~2 a ~7-8 mm/dia.
%
% Estos hechos son la "noche normal". Las otras noches (ola de calor,
% valvula atorada, fuga, lluvia, apagon) estan en escenarios.pl y solo
% cambian los hechos dinamicos de este archivo.
% =============================================================

% Hechos que cambian de una noche a otra.
:- dynamic ahora/1, ventana/2, bomba/1, requiere/2, prioridad/2.
:- dynamic eto/2, lectura/4, orden/3, evento/4.
:- dynamic dosis_programada/2, reclamo/1.
:- discontiguous zona/2, requiere/2, prioridad/2, cultivo/2, dueno/2.

% ---------- Vocabulario base ----------------------------------

% ahora(Minuto): minutos desde el inicio de la ventana nocturna.
% Es un hecho, no el reloj del sistema, para que las respuestas se repitan.
ahora(0).

% ventana(Inicio, Fin): minuto 0 = 22:00, minuto 480 = 06:00 (8 horas).
ventana(0, 480).

% bomba(MaxZonasSimultaneas)
bomba(3).

% zona(Zona, Ramal): dos zonas del mismo ramal no riegan juntas.
zona(z1, a).   zona(z2, a).
zona(z3, b).   zona(z4, b).
zona(z5, c).   zona(z6, c).

% requiere(Zona, Minutos): dosis pendiente esta noche, medida con la
% ETo de referencia. La dosis real de hoy sale de dosis/2 (reglas.pl).
requiere(z1, 45).   requiere(z2, 30).
requiere(z3, 60).   requiere(z4, 45).
requiere(z5, 60).   requiere(z6, 45).

% prioridad(Zona, Nivel): alta | media | baja, la fija el dueno.
prioridad(z1, alta).    prioridad(z2, alta).
prioridad(z3, media).   prioridad(z4, media).
prioridad(z5, alta).    prioridad(z6, baja).

% rango(Variable, Minimo, Maximo): lo fisicamente posible.
% Una lectura fuera de rango es imposible y nunca mueve una decision.
rango(caudal,  0, 100).    % litros por minuto en la linea
rango(humedad, 0, 100).    % porcentaje de humedad del suelo
rango(lluvia,  0, 200).    % mm en el pluviometro

% lectura/4, orden/3 y evento/4: en la noche normal no hay ninguno.

% ---------- Hechos agregados (permitido por el reto) ----------

% eto(Cual, MmPorDia). ETc = ETo x Kc; con Kc fijo por zona, la dosis
% de hoy es requiere x ETo(hoy) / ETo(referencia).
eto(referencia, 5).
eto(hoy, 5).

% Hora real del minuto 0 (solo para mostrar horas).
hora_ventana(22, 0).

% Datos del predio.
cultivo(z1, chile).                  dueno(z1, dueno_1).
cultivo(z2, tomate).                 dueno(z2, dueno_1).
cultivo(z3, hortaliza_trasplantada). dueno(z3, dueno_2).
cultivo(z4, arbol_joven).            dueno(z4, dueno_3).
cultivo(z5, vivero).                 dueno(z5, dueno_3).
cultivo(z6, nogal).                  dueno(z6, dueno_2).
cubierta(z5).                        % zona bajo cubierta (vivero)

% Umbrales.
caudal_por_zona(20).      % L/min que pasa por una valvula abierta
tolerancia_caudal(8).     % L/min de diferencia que todavia es normal
sube_humedad(5).          % puntos de humedad que cuentan como "subio"
recorte_minimo(15).       % menos de 15 min de riego no sirve
desfase_relojes(5, 10).   % el servidor va de 5 a 10 min adelante del
                          % controlador; el valor exacto no se sabe

% Regla de desempate, declarada una vez para todas las noches:
% a igual prioridad riega primero la zona de MENOR dosis (asi se completa
% a mas zonas); si tambien empatan, el orden del nombre (z1 antes que z2).
desempate(menor_dosis).
