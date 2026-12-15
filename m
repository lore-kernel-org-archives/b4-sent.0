From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:40 +0100
Subject: [PATCH v2 17/18] test: expo: Test the layout with a rotated
 display
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-17-1e92e78a87d6@protonmail.com>
References: <20261215-b4-expo-colours-v2-0-1e92e78a87d6@protonmail.com>
In-Reply-To: <20261215-b4-expo-colours-v2-0-1e92e78a87d6@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, Simon Glass <sjg@chromium.org>, 
 Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Alexander Martinz <amartinz@shiftphones.com>, 
 =?utf-8?q?Guido_G=C3=BCnther?= <agx@sigxcpu.org>, 
 Petr Pavlata <petr@acrux.cz>, David Heidelberg <david@ixit.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=1949;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=kHFhoK2wlzaRJ6KkFv5I9LSvkkuInwiyWep4D/b9irg=;
 b=/HxQIq9ckgbNePoWJsDW76NZS31LGRQh1i+Dn7e/s3sg9zhA9D/uqcqnFX2MBEhOtbQB/7vDK
 KfRjIrNz/wcCdcmhLFjzTIdY3QoLYlaRxE0dndTMuecv50lHIhfzsRM
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Check that a box sized to the whole display gets the rotated width and
height from scene_arrange() for rotations 0 to 3.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 test/boot/expo.c | 43 +++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 43 insertions(+)

diff --git a/test/boot/expo.c b/test/boot/expo.c
index faaae178970..9cc4ab40b0e 100644
--- a/test/boot/expo.c
+++ b/test/boot/expo.c
@@ -1332,3 +1332,46 @@ static int expo_bg_rgb(struct unit_test_state *uts)
 	return 0;
 }
 BOOTSTD_TEST(expo_bg_rgb, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);
+
+/* Test that the layout uses the size of the display as the console sees it */
+static int expo_rotated_layout(struct unit_test_state *uts)
+{
+	struct scene_obj_box *box;
+	struct video_priv *vid_priv;
+	struct scene *scn;
+	struct udevice *dev;
+	struct expo *exp;
+	int rot;
+
+	ut_assertok(uclass_first_device_err(UCLASS_VIDEO, &dev));
+	vid_priv = dev_get_uclass_priv(dev);
+
+	ut_assertok(expo_new(EXPO_NAME, NULL, &exp));
+	ut_assert(scene_new(exp, SCENE_NAME1, SCENE1, &scn) > 0);
+	ut_assertok(expo_set_display(exp, dev));
+	ut_assert(scene_box(scn, "frame", OBJ_BOX, 1, NULL) > 0);
+	box = scene_obj_find(scn, OBJ_BOX, SCENEOBJT_BOX);
+	ut_assertnonnull(box);
+
+	for (rot = 0; rot < 4; rot++) {
+		const bool turned = rot % 2;
+
+		vid_priv->rot = rot;
+		ut_assertok(scene_obj_set_bbox(scn, OBJ_BOX, 0, 0,
+					       SCENEOB_DISPLAY_MAX,
+					       SCENEOB_DISPLAY_MAX));
+		ut_assertok(scene_arrange(scn));
+
+		/* a quarter turn swaps the width and height seen by expo */
+		ut_asserteq(turned ? vid_priv->ysize : vid_priv->xsize,
+			    box->obj.bbox.x1);
+		ut_asserteq(turned ? vid_priv->xsize : vid_priv->ysize,
+			    box->obj.bbox.y1);
+	}
+
+	vid_priv->rot = 0;
+	expo_destroy(exp);
+
+	return 0;
+}
+BOOTSTD_TEST(expo_rotated_layout, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);

-- 
2.56.1

