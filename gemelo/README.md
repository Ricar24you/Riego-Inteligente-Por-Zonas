# Gemelo digital del riego por zonas (SWI-Prolog)

Extension en SWI-Prolog del simulador Erlang/OTP de este repositorio, segun el reto
`proyectos/03-riego-por-zonas/gemelo/PROBLEMA.md` de `tectijuana/logicfun-proyectos`.

Escenario reducido: 6 zonas, 3 ramales (dos zonas por ramal), una bomba de 3 zonas a la
vez y una ventana nocturna de 8 horas (22:00 a 06:00).

## Como correrlo

Desde esta carpeta:

```
swipl -g run_tests -t halt tests/reglas_tests.pl    # 45 pruebas plunit
swipl servidor.pl                                    # interfaz en http://localhost:8081
```

- Se probo con SWI-Prolog 11.0.0 (con Janus) y con 9.0.4 (sin Janus); las 45 pruebas pasan en los dos.
- La grafica usa Python con Janus. Necesita SWI-Prolog con Janus y `sudo apt install -y python3-matplotlib`.
  Sin Janus todo lo demas funciona y la grafica avisa que no esta disponible.
- En AWS: para verlo desde el navegador, abre el puerto 8081 en el Security Group de la
  instancia y entra a `http://IP-PUBLICA:8081`. Cierra el puerto al terminar la demo.

## Archivos

| Archivo | Que tiene |
|---|---|
| `hechos.pl` | La noche normal: zonas, ramales, dosis, prioridades, umbrales. Todo es supuesto. |
| `escenarios.pl` | Una noche por situacion: ola de calor, valvula atorada, fuga, lluvia, apagon. |
| `reglas.pl` | Todas las reglas, `decide/3`, `situacion/3` y las cinco preguntas. |
| `servidor.pl` | Servidor web en Prolog: archivos de `web/` y JSON bajo `/api/`. |
| `tests/reglas_tests.pl` | Pruebas plunit: por lo menos una por situacion, mas las cinco preguntas. |
| `web/` | Interfaz basada en el diseno de Google Stitch. Solo pregunta y muestra. |
| `py/grafica.py` | Grafica del calendario con matplotlib. La llama Prolog con Janus. |
| `SUPUESTOS.md` | Cifras inventadas y cifras del problema original. |
| `DEFENSA.md` | Guia corta para explicar cada regla. |

## Arquitectura

```
navegador (web/)  --HTTP-->  servidor.pl  -->  reglas.pl  -->  hechos.pl + escenarios.pl
     solo muestra             JSON /api/        decide            estado del predio
                                   |
                                   +--> Janus --> py/grafica.py (solo dibuja)
```

- Ninguna regla del dominio vive en JavaScript ni en Python. La interfaz manda cambios
  (bomba, ETo, ventana, dosis, prioridad) y el servidor los valida antes de tocar un hecho.
- Sin reloj del sistema: el "ahora" es el hecho `ahora/1`.

## API

| Ruta | Para que |
|---|---|
| `GET /api/estado?k=1` | Todo: calendario K de N (o plan con fallas), explicacion, zonas, valvulas, lluvia, riego real, ocupacion de la bomba, que falta |
| `POST /api/escenario` | `{"nombre":"lluvia"}` carga una noche |
| `POST /api/ajustes` | `{"bomba":2,"eto_hoy":7.5,"ventana_fin":540,"requiere":{"z1":45},"prioridad":{"z3":"alta"}}` |
| `POST /api/validar` | `{"turnos":[{"zona":"z1","inicio":0}, ...]}`: valida un calendario acomodado a mano (se cumple / no se cumple / no se sabe) |
| `GET /api/hipotesis?eto=10` | Que pasaria si, sin cambiar los hechos |
| `GET /api/por_que?zona=z3&otra=z4` | Por que una zona va despues de otra |
| `GET /api/grafica.png?k=1` | Grafica hecha por Python via Janus |

## Las cinco preguntas, con las mismas reglas

| Pregunta | Consulta |
|---|---|
| Que hago con la zona 4 ahora (decision) | `?- que_hago(z4, Accion, Texto).` |
| Por que la zona 3 va despues de la 4 (explicacion) | `?- por_que(z3, z4, Texto).` |
| Cuales calendarios son validos (todas las respuestas) | `?- planificables(Zs), decide(Zs, Plan, Expl).` y pedir mas con `;` |
| Que tendria que cambiar para que z3 riegue completa (al reves) | `?- cargar_escenario(ola_de_calor), que_falta(z3, C).` |
| Que pasaria si la ETo sube al doble (hipotesis) | `?- que_pasaria_si([eto(hoy, 10)], R).` |

`situacion/3` funciona en cualquier sentido: `situacion(z3, S, Ev)` (que le pasa a z3) o
`situacion(Z, valvula_atorada, Ev)` (cual valvula esta atorada).

## Situaciones y escenario de cada una

| Situacion | Escenario | Lo que deduce el gemelo |
|---|---|---|
| 1. La noche que si cabe | `noche_normal` | 8 calendarios validos; explica por que cada zona quedo en su turno |
| 2. No cabe | `ola_de_calor` | Con ETo 7.5 el ramal b necesita 495 min; z3 y z4 son alta y gana z4 por menor dosis; z3 recortada a 255 de 270; la ventana tendria que llegar a 06:15; agrandar la bomba no basta |
| 3. Valvula atorada o fuga | `valvula_atorada`, `fuga` | Orden y reporte dicen cerrada, el caudal sobra y la humedad de z3 sube: atorada. La bomba queda en 2 y z4 (mismo ramal) se queda sin riego. Si ninguna humedad sube: fuga. Si faltan datos o son imposibles: no se sabe |
| 4. Lluvia | `lluvia` | z1 mojada (se suspende), z2 y z3 no, z5 bajo cubierta no; z4 lectura imposible y z6 sin lectura: no se sabe. La lluvia rescata a z2 |
| 5. Apagon | `apagon` | z1 y z6 completo, z3 parcial, z5 no rego, z2 no se sabe (los relojes dan 27 a 32 min contra 30), z4 sin cierre: se supone abierta y ocupa bomba y ramal |

## Erlang y Prolog: cada cosa en su lugar

En Erlang/OTP resolvi lo que pasa en el tiempo: procesos que viven y fallan
(`riego_valve`, `riego_controller`), un supervisor que los reinicia (`riego_sup`), la cola
del programador (`riego_schedule`) y el estado persistido que sobrevive a un reinicio. Eso
es concurrencia y tolerancia a fallas, y para eso esta hecho Erlang. En Prolog resolvi lo
que hay que deducir: acomodar seis zonas sin que se estorben (restricciones, con
backtracking que da todos los calendarios), decidir a quien se le falla con un criterio
declarado una sola vez, diagnosticar una valvula atorada a partir de datos que se
contradicen y distinguir "no se rego" de "no se sabe". En Erlang cada pregunta nueva seria
una funcion nueva; en Prolog son consultas sobre las mismas reglas, que sirven para
decidir, explicar, buscar todas las respuestas y preguntar al reves. El estado que guarda
Erlang (eventos de valvulas, lecturas, reinicios) es justo lo que el gemelo recibe como
hechos `evento/4` y `lectura/4`.
