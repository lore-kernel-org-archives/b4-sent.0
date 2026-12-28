From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Mon, 28 Dec 2026 15:22:50 +0100
Subject: [PATCH 2/4] rpmsg: qcom_smd: Set fTAIL in our half of the channel
 info
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-smd-rx-fixes-send-v1-2-fe09cb9bc14d@atlr-engineering.com>
References: <20261228-smd-rx-fixes-send-v1-0-fe09cb9bc14d@atlr-engineering.com>
In-Reply-To: <20261228-smd-rx-fixes-send-v1-0-fe09cb9bc14d@atlr-engineering.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Stephan Gerhold <stephan@gerhold.net>, 
 Olivier Pinard <olivierpinard92@gmail.com>, 
 linux-remoteproc@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798467768; l=2349;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=eFtxGWJKHh0AKDvuLgaCC6VoajOMPiXEk8IoB+BnNjQ=;
 b=Ln3+sbxcOLylhl42uggrcwx5qYs/IbbD4W2wUfBY9N6ZtApBYPaI1ZfHRSgBLg6tihE4Fk9yY
 X0PR3vyxPCbB1NdvIa5anpfBp4gBthzzGEEMYTUDZdsxBIV3TaZyFlO
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The modem waits for fTAIL when the fifo is full. We set it in the modem's
half of the channel info instead of ours, so the modem never sees it.

On a Fairphone 2, a few 1003 byte packets in a row on DATA5_CNTL (1024
byte fifo) are enough to block /dev/wwan0qmi0 until it is reopened.

Set fTAIL in our half after reading, and clear the modem's when its
interrupt arrives. Clearing ours is up to the modem, so stop doing that
in __qcom_smd_send().

Fixes: 53e2822e56c7 ("rpmsg: Introduce Qualcomm SMD backend")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
 drivers/rpmsg/qcom_smd.c | 12 +++++++-----
 1 file changed, 7 insertions(+), 5 deletions(-)

diff --git a/drivers/rpmsg/qcom_smd.c b/drivers/rpmsg/qcom_smd.c
index 1ff6be2b34e3..e86a15e7a51c 100644
--- a/drivers/rpmsg/qcom_smd.c
+++ b/drivers/rpmsg/qcom_smd.c
@@ -534,6 +534,10 @@ static void qcom_smd_channel_advance(struct qcom_smd_channel *channel,
 	tail += count;
 	tail &= (channel->fifo_size - 1);
 	SET_RX_CHANNEL_INFO(channel, tail, tail);
+
+	/* The remote must see the new tail once it sees fTAIL */
+	wmb();
+	SET_TX_CHANNEL_FLAG(channel, fTAIL, 1);
 }
 
 /*
@@ -592,6 +596,9 @@ static bool qcom_smd_channel_intr(struct qcom_smd_channel *channel)
 	/* Indicate that we have seen any state change */
 	SET_RX_CHANNEL_FLAG(channel, fSTATE, 0);
 
+	/* Indicate that we have seen the remote consuming data */
+	SET_RX_CHANNEL_FLAG(channel, fTAIL, 0);
+
 	/* Signal waiting qcom_smd_send() about the interrupt */
 	if (!GET_TX_CHANNEL_FLAG(channel, fBLOCKREADINTR))
 		wake_up_interruptible_all(&channel->fblockread_event);
@@ -620,9 +627,6 @@ static bool qcom_smd_channel_intr(struct qcom_smd_channel *channel)
 		}
 	}
 
-	/* Indicate that we have seen and updated tail */
-	SET_RX_CHANNEL_FLAG(channel, fTAIL, 1);
-
 	/* Signal the remote that we've consumed the data (if requested) */
 	if (!GET_RX_CHANNEL_FLAG(channel, fBLOCKREADINTR)) {
 		/* Ensure ordering of channel info updates */
@@ -791,8 +795,6 @@ static int __qcom_smd_send(struct qcom_smd_channel *channel, const void *data,
 		goto out_unlock;
 	}
 
-	SET_TX_CHANNEL_FLAG(channel, fTAIL, 0);
-
 	qcom_smd_write_fifo(channel, hdr, sizeof(hdr));
 	qcom_smd_write_fifo(channel, data, len);
 

-- 
2.43.0

