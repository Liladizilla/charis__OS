# CharisOS Makefile

# Tools
UNAME := $(shell uname -s 2>/dev/null || echo Windows)
HOST_CC ?= gcc

# Prefer the freestanding x86_64-elf toolchain when installed. A blank prefix
# preserves compatibility with CI images that have only the native compiler;
# set CROSS_COMPILE=x86_64-elf- to require the cross compiler explicitly.
CROSS_COMPILE ?= $(if $(shell command -v x86_64-elf-gcc 2>/dev/null),x86_64-elf-,)
GCC = $(CROSS_COMPILE)gcc
# Enable compiler cache when ccache is installed (CI and local builds).
CCACHE ?= $(shell command -v ccache 2>/dev/null)
CCACHE_CMD = $(if $(strip $(CCACHE)),$(CCACHE) ,)
LD = $(CROSS_COMPILE)ld
NASM ?= nasm
QEMU ?= qemu-system-x86_64
CURL ?= curl
PYTHON ?= python3

# Fedora names this grub2-mkrescue; Debian/Ubuntu use grub-mkrescue.
# An explicit GRUB=... override remains supported.
GRUB ?= $(shell command -v grub2-mkrescue 2>/dev/null || command -v grub-mkrescue 2>/dev/null || echo grub2-mkrescue)

# Directories
SRC_DIR = .
BOOT_DIR = boot
KERNEL_DIR = kernel
INCLUDE_DIR = include
BUILD_DIR = build

# Flags
NASM_FLAGS = -f elf64
# -MMD -MP writes a .d file beside each object listing the headers it pulled in.
# Without it, editing a header rebuilds nothing that includes it, so a macro or
# struct change silently leaves stale objects in the link. That already caused
# a bug here: a corrected FB_COLOR argument order had no effect until a clean
# build, and the build looked correct the whole time.
DEPFLAGS = -MMD -MP

GCC_FLAGS = -ffreestanding -m64 -march=x86-64 -mtune=generic -mno-bmi -mno-bmi2 -fno-pie -fno-pic -mcmodel=kernel -mno-red-zone -mno-mmx -mno-sse -mno-sse2 -O2 -fno-omit-frame-pointer -Wall -Wextra -Werror -fstack-protector-strong -I$(INCLUDE_DIR) $(DEPFLAGS)
LD_FLAGS = -T link.ld -nostdlib -z max-page-size=0x1000 -z noexecstack

