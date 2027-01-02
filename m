From: Matt Cabrices <mattcabrices@gmail.com>
Date: Sat, 02 Jan 2027 12:39:25 -0500
Subject: [PATCH] drm/imagination: Free MMU context if L2 page table init
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-imagination-mmu-context-leak-v1-1-3d04f4d24d29@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBA0auQWTNJOxJBr0Jc1HHEQVtIWwwJ4
 e5WXb7k52+QJKokOFcbRHlr0ikU2LoCfrgwCOqtGMhQa6whVO8GDS6XDr1fkKeQZc34EvdEe+K
 uoQMf24agLOYod11/+/7yd1quo3D+PmHfP09qKVKAAAAA
X-Change-ID: 20270102-imagination-mmu-context-leak-19c8423c6742
To: Alessio Belle <alessio.belle@imgtec.com>, 
 Luigi Santivetti <luigi.santivetti@imgtec.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: imagination@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 Matt Cabrices <mattcabrices@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798911636; l=1493;
 i=mattcabrices@gmail.com; s=20261227; h=from:subject:message-id;
 bh=jhV7j/mx0N7lF3dAbnQfYLZJ5AIbWP6bv+PTXpvM8Nc=;
 b=lw6ck4Csk4yay5N7kyBP+MV0BPqG7nbrBBe779grmRFdZwK7uhRUFdMHr4BY417TGDYaE5qKb
 bU/QPNqb9MtBr+a1KX2N54BoDd+3oOW/VPGQ2A+wlHnpiqMjeyg0Epo
X-Developer-Key: i=mattcabrices@gmail.com; a=ed25519;
 pk=O3EYwFJ6RGuQV3rCuhEBLpdFyMKFDsZy/HLXUaj1LU8=
X-Endpoint-Received: by B4 Relay for mattcabrices@gmail.com/20261227 with auth_id=2005
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In pvr_mmu_context_create(), if pvr_page_table_l2_init() fails, the
function returns ERR_PTR(err) without freeing the newly allocated
struct pvr_mmu_context.

Free ctx on the error path, matching pvr_page_table_l1_alloc() and
pvr_page_table_l0_alloc().

Found by code review with AI tools. Reproduced with a KUnit test under
QEMU that makes the DMA mapping fail: 1000 failed calls lose 16 MiB
without this change and nothing measurable with it. Not tested on real
hardware.

Fixes: ff5f643de0bf ("drm/imagination: Add GEM and VM related code")
Assisted-by: Gemini:gemini-4-neon
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Matt Cabrices <mattcabrices@gmail.com>
---
 drivers/gpu/drm/imagination/pvr_mmu.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/imagination/pvr_mmu.c b/drivers/gpu/drm/imagination/pvr_mmu.c
index 67e73d7d5..347b0f62f 100644
--- a/drivers/gpu/drm/imagination/pvr_mmu.c
+++ b/drivers/gpu/drm/imagination/pvr_mmu.c
@@ -1836,8 +1836,10 @@ struct pvr_mmu_context *pvr_mmu_context_create(struct pvr_device *pvr_dev)
 		return ERR_PTR(-ENOMEM);
 
 	err = pvr_page_table_l2_init(&ctx->page_table_l2, pvr_dev);
-	if (err)
+	if (err) {
+		kfree(ctx);
 		return ERR_PTR(err);
+	}
 
 	ctx->pvr_dev = pvr_dev;
 

---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20270102-imagination-mmu-context-leak-19c8423c6742

Best regards,
--  
Matt Cabrices <mattcabrices@gmail.com>

