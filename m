From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 13 Dec 2026 15:11:14 +0000
Subject: [PATCH 6.12.y] vfio: Reject a second cdev open before mutating
 shared device state
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-vfiocdev-612-v1-1-6136eb503fd4@certik.com>
X-B4-Tracking: v=1; b=H4sIAJG1HmsC/02NTQ7CIBBGr9LMWmqhpBqvYlzAMNgxBgxUoml6d
 0E3Lt/L97NCpsSU4dStkKhw5hgqyF0HOJtwJcGuMqhBTVLJURTPER0VUVFoqQ/HwaPSI0KtPBJ
 5fn3nzjD1UvVvuPx8ftob4dK2WtKaTMImE3BuKlNwS4x30fz+/wO27QOj5LiPpQAAAA==
X-Change-ID: 20261213-vfiocdev-612-414780fc243c
To: stable@vger.kernel.org
Cc: alex.williamson@nvidia.com, alex@shazbot.org, kvm@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797174673; l=4265;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=zD81fWpaHjop0kC+3z9957Rna7TZUePvTIY8HIBonKM=;
 b=0QZWFZnNub+ck0D1afLmqdXiJ0xrHeuzP5N6NYmT0EnAtl1AZj8qzExdxaD1+jsgMjz1GE2HL
 hU6PTROVpHrD3btW5gXTvoTwGIt71QsxwwD8o6+WQNtDzPVdfAgd/SR
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Alex Williamson <alex.williamson@nvidia.com>

commit 258ba46543abdd36844f04bba8b4022a5731d873 upstream.

The cdev single-open check lives in vfio_df_open(), which runs at the
end of the bind ioctl, after vfio_df_ioctl_bind_iommufd() has already
updated state shared across all opens: vfio_df_check_token() can set
the PF vf_token and vfio_df_get_kvm_safe() records the caller's KVM
pointer in device->kvm and takes a reference.

A second cdev bind of an already-open device runs both, only to be
rejected in vfio_df_open().  The error path clears device->kvm and
drops the reference, tearing down the current opener's KVM association
and potentially resulting in an unbalanced reference on close or
premature release, while the vf_token remains clobbered.

Move the single-open check into vfio_df_ioctl_bind_iommufd() ahead of
both mutations, so a bind that cannot complete leaves the current
opener's state untouched.  df->group is NULL on this path, so a
non-zero open_count is exactly what vfio_df_open() rejected.  The test
in vfio_df_open() becomes redundant and is removed.

Return -EBUSY rather than -EINVAL here.  The arguments are not invalid,
the device is in use, which could be a transient condition due to a
delayed fput if the prior user is terminated.  This provides
compatibility with the group path, where a group open returns -EBUSY,
and users may choose bounded polling to detect such a transient
condition.

Fixes: 839e692fa4eb ("vfio: Make vfio_df_open() single open for device cdev path")
Fixes: 5fcc26969a16 ("vfio: Add VFIO_DEVICE_BIND_IOMMUFD")
Fixes: 86624ba3b522 ("vfio/pci: Do vf_token checks for VFIO_DEVICE_BIND_IOMMUFD")
Assisted-by: LLM
Reviewed-by: Jason Gunthorpe <jgg@nvidia.com>
Signed-off-by: Alex Williamson <alex.williamson@nvidia.com>
Reviewed-by: Kevin Tian <kevin.tian@intel.com>
Link: https://lore.kernel.org/r/20260911170429.1642480-2-alex.williamson@nvidia.com
Signed-off-by: Alex Williamson <alex@shazbot.org>
[ adapted to 6.12.y: place the guard before iommufd lookup ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.12.y has no VF token check in the cdev bind path, so the guard goes
right before the iommufd lookup, still under dev_set->lock, and
upstream's comment, which describes that token update, is left out.
The later check in vfio_df_open() is removed as upstream does.

Tested on v6.12.121: allmodconfig W=1 builds of
drivers/vfio/device_cdev.o and drivers/vfio/vfio_main.o, base vs
patched, no new warnings. Base and patched kernels boot under QEMU/KVM
and create a VFIO cdev, and the iommufd selftests give the same
per-case results on both; the guest has no assignable device, so the
second-open rejection itself was not exercised.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/vfio/device_cdev.c | 5 +++++
 drivers/vfio/vfio_main.c   | 7 -------
 2 files changed, 5 insertions(+), 7 deletions(-)

diff --git a/drivers/vfio/device_cdev.c b/drivers/vfio/device_cdev.c
index bb1817bd4ff31..e6bd6fa332801 100644
--- a/drivers/vfio/device_cdev.c
+++ b/drivers/vfio/device_cdev.c
@@ -93,6 +93,11 @@ long vfio_df_ioctl_bind_iommufd(struct vfio_device_file *df,
 		goto out_unlock;
 	}
 
+	if (device->open_count) {
+		ret = -EBUSY;
+		goto out_unlock;
+	}
+
 	df->iommufd = iommufd_ctx_from_fd(bind.iommufd);
 	if (IS_ERR(df->iommufd)) {
 		ret = PTR_ERR(df->iommufd);
diff --git a/drivers/vfio/vfio_main.c b/drivers/vfio/vfio_main.c
index 5dd0d6cea86c1..686e3ba14cfc7 100644
--- a/drivers/vfio/vfio_main.c
+++ b/drivers/vfio/vfio_main.c
@@ -566,13 +566,6 @@ int vfio_df_open(struct vfio_device_file *df)
 
 	lockdep_assert_held(&device->dev_set->lock);
 
-	/*
-	 * Only the group path allows the device to be opened multiple
-	 * times.  The device cdev path doesn't have a secure way for it.
-	 */
-	if (device->open_count != 0 && !df->group)
-		return -EINVAL;
-
 	device->open_count++;
 	if (device->open_count == 1) {
 		ret = vfio_df_device_first_open(df);

---
base-commit: 9d1a0a88d90ae4f45ec1a123b0a20ffd35ae54e4
change-id: 20261213-vfiocdev-612-414780fc243c

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

