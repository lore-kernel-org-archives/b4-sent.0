From: Hugo Sales <hugo@hsal.es>
Date: Thu, 31 Dec 2026 21:18:51 +0000
Subject: [PATCH] PCI: pciehp: Don't add devices while the port is being
 suspended
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-pciehp-no-hotadd-in-suspend-v1-1-f177211a5855@hsal.es>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQrCMAwA0F8ZORuwVTrwV8RD16Q2HtrSbEMY+
 /d1enyXt4FyE1Z4DBs0XkWl5A5zGSAkn9+MQt1gr9YZezNYg3CqmAumMnsilIy6aOVMOLopjtZ
 58vEOfaiNo3x/+/P1ty7Th8N8lrDvB3LDG+9/AAAA
X-Change-ID: 20261231-pciehp-no-hotadd-in-suspend-76bf726adaf4
To: Bjorn Helgaas <bhelgaas@google.com>, Lukas Wunner <lukas@wunner.de>
Cc: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Mika Westerberg <westeri@kernel.org>, 
 Mario Limonciello <superm1@kernel.org>, Marco Sousa <marcomsousa@gmail.com>, 
 linux-pci@vger.kernel.org, linux-pm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Hugo Sales <hugo@hsal.es>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=11300; i=hugo@hsal.es;
 h=from:subject:message-id; bh=yil0fAqMdQQxdNvfjElDUDpsPKNYASQuXbQDWKI7VKA=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYss2O7Uqdue5hTF2G9N1pz96JCP1YZsg+e9FZJTPDN
 9fk5hWUuFR0lLIwiHExyIopsuje8GRgmTh5Zk7R8yUwc1iZQIYwcHEKwEQ0tjEy7Hy7flnLpLk3
 7ZLVbjH/0Uld7GQdJsb7eel5TTsz3o1J5owMTYfPilw7v/8W17VA+YdV2a9nvrmz76vyE74CifQ
 fk17HMQAAhsBLsA==
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a card shows up while the system is going to sleep, pciehp can add it
below a port that is already being suspended. Nothing saves the new
device's config space, so if the port goes to D3cold, its BARs are zero
after resume and its driver fails to probe

This happens on an ASUS ROG Flow X13, where the internal GPU and an
external one share a slot. When the external one is unplugged, the
firmware connects the internal one again:

  pcieport 0000:00:01.1: pciehp: Slot(0): Card present
  pcieport 0000:00:01.1: pciehp: Slot(0): Link Up
  pci 0000:01:00.0: PM: parent 0000:00:01.1 should not be sleeping

Add ->prepare() and ->complete() callbacks for port services. In
->prepare(), pciehp stops adding devices and waits for one that is
already being added. It adds an ignored card on resume, or in
->complete() if the transition was aborted before the port suspended

The PM core holds the port's device_lock during ->prepare(). Error
recovery can wait for that lock while it blocks the device from being
added, so return -EAGAIN after 5 seconds to have the PM core drop the
lock and try again. Abort the transition after 20 seconds

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
Documentation/driver-api/pm/devices.rst makes drivers responsible for not
adding children after ->prepare(), so I did this in pciehp and not in the
PM core

Marco Sousa reported the same "should not be sleeping" message on an ASUS
Zenbook S 16 with a Thunderbolt dock, where s2idle then hangs. I don't
have one, so I don't know if this fixes it:
https://lore.kernel.org/all/CAHRsBfbYF3wocif+a0FRyBBkhcL+FtKF2qm=ne0jgLCzL8cH9w@mail.gmail.com/

Tested in a VM with pm_test, on suspend, aborted suspend and hibernation.
Without the patch, the card is added mid-transition. With it, the card is
added afterwards

On the Flow X13, I ran an earlier, unposted version on 7.4 through 6
unplugs around sleep and 10 while awake. There was no hang, and the
internal GPU came back and worked after all 16
---
 drivers/pci/hotplug/pciehp.h      |  8 ++++
 drivers/pci/hotplug/pciehp_core.c | 84 ++++++++++++++++++++++++++++++++++++++-
 drivers/pci/hotplug/pciehp_ctrl.c | 20 ++++++++++
 drivers/pci/pcie/portdrv.c        | 24 +++++++++++
 drivers/pci/pcie/portdrv.h        |  2 +
 5 files changed, 136 insertions(+), 2 deletions(-)

diff --git a/drivers/pci/hotplug/pciehp.h b/drivers/pci/hotplug/pciehp.h
index debc79b0adfb2..e4410d0d1c65d 100644
--- a/drivers/pci/hotplug/pciehp.h
+++ b/drivers/pci/hotplug/pciehp.h
@@ -72,6 +72,11 @@ extern int pciehp_poll_time;
  * @state: current state machine position
  * @state_lock: protects reads and writes of @state;
  *	protects scheduling, execution and cancellation of @button_work
+ * @no_hotadd: whether to ignore new cards until the system has resumed;
+ *	protected by @state_lock
+ * @missed_hotadd: whether a card was ignored because of @no_hotadd;
+ *	protected by @state_lock
+ * @prepare_tries: how many times in a row pciehp_prepare() timed out
  * @button_work: work item to turn the slot on or off after 5 seconds
  *	in response to an Attention Button press
  * @hotplug_slot: structure registered with the PCI hotplug core
