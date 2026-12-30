From: Shahak Morag <smorag@akamai.com>
Date: Wed, 30 Dec 2026 16:49:23 +0200
Subject: [PATCH v2] accel/ivpu: Check the exported object in
 ivpu_gem_prime_handle_to_fd()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-p-17-v2-1-85a178f60c0d@akamai.com>
X-B4-Tracking: v=1; b=H4sIAPIZNWsC/zWNyw6CMBBFf4XM2jHMRIW68j8Mi7YUGQ2PtNhoS
 P9dHnF5knPPnSE4Ly7ANZvBuyhBhn4BPmRgW90/HEq9MHDOF2IucUQq0FhDSp/pVKgGFnX0rpH
 PlrlXO4e3eTo7rdvVaCVMg/9uP5FW759UezISEirV1IZLVpQXN/3SnZajHTqoUko/PGFB9KsAA
 AA=
X-Change-ID: 20261228-p-17-bcb19a51479f
To: Karol Wachowski <karol.wachowski@linux.intel.com>, 
 Andrzej Kacprowski <andrzej.kacprowski@linux.intel.com>, 
 Dawid Osuchowski <dawid.osuchowski@linux.intel.com>, 
 Oded Gabbay <ogabbay@kernel.org>, Sumit Semwal <sumits@kernel.org>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 Philipp Stanner <phasta@kernel.org>
Cc: dri-devel@lists.freedesktop.org, linux-media@vger.kernel.org, 
 linaro-mm-sig@lists.linaro.org, Arad Cohen <arcohen@akamai.com>, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798642162; l=4046;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=0o7Z4GamUceFIEl39rs9B4mhCQwirWEtVDJHLdgvfBI=;
 b=NEjNcG9JhCWlQXRKll9oQN/+smmjOeDCry7QHRVHB1ZOI4UVWecT5qL1movtRimtX97Y/VbsF
 rsReGY4TsNxDuy8uS+FHvcX4PbdppJAYIV7Qvg07KThq3V7/nCynzUN
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ivpu_gem_prime_handle_to_fd() looks up the handle, checks that the
object is not imported, drops the reference and then calls
drm_gem_prime_handle_to_fd(), which looks up the handle again. If the
handle is closed and reused for another object in between, for example
a userptr buffer (which is an imported object), the dma-buf of that
object is exported after all. Importing it through another open file
creates a buffer without the DRM_IVPU_BO_READ_ONLY flag of the userptr
buffer, so the NPU can write to pages that were pinned for reading only.

Commit 7dd57d7a6350 ("accel/ivpu: Disallow re-exporting imported GEM
objects") added the check, but it is not done on the object that is
exported.

Keep the reference to the checked object, get the dma-buf with
drm_gem_prime_handle_to_dmabuf() and compare dmabuf->priv with that
object; drm_gem_prime_export() stores the exported object there. Only
install a file descriptor if they match. Otherwise the handle now refers
to another object and the export is rejected.

Reserve the file descriptor first, like drm_gem_prime_handle_to_fd()
does, so that running out of descriptors does not leave a new dma-buf
cached on the object.

Found with an AI-assisted code review (Claude Code), not reproduced.
The fix and this message were written with AI assistance.
Compile-tested only; not tested on NPU hardware.

Fixes: 7dd57d7a6350 ("accel/ivpu: Disallow re-exporting imported GEM objects")
Cc: stable@vger.kernel.org # v7.3+
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
The stable tag starts at v7.3, because dma_buf_fd_install() does not
exist before.

Changes in v2:
- reserve the file descriptor before the dma-buf is exported (Sashiko)
- describe the check of dmabuf->priv
- Link to v1: https://patch.msgid.link/20261229-p-17-v1-1-99fdb2829107@akamai.com
---
 drivers/accel/ivpu/ivpu_drv.c | 39 ++++++++++++++++++++++++++++++++++++---
 1 file changed, 36 insertions(+), 3 deletions(-)

diff --git a/drivers/accel/ivpu/ivpu_drv.c b/drivers/accel/ivpu/ivpu_drv.c
index 2c761a6aa6ca..675224e0609e 100644
--- a/drivers/accel/ivpu/ivpu_drv.c
+++ b/drivers/accel/ivpu/ivpu_drv.c
@@ -3,6 +3,8 @@
  * Copyright (C) 2020-2026 Intel Corporation
  */
 
+#include <linux/dma-buf.h>
+#include <linux/file.h>
 #include <linux/firmware.h>
 #include <linux/module.h>
 #include <linux/pci.h>
@@ -617,6 +619,8 @@ static int ivpu_gem_prime_handle_to_fd(struct drm_device *dev, struct drm_file *
 				       u32 handle, u32 flags, int *prime_fd)
 {
 	struct drm_gem_object *obj;
+	struct dma_buf *dmabuf;
+	int ret, fd;
 
 	obj = drm_gem_object_lookup(file_priv, handle);
 	if (!obj)
@@ -624,13 +628,42 @@ static int ivpu_gem_prime_handle_to_fd(struct drm_device *dev, struct drm_file *
 
 	if (drm_gem_is_imported(obj)) {
 		/* Do not allow re-exporting */
-		drm_gem_object_put(obj);
-		return -EOPNOTSUPP;
+		ret = -EOPNOTSUPP;
+		goto out_put;
 	}
 
+	fd = get_unused_fd_flags(flags);
+	if (fd < 0) {
+		ret = fd;
+		goto out_put;
+	}
+
+	dmabuf = drm_gem_prime_handle_to_dmabuf(dev, file_priv, handle, flags);
+	if (IS_ERR(dmabuf)) {
+		ret = PTR_ERR(dmabuf);
+		goto out_put_fd;
+	}
+
+	/*
+	 * The handle was looked up again and may now refer to another,
+	 * possibly imported, object. Only export the object checked above.
+	 */
+	if (dmabuf->priv != obj) {
+		dma_buf_put(dmabuf);
+		ret = -EOPNOTSUPP;
+		goto out_put_fd;
+	}
+
+	dma_buf_fd_install(dmabuf, fd);
+	*prime_fd = fd;
 	drm_gem_object_put(obj);
+	return 0;
 
-	return drm_gem_prime_handle_to_fd(dev, file_priv, handle, flags, prime_fd);
+out_put_fd:
+	put_unused_fd(fd);
+out_put:
+	drm_gem_object_put(obj);
+	return ret;
 }
 
 static const struct drm_driver driver = {

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-17-bcb19a51479f

Best regards,
--  
Shahak Morag <smorag@akamai.com>

