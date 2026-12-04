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

% Al pedir mas soluciones aparecen los demas calendarios validos.
test(todos_los_calendarios, [true(N == 8)]) :-
    calendarios_validos(Cals),
    length(Cals, N).

test(decide_da_otro_calendario_al_pedir_mas, [nondet]) :-
    planificables(Zs),
    findall(K, decide(Zs, calendario(K, _, _), _), Ks),
    Ks == [1, 2, 3, 4, 5, 6, 7, 8].

% Cada calendario que da decide/3 pasa tu regla calendario_valido/1.
test(decide_solo_da_calendarios_validos) :-
    planificables(Zs),
    forall(decide(Zs, calendario(_, _, Cal), _), calendario_valido(Cal)).

% La explicacion dice por que z1 espera: comparte ramal con z2.
test(explica_por_que_espera, [nondet]) :-
    planificables(Zs),
    decide(Zs, calendario(1, _, _), Expl),
    memberchk(explicacion(z1, Lineas), Expl),
    member(L, Lineas), sub_string(L, _, _, _, "comparten el ramal a").

:- end_tests(situacion1).

% -------------------------------------------------------------
:- begin_tests(situacion2, [setup(cargar_escenario(ola_de_calor)),
                            cleanup(cargar_escenario(noche_normal))]).

% Nunca falla en silencio: dice que no cabe.
test(no_cabe, [nondet]) :-
    planificables(Zs),
    decide(Zs, no_cabe(_, _), _).

% z3 y z4 empatan en alta; el desempate (menor dosis) favorece a z4.
test(a_quien_se_le_falla, [true(F == [recortada(z3, 225, 255, 270)])]) :-
    planificables(Zs),
    plan_con_fallas(Zs, _, F).

test(pregunta_al_reves_ventana, [true(W == 495)]) :-
    planificables(Zs),
    ventana_necesaria(Zs, W).

test(agrandar_bomba_no_basta, [fail]) :-
    planificables(Zs),
    bomba_necesaria(Zs, _).

test(que_falta_a_z3, [true(C == [ventana_hasta(495), ceder(z4, 15)])]) :-
    que_falta(z3, C).

% Hipotesis: con ETo de 5 (noche normal) vuelve a caber, sin otra regla.
test(hipotesis_eto_normal, [true(R = resultado(no_cabe([z3]), cabe(_, _)))]) :-
    que_pasaria_si([eto(hoy, 5)], R).

:- end_tests(situacion2).

% -------------------------------------------------------------
:- begin_tests(situacion3_atorada, [setup(cargar_escenario(valvula_atorada)),
                                    cleanup(cargar_escenario(noche_normal))]).

test(valvula_atorada, [true(Z == z3)]) :-
    situacion(Z, valvula_atorada, _).

% La evidencia junta los datos que se contradicen.
test(evidencia_contradice, [nondet]) :-
    situacion(z3, valvula_atorada, Ev),
    member(E1, Ev), sub_string(E1, _, _, _, "reporto que cerro"),
    member(E2, Ev), sub_string(E2, _, _, _, "sube de 31 a 39").

% La bomba carga con z3: la capacidad util baja de 3 a 2.
test(capacidad_util, [true(C == 2)]) :-
    capacidad_util(C).

% Consecuencia: z4 comparte ramal con z3 y ya no puede regar.
test(recalcula_el_resto, [true(F == [sin_riego(z4, 45)])]) :-
    planificables(Zs),
    plan_con_fallas(Zs, _, F).

:- end_tests(situacion3_atorada).

:- begin_tests(situacion3_fuga, [setup(cargar_escenario(fuga)),
                                 cleanup(cargar_escenario(noche_normal))]).

test(fuga, [nondet]) :-
    situacion(linea, fuga, _).

test(no_es_atorada, [fail]) :-
    situacion(_, valvula_atorada, _).

test(la_fuga_tambien_quita_capacidad, [true(C == 2)]) :-
    capacidad_util(C).

% Falta la humedad de z3 despues del cierre: no se sabe.
test(datos_insuficientes_no_se_sabe, [nondet]) :-
    user:retractall(lectura(humedad(z3), _, _, 115)),
    situacion(linea, diagnostico_no_se_sabe, _).

