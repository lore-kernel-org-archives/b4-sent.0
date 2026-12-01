From: Mateo Amado Ares <mateoamadoares@gmail.com>
Date: Tue, 01 Dec 2026 10:57:42 +0100
Subject: [PATCH v3] media: amd: isp4: keep the subdev format when a stream
 stops
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-isp4-start-stream-deadlock-v3-1-21b41d0448d7@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42QzU7EIBSFX6VhLRMuBUobY+Y9jAsolxl0+iMwj
 WYy7y5tF7pSNyQnufm+w7mRhDFgIl11IxGXkMI0llA/VKQ/m/GENLiSCWdcAdSMhjQLmrKJubw
 RzUAdGneZ+jfKNAoODi1oIAUwR/ThY4M/v+w5Xe0r9nklrhfnkPIUPzf7Auvdv0QLUEZb66VRS
 jTo2+NpMOFy6KeBrKKFf6M4g19RnAJtUEmBGpCL+ifqvpeO+H4tw+T9J2TAlMw2TFc9bg7G9R9
 1gVpjnWa8qUHo4xynPI2HAZ/WFaxJSItwCLmrPCrvtZNONbJn0LS1bT2T4EAxKZ0TxjSSC1Ha3
 b8AApVZ2L4BAAA=
X-Change-ID: 20261130-isp4-start-stream-deadlock-08e421deb181
To: Bin Du <bin.du@amd.com>, Nirujogi Pratap <pratap.nirujogi@amd.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Sultan Alsawaf <sultan@kerneltoast.com>, 
 Mario Limonciello <superm1@kernel.org>, linux-media@vger.kernel.org, 
 stable@vger.kernel.org, Mateo Amado Ares <mateoamadoares@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796119061; l=3280;
 i=mateoamadoares@gmail.com; s=20261130; h=from:subject:message-id;
 bh=VJ6F4FHeuXIpKHNFCEmLAsFuxfK5VS/tbfvPaTK5leg=;
 b=bsqda/1XH5FjkfB45P1xm3hSNiZ8+Ulx6hMQ63gD7E6L5DN44mAhIpnhc4tJnl5Xz+7bkohXu
 /Kjp3E3DJ46BuLc/9fwMnZqznVbnbUXs/Om+RpmaPSf5c6xCdQoEiP7
X-Developer-Key: i=mateoamadoares@gmail.com; a=ed25519;
 pk=H39pWupQ8AzWlWDq2wp73pvcRDIYI/xM7zPT3ovEvos=
X-Endpoint-Received: by B4 Relay for mateoamadoares@gmail.com/20261130 with auth_id=1706
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

isp4sd_uninit_stream() clears the subdev pad format when a stream stops,
but the video node only sets it at probe and on VIDIOC_S_FMT. Restarting
a stream without S_FMT, which Chromium does during video calls, then
fails:

  amd_isp_capture amd_isp_capture: fail to get out prop
  amd_isp_capture amd_isp_capture: fail to setup output

Keep the format across stream stop.

Fixes: 4e5e7a7ddb4a ("media: platform: amd: isp4 subdev and firmware loading handling added")
Cc: stable@vger.kernel.org
Suggested-by: Bin Du <bin.du@amd.com>
Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Mateo Amado Ares <mateoamadoares@gmail.com>
---
Based on Caspar's deadlock fix [1].

Tested on an HP ZBook Ultra G1a with v7.3.6 plus [1]: STREAMOFF/STREAMON
without S_FMT now streams frames instead of failing. v3 only drops the
unused parameters and was build-tested.

Changes in v3:
- Drop the unused state and pad parameters of isp4sd_uninit_stream()
  (Bin).
- Rebase on [1].
- Link to v2: https://lore.kernel.org/r/20261201-isp4-start-stream-deadlock-v2-1-7e654e81e243@gmail.com

Changes in v2:
- Drop patch 1, a duplicate of [1].
- Keep the format on stream stop instead of setting it on every start
  (Bin).
- Link to v1: https://lore.kernel.org/r/20261130-isp4-start-stream-deadlock-v1-0-9bf5a6647ef9@gmail.com

[1] https://lore.kernel.org/all/20261028-isp4-start-stream-deadlock-v1-1-babd80273148@proton.me/
---
 drivers/media/platform/amd/isp4/isp4_subdev.c | 14 ++------------
 1 file changed, 2 insertions(+), 12 deletions(-)

diff --git a/drivers/media/platform/amd/isp4/isp4_subdev.c b/drivers/media/platform/amd/isp4/isp4_subdev.c
index 08512f060..a72d265cd 100644
--- a/drivers/media/platform/amd/isp4/isp4_subdev.c
+++ b/drivers/media/platform/amd/isp4/isp4_subdev.c
@@ -348,21 +348,11 @@ static int isp4sd_init_stream(struct isp4_subdev *isp_subdev)
 	return 0;
 }
 
-static void isp4sd_uninit_stream(struct isp4_subdev *isp_subdev,
-				 struct v4l2_subdev_state *state, u32 pad)
+static void isp4sd_uninit_stream(struct isp4_subdev *isp_subdev)
 {
 	struct isp4sd_sensor_info *sensor_info = &isp_subdev->sensor_info;
 	struct isp4sd_output_info *output_info = &sensor_info->output_info;
 	struct isp4_interface *ispif = &isp_subdev->ispif;
-	struct v4l2_mbus_framefmt *format;
-
-	format = v4l2_subdev_state_get_format(state, pad, 0);
-	if (!format) {
-		dev_err(isp_subdev->dev, "fail to get v4l2 format\n");
-	} else {
-		memset(format, 0, sizeof(*format));
-		format->code = MEDIA_BUS_FMT_YUYV8_1_5X8;
-	}
 
 	isp4if_clear_bufq(ispif);
 	isp4if_clear_cmdq(ispif);
@@ -785,7 +775,7 @@ static void __isp4sd_stop_stream(struct isp4_subdev *isp_subdev,
 			dev_dbg(dev, "wait stop stream suc\n");
 	}
 
-	isp4sd_uninit_stream(isp_subdev, state, pad);
+	isp4sd_uninit_stream(isp_subdev);
 }
 
 static int isp4sd_stop_stream(struct isp4_subdev *isp_subdev,

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261130-isp4-start-stream-deadlock-08e421deb181
prerequisite-message-id: <20261028-isp4-start-stream-deadlock-v1-1-babd80273148@proton.me>
prerequisite-patch-id: c6e32b46d8f414f9ca7d03294132efc76dfd3391

Best regards,
--  
Mateo Amado Ares <mateoamadoares@gmail.com>

