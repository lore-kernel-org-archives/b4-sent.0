From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:31:47 +0100
Subject: [PATCH 3/4] i3c: drain IBI workqueues outside bus.lock and
 ibi_lock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-i3c-core-v1-3-3a2b9a91ae74@microsoft.com>
References: <20261212-i3c-core-v1-0-3a2b9a91ae74@microsoft.com>
In-Reply-To: <20261212-i3c-core-v1-0-3a2b9a91ae74@microsoft.com>
To: Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Frank Li <Frank.Li@nxp.com>
Cc: Boris Brezillon <bbrezillon@kernel.org>, 
 Zbigniew Lukwinski <zbigniew.lukwinski@linux.intel.com>, 
 Adrian Hunter <adrian.hunter@intel.com>, linux-i3c@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 Felix Marti <felixmarti@microsoft.com>, stable+noautosel@kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067906; l=22727;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=tdO3tAOrtsfRGpAZI7DVC82y0GWh2aAu82X/Ba1AZ48=;
 b=T4h7rtSc7DKbBqxvWzikA5tl8e13pkLBbSYNHKAxDY3JvghoWCY83qhpiTG+W0rhMdHbyVbVN
 KIoWXFjbdnbBYwlehYkB2OEb8IPc6qt+tJbfm3sgV4JemHvFzpr+Nvf
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Waiting for in-flight IBI handlers while holding i3c_bus.lock or
i3c_dev_desc.ibi_lock causes lockdep circular-locking violations and
runtime deadlocks:

1. i3c_device_disable_ibi() and i3c_device_free_ibi() hold
   i3c_bus_normaluse_lock() (bus.lock read) and desc->ibi_lock across
   wait_for_completion(&ibi->all_ibis_handled) and, since commit
   9fd00df05e81 ("i3c: master: handle IBIs in order they came"),
   destroy_workqueue(dev->ibi->wq). Any IBI handler running on ibi->wq
   that blocks on a lock held by a caller entering
   i3c_device_disable_ibi(), or that runs concurrently with a bus
   maintenance operation waiting for write_lock(&bus.lock), inverts the
   bus.lock -> ibi->wq dependency chain.
2. During duplicate-PID DAA reattachment,
   __i3c_master_add_i3c_dev_locked() holds bus.lock in write mode and
   calls i3c_dev_free_ibi_locked(olddev) ->
   destroy_workqueue(olddev->ibi->wq). An in-flight IBI handler such as
   mctp_i3c_ibi_handler() calling i3c_device_do_xfers() blocks on
   down_read(&bus.lock), deadlocking DAA and emit-STOP under
   PROVE_LOCKING.

Serialize device-level IBI lifecycle calls with a per-device
i3c_device.ibi_mutex outside bus.lock, flush or destroy ibi->wq only
after releasing desc->ibi_lock and bus.lock, and transfer olddev->ibi
and its ordered workqueue directly onto newdev across duplicate-PID DAA
without flushing ibi->wq under bus.lock (deferring destruction to a
per-device reap_ibi_work item outside bus.lock if controller IBI
re-request fails on newdev). Remove the now-redundant all_ibis_handled
completion and pending_ibis atomic from struct i3c_device_ibi_info.

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5) during OpenBMC AST2600 MCTP-over-I3C
IBI/DAA deadlock debugging. Compile-tested (W=1) across drivers/i3c/ on
i3c/next, and reproduced on an unpatched baseline and verified on an
integration kernel under 2-SMP qemu-system-arm (-M ast2600-evb,
CONFIG_PROVE_LOCKING=y; no physical I3C hardware attached) using a
loadable mock i3c_master_controller module (without this fix, lockdep
reports a circular locking dependency between &bus->lock and
(wq_completion)i3c-0-<pid> during duplicate-PID DAA).

