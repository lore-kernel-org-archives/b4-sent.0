From: Aaron Kling <webgeek1234@gmail.com>
Subject: [PATCH v2 0/2] drm/panel: chipwealth-ch13726a: Drop 120hz mode
Date: Thu, 24 Dec 2026 01:36:16 -0600
Message-Id: <20261224-ch13726a-drop-120-v2-0-1dc3e4863b8f@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/33NTQ6CMBBA4as0s2ZMO1gUVt7DsKj9oZMIJa1pN
 IS7GzmA27f43gbFZ/YFBrFB9pULpwUGQY0AG80yeWQHgwCS1CmSPdqo2gt1Bl1OKyqSGLRq5fX
 8sOQ0NALW7AO/D/M+NgIil1fKn2NR1a/+06pCib3Wxsjggg/6Ns2GnyebZhj3ff8C1KSpm7IAA
 AA=
X-Change-ID: 20261209-ch13726a-drop-120-f513084bc2d5
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Teguh Sobirin <teguh@sobir.in>
Cc: dri-devel@lists.freedesktop.org, Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798097784; l=1133;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=ZVYZE1cUF33nquppCti+VQXIpB+y4yavXeMtHVcw5yM=;
 b=RcuJpskCuqL7syBXo0o3yICPEKVPpra8uYdL2Sj1p3q2rtp/G9KfdixKs8mobk7MoK8pllBdm
 Lr5yNbD/HvyD2N74jsbC8IY4a4XPGCMoa/KnktAloBZH4NVFlbPtJBb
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
Changes in v2:
- Add fixes tag to patch 1
- Enable TE signal in patch 2 as suggested by sashiko
- Link to v1: https://lore.kernel.org/r/20261209-ch13726a-drop-120-v1-0-955aa0fdfef5@gmail.com

---
Aaron Kling (2):
      drm/panel: chipwealth-ch13726a: Drop 120hz mode
      drm/panel: chipwealth-ch13726a: Switch to command mode

 drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c | 19 ++++---------------
 1 file changed, 4 insertions(+), 15 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261209-ch13726a-drop-120-f513084bc2d5

Best regards,
-- 
Aaron Kling <webgeek1234@gmail.com>

