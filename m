From: Aaron Kling <webgeek1234@gmail.com>
Date: Wed, 09 Dec 2026 18:28:27 -0600
Subject: [PATCH 1/2] drm/panel: chipwealth-ch13726a: Drop 120hz mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-ch13726a-drop-120-v1-1-955aa0fdfef5@gmail.com>
References: <20261209-ch13726a-drop-120-v1-0-955aa0fdfef5@gmail.com>
In-Reply-To: <20261209-ch13726a-drop-120-v1-0-955aa0fdfef5@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796862510; l=1097;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=0GWrCVbwwYoHI3YYEBPBXTYsfYvKfqEYpPaKkMbUPJs=;
 b=JvUw8fsWzPCrPiZ2BgJyLoHYqSMGbYYea0CbgU0mwmGK5uR89ZcJGcxRGoYWUCN6n8K2rI9P4
 kYmreKZcLcKCKwjp9ofGxO8fJ6AaaJStUs6AfEy9jbEmBwfTn4tifEq
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The mode displays with incorrect colors and no proper fix has been
found.

Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
 drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c | 12 ------------
 1 file changed, 12 deletions(-)

diff --git a/drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c b/drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c
index e72636919d5aa..3d13f257c4456 100644
--- a/drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c
+++ b/drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c
@@ -126,18 +126,6 @@ static int ch13726a_unprepare(struct drm_panel *panel)
 }
 
 static const struct drm_display_mode thor_bottom_modes[] = {
-	{
-		/* 120Hz */
-		.clock = (1080 + 28 + 4 + 36) * (1240 + 16 + 4 + 8) * 120 / 1000,
-		.hdisplay = 1080,
-		.hsync_start = 1080 + 28,
-		.hsync_end = 1080 + 28 + 4,
-		.htotal = 1080 + 28 + 4 + 36,
-		.vdisplay = 1240,
-		.vsync_start = 1240 + 16,
-		.vsync_end = 1240 + 16 + 4,
-		.vtotal = 1240 + 16 + 4 + 8,
-	},
 	{
 		/* 60Hz */
 		.clock = (1080 + 28 + 4 + 36) * (1240 + 16 + 4 + 8) * 60 / 1000,

-- 
2.56.0

