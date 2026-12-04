% =============================================================
% servidor.pl  -  Servidor web del gemelo (todo en SWI-Prolog)
%
%   swipl servidor.pl            abre http://localhost:8081
%   swipl servidor.pl 9000       en otro puerto
%
% La interfaz (web/) solo pregunta y muestra. Todas las decisiones
% salen de reglas.pl. Python (Janus) solo dibuja la grafica, y lo
% llama Prolog, nunca al reves.
% =============================================================
:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_files)).
:- use_module(library(http/http_parameters)).
:- consult(reglas).

:- prolog_load_context(directory, Dir), asserta(dir_gemelo(Dir)).

% Janus es opcional: con SWI-Prolog sin Janus todo funciona menos la grafica.
:- dynamic janus_listo/0.
:- (   exists_source(library(janus))
    ->  use_module(library(janus)), assertz(janus_listo)
    ;   true ).

:- dir_gemelo(D), directory_file_path(D, web, Web),
   http_handler(root(.), http_reply_from_files(Web, [indexes(['index.html'])]), [prefix]).
:- http_handler(root(api/estado),     api_estado,     []).
:- http_handler(root(api/escenario),  api_escenario,  [method(post)]).
:- http_handler(root(api/ajustes),    api_ajustes,    [method(post)]).
:- http_handler(root(api/validar),    api_validar,    [method(post)]).
:- http_handler(root(api/hipotesis),  api_hipotesis,  []).
:- http_handler(root(api/por_que),    api_por_que,    []).
:- http_handler(root('api/grafica.png'), api_grafica, []).

:- initialization(main, main).

main :-
    current_prolog_flag(argv, Argv),
    ( Argv = [P|_], atom_number(P, Puerto) -> true ; Puerto = 8081 ),
    http_server(http_dispatch, [port(Puerto)]),
    format("Gemelo de riego en http://localhost:~w~n", [Puerto]),
    ( janus_listo -> writeln("Janus disponible: la grafica usa Python.")
    ; writeln("Sin Janus: la grafica no esta disponible (todo lo demas si).") ),
    thread_get_message(_).          % deja el servidor corriendo

% -------------------------------------------------------------
% GET /api/estado?k=1   todo lo que muestra la pantalla
% -------------------------------------------------------------
api_estado(Request) :-
    http_parameters(Request, [k(K, [integer, default(1)])]),
    estado_json(K, J),
    reply_json_dict(J).

estado_json(K, _{ escenario: Esc, descripcion: Desc, escenarios: Escs,
                  ahora: A, ahora_hora: HA,
                  ventana: _{inicio: VI, fin: VF, hora_inicio: HVI, hora_fin: HVF},
                  bomba: B, capacidad_util: C,
                  eto: _{hoy: EH, referencia: ER},
                  zonas: Zonas, plan: Plan, linea: Linea,
                  ocupacion: Ocup, abrir_ahora: _{si: Si, no: No},
                  janus: J }) :-
    escenario_actual(Esc),
    ( escenario(Esc, Desc, _) -> true ; Desc = "Hechos modificados desde la interfaz." ),
    findall(_{id: N, descripcion: D}, escenario(N, D, _), Escs),
    ahora(A), hora(A, HA),
    ventana(VI, VF), hora(VI, HVI), hora(VF, HVF),
    bomba(B), capacidad_util(C),
    eto(hoy, EH), eto(referencia, ER),
    plan_json(K, Plan, Ivs),
    findall(Zj, (zona(Z, _), zona_json(Z, Zj)), Zonas),
    findall(_{situacion: S, evidencia: Ev},
            ( member(S0, [fuga, diagnostico_no_se_sabe]), situacion(linea, S0, Ev),
              term_string(S0, S) ),
            Linea),
    ocupacion_json(Ivs, Ocup),
    ( se_puede_abrir_ahora(Si, No) -> true ; Si = [], No = [] ),
    ( janus_listo -> J = true ; J = false ).

