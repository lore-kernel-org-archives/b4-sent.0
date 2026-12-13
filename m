From: Hugo Sales <hugo@hsal.es>
Date: Sun, 13 Dec 2026 20:45:40 +0000
Subject: [PATCH 6/9] drm/tests: Hold mode_config.mutex for
 drm_connector_pick_cmdline_mode()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-drm-connector-modes-lockdep-v1-6-3d30b2915dfa@hsal.es>
References: <20261213-drm-connector-modes-lockdep-v1-0-3d30b2915dfa@hsal.es>
In-Reply-To: <20261213-drm-connector-modes-lockdep-v1-0-3d30b2915dfa@hsal.es>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, 
 Joonas Lahtinen <joonas.lahtinen@linux.intel.com>, 
 Tvrtko Ursulin <tursulin@ursulin.net>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org, 
 =?utf-8?q?Ville_Syrj=C3=A4l=C3=A4?= <ville.syrjala@linux.intel.com>, 
 Inki Dae <inki.dae@samsung.com>, Seung-Woo Kim <sw0312.kim@samsung.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Laurent Pinchart <laurent.pinchart@ideasonboard.com>, 
 Geert Uytterhoeven <geert+renesas@glider.be>, 
 Yannick Fertre <yannick.fertre@foss.st.com>, 
 Raphael Gallais-Pou <raphael.gallais-pou@foss.st.com>, 
 Philippe Cornu <philippe.cornu@foss.st.com>, 
 Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Alex Deucher <alexander.deucher@amd.com>, amd-gfx@lists.freedesktop.org, 
 Hugo Sales <hugo@hsal.es>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1739; i=hugo@hsal.es;
 h=from:subject:message-id; bh=Ut58d+JFx/v/0e313cngVToZRdQtNh5IG1vISQpyZc8=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsuWZ3y/v4J/yyIj7Gotvpe2inI6tlblGE87fF1/wt
 nTXDN8PR853lLIwiHExyIopsuje8GRgmTh5Zk7R8yUwc1iZQIYwcHEKwESqKxn+57EFM0fNX117
 nPeRhf7Z5lDbdxV6CaJeKVN37NQL5J03i5Fhq8T+RZLya/95+a7ryCtL+1N0YVmfftwLNhXd90o
 zbl5nBQDc/kh5
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The cmdline tests drop mode_config.mutex before
drm_connector_pick_cmdline_mode() reads connector->modes. Hold the lock
until it picks the mode, so the assert a later patch adds doesn't fire

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
Without this, drm_test_pick_cmdline_res_1920_1080_60 and the four
drm_test_pick_cmdline_named cases warn under CONFIG_PROVE_LOCKING
---
 drivers/gpu/drm/tests/drm_client_modeset_test.c | 6 ++----
 1 file changed, 2 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/tests/drm_client_modeset_test.c b/drivers/gpu/drm/tests/drm_client_modeset_test.c
index ec58fe064d86..63fbcc6b9af7 100644
--- a/drivers/gpu/drm/tests/drm_client_modeset_test.c
+++ b/drivers/gpu/drm/tests/drm_client_modeset_test.c
@@ -109,10 +109,9 @@ static void drm_test_pick_cmdline_res_1920_1080_60(struct kunit *test)
 
 	mutex_lock(&drm->mode_config.mutex);
 	ret = drm_helper_probe_single_connector_modes(connector, 1920, 1080);
+	mode = drm_connector_pick_cmdline_mode(connector);
 	mutex_unlock(&drm->mode_config.mutex);
 	KUNIT_ASSERT_GT(test, ret, 0);
-
-	mode = drm_connector_pick_cmdline_mode(connector);
 	KUNIT_ASSERT_NOT_NULL(test, mode);
 
 	KUNIT_EXPECT_TRUE(test, drm_mode_equal(expected_mode, mode));
@@ -148,10 +147,9 @@ static void drm_test_pick_cmdline_named(struct kunit *test)
 
 	mutex_lock(&drm->mode_config.mutex);
 	ret = drm_helper_probe_single_connector_modes(connector, 1920, 1080);
+	mode = drm_connector_pick_cmdline_mode(connector);
 	mutex_unlock(&drm->mode_config.mutex);
 	KUNIT_ASSERT_GT(test, ret, 0);
-
-	mode = drm_connector_pick_cmdline_mode(connector);
 	KUNIT_ASSERT_NOT_NULL(test, mode);
 
 	expected_mode = params->func(drm);

-- 
2.56.0

