# Phantom-GPU

A CLI tool to dynamically disconnect NVIDIA GPUs from the PCI bus, saving massive amounts of battery on Linux laptops without requiring a reboot. PhantomGPU completely severs your dedicated GPU directly at the PCI level, and allows you to instantly summon it back on demand.

## Why PhantomGPU?

Other tools like `envycontrol` or `optimus-manager` often require a reboot or logging out to switch modes. PhantomGPU does this dynamically at runtime by removing your NVIDIA GPU from the kernel's PCI device tree. Once removed, the firmware/ACPI may power down the GPU completely (D3cold), drastically reducing power consumption on supported hardware.

* Works with NVIDIA discrete GPUs on hybrid-graphics laptops.
* Universal PCI detection — no hardcoded addresses.
* Handles all companion PCI functions (Audio, USB) at the GPU slot.
* Interactive prompt to safely handle lingering processes.
* Graceful process termination (SIGTERM → SIGKILL).
* Concurrency-safe (prevents parallel execution).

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

Phantom-GPU requires root privileges for GPU operations (`--help` and `--version` work without root).

* **Turn OFF (Ghost) the GPU**:
  ```bash
  sudo phantom-gpu off
  ```
  *(Add `--force` or `-f` to terminate GPU processes without prompting.)*

* **Turn ON the GPU**:
  ```bash
  sudo phantom-gpu on
  ```

* **Check Status**:
  ```bash
  sudo phantom-gpu status
  ```

* **Show Version**:
  ```bash
  phantom-gpu --version
  ```

## Requirements

| Package      | Provides    | Required |
|-------------|-------------|----------|
| `pciutils`  | `lspci`     | Yes      |
| `psmisc`    | `fuser`     | Yes      |
| `kmod`      | `modprobe`  | Yes      |
| `util-linux`| `flock`     | Yes      |
| `systemd`   | `systemctl` | Optional*|

\* systemd is used to manage `nvidia-persistenced`. On non-systemd systems, PhantomGPU falls back to direct process management.

## How It Works

1. **`phantom-gpu off`** detects the NVIDIA GPU via `lspci`, identifies all PCI functions at the same slot (VGA, Audio, USB controllers), terminates processes using the GPU, stops `nvidia-persistenced`, unloads NVIDIA kernel modules, and removes all PCI functions via sysfs. The firmware/ACPI may then power down the GPU silicon.

2. **`phantom-gpu on`** triggers a PCI bus rescan (with retry), reloads NVIDIA kernel modules, and restores `nvidia-persistenced` if it was previously active.

3. **`phantom-gpu status`** reports the GPU's PCI presence, bound driver, loaded modules, power state, process usage, and persistence daemon state.

## Warning

> **This tool is designed for hybrid-graphics laptops** where the Integrated GPU (Intel/AMD) handles your desktop session (X11/Wayland), and the NVIDIA GPU is used only for offload rendering (gaming, CUDA, Blender, etc.).
>
> If your NVIDIA GPU drives your entire display (sole GPU or primary display output), running `phantom-gpu off` **will terminate your graphical session**.

## Troubleshooting

* **"NVIDIA modules still loaded"**: Applications are still using the GPU. Close all GPU applications (games, CUDA jobs, Blender, etc.) and try again, or use `--force` to terminate them.
* **"No NVIDIA GPU found" after `on`**: The PCI rescan may take longer on some hardware. Try running `sudo phantom-gpu on` again. If the GPU still doesn't appear, a reboot may be needed.
* **"Another phantom-gpu operation is in progress"**: A previous instance is still running. Wait for it to complete.

## Testing

```bash
bash tests/test_phantom_gpu.sh
```

Runs all safe (non-destructive) tests covering CLI behavior, argument parsing, PCI address validation, and GPU discovery logic. Hardware-dependent tests are listed but require a real NVIDIA GPU and root access.
