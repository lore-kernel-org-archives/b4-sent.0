From: Zijie Zhao <zzjas98@gmail.com>
Date: Wed, 02 Dec 2026 21:09:12 -0600
Subject: [PATCH] drm/gem-dma: Read vaddr before dropping the object
 reference
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-kbug-l955-v1-1-54b0fdfb7a63@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFfdEGsC/yXM0QpAMBTG8VdZ59rK6Kh5FblgjjlotCEl7264+
 epXX/8LAnmmAKW4wNPBgRcXoRIBZmicJcldNGRpVqg4cmp3K2eNKJHyAnWnDKKC+F899Xx+rar
 +HfZ2JLO9AbjvB1NlTIttAAAA
X-Change-ID: 20261202-kbug-l955-5e3659d1c551
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>
Cc: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Benjamin Gaignard <benjamin.gaignard@linaro.org>, 
 dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796267351; l=1789;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=pFtV0QooInId6POhS3tCXX787Pgi5aRJ177beMCiVhw=;
 b=NXCB3TtHPXsNQuAdT2bLiqw7s1TALPVJ2mXWUFQv5AEsQbm9AsH7m9UOtMfQqx/gWBZaPahMQ
 8WkDq60hGojCe5ogHTEBks9jYos1tWFXoxFZdw4lklaFYtvFuvA07KT
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_gem_dma_get_unmapped_area() reads dma_obj->vaddr after
drm_gem_object_put(), which may have dropped the last reference and
freed the object. Read it before the put.

Found by a static analysis tool.

Fixes: 62a0d98a188c ("drm: allow to use mmuless SoC")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/gpu/drm/drm_gem_dma_helper.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/gpu/drm/drm_gem_dma_helper.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/drm_gem_dma_helper.c b/drivers/gpu/drm/drm_gem_dma_helper.c
index 7d9612075d31..8c305f7ad969 100644
--- a/drivers/gpu/drm/drm_gem_dma_helper.c
+++ b/drivers/gpu/drm/drm_gem_dma_helper.c
@@ -355,6 +355,7 @@ unsigned long drm_gem_dma_get_unmapped_area(struct file *filp,
 	struct drm_file *priv = filp->private_data;
 	struct drm_device *dev = priv->minor->dev;
 	struct drm_vma_offset_node *node;
+	unsigned long ret;
 
 	if (drm_dev_is_unplugged(dev))
 		return -ENODEV;
@@ -390,10 +391,11 @@ unsigned long drm_gem_dma_get_unmapped_area(struct file *filp,
 	}
 
 	dma_obj = to_drm_gem_dma_obj(obj);
+	ret = dma_obj->vaddr ? (unsigned long)dma_obj->vaddr : -EINVAL;
 
 	drm_gem_object_put(obj);
 
-	return dma_obj->vaddr ? (unsigned long)dma_obj->vaddr : -EINVAL;
+	return ret;
 }
 EXPORT_SYMBOL_GPL(drm_gem_dma_get_unmapped_area);
 #endif

---
base-commit: 4d6d0a4639a335df10598e6a4373299bc3f167c0
change-id: 20261202-kbug-l955-5e3659d1c551

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

