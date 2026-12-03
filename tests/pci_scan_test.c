#include <kernel/pci.h>
#include <kernel/io.h>

#include <stdio.h>

static u32 config_address;
static u32 failures;
static u32 config_reads;
static u32 config_address_writes;

static void expect(bool condition, const char* label) {
    if (condition) return;
    fprintf(stderr, "FAIL: %s\n", label);
    failures++;
}

void outl(u16 port, u32 value) {
    if (port == 0xCF8u) {
        config_address = value;
        config_address_writes++;
    }
}

u32 inl(u16 port) {
    if (port != 0xCFCu) return 0xFFFFFFFFu;
    config_reads++;

    u8 bus = (u8)(config_address >> 16);
    u8 device = (u8)((config_address >> 11) & 0x1Fu);
    u8 function = (u8)((config_address >> 8) & 7u);
    u8 offset = (u8)(config_address & 0xFCu);
    if (bus != 0u || device != 1u || function != 0u)
        return 0xFFFFFFFFu;

    switch (offset) {
        case 0x00u: return 0x29228086u; /* Intel 8086:2922. */
        case 0x08u: return 0x01060102u; /* SATA AHCI: rev 2, prog-if 1. */
        case 0x0Cu: return 0x00000000u; /* Type-0 endpoint. */
        case 0x10u: return 0xFEBF0008u; /* 32-bit prefetchable memory BAR. */
        case 0x14u: return 0xFEDC0004u; /* 64-bit memory BAR low dword. */
        case 0x18u: return 0x00000012u; /* 64-bit memory BAR high dword. */
        case 0x3Cu: return 0x0000A110u; /* IRQ line is low byte: 0x10. */
        default: return 0u;
    }
}

void vga_printf(const char* format, ...) {
    (void)format;
}

int main(void) {
    config_address = 0u;
    config_reads = 0u;
    config_address_writes = 0u;

    expect(pci_scan() == 1,
           "enumeration finds exactly the single emulated PCI function");
    expect(config_address_writes > 65536u,
           "scanner performs config-space accesses across the bus/function range");

    pci_device_t* device = pci_get_device(0);
    expect(device != NULL && device->present,
           "enumerated PCI record is present");
    if (device) {
        expect(device->vendor_id == 0x8086u &&
               device->device_id == 0x2922u,
               "vendor and device IDs are preserved");
        expect(device->pci_class == 0x01u &&
               device->pci_subclass == 0x06u &&
               device->programming_interface == 0x01u &&
               device->revision_id == 0x02u,
               "scanner decodes AHCI class, subclass, programming interface and revision");
        expect(device->header_type == 0u && device->bar_count == 6u,
               "normal endpoint reports six BAR slots");
        expect(device->bar[0] == 0xFEBF0008u &&
               device->bar[1] == 0xFEDC0004u &&
               device->bar[2] == 0x00000012u,
               "scanner preserves all raw BAR dwords including 64-bit high dword");
        expect(device->irq == 0x10u,
               "scanner reads PCI interrupt-line byte rather than interrupt-pin byte");

        pci_bar_info_t bar;
        expect(pci_get_bar_info(device, 0u, &bar) &&
               bar.kind == PCI_BAR_MEMORY32 &&
               bar.address == 0xFEBF0000u && bar.prefetchable,
               "full-width endpoint BAR can be decoded after enumeration");
        expect(pci_get_bar_info(device, 1u, &bar) &&
               bar.kind == PCI_BAR_MEMORY64 &&
               bar.address == 0x00000012FEDC0000ULL,
               "64-bit endpoint BAR is assembled from the low/high slot pair");
    }

    expect(pci_get_device(-1) == NULL &&
           pci_get_device(1) == NULL,
           "out-of-range PCI device indices are rejected");

    if (failures) {
        fprintf(stderr, "PCI scan: %u failure(s)\n", failures);
        return 1;
    }
    puts("PCI scan: all checks passed");
    return 0;
}
