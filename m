From: Birk Skyum <birk.skyum@pm.me>
Date: Tue, 01 Dec 2026 18:22:16 +0100
Subject: [PATCH v2 1/2] i2c: qcom-cci: Reset the controller when it resumes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-i2c-qcom-cci-recovery-v2-1-48042f71b624@pm.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796145735; l=2405;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=t2+mno+8oWfV1TZzy+vY4LMV8SLYrCJCcjL+6iWEt8A=;
 b=GTgkh5VmVHIVKBeXBjrSJzVseBEqDoiiBC95C7tVnH1p4JlCo99NUOtJBai+di9l0iUvtwUYa
 gpZB6/xNhNSBG7x5gyU4+OLi2T6dLa6GojqIc/YlzwBuDWDEa/WL//R
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A CCI master can stop starting transfers after a target on its bus was
powered down and up again while the controller kept its clocks running.
The next transfer's queue then stays on its first command, neither
CCI_IRQ_STATUS_0 nor the queue's report status changes, and
cci_run_queue() times out after 100 ms ("master 1 queue 0 timeout").
Only the controller reset in that error path, or the controller's power
domain collapsing while it is runtime suspended, brings it back.

On the Lenovo Yoga Slim 7x (X1E80100) the OV02C10 front camera is
powered down whenever it stops streaming, and the unpowered sensor
holds SCL and SDA low (both read low at the TLMM pins with internal
pull-ups enabled while the sensor is off, and both read high again once
it is powered back on). The queue registers at the timeout show the
stuck first command (CUR_CMD 0x08010339, a write of 03 01 08) with the
bus timing registers intact and no error or halt interrupt before it.

cci_resume_runtime() only programs the interrupt mask and bus timings
via cci_init(), so a controller that was runtime suspended without its
power domain collapsing keeps the stuck state. With the camera's
TITAN_TOP GDSC held on and the controller suspended between camera
starts, 3 of 40 starts failed this way; with a reset on resume, 0 of 40
failed.

Reset the controller unconditionally in cci_resume_runtime(), which also
re-runs cci_init(), and disable the clocks if the reset fails.

Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
 drivers/i2c/busses/i2c-qcom-cci.c | 12 +++++++++++-
 1 file changed, 11 insertions(+), 1 deletion(-)

diff --git a/drivers/i2c/busses/i2c-qcom-cci.c b/drivers/i2c/busses/i2c-qcom-cci.c
index 76a5dedf6..fff817408 100644
--- a/drivers/i2c/busses/i2c-qcom-cci.c
+++ b/drivers/i2c/busses/i2c-qcom-cci.c
@@ -651,7 +651,17 @@ static int __maybe_unused cci_resume_runtime(struct device *dev)
 	if (ret)
 		return ret;
 
-	return cci_init(cci);
+	/*
+	 * A master can stop starting transfers after a target was powered
+	 * down and up again while the controller ran, and keeps that state
+	 * over a runtime suspend unless the power domain collapsed. Reset
+	 * the controller unconditionally on resume.
+	 */
+	ret = cci_reset(cci);
+	if (ret)
+		cci_disable_clocks(cci);
+
+	return ret;
 }
 
 static const struct dev_pm_ops qcom_cci_pm = {

-- 
2.56.0

