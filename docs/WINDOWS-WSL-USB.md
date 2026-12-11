# Atmel-ICE and AVR-ISP-MK2 on Windows: WSL2 + Docker + VS Code

Docker containers on Windows run inside the WSL2 Linux VM, and that VM cannot see USB
devices on its own. **usbipd-win** forwards the Atmel-ICE from Windows into WSL2; the
dev container then picks it up from `/dev/bus/usb`.

```
Windows USB  ──usbipd──▶  WSL2 Ubuntu  ──bind mount──▶  dev container (avrdude / AVaRICE)
```

## One-time setup

1. **WSL2 with Ubuntu** (PowerShell as admin): `wsl --install -d Ubuntu`, then
   `wsl --update`. Check that systemd is on inside Ubuntu:
   `cat /etc/wsl.conf` should contain `[boot]` / `systemd=true` (default on new installs).

2. **Docker** — recommended: Docker Engine installed *inside* the WSL Ubuntu distro
   (follow docs.docker.com "Install Docker Engine on Ubuntu"), then
   `sudo usermod -aG docker $USER`. This keeps Docker and the USB device in the same
   Linux system, which is the setup these files are written for.
   *Docker Desktop with the WSL2 backend may also work, but I have not verified that
   USB devices attached with usbipd reach its containers.*

3. **usbipd-win** (PowerShell): `winget install usbipd`
   *Prefer a GUI?* See [Optional: WSL USB Manager (GUI)](#optional-wsl-usb-manager-gui)
   below; its installer also installs usbipd-win.

4. **Permissions** inside WSL Ubuntu:
   ```bash
   sudo cp docs/99-avr-probes.rules /etc/udev/rules.d/
   sudo udevadm control --reload-rules && sudo udevadm trigger
   ```

5. **VS Code** on Windows with the **WSL** and **Dev Containers** extensions.
   In VS Code settings, set `Dev › Containers: Execute In WSL` to on if you use
   Docker Engine in WSL rather than Docker Desktop.

## Every time you plug in a probe

The same steps work for both probes; only the name and USB id in `usbipd list` differ:

| Probe | Shows in `usbipd list` as | VID:PID |
|---|---|---|
| Atmel-ICE | Atmel-ICE CMSIS-DAP | 03eb:2141 |
| Olimex AVR-ISP-MK2 | AVRISP mkII (or "LUFA AVRISP MkII Clone") | 03eb:2104 |


PowerShell (admin only needed for `bind`, which is a one-time step per device):

```powershell
usbipd list                                  # find the BUSID of your probe (table above)
usbipd bind   --busid <BUSID>                # once, as administrator
usbipd attach --wsl --busid <BUSID>          # each time it is plugged in
# or keep it attached across replugs:
usbipd attach --wsl --busid <BUSID> --auto-attach
```

While attached, Windows tools (Microchip Studio, MPLAB X on Windows) cannot use the probe.
`usbipd detach --busid <BUSID>` gives it back.

Each probe has its own BUSID, so bind and attach each one you use. Both can be attached at once.

Check in WSL: `lsusb -d 03eb:2141` (Atmel-ICE) or `lsusb -d 03eb:2104` (AVR-ISP-MK2).

**AVR-ISP-MK2 notes**
- A jumper on the board selects whether it powers the target (3.3 V / 5 V) or senses the
  target's own supply. Set it before connecting a board that has its own power.
- If Windows already uses it with the Microchip/Atmel or libusb driver, that is fine:
  `usbipd bind` takes it over from any driver.
- In VS Code, choose **Olimex AVR-ISP-MK2** in *Configure project*. It flashes over ISP,
  PDI (XMEGA) and TPI (small ATtiny); it cannot debug, so F5 will refuse with a message.
- `stk500v2_ReceiveMessage(): timeout` usually means the ISP clock is too fast for the
  chip: pick the real clock (e.g. 1000000 for a new chip) in *Configure project*, which
  slows the programmer down to match.

## Optional: WSL USB Manager (GUI)

If you would rather click than type `usbipd` commands,
[WSL USB Manager](https://gitlab.com/alelec/wsl-usb-gui) (project name *wsl-usb-gui*) is a
Windows GUI on top of usbipd-win. It runs the same `usbipd bind` / `attach` / `detach`
commands for you, so everything else in this guide stays the same and you can switch
between GUI and command line at any time.

- **Install:** download the `.msi` from the
  [releases page](https://gitlab.com/alelec/wsl-usb-gui/-/releases) (latest at the time of
  writing: v5.8.0, July 2025) and run it. The installer bundles usbipd-win, so step 3 is
  not needed if you use it.
- **License:** GPL-2.0. It is a host-side helper on your PC only; nothing from it is built
  into the container or your firmware, so it places no obligations on products you sell.
  usbipd-win (GPL-3.0, also host-side only) is installed alongside it.
- **Attach a probe:** select *Atmel-ICE CMSIS-DAP* or *AVRISP mkII* in the top pane and
  press **Attach**. The first time, Windows asks for administrator rights to bind the
  device (same as `usbipd bind`).
- **Detach:** select it in the middle pane (forwarded devices) and press **Detach** to give
  the probe back to Windows tools.
- **Auto-attach:** right-click the probe, choose *Auto-Attach* and pick "this device on any
  port". It then reattaches on every replug, like `usbipd attach --auto-attach`, as long as
  the app runs (closing the window keeps it in the system tray).
- **Permissions:** keep using this project's udev rule (step 4). The app's own
  *WSL: Grant User Permissions* menu item writes a separate rule
  (`/etc/udev/rules.d/99-wsl-usb-gui.rules`, mode 0666, default WSL distro only); you do
  not need it, and it is less strict than `99-avr-probes.rules`.

Not yet tested with this project's dev container; the command-line steps above are the
verified path.

## Open the project

1. Put the project inside the WSL filesystem (e.g. `~/projects/avr`), not under `/mnt/c`
   (much faster builds, correct file permissions).
2. In WSL: `cd ~/projects/avr && code .`
3. VS Code: **Dev Containers: Reopen in Container**. First build takes a few minutes.
4. In the container terminal, `lsusb -d 03eb:2141` should also list the probe.
   If it does not, the probe was attached after the container started *and* the
   bind mount did not pick it up: run **Dev Containers: Rebuild Container**.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `no device found matching VID 0x03eb` / `did not find any USB device` | Probe not attached to WSL: run `usbipd attach` again. |
| `Permission denied` / `LIBUSB_ERROR_ACCESS` | udev rule not active: step 4, then replug + re-attach. Quick test: `sudo make flash`. |
| JTAG errors, wrong signature | Check JTAG cable orientation, target power, and that the JTAGEN fuse is programmed. Lower `JTAG_CLOCK` in the Makefile (e.g. `200khz`). |
| Debug starts, then hangs on "Start GDB server" | AVaRICE failed (see Terminal). VS Code waits for "Waiting for connection"; stop the task, fix, retry. |
| Breakpoints don't hit | OCDEN fuse not programmed: run task **Enable on-chip debug (OCDEN fuse)**. |
