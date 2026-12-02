From: bob <bobmcd@tuta.io>
Date: Thu, 03 Dec 2026 01:21:43 +0530
Subject: [PATCH] drm/panfrost: fix kernel-doc of the shrinker init/fini
 functions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-fix-h2-panfrost-shrinker-doc-v1-1-7a54a0986f4b@tuta.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXM0QrCMAxA0V8ZeTawRnHgr4gPNU1tFNqRTBHG/
 t2qjwcudwUXU3E4DSuYvNS11Y6wG4BLrDdBTd1AIx0DjXvM+sZCOMearfmCXkzrQwxTY5zowCn
 EKRMH6IvZpPe//fnytz+vd+Hl+4Rt+wBka+u8gAAAAA==
X-Change-ID: 20261203-fix-h2-panfrost-shrinker-doc-724cd1a7f2c1
To: Boris Brezillon <boris.brezillon@collabora.com>, 
 Rob Herring <robh@kernel.org>, Steven Price <steven.price@arm.com>, 
 =?utf-8?q?Adri=C3=A1n_Larumbe?= <adrian.larumbe@collabora.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, bob <bobmcd@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796241103; l=2892;
 i=bobmcd@tuta.io; s=bobkernel; h=from:subject:message-id;
 bh=hIKsNBNuKiw1BsZo4A8+2fVaF6N8pPhDxFiyWzzwmEE=;
 b=bKc3H5F9S0fT2GVt95gtqDDYka5M7Tkc5O0djZvmY4/RmxwH79swR63gwmWxl7OCwKM7UXs2B
 o6qyJa3vgt4D0z8KldMhJtvfS8tfwq2GFgOn7EfMC7pJhSXh07//b+W
X-Developer-Key: i=bobmcd@tuta.io; a=ed25519;
 pk=1I3MOmmgXLU7ne0uZsAkBoECke8R/Utq8jOgu673kT8=
X-Endpoint-Received: by B4 Relay for bobmcd@tuta.io/bobkernel with auth_id=1726
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 80c4ff19d938 ("drm/panfrost: Move shrinker initialization and
unplug one level down") changed panfrost_gem_shrinker_init() and
panfrost_gem_shrinker_cleanup() to take a struct panfrost_device *pfdev
instead of a struct drm_device *dev, and renamed the latter to
panfrost_gem_shrinker_fini(). It left the kernel-doc comments behind, so
scripts/kernel-doc warns:

  function parameter 'pfdev' not described in 'panfrost_gem_shrinker_init'
  Excess function parameter 'dev' description in
    'panfrost_gem_shrinker_init'
  function parameter 'pfdev' not described in 'panfrost_gem_shrinker_fini'
  expecting prototype for panfrost_gem_shrinker_cleanup(). Prototype was
    for panfrost_gem_shrinker_fini() instead

Document @pfdev instead of @dev in both comments and use the current
function name in the second one. While at it, add the Return: section
that "scripts/kernel-doc -Wall" asks for on panfrost_gem_shrinker_init().

Documentation only, no functional change.

This issue was found with scripts/kernel-doc by an AI coding assistant
(Claude Opus 5.5), which also drafted this patch. It has been checked
with scripts/kernel-doc -none -Wall (no warnings remain for the file),
and compile-tested with W=1 and smatch on x86_64 allmodconfig without
new warnings. Not runtime-tested (documentation-only change).

Fixes: 80c4ff19d938 ("drm/panfrost: Move shrinker initialization and unplug one level down")
Signed-off-by: bob <bobmcd@tuta.io>
---
drm/panfrost: fix kernel-doc of the shrinker init/fini functions
---
 drivers/gpu/drm/panfrost/panfrost_gem_shrinker.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/panfrost/panfrost_gem_shrinker.c b/drivers/gpu/drm/panfrost/panfrost_gem_shrinker.c
index 72cd7a165e6d..6766ee985033 100644
--- a/drivers/gpu/drm/panfrost/panfrost_gem_shrinker.c
+++ b/drivers/gpu/drm/panfrost/panfrost_gem_shrinker.c
@@ -91,9 +91,11 @@ panfrost_gem_shrinker_scan(struct shrinker *shrinker, struct shrink_control *sc)
 
 /**
  * panfrost_gem_shrinker_init - Initialize panfrost shrinker
- * @dev: DRM device
+ * @pfdev: Panfrost device
  *
  * This function registers and sets up the panfrost shrinker.
+ *
+ * Return: 0 on success, -ENOMEM if the shrinker could not be allocated.
  */
 int panfrost_gem_shrinker_init(struct panfrost_device *pfdev)
 {
@@ -114,8 +116,8 @@ int panfrost_gem_shrinker_init(struct panfrost_device *pfdev)
 }
 
 /**
- * panfrost_gem_shrinker_cleanup - Clean up panfrost shrinker
- * @dev: DRM device
+ * panfrost_gem_shrinker_fini - Clean up panfrost shrinker
+ * @pfdev: Panfrost device
  *
  * This function unregisters the panfrost shrinker.
  */

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261203-fix-h2-panfrost-shrinker-doc-724cd1a7f2c1

Best regards,
--  
bob <bobmcd@tuta.io>

