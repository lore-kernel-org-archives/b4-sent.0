From: Devon Openheim <devopenm@proton.me>
Date: Mon, 14 Dec 2026 18:18:08 +0100
Subject: [PATCH] backlight: qcom-wled: apply CABC config when strings match
 bootloader
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-wled4-cabc-fix-v1-1-5ba88a2fd006@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ7CMAwEv1L5jBEJIRF8peLguC4NQgHFUJCq/
 p0EjjPanQVUShKFU7dAkTlpuucKZtMBT5QvgmmoDHZnvbHGYXT4vsngkCkyjumDx0D70XsndDB
 Qf48iVf+a/fnP+opX4WcLtUUkFYyFMk9NzWHrsHDA5mFdv5hgn8WVAAAA
X-Change-ID: 20261214-b4-wled4-cabc-fix-97a3f664ea51
To: Lee Jones <lee@kernel.org>, Daniel Thompson <danielt@kernel.org>, 
 Jingoo Han <jingoohan1@gmail.com>, Helge Deller <deller@gmx.de>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-fbdev@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797268687; l=1295;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=Bk2U9bL/vIOaYIBGFt/oRforyId2NMaM2RhOsYXju78=;
 b=XBoVoSNyxql5WVCSCXl8aRpoZQWmqDhYEwHmkrfe+7KKK9rEGFjB9ca9rjhhp5EmHSv+zmFHK
 MeBZPnzFzLpC+cY6RvEnqZKntw8CEEoank2OA9LgtTMXuOFPvmojawM
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In wled4_setup(), when sink_cfg == sink_en (because the bootloader
already enabled the same LED strings), the function returns early after
wled_auto_detection_at_init() without calling wled4_cabc_config() or
toggling the sync bit.

Call wled4_cabc_config(wled, wled->cfg.cabc) and
wled->wled_sync_toggle(wled) before the early return so DT CABC
configuration takes effect even when the bootloader pre-configured the
same strings.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/video/backlight/qcom-wled.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/drivers/video/backlight/qcom-wled.c b/drivers/video/backlight/qcom-wled.c
index a95eb6736..e41102d56 100644
--- a/drivers/video/backlight/qcom-wled.c
+++ b/drivers/video/backlight/qcom-wled.c
@@ -1063,6 +1063,14 @@ static int wled4_setup(struct wled *wled)
 	}
 
 	if (sink_cfg == sink_en) {
+		rc = wled4_cabc_config(wled, wled->cfg.cabc);
+		if (rc < 0)
+			return rc;
+
+		rc = wled->wled_sync_toggle(wled);
+		if (rc < 0)
+			return rc;
+
 		rc = wled_auto_detection_at_init(wled);
 		return rc;
 	}

---
base-commit: c7e6e95444f8ce006354c276220cbcf1948d086a
change-id: 20261214-b4-wled4-cabc-fix-97a3f664ea51

Best regards,
--  
Devon Openheim <devopenm@proton.me>

