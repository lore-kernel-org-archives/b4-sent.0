From: Aadhavan Pazhani <advnpzn@proton.me>
Date: Tue, 22 Dec 2026 01:13:50 +0530
Subject: [PATCH] drm/amd/display: fix backlight control on BOE094D LCD
 panels
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-boe094d-backlight-v1-1-df358bca0677@proton.me>
X-B4-Tracking: v=1; b=H4sIAHWBKWsC/yWMQQrDIBBFrxJm3QEVCWmvUroYdaq2jQmahELI3
 avN8n3+ezsUzpEL3LodMm+xxClVkJcObKDkGaOrDEqoXiql0EwsrtqhIfv+RB8WHNTQa02CrJB
 QvTnzM37/zfvj5LKaF9ulhdrDUGE0mZINbXJ5RBqdn1c8xeP4AV7bFXiYAAAA
X-Change-ID: 20261222-boe094d-backlight-828644a0ac01
To: amd-gfx@lists.freedesktop.org
Cc: Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Rodrigo Siqueira <siqueira@igalia.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 dri-devel@lists.freedesktop.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797882250; l=1954;
 i=advnpzn@proton.me; s=boe094d; h=from:subject:message-id;
 bh=G0iD6Zvbk/rUEXPdVrU7ZO4PScR3wTWCHQK+LgIW/Xs=;
 b=oiUbPKcVHFgadV9rM4BrBjiqDsqXyCctcZqxY3ZBiehf4L7tQVSoh1rrIsCyIuUAojDMadyjs
 ylugbcCg4zdAeBeqJdt9L2K8TPLzVixZpBEpdX+6VwFQ3PipqPQXoMh
X-Developer-Key: i=advnpzn@proton.me; a=ed25519;
 pk=CPzoe9wahdinXHkDk1bReqRP+v+uS99Vc+eXup6M9R4=
X-Endpoint-Received: by B4 Relay for advnpzn@proton.me/boe094d with auth_id=1953
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On an HP Victus 15-fb0xxx with Cezanne graphics, amdgpu incorrectly
identifies the internal BOE094D eDP LCD as OLED. Brightness changes
have no visible effect, max_brightness is 512000 and reading
actual_brightness fails.

Post-boot reads of DPCD 0x317 consistently returned 0xd7, which has
the OLED capability bit set despite the panel being an LCD.

Add BOE094D alongside BOE092A in apply_edid_quirks() to reuse the
existing remove_sink_ext_caps quirk.

Tested on 7.3.8-1-cachyos with identical kernel command lines and
automatic backlight selection. With the quirk applied, modetest
reports LCD (2) and max_brightness is 65535 and both the brightness
keys and desktop environment slider work as expected.

Closes: https://gitlab.freedesktop.org/drm/amd/-/work_items/6343
Signed-off-by: Aadhavan Pazhani <advnpzn@proton.me>
---
 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_helpers.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_helpers.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_helpers.c
index 2141f3cc0..85d208721 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_helpers.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_helpers.c
@@ -121,6 +121,7 @@ STATIC_IFN_KUNIT void apply_edid_quirks(struct dc_link *link, struct edid *edid,
 	case drm_edid_encode_panel_id('A', 'U', 'O', 0xA7AB):
 	case drm_edid_encode_panel_id('A', 'U', 'O', 0xE69B):
 	case drm_edid_encode_panel_id('B', 'O', 'E', 0x092A):
+	case drm_edid_encode_panel_id('B', 'O', 'E', 0x094D):
 	case drm_edid_encode_panel_id('L', 'G', 'D', 0x06D1):
 	case drm_edid_encode_panel_id('M', 'S', 'F', 0x1003):
 		drm_dbg_driver(dev, "Clearing DPCD 0x317 on monitor with panel id %X\n", panel_id);

---
base-commit: ae2f68e630bd66053222e7b3400ceed79586b381
change-id: 20261222-boe094d-backlight-828644a0ac01

Best regards,
--  
Aadhavan Pazhani <advnpzn@proton.me>

