From: Petr Hodina <petr.hodina@protonmail.com>
Date: Sat, 19 Dec 2026 13:49:08 +0100
Subject: [PATCH v2 4/4] test: dm: video: check TrueType text on a 32bpp
 display
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-b4-simplefb-a8r8g8b8-v2-4-6d209b8ae432@protonmail.com>
References: <20261219-b4-simplefb-a8r8g8b8-v2-0-6d209b8ae432@protonmail.com>
In-Reply-To: <20261219-b4-simplefb-a8r8g8b8-v2-0-6d209b8ae432@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Tom Rini <trini@konsulko.com>, 
 Igor Belwon <igor.belwon@mentallysanemainliners.org>, 
 Aelin Reidel <aelin@mainlining.org>, Luca Weiss <luca.weiss@fairphone.com>, 
 Simon Glass <sjg@chromium.org>, Heinrich Schuchardt <xypron.glpk@gmx.de>, 
 Quentin Schulz <quentin.schulz@cherry.de>, David Heidelberg <david@ixit.cz>, 
 Petr Pavlata <petr@acrux.cz>, Petr Hodina <petr.hodina@protonmail.com>, 
 David Lechner <dlechner@baylibre.com>, 
 Julien Stephan <jstephan@baylibre.com>, Johan Jonker <jbx6244@gmail.com>, 
 Shahriyar Jalayeri <shahriyar@byteray.co.uk>, 
 Aristo Chen <aristo.chen@canonical.com>, 
 Daniel Golle <daniel@makrotopia.org>, 
 Casey Connolly <casey.connolly@linaro.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797684561; l=1965;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=tPI4wggM3Ph6M3W3DZlwxsFFTEk3oeWtKeFwn2MGESY=;
 b=bEczurI5JHhux+i2vTnae/TF90MRSwwaOwy9sWL7QtVoF1iXOz1rJMF7DGnj7F7gnvL6al90d
 OT8qwAM97Y5ARDeqPFyP1f7jIvDuoerpM3SRmPIzhUSTDLBWxPvTTAb
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Draw text in both polarities and check that it is visible and that every
pixel has the configured alpha byte.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 test/dm/video.c | 41 +++++++++++++++++++++++++++++++++++++++++
 1 file changed, 41 insertions(+)

diff --git a/test/dm/video.c b/test/dm/video.c
index 50412425d08..7d09661c484 100644
--- a/test/dm/video.c
+++ b/test/dm/video.c
@@ -773,6 +773,47 @@ static int dm_test_video_truetype(struct unit_test_state *uts)
 }
 DM_TEST(dm_test_video_truetype, UTF_SCAN_PDATA | UTF_SCAN_FDT);
 
+/* Test TrueType text on a 32bpp display, both dark-on-light and the reverse */
+static int dm_test_video_truetype_32(struct unit_test_state *uts)
+{
+	struct udevice *dev, *con;
+	struct video_priv *priv;
+	u32 fg, bg, *fb;
+	int i, pass;
+
+	ut_assertok(uclass_find_first_device(UCLASS_VIDEO, &dev));
+	ut_assertnonnull(dev);
+	ut_assertok(sandbox_sdl_set_bpp(dev, VIDEO_BPP32));
+	ut_assertok(uclass_get_device(UCLASS_VIDEO_CONSOLE, 0, &con));
+	priv = dev_get_uclass_priv(dev);
+	fb = priv->fb;
+	fg = priv->colour_fg;
+	bg = priv->colour_bg;
+
+	for (pass = 0; pass < 2; pass++) {
+		int num_fg = 0, num_bg = 0, num_alpha = 0;
+		int count = priv->xsize * priv->ysize;
+
+		priv->colour_fg = pass ? bg : fg;
+		priv->colour_bg = pass ? fg : bg;
+		ut_assertok(video_clear(dev));
+		vidconsole_set_cursor_pos(con, 0, 0);
+		vidconsole_put_string(con, "Hello");
+
+		for (i = 0; i < count; i++) {
+			num_fg += fb[i] == priv->colour_fg;
+			num_bg += fb[i] == priv->colour_bg;
+			num_alpha += (fb[i] & 0xff000000) == ALPHA;
+		}
+		ut_assert(num_fg > 0);
+		ut_assert(num_bg > count * 9 / 10);
+		ut_asserteq(count, num_alpha);
+	}
+
+	return 0;
+}
+DM_TEST(dm_test_video_truetype_32, UTF_SCAN_PDATA | UTF_SCAN_FDT);
+
 /* Test scrolling TrueType console */
 static int dm_test_video_truetype_scroll(struct unit_test_state *uts)
 {

-- 
2.56.1

