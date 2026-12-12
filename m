From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 12 Dec 2026 16:27:45 +0000
Subject: [PATCH 6.12.y 1/2] drm/v3d: Fix return if scheduler initialization
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261212-v3d-612-v1-1-7c9ae84142aa@certik.com>
References: <20261212-v3d-612-v1-0-7c9ae84142aa@certik.com>
In-Reply-To: <20261212-v3d-612-v1-0-7c9ae84142aa@certik.com>
To: stable@vger.kernel.org
Cc: mcanal@igalia.com, mwen@igalia.com, itoral@igalia.com, 
 dri-devel@lists.freedesktop.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797092864; l=1688;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=Oy+Q8+jLRfFbUbgGMfN7/h/NKcz5ld0aanDsKaBMAnE=;
 b=2sa3CLz+R/3uWYfmZLu/3bcKQ4BRM72ys6RZQSvTdmDEFEA5DbDhepslucp1wyLyiS9OaPGnW
 B11m+PQAlrjD4bCLBqwRt5H7fEC+yz+iLkJFN82rl7x/FkQsF03RR4k
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Maíra Canal <mcanal@igalia.com>

commit 56cf76ed784fe5347c9305f7f0f3d0f9cb8d8a3b upstream.

If the scheduler initialization fails, GEM initialization must fail as
well. Therefore, if `v3d_sched_init()` fails, free the DMA memory
allocated and return the error value in `v3d_gem_init()`.

Signed-off-by: Maíra Canal <mcanal@igalia.com>
Reviewed-by: Iago Toral Quiroga <itoral@igalia.com>
Link: https://patchwork.freedesktop.org/patch/msgid/20240923141348.2422499-4-mcanal@igalia.com
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Prerequisite for the next patch: without it, 6.12.y's v3d_sched_init()
would drop the error if allocating the ordered timeout workqueue fails.
Applies cleanly.

Tested on v6.12.121: allmodconfig W=1 build (COMPILE_TEST, DRM_V3D=m)
of drivers/gpu/drm/v3d, base vs patched, no new warnings. Boots under
QEMU/KVM; the guest has no V3D device, so the timeout path itself is
build-only.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 drivers/gpu/drm/v3d/v3d_gem.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/v3d/v3d_gem.c b/drivers/gpu/drm/v3d/v3d_gem.c
index 175304977daf3..a94faf42d9b3b 100644
--- a/drivers/gpu/drm/v3d/v3d_gem.c
+++ b/drivers/gpu/drm/v3d/v3d_gem.c
@@ -294,8 +294,9 @@ v3d_gem_init(struct drm_device *dev)
 	ret = v3d_sched_init(v3d);
 	if (ret) {
 		drm_mm_takedown(&v3d->mm);
-		dma_free_coherent(v3d->drm.dev, 4096 * 1024, (void *)v3d->pt,
+		dma_free_coherent(v3d->drm.dev, pt_size, (void *)v3d->pt,
 				  v3d->pt_paddr);
+		return ret;
 	}
 
 	return 0;

-- 
2.43.0

