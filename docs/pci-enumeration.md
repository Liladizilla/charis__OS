# PCI configuration enumeration and BAR contract

## Scope delivered

CharisOS currently uses PCI Configuration Mechanism #1 (I/O ports 0xCF8/0xCFC).
The scanner now reads aligned 32-bit configuration registers and decodes the
class/revision register at offset 0x08 as revision, programming interface,
subclass and class code. The header-type byte is taken from offset 0x0E.

Device records retain the full 32-bit value of each implemented BAR slot. Driver matching honors zero-valued wildcard vendor/device/class/subclass/programming-interface fields, allowing controller-class drivers to match across vendors. The existing HDA registration now matches the PCI multimedia/audio class (0x04/0x03), then filters the supported device IDs in its probe callback. Driver matching now honors zero-valued wildcard vendor/device/class/subclass/programming-interface fields, so a controller-class driver can match devices from multiple vendors without hard-coded IDs.
The decoder distinguishes I/O BARs, 32-bit memory BARs and 64-bit memory BAR
pairs, masks the flag bits from the address, preserves the prefetchable flag
and prevents a 64-bit BAR's high dword from being exposed as another BAR.
Header layout determines whether the device exposes six endpoint BARs, two
PCI-to-PCI bridge BARs or one CardBus bridge BAR.

## Safety boundary

This is read-only PCI inventory. It does not:
- write all ones to BARs to probe resource sizes;
- enable PCI I/O decoding, memory decoding or bus mastering;
- assign BAR addresses or modify bridge windows;
- map device MMIO into the kernel address space;
- reset, start or DMA through any controller.

A BAR's base address is not sufficient to safely access a controller. Before an
AHCI/NVMe driver can touch MMIO, CharisOS must validate the BAR type and size,
the owning bridge's resource window, physical-address range, alignment and
cache policy, then reserve/map the range with the VMM. Device command engines
must remain disabled until their buffers and DMA address constraints are
validated.

## Current limitations

Mechanism #1 is the only configuration-space access method. PCIe ECAM/MCFG,
ACPI resource discovery, bridge-window traversal, hot-plug, interrupt routing
and safe MMIO mapping are not implemented by this change. AHCI and NVMe
controllers are not yet operational storage devices.

## Validation

`tests/pci_decode_test.c` checks the AHCI class/subclass example, programming
interface and revision extraction, header type, 32-bit and 64-bit BAR address
decoding, I/O BAR masking, prefetchability, reserved encodings, missing 64-bit
high dwords, and BAR-pair ownership. `tests/pci_scan_test.c` exercises the real PCI scanner against a mocked
configuration-space function, including the corrected class fields, full BAR
dwords and interrupt-line byte. `tests/driver_match_test.c` verifies exact and
wildcard vendor/device/class/subclass/programming-interface selection.

The kernel build and runtime test matrix
remain separate validation gates.
