#include <kernel/driver.h>

#include <stdio.h>

static u32 failures;

static void expect(bool condition, const char* label) {
    if (condition) return;
    fprintf(stderr, "FAIL: %s\n", label);
    failures++;
}

int main(void) {
    pci_device_t ahci = {
        .vendor_id = 0x8086u,
        .device_id = 0x2922u,
        .pci_class = 0x01u,
        .pci_subclass = 0x06u,
        .programming_interface = 0x01u,
        .present = true
    };

    driver_t generic_ahci = {
        .name = "generic-ahci",
        .vendor_id = 0u,
        .device_id = 0u,
        .pci_class = 0x01u,
        .pci_subclass = 0x06u,
        .programming_interface = 0x01u
    };
    expect(driver_matches_device(&generic_ahci, &ahci),
           "zero vendor and device IDs match any AHCI controller");

    driver_t exact = {
        .name = "exact-ahci",
        .vendor_id = 0x8086u,
        .device_id = 0x2922u,
        .pci_class = 0x01u,
        .pci_subclass = 0x06u,
        .programming_interface = 0x01u
    };
    expect(driver_matches_device(&exact, &ahci),
           "exact vendor/device/class/subclass/interface match succeeds");

    exact.vendor_id = 0x1022u;
    expect(!driver_matches_device(&exact, &ahci),
           "vendor mismatch is rejected");
    exact.vendor_id = 0x8086u;
    exact.device_id = 0x2822u;
    expect(!driver_matches_device(&exact, &ahci),
           "device mismatch is rejected");
    exact.device_id = 0x2922u;
    exact.pci_class = 0x02u;
    expect(!driver_matches_device(&exact, &ahci),
           "class mismatch is rejected");
    exact.pci_class = 0x01u;
    exact.pci_subclass = 0x01u;
    expect(!driver_matches_device(&exact, &ahci),
           "subclass mismatch is rejected");
    exact.pci_subclass = 0x06u;
    exact.programming_interface = 0x00u;
    expect(driver_matches_device(&exact, &ahci),
           "zero programming interface matches any interface in the class");
    exact.programming_interface = 0x08u;
    expect(!driver_matches_device(&exact, &ahci),
           "programming-interface mismatch is rejected");

    pci_device_t audio = ahci;
    audio.vendor_id = 0x1022u;
    audio.device_id = 0x1487u;
    audio.pci_class = PCI_CLASS_MULTIMEDIA;
    audio.pci_subclass = PCI_SUBCLASS_HD_AUDIO;
    audio.programming_interface = 0u;
    driver_t generic_hda = {
        .name = "generic-hda",
        .pci_class = PCI_CLASS_MULTIMEDIA,
        .pci_subclass = PCI_SUBCLASS_HD_AUDIO
    };
    expect(driver_matches_device(&generic_hda, &audio),
           "generic HDA driver matches PCI multimedia/audio class across vendors");

    driver_t wildcard = { .name = "wildcard" };
    expect(driver_matches_device(&wildcard, &ahci),
           "all-zero match criteria bind to any present PCI device");
    ahci.present = false;
    expect(!driver_matches_device(&wildcard, &ahci),
           "absent PCI devices are never matched");
    expect(!driver_matches_device(NULL, &ahci),
           "null driver is rejected");
    ahci.present = true;
    expect(!driver_matches_device(&wildcard, NULL),
           "null PCI device is rejected");

    if (failures) {
        fprintf(stderr, "Driver match: %u failure(s)\n", failures);
        return 1;
    }
    puts("Driver match: all checks passed");
    return 0;
}
