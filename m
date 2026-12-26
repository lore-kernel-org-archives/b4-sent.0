From: Dmitry Bakhmatov <desmitry@gmail.com>
Date: Sat, 26 Dec 2026 22:03:56 +0500
Subject: [PATCH 2/2] drm/amd/display: Let a flip end a BTR frame early
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-amdgpu-vrr-flips-v1-2-7e801f9b0810@gmail.com>
References: <20261226-amdgpu-vrr-flips-v1-0-7e801f9b0810@gmail.com>
In-Reply-To: <20261226-amdgpu-vrr-flips-v1-0-7e801f9b0810@gmail.com>
To: Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Rodrigo Siqueira <siqueira@igalia.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Matthew Schwartz <matthew.schwartz@linux.dev>, 
 "Mario Limonciello (AMD)" <superm1@kernel.org>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 Dmitry Bakhmatov <desmitry@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798304635; l=5015;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=vhvRgiZovSYWr9Dh1l4tIkkHPp8W5bWwCA2TeAleGW8=;
 b=PpTk6Dr7cikUlja6WWz0kmJp7iNuvvRp87DeXWjXVidPfYrYGAZc5E7mZnLD6ZuvOqif3olRL
 vMsHopmInIGAsj7vto9hJatwbu3XlkIVz0LYHtKUZh0fRA6MIV7ARPp
X-Developer-Key: i=desmitry@gmail.com; a=ed25519;
 pk=lJv59z4AIW1AfI0D9dlxK1pliw24aDiWFTmi63+OrQI=
X-Endpoint-Received: by B4 Relay for desmitry@gmail.com/20261226 with auth_id=2000
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When flips come less often than the lowest refresh rate of the display,
BTR repeats the last frame. v_total_min and v_total_max of a repeated
frame are both set to its length, so a new flip waits until it is over,
although the display could take the new frame earlier. A key pressed on an
idle desktop shows it: the latency goes up to the longest frame.

Keep v_total_min at the highest refresh rate. A repeated frame that is not
interrupted still takes the inserted duration.

700 flips on a Radeon 880M (DCN 3.5) with a 30-120 Hz eDP panel, each at
a random moment 40 to 100 ms after the one before, from the ioctl to the
first line on the panel. "Before" is a version of the previous patch that
recorded only the vblanks of flips, "after" is both patches:

            mean   median   90%    95%    99%    worst
  before     3.9      0.7   12.3   15.9   22.1   33.8 ms
  after      1.9      0.7    6.4    7.5   19.7   24.3 ms

The remaining 8 flips over 9.5 ms were programmed while VUPDATE of a
repeated frame passed.

Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Dmitry Bakhmatov <desmitry@gmail.com>
---
 .../amd/display/amdgpu_dm/tests/amdgpu_dm_test.c   | 48 ++++++++++++++++++++++
 .../drm/amd/display/modules/freesync/freesync.c    |  6 ++-
 2 files changed, 52 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_test.c b/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_test.c
index 92c83456a5..1f0080850d 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_test.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_test.c
@@ -3460,6 +3460,53 @@ static void dm_test_flip_time_btr_no_history(struct kunit *test)
 	KUNIT_EXPECT_TRUE(test, dm_test_flip_time_btr_active(test, ctx));
 }
 
+/**
+ * dm_test_btr_flip_ends_inserted_frame - Test the range of an inserted frame
+ * @test: The KUnit test context
+ *
+ * A frame that BTR inserts has to end by itself after the inserted duration,
+ * but a new flip has to be able to end it as early as at the highest refresh
+ * rate.
+ */
+static void dm_test_btr_flip_ends_inserted_frame(struct kunit *test)
+{
+	struct mod_freesync_config config = {
+		.state = VRR_STATE_ACTIVE_VARIABLE,
+		.min_refresh_in_uhz = 48000000,
+		.max_refresh_in_uhz = 165000000,
+		.btr = true,
+	};
+	struct dc *dc = dm_kunit_alloc_dc_with_ctx(test);
+	struct dc_stream_state *stream = dm_kunit_alloc_stream(test, NULL);
+	struct dc_plane_state *plane;
+	struct mod_freesync *mod;
+	struct mod_vrr_params *vrr;
+
+	plane = kunit_kzalloc(test, sizeof(*plane), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, plane);
+	vrr = kunit_kzalloc(test, sizeof(*vrr), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, vrr);
+	mod = mod_freesync_create(dc);
+	KUNIT_ASSERT_NOT_NULL(test, mod);
+
+	/* 165 Hz nominal */
+	stream->ctx = dc->ctx;
+	stream->timing.pix_clk_100hz = 4083750;
+	stream->timing.h_total = 2200;
+	stream->timing.v_total = 1125;
+	mod_freesync_build_vrr_params(mod, stream, &config, vrr);
+
+	/* 100 ms after the last flip, so the frame is repeated */
+	mod_freesync_handle_preflip(mod, plane, stream, 100000, vrr);
+	KUNIT_EXPECT_TRUE(test, vrr->btr.btr_active);
+	mod_freesync_handle_v_update(mod, stream, vrr);
+
+	KUNIT_EXPECT_EQ(test, vrr->adjust.v_total_min, stream->timing.v_total);
+	KUNIT_EXPECT_GT(test, vrr->adjust.v_total_max, stream->timing.v_total);
+
+	mod_freesync_destroy(mod);
+}
+
 /**
  * dm_test_mod_power_update_streams_empty - Test an empty commit updates no streams
  * @test: The KUnit test context
@@ -5624,6 +5671,7 @@ static struct kunit_case amdgpu_dm_tests[] = {
 	KUNIT_CASE(dm_test_flip_time_no_old_dc_state),
 	KUNIT_CASE(dm_test_flip_time_btr_inherited),
 	KUNIT_CASE(dm_test_flip_time_btr_no_history),
+	KUNIT_CASE(dm_test_btr_flip_ends_inserted_frame),
 	KUNIT_CASE(dm_test_mod_power_update_streams_empty),
 	KUNIT_CASE(dm_test_mod_power_update_streams_no_modeset),
 	KUNIT_CASE(dm_test_mod_power_update_streams_enable),
diff --git a/drivers/gpu/drm/amd/display/modules/freesync/freesync.c b/drivers/gpu/drm/amd/display/modules/freesync/freesync.c
index e918a186cf..5e57ea9faa 100644
--- a/drivers/gpu/drm/amd/display/modules/freesync/freesync.c
+++ b/drivers/gpu/drm/amd/display/modules/freesync/freesync.c
@@ -1246,12 +1246,14 @@ void mod_freesync_handle_v_update(struct mod_freesync *mod_freesync,
 		 */
 		if (in_out_vrr->btr.frames_to_insert ==
 				in_out_vrr->btr.frame_counter) {
+			/* A new flip may end an inserted frame early */
 			in_out_vrr->adjust.v_total_min =
+				mod_freesync_calc_v_total_from_refresh(stream,
+				in_out_vrr->max_refresh_in_uhz);
+			in_out_vrr->adjust.v_total_max =
 				calc_v_total_from_duration(stream,
 				in_out_vrr,
 				in_out_vrr->btr.inserted_duration_in_us);
-			in_out_vrr->adjust.v_total_max =
-				in_out_vrr->adjust.v_total_min;
 		}
 
 		if (in_out_vrr->btr.frame_counter > 0)

-- 
2.56.1

