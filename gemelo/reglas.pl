% =============================================================
% reglas.pl  -  Reglas del gemelo digital del riego por zonas
%
% Indice
%   0. Utilidades: dosis, prioridad, horas, hipotesis
%   1. Situacion 1 - La noche que si cabe (calendario)
%   2. Situacion 2 - El programa no cabe (a quien se le falla)
%   3. Situacion 3 - Valvula atorada, fuga o no se sabe
%   4. Situacion 4 - Lluvia por zona
%   5. Situacion 5 - Se fue la luz (cuanto rego de verdad)
%   6. Lo que ocupa la bomba ahora (une 3 y 5 con 1 y 2)
%   7. Contrato: decide/3 y situacion/3
%   8. Las cinco preguntas
%   9. Condiciones con tres resultados (para la interfaz)
%  10. Escenarios (noches de prueba)
%
% Ninguna regla usa el reloj del sistema: "ahora" es el hecho ahora/1.
% =============================================================
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate)).
:- consult(hechos).
:- consult(escenarios).

:- discontiguous situacion/3, que_falta/2.

% =============================================================
% 0. UTILIDADES
% =============================================================

% Dosis de hoy: ETc = ETo x Kc. Con Kc fijo, escala con ETo(hoy)/ETo(ref).
factor_eto(F) :- eto(hoy, H), eto(referencia, R), R > 0, !, F is H / R.
factor_eto(1).

dosis(Z, D) :- requiere(Z, R), factor_eto(F), D is ceiling(R * F).

% Lo que falta regar esta noche. Si la lluvia mojo la zona, ya no falta.
dosis_pendiente(Z, 0) :- mojo_lluvia(Z, si, _), !.
dosis_pendiente(Z, D) :- dosis(Z, D).

% Una zona entra al calendario si le falta riego y su valvula esta libre.
planificable(Z) :-
    zona(Z, _),
    dosis_pendiente(Z, D), D > 0,
    \+ valvula_ocupada(Z, _).

planificables(Zs) :- findall(Z, planificable(Z), Zs).

mismo_ramal(Z1, Z2) :- zona(Z1, R), zona(Z2, R), Z1 \== Z2.

% El calendario empieza en la ventana o en "ahora", lo que sea despues.
inicio_plan(T) :- ventana(I, _), ahora(A), T is max(I, A).

nivel(alta, 1).  nivel(media, 2).  nivel(baja, 3).

% Clave de orden: prioridad, luego la regla de desempate declarada.
clave_orden(Z, k(N, D, Z)) :-
    prioridad(Z, P), nivel(P, N),
    dosis_pendiente(Z, D0),
    ( desempate(menor_dosis) -> D = D0 ; D = 0 ).

ordenar_por_prioridad(Zs, Ordenadas) :-
    map_list_to_pairs(clave_orden, Zs, Pares),
    keysort(Pares, Orden),
    pairs_values(Orden, Ordenadas).

