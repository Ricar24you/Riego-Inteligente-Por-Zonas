# Guia para defender el gemelo

Cada bloque dice que hace la regla, como se lee en espanol y que contestar si preguntan.

## 1. Calendario valido (Situacion 1)

```
calendario_valido(Zonas, Calendario) :-
    cada zona tiene turno, una sola vez, dentro de la ventana,
    ningun ramal riega dos zonas a la vez,
    la bomba nunca pasa su limite.
```

- **Se lee:** "un calendario es valido si cumple las cuatro condiciones a la vez". Es una
  restriccion, no un `if`.
- **Turno:** `turno(z1, 30)` = z1 empieza en el minuto 30. El fin es inicio + dosis, por
  eso la dosis va completa y seguida.
- **Traslape:** dos turnos chocan si `Inicio1 < Fin2` y `Inicio2 < Fin1`. Tocarse en el
  borde (uno termina a las 45 y el otro empieza a las 45) no es choque.
- **Bomba:** basta contar en los minutos en que algo empieza, porque ahi el conteo es maximo.
- **Todos los calendarios:** `todos_los_calendarios/2` prueba cada orden de zonas
  (`permutation/2`) y cada zona toma el primer hueco libre. Prolog da los 8 distintos con
  backtracking. El primero respeta la prioridad.
- **Pregunta probable:** "por que hay 8?" Porque hay 3 ramales y en cada uno se puede
  decidir que zona va primero: 2 x 2 x 2 = 8. Con bomba de 3 la bomba nunca es el limite.

## 2. No cabe (Situacion 2)

- **Se lee:** "si ningun orden acomoda a todas completas, reparto por prioridad; a quien no
  le cabe le doy el hueco mas grande, y si es menor de 15 min se queda sin riego".
- **Nunca en silencio:** `decide/3` regresa `no_cabe(Turnos, Fallas)` con el motivo.
- **Desempate:** esta escrito una sola vez como hecho, `desempate(menor_dosis)`. En la ola
  de calor z3 y z4 son alta; gana z4 porque su dosis (225) es menor que la de z3 (270).
- **Pregunta al reves:** `ventana_necesaria/2` busca (busqueda binaria) la ventana mas
  chica donde todo cabe: 495 min, 15 mas. `bomba_necesaria/2` falla porque el limite es el
  ramal, no la bomba.
- **Hipotesis:** `con_hipotesis/2` cambia hechos, consulta y los regresa como estaban.
  Por eso "que pasa si la ETo sube" usa las mismas reglas, sin duplicarlas.

## 3. Valvula atorada, fuga o no se sabe (Situacion 3)

```
orden y reporte dicen cerrada  +  caudal de mas  +  humedad de esa zona sube  =>  atorada
orden y reporte dicen cerrada  +  caudal de mas  +  ninguna humedad sube      =>  fuga
falta un dato o hay una lectura imposible                                     =>  no se sabe
```

- **Ningun dato dice "atorada":** se deduce porque los datos se contradicen.
- **Consecuencia:** la valvula atorada ocupa bomba y ramal hasta el final
  (`ocupaciones_fijas/1`). Por eso la capacidad util baja a 2 y z4, del mismo ramal que
  z3, se queda sin riego. El resto de la noche se recalcula con las mismas reglas.

## 4. Lluvia (Situacion 4)

- **Se lee:** "la lluvia moja una zona solo si su humedad subio despues de llover".
- El pluviometro solo dice que llovio; cada zona se decide por su suelo.
- **Tres resultados:** subio = si; hay datos y no subio = no; falta dato o es imposible
  (140 %) = no se sabe. "No se mojo" no es lo mismo que "no se sabe si se mojo".
- **Rescate:** se compara el plan con lluvia contra el plan sin lluvia (hipotesis). z2 se
  quedaba corta y con el espacio que libera z1 ya cabe.

## 5. Apagon (Situacion 5)

- **Se lee:** "lo regado es del momento en que abrio al momento en que cerro".
- Si apertura y cierre vienen del mismo reloj, el resultado es exacto. Si vienen de relojes
  distintos, el desfase (5 a 10 min) da un rango, no un numero: z2 rego entre 27 y 32 min
  y su dosis es 30, asi que el gemelo dice "no se sabe" en lugar de inventar certeza.
- **Sin cierre y con reinicio:** la valvula se supone abierta, ocupa bomba y ramal, y lo
  regado es un rango (z4: 30 a 120 min).
- **Clasificacion:** minimo >= dosis = completo; maximo < dosis = parcial (o no rego si es
  0); si la dosis queda dentro del rango = no se sabe.

## Por que Prolog y no un script

Con un `if` resuelves una zona con datos perfectos. Aqui las mismas reglas contestan
decision, explicacion, todas las respuestas, la pregunta al reves y la hipotesis. Ver la
tabla "Las cinco preguntas" en README.md.

## Como ensenarlo en vivo (5 minutos)

1. `swipl -g run_tests -t halt tests/reglas_tests.pl`: 45 pruebas pasan.
2. `swipl servidor.pl` y abre la pagina.
3. Noche normal: calendario 1 de 8; usa la flecha para ver otros.
4. Mueve z2 15 min con la flecha: el gemelo dice que choca con z1 en el ramal a.
5. Ola de calor: el aviso rojo, z3 recortada y "que falta".
6. Valvula atorada: z3 en rojo, bomba con 2 lugares, z4 sin riego.
7. Lluvia y apagon: los chips de "no se sabe".
8. Boton "Dibujar": Python dibuja lo que Prolog calculo.