% Lectura de caudal imposible: no se sabe, y no se usa para decidir.
test(caudal_imposible_no_se_sabe, [nondet]) :-
    user:assertz(lectura(caudalimetro, caudal, 999, 115)),
    situacion(linea, diagnostico_no_se_sabe, _),
    capacidad_util(3).

:- end_tests(situacion3_fuga).

% -------------------------------------------------------------
:- begin_tests(situacion4, [setup(cargar_escenario(lluvia)),
                            cleanup(cargar_escenario(noche_normal))]).

test(z1_se_mojo, [nondet]) :- situacion(z1, lluvia(si), _).
test(z2_no_se_mojo, [nondet]) :- situacion(z2, lluvia(no), _).
test(z5_bajo_cubierta_no_se_mojo, [nondet]) :- situacion(z5, lluvia(no), _).
% 140 % de humedad es imposible: no mueve la decision, queda en no se sabe.
test(lectura_imposible_no_se_sabe, [nondet]) :- situacion(z4, lluvia(no_se_sabe), _).
test(sin_lectura_no_se_sabe, [nondet]) :- situacion(z6, lluvia(no_se_sabe), _).

% Llover no suspende todo: solo z1 sale del programa.
test(solo_se_suspende_la_mojada, [true(Zs == [z2, z3, z4, z5, z6])]) :-
    planificables(Zs).

% El espacio que libera la lluvia rescata a z2.
test(rescata_a_z2, [true(Zs == [z2])]) :-
    rescatadas_por_lluvia(Zs).

:- end_tests(situacion4).

% -------------------------------------------------------------
:- begin_tests(situacion5, [setup(cargar_escenario(apagon)),
                            cleanup(cargar_escenario(noche_normal))]).

test(z1_completo, [nondet]) :- situacion(z1, riego(completo), _).
test(z3_parcial, [nondet]) :- situacion(z3, riego(parcial), _).
test(z5_no_rego, [nondet]) :- situacion(z5, riego(no_rego), _).

% z2 abrio por el reloj del controlador y cerro por el del servidor:
% el desfase da un rango (27 a 32 min) y la dosis es 30: no se sabe.
test(relojes_distintos_no_dan_certeza, [true(r(L, H) == r(27, 32))]) :-
    riego_real(z2, no_se_sabe, L, H, _).

% z4 abrio y el controlador se cayo sin reportar el cierre.
test(sin_cierre_se_supone_abierta, [nondet]) :-
    situacion(z4, valvula(no_se_sabe), _),
    capacidad_util(2).

% Con z4 supuesta abierta, el ramal b no se usa: solo z5 puede abrir.
test(que_se_puede_abrir, [true(r(Si, No) == r([z5], [z3]))]) :-
    se_puede_abrir_ahora(Si, No).

test(reclamo_del_dueno, [nondet]) :-
    situacion(z5, reclamo(tiene_razon), _),
    situacion(z4, reclamo(no_se_puede_confirmar), _).

:- end_tests(situacion5).

% -------------------------------------------------------------
% Las cinco preguntas, con las mismas reglas.
:- begin_tests(cinco_preguntas).

test(decision, [true(A == esperar(45))]) :- que_hago(z3, A, _).

test(explicacion, [nondet]) :-
    por_que(z3, z4, T), sub_string(T, _, _, _, "comparten el ramal b").

test(todas_las_respuestas, [true(N == 8)]) :-
    calendarios_validos(C), length(C, N).

test(pregunta_al_reves, [true(C == [ya_riega_completa])]) :- que_falta(z4, C).

% Si la ETo sube al doble, la noche normal sigue cabiendo pero termina mas tarde.
test(hipotesis_eto_doble, [true(r(F1, F2) == r(105, 210))]) :-
    que_pasaria_si([eto(hoy, 10)], resultado(cabe(_, F1), cabe(_, F2))).

% La hipotesis no deja rastro en los hechos.
test(hipotesis_no_cambia_hechos, [true(E == 5)]) :-
    que_pasaria_si([eto(hoy, 10)], _), eto(hoy, E).

:- end_tests(cinco_preguntas).
