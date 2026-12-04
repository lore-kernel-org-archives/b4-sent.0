From: Manivannan Sadhasivam <mani@kernel.org>
Date: Fri, 04 Dec 2026 18:32:17 +0530
Subject: [PATCH v2 2/5] hw/pci: Add PCIe Endpoint Function device
 (pcie-ep-generic)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-pcie-ep-emulation-v2-2-ce3b3a393e7f@kernel.org>
References: <20261204-pcie-ep-emulation-v2-0-ce3b3a393e7f@kernel.org>
In-Reply-To: <20261204-pcie-ep-emulation-v2-0-ce3b3a393e7f@kernel.org>
To: qemu-devel@nongnu.org
Cc: Pierrick Bouvier <pierrick.bouvier@oss.qualcomm.com>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Paolo Bonzini <pbonzini@redhat.com>, "Michael S. Tsirkin" <mst@redhat.com>, 
 Peter Maydell <peter.maydell@linaro.org>, qemu-arm@nongnu.org, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=13084; i=mani@kernel.org;
 h=from:subject:message-id; bh=xoStmOb6BZtTzAiAE3cGicJ8cGY/DYzNlKylKypvIBk=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrErngccQdNjAgqqbJwuqq5vPRWa0bWEnhDHO12
 tyn7G2oLZOJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaxK54AAKCRBVnxHm/pHO
 9WCFB/9GvafyXgPUNILfTbEQdpj7Q9XhIGVtqOHjg3RrivZsK7eaqmSxUa4E6LTeZNysqkD6bAY
 iwbxGIruQmSWYk8D+I+gTWobusva4qHxj1MQ51puKkT9TcwIy6GaDaRDx+8lr3cP5HpTQ4dxPLL
 vGDNU1zGOM0c+nW7PEI54MLm8B+4LfHlw3kLzQG3/uXj8IFhEpZf2yW1Ljxgeqcxfqg+kf7k1Cg
 BpRIO88N9u9cyk92v++1okAjwRaYc2NtftbS9I2Ay5516vv1EjTY9HvYSM32oP2Jx70vCR2K0Z3
 aY6CP7fMCG25eGszQcbmujupKoeVwdJdfqFLNf23B7+Z66t1
X-Developer-Key: i=mani@kernel.org; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for mani@kernel.org/default with auth_id=787
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>

Add the PCIe Endpoint Function device driven by the pcie-ep-ctrl
Endpoint Controller.

The device is created programmatically by the controller and hotplugged
onto a PCIe Root Port when the Link comes up. It is not instantiable
with -device.

Its PCI identity, BAR layout and interrupt capabilities all come from
the controller, which programs them from the register writes issued by
the pci-ep-generic Linux EPC driver.

Each enabled BAR is a memory region alias onto guest RAM at the address
the controller was given. This way, the Endpoint Function and the host
share the same backing memory without any copying.

Interrupts raised by the controller are delivered to the host through
msi_notify(), msix_notify() or a legacy INTx toggle.

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
 MAINTAINERS                      |   2 +
 hw/pci/Kconfig                   |   4 +
 hw/pci/meson.build               |   1 +
 hw/pci/pcie-ep-generic.c         | 236 +++++++++++++++++++++++++++++++++++++++
 include/hw/pci/pcie-ep-generic.h |  64 +++++++++++
 5 files changed, 307 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 87921e7dba..106319f72d 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -2319,6 +2319,8 @@ PCIe Endpoint Emulation
 M: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
 S: Maintained
 F: docs/system/devices/pcie-ep.rst
+F: hw/pci/pcie-ep-generic.c
+F: include/hw/pci/pcie-ep-generic.h
 
 ARM PCI Hotplug
 M: Gustavo Romero <gromero@redhat.com>
diff --git a/hw/pci/Kconfig b/hw/pci/Kconfig
index fe70902cd8..c5719ec937 100644
--- a/hw/pci/Kconfig
+++ b/hw/pci/Kconfig
@@ -11,6 +11,10 @@ config PCI_DEVICES
 config PCIE_DEVICES
     bool
 
+config PCIE_EP_GENERIC
+    bool
+    select PCI_EXPRESS
+
 config MSI_NONBROKEN
     # selected by interrupt controllers that do not support MSI,
     # or support it and have a good implementation. See commit
diff --git a/hw/pci/meson.build b/hw/pci/meson.build
index 984c7327e5..c6b9f2e2a2 100644
--- a/hw/pci/meson.build
+++ b/hw/pci/meson.build
@@ -19,6 +19,7 @@ endif
 pci_ss.add(files('pcie.c', 'pcie_aer.c'))
 pci_ss.add(files('pcie_doe.c'))
 system_ss.add(when: 'CONFIG_PCI_EXPRESS', if_true: files('pcie_port.c', 'pcie_host.c'))
