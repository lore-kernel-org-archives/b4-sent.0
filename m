From: Bagus Hanindhito <hanindhito@bagus.my.id>
Date: Tue, 08 Dec 2026 19:55:25 +0000
Subject: [PATCH 2/2] drm/xe: Return the mapping error from xe_dma_buf_map()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-xe-dmabuf-segsize-v1-2-e2c3d54001b5@bagus.my.id>
References: <20261208-xe-dmabuf-segsize-v1-0-e2c3d54001b5@bagus.my.id>
In-Reply-To: <20261208-xe-dmabuf-segsize-v1-0-e2c3d54001b5@bagus.my.id>
To: Matthew Brost <matthew.brost@intel.com>, 
 =?utf-8?q?Thomas_Hellstr=C3=B6m?= <thomas.hellstrom@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>
Cc: intel-xe@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Bagus Hanindhito <hanindhito@bagus.my.id>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796759732; l=1552;
 i=hanindhito@bagus.my.id; s=20261208; h=from:subject:message-id;
 bh=Cv9b7psIspTl9D2rarmp046pG+7yDyF8KBaAmLU1EMo=;
 b=DNwzcNrGDj16yBIQxKolHuhqGau1i0NtLbEiNj3OrrZv4vI3pRFkhaTeaEQJJ4F954wZ2v5g2
 HEHYkohQm+oDBxN1QuJfNLewH/tH4rHa10YA0mt6oOfPoIjekJ2ht+w
X-Developer-Key: i=hanindhito@bagus.my.id; a=ed25519;
 pk=0+Cz2ZVMrTO0M0BA4K5O3pTzRtODR/t9e15u1KX/sz4=
X-Endpoint-Received: by B4 Relay for hanindhito@bagus.my.id/20261208 with auth_id=1807
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xe_dma_buf_map() returns -EBUSY when dma_map_sgtable() fails. The error
reaches userspace from DRM_IOCTL_XE_VM_BIND when the BO being bound is
an imported dma-buf whose attachment gets mapped during validation.
For VM_BIND, -EBUSY means that a user fence is still busy, and
userspace drivers retry the ioctl on it: Intel's compute runtime
retries without limit, so a mapping that cannot succeed leaves the
process stuck in the retry loop.

Return the error from dma_map_sgtable() instead.

Fixes: dd08ebf6c352 ("drm/xe: Introduce a new DRM driver for Intel GPUs")
Signed-off-by: Bagus Hanindhito <hanindhito@bagus.my.id>
---
 drivers/gpu/drm/xe/xe_dma_buf.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/xe/xe_dma_buf.c b/drivers/gpu/drm/xe/xe_dma_buf.c
index 1339b0b48..da40beb79 100644
--- a/drivers/gpu/drm/xe/xe_dma_buf.c
+++ b/drivers/gpu/drm/xe/xe_dma_buf.c
@@ -158,8 +158,9 @@ static struct sg_table *xe_dma_buf_map(struct dma_buf_attachment *attach,
 			return ERR_PTR(r);
 		}
 
-		if (dma_map_sgtable(attach->dev, sgt, dir,
-				    DMA_ATTR_SKIP_CPU_SYNC))
+		r = dma_map_sgtable(attach->dev, sgt, dir,
+				    DMA_ATTR_SKIP_CPU_SYNC);
+		if (r)
 			goto error_free;
 		break;
 
@@ -181,7 +182,7 @@ static struct sg_table *xe_dma_buf_map(struct dma_buf_attachment *attach,
 error_free:
 	sg_free_table(sgt);
 	kfree(sgt);
-	return ERR_PTR(-EBUSY);
+	return ERR_PTR(r);
 }
 
 static void xe_dma_buf_unmap(struct dma_buf_attachment *attach,

-- 
2.51.0

