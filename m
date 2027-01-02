From: Hugo Sales <hugo@hsal.es>
Date: Sat, 02 Jan 2027 15:53:48 +0000
Subject: [PATCH v2] PCI: pciehp: Don't add devices while the port is being
 suspended
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-pciehp-no-hotadd-in-suspend-v2-1-33be6b7d35c5@hsal.es>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ6CMBAAv2J6do1bhRpP/sNwKHRr15iWdIFoC
 H+34Ac8TjKZmZVQZhJ13c0q08TCKRbQ+53qgo0PAnaFlT7qGvUJoe+YQg8xQUiDdQ44gozSU3R
 g6tYbXVtn/VmVQp/J83ur35sfy9g+qRvW5GoEliHlz7afcPX+O00ICB6N0Yi2ulTVLYh9HcqqW
 ZblC+XA+pjWAAAA
X-Change-ID: 20261231-pciehp-no-hotadd-in-suspend-76bf726adaf4
To: Bjorn Helgaas <bhelgaas@google.com>, Lukas Wunner <lukas@wunner.de>
Cc: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Mika Westerberg <westeri@kernel.org>, 
 Mario Limonciello <superm1@kernel.org>, Marco Sousa <marcomsousa@gmail.com>, 
 linux-pci@vger.kernel.org, linux-pm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Hugo Sales <hugo@hsal.es>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=10460; i=hugo@hsal.es;
 h=from:subject:message-id; bh=64kcE/VvHUhdvT+OhZQNCyJ4Je1YTpwxTCNrwvuNm3M=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsi1lu1POzNvcJLP+plp7j/f1C7X6nHs6amQjPh/4p
 b714aQdAUs7SlkYxLgYZMUUWXRveDKwTJw8M6fo+RKYOaxMIEMYuDgFYCL25xj+cHl+enb76pS0
 feavp9yyD+y+H278ctqu3eZxKbn7VxRn2TMyPEoL2H7txzeWLrG9NnJv3mT0vJR+wJd3r9/jkbB
 DXpwIPwAwvE0S
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a card shows up while the system is going to sleep, pciehp can add it
below a port that is already being suspended. The PM core doesn't suspend
the new device, so nothing saves its config space. If the port goes to
D3cold, the device's BARs are zero after resume and its driver fails to
probe

This happens on an ASUS ROG Flow X13, where the internal GPU and an
external one share a slot. When the external one is unplugged, the
firmware connects the internal one again:

  pcieport 0000:00:01.1: pciehp: Slot(0): Card present
  pcieport 0000:00:01.1: pciehp: Slot(0): Link Up
  pci 0000:01:00.0: PM: parent 0000:00:01.1 should not be sleeping

pciehp_suspend() disables the hotplug interrupt, but that's too late. By
then, pciehp may have found the card when pci_pm_suspend() resumed the
port, or may have been adding it since before the port's ->prepare()

Add ->prepare() and ->complete() callbacks for port services. In
->prepare(), pciehp stops adding devices and waits for one that is
already being added. In ->complete(), which also runs if the transition
is aborted, it checks the slot again

The PM core holds the port's device_lock during ->prepare(). Error
recovery can wait for that lock while it blocks the device from being
added, so abort the transition after 20 seconds instead of waiting
forever

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
Documentation/driver-api/pm/devices.rst makes drivers responsible for not
adding children after ->prepare(), so I did this in pciehp and not in the
PM core

Marco Sousa tested v1 on an ASUS Zenbook S 16 with a Thunderbolt dock,
where it prevents a hang in s2idle. This version is different enough that
I didn't carry over the Tested-by:
https://lore.kernel.org/all/CAHRsBfbgfPMpKtX9zzu6oarFhQAPg2EfasqjRiMJO83+5xkCqQ@mail.gmail.com/

Testing on the Flow X13, with v2 on 7.4, I unplugged the external GPU seven
times around suspend, and the GPU worked afterwards every time. In four of
them pciehp would have added a card mid-transition, and ignored it instead

In two of those four, the internal GPU was added within 4 seconds of
resuming. In one of them the NVIDIA driver's first probe failed, but it
worked after reloading the driver. In the other two, the internal GPU
stayed away until I wrote to asus-armoury's egpu_enable. It sometimes stays
away after an unplug without a suspend too, so I don't think this patch
causes that

Also tested in a VM with pm_test, on suspend, aborted suspend and
hibernation. Without the patch, the card is added mid-transition. With it,
the card is added afterwards. If error recovery blocks adding the card,
suspend is aborted after 20 seconds and the card works
---
Changes in v2:
- Keep a single flag, drop missed_hotadd and prepare_tries (Lukas)
- Check the slot again only in ->complete(), leave pciehp_resume() as is
- Wait once for 20 seconds instead of retrying with -EAGAIN. If error
  recovery is waiting for the port's device_lock, suspend is now aborted,
  where v1 let go of the lock between tries
