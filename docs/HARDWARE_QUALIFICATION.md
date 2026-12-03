# CharisOS physical hardware qualification

## Purpose

This matrix records what was actually tested on a physical machine. A QEMU or
VirtualBox pass is not a bare-metal pass. A release's QEMU boot checks validate
the boot image and kernel paths under the stated virtual hardware model; they
do not demonstrate compatibility with arbitrary firmware, controllers,
keyboards, graphics devices or network adapters.

## Current known hardware boundary

- CPU: x86-64 with the CPU features required by the boot assembly.
- Bootloader: GRUB2 with Multiboot2 handoff.
- Firmware: legacy BIOS or UEFI with Secure Boot disabled for the unsigned
  development image.
- Storage: legacy primary-master ATA PIO is supported. Ordinary reads/writes
  use the bounded 512-byte LBA28 path. The LBA48 path is limited to single-sector
  read-only metadata access when that change is integrated. AHCI, NVMe, USB
  mass-storage and other controllers are not yet supported.
- Input: PS/2 keyboard/mouse paths exist. A USB keyboard or mouse is not
  guaranteed to work because a USB host-controller/HID stack is incomplete.
  Some firmware may emulate legacy PS/2 input; that must be confirmed per host.
- Display: GRUB supplies a framebuffer; there is no general GPU driver, EDID
  mode discovery, native mode-setting or multi-monitor support.
- Networking: RTL8139 only; other network adapters are not supported.

## Before testing

1. Use a spare USB stick. Writing the raw image destroys the selected device.
2. Verify the target device with `lsblk -d -o NAME,SIZE,MODEL,TRAN` before
   running `dd`. Never substitute a guessed device path.
3. Back up the machine. Do not install, format or repartition an internal disk.
4. Disable Secure Boot for this unsigned development image.
5. Test boot-only first. Do not treat missing storage, USB input or networking
   as a bootloader failure; those controller drivers are incomplete.

Example flash command, only after independently verifying the target:

```bash
sudo dd if=charisos-usb.img of=/dev/sdX bs=4M status=progress conv=fsync
sync
```

## Emulated boot coverage

The automated test script has three distinct media presentations:

- CD/DVD: the hybrid ISO is attached with QEMU's CD-ROM device.
- Raw disk: the same image is attached as an IDE hard disk using
  `--disk`. This tests the system-area disk layout, but it is not a USB test.
- USB mass storage: the same image is attached through QEMU's USB controller
  and a USB mass-storage device using `--usb`. This exercises the firmware's
  USB-storage boot path within QEMU.

The CI workflow runs BIOS CD, IDE raw-disk and USB mass-storage tests. The
release workflow additionally requires UEFI CD, IDE raw-disk and USB
mass-storage tests. These results only validate the configured QEMU firmware
and devices. They do not prove that a physical motherboard's firmware, USB
controller, Secure Boot policy, storage controller or input devices are
compatible.

## Required test matrix

Record one result per physical machine and boot mode. Do not mark a mode passed
because a different firmware mode or a virtual machine passed.

| Test | Result | Evidence |
|---|---|---|
| Legacy BIOS, USB raw image | Not yet physically verified | Record firmware model, boot log and desktop result |
| UEFI, USB raw image, Secure Boot off | Not yet physically verified | Record firmware version, boot log and desktop result |
| PS/2 keyboard input | Not yet physically verified | Confirm usable keyboard input after kernel handoff |
| Pointer input (PS/2 or firmware emulation) | Not yet physically verified | Confirm pointer movement and click behavior |
| Primary-master ATA PIO disk | Not yet physically verified | Record controller mode, model and storage inventory |
| AHCI-only storage | Unsupported | Expected to boot without a usable disk/filesystem |
| NVMe-only storage | Unsupported | Expected to boot without a usable disk/filesystem |
| USB keyboard/mouse without PS/2 emulation | Unsupported | No complete USB HID host path |
| Framebuffer display | Not yet physically verified | Record resolution, pitch, pixel format and visible desktop |

## Evidence record

For each physical test, attach:

- Manufacturer and exact system model.
- CPU model and firmware vendor/version.
- BIOS or UEFI mode and Secure Boot state.
- PCI inventory (`lspci -nnk`), USB inventory (`lsusb`) and storage inventory.
- Boot image filename, release tag, commit SHA and SHA-256.
- Whether GRUB loaded the kernel, whether the kernel reached the desktop, and
  which input/storage/network/display devices worked.
- Serial output or clear photographs of the boot and desktop when available.

A result applies only to the hardware configuration recorded. It must not be
generalized to all machines from the same vendor or to all x86-64 systems.
