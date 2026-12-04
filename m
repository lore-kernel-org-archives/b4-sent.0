From: Manivannan Sadhasivam <mani@kernel.org>
Date: Fri, 04 Dec 2026 18:32:20 +0530
Subject: [PATCH v2 5/5] tests/functional: Add a test for the PCIe Endpoint
 devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-pcie-ep-emulation-v2-5-ce3b3a393e7f@kernel.org>
References: <20261204-pcie-ep-emulation-v2-0-ce3b3a393e7f@kernel.org>
In-Reply-To: <20261204-pcie-ep-emulation-v2-0-ce3b3a393e7f@kernel.org>
To: qemu-devel@nongnu.org
Cc: Pierrick Bouvier <pierrick.bouvier@oss.qualcomm.com>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Paolo Bonzini <pbonzini@redhat.com>, "Michael S. Tsirkin" <mst@redhat.com>, 
 Peter Maydell <peter.maydell@linaro.org>, qemu-arm@nongnu.org, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=7516; i=mani@kernel.org;
 h=from:subject:message-id; bh=0xzAo0FYFndXNu6QP+YVnm7AWng/ix4nG5X6WcSbIl0=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrErniIec9v4Z7ClgCbJjP4bJrHYWWHicElISLK
 bEZfpvTFhyJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaxK54gAKCRBVnxHm/pHO
 9eT5B/95vu59T8gWgZf49s8b13ldkj8I4kU/9V1ABOAsgUOXO1q6lZaOCi0woK/XdhltXUozMxr
 nBC4n3VYQxGsU93T4TwC/1K7+tZG/oQiWRrq7Je/B9KqUrV/G8WuAh0/mvcv3oubAxvbzQKwB4Z
 PCX80PQFV3e+K5SkSbTLliG98R3pNJJ6jfjfOC9SGuTyxiviFqmKefxDuXvPRov5p8gcM9w6iXZ
 E/AX6V24ud7BLUYpXv8hqMJl9l012xpbk/MTA5EShR87HMdL/VI/xPNN4e8kFH5CQel+dHHYiYv
 gI/EBJH6UqC+D9fIhsSEf8IXXTGu/00ajgj1ps7zg040ZJF7
X-Developer-Key: i=mani@kernel.org; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for mani@kernel.org/default with auth_id=787
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>

Boot a single aarch64 guest that drives both ends of an emulated PCIe
link. The Endpoint Controller driver binds to pcie-ep-ctrl, a
pci_epf_test Function is built through configfs, and starting the link
makes the controller hotplug that Function onto a Root Port of the same
machine. The same kernel then enumerates the Function as an ordinary PCI
device, binds the pci_endpoint_test host driver to it, and the kernel
selftest exercises the BARs and the memcpy data path across the link.

The guest kernel and root filesystem are a hosted artifact, because the
Endpoint Controller driver that programs this device is not upstream
yet. The script that builds both from pinned sources lives at
https://github.com/Mani-Sadhasivam/qemu-ep-stack.

Subtests that cannot pass are excluded so that the run is deterministic,
leaving the six BAR tests, the consecutive BAR test and the three memcpy
transfers.

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
 MAINTAINERS                              |   1 +
 tests/functional/aarch64/meson.build     |   2 +
 tests/functional/aarch64/test_pcie_ep.py | 114 +++++++++++++++++++++++++++++++
 3 files changed, 117 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 55a7e11e7e..adf9733e29 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -2323,6 +2323,7 @@ F: hw/pci/pcie-ep-generic.c
 F: include/hw/pci/pcie-ep-generic.h
 F: hw/misc/pcie-ep-ctrl.c
 F: include/hw/misc/pcie-ep-ctrl.h
+F: tests/functional/aarch64/test_pcie_ep.py
 
 ARM PCI Hotplug
 M: Gustavo Romero <gromero@redhat.com>