plan_json(K, Json, Ivs) :-
    planificables(Zs),
    (   decide(Zs, calendario(K, N, Cal), Expl)
    ->  KJ = K, Tipo = calendario
    ;   once(decide(Zs, P0, Expl)),
        (   P0 = calendario(KJ, N, Cal) -> Tipo = calendario
        ;   P0 = no_cabe(Ts, Fallas), Tipo = no_cabe, KJ = 0, N = 0
        )
    ),
    (   Tipo == calendario
    ->  intervalos(Cal, Ivs), Fallas = []
    ;   intervalos_plan(Ts, Fallas, Ivs)
    ),
    findall(T, (member(Iv, Ivs), barra_json(Iv, Fallas, T)), Barras),
    findall(F, (member(Fa, Fallas), falla_json(Fa, F)), FJ),
    findall(_{zona: Z, lineas: L}, member(explicacion(Z, L), Expl), EJ),
    Json = _{tipo: Tipo, k: KJ, n: N, barras: Barras, fallas: FJ, explicacion: EJ}.

barra_json(iv(Z, I, F), Fallas, _{zona: ZS, ramal: R, inicio: I, fin: F,
                                  hora_inicio: HI, hora_fin: HF, tipo: Tipo}) :-
    hora(I, HI), hora(F, HF),
    (   Z = linea(_) -> ZS = "fuga", R = "-", Tipo = fuga
    ;   ZS = Z, zona(Z, R),
        (   valvula_ocupada(Z, Por) -> Tipo = Por
        ;   memberchk(recortada(Z, _, _, _), Fallas) -> Tipo = recortada
        ;   Tipo = completo )
    ).

falla_json(recortada(Z, T, M, D), _{zona: Z, tipo: recortada, inicio: T, minutos: M, dosis: D}).
falla_json(sin_riego(Z, D), _{zona: Z, tipo: sin_riego, minutos: 0, dosis: D}).

zona_json(Z, _{ zona: Z, ramal: R, cultivo: Cu, dueno: Du, prioridad: P,
                requiere: Req, dosis: Dos, cubierta: Cub,
                valvula: _{estado: VE, evidencia: VEv},
                lluvia: Ll, riego: Ri, reclamo: Rec,
                decision: _{accion: AcS, texto: AcT},
                que_falta: QF }) :-
    zona(Z, R), cultivo(Z, Cu), dueno(Z, Du), prioridad(Z, P),
    requiere(Z, Req), dosis_pendiente(Z, Dos),
    ( cubierta(Z) -> Cub = true ; Cub = false ),
    estado_valvula(Z, VE, VEv),
    ( mojo_lluvia(Z, LR, LEv) -> Ll = _{resultado: LR, evidencia: LEv} ; Ll = null ),
    ( riego_real(Z, RC, RLo, RHi, REv)
    -> Ri = _{clase: RC, minimo: RLo, maximo: RHi, evidencia: REv} ; Ri = null ),
    ( situacion(Z, reclamo(RR), _) -> term_string(RR, Rec) ; Rec = null ),
    ( que_hago(Z, Ac, AcT) -> term_string(Ac, AcS) ; AcS = "no_se_sabe", AcT = "Sin decision." ),
    ( que_falta(Z, Cs) -> findall(T, (member(C, Cs), texto_cambio(Z, C, T)), QF) ; QF = [] ).

texto_cambio(_, ya_riega_completa, "Nada: ya riega su dosis completa.").
texto_cambio(_, nada_que_regar, "Nada: no tiene dosis pendiente.").
texto_cambio(_, ningun_cambio_simple, "Ningun cambio simple de ventana, bomba o prioridad lo resuelve.").
texto_cambio(_, ventana_hasta(W), T) :- ventana(_, F), Mas is W - F, hora(W, H),
    format(string(T), "Alargar la ventana hasta las ~w (~w min mas).", [H, Mas]).
