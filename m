From: Aaron Kling <webgeek1234@gmail.com>
Subject: [PATCH 0/2] drm/panel: chipwealth-ch13726a: Drop 120hz mode
Date: Wed, 09 Dec 2026 18:28:26 -0600
Message-Id: <20261209-ch13726a-drop-120-v1-0-955aa0fdfef5@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MywqAIBAAfyX23IJu2etXokPplnuxUIgg/Pek4
 wzMvJA4CieYqhci35LkDAV0XYH1azgYxRUGUtRpUiNar5ueuhVdPC8sCnejGzW0myVnoHRX5F2
 e/zkvOX/I7lCFYwAAAA==
X-Change-ID: 20261209-ch13726a-drop-120-f513084bc2d5
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796862510; l=929;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=kxkIMoF+9TV7+WNAkWsP8FR8oUN4MPWCo1Vld0SAmqs=;
 b=KXInEyTpgezIFFOkS36rBkJES9jCnIYofvxeoo6zD78FY37GO4tS7fYBF2PJy1KNb/ZyqpgxU
 wNeavpDcamGAxHTz9NC/d0WDPxzay7RngnLV7kHIH+NByuWY06XHIHT
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The initial submission of the driver included a 120 hz mode as the mode
worked enough to push pixels at 120 frames per second. However, the
colors were off. The expectation was that color correction would be
needed in userspace to offset this. However over time, no solution has
been found to make this work. Hence, drop the mode. At the same time,
switch to the preferred cmd mode as video mode was only used to support
120 hz.

Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
Aaron Kling (2):
      drm/panel: chipwealth-ch13726a: Drop 120hz mode
      drm/panel: chipwealth-ch13726a: Switch to command mode

 drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c | 17 ++---------------
 1 file changed, 2 insertions(+), 15 deletions(-)
---
base-commit: 15908e5a31434d8e401f705a065ad534c8a6b22a
change-id: 20261209-ch13726a-drop-120-f513084bc2d5

Best regards,
-- 
Aaron Kling <webgeek1234@gmail.com>