% hora(+Minuto, -Texto): minuto de la ventana a hora de reloj.
hora(Min, Texto) :-
    hora_ventana(H0, M0),
    T is H0 * 60 + M0 + Min,
    H is (T // 60) mod 24, M is T mod 60,
    format(atom(Texto), '~|~`0t~d~2+:~|~`0t~d~2+', [H, M]).

% --- Hipotesis: cambiar hechos, consultar, y dejar todo como estaba.
% Las mismas reglas contestan "que pasaria si..." sin duplicarse.
con_hipotesis(Cambios, Meta) :-
    setup_call_cleanup(aplicar_cambios(Cambios, Guardado),
                       once(Meta),
                       restaurar(Guardado)).

aplicar_cambios([], []).
aplicar_cambios([C|Cs], [g(Patron, Viejos)|Gs]) :-
    patron_de(C, Patron),
    findall(Patron, call(Patron), Viejos),
    retractall(Patron),
    ( C = quitar(_) -> true ; assertz(C) ),
    aplicar_cambios(Cs, Gs).

restaurar(Gs) :-
    reverse(Gs, Rs),
    forall(member(g(P, Viejos), Rs),
           ( retractall(P), forall(member(V, Viejos), assertz(V)) )).

% Que hecho reemplaza cada cambio.
patron_de(quitar(P), P) :- !.
patron_de(ventana(_, _), ventana(_, _)) :- !.
patron_de(bomba(_), bomba(_)) :- !.
patron_de(ahora(_), ahora(_)) :- !.
patron_de(eto(C, _), eto(C, _)) :- !.
patron_de(requiere(Z, _), requiere(Z, _)) :- !.
patron_de(prioridad(Z, _), prioridad(Z, _)) :- !.
patron_de(dosis_programada(Z, _), dosis_programada(Z, _)) :- !.
patron_de(F, F).

% =============================================================
% 1. SITUACION 1 - La noche que si cabe
%
% Un calendario es una lista [turno(Zona, Inicio), ...]. La dosis sale
% de dosis_pendiente/2, asi que Fin = Inicio + Dosis: la dosis va
% completa y seguida (condicion 2) por como se escribe el turno.
% =============================================================

calendario_valido(Calendario) :-
    planificables(Zonas),
    calendario_valido(Zonas, Calendario).

calendario_valido(Zonas, Calendario) :-
    % 1. cada zona tiene su turno (la primera linea que escribiste)...
    forall(member(Z, Zonas), memberchk(turno(Z, _), Calendario)),
    %    ...una sola vez y solo zonas pedidas...
    una_sola_vez(Zonas, Calendario),
    %    ...y dentro de la ventana (tu segunda linea)
    forall(member(T, Calendario), en_ventana(T)),
    % 4. dos zonas del mismo ramal nunca riegan juntas
    \+ choque_de_ramal(Calendario, _),
    % 3. en ningun minuto hay mas zonas abiertas que la bomba
    \+ bomba_excedida(Calendario, _).

una_sola_vez(Zonas, Calendario) :-
    findall(Z, member(turno(Z, _), Calendario), Zs),
    msort(Zs, Ordenadas), msort(Zonas, Ordenadas).

en_ventana(turno(Z, Inicio)) :-
    dosis_pendiente(Z, Dosis),
    inicio_plan(Min),
    ventana(_, Max),
    Inicio >= Min,
    Inicio + Dosis =< Max.

% Intervalos: lo que riega el calendario mas lo que la bomba ya carga
% sin que nadie lo programe (valvula atorada, fuga, valvula sin cierre).
intervalos(Calendario, Ivs) :-
    findall(iv(Z, I, F),
            ( member(turno(Z, I), Calendario), dosis_pendiente(Z, D), F is I + D ),
            Ivs0),
    ocupaciones_fijas(Fijas),
    append(Ivs0, Fijas, Ivs).

se_traslapan(I1, F1, I2, F2) :- I1 < F2, I2 < F1.   % tocarse no cuenta

choque_de_ramal(Calendario, choque(Z1, Z2)) :-
    intervalos(Calendario, Ivs),
    member(turno(Z1, _), Calendario),
    memberchk(iv(Z1, I1, F1), Ivs),
    member(iv(Z2, I2, F2), Ivs),
    mismo_ramal(Z1, Z2),
    se_traslapan(I1, F1, I2, F2).

% Basta revisar los minutos en que algo empieza: ahi el conteo es maximo.
bomba_excedida(Calendario, exceso(Minuto, N, B)) :-
    intervalos(Calendario, Ivs),
    bomba(B),
    member(iv(_, Minuto, _), Ivs),
    abiertas_en(Minuto, Ivs, N),
    N > B, !.

abiertas_en(P, Ivs, N) :-
    aggregate_all(count, (member(iv(_, I, F), Ivs), I =< P, P < F), N).

% --- Construir calendarios ------------------------------------
% Para un orden de zonas, cada una toma el primer minuto en que su
% ramal esta libre y la bomba tiene lugar, sin pasarse de la ventana.
colocar([], Ivs, Ivs).
colocar([Z|Zs], Ivs0, Ivs) :-
    dosis_pendiente(Z, D),
    primer_hueco(Z, D, Ivs0, T),
    F is T + D,
    colocar(Zs, [iv(Z, T, F)|Ivs0], Ivs).

primer_hueco(Z, D, Ivs, T) :-
    ventana(_, Fin),
    candidatos(Ivs, Cs),
    member(T, Cs),
    T + D =< Fin,
    libre(Z, T, D, Ivs), !.

% Solo vale la pena probar el inicio y los minutos en que algo termina.
candidatos(Ivs, Cs) :-
    inicio_plan(T0),
    findall(F, (member(iv(_, _, F), Ivs), F > T0), Fs),
    sort([T0|Fs], Cs).

libre(Z, T, D, Ivs) :-
    F is T + D,
    \+ ( member(iv(Z2, I2, F2), Ivs), mismo_ramal(Z, Z2),
         se_traslapan(T, F, I2, F2) ),
    bomba(B),
    forall(( P = T ; member(iv(_, P, _), Ivs), P > T, P < F ),
           ( abiertas_en(P, Ivs, N), N < B )).

% Todos los calendarios validos (sin huecos de espera innecesarios).
% El primero es el que respeta la prioridad declarada.
todos_los_calendarios(Zonas, Calendarios) :-
    ordenar_por_prioridad(Zonas, Orden),
    ocupaciones_fijas(Fijas),
    sort(Zonas, PorNombre),
    findall(Cal,
            ( permutation(Orden, P),
              colocar(P, Fijas, Ivs),
              a_turnos(PorNombre, Ivs, Cal) ),
            Todos),
    list_to_set(Todos, Distintos),
    include(calendario_valido(Zonas), Distintos, Calendarios).

a_turnos(Zonas, Ivs, Cal) :-
    findall(turno(Z, I), (member(Z, Zonas), memberchk(iv(Z, I, _), Ivs)), Cal).

cabe_completo(Zonas) :-
    ordenar_por_prioridad(Zonas, Orden),
    ocupaciones_fijas(Fijas),
    once(( permutation(Orden, P), colocar(P, Fijas, _) )).

% --- Explicar un calendario, turno por turno --------------------
explicar_calendario(Cal, Explicacion) :-
    intervalos(Cal, Ivs),
    findall(I-Z, member(turno(Z, I), Cal), Ps), keysort(Ps, Orden),
    findall(E, ( member(I-Z, Orden), explicar_turno(Z, I, Ivs, E) ), Explicacion).

explicar_turno(Z, I, Ivs, explicacion(Z, [L1, L2, L3])) :-
    memberchk(iv(Z, I, F), Ivs),
    dosis_pendiente(Z, D), zona(Z, R),
    hora(I, HI), hora(F, HF),
    format(string(L1), "~w (ramal ~w) riega ~w min seguidos, de ~w a ~w.",
           [Z, R, D, HI, HF]),
    motivo_inicio(Z, I, Ivs, L2),
    bomba(B), abiertas_en(I, Ivs, N),
    format(string(L3), "Al arrancar hay ~w de ~w zonas abiertas en la bomba.", [N, B]).

motivo_inicio(Z, I, _, Texto) :-
    inicio_plan(I), !,
    zona(Z, R),
    format(string(Texto),
           "Arranca en cuanto se puede: su ramal ~w esta libre y la bomba tiene lugar.",
           [R]).
motivo_inicio(Z, I, Ivs, Texto) :-
    member(iv(Z2, _, I), Ivs), mismo_ramal(Z, Z2), !,
    zona(Z, R), hora(I, H),
    motivo_orden(Z2, Z, Por),
    format(string(Texto),
           "Espera a que ~w termine a las ~w: comparten el ramal ~w. ~w",
           [Z2, H, R, Por]).
motivo_inicio(_, I, Ivs, Texto) :-
    Antes is I - 1, bomba(B),
    findall(Z2, (member(iv(Z2, I2, F2), Ivs), I2 =< Antes, Antes < F2), Llenas),
    length(Llenas, B), !,
    hora(I, H),
    format(string(Texto),
           "Espera hasta las ~w porque antes la bomba ya llevaba ~w zonas: ~w.",
           [H, B, Llenas]).
motivo_inicio(_, I, _, Texto) :-
    hora(I, H),
    format(string(Texto), "Empieza a las ~w, primer minuto libre en este calendario.", [H]).

% Por que Primera va antes que Segunda en el mismo ramal.
motivo_orden(Primera, Segunda, Texto) :-
    clave_orden(Primera, K1), clave_orden(Segunda, K2),
    prioridad(Primera, P1), prioridad(Segunda, P2),
    (   K1 @< K2, P1 \== P2
    ->  format(string(Texto), "~w va primero por prioridad (~w contra ~w).", [Primera, P1, P2])
    ;   K1 @< K2
    ->  dosis_pendiente(Primera, D1), dosis_pendiente(Segunda, D2),
        format(string(Texto),
               "Empatan en prioridad ~w; por el desempate declarado va primero la de menor dosis (~w contra ~w min).",
               [P1, D1, D2])
    ;   Texto = "En este calendario alternativo se probo el otro orden; tambien es valido."
    ).

% =============================================================
% 2. SITUACION 2 - El programa no cabe: a quien se le falla
%
% Criterio, declarado una vez: se reparte por prioridad (alta, media,
% baja) y a igual prioridad con desempate/1. A quien no le cabe la dosis
% completa se le da el hueco mas grande que quede (recortada) si llega
% a recorte_minimo/1; si no, se queda sin riego. Nunca en silencio.
% =============================================================

plan_con_fallas(Zonas, Turnos, Fallas) :-
    ordenar_por_prioridad(Zonas, Orden),
    ocupaciones_fijas(Fijas),
    repartir(Orden, Fijas, _Ivs, Turnos, Fallas).

repartir([], Ivs, Ivs, [], []).
repartir([Z|Zs], Ivs0, Ivs, Turnos, Fallas) :-
    dosis_pendiente(Z, D),
    (   primer_hueco(Z, D, Ivs0, T)
    ->  F is T + D, Ivs1 = [iv(Z, T, F)|Ivs0],
        Turnos = [turno(Z, T)|Ts], Fallas = Fs
    ;   mejor_recorte(Z, D, Ivs0, T, M)
    ->  F is T + M, Ivs1 = [iv(Z, T, F)|Ivs0],
        Turnos = Ts, Fallas = [recortada(Z, T, M, D)|Fs]
    ;   Ivs1 = Ivs0, Turnos = Ts, Fallas = [sin_riego(Z, D)|Fs]
    ),
    repartir(Zs, Ivs1, Ivs, Ts, Fs).

% El turno recortado mas largo posible; a igual largo, el mas temprano.
mejor_recorte(Z, D, Ivs, T, M) :-
    recorte_minimo(Min), ventana(_, Fin),
    candidatos(Ivs, Cs),
    Hasta is D - 1,
    findall(r(M0, NT),
            ( member(T0, Cs), between(Min, Hasta, M0),
              T0 + M0 =< Fin, libre(Z, T0, M0, Ivs), NT is -T0 ),
            Rs),
    Rs \== [],
    max_member(r(M, NT), Rs),
    T is -NT.

% Intervalos de un plan con fallas (los recortes tambien usan la bomba).
intervalos_plan(Turnos, Fallas, Ivs) :-
    intervalos(Turnos, Ivs0),
    findall(iv(Z, T, F), (member(recortada(Z, T, M, _), Fallas), F is T + M), Rs),
    append(Ivs0, Rs, Ivs).

% Por que no cabe: ramales cuya suma no cabe y demanda total vs bomba.
motivo_no_cabe(Zonas, Motivos) :-
    inicio_plan(T0), ventana(_, Fin), Disp is Fin - T0,
    findall(ramal(R, Suma, Disp),
            ( setof(R0, Z^(member(Z, Zonas), zona(Z, R0)), Rs), member(R, Rs),
              aggregate_all(sum(D), (member(Z, Zonas), zona(Z, R), dosis_pendiente(Z, D)), Suma0),
              ocupado_fijo_ramal(R, 0), Suma = Suma0,
              Suma > Disp ),
            M1),
    ( bomba_insuficiente(Zonas, Disp, M2) -> true ; M2 = [] ),
    findall(ramal_bloqueado(R, Z, Por),
            ( member(Z, Zonas), zona(Z, R), valvula_ocupada(Por, _), zona(Por, R) ),
            M3),
    append([M1, M2, M3], Motivos).

ocupado_fijo_ramal(R, Min) :-
    aggregate_all(sum(F - I), (ocupaciones_fijas(Fs), member(iv(Z, I, F), Fs), zona(Z, R)), Min).

bomba_insuficiente(Zonas, Disp, [bomba(Total, Capacidad)]) :-
    aggregate_all(sum(D), (member(Z, Zonas), dosis_pendiente(Z, D)), Total),
    capacidad_util(C), Capacidad is C * Disp,
    Total > Capacidad.

% Pregunta al reves: cuanto tendria que crecer la ventana o la bomba.
ventana_necesaria(Zonas, W) :-
    ventana(I, Fin), Max is I + 24 * 60,
    con_hipotesis([ventana(I, Max)], cabe_completo(Zonas)),
    buscar_minimo(Fin, Max, W, [X]>>con_hipotesis([ventana(I, X)], cabe_completo(Zonas))).

bomba_necesaria(Zonas, B) :-
    bomba(B0), length(Zonas, N), B1 is B0 + 1, N >= B1,
    between(B1, N, B),
    con_hipotesis([bomba(B)], cabe_completo(Zonas)), !.

% Busqueda binaria del menor X entre Lo y Hi (de 5 en 5) que cumple Meta.
buscar_minimo(Lo, Hi, X, Meta) :-
    (   Hi - Lo =< 5
    ->  ( call(Meta, Lo) -> X = Lo ; X = Hi )
    ;   Mid0 is (Lo + Hi) // 2, Mid is Mid0 - Mid0 mod 5,
        (   Mid =< Lo -> X = Hi
        ;   call(Meta, Mid) -> buscar_minimo(Lo, Mid, X, Meta)
        ;   buscar_minimo(Mid, Hi, X, Meta)
        )
    ).

explicar_no_cabe(Zonas, Turnos, Fallas, [explicacion(programa, Lineas)|PorZona]) :-
    motivo_no_cabe(Zonas, Motivos),
    findall(L, (member(Mo, Motivos), texto_motivo(Mo, L)), LM),
    Criterio = "Criterio declarado: se reparte por prioridad (alta, media, baja); a igual prioridad riega primero la de menor dosis, luego por nombre.",
    texto_inverso(Zonas, LInv),
    append([["El programa NO cabe completo esta noche."], LM, [Criterio], LInv], Lineas),
    intervalos_plan(Turnos, Fallas, Ivs),
    findall(E, (member(turno(Z, I), Turnos), explicar_turno(Z, I, Ivs, E)), E1),
    findall(E, (member(Fa, Fallas), explicar_falla(Fa, Turnos, Fallas, E)), E2),
    append(E1, E2, PorZona).

texto_motivo(ramal(R, Suma, Disp), L) :-
    format(string(L), "El ramal ~w necesita ~w min seguidos y solo quedan ~w min de ventana.", [R, Suma, Disp]).
texto_motivo(bomba(Total, Cap), L) :-
    format(string(L), "Entre todas piden ~w min de riego y la bomba solo da ~w zona-minutos.", [Total, Cap]).
texto_motivo(ramal_bloqueado(R, Z, Por), L) :-
    format(string(L), "~w no puede abrir: el ramal ~w lo ocupa la valvula de ~w.", [Z, R, Por]).

texto_inverso(Zonas, Lineas) :-
    ventana(_, Fin),
    (   ventana_necesaria(Zonas, W)
    ->  Mas is W - Fin, hora(W, H),
        format(string(L1), "Para no fallarle a nadie, la ventana tendria que llegar al minuto ~w (~w), ~w min mas.", [W, H, Mas])
    ;   L1 = "Ni con 24 horas de ventana cabe: el problema no es el tiempo."
    ),
    (   bomba_necesaria(Zonas, B)
    ->  format(string(L2), "O la bomba tendria que soportar ~w zonas a la vez.", [B])
    ;   L2 = "Agrandar la bomba no basta: el limite es el ramal, que solo riega una zona a la vez."
    ),
    Lineas = [L1, L2].

explicar_falla(recortada(Z, T, M, D), _, _, explicacion(Z, [L1, L2, L3])) :-
    Pierde is D - M, F is T + M, hora(T, HI), hora(F, HF),
    datos_zona(Z, Datos),
    format(string(L1), "~w ~w: se le falla, riego RECORTADO.", [Z, Datos]),
    format(string(L2), "Riega ~w de ~w min (de ~w a ~w); pierde ~w min.", [M, D, HI, HF, Pierde]),
    quien_le_gana(Z, L3).
explicar_falla(sin_riego(Z, D), _, _, explicacion(Z, [L1, L2, L3])) :-
    datos_zona(Z, Datos),
    format(string(L1), "~w ~w: se le falla, SIN RIEGO esta noche.", [Z, Datos]),
    format(string(L2), "Pierde sus ~w min completos: no queda un hueco de al menos el recorte minimo.", [D]),
    quien_le_gana(Z, L3).

datos_zona(Z, Texto) :-
    ( cultivo(Z, C) -> true ; C = '?' ), ( dueno(Z, Du) -> true ; Du = '?' ),
    ( prioridad(Z, P) -> true ; P = '?' ),
    format(string(Texto), "(~w de ~w, prioridad ~w)", [C, Du, P]).

quien_le_gana(Z, Texto) :-
    valvula_ocupada(Por, _), mismo_ramal(Z, Por), !,
    format(string(Texto), "Su ramal esta ocupado por la valvula de ~w, que no cierra.", [Por]).
quien_le_gana(Z, Texto) :-
    planificables(Zs), clave_orden(Z, KZ),
    findall(O, (member(O, Zs), mismo_ramal(Z, O), clave_orden(O, KO), KO @< KZ), Antes),
    Antes = [Primera|_], !,
    motivo_orden(Primera, Z, Por),
    format(string(Texto), "Le gana ~w en su ramal. ~w", [Primera, Por]).
quien_le_gana(_, "Llego tarde a la bomba: las de mayor prioridad ocuparon los lugares.").

% =============================================================
% 3. SITUACION 3 - Se mando cerrar y el agua sigue corriendo
%
% Ningun dato dice "atorada": se deduce de que se contradicen.
%   orden y reporte dicen cerrada + el caudal sobra
%   + la humedad de esa zona sube        => valvula atorada
%   + ninguna humedad sube (y se sabe)   => fuga
%   + datos que faltan o son imposibles  => no se sabe
% =============================================================

valida(Var, V) :- rango(Var, Lo, Hi), V >= Lo, V =< Hi.

% Lecturas de caudal de la ultima media hora (supuesto: 30 min).
caudales_recientes(Lecturas) :-
    ahora(A), Desde is A - 30,
    findall(V-M, (lectura(caudalimetro, caudal, V, M), M =< A, M >= Desde), Lecturas).

diagnostico(Resultado, Evidencia) :-
    caudales_recientes(Ls), Ls \== [],
    (   member(V-M, Ls), \+ valida(caudal, V)
    ->  Resultado = no_se_sabe,
        format(string(E), "Lectura de caudal imposible: ~w L/min en el minuto ~w; no se usa.", [V, M]),
        Evidencia = [E]
    ;   diagnostico_con_datos(Ls, Resultado, Evidencia)
    ).

diagnostico_con_datos(Ls, Resultado, Evidencia) :-
    exceso_de_caudal(Ls, Medido, Esperado, Exceso),
    format(string(E0), "Caudal medido ~w L/min; con las valvulas reportadas abiertas se esperaban ~w.", [Medido, Esperado]),
    tolerancia_caudal(Tol),
    (   Exceso =< Tol
    ->  Resultado = normal, Evidencia = [E0]
    ;   findall(Z-H, (cerrada_segun_reportes(Z, _), humedad_tras_cierre(Z, H)), Zs),
        findall(Z, member(Z-sube(_, _), Zs), Suben),
        findall(T, (member(Z-H, Zs), texto_humedad(Z, H, T)), EH),
        findall(T, (member(Z-_, Zs), cerrada_segun_reportes(Z, T)), EC),
        append([[E0], EC, EH], Ev),
        (   Suben \== []
        ->  Resultado = atorada(Suben)
        ;   Zs \== [], \+ member(_-no_se_sabe(_), Zs)
        ->  Resultado = fuga
        ;   Resultado = no_se_sabe
        ),
        Evidencia = Ev
    ).

exceso_de_caudal(Ls, Medido, Esperado, Exceso) :-
    aggregate_all(sum(V), member(V-_, Ls), S), length(Ls, N),
    Medido is round(S / N),
    aggregate_all(count, abierta_segun_reportes(_), Abiertas),
    caudal_por_zona(Q), Esperado is Abiertas * Q,
    Exceso is Medido - Esperado.

ultimo_evento(Z, Tipo, M) :-
    aggregate_all(max(M0), evento(_, Z, Tipo, M0), M).

abierta_segun_reportes(Z) :-
    zona(Z, _), ultimo_evento(Z, abrio, MA),
    \+ ( ultimo_evento(Z, cerro, MC), MC >= MA ),
    \+ ( evento(controlador, sistema, reinicio, R), R >= MA ).

cerrada_segun_reportes(Z, Texto) :-
    zona(Z, _), ultimo_evento(Z, cerro, MC),
    ( orden(Z, cerrar, MO) -> true ; MO = '?' ),
    format(string(Texto), "~w: se ordeno cerrar (minuto ~w) y el controlador reporto que cerro (minuto ~w).", [Z, MO, MC]).

% Humedad desde el cierre: sube, no sube o no se sabe.
humedad_tras_cierre(Z, Resultado) :-
    ultimo_evento(Z, cerro, MC), ahora(A),
    findall(M-V, (lectura(humedad(Z), humedad, V, M), M >= MC, M =< A), Todas),
    findall(M-V, (member(M-V, Todas), valida(humedad, V)), Validas0),
    keysort(Validas0, Validas),
    (   Validas = [_-V1|_], last(Validas, _-V2), Validas = [_, _|_]
    ->  sube_humedad(U),
        ( V2 - V1 >= U -> Resultado = sube(V1, V2) ; Resultado = no_sube(V1, V2) )
    ;   member(_-Vm, Todas), \+ valida(humedad, Vm)
    ->  Resultado = no_se_sabe(lectura_imposible(Vm))
    ;   Resultado = no_se_sabe(sin_lecturas)
    ).

texto_humedad(Z, sube(A, B), T) :- format(string(T), "Humedad de ~w sube de ~w a ~w desde el cierre.", [Z, A, B]).
texto_humedad(Z, no_sube(A, B), T) :- format(string(T), "Humedad de ~w no sube (~w a ~w).", [Z, A, B]).
texto_humedad(Z, no_se_sabe(lectura_imposible(V)), T) :- format(string(T), "Humedad de ~w: lectura imposible (~w), no se usa.", [Z, V]).
texto_humedad(Z, no_se_sabe(sin_lecturas), T) :- format(string(T), "Humedad de ~w: no hay lecturas suficientes desde el cierre.", [Z]).

% Cuantas zonas equivale el agua que se escapa (para la bomba).
zonas_de_exceso(N) :-
    caudales_recientes(Ls), Ls \== [],
    forall(member(V-_, Ls), valida(caudal, V)),
    exceso_de_caudal(Ls, _, _, Ex), Ex > 0,
    caudal_por_zona(Q), N is ceiling(Ex / Q).

% =============================================================
% 4. SITUACION 4 - Llueve: cada zona pendiente decide por su suelo
%
% El pluviometro dice que llovio, pero esta en un extremo del predio:
% solo la humedad de cada zona dice si se mojo. "No se mojo" (hay datos
% y no subio) es distinto de "no se sabe" (no hay dato valido).
% =============================================================

lluvia(Mm, Minuto) :-
    ahora(A),
    findall(M-V, (lectura(pluviometro, lluvia, V, M), M =< A, valida(lluvia, V), V > 0), Ls),
    keysort(Ls, [Minuto-Mm|_]).

mojo_lluvia(Z, Resultado, Evidencia) :-
    lluvia(Mm, ML),
    zona(Z, _), dosis(Z, D), D > 0,
    ahora(A), hora(ML, HL),
    format(string(E0), "El pluviometro marco ~w mm a las ~w (esta en un extremo del predio).", [Mm, HL]),
    humedad_antes_despues(Z, ML, A, Antes, Despues, Malas),
    (   Antes \== none, Despues \== none
    ->  sube_humedad(U), Dif is Despues - Antes,
        (   Dif >= U
        ->  Resultado = si,
            format(string(E1), "La humedad de ~w subio de ~w a ~w: la lluvia si la mojo.", [Z, Antes, Despues])
        ;   Resultado = no,
            ( cubierta(Z) -> Nota = " Esta bajo cubierta." ; Nota = "" ),
            format(string(E1), "La humedad de ~w no subio (~w a ~w): no se mojo.~w", [Z, Antes, Despues, Nota])
        )
    ;   Resultado = no_se_sabe,
        (   Malas = [Vm|_]
        ->  format(string(E1), "Lectura de humedad imposible en ~w (~w): no se usa, asi que no se sabe.", [Z, Vm])
        ;   format(string(E1), "~w no tiene lecturas de humedad antes y despues de la lluvia: no se sabe.", [Z])
        )
    ),
    Evidencia = [E0, E1].

humedad_antes_despues(Z, ML, A, Antes, Despues, Malas) :-
    findall(M-V, lectura(humedad(Z), humedad, V, M), Todas),
    findall(V, (member(_-V, Todas), \+ valida(humedad, V)), Malas),
    findall(M-V, (member(M-V, Todas), M < ML, valida(humedad, V)), L1),
    findall(M-V, (member(M-V, Todas), M >= ML, M =< A, valida(humedad, V)), L2),
    ultimo_valor(L1, Antes), ultimo_valor(L2, Despues).

ultimo_valor([], none) :- !.
ultimo_valor(L, V) :- keysort(L, S), last(S, _-V).

% Zonas que se quedaban cortas sin la lluvia y con ella ya caben.
rescatadas_por_lluvia(Zonas) :-
    lluvia(_, _),
    zonas_falladas(ConLluvia),
    con_hipotesis([quitar(lectura(pluviometro, _, _, _))], zonas_falladas(SinLluvia)),
    subtract(SinLluvia, ConLluvia, Zonas).

zonas_falladas(Zs) :-
    planificables(Ps),
    (   cabe_completo(Ps) -> Zs = []
    ;   plan_con_fallas(Ps, _, Fallas),
        findall(Z, (member(F, Fallas), arg(1, F, Z)), Zs)
    ).

% =============================================================
% 5. SITUACION 5 - Se fue la luz: cuanto rego de verdad cada zona
%
% Ningun dato mide la dosis: se reconstruye de los eventos.
% Los eventos del controlador van en su reloj; ahora/1 y los del
% servidor en el del servidor. El desfase solo se conoce como rango,
% asi que mezclar relojes da un rango, nunca una certeza falsa.
% =============================================================

hay_eventos :- evento(_, Z, _, _), zona(Z, _), !.

a_servidor(servidor, M, M, M).
a_servidor(controlador, M, Lo, Hi) :- desfase_relojes(A, B), Lo is M + A, Hi is M + B.

% riego_real(Zona, Clase, MinMinutos, MaxMinutos, Evidencia)
riego_real(Z, Clase, Lo, Hi, Evidencia) :-
    hay_eventos,
    zona(Z, _),
    dosis_programada(Z, D),
    rango_regado(Z, Lo, Hi, Ev0),
    clasificar(Lo, Hi, D, Clase),
    format(string(E), "Dosis de la noche: ~w min. Regado: entre ~w y ~w min.", [D, Lo, Hi]),
    append(Ev0, [E], Evidencia).

clasificar(Lo, _, D, completo) :- Lo >= D, !.
clasificar(_, 0, _, no_rego) :- !.
clasificar(_, Hi, D, parcial) :- Hi < D, !.
clasificar(_, _, _, no_se_sabe).

rango_regado(Z, 0, 0, ["No hay ningun evento de apertura de esta zona."]) :-
    \+ evento(_, Z, abrio, _), !.
rango_regado(Z, Lo, Hi, [EA, EC]) :-
    evento(FA, Z, abrio, MA),
    evento(FC, Z, cerro, MC), !,
    texto_evento(FA, Z, abrio, MA, EA), texto_evento(FC, Z, cerro, MC, EC),
    (   FA == FC
    ->  Lo is MC - MA, Hi = Lo
    ;   a_servidor(FA, MA, ALo, AHi), a_servidor(FC, MC, CLo, CHi),
        Lo is max(0, CLo - AHi), Hi is CHi - ALo
    ).
rango_regado(Z, Lo, Hi, [EA, ER, EX]) :-
    evento(controlador, Z, abrio, MA),
    evento(controlador, sistema, reinicio, R), R >= MA, !,
    texto_evento(controlador, Z, abrio, MA, EA),
    format(string(ER), "El controlador se reinicio en su minuto ~w sin reportar el cierre de ~w.", [R, Z]),
    Lo is R - MA,
    ahora(A),
    (   evento(servidor, sistema, reconexion, Rc)
    ->  Extra is max(0, A - Rc), Hi is Lo + Extra,
        format(string(EX), "Volvio la luz en el minuto ~w del servidor; si la valvula quedo abierta, pudo regar ~w min mas.", [Rc, Extra])
    ;   Hi = Lo, EX = "Aun no vuelve la luz: sin bomba no hay riego."
    ).
rango_regado(Z, Lo, Hi, [EA, "No hay reporte de cierre: sigue abierta."]) :-
    evento(F, Z, abrio, MA), !,
    texto_evento(F, Z, abrio, MA, EA),
    ahora(A), a_servidor(F, MA, ALo, AHi),
    Lo is max(0, A - AHi), Hi is A - ALo.

texto_evento(F, Z, T, M, Texto) :-
    format(string(Texto), "~w reporta que ~w ~w en su minuto ~w.", [F, Z, T, M]).

% Valvula que hay que suponer abierta: abrio, no hay cierre y hubo reinicio.
supuesta_abierta(Z) :-
    evento(controlador, Z, abrio, MA),
    \+ evento(_, Z, cerro, _),
    evento(controlador, sistema, reinicio, R), R >= MA,
    evento(servidor, sistema, reconexion, _).

% =============================================================
% 6. LO QUE OCUPA LA BOMBA AHORA
% Une el diagnostico (3) y el reinicio (5) con el calendario (1 y 2):
% lo que nadie programo pero corre, ocupa bomba y ramal hasta el final.
% =============================================================

valvula_ocupada(Z, atorada) :- diagnostico(atorada(Zs), _), memberchk(Z, Zs).
valvula_ocupada(Z, supuesta_abierta) :- zona(Z, _), supuesta_abierta(Z).
valvula_ocupada(Z, abierta) :- abierta_segun_reportes(Z), \+ supuesta_abierta(Z).

ocupaciones_fijas(Ivs) :-
    ahora(A), ventana(_, Fin),
    findall(iv(Z, A, Fin), valvula_ocupada(Z, _), Ivs1),
    (   diagnostico(D, _), D \= atorada(_), D \== normal, zonas_de_exceso(N)
    ->  findall(iv(linea(K), A, Fin), between(1, N, K), Ivs2)
    ;   Ivs2 = []
    ),
    append(Ivs1, Ivs2, Ivs).

capacidad_util(C) :-
    bomba(B), ahora(A), ocupaciones_fijas(Ivs),
    abiertas_en(A, Ivs, N), C is max(0, B - N).

% Estado de cada valvula, con "no se sabe".
estado_valvula(Z, atorada, Ev) :- valvula_ocupada(Z, atorada), !, diagnostico(_, Ev).
estado_valvula(Z, no_se_sabe, Ev) :- supuesta_abierta(Z), !,
    riego_real(Z, _, _, _, Ev0),
    append(Ev0, ["Se supone abierta hasta que otra evidencia diga lo contrario: ocupa bomba y ramal."], Ev).
estado_valvula(Z, no_se_sabe, [T]) :-
    orden(Z, cerrar, MO), \+ ( evento(_, Z, cerro, MC), MC >= MO ), !,
    format(string(T), "Se mando cerrar en el minuto ~w y el controlador no lo confirmo.", [MO]).
estado_valvula(Z, abierta, ["El controlador reporto que abrio y aun no reporta el cierre."]) :-
    abierta_segun_reportes(Z), !.
estado_valvula(Z, cerrada, [T]) :- ultimo_evento(Z, cerro, M), !,
    format(string(T), "Cierre reportado en el minuto ~w.", [M]).
estado_valvula(_, cerrada, ["No se ha abierto esta noche."]).

% =============================================================
% 7. CONTRATO DEL GEMELO
% =============================================================

% decide(+Solicitudes, -Plan, -Explicacion)
%   Plan = calendario(K, N, Turnos)   calendario K de N validos; al pedir
%                                     mas soluciones salen los demas.
%   Plan = no_cabe(Turnos, Fallas)    nunca falla en silencio.
decide(Solicitudes, Plan, Explicacion) :-
    include(planificable, Solicitudes, Zonas),
    todos_los_calendarios(Zonas, Cals),
    (   Cals = [_|_]
    ->  length(Cals, N),
        nth1(K, Cals, Cal),
        Plan = calendario(K, N, Cal),
        explicar_calendario(Cal, E0)
    ;   plan_con_fallas(Zonas, Turnos, Fallas),
        Plan = no_cabe(Turnos, Fallas),
        explicar_no_cabe(Zonas, Turnos, Fallas, E0)
    ),
    findall(explicacion(Z, [T]), (member(Z, Solicitudes), \+ planificable(Z), nota_fuera(Z, T)), Notas),
    append(E0, Notas, Explicacion).

nota_fuera(Z, T) :- valvula_ocupada(Z, Por), !,
    format(string(T), "~w no se programa: su valvula esta ~w.", [Z, Por]).
nota_fuera(Z, T) :- mojo_lluvia(Z, si, _), !,
    format(string(T), "~w se suspende: la lluvia la mojo.", [Z]).
nota_fuera(Z, T) :- format(string(T), "~w ya no tiene dosis pendiente esta noche.", [Z]).

% situacion(?Entidad, ?Situacion, -Evidencia): consultable en cualquier sentido.
situacion(Z, valvula_atorada, Ev) :- diagnostico(atorada(Zs), Ev), member(Z, Zs).
situacion(linea, fuga, Ev) :- diagnostico(fuga, Ev).
situacion(linea, diagnostico_no_se_sabe, Ev) :- diagnostico(no_se_sabe, Ev).
situacion(bomba, capacidad_util(C), [T]) :-
    capacidad_util(C), bomba(B),
    format(string(T), "La bomba soporta ~w; quedan ~w lugares libres ahora.", [B, C]).
situacion(Z, lluvia(R), Ev) :- mojo_lluvia(Z, R, Ev).
situacion(Z, rescatada_por_lluvia, [T]) :-
    rescatadas_por_lluvia(Zs), member(Z, Zs),
    format(string(T), "Sin la lluvia a ~w se le fallaba; el espacio que libero la lluvia le alcanza.", [Z]).
situacion(Z, riego(Clase), Ev) :- riego_real(Z, Clase, _, _, Ev).
situacion(Z, reclamo(Respuesta), Ev) :-
    reclamo(Z), riego_real(Z, Clase, _, _, Ev),
    respuesta_reclamo(Clase, Respuesta).
situacion(Z, valvula(Estado), Ev) :- zona(Z, _), estado_valvula(Z, Estado, Ev).
situacion(Z, se_le_falla(Tipo), Ev) :-
    planificables(Zs), \+ cabe_completo(Zs),
    plan_con_fallas(Zs, Ts, Fs), member(F, Fs), arg(1, F, Z), functor(F, Tipo, _),
    explicar_falla(F, Ts, Fs, explicacion(Z, Ev)).

respuesta_reclamo(no_rego, tiene_razon).
respuesta_reclamo(parcial, tiene_razon_en_parte).
respuesta_reclamo(completo, los_datos_dicen_que_si_rego).
respuesta_reclamo(no_se_sabe, no_se_puede_confirmar).

% Que se puede abrir ahora sin pasar la bomba (por prioridad).
se_puede_abrir_ahora(Abrir, NoAbrir) :-
    planificables(Zs), ordenar_por_prioridad(Zs, Orden),
    ocupaciones_fijas(Fijas), ahora(A),
    abrir_ahora(Orden, A, Fijas, Abrir, NoAbrir).

abrir_ahora([], _, _, [], []).
abrir_ahora([Z|Zs], A, Ivs, Si, No) :-
    dosis_pendiente(Z, D),
    (   libre(Z, A, D, Ivs)
    ->  F is A + D, Si = [Z|Si1], No = No1, Ivs1 = [iv(Z, A, F)|Ivs]
    ;   Si = Si1, No = [Z|No1], Ivs1 = Ivs
    ),
    abrir_ahora(Zs, A, Ivs1, Si1, No1).

% =============================================================
% 8. LAS CINCO PREGUNTAS (todas sobre las mismas reglas)
% =============================================================

% 1) Decision: que hago con la zona Z ahora.
que_hago(Z, Accion, Texto) :-
    (   valvula_ocupada(Z, Por)
    ->  Accion = revisar_valvula,
        format(string(Texto), "Revisar la valvula de ~w (esta ~w); no se programa.", [Z, Por])
    ;   mojo_lluvia(Z, si, _)
    ->  Accion = suspender, format(string(Texto), "Suspender ~w: la lluvia la mojo.", [Z])
    ;   \+ planificable(Z)
    ->  Accion = nada, format(string(Texto), "~w no tiene dosis pendiente.", [Z])
    ;   planificables(Zs), decide(Zs, Plan, _), !,
        accion_en_plan(Z, Plan, Accion, Texto)
    ).

