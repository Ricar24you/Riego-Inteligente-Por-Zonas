% =============================================================
% escenarios.pl  -  Noches de prueba para las 5 situaciones
%
% escenario(Nombre, Descripcion, Cambios): Cambios son hechos que
% reemplazan o se agregan a la noche normal de hechos.pl.
% Todos los numeros son SUPUESTOS pequenos (ver SUPUESTOS.md).
% Se cargan con cargar_escenario(Nombre).
% =============================================================

% Situacion 1: la noche que si cabe (los hechos de hechos.pl, sin cambios).
escenario(noche_normal,
    "Situacion 1. Noche normal: todo cabe en la ventana.",
    []).

% Situacion 2: ola de calor. La ETo sube de 5 a 7.5 mm/dia (dentro del
% rango ~2 a ~7-8 del problema original) y la demanda sube 1.5 veces.
% z3 (hortaliza recien trasplantada, dueno_2) y z4 (arbol joven, dueno_3)
% son prioridad alta y comparten el ramal b: no caben las dos.
escenario(ola_de_calor,
    "Situacion 2. Ola de calor: el programa no cabe; z3 y z4 son alta y comparten ramal.",
    [ eto(hoy, 7.5),
      requiere(z1, 90),  requiere(z2, 60),
      requiere(z3, 180), requiere(z4, 150),
      requiere(z5, 120), requiere(z6, 90),
      prioridad(z3, alta), prioridad(z4, alta) ]).

% Situacion 3a: valvula atorada. Ya regaron z1, z3 y z5; son las 00:00
% (minuto 120). Todo se reporto cerrado, pero el caudal marca ~20 L/min
% (una zona) y la humedad de z3 sigue subiendo.
escenario(valvula_atorada,
    "Situacion 3. Se mando cerrar z3, el controlador dice que cerro, pero el agua sigue y su suelo se moja.",
    [ ahora(120),
      requiere(z1, 0), requiere(z3, 0), requiere(z5, 0),
      orden(z1, abrir, 0), evento(controlador, z1, abrio, 0),
      orden(z1, cerrar, 45), evento(controlador, z1, cerro, 45),
      orden(z3, abrir, 0), evento(controlador, z3, abrio, 0),
      orden(z3, cerrar, 60), evento(controlador, z3, cerro, 60),
      orden(z5, abrir, 0), evento(controlador, z5, abrio, 0),
      orden(z5, cerrar, 60), evento(controlador, z5, cerro, 60),
      lectura(caudalimetro, caudal, 21, 100),
      lectura(caudalimetro, caudal, 20, 110),
      lectura(caudalimetro, caudal, 19, 120),
      lectura(humedad(z1), humedad, 28, 70), lectura(humedad(z1), humedad, 28, 115),
      lectura(humedad(z3), humedad, 31, 70), lectura(humedad(z3), humedad, 39, 115),
      lectura(humedad(z5), humedad, 30, 70), lectura(humedad(z5), humedad, 31, 115) ]).

% Situacion 3b: mismo caudal de mas, pero ninguna humedad sube: fuga.
escenario(fuga,
    "Situacion 3. Caudal de mas sin que ningun suelo se moje: fuga en la linea.",
    [ ahora(120),
      requiere(z1, 0), requiere(z3, 0), requiere(z5, 0),
      orden(z1, abrir, 0), evento(controlador, z1, abrio, 0),
      orden(z1, cerrar, 45), evento(controlador, z1, cerro, 45),
      orden(z3, abrir, 0), evento(controlador, z3, abrio, 0),
      orden(z3, cerrar, 60), evento(controlador, z3, cerro, 60),
      orden(z5, abrir, 0), evento(controlador, z5, abrio, 0),
      orden(z5, cerrar, 60), evento(controlador, z5, cerro, 60),
      lectura(caudalimetro, caudal, 21, 100),
      lectura(caudalimetro, caudal, 20, 110),
      lectura(caudalimetro, caudal, 19, 120),
      lectura(humedad(z1), humedad, 28, 70), lectura(humedad(z1), humedad, 28, 115),
      lectura(humedad(z3), humedad, 31, 70), lectura(humedad(z3), humedad, 32, 115),
      lectura(humedad(z5), humedad, 30, 70), lectura(humedad(z5), humedad, 31, 115) ]).

% Situacion 4: lluvia a las 23:40 (minuto 100); son las 00:30 (minuto 150).
% Lo pendiente no cabia: z2 se quedaba corta en el ramal a.
% El pluviometro esta en un extremo; z5 esta bajo cubierta; el sensor de
% z4 da 140 % (imposible) y z6 no reporto despues de la lluvia.
escenario(lluvia,
    "Situacion 4. Llueve a mitad del programa: cada zona se decide por su suelo.",
    [ ahora(150),
      requiere(z1, 180), requiere(z2, 200),
      requiere(z3, 120), requiere(z4, 90),
      requiere(z5, 150), requiere(z6, 60),
      prioridad(z2, media),
      lectura(pluviometro, lluvia, 6, 100),
      lectura(humedad(z1), humedad, 24, 90), lectura(humedad(z1), humedad, 36, 145),
      lectura(humedad(z2), humedad, 20, 90), lectura(humedad(z2), humedad, 21, 145),
      lectura(humedad(z3), humedad, 22, 90), lectura(humedad(z3), humedad, 23, 145),
      lectura(humedad(z4), humedad, 25, 90), lectura(humedad(z4), humedad, 140, 145),
      lectura(humedad(z5), humedad, 30, 90), lectura(humedad(z5), humedad, 30, 145),
      lectura(humedad(z6), humedad, 27, 90) ]).

% Situacion 5: se fue la luz. El controlador se reinicio en SU minuto 90
% y la luz volvio en el minuto 110 del servidor; son las 01:20 (200).
% El reloj del servidor va de 5 a 10 min adelante (desfase_relojes/2).
% dueno_3 reclama que su zona no se rego (es dueno de z4 y z5).
escenario(apagon,
    "Situacion 5. El controlador se reinicio a mitad del turno: cuanto rego de verdad cada zona.",
    [ ahora(200),
      dosis_programada(z1, 45), dosis_programada(z2, 30),
      dosis_programada(z3, 60), dosis_programada(z4, 45),
      dosis_programada(z5, 60), dosis_programada(z6, 45),
      requiere(z1, 0), requiere(z2, 0), requiere(z3, 20),
      requiere(z4, 0), requiere(z5, 60), requiere(z6, 0),
      evento(controlador, z1, abrio, 0),  evento(controlador, z1, cerro, 45),
      evento(controlador, z2, abrio, 45), evento(servidor,    z2, cerro, 82),
      evento(controlador, z3, abrio, 0),  evento(controlador, z3, cerro, 40),
      evento(controlador, z4, abrio, 60),
      evento(controlador, z6, abrio, 0),  evento(controlador, z6, cerro, 45),
      evento(controlador, sistema, reinicio, 90),
      evento(servidor, sistema, reconexion, 110),
      reclamo(z4), reclamo(z5) ]).
