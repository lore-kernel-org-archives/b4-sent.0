From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:56:40 +0200
Subject: [PATCH] accel/ivpu: Check the exported object in
 ivpu_gem_prime_handle_to_fd()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-17-v1-1-99fdb2829107@akamai.com>
X-B4-Tracking: v=1; b=H4sIAAeuM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdQ3PdpOQkQ8tEU0MTc8s0JaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAJWEe1xoAAAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549000; l=3313;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=PPU4AWRZ61LRhR8e+SefE6iH1HRrmCnhSHGBxtKGI3M=;
 b=T2h79UtC2ktyItendxc0WGziZyvSmA/n3x4WZ4u7KP+7AQoAHj9fvW1gidNJ0J8/uw8wxi174
 KNAbaWSg8YiBfd67zQGaupO4pw1ESFxPar56JrAP7Fhq3JBGiUij274
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ivpu_gem_prime_handle_to_fd() looks up the handle, checks that the
object is not imported, drops the reference and then calls
drm_gem_prime_handle_to_fd(), which looks up the handle again. If the
handle is closed and reused for another object in between, for example
a userptr buffer (which is an imported object), the dma-buf of that
object is exported after all. Importing it again creates a buffer
without the DRM_IVPU_BO_READ_ONLY flag of the userptr buffer.

Commit 7dd57d7a6350 ("accel/ivpu: Disallow re-exporting imported GEM
objects") added the check, but it is not done on the object that is
exported.

Keep the reference to the checked object, get the dma-buf with
drm_gem_prime_handle_to_dmabuf() and only install a file descriptor for
it if it is the dma-buf of that object, which is the case for every
dma-buf exported through the PRIME helpers. Otherwise the handle now
refers to another object and the export is rejected.

Found with an AI-assisted code review (Claude Code).
Compile-tested only; not tested on NPU hardware.

Fixes: 7dd57d7a6350 ("accel/ivpu: Disallow re-exporting imported GEM objects")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
 drivers/accel/ivpu/ivpu_drv.c | 35 +++++++++++++++++++++++++++++++----
 1 file changed, 31 insertions(+), 4 deletions(-)

diff --git a/drivers/accel/ivpu/ivpu_drv.c b/drivers/accel/ivpu/ivpu_drv.c
index 2c761a6aa6ca..b77b19c79f96 100644
--- a/drivers/accel/ivpu/ivpu_drv.c
+++ b/drivers/accel/ivpu/ivpu_drv.c
@@ -3,6 +3,7 @@
  * Copyright (C) 2020-2026 Intel Corporation
  */
 
+#include <linux/dma-buf.h>
 #include <linux/firmware.h>
 #include <linux/module.h>
 #include <linux/pci.h>
@@ -617,6 +618,8 @@ static int ivpu_gem_prime_handle_to_fd(struct drm_device *dev, struct drm_file *
 				       u32 handle, u32 flags, int *prime_fd)
 {
 	struct drm_gem_object *obj;
+	struct dma_buf *dmabuf;
+	int ret;
 
 	obj = drm_gem_object_lookup(file_priv, handle);
 	if (!obj)
@@ -624,13 +627,37 @@ static int ivpu_gem_prime_handle_to_fd(struct drm_device *dev, struct drm_file *
 
 	if (drm_gem_is_imported(obj)) {
 		/* Do not allow re-exporting */
-		drm_gem_object_put(obj);
-		return -EOPNOTSUPP;
+		ret = -EOPNOTSUPP;
+		goto out_put;
 	}
 
-	drm_gem_object_put(obj);
+	dmabuf = drm_gem_prime_handle_to_dmabuf(dev, file_priv, handle, flags);
+	if (IS_ERR(dmabuf)) {
+		ret = PTR_ERR(dmabuf);
+		goto out_put;
+	}
+
+	/*
+	 * The handle was looked up again and may now refer to another,
+	 * possibly imported, object. Only export the object checked above.
+	 */
+	if (dmabuf->priv != obj) {
+		dma_buf_put(dmabuf);
+		ret = -EOPNOTSUPP;
+		goto out_put;
+	}
 
-	return drm_gem_prime_handle_to_fd(dev, file_priv, handle, flags, prime_fd);
+	ret = dma_buf_fd(dmabuf, flags);
+	if (ret < 0) {
+		dma_buf_put(dmabuf);
+		goto out_put;
+	}
+
+	*prime_fd = ret;
+	ret = 0;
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