accion_en_plan(Z, Plan, Accion, Texto) :-
    ( Plan = calendario(_, _, Ts) ; Plan = no_cabe(Ts, _) ),
    memberchk(turno(Z, I), Ts), !,
    ahora(A), dosis_pendiente(Z, D), F is I + D, hora(I, HI), hora(F, HF),
    (   I =:= A
    ->  Accion = abrir_ahora, format(string(Texto), "Abrir ~w ahora; riega hasta las ~w.", [Z, HF])
    ;   Accion = esperar(I), format(string(Texto), "Esperar: ~w riega de ~w a ~w.", [Z, HI, HF])
    ).
accion_en_plan(Z, no_cabe(_, Fs), Accion, Texto) :-
    member(F, Fs), arg(1, F, Z), !,
    (   F = recortada(Z, T, M, D)
    ->  Accion = recortar(T, M), hora(T, H),
        format(string(Texto), "Regar ~w solo ~w de ~w min desde las ~w (no cabe completa).", [Z, M, D, H])
    ;   Accion = sin_riego, format(string(Texto), "~w se queda sin riego esta noche.", [Z])
    ).

% 2) Explicacion: por que Z va despues de Otra.
por_que(Z, Otra, Texto) :-
    planificables(Zs), decide(Zs, Plan, _), !,
    ( Plan = calendario(_, _, Ts) ; Plan = no_cabe(Ts, _) ),
    (   memberchk(turno(Z, IZ), Ts), memberchk(turno(Otra, IO), Ts)
    ->  (   mismo_ramal(Z, Otra), IO < IZ
        ->  motivo_orden(Otra, Z, M), zona(Z, R),
            format(string(Texto), "~w y ~w comparten el ramal ~w y no riegan juntas. ~w", [Z, Otra, R, M])
        ;   IO < IZ
        ->  intervalos(Ts, Ivs), motivo_inicio(Z, IZ, Ivs, M),
            format(string(Texto), "No comparten ramal. ~w", [M])
        ;   format(string(Texto), "~w no va despues de ~w en este calendario.", [Z, Otra])
        )
    ;   Texto = "Alguna de las dos no tiene turno completo; ver que_falta/2."
    ).

