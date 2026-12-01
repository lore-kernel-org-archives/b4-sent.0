From: Birk Skyum <birk.skyum@pm.me>
Date: Tue, 01 Dec 2026 18:22:17 +0100
Subject: [PATCH v2 2/2] i2c: qcom-cci: Retry a timed-out first message
 after resetting
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-i2c-qcom-cci-recovery-v2-2-48042f71b624@pm.me>
References: <20261201-i2c-qcom-cci-recovery-v2-0-48042f71b624@pm.me>
In-Reply-To: <20261201-i2c-qcom-cci-recovery-v2-0-48042f71b624@pm.me>
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Robert Foss <rfoss@kernel.org>, Andi Shyti <andi.shyti@kernel.org>
Cc: Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Jishnu Prakash <jishnu.prakash@oss.qualcomm.com>, 
 Saikiran <bjsaikiran@gmail.com>, linux-i2c@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Birk Skyum <birk.skyum@pm.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796145735; l=3070;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=AGguM7/vXD1EIGrfhlNVYxPh0c0fB54IEl0nPFBbxds=;
 b=7fXTZqBYgYHqDHKbR0+QKuP9VXJM1lSdu/NXO3mO4ierQZsfSQzmT9hYAZtc6uu6/yfrjNShg
 w5uuwx8PW0+CQWuOs0XcBtQTsIzbrU/E5sShEqmtFSw1NsHBl6Sz331
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With the 1 s runtime autosuspend delay, the CCI controller stays clocked
across any target power cycle shorter than a second, so
cci_resume_runtime() does not run in between and the first transfer
after the target powers back on stalls until cci_run_queue() times out
after 100 ms and resets the controller.

Return -EIO from cci_run_queue() if the recovery cci_reset() itself
fails, and retry the first message of an i2c_transfer() once in
cci_xfer() when it returns -ETIMEDOUT. Restricting the retry to the
first message avoids re-running a partial multi-message transaction
after a controller reset while recovering cleanly from the stuck-master
stall without altering autosuspend timing.

On the Lenovo Yoga Slim 7x (X1E80100) running Linux 7.3 with SCL
stretching enabled and the 1 s autosuspend delay unchanged, restarting
the OV02C10 camera with v4l2-ctl across 120 cycles (20 cycles each
after 0.05, 0.1, 0.2, 0.5, 1, and 2 s pauses) succeeded in 120 of 120
runs (91 hit the initial stall and every retry went through).

Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
 drivers/i2c/busses/i2c-qcom-cci.c | 28 +++++++++++++++++++---------
 1 file changed, 19 insertions(+), 9 deletions(-)

diff --git a/drivers/i2c/busses/i2c-qcom-cci.c b/drivers/i2c/busses/i2c-qcom-cci.c
index fff817408..d308798d2 100644
--- a/drivers/i2c/busses/i2c-qcom-cci.c
+++ b/drivers/i2c/busses/i2c-qcom-cci.c
@@ -403,7 +403,8 @@ static int cci_run_queue(struct cci *cci, u8 master, u8 queue)
 					 CCI_TIMEOUT)) {
 		dev_err(cci->dev, "master %d queue %d timeout\n",
 			master, queue);
-		cci_reset(cci);
+		if (cci_reset(cci))
+			return -EIO;
 		return -ETIMEDOUT;
 	}
 
@@ -518,6 +519,15 @@ static int cci_i2c_write(struct cci *cci, u16 master,
 	return cci_run_queue(cci, master, queue);
 }
 
+static int cci_xfer_msg(struct cci *cci, u16 master, struct i2c_msg *msg)
+{
+	if (msg->flags & I2C_M_RD)
+		return cci_i2c_read(cci, master, msg->addr, msg->buf,
+				    msg->len);
+
+	return cci_i2c_write(cci, master, msg->addr, msg->buf, msg->len);
+}
+
 static int cci_xfer(struct i2c_adapter *adap, struct i2c_msg msgs[], int num)
 {
 	struct cci_master *cci_master = i2c_get_adapdata(adap);
@@ -529,14 +539,14 @@ static int cci_xfer(struct i2c_adapter *adap, struct i2c_msg msgs[], int num)
 		goto err;
 
 	for (i = 0; i < num; i++) {
-		if (msgs[i].flags & I2C_M_RD)
-			ret = cci_i2c_read(cci, cci_master->master,
-					   msgs[i].addr, msgs[i].buf,
-					   msgs[i].len);
-		else
-			ret = cci_i2c_write(cci, cci_master->master,
-					    msgs[i].addr, msgs[i].buf,
-					    msgs[i].len);
+		ret = cci_xfer_msg(cci, cci_master->master, &msgs[i]);
+		/*
+		 * A master can stall on the first transfer after a target was
+		 * powered down while CCI stayed clocked. cci_run_queue() has
+		 * already reset the controller on -ETIMEDOUT, so retry once.
+		 */
+		if (ret == -ETIMEDOUT && i == 0)
+			ret = cci_xfer_msg(cci, cci_master->master, &msgs[i]);
 
 		if (ret < 0)
 			break;

-- 
2.56.0

