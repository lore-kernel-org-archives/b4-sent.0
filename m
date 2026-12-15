From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 15 Dec 2026 16:11:30 -0600
Subject: [PATCH] media: i2c: ov2659: Fix runtime PM leak when setting test
 pattern
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-kbug-l3379-v1-1-70fabd3f0a53@gmail.com>
X-B4-Tracking: v=1; b=H4sIABG7IWsC/yXMQQ5AMBBA0avIrDUxlRKuIhZag0GQVkUi7q5Yv
 sX/FziyTA7K6AJLBztelwCMIzBDs/QkuA0GmcgMJSoxad+LOU3zQmRGSZVjgYnWEILNUsfnN6v
 q387rkcz+HuC+H7Lpx+VuAAAA
X-Change-ID: 20261215-kbug-l3379-6c52571910bb
To: "Lad, Prabhakar" <prabhakar.csengg@gmail.com>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>
Cc: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Benoit Parrot <bparrot@ti.com>, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797372689; l=2078;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=zGSOkyJUKDvDf8+DF/upE52KhW0cNGYEpIY8C75sh7Q=;
 b=60dqpOVdKy5LsldJw++7nbo5QtwP7LtUM7PNQOk4NGSiFFq0bVanLqXQgr46DPbtyetNC+DRS
 bkZtmD7Of5yBp+6KVWyNzXnjM0PhrrDT1zoR39RZ+AJSTnXJtb6lBit
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ov2659_s_ctrl() takes a runtime PM reference with
pm_runtime_get_if_in_use(), but the V4L2_CID_TEST_PATTERN case returns
directly and skips the pm_runtime_put(). Each test pattern change while
streaming leaks a usage count, so the sensor is never runtime suspended
after streaming stops. Release the reference on all paths, and only
when it was acquired.

Found by a static analysis tool.

Fixes: 2b4a07a0dd33 ("media: i2c: ov2659: Add powerdown/reset gpio handling")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/media/i2c/ov2659.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/media/i2c/ov2659.c | 12 ++++++++----
 1 file changed, 8 insertions(+), 4 deletions(-)

diff --git a/drivers/media/i2c/ov2659.c b/drivers/media/i2c/ov2659.c
index 5bc30e7b8325..275dd5d76683 100644
--- a/drivers/media/i2c/ov2659.c
+++ b/drivers/media/i2c/ov2659.c
@@ -1231,18 +1231,22 @@ static int ov2659_s_ctrl(struct v4l2_ctrl *ctrl)
 	struct ov2659 *ov2659 =
 			container_of(ctrl->handler, struct ov2659, ctrls);
 	struct i2c_client *client = ov2659->client;
+	int pm_ret, ret = 0;
 
 	/* V4L2 controls values will be applied only when power is already up */
-	if (!pm_runtime_get_if_in_use(&client->dev))
+	pm_ret = pm_runtime_get_if_in_use(&client->dev);
+	if (!pm_ret)
 		return 0;
 
 	switch (ctrl->id) {
 	case V4L2_CID_TEST_PATTERN:
-		return ov2659_set_test_pattern(ov2659, ctrl->val);
+		ret = ov2659_set_test_pattern(ov2659, ctrl->val);
+		break;
 	}
 
-	pm_runtime_put(&client->dev);
-	return 0;
+	if (pm_ret > 0)
+		pm_runtime_put(&client->dev);
+	return ret;
 }
 
 static const struct v4l2_ctrl_ops ov2659_ctrl_ops = {

---
base-commit: fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa
change-id: 20261215-kbug-l3379-6c52571910bb

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

