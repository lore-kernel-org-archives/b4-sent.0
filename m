From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:26:23 +0400
Subject: [PATCH] drm/msm/hdmi: Do not put runtime PM in detect_reg() when
 resume fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-c04-v1-1-3eeebb302b72@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDVpmxJcRSy0HYwF0kEk0rsrl
 l/yv3cDYyBkaLIbAp7EtC4JKs/ATf0yoiCfDFrqUildC9abcNIIY33l+9qownhI9RZwoOt7arv
 ffNgZ3f7OIcYHIcaWtWsAAAA=
X-Change-ID: 20261129-s2p-c04-4bd8da94154d
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937184; l=1680;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=qHCRxk+S+Fi/MMDBn8fpVw8gUIN7KlSmmXCpe3b2Od4=;
 b=kX05ueCKtflYTz7Js+2PeE3r8ADQiuyGjq2bAFzDU/UNVIlZGyjSyXJpA116iZeQxXehYAMnh
 yuCo2lVRCo9BumtFRkHqS73TOjUexr+TzPYvxS8a8SCO8QF0aXyl/V3
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

detect_reg() jumps to the out label when pm_runtime_resume_and_get()
fails and then calls pm_runtime_put(). The failed call did not take a
usage count, so this drops a reference owned by someone else, or warns
about an underflow.

Only read the status register and drop the reference when the resume
succeeded.

Fixes: 81aa83419706 ("drm/msm/hdmi: switch to pm_runtime_resume_and_get()")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/gpu/drm/msm/hdmi/hdmi_hpd.c | 11 ++++-------
 1 file changed, 4 insertions(+), 7 deletions(-)

diff --git a/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c b/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c
index 2cccd9062584..03e33ece890a 100644
--- a/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c
+++ b/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c
@@ -157,13 +157,10 @@ static enum drm_connector_status detect_reg(struct hdmi *hdmi)
 	int ret;
 
 	ret = pm_runtime_resume_and_get(&hdmi->pdev->dev);
-	if (ret)
-		goto out;
-
-	hpd_int_status = hdmi_read(hdmi, REG_HDMI_HPD_INT_STATUS);
-
-out:
-	pm_runtime_put(&hdmi->pdev->dev);
+	if (!ret) {
+		hpd_int_status = hdmi_read(hdmi, REG_HDMI_HPD_INT_STATUS);
+		pm_runtime_put(&hdmi->pdev->dev);
+	}
 
 	return (hpd_int_status & HDMI_HPD_INT_STATUS_CABLE_DETECTED) ?
 			connector_status_connected : connector_status_disconnected;

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c04-4bd8da94154d

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