texto_cambio(_, bomba(B), T) :- format(string(T), "Una bomba de ~w zonas a la vez.", [B]).
texto_cambio(_, ceder(O, M), T) :- format(string(T), "Que ~w (mismo ramal) ceda ~w min de su dosis.", [O, M]).
texto_cambio(Z, subir_prioridad(P), T) :- format(string(T), "Subir la prioridad de ~w a ~w.", [Z, P]).
texto_cambio(_, reparar_valvula(V), T) :- format(string(T), "Reparar la valvula atorada de ~w.", [V]).
texto_cambio(_, confirmar_cierre(V), T) :- format(string(T), "Confirmar que la valvula de ~w cerro (revision en campo).", [V]).
texto_cambio(_, esperar_cierre(V), T) :- format(string(T), "Esperar a que cierre la valvula de ~w.", [V]).

% Ocupacion de la bomba cada 15 min (la cuenta la hace Prolog).
ocupacion_json(Ivs, Lista) :-
    inicio_plan(T0), ventana(_, Fin), Ult is Fin - 1, bomba(B),
    findall(_{minuto: T, hora: H, abiertas: N, bomba: B, zonas: Zs},
            ( between(T0, Ult, T), (T - T0) mod 15 =:= 0, hora(T, H),
              abiertas_en(T, Ivs, N),
              findall(ZS, (member(iv(Z, I, F), Ivs), I =< T, T < F, nombre(Z, ZS)), Zs) ),
            Lista).

nombre(linea(_), "fuga") :- !.
nombre(Z, Z).

% -------------------------------------------------------------
% POST /api/escenario  {"nombre": "lluvia"}
% -------------------------------------------------------------
api_escenario(Request) :-
    http_read_json_dict(Request, In),
    get_dict(nombre, In, NS), atom_string(N, NS),
    (   escenario(N, _, _)
    ->  cargar_escenario(N), estado_json(1, J), reply_json_dict(J)
    ;   reply_json_dict(_{error: "Escenario desconocido"}, [status(400)])
    ).

% -------------------------------------------------------------
% POST /api/ajustes  {"bomba":2, "eto_hoy":7.5, "ventana_fin":540,
%                     "requiere":{"z1":45}, "prioridad":{"z3":"alta"}}
% El servidor valida cada dato antes de cambiar un hecho.
% -------------------------------------------------------------
api_ajustes(Request) :-
    http_read_json_dict(Request, In),
    catch(( ajustes_a_hechos(In, Hechos),
            forall(member(H, Hechos), aplicar_hecho(H)),
            retractall(escenario_actual(_)), assertz(escenario_actual(modificado)),
            estado_json(1, J), reply_json_dict(J) ),
          error(dato_invalido(Msg), _),
          reply_json_dict(_{error: Msg}, [status(400)])).

ajustes_a_hechos(In, Hechos) :-
    findall(H, ajuste(In, H), Hechos).

ajuste(In, bomba(B)) :- get_dict(bomba, In, B), entero_en(B, 1, 6, "bomba").
ajuste(In, eto(hoy, E)) :- get_dict(eto_hoy, In, E), numero_en(E, 1, 15, "ETo").
ajuste(In, ventana(I, F)) :- get_dict(ventana_fin, In, F), ventana(I, _),
    Min is I + 60, Max is I + 1440, entero_en(F, Min, Max, "fin de ventana").
ajuste(In, requiere(Z, M)) :- get_dict(requiere, In, D), get_dict(K, D, M),
    zona_valida(K, Z), entero_en(M, 0, 600, "minutos").
ajuste(In, prioridad(Z, P)) :- get_dict(prioridad, In, D), get_dict(K, D, PS),
    zona_valida(K, Z), atom_string(P, PS),
    ( nivel(P, _) -> true ; throw(error(dato_invalido("prioridad: alta, media o baja"), _)) ).

zona_valida(K, Z) :- atom_string(Z, K),
    ( zona(Z, _) -> true ; throw(error(dato_invalido("zona desconocida"), _)) ).
entero_en(X, Lo, Hi, _) :- integer(X), X >= Lo, X =< Hi, !.
entero_en(_, Lo, Hi, Que) :- format(string(M), "~w: entero entre ~w y ~w", [Que, Lo, Hi]),
    throw(error(dato_invalido(M), _)).
