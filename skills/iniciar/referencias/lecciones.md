# Lecciones que valen en cualquier tecnología

Aprendidas en proyectos anteriores, sobre todo en [citas](https://github.com/andreymendozaa/citas).

## Código
- **Concurrencia:** en reservas, cupos o inventario usa una actualización condicional o una restricción única dentro de la transacción, y prueba dos solicitudes simultáneas: una gana y la otra recibe 409.
- **Datos ajenos:** responde 404 tanto si no existe como si pertenece a otro usuario.
- **Errores 500 ocultos:** prueba siempre identificadores inexistentes y ajenos.
- **Fechas:** guarda en UTC y fija la zona de negocio de forma explícita.
- **Datos semilla:** genera el hash de la contraseña con el mismo codificador de la aplicación y prueba el inicio de sesión; un hash copiado puede no coincidir.
- **Sesión:** acceso corto en memoria y renovación en cookie HttpOnly que rota. Si hay cookies, protege contra CSRF.
- **Eventos externos:** se envían después de confirmar la transacción, con identificador único para no duplicar, y su fallo no rompe la operación.

## Pruebas
- Cada prueba crea sus datos; no supone que la base está vacía ni que su registro es el primero.
- La base de pruebas es otra: si las pruebas recrean el esquema, usa un proyecto de contenedores o una base con nombre propio para no borrar la de la demostración.
- Primero una prueba que falle por la razón correcta y después el arreglo.

## Docker en Windows
- La API espera a que la base esté `healthy`.
- Carpetas de dependencias (`node_modules`, `.venv`, `vendor`) en un volumen propio: compartirlas entre Windows y Linux rompe los binarios.
- Los servidores de desarrollo necesitan escuchar en `0.0.0.0` y vigilar archivos por sondeo.
- Volúmenes de caché con nombre fijo (`agente_dev_maven`, `agente_dev_nuget`, `agente_dev_npm`, `agente_dev_pip`...) para reutilizar descargas entre proyectos.
- Puertos del equipo distintos a los habituales de la base de datos, para no chocar con una instalada.
- Credenciales siempre con `${VARIABLE}`; en `.env.example`, `__GENERAR__`. Son 32 caracteres hexadecimales para nombres con PASS y 96 para el resto. SQL Server exige mayúsculas y símbolos: usa `Aa1!${DB_PASSWORD}` en la configuración.

## Proceso
- Un documento o plan puede afirmar que algo existe sin que sea cierto: se comprueba en el código.
- Una herramienta configurada que nadie ejecuta no revisa nada: el análisis de código va en `verificar.sh` y en el pipeline desde la base.
- Dividir los commits por historia mientras se construye cuesta minutos; al final ya no se puede separar sin reescribir el historial.
- `core.hooksPath` no viaja con el repositorio: se activa en cada copia clonada y se documenta en el README.
- El contrato primero: evita que frontend y backend se construyan distintos.
