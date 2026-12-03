/* driver_match.c - deterministic PCI driver matching policy. */
#include <kernel/driver.h>

bool driver_matches_device(const driver_t* drv, const pci_device_t* dev) {
    if (!drv || !dev || !dev->present) return false;

    bool vendor_match = drv->vendor_id == 0u ||
                        drv->vendor_id == dev->vendor_id;
    bool device_match = drv->device_id == 0u ||
                        drv->device_id == dev->device_id;
    bool class_match = drv->pci_class == 0u ||
                       drv->pci_class == dev->pci_class;
    bool subclass_match = drv->pci_subclass == 0u ||
                          drv->pci_subclass == dev->pci_subclass;
    bool interface_match = drv->programming_interface == 0u ||
                           drv->programming_interface ==
                               dev->programming_interface;
    return vendor_match && device_match && class_match &&
           subclass_match && interface_match;
}