+system_ss.add(when: 'CONFIG_PCIE_EP_GENERIC', if_true: files('pcie-ep-generic.c'))
 system_ss.add_all(when: 'CONFIG_PCI', if_true: pci_ss)
 
 stub_ss.add(files('pci-stub.c'))
diff --git a/hw/pci/pcie-ep-generic.c b/hw/pci/pcie-ep-generic.c
new file mode 100644
index 0000000000..cc7afb0a88
--- /dev/null
+++ b/hw/pci/pcie-ep-generic.c
@@ -0,0 +1,236 @@
+/*
+ * SPDX-License-Identifier: GPL-2.0-or-later
+ *
+ * PCIe Endpoint Function device (pcie-ep-generic).
+ *
+ * Created programmatically by pcie-ep-ctrl and hotplugged onto a PCIe Root
+ * Port when the EP driver brings the Link up. Its PCI identity, BAR layout
+ * and interrupt capabilities come from a PCIeEPConfig handed over
+ * before realize. Because it is realised after machine initialisation,
+ * dev->hotplugged is true and pcie_cap_slot_plug_cb() fires the PDC interrupt
+ * so pciehp on the RC guest enumerates it.
+ *
+ * Each BAR aliases normal guest RAM at the address the Endpoint Controller
+ * programmed (the Function's dma_alloc_coherent buffer), so the RC host and
+ * the Endpoint Function share one address space with no copying. The BAR is
+ * a small container holding a low-priority RAM alias, so a capability that
+ * owns part of a BAR can overlay its own subregions on top.
+ */
+
+#include "qemu/osdep.h"
+#include "qapi/error.h"
+#include "qemu/log.h"
+#include "hw/pci/pci.h"
+#include "hw/pci/pci_device.h"
+#include "hw/pci/pcie.h"
+#include "hw/pci/msi.h"
+#include "hw/pci/pcie-ep-generic.h"
+#include "system/address-spaces.h"
+#include "migration/vmstate.h"
+
+/* PCIe / MSI capability offsets in the Endpoint's Configuration Space. */
+#define EP_PCIE_CAP_OFFSET  0x80
+#define EP_MSI_CAP_OFFSET   0x60
+
+OBJECT_DECLARE_SIMPLE_TYPE(PCIeEPState, PCIE_EP_ENDPOINT)
+
+struct PCIeEPState {
+    PCIDevice parent_obj;
+
+    PCIeEPConfig cfg;
+
+    MemoryRegion bar_mr[PCI_STD_NUM_BARS];
+    MemoryRegion bar_alias[PCI_STD_NUM_BARS];
+};
+
+void pcie_ep_endpoint_set_config(DeviceState *dev,
+                                 const PCIeEPConfig *cfg)
+{
+    PCIeEPState *ep = PCIE_EP_ENDPOINT(dev);
+
+    ep->cfg = *cfg;
+}
+
+void pcie_ep_endpoint_raise_irq(DeviceState *dev, uint32_t irq_type,
+                                uint32_t irq_num)
+{
+    PCIDevice *pdev = PCI_DEVICE(dev);
+    unsigned nr_vectors;
+    unsigned vector;
+
+    /* The Endpoint framework numbers interrupts from 1 */
+    if (!irq_num) {
+        qemu_log_mask(LOG_GUEST_ERROR,
+                      "pcie-ep-generic: IRQ number 0 is not valid\n");
+        return;
+    }
+    vector = irq_num - 1;
+
+    switch (irq_type) {
+    case PCIE_EP_IRQ_INTX:
+        pci_set_irq(pdev, 1);
+        pci_set_irq(pdev, 0);
+        break;
+    case PCIE_EP_IRQ_MSI:
+        if (!msi_enabled(pdev)) {
+            break;
+        }
+        nr_vectors = msi_nr_vectors_allocated(pdev);
+        if (vector >= nr_vectors) {
+            qemu_log_mask(LOG_GUEST_ERROR,
+                          "pcie-ep-generic: MSI %u is beyond the %u vectors "
+                          "the RC enabled\n", irq_num, nr_vectors);
+            break;
+        }
+        msi_notify(pdev, vector);
+        break;
+    case PCIE_EP_IRQ_MSIX:
+        qemu_log_mask(LOG_UNIMP, "pcie-ep-generic: MSI-X is not implemented\n");
+        break;
+    default:
+        qemu_log_mask(LOG_GUEST_ERROR,
+                      "pcie-ep-generic: unknown IRQ type %u\n", irq_type);
+        break;
+    }
+}
+
+void pcie_ep_endpoint_get_msi_state(DeviceState *dev, PCIeEPMsiState *out)
+{
+    PCIDevice *pdev = PCI_DEVICE(dev);
+
+    memset(out, 0, sizeof(*out));
+
+    if (msi_enabled(pdev) && pdev->msi_cap) {
+        uint16_t ctl = pci_get_word(pdev->config + pdev->msi_cap +
+                                    PCI_MSI_FLAGS);
+        uint8_t mme = (ctl & PCI_MSI_FLAGS_QSIZE) >> 4;
+        MSIMessage m = msi_get_message(pdev, 0);
+
+        out->msi_vectors = 1u << mme;
+        out->msi_addr_lo = (uint32_t)m.address;
+        out->msi_addr_hi = (uint32_t)(m.address >> 32);
+        out->msi_data = m.data;
+    }
+}
+
+static void pcie_ep_endpoint_realize(PCIDevice *pdev, Error **errp)
+{
+    PCIeEPState *ep = PCIE_EP_ENDPOINT(pdev);
+    PCIeEPConfig *cfg = &ep->cfg;
+    int i;
+
+    /* Apply PCI identity from the staged Header. */
+    pci_config_set_vendor_id(pdev->config, cfg->vendor_id);
+    pci_config_set_device_id(pdev->config, cfg->device_id);
+    pci_config_set_revision(pdev->config, cfg->rev_id);
+    pci_config_set_class(pdev->config, (uint16_t)(cfg->base_class << 8) |
+                                                   cfg->sub_class);
+    pci_config_set_prog_interface(pdev->config, cfg->progif);
+    pci_set_word(pdev->config + PCI_SUBSYSTEM_VENDOR_ID, cfg->subsys_vendor_id);
+    pci_set_word(pdev->config + PCI_SUBSYSTEM_ID, cfg->subsys_id);
+    pci_config_set_interrupt_pin(pdev->config,
+                                 cfg->interrupt_pin ? cfg->interrupt_pin : 1);
+
+    if (pcie_endpoint_cap_init(pdev, EP_PCIE_CAP_OFFSET) < 0) {
+        error_setg(errp, "pcie-ep-generic: failed to init PCIe capability");
+        return;
+    }
+
+    if (cfg->num_msi > 0) {
+        if (msi_init(pdev, EP_MSI_CAP_OFFSET, cfg->num_msi,
+                     true, false, errp) < 0) {
+            goto err_pcie_cap;
+        }
+    }
+
+    /*
+     * BARs alias guest RAM at the controller-programmed address. The alias
+     * goes into a container at low priority, leaving room for a capability
+     * that owns part of a BAR to overlay its own subregions.
+     */
+    for (i = 0; i < PCI_STD_NUM_BARS; i++) {
+        char name[32];
+
+        if (!cfg->bar[i].enabled || cfg->bar[i].size == 0) {
+            continue;
+        }
+
+        snprintf(name, sizeof(name), "pcie-ep-bar%d", i);
+        memory_region_init(&ep->bar_mr[i], OBJECT(ep), name, cfg->bar[i].size);
+
+        snprintf(name, sizeof(name), "pcie-ep-bar%d-ram", i);
+        memory_region_init_alias(&ep->bar_alias[i], OBJECT(ep), name,
+                                 get_system_memory(), cfg->bar[i].phys,
+                                 cfg->bar[i].size);
+        memory_region_add_subregion_overlap(&ep->bar_mr[i], 0,
+                                            &ep->bar_alias[i], -1);
+
+        pci_register_bar(pdev, i,
+                         cfg->bar[i].flags & (PCI_BASE_ADDRESS_MEM_TYPE_64  |
+                                              PCI_BASE_ADDRESS_MEM_PREFETCH |
+                                              PCI_BASE_ADDRESS_SPACE),
+                         &ep->bar_mr[i]);
+    }
+
+    return;
+
+    /*
+     * QEMU does not call ->exit on realize failure, so undo the capabilities
+     * here. BAR regions are owned by this object and freed on finalise.
+     */
+err_pcie_cap:
+    pcie_cap_exit(pdev);
+}
+
+static void pcie_ep_endpoint_exit(PCIDevice *pdev)
+{
+    msi_uninit(pdev);
+    pcie_cap_exit(pdev);
+}
+
+/*
+ * The Endpoint is created programmatically at runtime and mirrors live EP
+ * state, so it is not migratable.
+ */
+static const VMStateDescription vmstate_pcie_ep_endpoint = {
+    .name = "pcie-ep-generic",
+    .unmigratable = 1,
+};
+
+static void pcie_ep_endpoint_class_init(ObjectClass *oc, const void *data)
+{
+    DeviceClass *dc = DEVICE_CLASS(oc);
+    PCIDeviceClass *k = PCI_DEVICE_CLASS(oc);
+
+    k->realize = pcie_ep_endpoint_realize;
+    k->exit = pcie_ep_endpoint_exit;
+    /* Placeholder identity, overwritten in realize() from staged config */
+    k->vendor_id = PCI_VENDOR_ID_REDHAT;
+    k->device_id = 0x0001;
+    k->class_id = PCI_CLASS_OTHERS;
+
+    dc->desc = "PCIe Endpoint Function (dynamically configured)";
+    dc->vmsd = &vmstate_pcie_ep_endpoint;
+    /*
+     * Created programmatically by pcie-ep-ctrl at link-up, not via -device:
+     * its PCI identity and BAR layout are only known at runtime.
+     */
+    dc->user_creatable = false;
+}
+
+static const TypeInfo pcie_ep_endpoint_info = {
+    .name = TYPE_PCIE_EP_ENDPOINT,
+    .parent = TYPE_PCI_DEVICE,
+    .instance_size = sizeof(PCIeEPState),
+    .class_init = pcie_ep_endpoint_class_init,
+    .interfaces = (const InterfaceInfo[]) {
+        { INTERFACE_PCIE_DEVICE },
+        { }
+    },
+};
+
+static void pcie_ep_generic_register_types(void)
+{
+    type_register_static(&pcie_ep_endpoint_info);
+}
+type_init(pcie_ep_generic_register_types)
diff --git a/include/hw/pci/pcie-ep-generic.h b/include/hw/pci/pcie-ep-generic.h
new file mode 100644
index 0000000000..8c81d70b5a
--- /dev/null
+++ b/include/hw/pci/pcie-ep-generic.h
@@ -0,0 +1,64 @@
+/*
+ * SPDX-License-Identifier: GPL-2.0-or-later
+ *
+ * PCIe Endpoint Function device definitions.
+ */
+
+#ifndef HW_PCI_PCIE_EP_GENERIC_H
+#define HW_PCI_PCIE_EP_GENERIC_H
+
+#include "hw/pci/pci.h"
+#include "hw/core/qdev.h"
+
+#define TYPE_PCIE_EP_ENDPOINT "pcie-ep-generic"
+
+/*
+ * IRQ type codes written by the EP driver to the controller's IRQ_TYPE
+ * register. They match PCI_IRQ_INTX / _MSI / _MSIX in include/linux/pci.h.
+ */
+#define PCIE_EP_IRQ_INTX    1
+#define PCIE_EP_IRQ_MSI     2
+#define PCIE_EP_IRQ_MSIX    4
+
+typedef struct PCIeEPBarConfig {
+    bool enabled;
+    uint64_t phys; /* guest-RAM address the BAR aliases */
+    uint64_t size;
+    uint32_t flags; /* PCI_BASE_ADDRESS_* flags */
+} PCIeEPBarConfig;
+
+typedef struct PCIeEPConfig {
+    uint16_t vendor_id;
+    uint16_t device_id;
+    uint16_t subsys_vendor_id;
+    uint16_t subsys_id;
+    uint8_t base_class;
+    uint8_t sub_class;
+    uint8_t progif;
+    uint8_t rev_id;
+    uint8_t interrupt_pin;
+
+    PCIeEPBarConfig bar[PCI_STD_NUM_BARS];
+
+    uint8_t num_msi;
+} PCIeEPConfig;
+
+typedef struct PCIeEPMsiState {
+    uint32_t msi_vectors;    /* 0 if MSI not enabled by the RC */
+    uint32_t msi_addr_lo;
+    uint32_t msi_addr_hi;
+    uint32_t msi_data;
+} PCIeEPMsiState;
+
+/* Set the Endpoint config configured by the EP guest */
+void pcie_ep_endpoint_set_config(DeviceState *dev,
+                                 const PCIeEPConfig *cfg);
+
+/* Deliver an interrupt (type = PCIE_EP_IRQ_*) from the Function to the RC */
+void pcie_ep_endpoint_raise_irq(DeviceState *dev, uint32_t irq_type,
+                                uint32_t irq_num);
+
+/* Read the live MSI negotiation state for the readback registers */
+void pcie_ep_endpoint_get_msi_state(DeviceState *dev, PCIeEPMsiState *out);
+
+#endif /* HW_PCI_PCIE_EP_GENERIC_H */

-- 
2.53.0

