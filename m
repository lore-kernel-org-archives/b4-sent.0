From: Egor Demkin <proshkapro25@gmail.com>
Date: Sun, 27 Dec 2026 18:13:29 +0300
Subject: [PATCH] drm/nouveau/dispnv50: Check return value of primary plane
 creation in nv50_head_create()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-fix-nouveau-head-base-error-check-v1-1-c32cf369a87a@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNwQrCMBCE4Vcpe3bBDdhSX0U8JOnURCGRjSlC6
 bsb2+N3mH9WKtCIQtduJcUSS8ypQU4d+WDTAxynZjJn04sxA8/xyynXBbZygJ3Y2QKGalb2Af7
 F4mSYZTRjLxdqnbeijfaP2/1wqe4J//mHadt+w6kK+oUAAAA=
X-Change-ID: 20261227-fix-nouveau-head-base-error-check-1b17f1929615
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Egor Demkin <proshkapro25@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798384410; l=2499;
 i=proshkapro25@gmail.com; s=default; h=from:subject:message-id;
 bh=h4HL35eEmhA2JHQNCSbXCXhNtcOWIG6bhyUkRjcVWOo=;
 b=21AY9NwD9uCBDGVSStqABbJ+8tbElg7f5x7n3qTStbs+TWVKO5WX/psIWH2L+8VnBnbzSbzEt
 CJNAZvqst9gCDp97A7O/qYFuoUx7aP+ueT6C90Mc7wvHPfNmXAWTVzz
X-Developer-Key: i=proshkapro25@gmail.com; a=ed25519;
 pk=lPvmeHvlHeXJlyelj/bUyf9EGXhEGGv1OIf1eEnVyME=
X-Endpoint-Received: by B4 Relay for proshkapro25@gmail.com/default with auth_id=2012
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In nv50_head_create(), the return value of nv50_base_new() (for
pre-GV100 displays) and the first nv50_wndw_new() call (for GV100+
primary planes) is immediately overwritten by the subsequent overlay
plane creation call without checking for failure.

If primary plane creation fails, `base` is left uninitialized on the
stack. When overlay and cursor creation subsequently succeed, `ret` is
0 and execution proceeds to dereference the uninitialized `base`
pointer in drm_crtc_init_with_planes() and
drm_crtc_enable_color_mgmt().

Guard both overlay creation calls with `if (ret == 0)`, matching the
existing check before nv50_curs_new().

Fixes: 6f78991fbcfe ("drm/nouveau/kms/nv50-: create primary plane before overlay planes")
Signed-off-by: Egor Demkin <proshkapro25@gmail.com>
---
Testing & Tooling Disclosure (Documentation/process/generated-content.rst):
- Detected via a Python static pattern scan for overwritten return
  values, followed by AI-assisted code review and patch drafting
  (Gemini), against commit a79543c10b20.
- Compile-tested on x86_64 with `make W=1 drivers/gpu/drm/nouveau/dispnv50/head.o`
  (0 warnings) and checked with `scripts/checkpatch.pl --strict` (0 issues).
- Not runtime-tested on Nouveau hardware.
---
 drivers/gpu/drm/nouveau/dispnv50/head.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/dispnv50/head.c b/drivers/gpu/drm/nouveau/dispnv50/head.c
index 6a3a93de0..73bd3ccc3 100644
--- a/drivers/gpu/drm/nouveau/dispnv50/head.c
+++ b/drivers/gpu/drm/nouveau/dispnv50/head.c
@@ -590,12 +590,14 @@ nv50_head_create(struct drm_device *dev, int index)
 
 	if (disp->disp->object.oclass < GV100_DISP) {
 		ret = nv50_base_new(drm, head->base.index, &base);
-		ret = nv50_ovly_new(drm, head->base.index, &ovly);
+		if (ret == 0)
+			ret = nv50_ovly_new(drm, head->base.index, &ovly);
 	} else {
 		ret = nv50_wndw_new(drm, DRM_PLANE_TYPE_PRIMARY,
 				    head->base.index * 2 + 0, &base);
-		ret = nv50_wndw_new(drm, DRM_PLANE_TYPE_OVERLAY,
-				    head->base.index * 2 + 1, &ovly);
+		if (ret == 0)
+			ret = nv50_wndw_new(drm, DRM_PLANE_TYPE_OVERLAY,
+					    head->base.index * 2 + 1, &ovly);
 	}
 	if (ret == 0)
 		ret = nv50_curs_new(drm, head->base.index, &curs);

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261227-fix-nouveau-head-base-error-check-1b17f1929615

Best regards,
--  
Egor Demkin <proshkapro25@gmail.com>

