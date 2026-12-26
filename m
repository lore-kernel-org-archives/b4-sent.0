From: Ilia Snezhkov <iasnezhkov@gmail.com>
To: boris.brezillon@collabora.com, robh@kernel.org, steven.price@arm.com, 
 adrian.larumbe@collabora.com
Cc: maarten.lankhorst@linux.intel.com, mripard@kernel.org, 
 tzimmermann@suse.de, airlied@gmail.com, simona@ffwll.ch, 
 dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] drm/panfrost: Init coherency features after hw_features
Date: Sat, 26 Dec 2026 08:28:28 +0000
Message-Id: <20261226082828.74531-1-iasnezhkov@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798273708; l=4007;
 i=iasnezhkov@gmail.com; s=mindone2026; h=from:subject:message-id;
 bh=/30DnU0izhIMFxKE3lO1OaZzfrIyEAQXZ5Kw/OWDxmU=;
 b=gDfn8KjvwjlP46fFOCkigStrTsygcDIf8bpaVJmsZu5l3Rbe7SL8VcKpufPO//mmoXTzhMqBO
 yN4x0IZNOL5CLlxzVit4+cVAhUewwqX+69IXx/sTV3Rg7WR3G/Q/PIR
X-Developer-Key: i=iasnezhkov@gmail.com; a=ed25519;
 pk=hQgXfiWi4ukk2jh4BHu1vRVhg9BUivo//AFp50AKMag=
X-Endpoint-Received: by B4 Relay for iasnezhkov@gmail.com/mindone2026 with auth_id=1643
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

panfrost_gpu_init_features() checks HW_FEATURE_COHERENCY_REG before
matching the model and filling pfdev->features.hw_features. Since
hw_features is still zeroed, GPU_COHERENCY_FEATURES is never read and
coherency_features always falls back to BIT(COHERENCY_ACE_LITE).

On Bifrost and Valhall this breaks full coherency detection (affecting
selected_coherency and skipping the perfcnt cache flush) and stops the
Mali-G71 quirk in panfrost_gpu_init_quirks() from matching.

Move the coherency setup after bitmap_from_u64().

Fixes: 2396d65d94fc ("drm/panfrost: Expose the selected coherency protocol to the UMD")
Cc: stable@vger.kernel.org
Signed-off-by: Ilia Snezhkov <iasnezhkov@gmail.com>
---
Found while porting panfrost fixes to an out-of-tree driver (assisted
by Gemini). Apply-checked against drm-misc-next and drm-misc-fixes; not
runtime-tested on a coherent board.

 drivers/gpu/drm/panfrost/panfrost_gpu.c | 40 ++++++++++++-------------
 1 file changed, 20 insertions(+), 20 deletions(-)

diff --git a/drivers/gpu/drm/panfrost/panfrost_gpu.c b/drivers/gpu/drm/panfrost/panfrost_gpu.c
index 6081b27..12e93e9 100644
--- a/drivers/gpu/drm/panfrost/panfrost_gpu.c
+++ b/drivers/gpu/drm/panfrost/panfrost_gpu.c
@@ -267,26 +267,6 @@ static int panfrost_gpu_init_features(struct panfrost_device *pfdev)
 	pfdev->features.thread_max_workgroup_sz = gpu_read(pfdev, GPU_THREAD_MAX_WORKGROUP_SIZE);
 	pfdev->features.thread_max_barrier_sz = gpu_read(pfdev, GPU_THREAD_MAX_BARRIER_SIZE);
 
-	if (panfrost_has_hw_feature(pfdev, HW_FEATURE_COHERENCY_REG))
-		pfdev->features.coherency_features = gpu_read(pfdev, GPU_COHERENCY_FEATURES);
-	else
-		pfdev->features.coherency_features = BIT(COHERENCY_ACE_LITE);
-
-	BUILD_BUG_ON(COHERENCY_ACE_LITE != DRM_PANFROST_GPU_COHERENCY_ACE_LITE);
-	BUILD_BUG_ON(COHERENCY_ACE != DRM_PANFROST_GPU_COHERENCY_ACE);
-	BUILD_BUG_ON(COHERENCY_NONE != DRM_PANFROST_GPU_COHERENCY_NONE);
-
-	if (!pfdev->coherent) {
-		pfdev->features.selected_coherency = COHERENCY_NONE;
-	} else if (pfdev->features.coherency_features & BIT(COHERENCY_ACE)) {
-		pfdev->features.selected_coherency = COHERENCY_ACE;
-	} else if (pfdev->features.coherency_features & BIT(COHERENCY_ACE_LITE)) {
-		pfdev->features.selected_coherency = COHERENCY_ACE_LITE;
-	} else {
-		drm_WARN(&pfdev->base, true, "No known coherency protocol supported");
-		pfdev->features.selected_coherency = COHERENCY_NONE;
-	}
-
 	pfdev->features.afbc_features = gpu_read(pfdev, GPU_AFBC_FEATURES);
 	for (i = 0; i < 4; i++)
 		pfdev->features.texture_features[i] = gpu_read(pfdev, GPU_TEXTURE_FEATURES(i));
@@ -362,6 +342,26 @@ static int panfrost_gpu_init_features(struct panfrost_device *pfdev)
 	bitmap_from_u64(pfdev->features.hw_features, hw_feat);
 	bitmap_from_u64(pfdev->features.hw_issues, hw_issues);
 
+	if (panfrost_has_hw_feature(pfdev, HW_FEATURE_COHERENCY_REG))
+		pfdev->features.coherency_features = gpu_read(pfdev, GPU_COHERENCY_FEATURES);
+	else
+		pfdev->features.coherency_features = BIT(COHERENCY_ACE_LITE);
+
+	BUILD_BUG_ON(COHERENCY_ACE_LITE != DRM_PANFROST_GPU_COHERENCY_ACE_LITE);
+	BUILD_BUG_ON(COHERENCY_ACE != DRM_PANFROST_GPU_COHERENCY_ACE);
+	BUILD_BUG_ON(COHERENCY_NONE != DRM_PANFROST_GPU_COHERENCY_NONE);
+
+	if (!pfdev->coherent) {
+		pfdev->features.selected_coherency = COHERENCY_NONE;
+	} else if (pfdev->features.coherency_features & BIT(COHERENCY_ACE)) {
+		pfdev->features.selected_coherency = COHERENCY_ACE;
+	} else if (pfdev->features.coherency_features & BIT(COHERENCY_ACE_LITE)) {
+		pfdev->features.selected_coherency = COHERENCY_ACE_LITE;
+	} else {
+		drm_WARN(&pfdev->base, true, "No known coherency protocol supported");
+		pfdev->features.selected_coherency = COHERENCY_NONE;
+	}
+
 	dev_info(pfdev->base.dev, "mali-%s id 0x%x major 0x%x minor 0x%x status 0x%x",
 		 name, gpu_id, major, minor, status);
 	dev_info(pfdev->base.dev, "features: %64pb, issues: %64pb",
-- 
2.54.0 (Apple Git-157)


