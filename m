From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Jianhua Lu <lujianhua000@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org
Cc: Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jialin Yang <zeshimengxin71453@gmail.com>
Subject: [PATCH v2] drm/panel: nt36523: round up Xiaomi Mi Pad 5 Pro 120 Hz
 pixel clock
Date: Fri, 18 Dec 2026 18:21:20 +0800
Message-Id: <20261218-nt36523-elish-clock-v2-1-76fba4ca4a74@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797589280; l=2673;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=n7nz+MITQhOoCYYdd3ODLx4ZxmlDUTN9WXe+d/PpAsU=;
 b=s7eLoVYViWSpxwX6LEqTehV6vo8g53r3EJzMPiGbKgEOAt1NME4JcpWU+j7yltDoWLuEBO4jv
 jX4GVVd+ZBxDFJ/Z4Dv0qfUY5naJ80pUO14A428EVue+nEou1BgsofA
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The 120 Hz modes for the Xiaomi Mi Pad 5 Pro (xiaomi,elish) BOE and CSOT
panels compute the pixel clock with integer division:

  (1600 + 60 + 8 + 60) * (2560 + 26 + 4 + 168) * 120 / 1000
  (1600 + 200 + 40 + 52) * (2560 + 26 + 4 + 168) * 120 / 1000

Truncation drops the fractional pixel clock and yields ~119.9999 Hz.
Mutter then reports 119999 mHz over wl_output and Waydroid's
hwcomposer truncates that further to 119 Hz (8403361 ns), causing
periodic frame drops against the real 120 Hz panel.

Use DIV_ROUND_UP() so both modes report 120000 mHz (120.000 Hz).  The
rounding adds less than 1 kHz to the pixel clock, which is within the
panel timing tolerances and keeps both modes at 120.000 Hz.

Fixes: de8ac5696ebc ("drm/panel: nt36523: Set 120Hz fps for xiaomi,elish panels")
Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>
---
Changes in v2:
- Rebased onto drm-misc-next at <9d3951739d71e676a1be144df83b6e3fcb6ef78a>;
  the panel driver file is identical to the previous torvalds/linux base.
- Resent as a clean plain-text patch without mail-client line wrapping;
  no functional changes from v1.
- v1: https://lore.kernel.org/r/CAJ5MVFLG8qNmLMHoRfc3bpmnDLK8cpmhgOwSoOxNSQcKYUTrWQ@mail.gmail.com/

 drivers/gpu/drm/panel/panel-novatek-nt36523.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/panel/panel-novatek-nt36523.c b/drivers/gpu/drm/panel/panel-novatek-nt36523.c
index 34b9123..6937a2a 100644
--- a/drivers/gpu/drm/panel/panel-novatek-nt36523.c
+++ b/drivers/gpu/drm/panel/panel-novatek-nt36523.c
@@ -8,6 +8,7 @@
 #include <linux/backlight.h>
 #include <linux/delay.h>
 #include <linux/gpio/consumer.h>
+#include <linux/math.h>
 #include <linux/module.h>
 #include <linux/of.h>
 #include <linux/of_graph.h>
@@ -889,7 +890,7 @@ static int j606f_boe_init_sequence(struct panel_info *pinfo)
 
 static const struct drm_display_mode elish_boe_modes[] = {
 	{
-		.clock = (1600 + 60 + 8 + 60) * (2560 + 26 + 4 + 168) * 120 / 1000,
+		.clock = DIV_ROUND_UP((1600 + 60 + 8 + 60) * (2560 + 26 + 4 + 168) * 120, 1000),
 		.hdisplay = 1600,
 		.hsync_start = 1600 + 60,
 		.hsync_end = 1600 + 60 + 8,
@@ -903,7 +904,7 @@ static const struct drm_display_mode elish_boe_modes[] = {
 
 static const struct drm_display_mode elish_csot_modes[] = {
 	{
-		.clock = (1600 + 200 + 40 + 52) * (2560 + 26 + 4 + 168) * 120 / 1000,
+		.clock = DIV_ROUND_UP((1600 + 200 + 40 + 52) * (2560 + 26 + 4 + 168) * 120, 1000),
 		.hdisplay = 1600,
 		.hsync_start = 1600 + 200,
 		.hsync_end = 1600 + 200 + 40,

base-commit: 9d3951739d71e676a1be144df83b6e3fcb6ef78a
-- 
2.56.1


