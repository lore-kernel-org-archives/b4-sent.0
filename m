From: Aaron Kling <webgeek1234@gmail.com>
Date: Thu, 24 Dec 2026 01:36:17 -0600
Subject: [PATCH v2 1/2] drm/panel: chipwealth-ch13726a: Drop 120hz mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-ch13726a-drop-120-v2-1-1dc3e4863b8f@gmail.com>
References: <20261224-ch13726a-drop-120-v2-0-1dc3e4863b8f@gmail.com>
In-Reply-To: <20261224-ch13726a-drop-120-v2-0-1dc3e4863b8f@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Teguh Sobirin <teguh@sobir.in>
Cc: dri-devel@lists.freedesktop.org, Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798097784; l=1187;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=pnUuALn/bWsHaKP41Np5Zqnu3f/bNJZc5XlM1LekhgM=;
 b=X0RhSGOTZD51CPxsOwqD0nF8cLs14m0aUJrxaEY9C/BSR0iOnh91Cg1hg+gTEtZZL58SthEOh
 Q2ZRM3GcsEzDftL9+wV6g2VvalcuktoTdh6ACBf8Wc2cRdNc/GQxMdm
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The mode displays with incorrect colors and no proper fix has been
found.

Fixes: 3ee01b8647b5 ("drm/panel: Add panel driver for ChipWealth CH13726A based panels")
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
2.56.1

