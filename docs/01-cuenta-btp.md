# 01 — Cuenta de SAP BTP, HANA Cloud y mapeo al space

Verificado el 7/12/2026. Si algo de esto cambió, anótalo en `docs/hallazgos.md`.

## Antes de empezar: el estado del trial
- **Al 7/12/2026 los trials de SAP BTP están offline.** SAP publicó en SAP Community que los
  ambientes de trial y servicios relacionados están temporalmente fuera de línea (desde
  alrededor del 27/11/2026) y no dio fecha de vuelta (H-01).
- No es la primera vez: entre octubre y diciembre de 2025 SAP restringió Cloud Foundry en las
  cuentas trial nuevas por abuso de la plataforma (cuota de memoria en 0 MB) y lo devolvió el
  10/12/2025 (H-02).
- Por eso esta guía cubre **dos caminos**. Los pasos son casi iguales y las diferencias están
  marcadas con **[Trial]** y **[Partner]**.

| | Trial (cuando vuelva) | Subcuenta en la cuenta de partner de tu empresa |
|---|---|---|
| Costo | Gratis | Gratis si sólo usas planes *free*; otro plan factura |
| Vida | 90 días; se borra tras 30 días sin login | Sin vencimiento |
| Uso permitido | Exploración personal, no desarrollo en equipo | Test, demo y desarrollo |
| Región | US10 (AWS) recomendada | La que tenga CF free + HANA free tier |
| Plan CF | MEMORY (cuota del trial) | `free` (environment) o MEMORY |
| Plan HANA | `hana` + `tools` | `hana-free` + `tools` |
| Riesgo | Que SAP lo vuelva a cortar a mitad del lab | Costos por error; restricciones del admin |

## Mapa mental (BTP explicado con lo que ya conoces)

| Concepto SAP | Qué es | Equivalente aproximado |
|---|---|---|
| Global account | Contrato y facturación | Organización de AWS |
| Subaccount | Unidad con región fija; ahí se habilitan entornos y servicios | Cuenta de AWS en una región |
| Entitlement | Qué servicios y planes puede consumir una subcuenta, y cuánto | Service quotas + catálogo permitido |
| Org de Cloud Foundry | Una por subcuenta; agrupa spaces y tiene cuota de memoria | Team de Heroku |
| Space | Donde viven apps y servicios; roles por space | Un ambiente de un pipeline de Heroku |
| Service instance / binding | Servicio administrado y su inyección de credenciales | Add-on de Heroku + `DATABASE_URL` |
| Instancia HANA Cloud | La base de datos; vive en la subcuenta, no dentro de un space | Instancia RDS |
| Instance mapping | Autoriza a un org/space a crear contenedores HDI en esa instancia | Compartir una RDS con otra cuenta/VPC |
| Contenedor HDI (`hdi-shared`) | Esquema + usuario de despliegue + usuario de ejecución, creados como servicio | Esquema de Postgres con migraciones tipo Flyway |
| HANA Cloud Central | Consola para crear, encender y apagar instancias | Consola de RDS |

---

## Paso 1 — Crear la cuenta y la subcuenta

**[Trial]**
1. Entra a <https://www.sap.com/products/technology-platform/trial.html> con tu usuario SAP
   corporativo. Está bien usarlo: el trial es personal y queda a tu nombre.
2. Elige **Advanced trial** y la región **US East (VA) – AWS (us10)**.
   - Por qué us10: el trial existe en US10 y AP21, y en AP21 (Azure) hubo reportes de HANA Cloud
     no disponible en subcuentas trial. Desde Chile la latencia a us10 es razonable.
3. Se crea la subcuenta `trial`, con Cloud Foundry habilitado, un org y un space `dev`.

**[Partner]** Pide al administrador de la cuenta global de partner de tu empresa:
- Una **subcuenta dedicada al laboratorio** (por ejemplo `lab-btp`), sin datos ni proyectos de
  clientes, en una región que tenga Cloud Foundry *free* y HANA Cloud free tier (evita cf-eu10:
  SAP indica que CF free no está disponible ahí; confirma la región con el admin).
- Cloud Foundry habilitado **con plan `free`**.
- Rol de *Subaccount Administrator* en esa subcuenta (o que él haga los pasos 2 a 5).
- Ideal: una alerta de consumo en la cuenta global para detectar si algo empieza a cobrar.

**Verifica:** en el cockpit, la subcuenta muestra proveedor y región; la sección *Cloud Foundry
Environment* muestra el **API Endpoint** (cópialo, lo usarás en `cf login`) y el nombre del org.

## Paso 2 — Entitlements
Subaccount → **Entitlements** → *Edit* → *Add Service Plans*:

| Servicio | Plan | Para qué |
|---|---|---|
| Cloud Foundry Runtime | MEMORY **[Trial]** / `free` **[Partner]** | Memoria para las apps |
| SAP HANA Cloud | `hana` **[Trial]** / `hana-free` **[Partner]** | La instancia de base de datos |
| SAP HANA Cloud | `tools` | HANA Cloud Central (suscripción) |
| SAP HANA Schemas & HDI Containers | `hdi-shared` | Contenedores HDI |
| Destination service | `lite` | Destinos (fase 4) |
| Connectivity service | `lite` | Túnel al Cloud Connector (fase 4) |

Guarda.

**Verifica:**
- La tabla de entitlements muestra cada plan con cuota mayor que 0.
- Cloud Foundry Runtime tiene memoria asignada. Si el org queda en **0 MB** aunque el cockpit diga
  que la asignación funcionó, es el síntoma conocido del trial: anótalo como hallazgo.
- Después de hacer login con `cf` (paso 6): `cf org <org>` muestra la cuota y `cf marketplace`
  lista `hana` (con `hdi-shared`), `destination` y `connectivity`.

## Paso 3 — Suscripción a HANA Cloud tools y rol de administrador
1. Subaccount → **Instances and Subscriptions** → *Create* → servicio **SAP HANA Cloud**, plan
   **tools**.
2. Subaccount → **Security → Users** → tu usuario → *Assign Role Collection* →
   **SAP HANA Cloud Administrator**.

**Verifica:** el enlace a *SAP HANA Cloud* (Central) abre sin error de autorización (si da 403,
cierra sesión y vuelve a entrar para refrescar el token con el rol nuevo).

## Paso 4 — Spaces `qas` y `prd`
Org de Cloud Foundry → *Spaces* → *Create Space*: `qas` y `prd` (el trial ya trae `dev`; en
**[Partner]** crea también `dev`). Quien crea un space queda como *Space Manager* y *Space
Developer*; si no, asígnate *Space Developer* en cada uno.

**Verifica (después del paso 6):** `cf spaces` lista `dev`, `qas`, `prd`; `cf space-users <org> dev`
te muestra como SpaceDeveloper.

## Paso 5 — Crear la instancia HANA y mapearla
En **HANA Cloud Central** → *Create Instance*:
1. Tipo: **SAP HANA Cloud, SAP HANA Database**.
2. Nombre: `lab-hana`. Contraseña del usuario `DBADMIN`: generada y guardada en tu gestor de
   contraseñas. No va al repo ni a Claude Code.
3. Tamaño: el plan gratuito lo fija; no hay que elegir.
4. **Allowed connections:** *Allow only BTP IP addresses*. Basta para que las apps y el deployer HDI
   conecten desde Cloud Foundry, y para usar Database Explorer. Abrir a tu IP sólo hace falta si
   después quieres conectar desde tu máquina.
5. **Instance mapping** (en el asistente o después, en *Manage Configuration*):
   - Environment type: **Cloud Foundry**.
   - Environment instance ID: el **GUID del org** → `cf org <org> --guid`.
   - Environment group: déjalo **vacío** para que sirva a los tres spaces (o pon el GUID de un
     space con `cf space dev --guid` si quieres limitarlo).
   - Esos GUID no son secretos, pero **no van al repo público**.
6. Crea. El aprovisionamiento toma varios minutos.

**Verifica:** en HANA Cloud Central la instancia queda en **Running** y la pestaña de mapeos
muestra el org. Este es el criterio de la fase 0.

Cuidado con el plan gratuito: la instancia **se apaga cada noche**, hay que encenderla
(*Actions → Start*) antes de desplegar, y si pasa **30 días sin encenderse se elimina** (la cuenta
sigue, la instancia no).

## Paso 6 — Comprobar toda la cadena desde la terminal
```bash
cf login --sso -a <API_ENDPOINT>      # abre una URL para obtener el código de un solo uso
cf target -o <org> -s dev
cf marketplace -e hana                # debe listar hdi-shared
cf feature-flag diego_docker          # ¿se aceptan imágenes Docker? anota el resultado

# Prueba de humo del mapeo: crear y borrar un contenedor HDI
cf create-service hana hdi-shared smoke-hdi
cf service smoke-hdi                  # esperar: "create succeeded"
cf delete-service smoke-hdi -f
```
**Verifica:**
- `cf target` muestra org y space.
- `smoke-hdi` llega a `create succeeded`. Si falla con un error de que no hay base de datos
  disponible, el mapeo del paso 5 no está bien (org equivocado o instancia apagada).
- Anota en `docs/hallazgos.md` el valor de `diego_docker` (enabled/disabled). Si `cf` no te deja
  leerlo, lo sabrás en la fase 1 al desplegar.

Con esto la fase 0 queda lista. Siguiente: `docs/prompts/fase-1-2.md`.