# Source files
BOOT_SOURCES = $(BOOT_DIR)/boot.asm $(BOOT_DIR)/long_mode.asm
KERNEL_SOURCES = $(KERNEL_DIR)/main.c $(KERNEL_DIR)/vga.c $(KERNEL_DIR)/serial.c $(KERNEL_DIR)/string.c $(KERNEL_DIR)/printf.c $(KERNEL_DIR)/memory.c $(KERNEL_DIR)/bootmem.c $(KERNEL_DIR)/heap.c $(KERNEL_DIR)/pmm.c $(KERNEL_DIR)/vmm.c $(KERNEL_DIR)/idt.c $(KERNEL_DIR)/irq.c $(KERNEL_DIR)/timer.c $(KERNEL_DIR)/rtc.c $(KERNEL_DIR)/keyboard.c $(KERNEL_DIR)/syscall.c $(KERNEL_DIR)/task.c $(KERNEL_DIR)/scheduler.c $(KERNEL_DIR)/shell.c $(KERNEL_DIR)/il_runtime.c $(KERNEL_DIR)/net.c $(KERNEL_DIR)/net_stack.c $(KERNEL_DIR)/dhcp.c $(KERNEL_DIR)/dns.c $(KERNEL_DIR)/tcp.c $(KERNEL_DIR)/http.c $(KERNEL_DIR)/ata_identify.c $(KERNEL_DIR)/partition.c $(KERNEL_DIR)/installer_storage.c $(KERNEL_DIR)/ata.c $(KERNEL_DIR)/fs.c $(KERNEL_DIR)/vfs.c $(KERNEL_DIR)/elf.c $(KERNEL_DIR)/user.c $(KERNEL_DIR)/input.c $(KERNEL_DIR)/mouse.c $(KERNEL_DIR)/cursor.c $(KERNEL_DIR)/fb.c $(KERNEL_DIR)/psf.c $(KERNEL_DIR)/graphics.c $(KERNEL_DIR)/compositor.c $(KERNEL_DIR)/wm.c $(KERNEL_DIR)/ipc.c $(KERNEL_DIR)/socket.c $(KERNEL_DIR)/demo.c $(KERNEL_DIR)/desktop.c $(KERNEL_DIR)/apps.c $(KERNEL_DIR)/audio.c $(KERNEL_DIR)/usb.c $(KERNEL_DIR)/pci_decode.c $(KERNEL_DIR)/pci.c $(KERNEL_DIR)/services.c $(KERNEL_DIR)/diagnostics.c $(KERNEL_DIR)/display.c $(KERNEL_DIR)/config.c $(KERNEL_DIR)/settings.c $(KERNEL_DIR)/power.c $(KERNEL_DIR)/security.c $(KERNEL_DIR)/widgets.c $(KERNEL_DIR)/signal.c $(KERNEL_DIR)/pipe.c $(KERNEL_DIR)/driver_match.c $(KERNEL_DIR)/driver.c $(KERNEL_DIR)/raster.c $(KERNEL_DIR)/hda.c $(KERNEL_DIR)/gamepad.c $(KERNEL_DIR)/logo.c $(KERNEL_DIR)/gfx_text.c $(KERNEL_DIR)/browser.c $(KERNEL_DIR)/desktop_surface.c $(KERNEL_DIR)/terminal_ui.c $(KERNEL_DIR)/files_ui.c $(KERNEL_DIR)/calculator_ui.c $(KERNEL_DIR)/shell_ui.c $(KERNEL_DIR)/wizard.c $(KERNEL_DIR)/wallpaper.c $(KERNEL_DIR)/vmm_test.c
ASM_SOURCES = $(KERNEL_DIR)/asm/interrupt_stubs.asm $(KERNEL_DIR)/asm/context.asm $(KERNEL_DIR)/asm/gdt.asm $(KERNEL_DIR)/asm/io.asm

# Object files
BOOT_OBJS = $(patsubst $(BOOT_DIR)/%.asm,$(BUILD_DIR)/%.o,$(BOOT_SOURCES))
KERNEL_OBJS = $(patsubst $(KERNEL_DIR)/%.c,$(BUILD_DIR)/%.o,$(KERNEL_SOURCES))
ASM_OBJS = $(patsubst $(KERNEL_DIR)/asm/%.asm,$(BUILD_DIR)/%.o,$(ASM_SOURCES))
FONT_SOURCE = $(BUILD_DIR)/font_data.generated.c
FONT_OBJ = $(BUILD_DIR)/font_data.o

ALL_OBJS = $(BOOT_OBJS) $(KERNEL_OBJS) $(ASM_OBJS) $(FONT_OBJ)

# Targets
# `all` stays the canonical build so CI and existing scripts keep working.
all: $(BUILD_DIR)/charisos.iso

# Wallpaper sources are individually pinned to CC0 originals. Only the
# deterministic RGB565 collection is loaded by GRUB; JPEG decoding stays in
# the build tools and the kernel validates the bounded CWP2 payload.
WALLPAPER_CHARIS_SOURCE = $(BUILD_DIR)/wallpaper-charis-source.jpg
WALLPAPER_ALPINE_SOURCE = $(BUILD_DIR)/wallpaper-alpine-source.jpg
WALLPAPER_FOREST_SOURCE = $(BUILD_DIR)/wallpaper-forest-source.jpg
WALLPAPER_CITY_SOURCE = $(BUILD_DIR)/wallpaper-city-source.jpg

