# Laboratorio de despliegue en SAP BTP (Cloud Foundry + HANA Cloud)

## Propósito
Laboratorio de aprendizaje para practicar una arquitectura NestJS sobre SAP BTP, Cloud Foundry
runtime, con SAP HANA Cloud mediante HDI y despliegue por MTA. No es un producto.
El usuario es arquitecto de software (NestJS, React, Android) y está aprendiendo SAP: cuando
introduzcas algo propio de SAP, explícalo en una o dos frases con un equivalente conocido
(de preferencia AWS o GCP; cuando calce mejor, GeneXus: KB, reorganización, Data Store,
Deployment Unit, GAM, DSO).

## Reglas de oro (no negociables)
1. **Sólo datos ficticios.** El repositorio es público. Nada de nombres de clientes, empresas,
   personas, RUT, correos reales, URLs, IDs de subcuenta ni GUIDs de org o space.
2. **Nunca credenciales en el repositorio** ni en la salida de comandos. Las credenciales llegan
   por bindings de Cloud Foundry (VCAP_SERVICES) o por secretos de GitHub.
   - No ejecutes `cf env`, `cf service-key` ni `cf curl` sobre `/env` o `/details`: imprimen
     credenciales. Para ver la forma de los bindings usa `scripts/vcap-shape.sh <app>`, que muestra
     sólo nombres, planes y claves, sin valores.
   - No leas `.env*` ni `default-env.json` (están bloqueados en `.claude/settings.json`).
   - Si alguna credencial aparece en la salida, detente, avísame y recomiéndame rotarla.
3. **No se pasa de fase sin cumplir su criterio de «listo»** (ver `docs/plan.md`). Al cerrar una
   fase, muestra la evidencia de cada criterio (comando y salida relevante).
4. **Pasos humanos:** `cf login --sso`, `docker login ghcr.io`, encender HANA y cualquier cosa en
   el cockpit de BTP los hago yo. Cuando llegues a uno, detente y dime exactamente qué hacer.
5. **Verifica antes de afirmar.** Versiones de paquetes `@sap/*`, planes de servicio, límites del
   trial o sintaxis del MTA: compruébalos en la documentación oficial o en npm, no de memoria.
6. Todo hallazgo (algo que no funcionó como dice la arquitectura, un límite, una decisión) va a
   `docs/hallazgos.md` con fecha, evidencia e impacto.

## Arquitectura objetivo
- **Cloud Foundry, dos apps** (como imágenes Docker; si el space no acepta Docker, buildpack y se
  registra el hallazgo):
  - `tarja-app`: NestJS (Núcleo + Security) con ruta HTTPS. Desde la fase 1.
  - `tarja-conector`: NestJS sin ruta (`no-route: true`, `health-check-type: process`). Fase 3.
- **HANA Cloud con un contenedor HDI** (`hana` / `hdi-shared`). El módulo `db/` lo despliega
  `@sap/hdi-deploy` (módulo MTA de tipo `hdb`).
- **Sin ORM:** acceso con `@sap/hana-client`, consultas parametrizadas y repositorios propios.
- **Una sola entrada pública.** Las apps no se llaman por HTTP entre sí: se coordinan con bandejas
  persistentes en HANA (patrón outbox): el envío escribe estado y fila de bandeja en la misma
  transacción; el Conector reserva con vencimiento, entrega con clave idempotente y registra.
- **Conectividad** (fase 4): SAP Cloud SDK (`@sap-cloud-sdk/connectivity`, `http-client`) con un
  destino `ERP_MOCK` hacia un mock OData con CSRF detrás del Cloud Connector.
- **Identidad** (fase 5): OIDC con PKCE contra un IdP de prueba. Los roles viven en Security.
  Sin XSUAA ni role collections.
- **Ambientes:** spaces `dev`, `qas`, `prd`. Un solo `.mtar`, un `.mtaext` por ambiente en `deploy/`.

## Estructura del repositorio
```
mta.yaml                 descriptor MTA (apps + servicios); lo lee mbt build
deploy/{dev,qas,prd}.mtaext   valores por ambiente (imagen, memoria, esquema HDI)
apps/tarja-app/          NestJS + Dockerfile
apps/tarja-conector/     NestJS sin ruta (fase 3)
db/                      módulo HDI: package.json + src/ (.hdiconfig, .hdbmigrationtable, .hdbtable)
mocks/                   mocks de ERP y HCM (fase 4)
scripts/                 check-tools.sh, vcap-shape.sh, smoke.sh
docs/plan.md             fases y criterios de «listo»
docs/hallazgos.md        registro de hallazgos
docs/00-preparacion-maquina.md, docs/01-cuenta-btp.md, docs/prompts/
.github/workflows/       pipeline (fase 6)
```

## Convenciones
- Node.js 22 LTS (`"engines": { "node": "22.x" }`). TypeScript estricto.
- Imagen base con glibc (`node:22-bookworm-slim` o similar), usuario no root, escucha en `$PORT`
  (por defecto 8080). Imágenes `linux/amd64`.
- HANA: identificadores en MAYÚSCULAS, UUID generados en la app (`crypto.randomUUID()`),
  fechas en UTC (`TIMESTAMP`), `NVARCHAR` para texto.
- `.hdbmigrationtable` para tablas que crecen; cambios de esquema en dos tiempos
  (expand/contract). Nunca edites una versión de migración ya desplegada: agrega una nueva.
- Commits pequeños con mensaje en español que diga qué y por qué.
- Pruebas: Jest para unidades (repositorio simulado); la integración con HANA se prueba en CF
  con `scripts/smoke.sh`.

## Comandos útiles
- `scripts/check-tools.sh` — verifica las herramientas locales.
- `docker buildx build --platform linux/amd64 -t ghcr.io/<owner>/tarja-app:<ver> apps/tarja-app --push`
- `mbt build -p=cf` — genera `mta_archives/tarja-lab_<ver>.mtar`.
- `cf deploy mta_archives/tarja-lab_<ver>.mtar -e deploy/dev.mtaext`
- `cf apps`, `cf services`, `cf logs tarja-app --recent`, `cf logs tarja-db-deployer --recent`
- `cf feature-flag diego_docker` — ¿el foundation acepta imágenes Docker?
- `scripts/vcap-shape.sh tarja-app` — forma de VCAP_SERVICES sin valores.
- Antes de cada `cf deploy`: confirmar que la instancia HANA está RUNNING (el trial y el free
  tier la apagan cada noche).