Fixes: 3a379bbcea0a ("i3c: Add core I3C infrastructure")
Fixes: 9fd00df05e81 ("i3c: master: handle IBIs in order they came")
Cc: <stable+noautosel@kernel.org> # depends on core IBI slot refactoring
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/i3c/device.c       | 121 ++++++++++++++++++++++++++-----
 drivers/i3c/internals.h    |   4 +-
 drivers/i3c/master.c       | 175 ++++++++++++++++++---------------------------
 include/linux/i3c/master.h |  20 ++++--
 4 files changed, 188 insertions(+), 132 deletions(-)

diff --git a/drivers/i3c/device.c b/drivers/i3c/device.c
index ed9c8a05a1a4..3c288df2741c 100644
--- a/drivers/i3c/device.c
+++ b/drivers/i3c/device.c
@@ -167,13 +167,19 @@ EXPORT_SYMBOL_GPL(i3c_device_get_max_write_xfer_bytes);
 int i3c_device_disable_ibi(struct i3c_device *dev)
 {
 	bool rpm_ibi_allowed = i3c_bus_rpm_ibi_allowed(dev->bus);
+	struct i3c_device_ibi_info *ibi = NULL;
 	bool was_enabled = false;
+	unsigned long flags;
 	int ret;
 
+	mutex_lock(&dev->ibi_mutex);
+
 	if (rpm_ibi_allowed) {
 		ret = i3c_bus_rpm_get(dev->bus);
-		if (ret)
+		if (ret) {
+			mutex_unlock(&dev->ibi_mutex);
 			return ret;
+		}
 	}
 
 	i3c_bus_normaluse_lock(dev->bus);
@@ -182,10 +188,17 @@ int i3c_device_disable_ibi(struct i3c_device *dev)
 		if (!dev->desc->ibi) {
 			ret = -EINVAL;
 		} else if (!dev->desc->ibi->enabled) {
+			ibi = dev->desc->ibi;
 			ret = 0;
 		} else {
-			was_enabled = true;
-			ret = i3c_dev_disable_ibi_locked(dev->desc);
+			ret = i3c_dev_disable_ibi_controller_locked(dev->desc);
+			if (!ret) {
+				ibi = dev->desc->ibi;
+				was_enabled = true;
+				spin_lock_irqsave(&ibi->queue_lock, flags);
+				ibi->enabled = false;
+				spin_unlock_irqrestore(&ibi->queue_lock, flags);
+			}
 		}
 		mutex_unlock(&dev->desc->ibi_lock);
 	} else {
@@ -193,11 +206,17 @@ int i3c_device_disable_ibi(struct i3c_device *dev)
 	}
 	i3c_bus_normaluse_unlock(dev->bus);
 
+	if (ibi)
+		flush_workqueue(ibi->wq);
+	i3c_device_drain_reap_ibis_locked(dev);
+
 	if (rpm_ibi_allowed)
 		i3c_bus_rpm_put(dev->bus);
 	else if (!ret && was_enabled)
 		i3c_bus_rpm_put(dev->bus);
 
+	mutex_unlock(&dev->ibi_mutex);
+
 	return ret;
 }
 EXPORT_SYMBOL_GPL(i3c_device_disable_ibi);
