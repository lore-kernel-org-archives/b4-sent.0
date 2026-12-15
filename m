From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:34 +0100
Subject: [PATCH v2 11/18] test: expo: Test a box with its own colour
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-11-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=2796;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=Ve/wVNx1VX+rhxBGj2ofFDk2/RL5RloDwuBotswQhZA=;
 b=uFWBONAszcXlC6boxgM8SaKGE3RznFMCJCwOmQTLRQOfVHzhVGWfguM/fCfraUZ5AYCgdzzyh
 A1ZHQfcHfVeCRnidwLkm6PKxI1PeFGSlcY/jHqJel6DNXJdOHqyb/dO
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add expo_box_rgb() to check that scene_box_set_rgb() records the colour on
a box.

Returns -ENOENT for a non-box object or an unknown ID

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 test/boot/expo.c | 66 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 66 insertions(+)

diff --git a/test/boot/expo.c b/test/boot/expo.c
index a895a22b97f..58a7e14073c 100644
--- a/test/boot/expo.c
+++ b/test/boot/expo.c
@@ -1145,3 +1145,69 @@ static int expo_txt_rgb(struct unit_test_state *uts)
 	return 0;
 }
 BOOTSTD_TEST(expo_txt_rgb, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);
+
+/* Get the value of a pixel in the frame buffer */
+static u32 get_pixel(struct video_priv *vid_priv, int x, int y)
+{
+	void *line = vid_priv->fb + y * vid_priv->line_length;
+
+	switch (VNBYTES(vid_priv->bpix)) {
+	case 1:
+		return ((u8 *)line)[x];
+	case 2:
+		return ((u16 *)line)[x];
+	default:
+		return ((u32 *)line)[x];
+	}
+}
+
+/* Test drawing a box in its own colour, as used for a horizontal rule */
+static int expo_box_rgb(struct unit_test_state *uts)
+{
+	struct scene_obj_box *box;
+	struct video_priv *vid_priv;
+	struct scene *scn;
+	struct udevice *dev;
+	struct expo *exp;
+	u32 colour;
+
+	ut_assertok(uclass_first_device_err(UCLASS_VIDEO, &dev));
+	vid_priv = dev_get_uclass_priv(dev);
+
+	ut_assertok(expo_new(EXPO_NAME, NULL, &exp));
+	ut_assert(scene_new(exp, SCENE_NAME1, SCENE1, &scn) > 0);
+	ut_assertok(expo_set_display(exp, dev));
+
+	ut_assert(scene_box(scn, "rule", OBJ_BOX, 2, &box) > 0);
+	ut_assertok(scene_obj_set_bbox(scn, OBJ_BOX, 10, 20, 200, 22));
+	ut_assertok(expo_set_scene_id(exp, SCENE1));
+
+	/* the box is drawn in the default foreground colour */
+	ut_assert(!box->has_rgb);
+	ut_assertok(expo_render(exp));
+	ut_asserteq(vid_priv->colour_fg, get_pixel(vid_priv, 100, 20));
+
+	/* a different colour is used instead */
+	ut_assertok(scene_box_set_rgb(scn, OBJ_BOX, 0x30363d));
+	ut_assert(box->has_rgb);
+	ut_asserteq(0x30363d, box->rgb);
+	ut_assertok(expo_render(exp));
+	colour = video_rgb_to_colour(vid_priv, 0x30363d);
+	ut_asserteq(colour, get_pixel(vid_priv, 100, 20));
+	ut_asserteq(colour, get_pixel(vid_priv, 100, 21));
+
+	/* the box does not extend beyond its bounding box */
+	ut_assert(colour != get_pixel(vid_priv, 100, 22));
+	ut_assert(colour != get_pixel(vid_priv, 100, 19));
+
+	/* only boxes have a colour */
+	ut_assert(scene_txt_str(scn, "text", OBJ_TEXT, STR_TEXT, "my string",
+				NULL) > 0);
+	ut_asserteq(-ENOENT, scene_box_set_rgb(scn, OBJ_TEXT, 0));
+	ut_asserteq(-ENOENT, scene_box_set_rgb(scn, 9999, 0));
+
+	expo_destroy(exp);
+
+	return 0;
+}
+BOOTSTD_TEST(expo_box_rgb, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);

-- 
2.56.1

