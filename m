From: Manivannan Sadhasivam <mani@kernel.org>
Subject: [PATCH v2 0/5] Add PCIe Endpoint emulation for the Linux PCI
 Endpoint framework
Date: Fri, 04 Dec 2026 18:32:15 +0530
Message-Id: <20261204-pcie-ep-emulation-v2-0-ce3b3a393e7f@kernel.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHQUlJIzE
 vPSU3UzU4B8JSMDIzNDIwMT3YLkzFTd1ALd1NzSnMQSoGrdxDQzizTLJENTIFYC6isoSk3LrAC
 bGR0L4ReXJmWlJpeADFKqrQUAn8W4QXUAAAA=
X-Change-ID: 20261204-pcie-ep-emulation-af68f9b159b1
To: qemu-devel@nongnu.org
Cc: Pierrick Bouvier <pierrick.bouvier@oss.qualcomm.com>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Paolo Bonzini <pbonzini@redhat.com>, "Michael S. Tsirkin" <mst@redhat.com>, 
 Peter Maydell <peter.maydell@linaro.org>, qemu-arm@nongnu.org, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=6265; i=mani@kernel.org;
 h=from:subject:message-id; bh=8RWLtXvFMYVA7ejoj2B3M+kghzlZJGXfNskax4vcbKE=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrErnfpIvJwuqB6jNIbjGW8YTXGwmkCOjxsytM1
 iaE9WXNbdKJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaxK53wAKCRBVnxHm/pHO
 9dpLB/4hAh3c8mA73v3K/QobRj0vp8ZYmc6JqzpweLDDTX1ggdOzQw2mIureGxgktpp3J1ZZTHE
 24PCN5O1/YpYYLRf5nbljNBivjlFE+BqXFgYJ11MJ8ILiH8AK50bjbZIJfx9sDG4r1jrUuTC2Rw
 w/QJNpTl0CJZBMK4CnrdkU2MbULPejiRYpmyigR739N+9yoSos9JEqLX7LLiOW7txH0tZLcyrIe
 Hgk28TfF3gsdNBiTK+8rbvvCox5O2KFT1jhzVdHgZdzOTJcYImJHNiBUIdXw6AwgbF4BqY6An/W
 lFXcshmTPJibqeoiK+LmUpRbN7Ptpc57koj2FKktY3Rd8i/X
X-Developer-Key: i=mani@kernel.org; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for mani@kernel.org/default with auth_id=787
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Linux PCI Endpoint framework lets a Linux system act as the
peripheral side of a PCI link instead of the host. It runs on SoCs whose
PCIe controller supports Endpoint mode, with Linux running on the
Endpoint device itself. The kernel there uses the framework to set up the
PCI config space (vendor and device IDs, class), expose BARs backed by
local memory, negotiate MSI and MSI-X, map host memory, and raise
interrupts to the host. The personality the Endpoint presents is provided
by an Endpoint Function driver, for example pci-epf-test or pci-epf-nvme,
bound to an Endpoint Controller (EPC) driver through configfs. This is how
a Linux SoC can be turned into a device such as an NVMe drive or a test
function that a separate host enumerates as an ordinary PCI device.

Working on this code today requires real Endpoint-capable hardware and a
second host machine connected over a physical PCIe link. Such setups are
not widely available and are impractical for continuous integration, so
the framework, EPC drivers, and Endpoint Function drivers cannot be
exercised in a plain QEMU or CI environment.

This series closes that gap by emulating a PCIe Endpoint Controller and a
PCIe Endpoint Function in QEMU. It lets developers run the Linux Endpoint
stack, both EPC drivers and Endpoint Function drivers such as
pci-epf-test, entirely inside QEMU without real Endpoint hardware.

Two devices are added:

  - pcie-ep-ctrl (hw/misc): a SysBus platform device that emulates the
    Endpoint Controller. It exposes an MMIO register interface
    compatible with the pci-ep-generic Linux EPC driver and orchestrates
    the Endpoint Function.

  - pcie-ep-generic (hw/pci): the PCIe Endpoint Function. The controller
    builds it from the staged registers and hotplugs it onto a Root Port
    when the Endpoint driver starts the link.

Everything runs in a single QEMU instance. One guest kernel acts as both
the Endpoint Controller and the PCI host that enumerates the resulting
Function, sharing one guest address space. Outbound maps are memory
region aliases onto guest RAM and interrupts are raised directly on the
Function, so no second QEMU instance or inter-process protocol is
needed.