diff --git a/tests/functional/aarch64/meson.build b/tests/functional/aarch64/meson.build
index f0881bed16..3b622b6d5a 100644
--- a/tests/functional/aarch64/meson.build
+++ b/tests/functional/aarch64/meson.build
@@ -7,6 +7,7 @@ test_aarch64_timeouts = {
   'device_passthrough' : 720,
   'imx8mm_evk' : 240,
   'imx8mp_evk' : 240,
+  'pcie_ep' : 720,
   'raspi4' : 480,
   'reverse_debug' : 180,
   'rme_virt' : 1200,
@@ -39,6 +40,7 @@ tests_aarch64_system_thorough = [
   'imx8mp_evk',
   'kvm',
   'multiprocess',
+  'pcie_ep',
   'raspi3',
   'raspi4',
   'replay',
diff --git a/tests/functional/aarch64/test_pcie_ep.py b/tests/functional/aarch64/test_pcie_ep.py
new file mode 100755
index 0000000000..f52aad4f25
--- /dev/null
+++ b/tests/functional/aarch64/test_pcie_ep.py
@@ -0,0 +1,114 @@
+#!/usr/bin/env python3
+#
+# Functional test for the emulated PCIe Endpoint Controller and Function
+# based on tests/functional/aarch64/test_device_passthrough.py
+#
+# Copyright (c) 2026 Qualcomm Innovation Center, Inc. All rights reserved.
+#
+# Author: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
+#
+# SPDX-License-Identifier: GPL-2.0-or-later
+
+from os.path import join
+
+from qemu_test import LinuxKernelTest, Asset
+from qemu_test import exec_command_and_wait_for_pattern
+
+
+class Aarch64PcieEndpoint(LinuxKernelTest):
+
+    # The Endpoint Controller driver this device is programmed by is not
+    # upstream yet, so the guest kernel is a custom build. Both the kernel and
+    # the root filesystem are produced by:
+    #
+    #   https://github.com/Mani-Sadhasivam/qemu-ep-artifacts
+    #   $ ./build.sh
+    ASSET_PCIE_EP_STACK = Asset(
+        ('https://github.com/Mani-Sadhasivam/qemu-ep-artifacts/'
+         'releases/download/build/pcie-ep-stack.tar.xz'),
+        'f0848c460538116dfe6058854be801077c6940ccaf849629c7d4b9f5d9e70598')
+
+    # Subtests that cannot pass in this environment are excluded so that the
+    # run is deterministic:
+    #
+    #   BAR_SUBRANGE_TEST  needs BAR write sizes the test function does not
+    #                      accept for every BAR
+    #   LEGACY_IRQ_TEST    INTx is not routed on the virt machine
+    #   MSIX_TEST          the controller does not implement MSI-X
+    #   DOORBELL_TEST      the controller does not implement a doorbell
+    #   DMA variant        DMA engine is not emulated
+    #
+    # MSI_TEST is left in and reports as skipped, because only one MSI
+    # interrupt is configured below.
+    SELFTEST_FILTER = ('-T BAR_SUBRANGE_TEST -T LEGACY_IRQ_TEST'
+                       ' -T MSIX_TEST -T DOORBELL_TEST -V dma')
+
+    # Six BAR tests, the consecutive BAR test and the three memcpy transfers
+    # pass. MSI_TEST is skipped because it wants a second MSI vector.
+    SELFTEST_RESULT = 'Totals: pass:10 fail:0 xfail:0 xpass:0 skip:1 error:0'
+
+    def test_pcie_ep(self):
+        self.set_machine('virt')
+        self.require_accelerator('tcg')
+        self.require_device('pcie-ep-ctrl')
+
+        self.archive_extract(self.ASSET_PCIE_EP_STACK, format='tar')
+        stack = self.scratch_file('pcie-ep-stack')
+
+        self.vm.add_args('-cpu', 'cortex-a57')
+        self.vm.add_args('-m', '1G')
+        self.vm.add_args('-no-reboot')
+        # The Root Port the controller hotplugs the Function onto.
+        self.vm.add_args('-device', 'pcie-root-port,id=rp0,bus=pcie.0,'
+                                    'chassis=1,slot=1,hotplug=on')
+        self.vm.add_args('-device', 'pcie-ep-ctrl,target-bus=rp0')
+        self.vm.add_args('-append', 'console=ttyAMA0')
+
+        self.launch_kernel(join(stack, 'Image'),
+                           initrd=join(stack, 'rootfs.cpio.gz'),
+                           wait_for='EP_GUEST_READY')
+
+        prompt = 'ep-sh# '
+
+        # The controller is registered with the Endpoint framework, which
+        # names it after its device tree node.
+        exec_command_and_wait_for_pattern(
+            self, 'ls /sys/kernel/config/pci_ep/controllers', 'pcie-ep')
+
+        # Build a test Function and bind it to the controller.
+        for cmd in ('cd /sys/kernel/config/pci_ep',
+                    'CTRL=$(ls controllers/ | head -n 1)',
+                    'mkdir functions/pci_epf_test/ep0',
+                    'echo 0x104c > functions/pci_epf_test/ep0/vendorid',
+                    'echo 0xb00d > functions/pci_epf_test/ep0/deviceid',
+                    'echo 1 > functions/pci_epf_test/ep0/msi_interrupts',
+                    'ln -s functions/pci_epf_test/ep0 controllers/$CTRL/'):
+            exec_command_and_wait_for_pattern(self, cmd, prompt)
+
+        # Starting the link hotplugs the Function onto the Root Port.
+        exec_command_and_wait_for_pattern(
+            self, 'echo 1 > controllers/$CTRL/start', prompt)
+
+        # Wait for the host side of the same kernel to bind its driver.
+        exec_command_and_wait_for_pattern(
+            self,
+            'for i in $(seq 30); do [ -e /dev/pci-endpoint-test.0 ]'
+            ' && break; sleep 1; done',
+            prompt)
+
+        # Report whether the device node turned up. printf assembles the token
+        # so that the shell echoing this command back cannot match it, and a
+        # link that never came up fails here instead of timing out the test.
+        exec_command_and_wait_for_pattern(
+            self,
+            "printf 'EP_DEV_%s\\n' $([ -e /dev/pci-endpoint-test.0 ]"
+            " && echo READY || echo MISSING)",
+            'EP_DEV_READY', 'EP_DEV_MISSING')
+
+        exec_command_and_wait_for_pattern(
+            self, 'pci_endpoint_test ' + self.SELFTEST_FILTER,
+            self.SELFTEST_RESULT)
+
+
+if __name__ == '__main__':
+    LinuxKernelTest.main()

-- 
2.53.0

