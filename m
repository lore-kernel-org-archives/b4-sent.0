From: Alexandre Marquet <tb@a-marquet.fr>
Date: Sun, 06 Dec 2026 00:44:27 +0100
Subject: [PATCH v2 3/4] drm/panel-edp: put panel delays in lexical order
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-drm-misc-next-manta-auxbus-v2-3-390b739ce0db@a-marquet.fr>
References: <20261206-drm-misc-next-manta-auxbus-v2-0-390b739ce0db@a-marquet.fr>
In-Reply-To: <20261206-drm-misc-next-manta-auxbus-v2-0-390b739ce0db@a-marquet.fr>
To: Andrzej Hajda <andrzej.hajda@intel.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Robert Foss <rfoss@kernel.org>, 
 Laurent Pinchart <Laurent.pinchart@ideasonboard.com>, 
 Jonas Karlman <jonas@kwiboo.se>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Luca Ceresoli <luca.ceresoli@bootlin.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jingoo Han <jingoohan1@gmail.com>, Inki Dae <inki.dae@samsung.com>, 
 Inki Dae <daeinki@gmail.com>, Seung-Woo Kim <sw0312.kim@samsung.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Krzysztof Kozlowski <krzk@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>, 
 Douglas Anderson <dianders@chromium.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 Lukas Timmermann <linux@timmermann.space>, 
 Henrik Grimler <henrik@grimler.se>, Hendrik Noack <hendrik-noack@gmx.de>, 
 Nikita Zhandarovich <n.zhandarovich@fintech.ru>, 
 Alexandre Marquet <tb@a-marquet.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796514285; l=6380;
 i=tb@a-marquet.fr; s=20261023; h=from:subject:message-id;
 bh=cdSt4ibq2fHqbO0GFqTM41oWcNalUlMnHfAR352dBe4=;
 b=YYZC9ocXSgtn4155OM6KxYm1rQ5ebP938q90fvMSV6BN/BWZFT+J3E/yad86ah9iOXtkrB05F
 0ogUL9CJFGYAwY9erE6tbFxeETT2s14uKulEpkj1JAe2/erB3N/WxkS
X-Developer-Key: i=tb@a-marquet.fr; a=ed25519;
 pk=zVRSO6FDK46rqmeA2GuzAhM24eFlUq1QpmXi9/KCFyk=
X-Endpoint-Received: by B4 Relay for tb@a-marquet.fr/20261023 with auth_id=1334
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

No functional change. Ordering is actually pseudo-lexical, as numbers
are compared as a whole (to get 1-2-10-20 rather than 1-10-2-20).

Signed-off-by: Alexandre Marquet <tb@a-marquet.fr>
---
 drivers/gpu/drm/panel/panel-edp.c | 136 +++++++++++++++++++-------------------
 1 file changed, 68 insertions(+), 68 deletions(-)

diff --git a/drivers/gpu/drm/panel/panel-edp.c b/drivers/gpu/drm/panel/panel-edp.c
index fe2c1ce998475..9aab41dbc304e 100644
--- a/drivers/gpu/drm/panel/panel-edp.c
+++ b/drivers/gpu/drm/panel/panel-edp.c
@@ -1741,31 +1741,52 @@ static const struct of_device_id platform_of_match[] = {
 };
 MODULE_DEVICE_TABLE(of, platform_of_match);
 
