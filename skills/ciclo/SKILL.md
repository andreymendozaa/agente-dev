---
name: ciclo
description: Ejecuta un ciclo Builder/Verifier con meta verificable, presupuesto de intentos, condición de parada y escalamiento a una persona. Usar cuando un defecto o criterio no se resuelve con un solo intento, o cuando pidan un goal, un loop o trabajo autónomo controlado.
argument-hint: "<meta o defecto> [máximo de vueltas]"
---
# Ciclo Builder / Verifier

Entrada: `$ARGUMENTS`

## 1. Escribe la meta antes de tocar nada
Si algo de esto no se puede completar, el problema aún no está listo para un ciclo: acláralo primero.

| Campo | Ejemplo |
|---|---|
| Resultado único | Dos reservas simultáneas nunca toman el mismo cupo |
| Comprobación | Comando o prueba que hoy falla y debe pasar |
| Lectura previa | HU, contrato, archivos |
| Puede cambiar | Carpeta o archivos |
| No puede cambiar | Contrato, esquema, otras HU |
| Presupuesto | 3 vueltas por defecto, 5 como máximo |
| Se detiene y consulta si | Hay que cambiar contrato o esquema, agregar una dependencia, debilitar una prueba, o aparece una alerta |

¿Basta un solo intento? Entonces no uses el ciclo.

## 2. Vuelta
1. **Rojo**: comprueba que la prueba falla y por la razón correcta.
2. **Builder** (`agente-dev:backend`, `frontend` o `integrador`): el cambio mínimo. Recibe solo la meta y el último informe del verificador.
3. **Verifier** (`agente-dev:verificador`), siempre un agente distinto: meta, diff y ejecución real. Responde PASS o FAIL con causa concreta.
4. Registra la vuelta. Con FAIL, la siguiente parte de esa causa, no de repetir lo mismo.

## 3. Final
- **PASS**: la comprobación pasa, la suite relacionada también, y se repitió si el fallo dependía del orden o de datos acumulados.
- **BLOQUEADO**: se acabó el presupuesto o la misma causa apareció dos veces. Entrega lo aprendido y la decisión que necesitas.

Nunca llegues a PASS omitiendo, borrando o ablandando pruebas.

Guarda el registro en `docs/ciclos/CICLO-NN-nombre.md`:
`vuelta | qué cambió | pruebas | veredicto | causa | decisión`, y al inicio la tabla de la meta.

## Relación con los comandos de Claude Code
`/goal` mantiene la sesión trabajando hasta que se cumple una condición: úsalo con la meta de arriba. `/loop` repite un prompt cada cierto tiempo: sirve para vigilar algo, no para este ciclo.
