# 00 — Preparación de la máquina (Windows 11 + WSL2)

**Idea general:** todo el laboratorio corre dentro de Ubuntu en WSL2. Windows sólo pone VS Code
(conectado a WSL), Docker Desktop y el navegador. Así los comandos de esta guía son los mismos
que usará el pipeline de GitHub Actions (que también corre en Linux).

> Clona el repositorio en el sistema de archivos de Linux (`~/code/...`), **no** en `/mnt/c/...`.
> En `/mnt/c` npm es mucho más lento y aparecen problemas de permisos y de fin de línea.

Al terminar, ejecuta `scripts/check-tools.sh`: revisa todo de una vez.

| # | Herramienta | Para qué sirve en el lab (equivalente conocido) | Verificación |
|---|---|---|---|
| 1 | WSL2 + Ubuntu 24.04 | El Linux donde vive todo | `wsl -l -v` (en PowerShell) → `VERSION 2` |
| 2 | VS Code + extensión WSL + Claude Code | Editor y agente | `code --version` y `claude --version` (en WSL) |
| 3 | git (+ gh opcional) | Repo y environments de GitHub | `git --version`, `gh --version` |
| 4 | Node.js 22 LTS (nvm) + Nest CLI | Runtime de las apps y del deployer HDI | `node -v` → `v22.x`, `nest --version` |
| 5 | cf CLI v8 | El «heroku CLI» de Cloud Foundry | `cf version` → `8.x` |
| 6 | Plugin `multiapps` | Agrega `cf deploy` (despliegue de MTA completos) | `cf plugins` lista `multiapps` |
| 7 | `mbt` + `make` | Empaqueta el `.mtar` (como `docker compose build` para MTA) | `mbt --version`, `make --version` |
| 8 | Docker (Desktop con backend WSL2) | Construir y publicar imágenes | `docker version` muestra Client **y** Server |
| 9 | Java (SapMachine 21) | Lo necesita el Cloud Connector (fase 4) | `java -version` → `SapMachine` |
| 10 | jq, curl | Inspeccionar JSON sin exponer secretos | `jq --version` |

---

## 1. WSL2 y Ubuntu
En **PowerShell como administrador**:
```powershell
wsl --install -d Ubuntu-24.04
wsl --set-default-version 2
wsl -l -v
```
**Verifica:** la distribución aparece con `VERSION 2`. Si dice 1: `wsl --set-version Ubuntu-24.04 2`.

Dentro de Ubuntu, deja el sistema al día y crea la carpeta de trabajo:
```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y build-essential curl unzip jq ca-certificates gnupg
mkdir -p ~/code
```

## 2. VS Code conectado a WSL y Claude Code
- Instala VS Code en Windows y la extensión **WSL** (Microsoft).
- Desde Ubuntu: `cd ~/code/tarja-btp-lab && code .` → abajo a la izquierda debe decir
  **WSL: Ubuntu-24.04**.
- Claude Code debe estar instalado **dentro de WSL** (no en Windows) para que ejecute los mismos
  comandos que tú. Instalación: <https://code.claude.com/docs/en/overview>.

**Verifica (en la terminal de WSL):** `claude --version` responde y `/status` dentro de Claude Code
muestra que cargó `Project settings` (el `.claude/settings.json` del repo).

## 3. git
```bash
sudo apt install -y git
git config --global user.name "Tu Nombre"
git config --global user.email "tu-correo-de-github"
git config --global core.autocrlf input
```
Opcional, útil en la fase 6: GitHub CLI (`gh`), según <https://cli.github.com/>.

**Verifica:** `git --version`; `gh auth status` si instalaste gh.

