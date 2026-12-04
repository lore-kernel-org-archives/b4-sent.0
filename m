From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 03 Dec 2026 22:28:19 -0300
Subject: [PATCH] slimbus: qcom-ngd-ctrl: Restore the interrupt and RX queue
 setup on resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-slim-ngd-resume-irq-v1-1-05a85b6da1fd@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSwqEQAxF0a1Ixh2wShFxK40DPymNaLWdqAji3
 i11eHi8e4CSMCkU0QFCGyv/fID5RND0le8IuQ0GG9vM2DhBHXlC37UopOsUZvljYh25LK2rNDc
 QnrOQ4/2pfsvXutYDNcudgvO8AN8UM6p3AAAA
X-Change-ID: 20261203-slim-ngd-resume-irq-32fef64ba481
To: Srinivas Kandagatla <srini@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-sound@vger.kernel.org, 
 Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796347699; l=2114;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=7QX0Rblzm01AUo3o2MFaYAwX9qiOzV9i671LxWWpiDI=;
 b=rvT5f3jHwtnvwpKalZXZalk/HX5HDALhCiF4duxwXP35chzwc/TFIBLgfbYsaqSgYMxTYNVbG
 m+bJKsbh+gOCbkWmaoqM7F2pE6P3JKA1CnuKwdhpJu8YfFjpmbvtV0v
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the NGD resumes with its logical address retained, the driver only
sets the DMA and the message queues up again. On SDM630 the NGD's
interrupt enable and RX message queue configuration registers read zero
at that point, so no reply is received: after the first runtime suspend,
a message waiting for one times out.

Program both registers again when the interrupt enable register reads
zero, as is done when the logical address is lost.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
Tested on a Motorola Moto X4 (SDM630), whose board file is not in
mainline yet, on sdm660-mainline's kernel: with the patch switched off a
logical address query after the controller's first runtime suspend times
out waiting for its reply, five times of five, with it each is answered.

The vendor's driver does the same when the NGD kept its logical address
and its interrupt enable register reads zero:
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/drivers/slimbus/slim-msm-ngd.c#L1351-L1385
---
 drivers/slimbus/qcom-ngd-ctrl.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/drivers/slimbus/qcom-ngd-ctrl.c b/drivers/slimbus/qcom-ngd-ctrl.c
index a29e57303046..284a9e3cc2fb 100644
--- a/drivers/slimbus/qcom-ngd-ctrl.c
+++ b/drivers/slimbus/qcom-ngd-ctrl.c
@@ -1292,6 +1292,15 @@ static int qcom_slim_ngd_power_up(struct qcom_slim_ngd_ctrl *ctrl)
 			dev_info(ctrl->dev, "Subsys restart: ADSP active framer\n");
 			return 0;
 		}
+
+		/* The NGD can keep its logical address and lose these */
+		if (!readl_relaxed(ngd->base + NGD_INT_EN)) {
+			writel_relaxed(DEF_NGD_INT_MASK, ngd->base + NGD_INT_EN);
+			rx_msgq = readl_relaxed(ngd->base + NGD_RX_MSGQ_CFG);
+			writel_relaxed(rx_msgq | SLIM_RX_MSGQ_TIMEOUT_VAL,
+				       ngd->base + NGD_RX_MSGQ_CFG);
+		}
+
 		qcom_slim_ngd_setup(ctrl);
 		return 0;
 	}

---
base-commit: 799dd936553182df5770dde7f38d94c8337df75a
change-id: 20261203-slim-ngd-resume-irq-32fef64ba481

Best regards,
--  
Fabricio Akio <fabricioakio@gmail.com>

