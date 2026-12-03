/* pci.h - PCI enumeration for CharisOS */
#pragma once
#include <kernel/types.h>

#define PCI_MAX_BUS      256
#define PCI_MAX_DEV      32
#define PCI_MAX_FUNC     8
#define PCI_BAR_COUNT    6

typedef enum {
    PCI_BAR_UNUSED = 0,
    PCI_BAR_IO,
    PCI_BAR_MEMORY32,
    PCI_BAR_MEMORY64
} pci_bar_kind_t;

typedef struct {
    pci_bar_kind_t kind;
    u64 address;
    bool prefetchable;
    bool consumes_next;
} pci_bar_info_t;

typedef struct {
    u8 revision_id;
    u8 programming_interface;
    u8 subclass;
    u8 class_code;
    u8 header_type;
} pci_header_info_t;

typedef struct {
    u16 vendor_id;
    u16 device_id;
    u8 bus, device, function;
    /* Raw 32-bit BAR values. BAR size probing is intentionally not performed. */
    u32 bar[PCI_BAR_COUNT];
    u8 bar_count;
    u8 irq;
    u8 revision_id;
    u8 programming_interface;
    u8 pci_class;
    u8 pci_subclass;
    u8 header_type;
    bool present;
} pci_device_t;

/* Pure decoders shared by enumeration, controller drivers and host tests. */
bool pci_decode_header(u32 class_revision_dword, u32 header_type_dword,
                       pci_header_info_t* output);
bool pci_decode_bar(u32 low_dword, u32 high_dword, bool high_dword_valid,
                    pci_bar_info_t* output);
bool pci_get_bar_info(const pci_device_t* device, u8 index,
                      pci_bar_info_t* output);

int pci_scan(void);
pci_device_t* pci_get_device(int index);
pci_device_t* pci_find_device(u16 vendor, u16 device);
u32 pci_read_config_dword(u8 bus, u8 dev, u8 func, u8 offset);
u16 pci_read_config_word(u8 bus, u8 dev, u8 func, u8 offset);
void pci_write_config_dword(u8 bus, u8 dev, u8 func, u8 offset, u32 value);

/* pci_count is exported for driver framework */
extern int pci_count;