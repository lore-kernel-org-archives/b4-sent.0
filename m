From: Mateo Amado Ares <mateoamadoares@gmail.com>
Date: Mon, 30 Nov 2026 23:24:30 +0100
Subject: [PATCH 2/2] media: amd: isp4: propagate the capture format to the
 subdev on stream start
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-isp4-start-stream-deadlock-v1-2-9bf5a6647ef9@gmail.com>
References: <20261130-isp4-start-stream-deadlock-v1-0-9bf5a6647ef9@gmail.com>
In-Reply-To: <20261130-isp4-start-stream-deadlock-v1-0-9bf5a6647ef9@gmail.com>
To: Bin Du <bin.du@amd.com>, Nirujogi Pratap <pratap.nirujogi@amd.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 linux-media@vger.kernel.org, stable@vger.kernel.org, 
 Mateo Amado Ares <mateoamadoares@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796077480; l=1976;
 i=mateoamadoares@gmail.com; s=20261130; h=from:subject:message-id;
 bh=nOhmu+Wf9mQuzJ/oW2Gs1l4WsyqO5wkGHsyPnCho7vg=;
 b=l2dkW/sXMo7bxdO6VbBXRdW8/Si9FTv4mnY1xdZ5HzmUqrWkyoQ7PLzMD3sgy7tH3UAAwkc2G
 qo5Z+W2qSM5Ca77vZa6aT7LvGCFEnSwLecpcsz8999K/YeV7A8XjsYf
X-Developer-Key: i=mateoamadoares@gmail.com; a=ed25519;
 pk=H39pWupQ8AzWlWDq2wp73pvcRDIYI/xM7zPT3ovEvos=
X-Endpoint-Received: by B4 Relay for mateoamadoares@gmail.com/20261130 with auth_id=1706
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The subdev pad format is only set from VIDIOC_S_FMT on the video node,
there is no init_state, and isp4sd_uninit_stream() clears it whenever a
stream stops. Any STREAMON not directly preceded by S_FMT, either the
first one with the default format or a STREAMOFF/STREAMON cycle on the
same file handle, therefore reaches isp4sd_setup_output() with a 0x0
format and fails:

  amd_isp_capture amd_isp_capture: fail to get out prop
  amd_isp_capture amd_isp_capture: fail to setup output

Both sequences are valid V4L2 usage. This failure is what triggered the
isp4sd_start_stream() error path deadlock during a browser video call.

Set the video node's current format on the subdev in
isp4vid_qops_start_streaming() before powering up, so the subdev always
streams with the format the video node reports.

Fixes: 2ccf48af2270 ("media: platform: amd: isp4 video node and buffers handling added")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Mateo Amado Ares <mateoamadoares@gmail.com>
---
 drivers/media/platform/amd/isp4/isp4_video.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/drivers/media/platform/amd/isp4/isp4_video.c b/drivers/media/platform/amd/isp4/isp4_video.c
index 856a2a0..85ee9d5 100644
--- a/drivers/media/platform/amd/isp4/isp4_video.c
+++ b/drivers/media/platform/amd/isp4/isp4_video.c
@@ -540,6 +540,16 @@ static int isp4vid_qops_start_streaming(struct vb2_queue *vq,
 
 	isp_vdev->sequence = 0;
 
+	/*
+	 * The subdev format is only set by VIDIOC_S_FMT and is cleared when a
+	 * stream stops, so propagate the current format on every start.
+	 */
+	ret = isp4vid_set_fmt_2_isp(isp_vdev->isp_sdev, &isp_vdev->format);
+	if (ret) {
+		dev_err(isp_vdev->dev, "fail to set isp format %d\n", ret);
+		goto release_buffers;
+	}
+
 	ret = isp4sd_pwron_and_init(isp_vdev->isp_sdev);
 	if (ret) {
 		dev_err(isp_vdev->dev, "power up isp fail %d\n", ret);

-- 
2.56.1

