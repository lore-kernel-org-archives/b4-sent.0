From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:31:48 +0100
Subject: [PATCH 4/4] i3c: serialize dev->desc clear and free leaked IBIs on
 unregister
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-i3c-core-v1-4-3a2b9a91ae74@microsoft.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067906; l=5246;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=Z49qQExPDBLFDRprouu5kEOld4hG677r6l2f14AYdd0=;
 b=t9S8sYfSkGy2GYMPQ182JoopVzqKn0mB+TChBkQxvkOAIkDIcjFd50Z/dlZ9+8SK4KHBaMtBV
 GO1xXa3JOSdDYV9m57BIFUHMdmNlykidGcGquYVN9ZJ2/0Fap+xqk7i
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix two teardown bugs in i3c_master_unregister_i3c_devs():

1. i3cdev->dev->desc is cleared without holding master->bus.lock, racing
   with concurrent holders of struct i3c_device calling
   i3c_device_do_xfers(), i3c_device_get_info(), or
   i3c_device_get_supported_xfer_mode() under i3c_bus_normaluse_lock()
   before i3c_master_detach_free_devs() frees the descriptor, and both
   i3c_device_get_info() and i3c_device_get_supported_xfer_mode()
   dereference dev->desc without a NULL check after teardown.
2. During controller unregistration, after device_unregister() has run
   both bus_type.remove() and any driver devm cleanup actions (preserved
   by commit 5b9481a41571 ("i3c: master: Remove i3c_device_free_ibi from
   i3c_device_remove")), any remaining i3cdev->ibi left behind by a
   driver without IBI teardown leaks its workqueue and controller IBI
   pool when the descriptor is freed.

Hold i3cdev->dev->ibi_mutex across tearing down any remaining IBI and
clearing i3cdev->dev->desc under i3c_bus_maintenance_lock(&master->bus),
flush any pending IBI reaper work before releasing struct i3c_device,
and guard dev->desc in i3c_device_get_info() (zero-filling *info when
detached) and i3c_device_get_supported_xfer_mode().

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5) while auditing I3C controller unbind
teardown; the concurrent dev->desc clear race was not triggered
directly, and the patch was compile-tested (W=1) on i3c/next and
regression-tested on an integration kernel under 2-SMP qemu-system-arm
(-M ast2600-evb, CONFIG_PROVE_LOCKING=y; no physical I3C hardware
attached).

Fixes: 3a379bbcea0a ("i3c: Add core I3C infrastructure")
Fixes: 5b9481a41571 ("i3c: master: Remove i3c_device_free_ibi from i3c_device_remove")
Cc: <stable+noautosel@kernel.org> # depends on core IBI slot refactoring
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/i3c/device.c    | 18 ++++++++++++++----
 drivers/i3c/internals.h |  1 +
 drivers/i3c/master.c    |  8 +++++++-
 3 files changed, 22 insertions(+), 5 deletions(-)

diff --git a/drivers/i3c/device.c b/drivers/i3c/device.c
index 3c288df2741c..6a024e4cfb63 100644
--- a/drivers/i3c/device.c
+++ b/drivers/i3c/device.c
@@ -102,7 +102,10 @@ void i3c_device_get_info(const struct i3c_device *dev,
 		return;
 
 	i3c_bus_normaluse_lock(dev->bus);
-	*info = dev->desc->info;
+	if (dev->desc)
+		*info = dev->desc->info;
+	else
+		memset(info, 0, sizeof(*info));
 	i3c_bus_normaluse_unlock(dev->bus);
 }
 EXPORT_SYMBOL_GPL(i3c_device_get_info);
@@ -325,7 +328,14 @@ int i3c_device_request_ibi(struct i3c_device *dev,
 }
 EXPORT_SYMBOL_GPL(i3c_device_request_ibi);
 
-static void i3c_device_free_ibi_locked(struct i3c_device *dev)
+/**
+ * i3c_device_teardown_ibi_locked() - Tear down device IBI under ibi_mutex
+ * @dev: I3C device whose IBI resources should be released
+ *
+ * Context: Process context with @dev->ibi_mutex held and outside
+ *          &i3c_bus.lock.
+ */
+void i3c_device_teardown_ibi_locked(struct i3c_device *dev)
 {
 	struct i3c_master_controller *master = i3c_bus_to_i3c_master(dev->bus);
 	bool rpm_ibi_allowed = i3c_bus_rpm_ibi_allowed(dev->bus);
@@ -390,7 +400,7 @@ static void i3c_device_free_ibi_locked(struct i3c_device *dev)
 void i3c_device_free_ibi(struct i3c_device *dev)
 {
 	mutex_lock(&dev->ibi_mutex);
-	i3c_device_free_ibi_locked(dev);
+	i3c_device_teardown_ibi_locked(dev);
 	mutex_unlock(&dev->ibi_mutex);
 
 	flush_work(&dev->reap_ibi_work);
@@ -470,7 +480,7 @@ u32 i3c_device_get_supported_xfer_mode(struct i3c_device *dev)
 	u32 modes;
 
 	i3c_bus_normaluse_lock(dev->bus);
-	modes = i3c_dev_supported_xfer_modes_locked(dev->desc);
+	modes = dev->desc ? i3c_dev_supported_xfer_modes_locked(dev->desc) : 0;
 	i3c_bus_normaluse_unlock(dev->bus);
 
 	return modes;
diff --git a/drivers/i3c/internals.h b/drivers/i3c/internals.h
index e599ae87a420..605d5130b1ea 100644
--- a/drivers/i3c/internals.h
+++ b/drivers/i3c/internals.h
@@ -43,6 +43,7 @@ int i3c_dev_request_ibi_locked(struct i3c_dev_desc *dev,
 			       const struct i3c_ibi_setup *req);
 void i3c_free_ibi_info(struct i3c_device_ibi_info *ibi);
 void i3c_device_drain_reap_ibis_locked(struct i3c_device *i3cdev);
+void i3c_device_teardown_ibi_locked(struct i3c_device *dev);
 
 /**
  * i3c_writel_fifo - Write data buffer to 32bit FIFO
diff --git a/drivers/i3c/master.c b/drivers/i3c/master.c
index 21ea97f1bf4d..47f50f02e653 100644
--- a/drivers/i3c/master.c
+++ b/drivers/i3c/master.c
@@ -3712,8 +3712,14 @@ static void i3c_master_unregister_i3c_devs(struct i3c_master_controller *master)
 			get_device(&i3cdev->dev->dev);
 			device_unregister(&i3cdev->dev->dev);
 		}
-		flush_work(&i3cdev->dev->reap_ibi_work);
+		mutex_lock(&i3cdev->dev->ibi_mutex);
+		i3c_device_teardown_ibi_locked(i3cdev->dev);
+		i3c_bus_maintenance_lock(&master->bus);
 		i3cdev->dev->desc = NULL;
+		i3c_bus_maintenance_unlock(&master->bus);
+		mutex_unlock(&i3cdev->dev->ibi_mutex);
+
+		flush_work(&i3cdev->dev->reap_ibi_work);
 		put_device(&i3cdev->dev->dev);
 		i3cdev->dev = NULL;
 	}

-- 
Git-157)

