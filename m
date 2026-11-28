From: TAKANO Mitsuhiro <takano32@gmail.com>
Date: Sat, 28 Nov 2026 22:29:12 +0000
Subject: [PATCH] drm/scdc-helper: check state for NULL before taking
 state->scdc
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261128-b4-drm-scdc-null-check-v1-1-a8324021331f@gmail.com>
X-B4-Tracking: v=1; b=H4sIALdVC2sC/yXMQQ6CMBBA0auQWTtJW4kgVzEu7HSUQaikI4SEc
 HeKLt/i/xWUk7BCU6yQeBaVT8ywpwKofcQXo4RscMZdrHU1+hJDGlApEMap75FapjfWxlauNHz
 21wA5HhM/ZfmNb/e/dfId0/e4wbbtyq9UTHoAAAA=
X-Change-ID: 20261128-b4-drm-scdc-null-check-8017240e3b9d
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 TAKANO Mitsuhiro <takano32@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795904951; l=1856;
 i=takano32@gmail.com; s=20261128; h=from:subject:message-id;
 bh=B2toHO+7E2r9oyKS683hWw/fzbWZpfaCl85oBsQIU5U=;
 b=TfcwBXCkZakhpL6RsHoYNPbszJk9lT6+sRVZ4b27M3d8wRXOdhqzwpkbHRLU5aqdQTvJg8y5/
 65zSzBtLYnVDopwKKeqlLuQYt6pHcUIHAneDK3Tyg4pUJVYxdBE2pH0
X-Developer-Key: i=takano32@gmail.com; a=ed25519;
 pk=TRagOzwhUH617+mf3t6zOBDec87yxkHafrF76srBcI8=
X-Endpoint-Received: by B4 Relay for takano32@gmail.com/20261128 with auth_id=1682
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In drm_scdc_read_state(), buf is initialized to state->scdc before state
is checked for NULL. Evaluating state->scdc when state is NULL is
undefined behavior and allows the compiler to assume state is non-NULL.

Assign buf after verifying that state and connector are non-NULL.

Fixes: 6c5121962ec0 ("drm/scdc-helper: Add scdc_status debugfs entry")
Signed-off-by: TAKANO Mitsuhiro <takano32@gmail.com>
---
Verification: compile-tested on x86_64 with CONFIG_DRM_DISPLAY_HELPER=m
and CONFIG_DRM_DISPLAY_HDMI_HELPER=y (make W=1
drivers/gpu/drm/display/drm_scdc_helper.o; 0 warnings) and checked with
scripts/checkpatch.pl --strict. Checked against linux-next (next-20261127)
and lore.kernel.org for duplicates. Not runtime-tested on HDMI hardware.

The change and the changelog text were produced with an AI coding
assistant (Gemini) working from the tree; I reviewed the diff and the
reasoning, and I am responsible for the submission.
---
 drivers/gpu/drm/display/drm_scdc_helper.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/display/drm_scdc_helper.c b/drivers/gpu/drm/display/drm_scdc_helper.c
index 74388481f..9a0300092 100644
--- a/drivers/gpu/drm/display/drm_scdc_helper.c
+++ b/drivers/gpu/drm/display/drm_scdc_helper.c
@@ -428,13 +428,14 @@ int drm_scdc_read_state(struct drm_connector *connector, struct drm_scdc_state *
 {
 	struct i2c_adapter *ddc;
 	struct drm_scdc *scdc;
-	u8 *buf = state->scdc;
+	u8 *buf;
 	int num_lanes;
 	int ret;
 
 	if (!state || !connector)
 		return -ENODEV;
 
+	buf = state->scdc;
 	scdc = &connector->display_info.hdmi.scdc;
 	ddc = connector->ddc;
 

---
base-commit: f93eb7cfc4bfa5d46340f360873726e3e77f2365
change-id: 20261128-b4-drm-scdc-null-check-8017240e3b9d

Best regards,
--  
TAKANO Mitsuhiro <takano32@gmail.com>

