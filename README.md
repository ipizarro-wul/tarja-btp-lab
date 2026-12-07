# tarja-btp-lab

Laboratorio personal de aprendizaje: una app NestJS desplegada en **SAP BTP, Cloud Foundry
runtime**, con **SAP HANA Cloud (HDI)**, despliegue por **MTA** (`mbt` + `cf deploy`),
conectividad con el **SAP Cloud SDK** y un pipeline de **GitHub Actions** con aprobaciones.

**Sólo datos ficticios.** No es un producto ni contiene información de ninguna organización.

## Por dónde empezar
1. `docs/00-preparacion-maquina.md` — herramientas (Windows 11 + WSL2).
2. `docs/01-cuenta-btp.md` — cuenta BTP, HANA Cloud y mapeo al space.
3. `docs/plan.md` — fases y criterios de «listo».
4. `docs/prompts/fase-1-2.md` — primer prompt para Claude Code.

## Estructura
```
mta.yaml                     apps y servicios del MTA
deploy/{dev,qas,prd}.mtaext  valores por ambiente
apps/tarja-app/              NestJS (fase 1)
apps/tarja-conector/         proceso sin ruta (fase 3)
db/                          módulo HDI (fase 2)
mocks/                       ERP y HCM simulados (fase 4)
scripts/                     utilidades
docs/                        guías, plan y hallazgos
.github/workflows/           pipeline (fase 6)
```
