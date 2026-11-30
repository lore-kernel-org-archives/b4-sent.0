From: Mateo Amado Ares <mateoamadoares@gmail.com>
Date: Mon, 30 Nov 2026 23:24:29 +0100
Subject: [PATCH 1/2] media: amd: isp4: fix self-deadlock in
 isp4sd_start_stream() error path
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-isp4-start-stream-deadlock-v1-1-9bf5a6647ef9@gmail.com>
References: <20261130-isp4-start-stream-deadlock-v1-0-9bf5a6647ef9@gmail.com>
In-Reply-To: <20261130-isp4-start-stream-deadlock-v1-0-9bf5a6647ef9@gmail.com>
To: Bin Du <bin.du@amd.com>, Nirujogi Pratap <pratap.nirujogi@amd.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 linux-media@vger.kernel.org, stable@vger.kernel.org, 
 Mateo Amado Ares <mateoamadoares@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796077480; l=3460;
 i=mateoamadoares@gmail.com; s=20261130; h=from:subject:message-id;
 bh=Ph/AkU3J9SG94cmuuwDhBNepXBDPZr2AfkH9RSKJ+ko=;
 b=j8gPYZHBxpDEy3F/AVZYUqkZti+CYiMT7RkIUiQlWbIBdoD1TRq8pyuMGwnYEzw8bzh29yMcM
 oi9bQoIDnJ3CZ+VWwCd85wA7WKxyIjxZYVXVcAd45o8fJVsdEFCBiB2
X-Developer-Key: i=mateoamadoares@gmail.com; a=ed25519;
 pk=H39pWupQ8AzWlWDq2wp73pvcRDIYI/xM7zPT3ovEvos=
X-Endpoint-Received: by B4 Relay for mateoamadoares@gmail.com/20261130 with auth_id=1706
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

isp4sd_start_stream() holds ops_mutex via guard(mutex) and, when
isp4sd_init_stream() or isp4sd_setup_output() fails, jumps to
err_stop_stream and calls isp4sd_stop_stream(). That helper takes the
same ops_mutex, re-acquiring a non-recursive mutex already held by the
current thread, so any stream start failure deadlocks in VIDIOC_STREAMON:

  INFO: task ThreadPoolSingl:893936 blocked for more than 245 seconds.
  INFO: task ThreadPoolSingl:893936 is blocked on a mutex likely owned by task ThreadPoolSingl:893936.
   isp4sd_stop_stream.isra.0+0x52/0x200 [amd_isp4_capture]
   isp4sd_enable_streams.cold+0x60/0x2ad [amd_isp4_capture]
   v4l2_subdev_enable_streams+0x27f/0x400 [videodev]
   call_s_stream+0x48/0x110 [videodev]
   isp4vid_qops_start_streaming+0x114/0x190 [amd_isp4_capture]
   vb2_start_streaming+0x67/0x130 [videobuf2_common]
   vb2_core_streamon+0x98/0xf0 [videobuf2_common]

The task is unkillable, every later open of the video node blocks on the
same mutex, and the camera is unusable until reboot.

Move the body of isp4sd_stop_stream() into __isp4sd_stop_stream(), which
expects ops_mutex to be held, and call it from the error path.
isp4sd_stop_stream() keeps taking the lock for the disable_streams path.

This is the same bug as the one fixed in isp4sd_pwron_and_init() by
commit ef46d80a7015 ("media: amd: isp4: fix self-deadlock in
isp4sd_pwron_and_init() error path").

Fixes: 4e5e7a7ddb4a ("media: platform: amd: isp4 subdev and firmware loading handling added")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Mateo Amado Ares <mateoamadoares@gmail.com>
---
 drivers/media/platform/amd/isp4/isp4_subdev.c | 15 +++++++++++----
 1 file changed, 11 insertions(+), 4 deletions(-)

diff --git a/drivers/media/platform/amd/isp4/isp4_subdev.c b/drivers/media/platform/amd/isp4/isp4_subdev.c
index a108d90..08512f0 100644
--- a/drivers/media/platform/amd/isp4/isp4_subdev.c
+++ b/drivers/media/platform/amd/isp4/isp4_subdev.c
@@ -745,15 +745,15 @@ err_module_disable:
 	return -EINVAL;
 }
 
-static int isp4sd_stop_stream(struct isp4_subdev *isp_subdev,
-			      struct v4l2_subdev_state *state, u32 pad)
+static void __isp4sd_stop_stream(struct isp4_subdev *isp_subdev,
+				 struct v4l2_subdev_state *state, u32 pad)
 {
 	struct isp4sd_sensor_info *sensor_info = &isp_subdev->sensor_info;
 	struct isp4sd_output_info *output_info = &sensor_info->output_info;
 	struct isp4_interface *ispif = &isp_subdev->ispif;
 	struct device *dev = isp_subdev->dev;
 
-	guard(mutex)(&isp_subdev->ops_mutex);
+	lockdep_assert_held(&isp_subdev->ops_mutex);
 	dev_dbg(dev, "status %i\n", output_info->start_status);
 
 	if (output_info->start_status == ISP4SD_START_STATUS_STARTED) {
@@ -786,6 +786,13 @@ static int isp4sd_stop_stream(struct isp4_subdev *isp_subdev,
 	}
 
 	isp4sd_uninit_stream(isp_subdev, state, pad);
+}
+
+static int isp4sd_stop_stream(struct isp4_subdev *isp_subdev,
+			      struct v4l2_subdev_state *state, u32 pad)
+{
+	guard(mutex)(&isp_subdev->ops_mutex);
+	__isp4sd_stop_stream(isp_subdev, state, pad);
 
 	/*
 	 * Return success to ensure the stop process proceeds,
@@ -836,7 +843,7 @@ static int isp4sd_start_stream(struct isp4_subdev *isp_subdev,
 	return 0;
 
 err_stop_stream:
-	isp4sd_stop_stream(isp_subdev, state, pad);
+	__isp4sd_stop_stream(isp_subdev, state, pad);
 	return ret;
 }
 

-- 
2.56.1

