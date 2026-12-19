From: Demeter Barna <me@fromdisposition.org>
Date: Sat, 19 Dec 2026 17:55:32 +0000
Subject: [PATCH] drm/panel: visionox-vtdr6130: Keep the panel in reset from
 probe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-vtdr6130-reset-at-probe-v1-1-38c064119a93@fromdisposition.org>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMPQ7CMAxA4atUnrEUO6L8XAUxJKkBM7SVHSqkq
 ncnwPgN763gYioO524Fk0Vdp7GBdh2URxrvgjo0AwfuiemESx2spxjQxKViqjjblAUzl0M6hhh
 pz9Dq2eSm79/5cv3bX/kppX53sG0fwaJrkHsAAAA=
X-Change-ID: 20261219-vtdr6130-reset-at-probe-b2c7a8033152
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>
Cc: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Roman Linev <admin@mswin.me>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797702934; l=2303;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=x+1PP6so4KNOEMhAbnQJUBPOyevOCEgum2qh0/ge708=;
 b=aIzDqtPi3V2wS4yRaRCFaGD7E3R4YG2s20DESMhHNhg9QAqYQL0SLXl6dzkfpWH5jmfz1S3gg
 0YEuhewWB+2APugCDHlvgK8SD5jAmqnqnuMnbt+VCNQt8w+DYK1q231
X-Developer-Key: i=me@fromdisposition.org; a=ed25519;
 pk=S0QFlGq1BQEaAtPPdAH8YKEOXMeRuSkTgctXuvtU+1Y=
X-Endpoint-Received: by B4 Relay for me@fromdisposition.org/20261012 with auth_id=1163
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver requests the reset GPIO deasserted, so a panel that the
bootloader left on keeps running until the first prepare. Prepare then
resets the running panel and starts sending the init sequence about
10 ms later. After a reset while awake the panel ignores commands for
about 100 ms, so Set Tear On and Exit Sleep Mode get lost. The panel
stays asleep, sends no TE, and the screen stays black until it is
turned off and on again.

Request the reset GPIO asserted instead, as most panel drivers do. The
panel then stays in reset from probe until the first prepare, which
took 175-305 ms in testing, so it is ready when the init sequence
comes. Later resets come after unprepare(), which puts the panel to
sleep first, so they are not affected.

The same fix was made for the Sony ACX565AKM panel in commit
7c4bada12d32 ("drm/panel: sony-acx565akm: Fix race condition in probe").

Fixes: 2349183d32d8 ("drm/panel: add visionox vtdr6130 DSI panel driver")
Signed-off-by: Demeter Barna <me@fromdisposition.org>
---
Tested on the Razer Edge 5G: without this change the screen stays black
until it is turned off and on again, with it the picture comes up at
once. Other boards with this panel were not tested.

It became visible after commit da435413e636 ("clk: qcom:

dispcc-sm8250: Don't park mdp_clk_src at registration") in linux-next.
---
 drivers/gpu/drm/panel/panel-visionox-vtdr6130.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/panel/panel-visionox-vtdr6130.c b/drivers/gpu/drm/panel/panel-visionox-vtdr6130.c
index d0db128cd..5732ab564 100644
--- a/drivers/gpu/drm/panel/panel-visionox-vtdr6130.c
+++ b/drivers/gpu/drm/panel/panel-visionox-vtdr6130.c
@@ -429,7 +429,7 @@ static int visionox_vtdr6130_probe(struct mipi_dsi_device *dsi)
 	if (ret < 0)
 		return ret;
 
-	ctx->reset_gpio = devm_gpiod_get(dev, "reset", GPIOD_OUT_LOW);
+	ctx->reset_gpio = devm_gpiod_get(dev, "reset", GPIOD_OUT_HIGH);
 	if (IS_ERR(ctx->reset_gpio))
 		return dev_err_probe(dev, PTR_ERR(ctx->reset_gpio),
 				     "Failed to get reset-gpios\n");

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261219-vtdr6130-reset-at-probe-b2c7a8033152

Best regards,
--  
Demeter Barna <me@fromdisposition.org>