% 3) Todas las respuestas: los calendarios validos de esta noche.
calendarios_validos(Cals) :- planificables(Zs), todos_los_calendarios(Zs, Cals).

% 4) Al reves: que tendria que cambiar para que Z riegue completa.
zona_completa(Z) :-
    planificables(Zs), memberchk(Z, Zs),
    (   cabe_completo(Zs) -> true
    ;   plan_con_fallas(Zs, Ts, _), memberchk(turno(Z, _), Ts)
    ).

que_falta(Z, [ya_riega_completa]) :- zona_completa(Z), !.
que_falta(Z, [nada_que_regar]) :- \+ valvula_ocupada(Z, _), \+ planificable(Z), !.
que_falta(Z, [Accion]) :- valvula_ocupada(Z, Por), !, accion_valvula(Por, Z, Accion).

accion_valvula(atorada, Z, reparar_valvula(Z)).
accion_valvula(supuesta_abierta, Z, confirmar_cierre(Z)).
accion_valvula(abierta, Z, esperar_cierre(Z)).
que_falta(Z, Cambios) :-
    findall(C, cambio_que_ayuda(Z, C), Cambios0),
    ( Cambios0 == [] -> Cambios = [ningun_cambio_simple] ; Cambios = Cambios0 ).

cambio_que_ayuda(Z, Accion) :-
    valvula_ocupada(Por, Motivo), mismo_ramal(Z, Por),
    accion_valvula(Motivo, Por, Accion).
