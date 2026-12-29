From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, linux-media@vger.kernel.org
Cc: linux-kernel@vger.kernel.org, Jialin Yang <zeshimengxin71453@gmail.com>, 
 stable@vger.kernel.org
Subject: [PATCH] media: i2c: dw9768: guard set_ctrl() with
 pm_runtime_get_if_in_use()
Date: Wed, 30 Dec 2026 00:22:51 +0800
Message-Id: <20261229-dw9768-pm-set-ctrl-v1-0-f53e7ef63983@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798561371; l=1511;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=m0yQjWL5vZUTzvcuFAOBddwjmfDk6xmIEPjUWluDc/w=;
 b=nlmcGeFklc0g0ZTuoQZBtPDgFSdew34SSD1TnwBV8mMsDr3dETUSCx9zA+BkECdfTfrWCfyeF
 SIZL9QGXD8RCYDxkWlefGvyONhjo+QS1nxzNNL8pI/G3WmUmTpT+X2B
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dw9768_set_ctrl() writes the VCM DAC register unconditionally whenever
V4L2_CID_FOCUS_ABSOLUTE is updated. If userspace sets the control while
the subdev is runtime-suspended, the driver issues an I2C write to an
unpowered actuator, returning an error.

Guard dw9768_set_dac() with pm_runtime_get_if_in_use() and release the
reference with pm_runtime_put() afterwards, matching the standard V4L2
sensor/actuator runtime PM pattern. The cached control value is still
applied later by dw9768_init() on resume.

Fixes: 859891228e56 ("media: i2c: dw9768: Add DW9768 VCM driver")
Cc: stable@vger.kernel.org
Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>
---
 drivers/media/i2c/dw9768.c | 18 +++++++++++++-----
 1 file changed, 13 insertions(+), 5 deletions(-)

diff --git a/drivers/media/i2c/dw9768.c b/drivers/media/i2c/dw9768.c
--- a/drivers/media/i2c/dw9768.c
+++ b/drivers/media/i2c/dw9768.c
@@ -356,11 +356,19 @@
 {
 	struct dw9768 *dw9768 = container_of(ctrl->handler,
 					     struct dw9768, ctrls);
-
-	if (ctrl->id == V4L2_CID_FOCUS_ABSOLUTE)
-		return dw9768_set_dac(dw9768, ctrl->val);
-
-	return 0;
+	struct i2c_client *client = v4l2_get_subdevdata(&dw9768->sd);
+	int ret;
+
+	if (ctrl->id != V4L2_CID_FOCUS_ABSOLUTE)
+		return 0;
+
+	if (!pm_runtime_get_if_in_use(&client->dev))
+		return 0;
+
+	ret = dw9768_set_dac(dw9768, ctrl->val);
+	pm_runtime_put(&client->dev);
+
+	return ret;
 }
 
 static const struct v4l2_ctrl_ops dw9768_ctrl_ops = {

