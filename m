From: Bin Luo <luob87709@gmail.com>
To: Bodo Stroesser <bostroesser@gmail.com>, 
 "Martin K. Petersen" <mkp@kernel.org>
Cc: linux-scsi@vger.kernel.org, target-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH v2] scsi: target: tcmu: defer ring free on configure
 failure
Date: Thu, 24 Dec 2026 12:08:01 +0800
Message-ID: <20261224040801.486-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798085281; l=5049;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=uxTi64FsagVtAI5XB1mwwEiiorZcuIozhl9vImKxxhw=;
 b=ijo6A6EoEiPEqtr2yvKFtUQX+0vxrwpfMN1T7ZRKTLiww9DcGoVslbTG2Wo4In5dAbz3t8lnH
 YszRqgbaIDvBI5stfu3scTwvslOlBSD4zLy5F/HHTMd1CsMf5/GIvKl
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

In tcmu_configure_device(), uio_register_device() exposes the UIO device
before tcmu_send_dev_add_event() waits for userspace to handle
TCMU_CMD_ADDED_DEVICE. Userspace can open and mmap the UIO device during
this window, taking a reference on udev->kref via tcmu_vma_mapped().

If tcmu_send_dev_add_event() then fails, the err_netlink path unregisters
the UIO device and immediately calls vfree(udev->mb_addr) even though an
active VMA still holds udev->kref. Unregistering UIO does not revoke
existing VMAs, so a subsequent page fault in tcmu_vma_fault() calls
vmalloc_to_page() on the freed mb_addr, gets NULL, and crashes in
get_page(NULL). Skipping tcmu_release() after UIO unregistration also
leaves udev->inode stale and TCMU_DEV_BIT_OPEN set.

Unregister the UIO device before dropping the configure reference, clear
udev->inode and TCMU_DEV_BIT_OPEN, and skip vfree(udev->mb_addr) when
kref_read(&udev->kref) > 1 so active VMAs remain valid until unmapped
(freed via tcmu_dev_kref_release() or on a subsequent configure). Keep
freeing udev->data_bitmap (under udev->cmdr_lock) and info->name on
err_netlink so configfs parameter updates continue to work once configure
fails. Serialize tcmu_configure_device() with a TCMU_DEV_BIT_CONFIGURED
flag to prevent concurrent enable writes from racing on udev->mb_addr
cleanup or double-configuring the device, and return -EBUSY while an old
VMA still holds a reference.

Fixes: 7c9e7a6fe11c ("target: Add a user-passthrough backstore")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Only defer vfree(udev->mb_addr) when kref_read(&udev->kref) > 1; still
  free udev->data_bitmap and info->name on err_netlink so configfs
  parameter updates (max_data_area_mb, data_pages_per_blk,
  cmd_ring_size_mb) remain allowed after a failed configure.
- Serialize tcmu_configure_device() with TCMU_DEV_BIT_CONFIGURED
  (test_and_set_bit_lock / clear_bit_unlock) so concurrent enable writes
  cannot race on kref checks or vfree(udev->mb_addr).
- Update Fixes tag to 7c9e7a6fe11c ("target: Add a user-passthrough backstore").
- Fix Signed-off-by capitalization to Bin Luo.

 drivers/target/target_core_user.c | 44 +++++++++++++++++++++++++++++--
 1 file changed, 42 insertions(+), 2 deletions(-)

diff --git a/drivers/target/target_core_user.c b/drivers/target/target_core_user.c
index 481b16f..4c5af81 100644
--- a/drivers/target/target_core_user.c
+++ b/drivers/target/target_core_user.c
@@ -123,6 +123,7 @@ struct tcmu_dev {
 #define TCMU_DEV_BIT_BLOCKED 2
 #define TCMU_DEV_BIT_TMR_NOTIFY 3
 #define TCMU_DEV_BIT_PLUGGED 4
+#define TCMU_DEV_BIT_CONFIGURED 5
 	unsigned long flags;
 
 	struct uio_info uio_info;
@@ -2214,9 +2215,30 @@ static int tcmu_configure_device(struct se_device *dev)
 	size_t data_size;
 	int ret = 0;
 
+	if (test_and_set_bit_lock(TCMU_DEV_BIT_CONFIGURED, &udev->flags))
+		return -EBUSY;
+
+	/*
+	 * If a previous configure attempt failed while userspace still held a
+	 * mapping, defer re-enabling until all VMAs have been released.
+	 */
+	if (kref_read(&udev->kref) > 1) {
+		ret = -EBUSY;
+		goto err_configured;
+	}
+
+	/*
+	 * Pair with the release semantics of kref_put() in tcmu_vma_close()
+	 * before freeing the ring buffer kept alive from a prior failed
+	 * configure.
+	 */
+	smp_acquire__after_ctrl_dep();
+	vfree(udev->mb_addr);
+	udev->mb_addr = NULL;
+
 	ret = tcmu_update_uio_info(udev);
 	if (ret)
-		return ret;
+		goto err_configured;
 
 	info = &udev->uio_info;
 
@@ -2306,17 +2328,34 @@ static int tcmu_configure_device(struct se_device *dev)
 	return 0;
 
 err_netlink:
-	kref_put(&udev->kref, tcmu_dev_kref_release);
 	uio_unregister_device(&udev->uio_info);
+	mutex_lock(&udev->cmdr_lock);
+	udev->inode = NULL;
+	mutex_unlock(&udev->cmdr_lock);
+	clear_bit(TCMU_DEV_BIT_OPEN, &udev->flags);
+	kref_put(&udev->kref, tcmu_dev_kref_release);
+	/*
+	 * Userspace may still hold an mmap VMA referencing udev->mb_addr.
+	 * Keep the ring buffer alive until the last VMA closes (freed via
+	 * tcmu_dev_kref_release() or on a subsequent configure), while still
+	 * freeing data_bitmap and info->name so configfs updates keep working.
+	 */
+	if (kref_read(&udev->kref) > 1)
+		goto err_vzalloc;
+	smp_acquire__after_ctrl_dep();
 err_register:
 	vfree(udev->mb_addr);
 	udev->mb_addr = NULL;
 err_vzalloc:
+	mutex_lock(&udev->cmdr_lock);
 	bitmap_free(udev->data_bitmap);
 	udev->data_bitmap = NULL;
+	mutex_unlock(&udev->cmdr_lock);
 err_bitmap_alloc:
 	kfree(info->name);
 	info->name = NULL;
+err_configured:
+	clear_bit_unlock(TCMU_DEV_BIT_CONFIGURED, &udev->flags);
 
 	return ret;
 }
@@ -2346,6 +2385,7 @@ static void tcmu_destroy_device(struct se_device *dev)
 
 	/* release ref from configure */
 	kref_put(&udev->kref, tcmu_dev_kref_release);
+	clear_bit_unlock(TCMU_DEV_BIT_CONFIGURED, &udev->flags);
 }
 
 static void tcmu_unblock_dev(struct tcmu_dev *udev)
-- 
2.43.0