- A slot turned off through sysfs now comes back on after an aborted
  suspend, as it already does after a completed one
- Explain why pciehp_suspend() is too late
- Link to v1: https://patch.msgid.link/20261231-pciehp-no-hotadd-in-suspend-v1-1-f177211a5855@hsal.es
---
 drivers/pci/hotplug/pciehp.h      |  3 +++
 drivers/pci/hotplug/pciehp_core.c | 50 +++++++++++++++++++++++++++++++++++++++
 drivers/pci/hotplug/pciehp_ctrl.c | 14 +++++++++++
 drivers/pci/pcie/portdrv.c        | 24 +++++++++++++++++++
 drivers/pci/pcie/portdrv.h        |  2 ++
 5 files changed, 93 insertions(+)

diff --git a/drivers/pci/hotplug/pciehp.h b/drivers/pci/hotplug/pciehp.h
index debc79b0adfb2..16c8e959fafca 100644
--- a/drivers/pci/hotplug/pciehp.h
+++ b/drivers/pci/hotplug/pciehp.h
@@ -72,6 +72,8 @@ extern int pciehp_poll_time;
  * @state: current state machine position
  * @state_lock: protects reads and writes of @state;
  *	protects scheduling, execution and cancellation of @button_work
+ * @no_hotadd: whether to ignore new cards because the system is suspending;
+ *	protected by @state_lock
  * @button_work: work item to turn the slot on or off after 5 seconds
  *	in response to an Attention Button press
  * @hotplug_slot: structure registered with the PCI hotplug core
@@ -108,6 +110,7 @@ struct controller {
 
 	u8 state;				/* state machine */
 	struct mutex state_lock;
+	bool no_hotadd;
 	struct delayed_work button_work;
 
 	struct hotplug_slot hotplug_slot;	/* hotplug core interface */
diff --git a/drivers/pci/hotplug/pciehp_core.c b/drivers/pci/hotplug/pciehp_core.c
index a25fbd9954247..2a5aa3ef91f35 100644
--- a/drivers/pci/hotplug/pciehp_core.c
+++ b/drivers/pci/hotplug/pciehp_core.c
@@ -272,6 +272,54 @@ static void pciehp_disable_interrupt(struct pcie_device *dev)
 }
 
 #ifdef CONFIG_PM_SLEEP