## 4. Node.js 22 LTS con nvm
Node 20 llegó a fin de vida en abril de 2026, así que el lab usa **22 LTS** (ver hallazgo H-03).
Instala nvm siguiendo el README oficial (<https://github.com/nvm-sh/nvm#install--update-script>),
cierra y abre la terminal, y luego:
```bash
nvm install 22
nvm alias default 22
npm install -g @nestjs/cli
```
**Verifica:** `node -v` → `v22.x.x`; `npm -v`; `nest --version`.

## 5. Cloud Foundry CLI v8
Equivalente: el CLI de Heroku. Con él haces login, eliges org/space (`cf target`) y ves apps,
servicios y logs.
```bash
wget -q -O - https://packages.cloudfoundry.org/debian/cli.cloudfoundry.org.key \
  | sudo gpg --dearmor -o /usr/share/keyrings/cli.cloudfoundry.org.gpg
echo "deb [signed-by=/usr/share/keyrings/cli.cloudfoundry.org.gpg] https://packages.cloudfoundry.org/debian stable main" \
  | sudo tee /etc/apt/sources.list.d/cloudfoundry-cli.list
sudo apt update && sudo apt install -y cf8-cli
```
**Verifica:** `cf version` → `cf version 8.x.x`.

## 6. Plugin MultiApps (`cf deploy`)
`cf push` despliega **una** app. `cf deploy` despliega un **MTA completo** (varias apps + los
servicios que necesitan + el orden entre ellos), como `docker compose up` pero contra CF.
```bash
cf add-plugin-repo CF-Community https://plugins.cloudfoundry.org
cf install-plugin multiapps -r CF-Community -f
```
**Verifica:** `cf plugins` lista `multiapps`; `cf deploy --help` muestra la ayuda.

## 7. Cloud MTA Build Tool (`mbt`)
Lee `mta.yaml`, construye cada módulo y arma el `.mtar` (un zip con el descriptor de despliegue
`mtad.yaml` y los artefactos). Necesita GNU make (ya viene con `build-essential`).
```bash
npm install -g mbt
```
**Verifica:** `mbt --version`; `make --version`.

## 8. Docker
Opción recomendada: **Docker Desktop para Windows** con el backend WSL2.
- Settings → General → *Use the WSL 2 based engine*.
- Settings → Resources → WSL integration → activa **Ubuntu-24.04**.
- Licencia: Docker Desktop es gratis para empresas pequeñas; sobre cierto tamaño exige
  suscripción. Confírmalo para tu empresa en <https://www.docker.com/pricing/>. La alternativa es
  Docker Engine instalado dentro de Ubuntu.

**Verifica (en WSL):**
```bash
docker version            # debe mostrar Client y Server
docker run --rm hello-world
docker buildx version
```
Las imágenes para Cloud Foundry deben ser `linux/amd64`. En un PC x86 con Windows ya lo son; igual
el lab usa `--platform linux/amd64` explícito.

Para publicar en GitHub Container Registry harás `docker login ghcr.io` con un token personal
(scope `write:packages`). **Ese paso lo haces tú, no Claude Code**, y el token no va a ningún
archivo del repo.

## 9. Java para el Cloud Connector (puedes dejarlo para la fase 4)
El Cloud Connector es un agente Java que corre «dentro de la red on-premise» y abre un túnel
saliente hacia BTP (equivalente aproximado: un agente de Cloudflare Tunnel o ngrok, pero
administrado y con lista blanca de rutas). Exige un JDK soportado: SAP JVM 8 o SapMachine
(17 o 21 en las versiones recientes). **Confirma la lista vigente en la página de descarga**
(<https://tools.hana.ondemand.com/#cloud>) antes de instalar.

Instala **SapMachine 21 JDK** desde el repositorio apt según <https://sapmachine.io/docs/installation>
(paquete `sapmachine-21-jdk`) y define `JAVA_HOME`:
```bash
echo 'export JAVA_HOME=/usr/lib/jvm/sapmachine-21' >> ~/.bashrc   # ajusta a la ruta real
source ~/.bashrc
```
**Verifica:** `java -version` menciona `SapMachine` y `21`; `echo $JAVA_HOME` apunta al JDK.
En la fase 4 se usa la versión *portable* para Linux del Cloud Connector dentro de WSL; su consola
queda en `https://localhost:8443` y la abres desde el navegador de Windows.

## 10. Verificación final
```bash
cd ~/code/tarja-btp-lab
chmod +x scripts/*.sh
scripts/check-tools.sh
```
Debe terminar con `0 obligatorias faltantes`. Java aparece como opcional hasta la fase 4.
