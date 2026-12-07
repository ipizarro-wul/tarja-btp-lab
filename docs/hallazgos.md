# Registro de hallazgos

Formato: ID, fecha, qué pasó, evidencia, impacto y qué se decidió. Lo que afecte a la
arquitectura real se lleva a la deliberación correspondiente, sin datos ni nombres de clientes.

| ID | Fecha | Hallazgo | Evidencia | Impacto / decisión |
|---|---|---|---|---|
| H-01 | 2026-12-07 | Los trials de SAP BTP están offline desde ~27/11/2026, sin fecha de vuelta. | Hilo «SAP trial environments current availability» en SAP Community; aviso en la página del trial. | La fase 0 por trial queda bloqueada. Se prepara también el camino por subcuenta de partner. |
| H-02 | 2026-12-07 | En oct–dic 2025 SAP ya había restringido CF en trials nuevos (cuota 0 MB) por abuso; volvió el 10/12/2025. | Post «[UPDATE] BTP Trial Update: CF Runtime Availability» en SAP Community. | El trial no es una base confiable para un lab de varias semanas. Todo debe poder recrearse desde el repo. |
| H-03 | 2026-12-07 | Node 20 llegó a fin de vida (abril 2026). El ecosistema SAP ya exige 22 (p. ej. CAP 10). | Notas de versión de CAP 10. | El lab usa Node 22 LTS en vez de «Node 20 o superior». |
| H-04 | 2026-12-07 | Mostrar VCAP_SERVICES con `cf env` imprime credenciales; si lo ejecuta un agente, quedan en su contexto. | Comportamiento de `cf env`. | Se bloquean `cf env`, `cf service-key` y `cf curl` en `.claude/settings.json`; se usa `scripts/vcap-shape.sh`, que muestra sólo claves. |
| H-05 | 2026-12-07 | El módulo `hdb` (deployer HDI) se ejecuta con el buildpack de Node.js aunque las apps vayan en Docker. | Tipo de módulo `hdb` en el MTA. | Un MTA «sólo imágenes» igual necesita buildpack para el esquema, salvo que se empaquete el deployer de otra forma. Llevar a la deliberación de empaquetado. |
| H-06 | 2026-12-07 | Si varios spaces comparten una instancia HANA, los nombres de esquema HDI deben ser únicos en la instancia. | Diseño de HDI. | Esquema por ambiente en el `.mtaext` (`TARJA_DEV`, `TARJA_QAS`, `TARJA_PRD`). |
| H-07 | 2026-12-07 | Los revisores obligatorios en environments de GitHub sólo funcionan en repos públicos con los planes Free, Pro y Team; en repos privados requieren Enterprise. | Documentación de GitHub, «Deployments and environments». | El lab usa repo público. Para un repo privado real, considerar GitHub Enterprise u otro mecanismo de aprobación. |
| H-08 | 2026-12-07 | Las cifras de memoria de la arquitectura (2–4 GB por app) no caben en la cuota de un trial o free tier. | Cuotas de los planes gratuitos. | El lab usa 512 MB por app; sirve para validar el flujo, no el dimensionamiento. |
| H-09 | pendiente | ¿El foundation acepta imágenes Docker (`diego_docker`)? | `cf feature-flag diego_docker` y primer `cf deploy`. | Se completa en la fase 0/1. |