cambio_que_ayuda(Z, ventana_hasta(W)) :-
    ventana(I, Fin), Max is I + 24 * 60,
    con_hipotesis([ventana(I, Max)], zona_completa(Z)),
    buscar_minimo(Fin, Max, W, [X]>>con_hipotesis([ventana(I, X)], zona_completa(Z))).
cambio_que_ayuda(Z, bomba(B)) :-
    bomba(B0), B1 is B0 + 1, between(B1, 6, B),
    con_hipotesis([bomba(B)], zona_completa(Z)), !.
cambio_que_ayuda(Z, ceder(Otra, Minutos)) :-
    planificables(Zs), plan_con_fallas(Zs, _, Fs),
    memberchk(recortada(Z, _, M, D), Fs), Falta is D - M,
    mismo_ramal(Z, Otra), memberchk(Otra, Zs),
    requiere(Otra, R), factor_eto(F),
    Nuevo is max(0, R - ceiling(Falta / F)),
    con_hipotesis([requiere(Otra, Nuevo)], zona_completa(Z)),
    Minutos = Falta.
cambio_que_ayuda(Z, subir_prioridad(alta)) :-
    prioridad(Z, P), P \== alta,
    con_hipotesis([prioridad(Z, alta)], zona_completa(Z)).

% 5) Hipotesis: que pasaria si cambian los hechos (ej. ETo al doble).
que_pasaria_si(Cambios, resultado(Antes, Despues)) :-
    resumen_noche(Antes),
    con_hipotesis(Cambios, resumen_noche(Despues)).

