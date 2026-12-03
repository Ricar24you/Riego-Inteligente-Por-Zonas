% Pruebas plunit del gemelo.  Correr desde la carpeta del gemelo:
%   swipl -g run_tests -t halt tests/reglas_tests.pl
:- use_module(library(plunit)).
:- consult('../hechos').
:- consult('../reglas').

% Ayudante: cambia el limite de la bomba (lo mismo que hara la interfaz).
limite(N) :- retractall(bomba(_)), assertz(bomba(N)).

% Calendario de ejemplo (minuto 0 = 22:00):
%   ramal a: z1 0-45, z2 45-75   ramal b: z3 0-60, z4 60-105
%   ramal c: z5 0-60, z6 60-105
ejemplo([turno(z1,0),  turno(z2,45), turno(z3,0),
         turno(z4,60), turno(z5,0),  turno(z6,60)]).

:- begin_tests(situacion1).

test(ejemplo_es_valido) :-
    ejemplo(C),
    calendario_valido(C).

% z2 empieza justo cuando z1 termina (minuto 45): tocarse no es coincidir.
% Ya lo cubre ejemplo_es_valido; esta prueba lo deja explicito.
test(tocarse_en_el_borde_es_valido) :-
    calendario_valido([turno(z1,0), turno(z2,45), turno(z3,0),
                       turno(z4,60), turno(z5,0), turno(z6,60)]).

% Regla 4: z1 y z2 son del ramal a y arrancan juntas. Lo demas esta bien.
test(mismo_ramal_junto_no_es_valido, [fail]) :-
    calendario_valido([turno(z1,0),   turno(z2,0),   turno(z3,60),
                       turno(z4,120), turno(z5,60),  turno(z6,120)]).

% Regla 3: con la bomba en 2, el calendario de ejemplo abre 3 zonas a la vez.
test(bomba_excedida_no_es_valida,
     [setup(limite(2)), cleanup(limite(3)), fail]) :-
    ejemplo(C),
    calendario_valido(C).

% Regla 1: z6 empezaria en 450 y terminaria en 495, despues de las 480.
test(fuera_de_ventana_no_es_valido, [fail]) :-
    calendario_valido([turno(z1,0),  turno(z2,45), turno(z3,0),
                       turno(z4,60), turno(z5,0),  turno(z6,450)]).

% Regla 1: falta la zona z6, asi que nadie le da su dosis.
test(falta_una_zona_no_es_valido, [fail]) :-
    calendario_valido([turno(z1,0),  turno(z2,45), turno(z3,0),
                       turno(z4,60), turno(z5,0)]).

:- end_tests(situacion1).
