# Phantom-GPU

A CLI tool to dynamically disconnect NVIDIA GPUs from the PCI bus, saving massive amounts of battery on Linux laptops without requiring a reboot. PhantomGPU completely severs your dedicated GPU directly at the PCI level, and allows you to instantly summon it back on demand.

## Why PhantomGPU?

Other tools like `envycontrol` or `optimus-manager` often require a reboot or logging out to switch modes. PhantomGPU does this dynamically at runtime by sending your NVIDIA GPU into a "Ghosted" state (L3/D3cold), drastically reducing power consumption.

* Works on ANY NVIDIA GPU.
* Universal PCI detection (no hardcoded addresses!).
* Interactive prompt to safely kill lingering processes.

## Installation

### Arch Linux (AUR)
PhantomGPU is available on the AUR as `phantom-gpu`. You can install it using your favorite AUR helper:
```bash
yay -S phantom-gpu
```
*(or `paru -S phantom-gpu`)*

### Universal (Debian, Ubuntu, Fedora, etc.)
```bash
git clone https://github.com/aceforaryan/PhantomGPU.git
cd PhantomGPU
sudo make install
```

## Usage

Phantom-GPU requires root privileges.

* **Turn OFF (Ghost) the GPU**:
  ```bash
  sudo phantom-gpu off
  ```
  *(Add `--force` or `-f` to forcefully kill any apps using the GPU without asking).*

* **Turn ON the GPU**:
  ```bash
  sudo phantom-gpu on
  ```

* **Check Status**:
  ```bash
  sudo phantom-gpu status
  ```

## Requirements
* `pciutils` (provides `lspci`)
* `psmisc` (provides `fuser`)
* Systemd (for `systemctl stop nvidia-persistenced`)
* Linux Kernel with `sysfs` PCI support

## Warning
This tool works best in a "hybrid" setup where your Integrated GPU handles the main desktop (X11/Wayland), and the NVIDIA GPU is only used for offload rendering (gaming, Blender, etc.). If you use your NVIDIA card to display your whole desktop environment, running `phantom-gpu off` will instantly kill your display session!
