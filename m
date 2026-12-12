From: Joshua Horne <hornejd@etsu.edu>
Date: Sat, 12 Dec 2026 11:29:33 -0500
Subject: [PATCH 2/2] drm/amd/display: do not advertise 16 bpc unorm formats
 on DCE 11.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-dce11-64bpp-v1-2-ffb9ccb42dd4@etsu.edu>
References: <20261212-dce11-64bpp-v1-0-ffb9ccb42dd4@etsu.edu>
In-Reply-To: <20261212-dce11-64bpp-v1-0-ffb9ccb42dd4@etsu.edu>
To: Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Rodrigo Siqueira <siqueira@igalia.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Nicholas Kazlauskas <nicholas.kazlauskas@amd.com>, 
 Mario Kleiner <mario.kleiner.de@gmail.com>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Joshua Horne <hornejd@etsu.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797093115; l=6970;
 i=hornejd@etsu.edu; s=20261109; h=from:subject:message-id;
 bh=pWICVVrKT1iwvaiBUHq1w/wxhLNFdCuTmPO8Eo6UVY0=;
 b=MBpGxazlWqu89iedrqGIH9Jx8AjmKhehKJ+krf3ZObe6mr5Z7gdRi9eT/Q8NppVzJNfz1u8ix
 JuAqv26IWnUBwxFyaemoacaIFYJd6EmZDrzG7aTUjmqLY/AWozszGVm
X-Developer-Key: i=hornejd@etsu.edu; a=ed25519;
 pk=HNOtiwerBbrJhfhzLHLxj3GDsUH9udRXflqnaI8sQmQ=
X-Endpoint-Received: by B4 Relay for hornejd@etsu.edu/20261109 with auth_id=1469
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The 16 bpc unorm formats (DRM_FORMAT_[XA]{RGB,BGR}16161616) are in
rgb_formats and so are advertised on every primary plane. Carrizo
(DCE 11.0) scans them out with wrong colors. On an eDP panel, a
color-bar pattern in XBGR16161616 or ABGR16161616 shows the red, red and
green values of each bar as red, green and blue, and in XRGB16161616 or
ARGB16161616 it shows the green, blue and blue values as red, green and
blue. The same pattern in XRGB8888 is correct.

Skip the 64 bpp entries of rgb_formats on DCE 11.0, which covers Carrizo
and Stoney (Stoney not tested). The patch "drm/amd/display: stop
advertising fp16 on DCE 11.0" turns fp16 off in the DCE 11.0 plane cap,
but dc_plane_cap has no field for the 16 bpc unorm formats, so check the
DCE version instead. Other DCE and DCN versions keep them. Pass the dc
to amdgpu_dm_plane_get_plane_formats() for the version check, and add a
DCE 11.0 case to its KUnit test.

Fixes: 580204038f5b ("drm/amd/display: Enable support for 16 bpc fixed-point framebuffers.")
Signed-off-by: Joshua Horne <hornejd@etsu.edu>
---
 .../drm/amd/display/amdgpu_dm/amdgpu_dm_plane.c    | 12 ++++++++---
 .../drm/amd/display/amdgpu_dm/amdgpu_dm_plane.h    |  3 ++-
 .../display/amdgpu_dm/tests/amdgpu_dm_plane_test.c | 24 +++++++++++++++-------
 3 files changed, 28 insertions(+), 11 deletions(-)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_plane.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_plane.c
index db07b6d9110c..00900107c88b 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_plane.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_plane.c
@@ -1057,7 +1057,8 @@ STATIC_IFN_KUNIT int amdgpu_dm_plane_get_plane_modifiers(struct amdgpu_device *a
 }
 EXPORT_IF_KUNIT(amdgpu_dm_plane_get_plane_modifiers);
 
