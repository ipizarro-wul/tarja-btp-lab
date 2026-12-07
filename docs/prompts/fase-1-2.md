# Prompt para Claude Code — Fases 1 y 2

Pégalo en Claude Code (VS Code, terminal de WSL, en la raíz del repo). Empieza en **modo plan**
(Shift+Tab hasta *plan mode*) para revisar el plan antes de que toque archivos.

---

```text
Vamos a construir las fases 1 y 2 del laboratorio. Antes de proponer nada, lee CLAUDE.md,
docs/plan.md, docs/hallazgos.md, mta.yaml y deploy/dev.mtaext. Respeta las reglas de oro de
CLAUDE.md en todo momento (datos ficticios, cero credenciales en archivos o en la salida, pasos
humanos los hago yo, no avanzar de fase sin cumplir el criterio de «listo»).

Estoy aprendiendo SAP: cada vez que uses algo propio de SAP (MTA, HDI, VCAP_SERVICES, plugins de
.hdiconfig, buildpacks, etc.), explícalo en una o dos frases con un equivalente que conozca.

Primero dame un plan por pasos para la fase 1 y espera mi aprobación. No empieces la fase 2
hasta que yo confirme que la fase 1 cumplió su criterio.

## Fase 1 — App mínima en Cloud Foundry

Objetivo: tarja-app (NestJS) desplegada como imagen Docker con GET /health.

1. apps/tarja-app: proyecto NestJS con TypeScript estricto y Node 22 ("engines": "22.x").
   - GET /health → 200 con { status: "ok", version, uptimeSeconds }. Sin dependencias externas.
   - Escucha en process.env.PORT (Cloud Foundry lo inyecta), por defecto 8080.
   - Logs en JSON a stdout (Cloud Foundry los recoge; equivale a los logs de Heroku).
   - Prueba unitaria del controlador de salud con Jest.
2. Dockerfile multi-etapa:
   - Base con glibc (node:22-bookworm-slim o equivalente; verifica que @sap/hana-client soporta
     esa plataforma, porque se usará en la fase 2), usuario no root, sólo dependencias de
     producción en la imagen final, EXPOSE 8080.
   - .dockerignore. Imagen linux/amd64.
   - Comando de prueba local: docker run -p 8080:8080 y curl localhost:8080/health.
3. Publicación: dime el comando exacto de docker buildx build --platform linux/amd64 ... --push
   hacia ghcr.io/<mi-usuario>/tarja-app:0.1.0. El docker login lo hago yo. Recuérdame que el
   paquete de GHCR debe quedar público (o dime qué falta para usarlo privado sin poner
   credenciales en el repo).
4. Reemplaza REEMPLAZAR por mi usuario de GitHub en mta.yaml y deploy/*.mtaext (pregúntamelo).
5. mbt build -p=cf y cf deploy mta_archives/tarja-lab_0.1.0.mtar -e deploy/dev.mtaext.
   Antes del deploy, pídeme confirmar que la instancia HANA está RUNNING (el módulo
   tarja-db-deployer y el servicio tarja-hdi ya están en el mta.yaml; si db/ todavía no tiene
   contenido, propón la forma mínima de que el despliegue de la fase 1 no falle, por ejemplo
   comentar temporalmente el módulo, y explícame la opción que eliges).
6. Si Cloud Foundry rechaza la imagen Docker: no improvises. Muéstrame el error exacto, regístralo
   en docs/hallazgos.md y propón el cambio mínimo a buildpack (módulo type: nodejs con path
   apps/tarja-app). Espera mi aprobación antes de cambiarlo.

Criterio de «listo» de la fase 1 (muestra la evidencia de cada punto):
- cf app tarja-app en estado running.
- curl -i https://<ruta>/health → HTTP 200 con el JSON esperado.
- docs/hallazgos.md dice si Docker fue aceptado (con evidencia) y cuánta memoria usa la app
  (cf app tarja-app).

## Fase 2 — HDI y persistencia (sólo cuando yo apruebe el cierre de la fase 1)

Objetivo: el MTA crea las tablas en el contenedor HDI y la app inserta y lee una tarja.

1. db/ (módulo HDI, tipo hdb en el mta.yaml):
   - package.json con @sap/hdi-deploy y el cliente que requiera (desde la v5 no los incluye).
     Verifica en npm las versiones vigentes y fíjalas. Script start según su README.
   - src/.hdiconfig con los plugins necesarios para .hdbmigrationtable y .hdbtable en HANA
     Cloud. Explícame qué hace .hdiconfig (es el mapa extensión de archivo → plugin de HDI).
   - Tres tablas con datos ficticios, identificadores en MAYÚSCULAS, UUID como NVARCHAR(36):
     · TARJA (.hdbmigrationtable, versión 1): ID, FECHA_LABOR, CUADRILLA_COD, TRABAJADOR_ALIAS,
       LABOR_COD, CANTIDAD DECIMAL(12,3), UNIDAD, ESTADO, CLAVE_IDEMPOTENCIA (única),
       CREADO_EN y ACTUALIZADO_EN (TIMESTAMP en UTC).
     · ENVIO (.hdbtable): ID, TARJA_ID, DESTINO, ESTADO, INTENTOS, RESERVADO_HASTA,
       CLAVE_IDEMPOTENCIA (única), ULTIMO_ERROR, CREADO_EN, ACTUALIZADO_EN.
     · AUDITORIA (.hdbtable): ID, ENTIDAD, ENTIDAD_ID, ACCION, ACTOR, DETALLE (NCLOB), OCURRIDO_EN.
   - Explícame la diferencia práctica entre .hdbtable y .hdbmigrationtable (cómo se aplica un
     cambio de columna en cada uno y qué pasa con los datos), comparándolo con Flyway.
2. En tarja-app:
   - Módulo de base de datos que lee las credenciales del binding desde VCAP_SERVICES (servicio
     con tag "hana"), sin imprimirlas nunca, y crea un pool con @sap/hana-client. Al apagar la
     app (SIGTERM), cierra el pool.
   - GET /health/db → ejecuta SELECT 1 FROM DUMMY y responde 200 o 503.
   - POST /tarjas: valida el cuerpo (class-validator), genera el UUID en la app y, en UNA
     transacción (autocommit desactivado), inserta la TARJA y una fila de AUDITORIA. Si la
     CLAVE_IDEMPOTENCIA ya existe, devuelve la tarja existente (200) sin duplicar; si es nueva,
     201. Consultas siempre parametrizadas.
   - GET /tarjas/:id → 200 o 404.
   - Repositorio propio detrás de una interfaz; pruebas unitarias del servicio con el
     repositorio simulado.
3. scripts/smoke.sh <url-base>: crea una tarja ficticia, la lee, repite el POST con la misma
   clave y comprueba que el ID no cambia. Sale con código distinto de 0 si algo falla.
4. Despliegue: nueva imagen 0.2.0, actualizar deploy/dev.mtaext, mbt build, cf deploy.
   Usa scripts/vcap-shape.sh tarja-app si necesitas ver la forma del binding.
5. Prueba de migración: crea la versión 2 de TARJA agregando una columna (por ejemplo
   OBSERVACION NVARCHAR(500)), redespliega y comprueba que la tarja creada antes sigue ahí.

Criterio de «listo» de la fase 2 (muestra la evidencia de cada punto):
1. cf deploy termina OK y cf logs tarja-db-deployer --recent muestra el despliegue HDI exitoso;
   las tres tablas existen en el esquema TARJA_DEV (dime cómo verlo en Database Explorer).
2. scripts/smoke.sh https://<ruta> pasa: 201 al crear, 200 al leer con los mismos datos y el mismo
   ID al repetir la clave idempotente.
3. Tras la versión 2 de TARJA, la tarja del punto 2 sigue existiendo y la columna nueva aparece.
4. git status limpio de secretos: no hay default-env.json, .env ni credenciales en el historial.

Al cerrar cada fase, agrega a docs/hallazgos.md lo aprendido: qué funcionó distinto de lo
esperado, tiempos de despliegue, memoria usada y cualquier decisión tomada.
```

---

## Cómo revisar lo que entrega
- En la fase 1, lo crítico es si la imagen Docker se acepta. Ese resultado alimenta la
  deliberación de empaquetado.
- En la fase 2, pide que te muestre el contenido de `.hdiconfig` y de la migración v2 antes de
  desplegar: es donde más se aprende de HDI.
- Si Claude Code quiere correr `cf env`, `cf service-key` o leer `default-env.json`, la
  configuración del repo lo bloquea; no lo autorices.