WALLPAPER_CHARIS = $(BUILD_DIR)/wallpaper-charis.cwp
WALLPAPER_ALPINE = $(BUILD_DIR)/wallpaper-alpine.cwp
WALLPAPER_FOREST = $(BUILD_DIR)/wallpaper-forest.cwp
WALLPAPER_CITY = $(BUILD_DIR)/wallpaper-city.cwp
WALLPAPER_IMAGES = $(WALLPAPER_CHARIS) $(WALLPAPER_ALPINE) $(WALLPAPER_FOREST) $(WALLPAPER_CITY)
WALLPAPER_MODULE = $(BUILD_DIR)/wallpaper.cwp2

$(WALLPAPER_CHARIS_SOURCE):
	mkdir -p $(BUILD_DIR)
	$(CURL) --fail --location --retry 3 --connect-timeout 20 --max-time 180 \
		"https://upload.wikimedia.org/wikipedia/commons/7/75/Lake_Mountain_Landscape.jpg" -o "$@"
	test "$$(wc -c < "$@")" -eq 2915869
	echo "60eab74e7704db6375f1426fb11421ba29d7603e  $@" | sha1sum -c -

$(WALLPAPER_ALPINE_SOURCE):
	mkdir -p $(BUILD_DIR)
	$(CURL) --fail --location --retry 3 --connect-timeout 20 --max-time 180 \
		"https://upload.wikimedia.org/wikipedia/commons/4/47/Mountains_Landscape.jpg" -o "$@"
	test "$$(wc -c < "$@")" -eq 3878306
	echo "4992bece12e6923dc91031912b060b99f1a75a94  $@" | sha1sum -c -

$(WALLPAPER_FOREST_SOURCE):
	mkdir -p $(BUILD_DIR)
	$(CURL) --fail --location --retry 3 --connect-timeout 20 --max-time 180 \
		"https://upload.wikimedia.org/wikipedia/commons/1/16/Forest_sky.jpg" -o "$@"
	test "$$(wc -c < "$@")" -eq 6267779
	echo "4fa3700f75e8d53e3c331e0e22e5a73b966f78a2  $@" | sha1sum -c -

$(WALLPAPER_CITY_SOURCE):
	mkdir -p $(BUILD_DIR)
	$(CURL) --fail --location --retry 3 --connect-timeout 20 --max-time 180 \
		"https://upload.wikimedia.org/wikipedia/commons/f/f9/Cityscape_%28Unsplash%29.jpg" -o "$@"
	test "$$(wc -c < "$@")" -eq 2501465
	echo "9ee17e1fc528b49810205b1ac64aa694ad59f3fe  $@" | sha1sum -c -

$(WALLPAPER_CHARIS): $(WALLPAPER_CHARIS_SOURCE) tools/prepare_wallpaper.py
	$(PYTHON) tools/prepare_wallpaper.py "$<" "$@"

$(WALLPAPER_ALPINE): $(WALLPAPER_ALPINE_SOURCE) tools/prepare_wallpaper.py
	$(PYTHON) tools/prepare_wallpaper.py "$<" "$@" 1920 1080

$(WALLPAPER_FOREST): $(WALLPAPER_FOREST_SOURCE) tools/prepare_wallpaper.py
	$(PYTHON) tools/prepare_wallpaper.py "$<" "$@" 1920 1080

$(WALLPAPER_CITY): $(WALLPAPER_CITY_SOURCE) tools/prepare_wallpaper.py
	$(PYTHON) tools/prepare_wallpaper.py "$<" "$@" 1920 1080

$(WALLPAPER_MODULE): $(WALLPAPER_IMAGES) tools/pack_wallpapers.py
	$(PYTHON) tools/pack_wallpapers.py "$@" \
		"0:$(WALLPAPER_CHARIS)" "5:$(WALLPAPER_ALPINE)" \
		"6:$(WALLPAPER_FOREST)" "7:$(WALLPAPER_CITY)"

