# Plan del laboratorio

Objetivo: practicar de punta a punta el despliegue de una app NestJS en SAP BTP, Cloud Foundry
runtime, con SAP HANA Cloud (HDI), conectividad hacia un sistema «on-premise» simulado, identidad
OIDC y un pipeline con aprobaciones. **Sólo datos ficticios.** Todo debe poder recrearse desde
este repositorio, porque la cuenta de BTP puede expirar o borrarse.

**Regla:** no se pasa a la fase siguiente sin cumplir y evidenciar el criterio de «listo».

## Qué es real y qué es simulado

| Pieza | En el laboratorio |
|---|---|
| Cloud Foundry, MTA y `cf deploy` | Real |
| HANA Cloud con HDI | Real (plan gratuito: `hana` en trial o `hana-free` en free tier) |
| Destination y Connectivity | Reales |
| Cloud Connector | Real, en la máquina local (WSL), haciendo de «red on-premise» |
| ERP on-premise | Mock OData en Docker, con token CSRF y clave idempotente |
| HCM en la nube | Mock HTTPS con OAuth 2.0 (client credentials) |
| IdP corporativo | Tenant de prueba propio (OIDC + PKCE) |
| DEV, QAS, PRD | Tres spaces en la misma subcuenta |
| Aprobaciones | Environments de GitHub con revisores obligatorios (repo público) |

## Fase 0 — Máquina y cuenta
Preparar la máquina (`docs/00-preparacion-maquina.md`) y la cuenta BTP (`docs/01-cuenta-btp.md`).
**Listo:** `scripts/check-tools.sh` sin errores obligatorios; `cf target` muestra org y space;
la instancia HANA está RUNNING y mapeada; `cf create-service hana hdi-shared smoke-hdi` termina en
`create succeeded` (y luego se borra).

## Fase 1 — App mínima en Cloud Foundry
NestJS con `GET /health`, Dockerfile no root, imagen publicada en GHCR, `mbt build` y `cf deploy`
con `deploy/dev.mtaext`. Si el space rechaza Docker: buildpack y hallazgo registrado.
**Listo:** `cf app tarja-app` en estado `running`; `curl https://<ruta>/health` responde 200;
queda anotado en `docs/hallazgos.md` si Docker fue aceptado o no (con el error exacto si no).

## Fase 2 — HDI y persistencia
Módulo `db/` con tres tablas (TARJA, ENVIO, AUDITORIA), al menos TARJA como `.hdbmigrationtable`.
La app se conecta con `@sap/hana-client` usando el binding, inserta y lee una tarja.
**Listo:**
1. `cf deploy` termina OK y `cf logs tarja-db-deployer --recent` muestra el despliegue HDI exitoso;
   las tres tablas existen en el esquema `TARJA_DEV`.
2. `scripts/smoke.sh https://<ruta>` crea una tarja (201), la lee (200, mismos datos) y repetir el
   POST con la misma clave idempotente devuelve la misma tarja sin duplicarla.
3. Prueba de migración: una versión 2 de TARJA agrega una columna; tras redesplegar, la tarja del
   punto 2 sigue ahí.

## Fase 3 — Bandejas y Conector
El endpoint de envío escribe el estado y la fila de bandeja en una transacción. El Conector, sin
ruta y con salud por proceso, reserva con vencimiento, entrega a un mock y registra el resultado.
**Listo:** matando el Conector a mitad de ciclo (`cf restart` o `cf stop` en medio de una entrega)
no se pierde ni se duplica ningún envío (conteos conciliados por SQL).

## Fase 4 — Túnel al ERP simulado
Cloud Connector local, mock OData con CSRF, destino `ERP_MOCK` y llamada con el SAP Cloud SDK.
**Listo:** el mock recibe el POST a través del túnel, y una ruta no autorizada en el Cloud
Connector se rechaza.

## Fase 5 — Identidad
Login OIDC con PKCE contra el tenant de prueba. Security vincula la cuenta por UPN/correo
verificado en el primer ingreso y luego por el identificador inmutable (`oid`/`sub`).
**Listo:** un usuario sin cuenta en la app no entra, y desactivar a un usuario corta su sesión.

## Fase 6 — Pipeline
GitHub Actions: tag → pruebas → build sin root → escaneo → publicación por digest → `cf deploy` a
DEV, QAS y PRD. QAS y PRD con environments que exigen aprobación.
**Listo:** el mismo `.mtar` llega a los tres spaces con un `.mtaext` distinto y queda registrado
quién aprobó cada despliegue.

## Fase 7 — Ensayo
Ráfaga pequeña de sincronizaciones, reinicio de la app y del Conector, y conciliación de conteos.
**Listo:** conteos de entrada, bandeja y entregas cuadran; tiempos y memoria anotados en hallazgos.