numero_en(X, Lo, Hi, _) :- number(X), X >= Lo, X =< Hi, !.
numero_en(_, Lo, Hi, Que) :- format(string(M), "~w: numero entre ~w y ~w", [Que, Lo, Hi]),
    throw(error(dato_invalido(M), _)).

% -------------------------------------------------------------
% POST /api/validar  {"turnos":[{"zona":"z1","inicio":0}, ...]}
% El usuario acomoda turnos en la interfaz; Prolog dice si es valido.
% -------------------------------------------------------------
api_validar(Request) :-
    http_read_json_dict(Request, In),
    (   get_dict(turnos, In, Ts),
        catch(findall(turno(Z, I),
                      ( member(T, Ts), get_dict(zona, T, ZS), atom_string(Z, ZS),
                        zona(Z, _), get_dict(inicio, T, I), integer(I) ),
                      Cal), _, fail)
    ->  condiciones(Cal, Cs),
        findall(_{condicion: N, resultado: R, detalle: D}, member(cond(N, R, D), Cs), CJ),
        ( calendario_valido(Cal) -> V = true ; V = false ),
        reply_json_dict(_{valido: V, condiciones: CJ})
    ;   reply_json_dict(_{error: "Turnos mal formados"}, [status(400)])
    ).

% -------------------------------------------------------------
% GET /api/hipotesis?eto=10   que pasaria si (sin tocar los hechos)
% -------------------------------------------------------------
api_hipotesis(Request) :-
    http_parameters(Request, [eto(E, [number, optional(true)]),
                              bomba(B, [integer, optional(true)]),
                              ventana_fin(W, [integer, optional(true)])]),
    findall(C, ( nonvar(E), C = eto(hoy, E)
               ; nonvar(B), C = bomba(B)
               ; nonvar(W), ventana(I, _), C = ventana(I, W) ), Cambios),
    que_pasaria_si(Cambios, resultado(Antes, Despues)),
    texto_resumen(Antes, TA), texto_resumen(Despues, TD),
    reply_json_dict(_{antes: TA, despues: TD}).

texto_resumen(cabe(N, Fin), T) :- hora(Fin, H),
    format(string(T), "Cabe: ~w calendarios validos; el primero termina a las ~w.", [N, H]).
texto_resumen(no_cabe(Zs), T) :-
    format(string(T), "No cabe: se le falla a ~w.", [Zs]).

% GET /api/por_que?zona=z3&otra=z4
api_por_que(Request) :-
    http_parameters(Request, [zona(Z, [atom]), otra(O, [atom])]),
    ( por_que(Z, O, T) -> true ; T = "No hay respuesta." ),
    reply_json_dict(_{respuesta: T}).

% -------------------------------------------------------------
% GET /api/grafica.png?k=1   Prolog calcula, Python (Janus) dibuja
% -------------------------------------------------------------
api_grafica(Request) :-
    (   janus_listo
    ->  http_parameters(Request, [k(K, [integer, default(1)])]),
        plan_json(K, Plan, _),
        get_dict(barras, Plan, Bs),
        findall([ZS, R, I, F, T],
                ( member(B, Bs), get_dict(zona, B, ZS), get_dict(ramal, B, R),
                  get_dict(inicio, B, I), get_dict(fin, B, F), get_dict(tipo, B, T) ),
                Barras),
        ventana(VI, VF),
        findall([M, H], (between(VI, VF, M), (M - VI) mod 60 =:= 0, hora(M, H)), Marcas),
        tmp_file_stream(Ruta, S, [extension(png)]), close(S),
        dir_gemelo(D), directory_file_path(D, py, Py),
        py_add_lib_dir(Py),
        py_call(grafica:dibujar(Barras, Marcas, Ruta), _),
        http_reply_file(Ruta, [unsafe(true), headers([cache_control('no-store')])], Request)
    ;   reply_json_dict(_{error: "Janus no esta disponible en este SWI-Prolog"}, [status(501)])
    ).