-static const struct panel_delay delay_200_500_p2e80 = {
-	.hpd_absent = 200,
+static const struct panel_delay delay_50_500_e200_d200_po2e335 = {
+	.hpd_absent = 50,
 	.unprepare = 500,
-	.prepare_to_enable = 80,
+	.enable = 200,
+	.disable = 200,
+	.powered_on_to_enable = 335,
 };
 
-static const struct panel_delay delay_200_500_e50_p2e80 = {
-	.hpd_absent = 200,
+static const struct panel_delay delay_80_500_e50 = {
+	.hpd_absent = 80,
 	.unprepare = 500,
 	.enable = 50,
-	.prepare_to_enable = 80,
 };
 
-static const struct panel_delay delay_200_500_p2e100 = {
-	.hpd_absent = 200,
+static const struct panel_delay delay_80_500_e50_d50 = {
+	.hpd_absent = 80,
 	.unprepare = 500,
-	.prepare_to_enable = 100,
+	.enable = 50,
+	.disable = 50,
 };
 
-static const struct panel_delay delay_200_500_p2e200 = {
-	.hpd_absent = 200,
+static const struct panel_delay delay_80_500_e80_p2e200 = {
+	.hpd_absent = 80,
 	.unprepare = 500,
+	.enable = 80,
 	.prepare_to_enable = 200,
 };
 
+static const struct panel_delay delay_100_500_e200 = {
+	.hpd_absent = 100,
+	.unprepare = 500,
+	.enable = 200,
+};
+
+static const struct panel_delay delay_200_150_e50 = {
+	.hpd_absent = 200,
+	.unprepare = 150,
+	.enable = 50,
+};
+
+static const struct panel_delay delay_200_150_e200 = {
+	.hpd_absent = 200,
+	.unprepare = 150,
+	.enable = 200,
+};
+
 static const struct panel_delay delay_200_500_e50 = {
 	.hpd_absent = 200,
 	.unprepare = 500,
@@ -1780,63 +1801,59 @@ static const struct panel_delay delay_200_500_e50_d50_p2e200 = {
 	.prepare_to_enable = 200,
 };
 
-static const struct panel_delay delay_200_500_e80 = {
+static const struct panel_delay delay_200_500_e50_d100 = {
 	.hpd_absent = 200,
 	.unprepare = 500,
-	.enable = 80,
+	.enable = 50,
+	.disable = 100,
 };
 
-static const struct panel_delay delay_200_500_e80_d50 = {
+static const struct panel_delay delay_200_500_e50_p2e80 = {
 	.hpd_absent = 200,
 	.unprepare = 500,
-	.enable = 80,
-	.disable = 50,
+	.enable = 50,
+	.prepare_to_enable = 80,
 };
 
-static const struct panel_delay delay_80_500_e50 = {
-	.hpd_absent = 80,
+static const struct panel_delay delay_200_500_e50_po2e200 = {
+	.hpd_absent = 200,
 	.unprepare = 500,
 	.enable = 50,
+	.powered_on_to_enable = 200,
 };
 
-static const struct panel_delay delay_80_500_e80_p2e200 = {
-	.hpd_absent = 80,
+static const struct panel_delay delay_200_500_e50_po2e200_d100 = {
+	.hpd_absent = 200,
 	.unprepare = 500,
-	.enable = 80,
-	.prepare_to_enable = 200,
+	.enable = 50,
+	.powered_on_to_enable = 200,
+	.disable = 100,
 };
 
-static const struct panel_delay delay_200_500_e80_pu100 = {
+static const struct panel_delay delay_200_500_e80 = {
 	.hpd_absent = 200,
 	.unprepare = 500,
 	.enable = 80,
-	.pre_unprepare = 100,
-};
-
-static const struct panel_delay delay_100_500_e200 = {
-	.hpd_absent = 100,
-	.unprepare = 500,
-	.enable = 200,
 };
 
-static const struct panel_delay delay_200_500_e200 = {
+static const struct panel_delay delay_200_500_e80_d50 = {
 	.hpd_absent = 200,
 	.unprepare = 500,
-	.enable = 200,
+	.enable = 80,
+	.disable = 50,
 };
 
-static const struct panel_delay delay_200_500_e200_d100 = {
+static const struct panel_delay delay_200_500_e80_pu100 = {
 	.hpd_absent = 200,
 	.unprepare = 500,
-	.enable = 200,
-	.disable = 100,
+	.enable = 80,
+	.pre_unprepare = 100,
 };
 
-static const struct panel_delay delay_200_500_e200_d200 = {
+static const struct panel_delay delay_200_500_e200 = {
 	.hpd_absent = 200,
 	.unprepare = 500,
 	.enable = 200,
-	.disable = 200,
 };
 
 static const struct panel_delay delay_200_500_e200_d10 = {
@@ -1853,31 +1870,18 @@ static const struct panel_delay delay_200_500_e200_d50 = {
 	.disable = 50,
 };
 
-static const struct panel_delay delay_200_150_e200 = {
-	.hpd_absent = 200,
-	.unprepare = 150,
-	.enable = 200,
-};
-
-static const struct panel_delay delay_200_500_e50_po2e200 = {
-	.hpd_absent = 200,
-	.unprepare = 500,
-	.enable = 50,
-	.powered_on_to_enable = 200,
-};
-
-static const struct panel_delay delay_200_500_e50_po2e200_d100 = {
+static const struct panel_delay delay_200_500_e200_d100 = {
 	.hpd_absent = 200,
 	.unprepare = 500,
-	.enable = 50,
-	.powered_on_to_enable = 200,
+	.enable = 200,
 	.disable = 100,
 };
 
-static const struct panel_delay delay_200_150_e50 = {
+static const struct panel_delay delay_200_500_e200_d200 = {
 	.hpd_absent = 200,
-	.unprepare = 150,
-	.enable = 50,
+	.unprepare = 500,
+	.enable = 200,
+	.disable = 200,
 };
 
 static const struct panel_delay delay_200_500_e250 = {
@@ -1886,26 +1890,22 @@ static const struct panel_delay delay_200_500_e250 = {
 	.enable = 250,
 };
 
-static const struct panel_delay delay_50_500_e200_d200_po2e335 = {
-	.hpd_absent = 50,
+static const struct panel_delay delay_200_500_p2e80 = {
+	.hpd_absent = 200,
 	.unprepare = 500,
-	.enable = 200,
-	.disable = 200,
-	.powered_on_to_enable = 335,
+	.prepare_to_enable = 80,
 };
 
-static const struct panel_delay delay_200_500_e50_d100 = {
+static const struct panel_delay delay_200_500_p2e100 = {
 	.hpd_absent = 200,
 	.unprepare = 500,
-	.enable = 50,
-	.disable = 100,
+	.prepare_to_enable = 100,
 };
 
-static const struct panel_delay delay_80_500_e50_d50 = {
-	.hpd_absent = 80,
+static const struct panel_delay delay_200_500_p2e200 = {
+	.hpd_absent = 200,
 	.unprepare = 500,
-	.enable = 50,
-	.disable = 50,
+	.prepare_to_enable = 200,
 };
 
 #define EDP_PANEL_ENTRY(vend_chr_0, vend_chr_1, vend_chr_2, product_id, _delay, _name) \

-- 
2.43.0

