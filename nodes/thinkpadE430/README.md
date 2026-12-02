# ThinkPad Edge E430

Esta carpeta contiene la excepcion WiFi propia del E430. El instalador
general `install.sh` no instala ni configura drivers de hardware.

## Hardware compatible

El instalador requiere Debian y detecta la tarjeta Broadcom PCI
`14e4:4727`. Tambien necesita una fuente APT con `broadcom-sta-dkms` y
headers para el kernel en ejecucion.

Comprobar el hardware sin cambiar el sistema:

    bash nodes/thinkpadE430/install-broadcom-wl-driver.sh --check

Instalar el driver y compilarlo para el kernel actual:

    sudo bash nodes/thinkpadE430/install-broadcom-wl-driver.sh

El script instala `linux-headers-$(uname -r)` y `broadcom-sta-dkms`.
En Debian Trixie usa backports solo si APT encuentra alli el paquete. Se
puede volver a ejecutar si el paquete o el modulo ya estan instalados.
No detiene NetworkManager, no cambia perfiles WiFi, no descarga el driver
activo ni modifica la configuracion general de wifi-setup.

## Verificar despues del reinicio

El paquete compila el modulo; el kernel lo enlaza con el dispositivo al
arrancar. Despues de reiniciar, comprueba:

    lspci -nnk -d 14e4:4727

Debe aparecer `Kernel driver in use: wl`. Si no aparece, revisa Secure
Boot, el estado de DKMS y el log del kernel antes de cambiar NetworkManager
o iwd.

En el BCM4727 probado, `brcmsmac` producia reintentos de transmision y
perdida de paquetes; `wl` no. Este instalador instala y compila el driver,
pero no crea reglas de blacklist ni fuerza el cambio del modulo activo.