@@ -217,17 +236,24 @@ EXPORT_SYMBOL_GPL(i3c_device_disable_ibi);
  */
 int i3c_device_enable_ibi(struct i3c_device *dev)
 {
+	struct i3c_device_ibi_info *ibi = NULL;
 	bool was_enabled = false;
 	int ret;
 
+	mutex_lock(&dev->ibi_mutex);
+	i3c_device_drain_reap_ibis_locked(dev);
+
 	ret = i3c_bus_rpm_get(dev->bus);
-	if (ret)
+	if (ret) {
+		mutex_unlock(&dev->ibi_mutex);
 		return ret;
+	}
 
 	i3c_bus_normaluse_lock(dev->bus);
 	if (dev->desc) {
 		mutex_lock(&dev->desc->ibi_lock);
-		was_enabled = dev->desc->ibi && dev->desc->ibi->enabled;
+		ibi = dev->desc->ibi;
+		was_enabled = ibi && ibi->enabled;
 		ret = i3c_dev_enable_ibi_locked(dev->desc);
 		mutex_unlock(&dev->desc->ibi_lock);
 	} else {
@@ -235,9 +261,19 @@ int i3c_device_enable_ibi(struct i3c_device *dev)
 	}
 	i3c_bus_normaluse_unlock(dev->bus);
 
+	/*
+	 * If ->enable_ibi() unmasked SIRs before failing (e.g. ENEC NACK),
+	 * drain any early IBI queued in that window before dropping Runtime PM
+	 * and returning an error to the caller.
+	 */
+	if (ret && !was_enabled && ibi)
+		flush_workqueue(ibi->wq);
+
 	if (ret || was_enabled || i3c_bus_rpm_ibi_allowed(dev->bus))
 		i3c_bus_rpm_put(dev->bus);
 
+	mutex_unlock(&dev->ibi_mutex);
+
 	return ret;
 }
 EXPORT_SYMBOL_GPL(i3c_device_enable_ibi);
