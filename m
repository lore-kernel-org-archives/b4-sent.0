From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Tue, 08 Dec 2026 19:04:19 +0100
Subject: [PATCH] drm/msm/dp: read the sink again when its EDID was dropped
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-upstream-dp-edid-reread-v1-1-6d5ffb426191@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMzQrCMBAE4Fcpe3axjX/BVxEPm2S1ERrDbiqF0
 nc30eM3zMwKyhJZ4dqtIPyJGt+pYth14EdKT8YYqsH05jyY3uKctQjThCEjhxhQuDKgvRz8icL
 ROuegrrPwIy6/59v9b53di31pd63hSBmdUPJjixIvZT+RFhbYti97eRsfmQAAAA==
X-Change-ID: 20261208-upstream-dp-edid-reread-873c5ad48bbb
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796753060; l=2714;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=AXPef2qnZgSXcXiAPu5p0KTknZIgIDBRahbhnu6Is5o=;
 b=fwHuOX0CyFz50902oUfGSor0q5sIP5bqVEGGyU5kdOybsn88p91FzyWPf21ro2yCK7hxx2iW5
 PTVukxe1koMDKHt2lg/HL9mId9dVqnOXSZSw0Q+JbGJ9L5MWk3Cz3pQ
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit c354a5ff0cef ("drm/msm/dp: don't take extra references on
multiple plug events"), msm_dp_hpd_plug_handle() ignores "connected"
events while the sink is plugged. The probe helper, however, drops the
EDID of a connector that it sees disconnected without an unplug event
reaching the driver, for example when the connector is forced off
through sysfs. When the connector is enabled again, the next probe
reports it connected, the plug event is ignored, msm_dp_bridge_get_modes()
finds no EDID and the probe helper falls back to the no-EDID modes with
640x480 preferred.

On an external DisplayPort monitor (USB-C DP altmode):

  echo off > /sys/class/drm/card1-DP-1/status
  echo detect > /sys/class/drm/card1-DP-1/status

leaves the monitor with 5 modes instead of its 47, and the compositor
drives it at 640x480.

Read the sink again from the plug handler when it is still plugged but
the connector has no EDID, without taking another runtime PM reference:
the one from the first plug event is still held.

Tested on the Xiaomi 13 Ultra (SM8550) with next-20261207 and out-of-tree
board support, with a 3440x1440 monitor on USB-C: the sequence above
now restores all 47 modes and the monitor comes back at 3440x1440.

Fixes: c354a5ff0cef ("drm/msm/dp: don't take extra references on multiple plug events")
Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
Note for reviewers: an alternative would be for the DP bridge to provide the
EDID through .edid_read, so that the probe helper reads it on every probe.
This patch is the minimal fix on top of the plug event change.
---
 drivers/gpu/drm/msm/dp/dp_display.c | 12 ++++++++++--
 1 file changed, 10 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/msm/dp/dp_display.c b/drivers/gpu/drm/msm/dp/dp_display.c
index 3493cffb989a..62ed46042ed4 100644
--- a/drivers/gpu/drm/msm/dp/dp_display.c
+++ b/drivers/gpu/drm/msm/dp/dp_display.c
@@ -418,8 +418,16 @@ static int msm_dp_hpd_plug_handle(struct msm_dp_display_private *dp)
 
 	guard(mutex)(&dp->plugged_lock);
 
-	if (dp->plugged)
-		return 0;
+	if (dp->plugged) {
+		/* EDID dropped by the probe helper, e.g. forced off: read it again */
+		if (dp->msm_dp_display.connector->edid_blob_ptr)
+			return 0;
+
+		msm_dp_aux_enable_xfers(dp->aux, true);
+		msm_dp_display_host_phy_init(dp);
+
+		return msm_dp_display_process_hpd_high(dp);
+	}
 
 	ret = pm_runtime_resume_and_get(&pdev->dev);
 	if (ret) {

---
base-commit: 065bc586f60ad077f3887e9d1ebf3b8b9600aecf
change-id: 20261208-upstream-dp-edid-reread-873c5ad48bbb

Best regards,
--  
Zhongyuan Zhang <zhongyuan026@gmail.com>

