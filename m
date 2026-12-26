From: Dmitry Bakhmatov <desmitry@gmail.com>
Date: Sat, 26 Dec 2026 22:03:55 +0500
Subject: [PATCH 1/2] drm/amd/display: Restore flip throttling with VRR on
 DCN
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-amdgpu-vrr-flips-v1-1-7e801f9b0810@gmail.com>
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
 stable@vger.kernel.org, Dmitry Bakhmatov <desmitry@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798304635; l=4744;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=iDYfjo9Yu1k1I94mFvcSOxorbeL0ZwOqXn1E3j/VYV0=;
 b=g4rS4cq/6ciAIrA3fAZ095VvJu5MkOYj256d3xerGtIgE2Z1lZX80yUru2/BJGiXkXqypeZcf
 3v0aahu013jCXgr/+JV+xjUigJytazBm5vOjBapSvxm6TlQUrOaCS1r
X-Developer-Key: i=desmitry@gmail.com; a=ed25519;
 pk=lJv59z4AIW1AfI0D9dlxK1pliw24aDiWFTmi63+OrQI=
X-Endpoint-Received: by B4 Relay for desmitry@gmail.com/20261226 with auth_id=2000
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With VRR, a flip that is programmed after VUPDATE but still in the same
vblank does not end the front porch of the next frame early. It is shown
only after the longest frame of the display: after 33 ms instead of 8 ms
on a 30-120 Hz panel.

amdgpu_dm_commit_planes() knows this and waits for the end of the vblank
in last_flip_vblank. dm_pflip_high_irq() used to record that vblank, but
since the commit below it isn't registered on DCN any more. The value
stays 0, and the driver never waits.

Record the vblank in dm_crtc_high_irq_handler(), which completes the flips
on DCN now. Do it at every VUPDATE and not only for a flip: one that comes
right after the display has repeated a frame by itself gets stuck in the
same way.

On a Radeon 880M (DCN 3.5) with a 30-120 Hz eDP panel, flips queued by a
test program 0 and 50 us after the flip event, stuck ones before: 60 and
47 of 140. After: 1 of 3640 with thirteen delays from 0 to 4 ms, no more
than without VRR, where it is 2 of 3640.

Fixes: 8382cd234981 ("drm/amd/display: consolidate DCN vblank/flip handling onto vupdate_no_lock")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Dmitry Bakhmatov <desmitry@gmail.com>
---
 .../gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c  | 11 +++++++
 .../display/amdgpu_dm/tests/amdgpu_dm_irq_test.c   | 34 ++++++++++++++++++++++
 2 files changed, 45 insertions(+)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
index 58470dd5a0..00d77f3603 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
@@ -2056,6 +2056,17 @@ static void dm_crtc_high_irq_handler(struct amdgpu_device *adev,
 
 	spin_lock_irqsave(&adev_to_drm(adev)->event_lock, flags);
 
+	/*
+	 * With VRR, a flip that is programmed after VUPDATE but in the same
+	 * vblank does not end the front porch of the next frame early, and is
+	 * shown only after the longest frame of the display. Let
+	 * amdgpu_dm_commit_planes() wait for the end of this vblank, also when
+	 * it belongs to a repeated frame.
+	 */
+	if (is_dcn)
+		acrtc->dm_irq_params.last_flip_vblank =
+			amdgpu_get_vblank_counter_kms(&acrtc->base);
+
 	if (acrtc->dm_irq_params.stream &&
 		acrtc->dm_irq_params.vrr_params.supported) {
 		bool replay_en = acrtc->dm_irq_params.stream->link->replay_settings.replay_feature_enabled;
diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_irq_test.c b/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_irq_test.c
index 3123c6d7b3..f9f7cb1f74 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_irq_test.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_irq_test.c
@@ -4040,6 +4040,39 @@ static void dm_test_vupdate_high_irq_dcn_no_active_planes(struct kunit *test)
 	KUNIT_EXPECT_EQ(test, acrtc->pflip_status, AMDGPU_FLIP_NONE);
 }
 
+/**
+ * dm_test_vupdate_high_irq_dcn_records_vblank - Test DCN vupdate records its vblank
+ * @test: The KUnit test context
+ *
+ * amdgpu_dm_commit_planes() holds a VRR flip back until the vblank in
+ * last_flip_vblank is over, so the handler must record every vblank, also one
+ * without a flip.
+ */
+static void dm_test_vupdate_high_irq_dcn_records_vblank(struct kunit *test)
+{
+	struct common_irq_params params = { 0 };
+	struct amdgpu_device *adev;
+	struct amdgpu_crtc *acrtc;
+
+	adev = dm_kunit_alloc_adev(test);
+	KUNIT_ASSERT_EQ(test, drm_vblank_init(&adev->ddev, 1), 0);
+
+	adev->ip_versions[DCE_HWIP][0] = IP_VERSION(3, 0, 0);
+	/* AI+ family so the handler does not return before the vblank is recorded. */
+	adev->family = AMDGPU_FAMILY_AI;
+
+	acrtc = dm_test_add_crtc(test, adev);
+	acrtc->dm_irq_params.last_flip_vblank = U32_MAX;
+
+	params.adev = adev;
+	params.irq_src = (enum dc_irq_source)IRQ_TYPE_VUPDATE;
+
+	dm_vupdate_high_irq(&params);
+
+	KUNIT_EXPECT_EQ(test, acrtc->dm_irq_params.last_flip_vblank,
+			amdgpu_get_vblank_counter_kms(&acrtc->base));
+}
+
 /*
  * Build a CRTC with an active VRR stream on a device whose vmin/vmax updates
  * are offloaded to adev->dm.vmin_vmax_wq, seeded with the given timing adjust.
@@ -5277,6 +5310,7 @@ static struct kunit_case amdgpu_dm_irq_tests[] = {
 	KUNIT_CASE(dm_test_vupdate_high_irq_no_crtc),
 	KUNIT_CASE(dm_test_vupdate_high_irq_dcn_completes_flip),
 	KUNIT_CASE(dm_test_vupdate_high_irq_dcn_no_active_planes),
+	KUNIT_CASE(dm_test_vupdate_high_irq_dcn_records_vblank),
 	KUNIT_CASE(dm_test_vupdate_high_irq_dce_vrr_btr),
 	KUNIT_CASE(dm_test_crtc_high_irq_no_crtc),
 	KUNIT_CASE(dm_test_crtc_high_irq_vrr_pre_ai),

-- 
2.56.1

