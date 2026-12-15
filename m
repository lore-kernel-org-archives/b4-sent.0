From: =?utf-8?q?Andr=C3=A9_Jerleke?= <andre@nadox.se>
Date: Tue, 15 Dec 2026 12:09:50 +0100
Subject: [PATCH] drm/atomic-helper: Don't force a modeset if "max bpc"
 changes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261215-drm-max-bpc-v1-1-e2c4d070045e@nadox.se>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MT3ZSiXN3cxArdpIJkXTPjJAuzFAMD0+TkJCWgjoKi1LTMCrBp0bE
 QfnFpUlZqcgnICKXaWgBZWLxTbwAAAA==
X-Change-ID: 20261214-drm-max-bpc-63b86d005ccb
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, intel-gfx@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, 
 =?utf-8?q?Andr=C3=A9_Jerleke?= <andre@nadox.se>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797332992; l=4070;
 i=andre@nadox.se; s=20261214; h=from:subject:message-id;
 bh=nK5dlp6wBaUAI4/uJW6ZmxzXiNWG+m70xeYjMShfcLM=;
 b=tCQoSZxlCTRoxyRw/5tybPq6+W+XZIrI6WtRIjnRHb/OBLrkHapg3mohWvMRJYuqD4D1ifhyJ
 44/0gVJna1SAZmb+74ovEVeStry+vfq+Dv0zUY30kyjYfOly86dwaQG
X-Developer-Key: i=andre@nadox.se; a=ed25519;
 pk=zdBmHvbvz6IHNfuYxvu6VS/9FTpJ+Am188Habh4YLsQ=
X-Endpoint-Received: by B4 Relay for andre@nadox.se/20261214 with auth_id=1879
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If "max bpc" changes, connectors_changed gets set, and that always
causes a full modeset. i915 and amdgpu compare the old and the new state
and skip modesets that aren't needed, but they only clear mode_changed,
so it doesn't help in this case.

KWin changes "max bpc" from 12 to 10 when it starts. The internal panel
of my ThinkPad X1 Carbon Gen 6 (i915) only supports 8 bits per color, so
the output stays the same. Still, the panel turns off for about a
second, right before the login screen shows up.

Set mode_changed instead, like drm_atomic_helper_connector_hdmi_check()
already does if the output bpc changes. Drivers that don't check if the
modeset is needed still do one, and i915 still does one if the bpc
really changes.

Tested on that laptop with 7.3.8, together with my i915 patch for
another modeset that happens when the driver loads. The panel doesn't
turn off anymore when KWin starts, and the time from the start of KWin
until the login screen is ready went down from 2.1-2.3 seconds to about
1 second. Changing "max bpc" from 10 to 8 doesn't turn off the panel
anymore, but changing it to 6 and back still does. The drm KUnit tests
pass, and the new check in them fails without this change.

I don't have any amdgpu hardware. I only checked in the code that it
compares the color depth before it skips a modeset.

I worked this out together with an AI assistant, Claude Code. It was
used for debugging, for reading the logs, and for writing the patch and
this text. I made the decisions, reviewed the code myself, and tested it
on my laptop.

Signed-off-by: André Jerleke <andre@nadox.se>
---
 drivers/gpu/drm/drm_atomic_helper.c                | 9 +++++++--
 drivers/gpu/drm/tests/drm_hdmi_state_helper_test.c | 1 +
 2 files changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/drm_atomic_helper.c b/drivers/gpu/drm/drm_atomic_helper.c
index ccfe3840d..c88cc5788 100644
--- a/drivers/gpu/drm/drm_atomic_helper.c
+++ b/drivers/gpu/drm/drm_atomic_helper.c
@@ -627,7 +627,8 @@ static int drm_atomic_check_valid_clones(struct drm_atomic_commit *state,
  *    instead.
  * 7. &drm_crtc_helper_funcs.mode_fixup is called last, to fix up the mode with CRTC constraints.
  *
- * &drm_crtc_state.mode_changed is set when the input mode is changed.
+ * &drm_crtc_state.mode_changed is set when the input mode or the "max bpc"
+ * property of a connector is changed.
  * &drm_crtc_state.connectors_changed is set when a connector is added or
  * removed from the CRTC.  &drm_crtc_state.active_changed is set when
  * &drm_crtc_state.active changes, which is used for DPMS.
@@ -735,9 +736,13 @@ drm_atomic_helper_check_modeset(struct drm_device *dev,
 			    new_connector_state->link_status)
 				new_crtc_state->connectors_changed = true;
 
+			/*
+			 * Not connectors_changed, so that drivers can avoid the
+			 * modeset if the output bpc stays the same.
+			 */
 			if (old_connector_state->max_requested_bpc !=
 			    new_connector_state->max_requested_bpc)
-				new_crtc_state->connectors_changed = true;
+				new_crtc_state->mode_changed = true;
 
 			if (old_connector_state->color_format !=
 			    new_connector_state->color_format)
diff --git a/drivers/gpu/drm/tests/drm_hdmi_state_helper_test.c b/drivers/gpu/drm/tests/drm_hdmi_state_helper_test.c
index acfa0932a..c35c469d2 100644
--- a/drivers/gpu/drm/tests/drm_hdmi_state_helper_test.c
+++ b/drivers/gpu/drm/tests/drm_hdmi_state_helper_test.c
@@ -1064,6 +1064,7 @@ static void drm_test_check_output_bpc_crtc_mode_changed(struct kunit *test)
 	crtc_state = drm_atomic_get_new_crtc_state(state, crtc);
 	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, crtc_state);
 	KUNIT_EXPECT_TRUE(test, crtc_state->mode_changed);
+	KUNIT_EXPECT_FALSE(test, crtc_state->connectors_changed);
 
 	drm_modeset_drop_locks(&ctx);
 	drm_modeset_acquire_fini(&ctx);

---
base-commit: 76b6d7efd758d08a06cd942306c89077dbd46928
change-id: 20261214-drm-max-bpc-63b86d005ccb

Best regards,
--  
André Jerleke <andre@nadox.se>

