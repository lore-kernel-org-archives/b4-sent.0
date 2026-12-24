From: Thomas Roos <thomas@roosesweb.de>
Subject: [meta-virtualization][PATCH v2 0/4] libkrun: run containers as
 small virtual machines
Date: Thu, 24 Dec 2026 13:53:32 +0100
Message-Id: <20261224-libkrun-v2-0-011e012753cb@roosesweb.de>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/2XNSw6CMBSF4a00d0wNVIHAyH0QBi29lavYmrbUB
 2HvBhw6PIPv/AsE9IQBWraAx0SBnIWWiYzBMEp7QU4aWgYiF1UhxIlPpG5+tlxWTd00yuj8mEP
 G4OHR0Gt/6vrfDrO64hA33t0xSp7Ix1lO9JGRnO03NlKIzr/3fio2/J9KBc+5MSXWqEqjKn32z
 gUMT1QHjdCv6/oFiFDx5MgAAAA=
X-Change-ID: 20261224-libkrun-a69799bfd030
To: meta-virtualization@lists.yoctoproject.org
Cc: bruce.ashfield@gmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798116812; l=3235;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=EQ/sFlxCGdV72BXseeWdiw4Abdz8AbohGh4mO5z5CQM=;
 b=bEUmj3IgGFrNzUydv3RinosSk60USnwdFL/Mpit0NzDy5LxBakDM2EIOJx9vnEE2bSwNS9/sh
 TWNJNcvNUGVDLeFiuMx1cU/eR0ZmFOX3muE0VAZXEwo46tHPsAjMM3f
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The use case is to run code that nobody has reviewed, for example from AI
agents: a hole in the kernel of the host must not be enough to get out of the
container.

This series lets crun run each container in a small virtual machine with its
own kernel (krun). It is one option on a normal podman command: rootless, with
no daemon and no Xen, and images, volumes and commands stay the same. It is
for hosts that run plain Linux with KVM, as an option next to vxn.

- linux-yocto-krun: the guest kernel, linux-yocto-tiny with its own metadata
- libkrunfw: puts this kernel, or another one, into a shared library
- libkrun: the virtual machine monitor, also a library
- crun: a PACKAGECONFIG to use them, off by default

To try it, enable the option, install podman and crun, and run:

  podman run --rm -it --runtime krun --annotation krun.use_passt=1 alpine uname -r

The user needs access to /dev/kvm. Without krun.use_passt=1, crun uses TSI for
the network, which needs a guest kernel with the patches of libkrun.

crun loads libkrun.so.1, and libkrun 1.x loads libkrunfw.so.5. crun does not
support libkrun 2 yet, which was released on December 18. The update has to wait
for crun.

Tested in QEMU on qemux86-64 (nested KVM) and qemuarm64 (emulated), with plain
oe-core: the ptests of libkrun and libkrunfw, containers with network, volumes
and exit codes as root, and the start of a container as a normal user. The same
tests pass on both machines with the patched 6.12 kernel of libkrun, selected
with LIBKRUNFW_KERNEL, and TSI instead of passt. On x86-64 a kernel file instead of
libkrunfw works too. Real hardware is not tested.

Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
Changes in v2:
- Build the guest kernel from linux-yocto, with the new recipe linux-yocto-krun
- libkrunfw no longer builds a kernel, the kernel recipe can be selected
- libkrun only recommends libkrunfw, a kernel file works without it
- crun recommends passt
- libkrun-crates.inc is the unchanged output of update_crates
- Drop riscv64, it is not tested
- Link to v1: https://patch.msgid.link/20261224-libkrun-v1-0-ff5e7eb5fb6d@roosesweb.de

---
Thomas Roos (4):
      linux-yocto-krun: add recipe
      libkrunfw: add recipe
      libkrun: add recipe
      crun: add PACKAGECONFIG for krun

 recipes-containers/crun/crun_git.bb                |   3 +
 recipes-containers/libkrun/libkrun-crates.inc      | 394 +++++++++++++++++++++
 recipes-containers/libkrun/libkrun_1.19.8.bb       |  57 +++
 recipes-containers/libkrunfw/files/run-ptest       |   3 +
 .../libkrunfw/files/test-libkrunfw.c               |  45 +++
 recipes-containers/libkrunfw/libkrunfw_5.6.5.bb    |  61 ++++
 .../krun-kmeta/bsp/krun/krun-arm64-tiny.scc        |   8 +
 .../krun-kmeta/bsp/krun/krun-x86-tiny.scc          |   9 +
 .../krun-kmeta/bsp/krun/krun-x86.cfg               |  12 +
 .../linux-yocto-krun/krun-kmeta/bsp/krun/krun.cfg  | 120 +++++++
 recipes-kernel/linux/linux-yocto-krun_7.2.bb       |  29 ++
 11 files changed, 741 insertions(+)
---
base-commit: 7195b76ca5420c47bbeed5b99174c58c5951a0e2
change-id: 20261224-libkrun-a69799bfd030

Best regards,
--  
Thomas Roos <thomas@roosesweb.de>

