From: Manivannan Sadhasivam <mani@kernel.org>
Date: Fri, 04 Dec 2026 18:32:19 +0530
Subject: [PATCH v2 4/5] hw/arm/virt: Add PCIe Endpoint Controller support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-pcie-ep-emulation-v2-4-ce3b3a393e7f@kernel.org>
References: <20261204-pcie-ep-emulation-v2-0-ce3b3a393e7f@kernel.org>
In-Reply-To: <20261204-pcie-ep-emulation-v2-0-ce3b3a393e7f@kernel.org>
To: qemu-devel@nongnu.org
Cc: Pierrick Bouvier <pierrick.bouvier@oss.qualcomm.com>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Paolo Bonzini <pbonzini@redhat.com>, "Michael S. Tsirkin" <mst@redhat.com>, 
 Peter Maydell <peter.maydell@linaro.org>, qemu-arm@nongnu.org, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=6114; i=mani@kernel.org;
 h=from:subject:message-id; bh=uywQkSQ1cQN15eUMkoSKg8Eo2nKWA6eRWdurjSuo9j4=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrErnh9RzN3if2n5V+nSDVYbWZX6Ofkpp7Cr6uj
 Z9YTxhyjROJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaxK54QAKCRBVnxHm/pHO
 9QyLCACUdEUd6qV+HZuiEKUK/kjgKO4SAMrWP5tF447JRAsUw64H9Xq9Aap7dLwu46G0aKsz+cB
 cEXuOGa5C5yWXVMGu3vZktagmAJzEKzTlyi/MuQZA/l+/R8acoGPndrwG7n/vN2O0ArayWUTcWr
 Mw5nLaoFp2M2yCZK8bKMQ3xP67snBq5ul3Qy+JcpgMLEe2mg3nWP65woAMRaztEdQMj5uZqZfoy
 NjzLEwpvJiHI8xMRd2Ke24djnw9NQPVrL4NsDVMlvk5llbodeyN0NX2RXrWAifCRktYTkdocu1d
 CK4kSL+MPpAoirodS+asFEf9Y/GU/4KPFBs/c6vw6XxyL9v1
X-Developer-Key: i=mani@kernel.org; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for mani@kernel.org/default with auth_id=787
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>

Wire the pcie-ep-ctrl controller into the ARM virt machine as a dynamic
sysbus device on the platform bus.

  -device pcie-ep-ctrl,target-bus=ID

The platform bus assigns the MMIO windows, so the machine emits the
device tree node (compatible "pci-ep-generic") with the resolved
addresses. The node is also marked dma-coherent. This allows the
Endpoint Controller driver to allocate coherent DMA memory from system
RAM for the Endpoint Function BARs.

Allow the device on the platform bus with
machine_class_allow_dynamic_sysbus_dev(). Also register a no_fdt_node
binding in hw/core/sysbus-fdt.c so the generic platform bus code leaves
the node to the machine.

The target-bus property is used to identify the PCIe Root Port onto which
the Endpoint Function is hotplugged when the Link comes up.

A single guest kernel then drives the controller through the
pci-ep-generic EPC driver. In the same kernel, it enumerates the
resulting Function as a PCI host. This allows running Linux EPF drivers
such as pci-epf-test against the matching host driver without a second
QEMU instance.

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
 hw/arm/Kconfig       |  1 +
 hw/arm/virt.c        | 57 ++++++++++++++++++++++++++++++++++++++++++++++++++++
 hw/core/sysbus-fdt.c |  2 ++
 3 files changed, 60 insertions(+)

diff --git a/hw/arm/Kconfig b/hw/arm/Kconfig
index e9f796f718..263936117f 100644
--- a/hw/arm/Kconfig
+++ b/hw/arm/Kconfig
@@ -37,6 +37,7 @@ config ARM_VIRT
     select ACPI_CXL
     select ACPI_HMAT
     select WDT_SBSA
+    select PCIE_EP_CTRL
 
 config CUBIEBOARD
     bool
diff --git a/hw/arm/virt.c b/hw/arm/virt.c
index 0b11f7e328..da283f50d4 100644
--- a/hw/arm/virt.c
+++ b/hw/arm/virt.c
@@ -92,6 +92,7 @@
 #include "hw/core/cpu.h"
 #include "hw/cxl/cxl.h"
 #include "hw/cxl/cxl_host.h"
+#include "hw/misc/pcie-ep-ctrl.h"
 #include "qemu/guest-random.h"
 #include "hw/watchdog/sbsa_gwdt.h"
 
@@ -1585,6 +1586,57 @@ static void create_rtc(const VirtMachineState *vms)
     g_free(nodename);
 }
 
