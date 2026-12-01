From: Mateo Amado Ares <mateoamadoares@gmail.com>
Date: Tue, 01 Dec 2026 09:26:53 +0100
Subject: [PATCH v2] media: amd: isp4: keep the subdev format when a stream
 stops
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-isp4-start-stream-deadlock-v2-1-7e654e81e243@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ6CMBBFr0JmbU1bEcGV9zAsSjvAKKWkrURDu
 LsFL+DmJy/5eW+BgJ4wwDVbwONMgdyYQB4y0L0aO2RkEoPkshDixBmFKWchKh/TelSWGVRmcPr
 JeIm5FAYbUQpIgsljS+9dfq9/HF7NA3XcjNujpxCd/+z1WWy/v0KzYJxVTXtWRZFfsK1unVU0H
 LWzUK/r+gXV+2dP1gAAAA==
X-Change-ID: 20261130-isp4-start-stream-deadlock-08e421deb181
To: Bin Du <bin.du@amd.com>, Nirujogi Pratap <pratap.nirujogi@amd.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Sultan Alsawaf <sultan@kerneltoast.com>, 
 Mario Limonciello <superm1@kernel.org>, linux-media@vger.kernel.org, 
 stable@vger.kernel.org, Mateo Amado Ares <mateoamadoares@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796113612; l=2381;
 i=mateoamadoares@gmail.com; s=20261130; h=from:subject:message-id;
 bh=7zb51xDaQPcSl+wbehNPNWTLnK8mdGp7sCAf+FOlSEw=;
 b=qiurPCmJiQC1m1TpNtpPaTw1uwXW2CVc8ZN3rOXslEutmOraKVsNdncNPZrQGV/G80Reupw2A
 49eRU85oxPwAkwHi5jtCvrbws6uFikv2tAcPxPeGq1/0AjntrdoGuzy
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
Sultan, if you already have a fix for this, I'm happy to drop mine.

Tested on an HP ZBook Ultra G1a with v7.3.6 plus Caspar's deadlock fix:
STREAMOFF/STREAMON without S_FMT now streams frames instead of failing.

Changes in v2:
- Drop patch 1, a duplicate of Caspar's fix [1].
- Keep the format on stream stop instead of setting it on every start
  (Bin).
- Link to v1: https://lore.kernel.org/r/20261130-isp4-start-stream-deadlock-v1-0-9bf5a6647ef9@gmail.com

[1] https://lore.kernel.org/all/20261028-isp4-start-stream-deadlock-v1-1-babd80273148@proton.me/
---
 drivers/media/platform/amd/isp4/isp4_subdev.c | 9 ---------
 1 file changed, 9 deletions(-)

diff --git a/drivers/media/platform/amd/isp4/isp4_subdev.c b/drivers/media/platform/amd/isp4/isp4_subdev.c
index a108d90ac..5b63909d3 100644
--- a/drivers/media/platform/amd/isp4/isp4_subdev.c
+++ b/drivers/media/platform/amd/isp4/isp4_subdev.c
@@ -354,15 +354,6 @@ static void isp4sd_uninit_stream(struct isp4_subdev *isp_subdev,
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

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261130-isp4-start-stream-deadlock-08e421deb181

Best regards,
--  
Mateo Amado Ares <mateoamadoares@gmail.com>

