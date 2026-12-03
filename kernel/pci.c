#include <kernel/pci.h>
#include <kernel/io.h>
#include <kernel/vga.h>
#include <kernel/memory.h>

static pci_device_t pci_devices[256];
int pci_count = 0;

static u8 pci_bar_count_for_header(u8 header_type) {
    switch (header_type & 0x7Fu) {
        case 0u: return 6u; /* Endpoint / normal header. */
        case 1u: return 2u; /* PCI-to-PCI bridge header. */
        case 2u: return 1u; /* CardBus bridge header. */
        default: return 0u;
    }
}

int pci_scan(void) {
    pci_count = 0;

    /* Mechanism #1 config-space enumeration. Keep the bus counter wider than
     * u8 so the terminating comparison against 256 is reachable. */
    for (u16 bus = 0; bus < PCI_MAX_BUS; bus++) {
        for (u8 dev = 0; dev < PCI_MAX_DEV; dev++) {
            for (u8 func = 0; func < PCI_MAX_FUNC; func++) {
                u32 ids = pci_read_config_dword((u8)bus, dev, func, 0x00u);
                u16 vendor = (u16)(ids & 0xFFFFu);
                u16 device = (u16)(ids >> 16);

                if (vendor == 0xFFFFu || vendor == 0u) continue;
                if (pci_count >= (int)(sizeof(pci_devices) /
                                       sizeof(pci_devices[0])))
                    continue;

                pci_device_t* entry = &pci_devices[pci_count];
                entry->vendor_id = vendor;
                entry->device_id = device;
                entry->bus = (u8)bus;
                entry->device = dev;
                entry->function = func;
                entry->present = true;

                u32 class_revision =
                    pci_read_config_dword((u8)bus, dev, func, 0x08u);
                u32 header_type =
                    pci_read_config_dword((u8)bus, dev, func, 0x0Cu);
                pci_header_info_t decoded;
                if (!pci_decode_header(class_revision, header_type, &decoded)) {
                    entry->present = false;
                    continue;
                }

                entry->revision_id = decoded.revision_id;
                entry->programming_interface =
                    decoded.programming_interface;
                entry->pci_subclass = decoded.subclass;
                entry->pci_class = decoded.class_code;
                entry->header_type = decoded.header_type;
                entry->bar_count =
                    pci_bar_count_for_header(decoded.header_type);

                /* Preserve all 32 bits. For 64-bit memory BARs the following
                 * slot contains the high dword and is decoded by pci_get_bar_info.
                 * No BAR sizing writes or device enablement occur here. */
                for (u8 index = 0; index < entry->bar_count; index++) {
                    entry->bar[index] = pci_read_config_dword(
                        (u8)bus, dev, func, (u8)(0x10u + index * 4u));
                }

                u32 interrupt =
                    pci_read_config_dword((u8)bus, dev, func, 0x3Cu);
                entry->irq = (u8)((interrupt >> 8) & 0xFFu);

                pci_count++;
            }
        }
    }

    vga_printf("PCI: Found %d devices\n", pci_count);
    return pci_count;
}

pci_device_t* pci_get_device(int index) {
    if (index < 0 || index >= pci_count) return NULL;
    return &pci_devices[index];
}

pci_device_t* pci_find_device(u16 vendor, u16 device) {
    for (int i = 0; i < pci_count; i++) {
        if (pci_devices[i].vendor_id == vendor &&
            pci_devices[i].device_id == device) {
            return &pci_devices[i];
        }
    }
    return NULL;
}

u32 pci_read_config_dword(u8 bus, u8 dev, u8 func, u8 offset) {
    u32 address = ((u32)bus << 16) |
                  ((u32)dev << 11) |
                  ((u32)func << 8) |
                  ((u32)offset & 0xFCu) |
                  0x80000000u;
    outl(0xCF8u, address);
    return inl(0xCFCu);
}

u16 pci_read_config_word(u8 bus, u8 dev, u8 func, u8 offset) {
    u32 value = pci_read_config_dword(bus, dev, func, offset);
    return (u16)((offset & 2u) ? (value >> 16) : value);
}

void pci_write_config_dword(u8 bus, u8 dev, u8 func, u8 offset, u32 value) {
    u32 address = ((u32)bus << 16) |
                  ((u32)dev << 11) |
                  ((u32)func << 8) |
                  ((u32)offset & 0xFCu) |
                  0x80000000u;
    outl(0xCF8u, address);
    outl(0xCFCu, value);
}