resumen_noche(Resumen) :-
    planificables(Zs),
    (   cabe_completo(Zs)
    ->  decide(Zs, calendario(_, N, Ts), _), !,
        intervalos(Ts, Ivs), aggregate_all(max(F), member(iv(_, _, F), Ivs), Fin),
        Resumen = cabe(N, Fin)
    ;   plan_con_fallas(Zs, _, Fs),
        findall(Z, (member(F, Fs), arg(1, F, Z)), Falladas),
        Resumen = no_cabe(Falladas)
    ).

% =============================================================
% 9. CONDICIONES CON TRES RESULTADOS (para validar un calendario
%    que el usuario acomoda en la interfaz)
%    se_cumple | no_se_cumple | no_se_sabe
% =============================================================

condiciones(Cal, [ cond(zonas, R1, T1), cond(ventana, R2, T2),
                   cond(ramal, R3, T3), cond(bomba, R4, T4) ]) :-
    planificables(Zonas),
    (   member(turno(Z, _), Cal), \+ dosis_pendiente(Z, _)
    ->  R1 = no_se_sabe, format(string(T1), "No se conoce la dosis de ~w.", [Z]),
        R2 = no_se_sabe, T2 = "Sin dosis no se sabe donde termina.",
        R3 = no_se_sabe, T3 = T2, R4 = no_se_sabe, T4 = T2
    ;   ( una_sola_vez(Zonas, Cal)
        -> R1 = se_cumple, T1 = "Cada zona pendiente tiene un turno, una sola vez."
        ;  R1 = no_se_cumple, T1 = "Falta una zona o hay una repetida." ),
        ( member(T, Cal), \+ en_ventana(T)
        -> R2 = no_se_cumple, T = turno(Zv, _),
           format(string(T2), "~w se sale de la ventana.", [Zv])
        ;  R2 = se_cumple, T2 = "Todo cabe dentro de la ventana." ),
        ( choque_de_ramal(Cal, choque(A, B))
        -> R3 = no_se_cumple, format(string(T3), "~w y ~w comparten ramal y se enciman.", [A, B])
        ;  R3 = se_cumple, T3 = "Ningun ramal riega dos zonas a la vez." ),
        ( bomba_excedida(Cal, exceso(M, N, Bo))
        -> R4 = no_se_cumple, hora(M, H),
           format(string(T4), "A las ~w habria ~w zonas abiertas y la bomba soporta ~w.", [H, N, Bo])
        ;  R4 = se_cumple, T4 = "La bomba nunca pasa su limite." )
    ).

