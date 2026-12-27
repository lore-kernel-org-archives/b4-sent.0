From: Dmitry Bakhmatov <desmitry@gmail.com>
Date: Sun, 27 Dec 2026 18:39:47 +0500
Subject: [PATCH v4 2/3] drm/amd/display: Let a flip end a BTR frame early
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-amdgpu-vrr-flips-v4-2-a89a17af9bf2@gmail.com>
References: <20261227-amdgpu-vrr-flips-v4-0-a89a17af9bf2@gmail.com>
In-Reply-To: <20261227-amdgpu-vrr-flips-v4-0-a89a17af9bf2@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798378785; l=7628;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=xy465c8w4TefQiWExlmGzEion0SvY2/y2meqGvXOilA=;
 b=G4faPC7NsyrIkDCB652nkgJY617HWh7Nwl+1fZ7XwrMbNHFY3t6QTmg55cYKSB980Ujevg7+g
 kTSW1N+brzfD5PzpMLdgEx2gHHcI/7hhv33pbyuZ04lw24nKOCnAhLu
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
interrupted still takes the inserted duration. On DP and eDP that one is
rounded down to whole lines, and v_total_min up, so make sure that the
shortest repeated frame doesn't get a v_total_max below v_total_min.

Export the functions that the new test calls, for KUnit tests built as
modules.

Flips on a Radeon 880M (DCN 3.5) with a 30-120 Hz eDP panel, each at a
random moment 40 to 100 ms after the one before, from the ioctl to the
first line on the panel. "Before" is a version of the previous patch that
recorded only the vblanks of flips (700 flips), "after" is both patches
(1400 flips):

            mean   median   90%    95%    99%    worst
  before     3.9      0.7   12.3   15.9   22.1   33.8 ms
  after      2.0      0.5    6.4    7.6   16.6   24.5 ms

14 of the 1400 still took more than 9.5 ms. 6 of them came in the last
0.6 ms of the longest frame, the others probably as close to the end of a
repeated one.

Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Dmitry Bakhmatov <desmitry@gmail.com>
---
 .../amd/display/amdgpu_dm/tests/amdgpu_dm_test.c   | 58 ++++++++++++++++++++++
 .../drm/amd/display/modules/freesync/freesync.c    | 18 +++++--
 2 files changed, 72 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_test.c b/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_test.c
index 92c83456a5..a90a8eec6f 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_test.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_test.c
@@ -3460,6 +3460,63 @@ static void dm_test_flip_time_btr_no_history(struct kunit *test)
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
+		.min_refresh_in_uhz = 70000000,
+		.max_refresh_in_uhz = 144000000,
+		.btr = true,
+	};
+	struct dc *dc = dm_kunit_alloc_dc_with_ctx(test);
+	struct dc_stream_state *stream = dm_kunit_alloc_stream(test, NULL);
+	struct dc_plane_state *plane;
+	struct mod_freesync *mod;
+	struct mod_vrr_params *vrr;
+	u32 v_total_min;
+
+	plane = kunit_kzalloc(test, sizeof(*plane), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, plane);
+	vrr = kunit_kzalloc(test, sizeof(*vrr), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, vrr);
+	mod = mod_freesync_create(dc);
+	KUNIT_ASSERT_NOT_NULL(test, mod);
+
+	/* 144 Hz nominal, 3352 pixels in 10 us */
+	stream->ctx = dc->ctx;
+	stream->timing.pix_clk_100hz = 3352000;
+	stream->timing.h_total = 2080;
+	stream->timing.v_total = 1119;
+	mod_freesync_build_vrr_params(mod, stream, &config, vrr);
+	v_total_min = vrr->adjust.v_total_min;
+
+	/* 100 ms after the last flip, so the frame is repeated */
+	mod_freesync_handle_preflip(mod, plane, stream, 100000, vrr);
+	KUNIT_EXPECT_TRUE(test, vrr->btr.btr_active);
+	mod_freesync_handle_v_update(mod, stream, vrr);
+	KUNIT_EXPECT_EQ(test, vrr->adjust.v_total_min, v_total_min);
+	KUNIT_EXPECT_EQ(test, vrr->adjust.v_total_max,
+			vrr->btr.inserted_duration_in_us * 3352 / 10 / 2080);
+
+	/* Frames of the shortest duration, rounded down below v_total_min */
+	mod_freesync_handle_preflip(mod, plane, stream,
+				    2 * vrr->min_duration_in_us, vrr);
+	KUNIT_EXPECT_TRUE(test, vrr->btr.btr_active);
+	mod_freesync_handle_v_update(mod, stream, vrr);
+	KUNIT_EXPECT_EQ(test, vrr->adjust.v_total_min, v_total_min);
+	KUNIT_EXPECT_EQ(test, vrr->adjust.v_total_max, v_total_min);
+
+	mod_freesync_destroy(mod);
+}
+
 /**
  * dm_test_mod_power_update_streams_empty - Test an empty commit updates no streams
  * @test: The KUnit test context
@@ -5624,6 +5681,7 @@ static struct kunit_case amdgpu_dm_tests[] = {
 	KUNIT_CASE(dm_test_flip_time_no_old_dc_state),
 	KUNIT_CASE(dm_test_flip_time_btr_inherited),
 	KUNIT_CASE(dm_test_flip_time_btr_no_history),
+	KUNIT_CASE(dm_test_btr_flip_ends_inserted_frame),
 	KUNIT_CASE(dm_test_mod_power_update_streams_empty),
 	KUNIT_CASE(dm_test_mod_power_update_streams_no_modeset),
 	KUNIT_CASE(dm_test_mod_power_update_streams_enable),
diff --git a/drivers/gpu/drm/amd/display/modules/freesync/freesync.c b/drivers/gpu/drm/amd/display/modules/freesync/freesync.c
index e918a186cf..d90e8e9540 100644
--- a/drivers/gpu/drm/amd/display/modules/freesync/freesync.c
+++ b/drivers/gpu/drm/amd/display/modules/freesync/freesync.c
@@ -24,6 +24,7 @@
  */
 
 #include "dm_services.h"
