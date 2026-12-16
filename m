From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Wed, 16 Dec 2026 11:41:13 +0300
Subject: [PATCH] drm/amd/display: Initialize DM IRQ lists before allocating
 workqueues
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261216-dm-irq-init-lists-v1-1-1e12b2289278@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3M0QqCQBAF0F8Z7rMD7kKr7q9ED6ZTXbCtdiQE8
 d+DzgecHW6V5siyo9qXzldBltAIpsdY7qackQWxjSnEkHR+KutHWbjqQl9dU3ca7RqHoe8mNIJ
 3tRu3/3m+HMcPOaXn2WMAAAA=
X-Change-ID: 20261216-dm-irq-init-lists-675aeb29987c
To: Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Rodrigo Siqueira <siqueira@igalia.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Geoffrey McRae <geoffrey.mcrae@amd.com>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797410475; l=3584;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=o20ckw2+rQnvxtuD+WuHzz+nAVwINJANfvPGlXmDXbU=;
 b=OLonKpNYiJIgrHvfO+y0uSfOqhxqG2opFuHqSYMNNSBKi/p81YerqexV9TxJnSoTmOHzYUv9d
 YhzPiJgX8htBSjpciWEHR17eYuQbb9Dyvo8CVlBoWYKIlCB4YpnFazx
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

amdgpu_dm_irq_init() allocates two workqueues and returns -ENOMEM if
either allocation fails. Both returns happen before the
irq_handler_list_low_tab[] and irq_handler_list_high_tab[] list heads
are initialized.

On that failure, amdgpu_dm_init() jumps to its error label, which calls
amdgpu_dm_fini() and so amdgpu_dm_irq_fini(). That runs
list_splice_init() on each list head. adev is zero-allocated, so the
heads are still {NULL, NULL}. list_empty() returns false, and
__list_splice() writes through the NULL list->next. The probe oopses in
amdgpu_dm_irq_fini() with the IRQ table spinlock held instead of
failing cleanly.

This affects every ASIC that uses DC, since amdgpu_dm_irq_init() is the
first thing in amdgpu_dm_init() that can fail. It needs a workqueue
allocation failure during probe, e.g. from fault injection.

Initialize the list heads before the first allocation so
amdgpu_dm_irq_fini() sees empty lists on this path.

Fixes: 4a209ac67491 ("drm/amd/display: Use unbound workqueues for deferred DM work")
Cc: stable@vger.kernel.org
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
I found this while going through the amdgpu_dm_init() error path with
an AI coding assistant (Claude). It also helped me test the fix and
draft the patch.

Tested on amd-staging-drm-next e7b61e848adb. The W=1 build of
amdgpu_dm_irq.o is clean, and the amdgpu_dm KUnit suite passes
(1968/1968 on UML, with CONFIG_DEBUG_OBJECTS_WORK=y).

To check the crash itself, I used a local hack (not part of this patch)
that makes one of the two alloc_workqueue() calls return NULL and then
calls amdgpu_dm_irq_fini(). Without the fix, both cases crash at
amdgpu_dm_irq_fini+0xae on UML. With it, both pass. I haven't tried
fault injection on real hardware.

There's no KUnit test in the patch, since forcing alloc_workqueue() to
fail needs a test-only hook in the driver. I can send one if you want
it.
---
 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c | 17 +++++++++--------
 1 file changed, 9 insertions(+), 8 deletions(-)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
index 58470dd5a074..77067fd6ccf5 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
@@ -400,6 +400,15 @@ int amdgpu_dm_irq_init(struct amdgpu_device *adev)
 	spin_lock_init(&adev->dm.irq_handler_list_table_lock);
 	spin_lock_init(&adev->dm.irq_reg_lock);
 
+	/* amdgpu_dm_init() calls amdgpu_dm_irq_fini() even if this fails */
+	for (src = 0; src < DAL_IRQ_SOURCES_NUMBER; src++) {
+		/* low context handler list init */
+		lh = &adev->dm.irq_handler_list_low_tab[src];
+		INIT_LIST_HEAD(lh);
+		/* high context handler init */
+		INIT_LIST_HEAD(&adev->dm.irq_handler_list_high_tab[src]);
+	}
+
 	adev->dm.irq_wq = alloc_workqueue("amdgpu_dm_irq",
 		WQ_UNBOUND | WQ_HIGHPRI, 0);
 
@@ -415,14 +424,6 @@ int amdgpu_dm_irq_init(struct amdgpu_device *adev)
 		return -ENOMEM;
 	}
 
-	for (src = 0; src < DAL_IRQ_SOURCES_NUMBER; src++) {
-		/* low context handler list init */
-		lh = &adev->dm.irq_handler_list_low_tab[src];
-		INIT_LIST_HEAD(lh);
-		/* high context handler init */
-		INIT_LIST_HEAD(&adev->dm.irq_handler_list_high_tab[src]);
-	}
-
 	return 0;
 }
 EXPORT_IF_KUNIT(amdgpu_dm_irq_init);

---
base-commit: e7b61e848adbfe70a19a9505852d853cd9c8ffde
change-id: 20261216-dm-irq-init-lists-675aeb29987c

Best regards,
-- 
Eren Özen <erenozen@protonmail.com>