+/*
+ * Create the device tree node for a pcie-ep-ctrl device instantiated on the
+ * platform bus and hand the device the absolute addresses the bus assigned to
+ * its regions. Called from the plug handler once platform_bus_link_device() has
+ * placed the MMIO regions, mirroring how the SMMUv3 device builds its own
+ * node in create_smmuv3_dev_dtb().
+ */
+static void create_pcie_ep_ctrl_dtb(VirtMachineState *vms, DeviceState *dev)
+{
+    PlatformBusDevice *pbus = PLATFORM_BUS_DEVICE(vms->platform_bus_dev);
+    SysBusDevice *sbdev = SYS_BUS_DEVICE(dev);
+    PCIeEPCtrlState *ec = PCIE_EP_CTRL(dev);
+    MachineState *ms = MACHINE(vms);
+    hwaddr pbus_base = vms->memmap[VIRT_PLATFORM_BUS].base;
+    hwaddr ctrl_base, ob_base;
+    hwaddr ctrl_size, ob_size;
+    char *nodename;
+    static const char compat[] = "pci-ep-generic";
+    static const char reg_names[] = "ctrl\0outbound";
+
+    /* Absolute base of each region as the platform bus mapped it. */
+    ctrl_base = pbus_base + platform_bus_get_mmio_addr(pbus, sbdev, 0);
+    ob_base = pbus_base + platform_bus_get_mmio_addr(pbus, sbdev, 1);
+
+    ctrl_size = memory_region_size(sysbus_mmio_get_region(sbdev, 0));
+    ob_size = memory_region_size(sysbus_mmio_get_region(sbdev, 1));
+
+    /*
+     * The EP guest programs outbound window addresses using these absolute CPU
+     * addresses, so the device must know where the platform bus placed the
+     * region to translate them back into window offsets.
+     */
+    ec->ob_base = ob_base;
+
+    nodename = g_strdup_printf("/pcie-ep@%" PRIx64, ctrl_base);
+    qemu_fdt_add_subnode(ms->fdt, nodename);
+    qemu_fdt_setprop(ms->fdt, nodename, "compatible",
+                     compat, sizeof(compat));
+    qemu_fdt_setprop_sized_cells(ms->fdt, nodename, "reg",
+                                 2, ctrl_base, 2, ctrl_size,
+                                 2, ob_base, 2, ob_size);
+    qemu_fdt_setprop(ms->fdt, nodename, "reg-names",
+                     reg_names, sizeof(reg_names));
+    /*
+     * Mark the controller DMA-coherent so the EPC driver's dma_alloc_coherent
+     * returns cacheable coherent RAM for the Endpoint BAR backing buffers.
+     */
+    qemu_fdt_setprop(ms->fdt, nodename, "dma-coherent", NULL, 0);
+    g_free(nodename);
+}
+
 static DeviceState *gpio_key_dev;
 static void virt_powerdown_req(Notifier *n, void *opaque)
 {
@@ -3930,6 +3982,10 @@ static void virt_machine_device_plug_cb(const HotplugHandler *hotplug_dev,
         if (device_is_dynamic_sysbus(mc, dev)) {
             platform_bus_link_device(PLATFORM_BUS_DEVICE(vms->platform_bus_dev),
                                      SYS_BUS_DEVICE(dev));
+
+            if (object_dynamic_cast(OBJECT(dev), TYPE_PCIE_EP_CTRL)) {
+                create_pcie_ep_ctrl_dtb(vms, dev);
+            }
         }
     }
 
@@ -4183,6 +4239,7 @@ static void virt_machine_class_init(ObjectClass *oc, const void *data)
 #ifdef CONFIG_TPM
     machine_class_allow_dynamic_sysbus_dev(mc, TYPE_TPM_TIS_SYSBUS);
 #endif
+    machine_class_allow_dynamic_sysbus_dev(mc, TYPE_PCIE_EP_CTRL);
     mc->block_default_type = IF_VIRTIO;
     mc->no_cdrom = 1;
     mc->pci_allow_0_address = true;
diff --git a/hw/core/sysbus-fdt.c b/hw/core/sysbus-fdt.c
index 12238570b5..d59defa45e 100644
--- a/hw/core/sysbus-fdt.c
+++ b/hw/core/sysbus-fdt.c
@@ -37,6 +37,7 @@
 #include "hw/uefi/var-service-api.h"
 #include "hw/arm/fdt.h"
 #include "hw/watchdog/sbsa_gwdt.h"
+#include "hw/misc/pcie-ep-ctrl.h"
 
 /*
  * internal struct that contains the information to create dynamic
@@ -142,6 +143,7 @@ static const BindingEntry bindings[] = {
     TYPE_BINDING(TYPE_RAMFB_DEVICE, no_fdt_node),
     TYPE_BINDING(TYPE_UEFI_VARS_SYSBUS, add_uefi_vars_node),
     TYPE_BINDING(TYPE_WDT_SBSA, no_fdt_node),
+    TYPE_BINDING(TYPE_PCIE_EP_CTRL, no_fdt_node),
     TYPE_BINDING("", NULL), /* last element */
 };
 

-- 
2.53.0

