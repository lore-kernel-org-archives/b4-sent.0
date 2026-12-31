From: Zakaria Mahsin <zakariamahsin@gmail.com>
Date: Wed, 30 Dec 2026 21:30:41 -0500
Subject: [PATCH v2] drm/nouveau/kms: fix dithering_depth property
 comparison
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-nouveau-dithering-depth-v2-1-44b3b5a0f8a1@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNSwrDIBRFtxLeuK+o+dGOuo+SQeInPmg0qJGWk
 L3XZgMdngvn3B2iDqQj3Ksdgs4UybsC4lKBtKObNZIqDIKJjouaofNb1uOGipItqptR6TVZbCd
 za42RvTI1FHsN2tD7LD+HwpZi8uFzHmX+W/83M0eOsmmmSbGOqb55zMtIr6v0CwzHcXwBU638u
 L4AAAA=
X-Change-ID: 20261230-nouveau-dithering-depth-5bf95ffc7df3
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Zakaria Mahsin <zakariamahsin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798684243; l=1458;
 i=zakariamahsin@gmail.com; s=20261230; h=from:subject:message-id;
 bh=oFnvBaAY1UzSOv8zh84EZB7LHUA28NF/Ol2M+xv48QQ=;
 b=oAkGNyMkgHePc6FNhEcp1+3BTX9zLNHMJ5vV0uRxo7gcM/ImR7M+JOWOsQbVboW0PB6hqpsQg
 Y76kNyAhP/9BNq3wDZFPCZmnatzT8/eNuT8iDz35Elief/SEuJy66uS
X-Developer-Key: i=zakariamahsin@gmail.com; a=ed25519;
 pk=WukH/6OoGhMOIA/gLTqU78a8g33CbROoxyCWwJGYQuc=
X-Endpoint-Received: by B4 Relay for zakariamahsin@gmail.com/20261230 with auth_id=2057
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In nouveau_conn_atomic_set_property(), handling of the dithering_depth
property erroneously compares val against asyc->dither.mode instead of
asyc->dither.depth. Fix the comparison so updating dithering_depth works
properly when val matches the current dithering_mode.

Fixes: 616915ec7629 ("drm/nouveau/kms: subclass atomic connector state")
Signed-off-by: Zakaria Mahsin <zakariamahsin@gmail.com>
---
Changes in v2:
- EDITME: describe what is new in this series revision.
- EDITME: use bulletpoints and terse descriptions.
- Link to v1: https://lore.kernel.org/r/20261230-nouveau-dithering-depth-v1-1-c44bbd060d74@gmail.com
---
 drivers/gpu/drm/nouveau/nouveau_connector.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_connector.c b/drivers/gpu/drm/nouveau/nouveau_connector.c
index ebaa29fcd..435cda0ef 100644
--- a/drivers/gpu/drm/nouveau/nouveau_connector.c
+++ b/drivers/gpu/drm/nouveau/nouveau_connector.c
@@ -195,7 +195,7 @@ nouveau_conn_atomic_set_property(struct drm_connector *connector,
 		}
 	} else
 	if (property == disp->dithering_depth) {
-		if (asyc->dither.mode != val) {
+		if (asyc->dither.depth != val) {
 			asyc->dither.depth = val;
 			asyc->set.dither = true;
 		}

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261230-nouveau-dithering-depth-5bf95ffc7df3

Best regards,
-- 
Zakaria Mahsin <zakariamahsin@gmail.com>

