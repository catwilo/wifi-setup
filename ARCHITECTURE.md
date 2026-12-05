# wifi-setup -- Architecture

## Stack

    NetworkManager      WiFi + DHCP + DNS (backbone)
    iwd                 fallback con DHCP integrado (`wifi fallback on`)
    systemd-resolved    DNS stub (127.0.0.53), dueno de /etc/resolv.conf
    nodes/<device>/        excepciones de hardware, optativas
    nodes/thinkpadE430/    driver Broadcom wl para PCI 14e4:4727

NetworkManager es la base de WiFi. iwd queda como fallback optativo con
`wifi fallback on`. El driver Broadcom del E430 es una excepcion de nodo:
no forma parte del instalador general.

## Capas

    bin/wifi            preamble (log, symlink, _load, _maybe_help) + dispatch
        -> source lib/cli_commands.sh (los _cmd_*)
        -> _cmd_* sourcea el lib del dominio y llama
        -> lib/*.sh llama nmcli / iwctl / iw

`bin/wifi` no ejecuta logica de negocio: cada `_cmd_*` parsea args,
sourcea el lib del dominio, llama una funcion, imprime resultado. La
ayuda vive en `lib/help_*.sh`.

## Responsabilidades por archivo

### Raiz

    bin/wifi            Preamble + dispatch. Sin logica real.
    install.sh          Instala el comando y las dependencias generales Debian.
    uninstall.sh        Revierte la instalacion sin borrar perfiles NM.
    nodes/<device>/        Instaladores y notas optativas por equipo.
    nodes/thinkpadE430/    Driver Broadcom wl para PCI 14e4:4727.
    checks.sh           Verifica interfaces gestionadas, conectividad IP y DNS.
    README.md           Guia de uso.
    ARCHITECTURE.md     Este documento.

### lib/

    common.sh           Bootstrap: set -Eeuo, dirs, colores, die, require_root.
    log.sh              ok/warn/err/info/section/step. stderr + archivo sin ANSI.

    nm.sh               Wrapper nmcli. Ningun otro modulo llama nmcli directo.
    deps.sh             apt: NM + iwd + utilidades.
    detect.sh           Deteccion no destructiva: SSH iface + IP local.

    radio_state.sh      Estado de antenas: load/save/session + helpers de kernel.
    radio_roles.sh      PRIMARY/SECONDARY/session, list, apply_autoconnect.
    radio_ops.sh        up/down/boot + inventario fisico (ifaces_list).

    networks_store.sh   TSV networks.tsv: init/rows/upsert/delete/update_field/psk.
    networks_pull.sh    pull nm / pull iwd (fundir al store).
    networks_apply.sh   Regenerar perfiles NM + escribir .psk iwd.
    networks_show.sh    list/show/export/import/cleanup.

    profiles.sh         CRUD de perfiles: add, password, rename, priority,
                        delete, autoconnect.

    scan.sh             Escaneo read-only. SSID entre comillas (visibilidad).
    fallback_state.sh   svc_snapshot, ensure_iwd_netconf, wait_ip, fix_routes.
    fallback_ops.sh     fallback_on/off/status.
    ssh.sh              Hardening SSH con rollback si sshd -t falla.
    status.sh           Reporta gestion NM por interfaz, conectividad IP y DNS.

    help_index.sh       Help top-level (wifi help).
    help_wifi.sh        Ayuda: status, scan, add, radio.
    help_networks.sh    Ayuda: networks, connect, password, profile, priority,
                        delete, mac, autoconnect.
    help_system.sh      Ayuda: usb, fallback, ssh, clean, version.
    help.sh             Hub: sourcea los 4 help_*.sh.

    cli_commands.sh     Los _cmd_* (parseo de args + llamada al dominio).

## Flujo de `install.sh`

    require Debian + root + TTY
    -> cargar lib/common.sh y lib/deps.sh
    -> crear directorios de estado, config y logs
    -> limpiar residuos del esquema antiguo
    -> instalar dependencias generales (NetworkManager, iwd y utilidades)
    -> enlazar /usr/local/bin/wifi al repo
    -> escribir y habilitar wifi-boot-fallback.service
    -> guardar install.state y ejecutar checks

El instalador prepara la herramienta, pero no crea perfiles, no migra
servicios de red, no aplica hardening SSH y no instala drivers de nodo.
Las operaciones de red se solicitan luego con `wifi`; el driver E430 se
instala aparte desde `nodes/thinkpadE430/`.

## Flujo de `wifi <cmd>` (runtime)

    wifi status           gestor + antenas + conexiones + internet
    wifi scan [--iface X] escaneo de redes visibles
    wifi radio *          list/primary/secondary/use/session/up/down/boot
    wifi add [<ssid>]     crear perfil + conectar (picker fzf sin <ssid>)
    wifi networks *       store: list/show/pull nm|iwd/export/import/cleanup
    wifi connect <ssid>   activar perfil guardado (nm_device_connect)
    wifi profile rename   renombrar perfil NM
    wifi priority set     prioridad de autoconnect
    wifi autoconnect set  override manual de autoconnect
    wifi delete           borrar perfil + filas de la DB
    wifi password show    ver PSK (NM -> DB -> iwd)
    wifi password set     cambiar PSK y reconectar
    wifi mac set|show     clonar o ver MAC por perfil
    wifi usb *            rename USB por MAC
    wifi fallback *       alternar NM (backbone) e iwd
    wifi ssh *            hardening SSH
    wifi clean            limpieza de residuos

Cada subcomando acepta -h/--help. El dispatcher entrega el control a
`lib/help_*.sh` antes de tocar el lib de negocio.

## Persistencia

    STATE_DIR/install.state         iface primaria/secundaria, ssh iface
    STATE_DIR/radio.state           RADIO_PRIMARY, RADIO_SECONDARY
    STATE_DIR/radio.session         SESSION_OVERRIDE (no persiste)
    STATE_DIR/networks.tsv          store central de redes WiFi
    STATE_DIR/fallback.state        estado previo NM/iwd antes de fallback_on
    STATE_DIR/last-scan.txt         lista de SSID del ultimo scan
    CONFIG_DIR/usb-names.conf       mapeos MAC -> iface USB
    LOG_DIR/wifi-setup.log          log general

## Decisiones no obvias

### Por que NetworkManager y no iwd + dhcpcd

NM resuelve nativo el modelo: multiples interfaces, perfiles por red con
prioridad, DHCP por iface, MAC clonada, IP estatica. iwd queda instalado,
parado, disabled -- fallback manual si NM falla.

### Por que los roles de antena son solo prioridad

Dos antenas pueden estar conectadas a redes distintas simultaneamente.
PRIMARY/SECONDARY solo controla la prioridad de ruta cuando ambas tienen
internet. `wifi radio down` es la unica forma de apagar una antena.

### Por que iwd hace su propio DHCP en fallback

Con NM enmascarado no hay quien asigne IP. `EnableNetworkConfiguration=true`
en `/etc/iwd/main.conf` habilita el cliente DHCP integrado. `fallback_on`
la escribe si falta. `_fallback_wait_ip` confirma la asignacion.

### Por que autoconnect lo decide el rol

`autoconnect=yes` es consecuencia del rol, no del perfil. PRIMARY -> `yes`;
SECONDARY -> `no`. Cambiar rol reescribe el campo. `wifi autoconnect set`
lo sobreescribe manualmente hasta el proximo cambio de rol.

### Hardware especifico

Las excepciones por equipo se mantienen fuera de `lib/` y del instalador
general, bajo `nodes/<device>/`. El procedimiento Broadcom wl, sus
diagnosticos y limitaciones estan documentados junto a su instalador en
`nodes/thinkpadE430/README.md`.

## Entorno y operacion

- Repo vive en ~/unix-toolkit-tools/wifi-setup. Funciona en cualquier
  Debian 13+ con NetworkManager + iwd.
- Tests: bash tests/run.sh en la misma maquina. No requieren root.
- Instalar siempre con bash install.sh. No hay parches manuales ni
  symlinks manuales para reparar el estado.
- Diagnostico de un install fallido: leer
  ~/.local/state/wifi-setup/install-*.log.
- Antes de tocar drivers WiFi: lspci -k -s <bus>, iw dev <iface>
  station dump, dmesg | tail -40. Confirmar si es antena (signal
  bajo + scan vacio) o driver (signal alto + retries/failed altos).
