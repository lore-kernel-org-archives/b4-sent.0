From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Mon, 28 Dec 2026 15:22:49 +0100
Subject: [PATCH 1/4] rpmsg: qcom_smd: Close the channel under recv_lock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-smd-rx-fixes-send-v1-1-fe09cb9bc14d@atlr-engineering.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798467768; l=2466;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=X+WGn562LKw7qGX1TwnF6IApZaZDOOgSh5sDOdyA0pU=;
 b=hJm5t6g7xBRpypPsL/U90bWdyX8LQBW5jdZJoWMPWTlFRDRdXnGploxod848iV/B8snaAhpSl
 vGcVaWyLze9CO+PQUzOmWPBUUBoojb2buIfUEh76w10dmny3t1+EavK
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If data arrives while qcom_smd_channel_close() runs, the interrupt handler
can call a NULL callback or write to the freed bounce buffer. With a
200 ms delay added there, closing /dev/wwan0qmi0 on a Fairphone 2 gives:

  Unable to handle kernel NULL pointer dereference at virtual address 00000000 when write
  PC is at mmiocpy+0x54/0x334
  Kernel panic - not syncing: Fatal exception in interrupt

Hold recv_lock during the close, as the interrupt handler does.

Use the same function when an open times out, which leaked the bounce
buffer.

Fixes: 53e2822e56c7 ("rpmsg: Introduce Qualcomm SMD backend")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
 drivers/rpmsg/qcom_smd.c | 34 +++++++++++++++++++---------------
 1 file changed, 19 insertions(+), 15 deletions(-)

diff --git a/drivers/rpmsg/qcom_smd.c b/drivers/rpmsg/qcom_smd.c
index 78673fa26719..1ff6be2b34e3 100644
--- a/drivers/rpmsg/qcom_smd.c
+++ b/drivers/rpmsg/qcom_smd.c
@@ -809,6 +809,24 @@ static int __qcom_smd_send(struct qcom_smd_channel *channel, const void *data,
 	return ret;
 }
 
+/*
+ * Helper for closing and resetting a channel
+ */
+static void qcom_smd_channel_close(struct qcom_smd_channel *channel)
+{
+	unsigned long flags;
+
+	/* The interrupt handler must not see an open channel without callback */
+	spin_lock_irqsave(&channel->recv_lock, flags);
+	channel->qsept->ept.cb = NULL;
+	qcom_smd_channel_set_state(channel, SMD_CHANNEL_CLOSED);
+	qcom_smd_channel_reset(channel);
+
+	kfree(channel->bounce_buffer);
+	channel->bounce_buffer = NULL;
+	spin_unlock_irqrestore(&channel->recv_lock, flags);
+}
+
 /*
  * Helper for opening a channel
  */
@@ -850,24 +868,10 @@ static int qcom_smd_channel_open(struct qcom_smd_channel *channel,
 	return 0;
 
 out_close_timeout:
-	qcom_smd_channel_set_state(channel, SMD_CHANNEL_CLOSED);
+	qcom_smd_channel_close(channel);
 	return -ETIMEDOUT;
 }
 
-/*
- * Helper for closing and resetting a channel
- */
-static void qcom_smd_channel_close(struct qcom_smd_channel *channel)
-{
-	qcom_smd_channel_set_callback(channel, NULL);
-
-	kfree(channel->bounce_buffer);
-	channel->bounce_buffer = NULL;
-
-	qcom_smd_channel_set_state(channel, SMD_CHANNEL_CLOSED);
-	qcom_smd_channel_reset(channel);
-}
-
 static struct qcom_smd_channel *
 qcom_smd_find_channel(struct qcom_smd_edge *edge, const char *name)
 {

-- 
2.43.0

