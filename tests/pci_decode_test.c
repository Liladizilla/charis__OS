#include <kernel/pci.h>

#include <stdio.h>

static u32 failures;

static void expect(bool condition, const char* label) {
    if (condition) return;
    fprintf(stderr, "FAIL: %s\n", label);
    failures++;
}

int main(void) {
    pci_header_info_t header = {0};
    expect(pci_decode_header(0x01060102u, 0x00800000u, &header),
           "AHCI header dwords decode");
    expect(header.revision_id == 0x02u,
           "revision ID comes from bits 7:0");
    expect(header.programming_interface == 0x01u,
           "programming interface comes from bits 15:8");
    expect(header.subclass == 0x06u,
           "subclass comes from bits 23:16");
    expect(header.class_code == 0x01u,
           "class code comes from bits 31:24");
    expect(header.header_type == 0x80u,
           "header type is extracted from byte 0x0E including multifunction bit");
    expect(!pci_decode_header(0u, 0u, NULL),
           "null header output is rejected");

    pci_bar_info_t bar = {0};
    expect(pci_decode_bar(0u, 0u, false, &bar),
           "zero BAR is recognized as unimplemented");
    expect(bar.kind == PCI_BAR_UNUSED && bar.address == 0u,
           "unimplemented BAR has no address");

    expect(pci_decode_bar(0x0000C001u, 0u, false, &bar),
           "I/O BAR decodes");
    expect(bar.kind == PCI_BAR_IO && bar.address == 0x0000C000u,
           "I/O BAR preserves the full address and masks flag bits");

    expect(pci_decode_bar(0xFEBF0008u, 0u, false, &bar),
           "32-bit memory BAR decodes");
    expect(bar.kind == PCI_BAR_MEMORY32 &&
           bar.address == 0xFEBF0000u && bar.prefetchable &&
           !bar.consumes_next,
           "32-bit memory BAR preserves address and prefetch attribute");

    expect(pci_decode_bar(0xFEDC0004u, 0x00000012u, true, &bar),
           "64-bit memory BAR decodes");
    expect(bar.kind == PCI_BAR_MEMORY64 &&
           bar.address == 0x00000012FEDC0000ULL &&
           bar.consumes_next,
           "64-bit memory BAR combines high and low dwords");
    expect(!pci_decode_bar(0xFEDC0004u, 0u, false, &bar),
           "64-bit BAR without a following high dword is rejected");
    expect(!pci_decode_bar(0xFEDC0002u, 0u, false, &bar),
           "reserved memory BAR type is rejected");
    expect(!pci_decode_bar(0x0000C003u, 0u, false, &bar),
           "reserved I/O BAR flag combination is rejected");
    expect(!pci_decode_bar(0xFEBF0000u, 0u, false, NULL),
           "null BAR output is rejected");

    pci_device_t device = {0};
    device.bar_count = 6u;
    device.bar[0] = 0xFEDC0004u;
    device.bar[1] = 0x00000012u;
    device.bar[5] = 0xFEBF0000u;
    expect(pci_get_bar_info(&device, 0u, &bar) &&
           bar.kind == PCI_BAR_MEMORY64 &&
           bar.address == 0x00000012FEDC0000ULL,
           "device BAR helper combines the next raw BAR slot for 64-bit BAR");
    expect(!pci_get_bar_info(&device, 1u, &bar),
           "high dword of a 64-bit BAR is not exposed as a second BAR");
    expect(pci_get_bar_info(&device, 5u, &bar) &&
           bar.kind == PCI_BAR_MEMORY32 &&
           bar.address == 0xFEBF0000u,
           "last 32-bit BAR can be decoded without reading past the array");
    expect(!pci_get_bar_info(&device, 6u, &bar),
           "BAR index beyond the six standard slots is rejected");
    device.bar_count = 6u;
    device.bar[5] = 0xFEDC0004u;
    expect(!pci_get_bar_info(&device, 5u, &bar),
           "64-bit BAR in the final slot is rejected without a high dword");
    expect(!pci_get_bar_info(NULL, 0u, &bar),
           "null PCI device is rejected");

    if (failures) {
        fprintf(stderr, "PCI decode: %u failure(s)\n", failures);
        return 1;
    }
    puts("PCI decode: all checks passed");
    return 0;
}