$(BUILD_DIR)/charisos.iso: $(BUILD_DIR)/kernel.elf $(WALLPAPER_MODULE)
	mkdir -p iso/boot/grub
	cp $(BUILD_DIR)/kernel.elf iso/boot/
	cp $(WALLPAPER_MODULE) iso/boot/wallpaper.cwp
	$(GRUB) -o $@ iso/

$(FONT_SOURCE): tools/genfont.py
	mkdir -p $(BUILD_DIR)
	$(PYTHON) tools/genfont.py $@

$(FONT_OBJ): $(FONT_SOURCE)
	mkdir -p $(BUILD_DIR)
	$(CCACHE_CMD)$(GCC) $(GCC_FLAGS) $(EXTRA_CFLAGS) -c -o $@ $<

$(BUILD_DIR)/kernel.elf: $(ALL_OBJS) link.ld
	$(LD) $(LD_FLAGS) -o $@ $(ALL_OBJS)

# ── Named boot artifacts ────────────────────────────────────────────
# grub-mkrescue already emits a hybrid image: an ISO9660 filesystem with
# El Torito for CD/DVD, a protective MBR and a GPT header, and GRUB images
# for both i386-pc (legacy BIOS) and x86_64-efi (UEFI). That single image
# boots in all four combinations, so these are the same bytes under names
# that say how they are meant to be used. Verified in QEMU as CD-ROM and as
# raw disk, under both BIOS and OVMF/UEFI.

VM_ISO  = $(BUILD_DIR)/charisos-vm.iso
USB_IMG = $(BUILD_DIR)/charisos-usb.img

images: $(VM_ISO) $(USB_IMG)

# Build a separate kernel/ISO with the VMM regression suite executed during
# early boot. It must not reuse normal object files because RUN_VMM_TESTS
# changes kernel_main's compiled control flow.
images-vmm-test:
	rm -rf $(BUILD_DIR)/vmm-test
	$(MAKE) BUILD_DIR=$(BUILD_DIR)/vmm-test EXTRA_CFLAGS="$(EXTRA_CFLAGS) -DRUN_VMM_TESTS" images

# Dedicated boot image that deliberately faults on a task's unmapped kernel
# stack guard. It must not share normal object files or the desktop test image.
images-stack-guard-test:
	rm -rf $(BUILD_DIR)/stack-guard-test
	$(MAKE) BUILD_DIR=$(BUILD_DIR)/stack-guard-test EXTRA_CFLAGS="$(EXTRA_CFLAGS) -DTEST_KERNEL_STACK_GUARD" images

# Dedicated image for process wait, exit status and orphan-reap regressions.
images-waitpid-test:
	rm -rf $(BUILD_DIR)/waitpid-test
	$(MAKE) BUILD_DIR=$(BUILD_DIR)/waitpid-test EXTRA_CFLAGS="$(EXTRA_CFLAGS) -DTEST_WAITPID" images

# Real scheduler/QEMU coverage for blocking IPC message and peer-close wakeups.
images-ipc-wait-test:
	rm -rf $(BUILD_DIR)/ipc-wait-test
	$(MAKE) BUILD_DIR=$(BUILD_DIR)/ipc-wait-test EXTRA_CFLAGS="$(EXTRA_CFLAGS) -DTEST_IPC_WAITERS" images

# Scheduler-backed QEMU tests for authenticated service connect/accept/reject.
images-ipc-service-test:
	rm -rf $(BUILD_DIR)/ipc-service-test
	$(MAKE) BUILD_DIR=$(BUILD_DIR)/ipc-service-test EXTRA_CFLAGS="$(EXTRA_CFLAGS) -DTEST_IPC_SERVICES" images