% =============================================================
% 10. ESCENARIOS: noches de prueba (los hechos estan en escenarios.pl)
% =============================================================

hecho_dinamico(ahora(_)).       hecho_dinamico(ventana(_, _)).
hecho_dinamico(bomba(_)).       hecho_dinamico(requiere(_, _)).
hecho_dinamico(prioridad(_, _)). hecho_dinamico(eto(_, _)).
hecho_dinamico(lectura(_, _, _, _)). hecho_dinamico(orden(_, _, _)).
hecho_dinamico(evento(_, _, _, _)). hecho_dinamico(dosis_programada(_, _)).
hecho_dinamico(reclamo(_)).

:- dynamic base/1, escenario_actual/1.

% Guarda la noche normal de hechos.pl para poder volver a ella.
guardar_base :-
    retractall(base(_)),
    forall(( hecho_dinamico(P), call(P) ), assertz(base(P))).

:- guardar_base.

escenario_actual(noche_normal).

cargar_escenario(Nombre) :-
    escenario(Nombre, _, Cambios),
    forall(hecho_dinamico(P), retractall(P)),
    forall(base(P), assertz(P)),
    forall(member(C, Cambios), aplicar_hecho(C)),
    retractall(escenario_actual(_)), assertz(escenario_actual(Nombre)).

aplicar_hecho(C) :-
    patron_de(C, P),
    ( P == C -> true ; retractall(P) ),
    assertz(C).
