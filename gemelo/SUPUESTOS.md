# Supuestos y cifras

## Cifras del problema original (verificadas en PROBLEMA.md del reto)

| Cifra | Donde se usa |
|---|---|
| La bomba soporta 3 zonas a la vez | `bomba(3)` |
| Ventana nocturna de 8 horas | `ventana(0, 480)` |
| ETo de ~2 mm/dia en invierno a ~7-8 mm/dia en verano | `eto(referencia, 5)`; la ola de calor usa 7.5 |
| ETc = ETo x Kc | `dosis/2` escala la dosis con ETo(hoy)/ETo(referencia), con Kc fijo por zona |

El reto pide verificar la fuente vigente antes de citar estas cifras fuera del curso.

## Supuestos del escenario reducido (decisiones mias, no cifras reales)

| Supuesto | Valor |
|---|---|
| Zonas y ramales | 6 zonas, 3 ramales: a = z1, z2; b = z3, z4; c = z5, z6 |
| Hora del minuto 0 | 22:00 (la ventana termina a las 06:00) |
| Dosis base (minutos con ETo de referencia) | z1 45, z2 30, z3 60, z4 45, z5 60, z6 45 |
| Prioridades | z1, z2, z5 alta; z3, z4 media; z6 baja (en la ola de calor z3 y z4 pasan a alta) |
| Cultivos y duenos | z3 hortaliza recien trasplantada (dueno_2), z4 arbol joven (dueno_3), etc. |
| Zona bajo cubierta | z5 (vivero) |
| Pluviometro | uno solo, en un extremo del predio |
| Regla de desempate | a igual prioridad, primero la de menor dosis; luego por nombre |
| Riego minimo que sirve | 15 min; menos que eso cuenta como sin riego |
| Caudal por valvula abierta | 20 L/min |
| Diferencia de caudal que todavia es normal | 8 L/min |
| Subida de humedad que cuenta | 5 puntos |
| Rangos posibles | caudal 0 a 100 L/min, humedad 0 a 100 %, lluvia 0 a 200 mm |
| Lecturas de caudal que se revisan | las de la ultima media hora |
| Desfase de relojes | el servidor va de 5 a 10 min adelante del controlador (valor exacto desconocido) |
| Valvula sin cierre despues de un reinicio | se supone abierta hasta que haya evidencia de lo contrario |
| Lluvia con dato que falta o es imposible | la zona queda en "no se sabe" y se sigue regando (criterio conservador) |
| Calendarios distintos | se cuentan los que no dejan esperas innecesarias (cada zona empieza en cuanto puede para un orden dado) |

Todos los numeros de `escenarios.pl` (minutos de los eventos, lecturas, mm de lluvia) son
pequenos e inventados para que cada situacion se vea clara.
