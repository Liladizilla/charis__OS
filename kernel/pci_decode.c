/* pci_decode.c - host-testable PCI configuration field decoding. */
#include <kernel/pci.h>

bool pci_decode_header(u32 class_revision_dword, u32 header_type_dword,
                      pci_header_info_t* output) {
    if (!output) return false;

    output->revision_id = (u8)(class_revision_dword & 0xFFu);
    output->programming_interface =
        (u8)((class_revision_dword >> 8) & 0xFFu);
    output->subclass = (u8)((class_revision_dword >> 16) & 0xFFu);
    output->class_code = (u8)((class_revision_dword >> 24) & 0xFFu);
    output->header_type = (u8)((header_type_dword >> 16) & 0xFFu);
    return true;
}

bool pci_decode_bar(u32 low_dword, u32 high_dword, bool high_dword_valid,
                    pci_bar_info_t* output) {
    if (!output) return false;

    output->kind = PCI_BAR_UNUSED;
    output->address = 0u;
    output->prefetchable = false;
    output->consumes_next = false;

    /* An all-zero BAR is unimplemented or not assigned. Do not probe its
     * size here: probing writes all ones and is outside read-only discovery. */
    if (low_dword == 0u) return true;

    if (low_dword & 1u) {
        /* Bit 1 is reserved for an I/O BAR. */
        if (low_dword & 2u) return false;
        output->kind = PCI_BAR_IO;
        output->address = (u64)(low_dword & 0xFFFFFFFCu);
        return true;
    }

    u32 memory_type = (low_dword >> 1) & 3u;
    output->prefetchable = (low_dword & 8u) != 0u;

    if (memory_type == 0u) {
        output->kind = PCI_BAR_MEMORY32;
        output->address = (u64)(low_dword & 0xFFFFFFF0u);
        return true;
    }

    if (memory_type != 2u || !high_dword_valid)
        return false;

    output->kind = PCI_BAR_MEMORY64;
    output->address = ((u64)high_dword << 32) |
                      (u64)(low_dword & 0xFFFFFFF0u);
    output->consumes_next = true;
    return true;
}

bool pci_get_bar_info(const pci_device_t* device, u8 index,
                      pci_bar_info_t* output) {
    if (!device || !output || index >= device->bar_count ||
        index >= PCI_BAR_COUNT)
        return false;

    /* A 64-bit memory BAR owns the following slot as its high dword; that
     * slot must never be exposed as an independent BAR. */
    if (index > 0u) {
        pci_bar_info_t previous;
        if (pci_decode_bar(device->bar[index - 1u], device->bar[index],
                           true, &previous) &&
            previous.kind == PCI_BAR_MEMORY64)
            return false;
    }

    bool has_next = index + 1u < device->bar_count;
    u32 high = has_next ? device->bar[index + 1u] : 0u;
    return pci_decode_bar(device->bar[index], high, has_next, output);
}
