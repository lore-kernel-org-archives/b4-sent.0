From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:30:34 +0400
Subject: [PATCH] drm/ingenic: Disable the clocks after shutting down the
 display
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d81-v1-1-96754f58581c@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQyNL3WKjAt0UC0NdI4OkxKRkc0OTxNQUJaDqgqLUtMwKsEnRsRB+cWl
 SVmpyCUi7Um0tANq9EARrAAAA
X-Change-ID: 20261129-s2p-d81-20babc714aed
To: Paul Cercueil <paul@crapouillou.net>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Sam Ravnborg <sam@ravnborg.org>
Cc: linux-mips@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937435; l=1843;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=cxC+QNRePocMrHkK4JakpH6LtIwnoCxbjenQFwFwCVU=;
 b=4z8vYwEPYoheF5HtXciwrRM3i/2qCFhqOV7ApTmKImk0IyoZO8m7cYkoz3Oajd3J16WNv87lS
 3HyqXNYhL8NCCYr4mgwpNVAjofKTdA5lb9N1IbIATi7fYwT+o3jK008
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ingenic_drm_unbind() disables the LCD and pixel clocks before it calls
drm_dev_unregister() and drm_atomic_helper_shutdown(). The shutdown
disables the CRTC and the planes, which writes the LCD controller
registers through the regmap, and the vblank interrupt stays enabled
until then. All of that now happens with the clocks already off.

Unregister the device and shut down the display first, then remove the
clock notifier and disable the clocks.

Fixes: 90b86fcc47b4 ("DRM: Add KMS driver for the Ingenic JZ47xx SoCs")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/gpu/drm/ingenic/ingenic-drm-drv.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/ingenic/ingenic-drm-drv.c b/drivers/gpu/drm/ingenic/ingenic-drm-drv.c
index 625ec76cf04d..bc4a6dec680d 100644
--- a/drivers/gpu/drm/ingenic/ingenic-drm-drv.c
+++ b/drivers/gpu/drm/ingenic/ingenic-drm-drv.c
@@ -1441,13 +1441,14 @@ static void ingenic_drm_unbind(struct device *dev)
 	struct ingenic_drm *priv = dev_get_drvdata(dev);
 	struct clk *parent_clk = clk_get_parent(priv->pix_clk);
 
+	drm_dev_unregister(&priv->drm);
+	drm_atomic_helper_shutdown(&priv->drm);
+
 	clk_notifier_unregister(parent_clk, &priv->clock_nb);
 	if (priv->lcd_clk)
 		clk_disable_unprepare(priv->lcd_clk);
 	clk_disable_unprepare(priv->pix_clk);
 
-	drm_dev_unregister(&priv->drm);
-	drm_atomic_helper_shutdown(&priv->drm);
 	dev_set_drvdata(dev, NULL);
 }
 

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d81-20babc714aed

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

