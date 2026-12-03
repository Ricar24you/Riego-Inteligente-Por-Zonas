# Gemelo digital en Prolog (extension del proyecto de riego)

Extension en SWI-Prolog del simulador Erlang/OTP de este repositorio, segun el reto
`gemelo/PROBLEMA.md` del proyecto #3 de `tectijuana/logicfun-proyectos`.

## Estado

| Situacion | Estado |
|---|---|
| 1. La noche que si cabe | En progreso: hechos y pruebas listos; falta escribir `calendario_valido/1` |
| 2 a 5 | Pendientes |

Las pruebas de la Situacion 1 **fallan a proposito** hasta que se escriba la regla.

## Archivos

- `hechos.pl`: escenario reducido (6 zonas, 3 ramales, bomba de 3). Todos los numeros son supuestos de ejemplo.
- `reglas.pl`: reglas del gemelo.
- `tests/reglas_tests.pl`: pruebas plunit.

## Ejecutar

Desde esta carpeta:

```
swipl -g run_tests -t halt tests/reglas_tests.pl
```