# Dedicated image that grants CAP_ALLOW_EXEC only to the bootstrap smoke task.
# The default and release images continue to deny user-triggered exec.
images-elf-exec-test:
	rm -rf $(BUILD_DIR)/elf-exec-test
	$(MAKE) BUILD_DIR=$(BUILD_DIR)/elf-exec-test EXTRA_CFLAGS="$(EXTRA_CFLAGS) -DTEST_ELF_EXEC_SUCCESS" images

ELF_SMOKE_IMAGE = $(BUILD_DIR)/elf-smoke-disk.img

elf-test: $(ELF_SMOKE_IMAGE)

$(BUILD_DIR)/elf-smoke.o: tests/elf_smoke.asm
	mkdir -p $(BUILD_DIR)
	$(NASM) $(NASM_FLAGS) -o $@ $<

$(BUILD_DIR)/elf-smoke.elf: $(BUILD_DIR)/elf-smoke.o tests/elf_smoke.ld
	$(LD) -m elf_x86_64 -nostdlib -T tests/elf_smoke.ld -o $@ $<

$(ELF_SMOKE_IMAGE): $(BUILD_DIR)/elf-smoke.elf
	dd if=/dev/zero of=$@ bs=1M count=64 status=none
	mkfs.fat -F 32 $@
	mcopy -i $@ $< ::TEST.ELF

# ── Text-only variant ─────────────────────────────────────────────────
# Same source, graphics compiled out. Boots to the VGA text console and the
# shell on any machine, including ones whose firmware offers no linear
# framebuffer. The difference is a build flag, not a separate tree, so the two
# cannot drift apart.
TEXT_ELIG  = $(filter-out $(BUILD_DIR)/fb.o $(BUILD_DIR)/font_data.o \
                          $(BUILD_DIR)/gfx_text.o $(BUILD_DIR)/desktop_surface.o $(BUILD_DIR)/terminal_ui.o $(BUILD_DIR)/shell_ui.o, $(ALL_OBJS))
TEXT_ISO   = $(BUILD_DIR)/charisos-text.iso
TEXT_FLAGS = -DCHARIS_TEXT_ONLY

images-text: $(TEXT_ISO) $(BUILD_DIR)/charisos-text-usb.img

$(TEXT_ISO):
	@echo "==> Building text-only image"
	@rm -rf $(BUILD_DIR)/.text-only
	@mkdir -p $(BUILD_DIR)/.text-only
	$(MAKE) EXTRA_CFLAGS="$(TEXT_FLAGS)" BUILD_DIR=$(BUILD_DIR)/.text-only images
	@cp $(BUILD_DIR)/.text-only/charisos.iso $@
	@cp $@ $(BUILD_DIR)/charisos-text-usb.img
	@echo "==> text-only images: $@ and $(BUILD_DIR)/charisos-text-usb.img"

$(VM_ISO): $(BUILD_DIR)/charisos.iso
	cp $< $@

$(USB_IMG): $(BUILD_DIR)/charisos.iso
	cp $< $@

$(BUILD_DIR)/%.o: $(BOOT_DIR)/%.asm
	mkdir -p $(BUILD_DIR)
	$(NASM) $(NASM_FLAGS) -o $@ $<

$(BUILD_DIR)/%.o: $(KERNEL_DIR)/%.c
	mkdir -p $(BUILD_DIR)
	$(CCACHE_CMD)$(GCC) $(GCC_FLAGS) $(EXTRA_CFLAGS) -c -o $@ $<

$(BUILD_DIR)/vmm_test.o: $(KERNEL_DIR)/vmm_test.c
	mkdir -p $(BUILD_DIR)
	$(CCACHE_CMD)$(GCC) $(GCC_FLAGS) -DRUN_VMM_TESTS -c -o $@ $<

$(BUILD_DIR)/%.o: $(KERNEL_DIR)/asm/%.asm
	mkdir -p $(BUILD_DIR)
	$(NASM) $(NASM_FLAGS) -o $@ $<

