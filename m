From: Bin Luo <luob87709@gmail.com>
To: Bodo Stroesser <bostroesser@gmail.com>, 
 "Martin K. Petersen" <mkp@kernel.org>
Cc: linux-scsi@vger.kernel.org, target-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH] scsi: target: tcmu: defer ring free on configure failure
Date: Wed, 23 Dec 2026 13:12:10 +0800
Message-ID: <20261223051210.505-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798002730; l=3637;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=acBuzcnQLfHYnjp1M1yfBnWB10eo2Ch1aAD44IHYDPs=;
 b=k600PfEc9Sd++3TzIyOIXmH6/j4ama2rPW8R2rkYP15LAsy9dP74+4dkmqc6NrWZXcMxrzl+z
 11HwiDBUD67D9VEQuBQR4M7SMTQfjpL+J2aTGKgZloOoghT3AvTC5TS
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
the UIO device and falls through to err_register, immediately calling
vfree(udev->mb_addr) and freeing udev->data_bitmap and info->name even
though an active VMA still holds udev->kref. Unregistering UIO does not
revoke existing VMAs, so a subsequent page fault in tcmu_vma_fault()
calls vmalloc_to_page() on the freed mb_addr, gets NULL, and crashes in
get_page(NULL). In addition, skipping tcmu_release() after UIO
unregistration leaves udev->inode stale and TCMU_DEV_BIT_OPEN set.

Unregister the UIO device before dropping the configure reference, clear
udev->inode and TCMU_DEV_BIT_OPEN, and defer freeing mb_addr,
data_bitmap, and info->name when kref_read(&udev->kref) > 1 so active
VMAs remain valid until unmapped (cleaned up by tcmu_dev_kref_release()
or on a subsequent enable). On re-entry to tcmu_configure_device(),
return -EBUSY while a VMA still holds a reference and release any
leftover buffers once the mapping is gone. Also serialize
bitmap_free(udev->data_bitmap) under udev->cmdr_lock in err_vzalloc.

Fixes: c22adc0b0cbe ("tcmu: fix crash when removing the tcmu device")
Cc: stable@vger.kernel.org
Signed-off-by: bin luo <luob87709@gmail.com>
---
 drivers/target/target_core_user.c | 35 ++++++++++++++++++++++++++++++-
 1 file changed, 34 insertions(+), 1 deletion(-)

diff --git a/drivers/target/target_core_user.c b/drivers/target/target_core_user.c
index 481b16f..cd51cdf 100644
--- a/drivers/target/target_core_user.c
+++ b/drivers/target/target_core_user.c
@@ -2214,6 +2214,25 @@ static int tcmu_configure_device(struct se_device *dev)
 	size_t data_size;
 	int ret = 0;
 
+	/*
+	 * If a previous configure attempt failed while userspace still held a
+	 * mapping, defer re-enabling until all VMAs have been released.
+	 */
+	if (kref_read(&udev->kref) > 1)
+		return -EBUSY;
+
+	/*
+	 * Pair with the release semantics of kref_put() in tcmu_vma_close()
+	 * before freeing buffers kept alive from a prior failed configure.
+	 */
+	smp_acquire__after_ctrl_dep();
+	vfree(udev->mb_addr);
+	udev->mb_addr = NULL;
+	mutex_lock(&udev->cmdr_lock);
+	bitmap_free(udev->data_bitmap);
+	udev->data_bitmap = NULL;
+	mutex_unlock(&udev->cmdr_lock);
+
 	ret = tcmu_update_uio_info(udev);
 	if (ret)
 		return ret;
@@ -2306,14 +2325,28 @@ static int tcmu_configure_device(struct se_device *dev)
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
+	 * Keep the ring buffer and metadata alive until the last VMA closes
+	 * (freed via tcmu_dev_kref_release() or on a subsequent configure).
+	 */
+	if (kref_read(&udev->kref) > 1)
+		return ret;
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
-- 
2.43.0


