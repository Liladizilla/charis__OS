# CharisOS CI and contributor validation flow

CharisOS CI is split so ordinary development work does not need to wait for the
full kernel regression matrix after every draft commit.

## Draft pull requests

Every draft PR update runs Quick Draft PR Checks:

- Shell and Python syntax checks for build tooling.
- A freestanding kernel and hybrid ISO build with warnings treated as errors.
- An x86-64 baseline-instruction scan.
- Host regression tests for PCI enumeration and driver matching.
- Host ATA LBA48 address/task-file tests when those files exist in the PR.
- A BIOS QEMU boot smoke test.
- A high-LBA backup-GPT QEMU test when the sparse fixture generator is present.
- An emulated USB-storage boot smoke test when the validation script supports it.

The draft job uses a shared ccache directory. It is intended to give fast,
useful feedback while the feature is still being developed. It is not a
substitute for the full regression matrix.

## Ready pull requests and main

When a PR is marked ready for review, the full build, host-test and QEMU
regression job runs. Pushes to main and manual workflow dispatches also run
the full matrix. This retains full validation at integration boundaries.

Pure Markdown, documentation and asset-only PRs do not start the CI workflow.
Changes to build scripts, kernel sources, headers, tests or boot assets still
run validation.

## Faster repeated builds

The Makefile automatically uses ccache when it is installed. CI caches the
compiler objects across commits, so unchanged C translation units can be
reused while changed source files and their dependent headers are recompiled.
The cache is an optimization only; it does not replace dependency tracking or
the clean release build.

## QEMU test duration

The general boot checks use a 30-second liveness window instead of waiting a
full minute after every successful boot. The draft smoke path uses a 25-second
window and at most one retry. Tests with a distinct longer-lived protocol or
desktop interaction keep their own explicit timeout.

## What still requires the full matrix

Do not merge a kernel change based only on the quick draft job. Changes to
boot assembly, memory management, VMM, interrupts, scheduling, task lifecycle,
syscalls, storage, PCI, drivers, filesystem, or desktop composition still need
the full test matrix when the PR is ready.

Release publication independently rebuilds from the exact mainline tag and
runs its BIOS/UEFI/media qualification before attaching images to GitHub
Releases. Emulator passes must not be represented as bare-metal certification.