The controller is wired into the ARM virt machine, which emits the
device tree node the pci-ep-generic EPC driver binds to.

Testing
-------

The pci-ep-generic EPC driver that binds to this controller is not
upstream yet. The kernel used for testing includes this out-of-tree
commit:

  https://github.com/Mani-Sadhasivam/linux/commit/3c7b580b6df85dbaf6db63aeae49fa138b1752cb

Built for aarch64 and run under TCG on the virt machine with a single
guest kernel that provides both Endpoint and host support
(CONFIG_PCI_EP_GENERIC, CONFIG_PCI_EPF_TEST, CONFIG_PCI_ENDPOINT_TEST):

  qemu-system-aarch64 -machine virt -cpu cortex-a57 -m 1G \
    -kernel Image -initrd rootfs.cpio.gz -display none -no-reboot \
    -device pcie-root-port,id=rp0,bus=pcie.0,chassis=1,slot=1,hotplug=on \
    -device pcie-ep-ctrl,target-bus=rp0 \
    -append "console=ttyAMA0"

Bring up the Function through configfs, binding pci_epf_test to the
controller, then start the link:

  cd /sys/kernel/config/pci_ep
  CTRL=$(ls controllers/ | head -n 1)
  mkdir functions/pci_epf_test/ep0
  echo 0x104c > functions/pci_epf_test/ep0/vendorid
  echo 0xb00d > functions/pci_epf_test/ep0/deviceid
  echo 1 > functions/pci_epf_test/ep0/msi_interrupts
  echo 1 > functions/pci_epf_test/ep0/msix_interrupts
  ln -s functions/pci_epf_test/ep0 controllers/$CTRL/
  echo 1 > controllers/$CTRL/start

Once /dev/pci-endpoint-test.0 appears, run the kernel selftest at
tools/testing/selftests/pci_endpoint/pci_endpoint_test. Result on this
setup:

  Totals: pass:10 fail:10 skip:3

The passing cases include all six BAR tests and the memcpy READ, WRITE
and COPY transfers, which exercise the memory-aliasing data path. The
failures are environmental: the DMA subtests need a DMA engine that TCG
does not emulate, INTx is not routed on the virt machine, and the
doorbell test is not implemented.

For convenience, I also included a functional test with this series that
downloads the build artifacts like kernel, rootfs and executes the test:

  $ export QEMU_TEST_QEMU_BINARY=./build/qemu-system-aarch64
  $ ./build/run tests/functional/aarch64/test_pcie_ep.py

Expected output:

  TAP version 13
  ok 1 test_pcie_ep.Aarch64PcieEndpoint.test_pcie_ep
  1..1

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
Changes in v2:
- Added the functional test for testing the whole setup
- Moved the offsets due to change in the way Linux kernel driver handles
  multiple physical functions
- Minor cleanups

---
Manivannan Sadhasivam (5):
      docs/system/devices: Add PCIe Endpoint emulation documentation
      hw/pci: Add PCIe Endpoint Function device (pcie-ep-generic)
      hw/misc: Add PCIe Endpoint Controller emulation (pcie-ep-ctrl)
      hw/arm/virt: Add PCIe Endpoint Controller support
      tests/functional: Add a test for the PCIe Endpoint devices

 MAINTAINERS                              |  10 +
 docs/system/device-emulation.rst         |   1 +
 docs/system/devices/pcie-ep.rst          | 141 +++++++
 hw/arm/Kconfig                           |   1 +
 hw/arm/virt.c                            |  57 +++
 hw/core/sysbus-fdt.c                     |   2 +
 hw/misc/Kconfig                          |   4 +
 hw/misc/meson.build                      |   1 +
 hw/misc/pcie-ep-ctrl.c                   | 659 +++++++++++++++++++++++++++++++
 hw/pci/Kconfig                           |   4 +
 hw/pci/meson.build                       |   1 +
 hw/pci/pcie-ep-generic.c                 | 236 +++++++++++
 include/hw/misc/pcie-ep-ctrl.h           |  68 ++++
 include/hw/pci/pcie-ep-generic.h         |  64 +++
 tests/functional/aarch64/meson.build     |   2 +
 tests/functional/aarch64/test_pcie_ep.py | 114 ++++++
 16 files changed, 1365 insertions(+)
---
base-commit: fae886567b48c672977acde6b775dd7e2d2121c1
change-id: 20261204-pcie-ep-emulation-af68f9b159b1

Best regards,
--  
மணிவண்ணன் சதாசிவம்