@@ -108,6 +113,9 @@ struct controller {
 
 	u8 state;				/* state machine */
 	struct mutex state_lock;
+	bool no_hotadd;
+	bool missed_hotadd;
+	unsigned int prepare_tries;
 	struct delayed_work button_work;
 
 	struct hotplug_slot hotplug_slot;	/* hotplug core interface */
diff --git a/drivers/pci/hotplug/pciehp_core.c b/drivers/pci/hotplug/pciehp_core.c
index a25fbd9954247..3eb3794b749c0 100644
--- a/drivers/pci/hotplug/pciehp_core.c
+++ b/drivers/pci/hotplug/pciehp_core.c
@@ -315,7 +315,7 @@ static int pciehp_resume_noirq(struct pcie_device *dev)
 }
 #endif
 
-static int pciehp_resume(struct pcie_device *dev)
+static void pciehp_enable_and_check(struct pcie_device *dev)
 {
 	struct controller *ctrl = get_service_data(dev);
 
@@ -323,10 +323,86 @@ static int pciehp_resume(struct pcie_device *dev)
 		pcie_enable_interrupt(ctrl);
 
 	pciehp_check_presence(ctrl);
+}
+
+#ifdef CONFIG_PM_SLEEP
+static int pciehp_resume(struct pcie_device *dev)
+{
+	struct controller *ctrl = get_service_data(dev);
+
+	/* Not in pciehp_runtime_resume(), which can run after ->prepare() */
+	mutex_lock(&ctrl->state_lock);
+	ctrl->no_hotadd = false;
+	ctrl->missed_hotadd = false;
+	mutex_unlock(&ctrl->state_lock);
+
+	pciehp_enable_and_check(dev);
+
+	return 0;
+}
+
+/*
+ * pciehp_resume() doesn't run if the transition was aborted before the port
+ * suspended, so check for an ignored card here
+ */
+static int pciehp_complete(struct pcie_device *dev)
+{
+	struct controller *ctrl = get_service_data(dev);
+	bool missed;
+
+	mutex_lock(&ctrl->state_lock);
+	missed = ctrl->missed_hotadd;
+	ctrl->no_hotadd = false;
+	ctrl->missed_hotadd = false;
+	mutex_unlock(&ctrl->state_lock);
+
+	if (missed)
+		pciehp_check_presence(ctrl);
 
 	return 0;
 }
 
+/*
+ * Nothing may be added below the port after ->prepare(). Wait for a card that
+ * is already being added, so that the PM core suspends it too
+ */
+static int pciehp_prepare(struct pcie_device *dev)
+{
+	struct controller *ctrl = get_service_data(dev);
+
+	mutex_lock(&ctrl->state_lock);
+	ctrl->no_hotadd = true;
+	mutex_unlock(&ctrl->state_lock);
+
+	if (wait_event_timeout(ctrl->requester,
+			       READ_ONCE(ctrl->state) != POWERON_STATE,
+			       5 * HZ)) {
+		ctrl->prepare_tries = 0;
+		return 0;
+	}
+
+	/*
+	 * Undo the above, the PM core only calls ->complete() if ->prepare()
+	 * succeeds
+	 */
+	pciehp_complete(dev);
+
+	/*
+	 * Error recovery can block adding the card with pci_bus_sem while it waits
+	 * for the port's device_lock, which the PM core holds here. On -EAGAIN,
+	 * the PM core drops the lock and tries again. Give up after 20 seconds,
+	 * because the card's driver may be waiting for frozen user space
+	 */
+	if (++ctrl->prepare_tries < 4)
+		return -EAGAIN;
+
+	ctrl->prepare_tries = 0;
+	ctrl_warn(ctrl, "Slot(%s): Card is still being added, aborting suspend\n",
+		  slot_name(ctrl));
+	return -EBUSY;
+}
+#endif
+
 static int pciehp_runtime_suspend(struct pcie_device *dev)
 {
 	pciehp_disable_interrupt(dev);
@@ -346,7 +422,9 @@ static int pciehp_runtime_resume(struct pcie_device *dev)
 	     pme_is_native(dev))
 		pcie_clear_hotplug_events(ctrl);
 
-	return pciehp_resume(dev);
+	pciehp_enable_and_check(dev);
+
+	return 0;
 }
 #endif /* PM */
 
@@ -360,9 +438,11 @@ static struct pcie_port_service_driver hpdriver_portdrv = {
 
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
index 7805f697a02ce..5b35bd4fe5d7b 100644
--- a/drivers/pci/hotplug/pciehp_ctrl.c
+++ b/drivers/pci/hotplug/pciehp_ctrl.c
@@ -200,6 +200,7 @@ void pciehp_handle_button_press(struct controller *ctrl)
 				  slot_name(ctrl));
 		} else {
 			ctrl->state = OFF_STATE;
+			ctrl->missed_hotadd = false;
 			pciehp_set_indicators(ctrl, PCI_EXP_SLTCTL_PWR_IND_OFF,
 					      PCI_EXP_SLTCTL_ATTN_IND_OFF);
 			ctrl_info(ctrl, "Slot(%s): Button press: canceling request to power on\n",
@@ -286,6 +287,25 @@ void pciehp_handle_presence_or_link_change(struct controller *ctrl, u32 events)
 		return;
 	}
 
+	/*
+	 * The port may already be suspending. A card added now wouldn't suspend
+	 * with it and would lose its config space in D3cold. pciehp_resume() or
+	 * pciehp_complete() checks the slot again
+	 */
+	if (ctrl->no_hotadd) {
+		ctrl_dbg(ctrl, "Slot(%s): Ignoring card until resume\n",
+			 slot_name(ctrl));
+		if (ctrl->state == BLINKINGON_STATE) {
+			ctrl->state = OFF_STATE;
+			cancel_delayed_work(&ctrl->button_work);
+			pciehp_set_indicators(ctrl, PCI_EXP_SLTCTL_PWR_IND_OFF,
+					      INDICATOR_NOOP);
+		}
+		ctrl->missed_hotadd = true;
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

