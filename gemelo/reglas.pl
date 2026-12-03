% =============================================================
% reglas.pl  -  Reglas del gemelo
% =============================================================
:- consult(hechos).

% -------------------------------------------------------------
% SITUACION 1 - La noche que si cabe
%
% Un calendario es una lista de turnos:  [turno(Zona, Inicio), ...]
% La dosis de cada zona sale de requiere/2, no se repite en el turno.
%
% calendario_valido(+Calendario) debe cumplir las 4 condiciones:
%   1. Cada zona tiene su turno, una sola vez, dentro de la ventana.
%   2. La dosis va completa y seguida (Fin = Inicio + Dosis).
%   3. En ningun minuto hay mas zonas abiertas que bomba/1.
%   4. Dos zonas del mismo ramal nunca riegan al mismo tiempo.
%
% TODO (tuyo): escribe aqui calendario_valido/1.
% -------------------------------------------------------------
calendario_valido(Calendario) :-
    forall(zona(Z, _), memberchk(turno(Z, _), Calendario)),
    forall(member(T, Calendario), en_ventana(T)).

en_ventana(turno(Z, Inicio)) :-
    requiere(Z, Dosis),
    ventana(Min, Max),
    Inicio >= Min,
    Inicio + Dosis =< Max.