-STATIC_IFN_KUNIT int amdgpu_dm_plane_get_plane_formats(const struct drm_plane *plane,
+STATIC_IFN_KUNIT int amdgpu_dm_plane_get_plane_formats(const struct dc *dc,
+						       const struct drm_plane *plane,
 						       const struct dc_plane_cap *plane_cap,
 						       uint32_t *formats, int max_formats)
 {
@@ -1075,6 +1076,11 @@ STATIC_IFN_KUNIT int amdgpu_dm_plane_get_plane_formats(const struct drm_plane *p
 			if (num_formats >= max_formats)
 				break;
 
+			/* DCE 11.0 scans out 64 bpp formats with wrong colors */
+			if (dc->ctx->dce_version == DCE_VERSION_11_0 &&
+			    drm_format_info(rgb_formats[i])->cpp[0] == 8)
+				continue;
+
 			formats[num_formats++] = rgb_formats[i];
 		}
 
@@ -2216,8 +2222,8 @@ int amdgpu_dm_plane_init(struct amdgpu_display_manager *dm,
 	uint64_t *modifiers = NULL;
 	unsigned int primary_zpos = dm->dc->caps.max_slave_planes;
 
-	num_formats = amdgpu_dm_plane_get_plane_formats(plane, plane_cap, formats,
-							ARRAY_SIZE(formats));
+	num_formats = amdgpu_dm_plane_get_plane_formats(dm->dc, plane, plane_cap,
+							formats, ARRAY_SIZE(formats));
 
 	res = amdgpu_dm_plane_get_plane_modifiers(dm->adev, plane->type, &modifiers);
 	if (res)
diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_plane.h b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_plane.h
index 4d86a3871603..bc7aa352ff1d 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_plane.h
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_plane.h
@@ -86,7 +86,8 @@ bool amdgpu_dm_plane_modifier_has_dcc(uint64_t modifier);
 unsigned int amdgpu_dm_plane_modifier_gfx9_swizzle_mode(uint64_t modifier);
 int amdgpu_dm_plane_get_plane_modifiers(struct amdgpu_device *adev,
 					unsigned int plane_type, uint64_t **mods);
-int amdgpu_dm_plane_get_plane_formats(const struct drm_plane *plane,
+int amdgpu_dm_plane_get_plane_formats(const struct dc *dc,
+				      const struct drm_plane *plane,
 				      const struct dc_plane_cap *plane_cap,
 				      uint32_t *formats, int max_formats);
 int amdgpu_dm_plane_fill_gfx9_attrs_from_modifiers(struct amdgpu_device *adev,
diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_plane_test.c b/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_plane_test.c
index 0a8bebed0c66..8a3b1008ad13 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_plane_test.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_plane_test.c
@@ -259,16 +259,19 @@ static void dm_test_modifier_gfx9_swizzle_mode(struct kunit *test)
  * @test: KUnit test context.
  *
  * Verify if returned format counts match primary, overlay, and cursor planes,
- * and if an overlay with a DCN universal plane cap reports the RGB list
- * instead of the overlay-only list.
+ * if an overlay with a DCN universal plane cap reports the RGB list instead of
+ * the overlay-only list, and if DCE 11.0 reports no 64 bpp formats.
  */
 static void dm_test_get_plane_formats(struct kunit *test)
 {
+	struct dc *dc;
 	struct drm_plane *plane;
 	struct dc_plane_cap *cap;
 	struct dc_plane_cap *universal_cap;
 	uint32_t formats[32] = {0};
+	int i, num_formats;
 
+	dc = dm_kunit_alloc_dc_with_ctx(test);
 	plane = kunit_kzalloc(test, sizeof(*plane), GFP_KERNEL);
 	cap = kunit_kzalloc(test, sizeof(*cap), GFP_KERNEL);
 	universal_cap = kunit_kzalloc(test, sizeof(*universal_cap), GFP_KERNEL);
@@ -277,23 +280,30 @@ static void dm_test_get_plane_formats(struct kunit *test)
 	KUNIT_ASSERT_NOT_NULL(test, universal_cap);
 
 	plane->type = DRM_PLANE_TYPE_PRIMARY;
-	KUNIT_EXPECT_EQ(test, amdgpu_dm_plane_get_plane_formats(plane, NULL, formats, 32), 14);
+	KUNIT_EXPECT_EQ(test, amdgpu_dm_plane_get_plane_formats(dc, plane, NULL, formats, 32), 14);
 
 	cap->pixel_format_support.nv12 = true;
 	cap->pixel_format_support.p010 = true;
 	cap->pixel_format_support.fp16 = true;
-	KUNIT_EXPECT_EQ(test, amdgpu_dm_plane_get_plane_formats(plane, cap, formats, 32), 20);
+	KUNIT_EXPECT_EQ(test, amdgpu_dm_plane_get_plane_formats(dc, plane, cap, formats, 32), 20);
 
 	plane->type = DRM_PLANE_TYPE_OVERLAY;
-	KUNIT_EXPECT_EQ(test, amdgpu_dm_plane_get_plane_formats(plane, NULL, formats, 32), 9);
+	KUNIT_EXPECT_EQ(test, amdgpu_dm_plane_get_plane_formats(dc, plane, NULL, formats, 32), 9);
 
 	universal_cap->type = DC_PLANE_TYPE_DCN_UNIVERSAL;
 	KUNIT_EXPECT_EQ(test,
-			amdgpu_dm_plane_get_plane_formats(plane, universal_cap, formats, 32),
+			amdgpu_dm_plane_get_plane_formats(dc, plane, universal_cap, formats, 32),
 			14);
 
 	plane->type = DRM_PLANE_TYPE_CURSOR;
-	KUNIT_EXPECT_EQ(test, amdgpu_dm_plane_get_plane_formats(plane, NULL, formats, 32), 1);
+	KUNIT_EXPECT_EQ(test, amdgpu_dm_plane_get_plane_formats(dc, plane, NULL, formats, 32), 1);
+
+	plane->type = DRM_PLANE_TYPE_PRIMARY;
+	dc->ctx->dce_version = DCE_VERSION_11_0;
+	num_formats = amdgpu_dm_plane_get_plane_formats(dc, plane, NULL, formats, 32);
+	KUNIT_EXPECT_EQ(test, num_formats, 10);
+	for (i = 0; i < num_formats; i++)
+		KUNIT_EXPECT_NE(test, drm_format_info(formats[i])->cpp[0], 8);
 }
 
 /**

-- 
2.56.1