@@ -261,9 +297,13 @@ int i3c_device_request_ibi(struct i3c_device *dev,
 	if (!req->handler || !req->num_slots)
 		return -EINVAL;
 
+	mutex_lock(&dev->ibi_mutex);
+
 	ret = i3c_bus_rpm_get(dev->bus);
-	if (ret)
+	if (ret) {
+		mutex_unlock(&dev->ibi_mutex);
 		return ret;
+	}
 
 	i3c_bus_normaluse_lock(dev->bus);
 	if (!dev->desc) {
@@ -279,36 +319,81 @@ int i3c_device_request_ibi(struct i3c_device *dev,
 
 	i3c_bus_rpm_put(dev->bus);
 
+	mutex_unlock(&dev->ibi_mutex);
+
 	return ret;
 }
 EXPORT_SYMBOL_GPL(i3c_device_request_ibi);
 
-/**
- * i3c_device_free_ibi() - Free all resources needed for IBI handling
- * @dev: device on which you want to release IBI resources
- *
- * This function is responsible for de-allocating resources previously
- * allocated by i3c_device_request_ibi(). It should be called after disabling
- * IBIs with i3c_device_disable_ibi().
- */
-void i3c_device_free_ibi(struct i3c_device *dev)
+static void i3c_device_free_ibi_locked(struct i3c_device *dev)
 {
+	struct i3c_master_controller *master = i3c_bus_to_i3c_master(dev->bus);
 	bool rpm_ibi_allowed = i3c_bus_rpm_ibi_allowed(dev->bus);
+	struct i3c_device_ibi_info *ibi = NULL;
+	bool was_enabled = false;
+	unsigned long flags;
 	int rpm_ret = 0;
 
+	lockdep_assert_held(&dev->ibi_mutex);
+
 	if (rpm_ibi_allowed)
 		rpm_ret = i3c_bus_rpm_get(dev->bus);
 
 	i3c_bus_normaluse_lock(dev->bus);
 	if (dev->desc) {
-		mutex_lock(&dev->desc->ibi_lock);
-		i3c_dev_free_ibi_locked(dev->desc);
-		mutex_unlock(&dev->desc->ibi_lock);
+		struct i3c_dev_desc *desc = dev->desc;
+
+		mutex_lock(&desc->ibi_lock);
+		if (desc->ibi) {
+			if (desc->ibi->enabled) {
+				int ret = rpm_ret;
+
+				was_enabled = true;
+				dev_err(&master->dev,
+					"Freeing IBI that is still enabled\n");
+				if (!ret)
+					ret = i3c_dev_disable_ibi_controller_locked(desc);
+				if (ret)
+					dev_err(&master->dev,
+						"Failed to disable IBI before freeing\n");
+				spin_lock_irqsave(&desc->ibi->queue_lock, flags);
+				desc->ibi->enabled = false;
+				spin_unlock_irqrestore(&desc->ibi->queue_lock,
+						       flags);
+			}
+			i3c_dev_free_ibi_controller_locked(desc);
+			ibi = desc->ibi;
+			WRITE_ONCE(desc->ibi, NULL);
+			WRITE_ONCE(ibi->i3cdev, NULL);
+		}
+		mutex_unlock(&desc->ibi_lock);
 	}
 	i3c_bus_normaluse_unlock(dev->bus);
 
+	i3c_free_ibi_info(ibi);
+	i3c_device_drain_reap_ibis_locked(dev);
+
 	if (rpm_ibi_allowed && !rpm_ret)
 		i3c_bus_rpm_put(dev->bus);
+	else if (!rpm_ibi_allowed && was_enabled)
+		i3c_bus_rpm_put(dev->bus);
+}
+
+/**
+ * i3c_device_free_ibi() - Free all resources needed for IBI handling
+ * @dev: device on which you want to release IBI resources
+ *
+ * This function is responsible for de-allocating resources previously
+ * allocated by i3c_device_request_ibi(). It should be called after disabling
+ * IBIs with i3c_device_disable_ibi().
+ */
+void i3c_device_free_ibi(struct i3c_device *dev)
+{
+	mutex_lock(&dev->ibi_mutex);
+	i3c_device_free_ibi_locked(dev);
+	mutex_unlock(&dev->ibi_mutex);
+
+	flush_work(&dev->reap_ibi_work);
 }
 EXPORT_SYMBOL_GPL(i3c_device_free_ibi);
 
diff --git a/drivers/i3c/internals.h b/drivers/i3c/internals.h
index 24f67fef65bd..e599ae87a420 100644
--- a/drivers/i3c/internals.h
+++ b/drivers/i3c/internals.h
@@ -38,11 +38,11 @@ void i3c_dev_free_ibi_controller_locked(struct i3c_dev_desc *dev);
 void i3c_dev_recycle_ibi_slot_controller(struct i3c_dev_desc *dev,
 					 struct i3c_ibi_slot *slot);
 
-int i3c_dev_disable_ibi_locked(struct i3c_dev_desc *dev);
 int i3c_dev_enable_ibi_locked(struct i3c_dev_desc *dev);
 int i3c_dev_request_ibi_locked(struct i3c_dev_desc *dev,
 			       const struct i3c_ibi_setup *req);
-void i3c_dev_free_ibi_locked(struct i3c_dev_desc *dev);
+void i3c_free_ibi_info(struct i3c_device_ibi_info *ibi);
+void i3c_device_drain_reap_ibis_locked(struct i3c_device *i3cdev);
 
 /**
  * i3c_writel_fifo - Write data buffer to 32bit FIFO
diff --git a/drivers/i3c/master.c b/drivers/i3c/master.c
index 5d3bcc36ccd9..21ea97f1bf4d 100644
--- a/drivers/i3c/master.c
+++ b/drivers/i3c/master.c
@@ -2199,6 +2199,38 @@ static int i3c_master_early_i3c_dev_add(struct i3c_master_controller *master,
 	return ret;
 }
 
+/*
+ * Reap retired IBI objects for @i3cdev in process context with
+ * @i3cdev->ibi_mutex held and outside &i3c_bus.lock.
+ */
+void i3c_device_drain_reap_ibis_locked(struct i3c_device *i3cdev)
+{
+	struct i3c_device_ibi_info *ibi, *tmp;
+	unsigned long flags;
+	LIST_HEAD(list);
+
+	lockdep_assert_held(&i3cdev->ibi_mutex);
+
+	spin_lock_irqsave(&i3cdev->reap_ibi_lock, flags);
+	list_splice_init(&i3cdev->reap_ibi_list, &list);
+	spin_unlock_irqrestore(&i3cdev->reap_ibi_lock, flags);
+
+	list_for_each_entry_safe(ibi, tmp, &list, reap_node) {
+		list_del_init(&ibi->reap_node);
+		i3c_free_ibi_info(ibi);
+	}
+}
+
+static void i3c_device_reap_ibi_work_fn(struct work_struct *work)
+{
+	struct i3c_device *i3cdev =
+		container_of(work, struct i3c_device, reap_ibi_work);
+
+	mutex_lock(&i3cdev->ibi_mutex);
+	i3c_device_drain_reap_ibis_locked(i3cdev);
+	mutex_unlock(&i3cdev->ibi_mutex);
+}
+
 static void
 i3c_master_register_new_i3c_devs(struct i3c_master_controller *master)
 {
@@ -2227,6 +2259,11 @@ i3c_master_register_new_i3c_devs(struct i3c_master_controller *master)
 
 		desc->dev->bus = &master->bus;
 		desc->dev->desc = desc;
+		mutex_init(&desc->dev->ibi_mutex);
+		spin_lock_init(&desc->dev->reap_ibi_lock);
+		INIT_LIST_HEAD(&desc->dev->reap_ibi_list);
+		INIT_WORK(&desc->dev->reap_ibi_work,
+			  i3c_device_reap_ibi_work_fn);
 		desc->dev->dev.parent = &master->dev;
 		desc->dev->dev.type = &i3c_device_type;
 		desc->dev->dev.bus = &i3c_bus_type;
@@ -2771,6 +2808,7 @@ static void __i3c_master_add_i3c_dev_locked(struct i3c_master_controller *master
 	struct i3c_device_info info = { .dyn_addr = addr };
 	struct i3c_dev_desc *newdev, *olddev;
 	u8 old_dyn_addr = addr, expected_dyn_addr;
+	struct i3c_device_ibi_info *saved_ibi = NULL;
 	struct i3c_ibi_setup ibireq = { };
 	bool enable_ibi = false;
 	bool no_dev = false;
@@ -2810,14 +2848,9 @@ static void __i3c_master_add_i3c_dev_locked(struct i3c_master_controller *master
 		if (newdev->dev)
 			newdev->dev->desc = newdev;
 
-		/*
-		 * We need to restore the IBI state too, so let's save the
-		 * IBI information and try to restore them after olddev has
-		 * been detached+released and its IBI has been stopped and
-		 * the associated resources have been freed.
-		 */
 		mutex_lock(&olddev->ibi_lock);
-		if (olddev->ibi) {
+		WARN_ON_ONCE(olddev->ibi && !olddev->dev);
+		if (olddev->ibi && olddev->dev) {
 			unsigned long flags;
 
 			ibireq.handler = olddev->ibi->handler;
@@ -2825,16 +2858,21 @@ static void __i3c_master_add_i3c_dev_locked(struct i3c_master_controller *master
 			ibireq.num_slots = olddev->ibi->num_slots;
 
 			/*
-			 * Clear olddev->ibi->enabled before tearing down IBI
-			 * state so we do not send DISEC to the superseded
-			 * dynamic address.
+			 * Clear olddev->ibi->enabled so no DISEC is sent to
+			 * the superseded dynamic address, release olddev's
+			 * controller IBI resources, and transfer the generic
+			 * i3c_device_ibi_info and ordered workqueue to newdev
+			 * without flushing under bus.lock.
 			 */
 			spin_lock_irqsave(&olddev->ibi->queue_lock, flags);
 			if (olddev->ibi->enabled)
 				enable_ibi = true;
 			olddev->ibi->enabled = false;
 			spin_unlock_irqrestore(&olddev->ibi->queue_lock, flags);
-			i3c_dev_free_ibi_locked(olddev);
+
+			i3c_dev_free_ibi_controller_locked(olddev);
+			saved_ibi = olddev->ibi;
+			WRITE_ONCE(olddev->ibi, NULL);
 		}
 		mutex_unlock(&olddev->ibi_lock);
 
@@ -2888,15 +2926,27 @@ static void __i3c_master_add_i3c_dev_locked(struct i3c_master_controller *master
 	 * should request the IBI again instead of trying to hide that from
 	 * him.
 	 */
-	if (ibireq.handler) {
+	if (saved_ibi) {
 		bool ibi_reenabled = false;
+		unsigned long flags;
 
 		mutex_lock(&newdev->ibi_lock);
-		ret = i3c_dev_request_ibi_locked(newdev, &ibireq);
+		WRITE_ONCE(saved_ibi->i3cdev, newdev->dev);
+		/* Pairs with READ_ONCE(dev->ibi) in i3c_master_queue_ibi() */
+		smp_store_release(&newdev->ibi, saved_ibi);
+		ret = i3c_dev_request_ibi_controller_locked(newdev, &ibireq);
 		if (ret) {
 			dev_err(&master->dev,
 				"Failed to request IBI on device %d-%llx",
 				master->bus.id, newdev->info.pid);
+			WRITE_ONCE(newdev->ibi, NULL);
+			WRITE_ONCE(saved_ibi->i3cdev, NULL);
+			spin_lock_irqsave(&newdev->dev->reap_ibi_lock, flags);
+			list_add_tail(&saved_ibi->reap_node,
+				      &newdev->dev->reap_ibi_list);
+			spin_unlock_irqrestore(&newdev->dev->reap_ibi_lock,
+					       flags);
+			schedule_work(&newdev->dev->reap_ibi_work);
 		} else if (enable_ibi) {
 			ret = i3c_dev_enable_ibi_locked(newdev);
 			if (ret)
@@ -3662,6 +3712,7 @@ static void i3c_master_unregister_i3c_devs(struct i3c_master_controller *master)
 			get_device(&i3cdev->dev->dev);
 			device_unregister(&i3cdev->dev->dev);
 		}
+		flush_work(&i3cdev->dev->reap_ibi_work);
 		i3cdev->dev->desc = NULL;
 		put_device(&i3cdev->dev->dev);
 		i3cdev->dev = NULL;
@@ -3676,7 +3727,11 @@ struct i3c_core_ibi_slot {
 	void *data;
 };
 
-static void i3c_free_ibi_info(struct i3c_device_ibi_info *ibi)
+/*
+ * Destroy generic IBI workqueue and free IBI state in process context
+ * outside &i3c_bus.lock and &i3c_dev_desc.ibi_lock.
+ */
+void i3c_free_ibi_info(struct i3c_device_ibi_info *ibi)
 {
 	if (!ibi)
 		return;
@@ -3706,9 +3761,6 @@ static void i3c_master_handle_ibi(struct work_struct *work)
 	spin_lock_irqsave(&ibi->queue_lock, flags);
 	list_add_tail(&cslot->node, &ibi->free_slots);
 	spin_unlock_irqrestore(&ibi->queue_lock, flags);
-
-	if (atomic_dec_and_test(&ibi->pending_ibis))
-		complete(&ibi->all_ibis_handled);
 }
 
 /* Approximate time for IBI handler to run */
@@ -3780,7 +3832,6 @@ void i3c_master_queue_ibi(struct i3c_dev_desc *dev, struct i3c_ibi_slot *slot)
 	if (i3cdev && device_may_wakeup(&i3cdev->dev))
 		pm_wakeup_event(&i3cdev->dev, I3C_WAKEUP_PROCESSING_TIME_MS);
 
-	atomic_inc(&ibi->pending_ibis);
 	queue_work(ibi->wq, &cslot->work);
 	spin_unlock_irqrestore(&ibi->queue_lock, flags);
 	rcu_read_unlock();
@@ -4258,40 +4309,6 @@ int i3c_dev_disable_ibi_controller_locked(struct i3c_dev_desc *dev)
 }
 EXPORT_SYMBOL_GPL(i3c_dev_disable_ibi_controller_locked);
 
-/**
- * i3c_dev_disable_ibi_locked() - Disable IBIs coming from a specific device
- * @dev: device on which IBIs should be disabled
- *
- * This function disable IBIs coming from a specific device and wait for
- * all pending IBIs to be processed.
- *
- * Context: Must be called with mutex_lock(&dev->desc->ibi_lock) held.
- * Return: 0 in case of success, a negative error core otherwise.
- */
-int i3c_dev_disable_ibi_locked(struct i3c_dev_desc *dev)
-{
-	unsigned long flags;
-	int ret;
-
-	if (!dev->ibi)
-		return -EINVAL;
-
-	ret = i3c_dev_disable_ibi_controller_locked(dev);
-	if (ret)
-		return ret;
-
-	spin_lock_irqsave(&dev->ibi->queue_lock, flags);
-	dev->ibi->enabled = false;
-	spin_unlock_irqrestore(&dev->ibi->queue_lock, flags);
-
-	reinit_completion(&dev->ibi->all_ibis_handled);
-	if (atomic_read(&dev->ibi->pending_ibis))
-		wait_for_completion(&dev->ibi->all_ibis_handled);
-
-	return 0;
-}
-EXPORT_SYMBOL_GPL(i3c_dev_disable_ibi_locked);
-
 /**
  * i3c_dev_enable_ibi_controller_locked() - Enable controller IBI resources
  * @dev: I3C device descriptor
@@ -4420,8 +4437,7 @@ int i3c_dev_request_ibi_locked(struct i3c_dev_desc *dev,
 
 	spin_lock_init(&ibi->queue_lock);
 	INIT_LIST_HEAD(&ibi->free_slots);
-	atomic_set(&ibi->pending_ibis, 0);
-	init_completion(&ibi->all_ibis_handled);
+	INIT_LIST_HEAD(&ibi->reap_node);
 	ibi->handler = req->handler;
 	ibi->max_payload_len = req->max_payload_len;
 	ibi->num_slots = req->num_slots;
@@ -4491,57 +4507,6 @@ void i3c_dev_free_ibi_controller_locked(struct i3c_dev_desc *dev)
 }
 EXPORT_SYMBOL_GPL(i3c_dev_free_ibi_controller_locked);
 
-/**
- * i3c_dev_free_ibi_locked() - Free all resources needed for IBI handling
- * @dev: device on which you want to release IBI resources
- *
- * This function is responsible for de-allocating resources previously
- * allocated by i3c_device_request_ibi(). It should be called after disabling
- * IBIs with i3c_device_disable_ibi().
- *
- * Context: Must be called with mutex_lock(&dev->desc->ibi_lock) held.
- */
-void i3c_dev_free_ibi_locked(struct i3c_dev_desc *dev)
-{
-	struct i3c_master_controller *master = i3c_dev_get_master(dev);
-
-	if (!dev->ibi)
-		return;
-
-	if (dev->ibi->enabled) {
-		unsigned long flags;
-		int ret;
-
-		dev_err(&master->dev, "Freeing IBI that is still enabled\n");
-		ret = i3c_master_rpm_get(master);
-		if (!ret) {
-			ret = i3c_dev_disable_ibi_locked(dev);
-			i3c_master_rpm_put(master);
-		}
-		if (ret) {
-			dev_err(&master->dev, "Failed to disable IBI before freeing\n");
-			spin_lock_irqsave(&dev->ibi->queue_lock, flags);
-			dev->ibi->enabled = false;
-			spin_unlock_irqrestore(&dev->ibi->queue_lock, flags);
-		}
-		if (!i3c_bus_rpm_ibi_allowed(&master->bus))
-			i3c_master_rpm_put(master);
-	}
-
-	{
-		struct i3c_device_ibi_info *ibi = dev->ibi;
-		unsigned long qflags;
-
-		spin_lock_irqsave(&ibi->queue_lock, qflags);
-		ibi->enabled = false;
-		spin_unlock_irqrestore(&ibi->queue_lock, qflags);
-		i3c_dev_free_ibi_controller_locked(dev);
-		WRITE_ONCE(dev->ibi, NULL);
-		i3c_free_ibi_info(ibi);
-	}
-}
-EXPORT_SYMBOL_GPL(i3c_dev_free_ibi_locked);
-
 static int __init i3c_init(void)
 {
 	int res;
diff --git a/include/linux/i3c/master.h b/include/linux/i3c/master.h
index 455d8256e02c..060b913439fa 100644
--- a/include/linux/i3c/master.h
+++ b/include/linux/i3c/master.h
@@ -122,11 +122,6 @@ struct i3c_core_ibi_slot;
 
 /**
  * struct i3c_device_ibi_info - IBI information attached to a specific device
- * @all_ibis_handled: used to be informed when no more IBIs are waiting to be
- *		      processed. Used by i3c_device_disable_ibi() to wait for
- *		      all IBIs to be dequeued
- * @pending_ibis: count the number of pending IBIs. Each pending IBI has its
- *		  work element queued to the controller workqueue
  * @max_payload_len: maximum payload length for an IBI coming from this device.
  *		     this value is specified when calling
  *		     i3c_device_request_ibi() and should not change at run
@@ -139,6 +134,7 @@ struct i3c_core_ibi_slot;
  * @slots: array of @num_slots core IBI work items
  * @payload_buf: backing buffer for @slots payloads
  * @i3cdev: target &struct i3c_device passed to @handler
+ * @reap_node: node on &i3c_device.reap_ibi_list when retired asynchronously
  * @wq: workqueue used to execute IBI handlers.
  * @rcu: RCU head deferring kfree() until in-flight i3c_master_queue_ibi()
  *	 readers complete
@@ -159,8 +155,6 @@ struct i3c_core_ibi_slot;
  * controller-private data.
  */
 struct i3c_device_ibi_info {
-	struct completion all_ibis_handled;
-	atomic_t pending_ibis;
 	unsigned int max_payload_len;
 	unsigned int num_slots;
 	/* Serializes enabled state and free_slots with i3c_master_queue_ibi() */
@@ -170,6 +164,7 @@ struct i3c_device_ibi_info {
 	struct i3c_core_ibi_slot *slots;
 	void *payload_buf;
 	struct i3c_device *i3cdev;
+	struct list_head reap_node;
 	struct workqueue_struct *wq;
 	struct rcu_head rcu;
 	void (*handler)(struct i3c_device *dev,
@@ -251,6 +246,11 @@ struct i3c_dev_desc {
  *	  every time the I3C device is rediscovered with a different dynamic
  *	  address assigned
  * @bus: I3C bus this device is attached to
+ * @ibi_mutex: serializes i3c_device_{request,free,enable,disable}_ibi() and
+ *	       asynchronous @reap_ibi_work destruction
+ * @reap_ibi_lock: protects @reap_ibi_list
+ * @reap_ibi_list: retired &struct i3c_device_ibi_info objects awaiting reap
+ * @reap_ibi_work: asynchronous reaper for @reap_ibi_list outside bus.lock
  * @node: unregistered device list node, only for use by
  *	  i3c_master_register_new_i3c_devs(), it is not protected by a lock
  *
@@ -263,6 +263,12 @@ struct i3c_device {
 	struct device dev;
 	struct i3c_dev_desc *desc;
 	struct i3c_bus *bus;
+	/* Serializes i3c_device_*_ibi() lifecycle operations and reap_ibi_work */
+	struct mutex ibi_mutex;
+	/* Protects reap_ibi_list */
+	spinlock_t reap_ibi_lock;
+	struct list_head reap_ibi_list;
+	struct work_struct reap_ibi_work;
 	struct list_head node;
 };
 

-- 
Git-157)