run: $(BUILD_DIR)/charisos.iso
	$(QEMU) -cdrom $< -m 256M -serial stdio -no-reboot -no-shutdown -d int,cpu_reset -D qemu.log

gdb: $(BUILD_DIR)/charisos.iso
	@echo "==> GDB server on :1234"
	@echo "    In another terminal run:"
	@echo "    x86_64-elf-gdb build/kernel.elf"
	@echo "    (gdb) target remote :1234"
	@echo "    (gdb) break kernel_main && continue"
	$(QEMU) -cdrom $< -m 256M -serial stdio -s -S -no-reboot

debug: $(BUILD_DIR)/charisos.iso
	$(QEMU) -cdrom $< -m 256M -serial stdio -no-reboot -no-shutdown -d int,cpu_reset,pcall,mmu -D qemu.log

run-debug: $(BUILD_DIR)/charisos.iso
	$(QEMU) -cdrom $< -m 256M -serial stdio

test: $(BUILD_DIR)/vmm_test.o
# Host-only IPC endpoint tests. IPC_HOST_TEST replaces privileged IRQ control.
ipc-test:
	mkdir -p $(BUILD_DIR)
	$(HOST_CC) -std=gnu11 -Wall -Wextra -Werror -DIPC_HOST_TEST -I$(INCLUDE_DIR) tests/ipc_endpoint_test.c $(KERNEL_DIR)/ipc.c $(KERNEL_DIR)/string.c -o $(BUILD_DIR)/ipc_endpoint_test
	$(BUILD_DIR)/ipc_endpoint_test

	@echo "VMM test object built successfully with RUN_VMM_TESTS defined"

# Generate the same embedded Inter glyph format from the licensed build-time
# font package and compile/test the generated output independently.
font-check:
	mkdir -p $(BUILD_DIR)
	$(PYTHON) tools/genfont.py $(BUILD_DIR)/font_data.generated.c
	$(HOST_CC) -std=gnu11 -Wall -Wextra -Werror -I$(INCLUDE_DIR) tests/font_data_test.c $(BUILD_DIR)/font_data.generated.c -o $(BUILD_DIR)/font_data_generated_test
	$(BUILD_DIR)/font_data_generated_test

# Fail early and legibly when the toolchain is incomplete, rather than part
# way through a build with a confusing "command not found".
check-tools:
	@command -v $(GCC) >/dev/null 2>&1 || { echo "MISSING compiler: $(GCC)"; exit 1; }
	@command -v $(LD) >/dev/null 2>&1 || { echo "MISSING linker: $(LD)"; exit 1; }
	@command -v $(NASM) >/dev/null 2>&1 || { echo "MISSING assembler: $(NASM)"; exit 1; }
	@command -v $(QEMU) >/dev/null 2>&1 || { echo "MISSING QEMU: $(QEMU)"; exit 1; }
	@command -v $(GRUB) >/dev/null 2>&1 || { echo "MISSING GRUB rescue: $(GRUB)"; exit 1; }
	@command -v $(CURL) >/dev/null 2>&1 || { echo "MISSING curl: $(CURL)"; exit 1; }
	@command -v $(PYTHON) >/dev/null 2>&1 || { echo "MISSING Python: $(PYTHON)"; exit 1; }
	@$(PYTHON) -c 'from PIL import Image, ImageFont' || { echo "MISSING Python Pillow (required by wallpaper/font asset tools)"; exit 1; }
	@if [ -z "$(CROSS_COMPILE)" ]; then echo "NOTE: x86_64-elf-gcc not found; using native gcc."; fi
	@echo "all build tools present"

# ── Environment-specific runners ────────────────────────────────────

# VM: attach the ISO as a CD-ROM. This is the configuration to use with
# GNOME Boxes / virt-manager / `qemu-system-x86_64` on a workstation.
run-vm: $(VM_ISO)
	$(QEMU) -cdrom $< -m 256M -serial stdio -no-reboot