+static int pciehp_complete(struct pcie_device *dev)
+{
+	struct controller *ctrl = get_service_data(dev);
+
+	mutex_lock(&ctrl->state_lock);
+	ctrl->no_hotadd = false;
+
+	/* Have the IRQ thread check for a card that it ignored */
+	if (ctrl->state == OFF_STATE)
+		pciehp_request(ctrl, PCI_EXP_SLTSTA_PDC);
+
+	mutex_unlock(&ctrl->state_lock);
+
+	return 0;
+}
+
+/*
+ * The PM core doesn't suspend devices added below the port after ->prepare().
+ * Ignore cards that show up from now on, and if one is already being added,
+ * wait until that's done
+ */
+static int pciehp_prepare(struct pcie_device *dev)
+{
+	struct controller *ctrl = get_service_data(dev);
+
+	mutex_lock(&ctrl->state_lock);
+	ctrl->no_hotadd = true;
+	mutex_unlock(&ctrl->state_lock);
+
+	/*
+	 * Don't wait forever, error recovery can block adding the card while it
+	 * waits for the port's device_lock, which the PM core holds here
+	 */
+	if (wait_event_timeout(ctrl->requester,
+			       READ_ONCE(ctrl->state) != POWERON_STATE,
+			       20 * HZ)) {
+		return 0;
+	}
+
+	ctrl_warn(ctrl, "Slot(%s): Card is still being added, aborting suspend\n",
+		  slot_name(ctrl));
+
+	/* The PM core only calls ->complete() if ->prepare() succeeds */
+	pciehp_complete(dev);
+
+	return -EBUSY;
+}
+
 static int pciehp_suspend(struct pcie_device *dev)
 {
 	/*
@@ -360,9 +408,11 @@ static struct pcie_port_service_driver hpdriver_portdrv = {
 
 #ifdef	CONFIG_PM
 #ifdef	CONFIG_PM_SLEEP
+	.prepare	= pciehp_prepare,
 	.suspend	= pciehp_suspend,
 	.resume_noirq	= pciehp_resume_noirq,
 	.resume		= pciehp_resume,
+	.complete	= pciehp_complete,
 #endif
 	.runtime_suspend = pciehp_runtime_suspend,
 	.runtime_resume	= pciehp_runtime_resume,
diff --git a/drivers/pci/hotplug/pciehp_ctrl.c b/drivers/pci/hotplug/pciehp_ctrl.c
index 7805f697a02ce..9d0f9f921fddd 100644
--- a/drivers/pci/hotplug/pciehp_ctrl.c
+++ b/drivers/pci/hotplug/pciehp_ctrl.c
@@ -286,6 +286,20 @@ void pciehp_handle_presence_or_link_change(struct controller *ctrl, u32 events)
 		return;
 	}
 
+	/* pciehp_complete() checks the slot again */
+	if (ctrl->no_hotadd) {
+		ctrl_dbg(ctrl, "Slot(%s): Ignoring card until resume\n",
+			 slot_name(ctrl));
+		if (ctrl->state == BLINKINGON_STATE) {
+			ctrl->state = OFF_STATE;
+			cancel_delayed_work(&ctrl->button_work);
+			pciehp_set_indicators(ctrl, PCI_EXP_SLTCTL_PWR_IND_OFF,
+					      INDICATOR_NOOP);
+		}
+		mutex_unlock(&ctrl->state_lock);
+		return;
+	}
+
 	switch (ctrl->state) {
 	case BLINKINGON_STATE:
 		cancel_delayed_work(&ctrl->button_work);
diff --git a/drivers/pci/pcie/portdrv.c b/drivers/pci/pcie/portdrv.c
index f1beb440a3dce..5c82615fc44ee 100644
--- a/drivers/pci/pcie/portdrv.c
+++ b/drivers/pci/pcie/portdrv.c
@@ -393,6 +393,17 @@ static int pcie_port_device_iter(struct device *dev, void *data)
 }
 
 #ifdef CONFIG_PM
+/**
+ * pcie_port_device_prepare - prepare port services for a system PM transition
+ * @dev: PCI Express port to handle
+ */
+static int pcie_port_device_prepare(struct device *dev)
+{
+	size_t off = offsetof(struct pcie_port_service_driver, prepare);
+
+	return device_for_each_child(dev, &off, pcie_port_device_iter);
+}
+
 /**
  * pcie_port_device_suspend - suspend port services associated with a PCIe port
  * @dev: PCI Express port to handle
@@ -419,6 +430,17 @@ static int pcie_port_device_resume(struct device *dev)
 	return device_for_each_child(dev, &off, pcie_port_device_iter);
 }
 
+/**
+ * pcie_port_device_complete - end a system PM transition for port services
+ * @dev: PCI Express port to handle
+ */
+static void pcie_port_device_complete(struct device *dev)
+{
+	size_t off = offsetof(struct pcie_port_service_driver, complete);
+
+	device_for_each_child(dev, &off, pcie_port_device_iter);
+}
+
 /**
  * pcie_port_device_runtime_suspend - runtime suspend port services
  * @dev: PCI Express port to handle
@@ -649,6 +671,7 @@ static int pcie_port_runtime_idle(struct device *dev)
 }
 
 static const struct dev_pm_ops pcie_portdrv_pm_ops = {
+	.prepare	= pcie_port_device_prepare,
 	.suspend	= pcie_port_device_suspend,
 	.resume_noirq	= pcie_port_device_resume_noirq,
 	.resume		= pcie_port_device_resume,
@@ -657,6 +680,7 @@ static const struct dev_pm_ops pcie_portdrv_pm_ops = {
 	.poweroff	= pcie_port_device_suspend,
 	.restore_noirq	= pcie_port_device_resume_noirq,
 	.restore	= pcie_port_device_resume,
+	.complete	= pcie_port_device_complete,
 	.runtime_suspend = pcie_port_runtime_suspend,
 	.runtime_resume	= pcie_port_device_runtime_resume,
 	.runtime_idle	= pcie_port_runtime_idle,
diff --git a/drivers/pci/pcie/portdrv.h b/drivers/pci/pcie/portdrv.h
index e1b6a8af6f712..47e657dbab8ae 100644
--- a/drivers/pci/pcie/portdrv.h
+++ b/drivers/pci/pcie/portdrv.h
@@ -77,9 +77,11 @@ struct pcie_port_service_driver {
 	const char *name;
 	int (*probe)(struct pcie_device *dev);
 	void (*remove)(struct pcie_device *dev);
+	int (*prepare)(struct pcie_device *dev);
 	int (*suspend)(struct pcie_device *dev);
 	int (*resume_noirq)(struct pcie_device *dev);
 	int (*resume)(struct pcie_device *dev);
+	int (*complete)(struct pcie_device *dev);
 	int (*runtime_suspend)(struct pcie_device *dev);
 	int (*runtime_resume)(struct pcie_device *dev);
 

---
base-commit: 82b2a2eebcde98efd5791b269cb9b037b57da4f9
change-id: 20261231-pciehp-no-hotadd-in-suspend-76bf726adaf4

Best regards,
--  
Hugo Sales <hugo@hsal.es>