+#include "dm_helpers.h"
 #include "dc.h"
 #include "mod_freesync.h"
 #include "core_types.h"
@@ -78,6 +79,7 @@ struct mod_freesync *mod_freesync_create(struct dc *dc)
 fail_alloc_context:
 	return NULL;
 }
+EXPORT_IF_KUNIT(mod_freesync_create);
 
 void mod_freesync_destroy(struct mod_freesync *mod_freesync)
 {
@@ -88,6 +90,7 @@ void mod_freesync_destroy(struct mod_freesync *mod_freesync)
 	core_freesync = MOD_FREESYNC_TO_CORE(mod_freesync);
 	kfree(core_freesync);
 }
+EXPORT_IF_KUNIT(mod_freesync_destroy);
 
 #if 0 /* Unused currently */
 static unsigned int calc_refresh_in_uhz_from_duration(
@@ -1147,6 +1150,7 @@ void mod_freesync_build_vrr_params(struct mod_freesync *mod_freesync,
 
 	in_out_vrr->adjust.allow_otg_v_count_halt = (in_config->state == VRR_STATE_ACTIVE_FIXED) ? true : false;
 }
+EXPORT_IF_KUNIT(mod_freesync_build_vrr_params);
 
 void mod_freesync_handle_preflip(struct mod_freesync *mod_freesync,
 		const struct dc_plane_state *plane,
@@ -1185,6 +1189,7 @@ void mod_freesync_handle_preflip(struct mod_freesync *mod_freesync,
 
 	}
 }
+EXPORT_IF_KUNIT(mod_freesync_handle_preflip);
 
 void mod_freesync_handle_v_update(struct mod_freesync *mod_freesync,
 		const struct dc_stream_state *stream,
@@ -1246,12 +1251,16 @@ void mod_freesync_handle_v_update(struct mod_freesync *mod_freesync,
 		 */
 		if (in_out_vrr->btr.frames_to_insert ==
 				in_out_vrr->btr.frame_counter) {
+			/* A new flip may end an inserted frame early */
 			in_out_vrr->adjust.v_total_min =
-				calc_v_total_from_duration(stream,
-				in_out_vrr,
-				in_out_vrr->btr.inserted_duration_in_us);
+				mod_freesync_calc_v_total_from_refresh(stream,
+				in_out_vrr->max_refresh_in_uhz);
+			/* The duration may get rounded below v_total_min */
 			in_out_vrr->adjust.v_total_max =
-				in_out_vrr->adjust.v_total_min;
+				max(in_out_vrr->adjust.v_total_min,
+				    calc_v_total_from_duration(stream,
+				    in_out_vrr,
+				    in_out_vrr->btr.inserted_duration_in_us));
 		}
 
 		if (in_out_vrr->btr.frame_counter > 0)
@@ -1292,6 +1301,7 @@ void mod_freesync_handle_v_update(struct mod_freesync *mod_freesync,
 		return;
 	}
 }
+EXPORT_IF_KUNIT(mod_freesync_handle_v_update);
 
 unsigned long long mod_freesync_calc_nominal_field_rate(
 			const struct dc_stream_state *stream)

-- 
2.56.1