# Bare metal: emulate a USB stick already flashed with the image, by handing
# the raw image to QEMU as a hard disk. Exercises exactly the layout that
# `dd if=charisos-usb.img of=/dev/sdX` produces.
# snapshot=on because UEFI firmware writes back to the medium it booted from;
# without it, simply testing the image would corrupt it.
run-usb: $(USB_IMG)
	$(QEMU) -drive file=$<,format=raw,if=ide,snapshot=on -m 256M -serial stdio -no-reboot

# UEFI variants — useful for checking that firmware-level boot works before
# touching real hardware. OVMF lives in a different place on Fedora, Debian and
# Ubuntu, so resolve it rather than hardcoding one path.
OVMF ?= $(firstword $(wildcard \
	/usr/share/OVMF/OVMF_CODE.fd \
	/usr/share/edk2/ovmf/OVMF_CODE.fd \
	/usr/share/edk2-ovmf/OVMF_CODE.fd \
	/usr/share/qemu/OVMF.fd \
	/usr/share/OVMF/OVMF_CODE_4M.fd))

run-vm-uefi: $(VM_ISO)
	@test -n "$(OVMF)" && test -f "$(OVMF)" || { echo "No OVMF firmware found; install ovmf / edk2-ovmf"; exit 1; }
	$(QEMU) -cdrom $< -m 256M -serial stdio -no-reboot -bios $(OVMF)

run-usb-uefi: $(USB_IMG)
	@test -n "$(OVMF)" && test -f "$(OVMF)" || { echo "No OVMF firmware found; install ovmf / edk2-ovmf"; exit 1; }
	$(QEMU) -drive file=$<,format=raw,if=ide,snapshot=on -m 256M -serial stdio -no-reboot -bios $(OVMF)

# Boot gate used by CI and by hand before tagging a release. Asserts on the
# sentinel the kernel prints on the serial console only after the Multiboot2
# magic validated, every init*() returned and the shell task was created.
# The assertions live in tools/verify-boot.sh so CI and humans run identical
# logic; see that file for why grepping the banner is not sufficient.
verify-boot: $(VM_ISO) $(USB_IMG) elf-test
	./tools/verify-boot.sh $(VM_ISO)
	./tools/verify-boot.sh $(USB_IMG) --disk
	./tools/verify-boot.sh $(USB_IMG) --usb
	./tools/verify-boot.sh $(VM_ISO) --elf-test-disk $(ELF_SMOKE_IMAGE)
	@# Hardware acceleration is not optional coverage. TCG tolerates a class
	@# of bug that faults here: the misnumbered SYSCALL MSRs shipped in every
	@# release up to v1.1.0 passed the whole suite under emulation.
	./tools/verify-boot.sh $(VM_ISO) --kvm
	@if [ -f "$(OVMF)" ]; then \
		OVMF="$(OVMF)" ./tools/verify-boot.sh $(VM_ISO) --uefi; \
		OVMF="$(OVMF)" ./tools/verify-boot.sh $(USB_IMG) --disk --uefi; \
		OVMF="$(OVMF)" ./tools/verify-boot.sh $(USB_IMG) --usb --uefi; \
		OVMF="$(OVMF)" ./tools/verify-boot.sh $(VM_ISO) --uefi --kvm; \
	else \
		echo "SKIP: no OVMF firmware at $(OVMF), skipping UEFI checks"; \
	fi

clean:
	rm -rf $(BUILD_DIR) iso/boot/kernel.elf iso/boot/wallpaper.cwp iso/charisos.iso

# Pull in the generated header dependencies.
-include $(wildcard $(BUILD_DIR)/*.d)

.PHONY: all check-tools images images-vmm-test images-stack-guard-test images-waitpid-test images-ipc-wait-test images-elf-exec-test ipc-test elf-test images-text run run-vm run-usb run-vm-uefi run-usb-uefi verify-boot gdb debug run-debug test font-check clean