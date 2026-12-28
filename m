From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Mon, 28 Dec 2026 15:22:52 +0100
Subject: [PATCH 4/4] rpmsg: qcom_smd: Receive packets larger than the fifo
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-smd-rx-fixes-send-v1-4-fe09cb9bc14d@atlr-engineering.com>
References: <20261228-smd-rx-fixes-send-v1-0-fe09cb9bc14d@atlr-engineering.com>
In-Reply-To: <20261228-smd-rx-fixes-send-v1-0-fe09cb9bc14d@atlr-engineering.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Stephan Gerhold <stephan@gerhold.net>, 
 Olivier Pinard <olivierpinard92@gmail.com>, 
 linux-remoteproc@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798467768; l=4080;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=ltVJJA9dS5TpFHcGURkDhPN1OPHSIc4taSbBrQgGPco=;
 b=lq5t0nsQihS0SCVrSxVdyu54FWcoR5TcssXXHe3V+pu3gPptD9Ozjr91DMw9ZKNK75It3n1Ea
 WINpA/hdnf0B2rr/XSMYisfzuUEPqBfgKPI7KrocEFpthN8vfSBLXwL
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver only reads a packet once all of it is in the fifo, so a larger
one blocks the channel.

The modem of the Fairphone 2 sends GPS satellite lists of up to 1197
bytes on DATA5_CNTL, which has a 1024 byte fifo. /dev/wwan0qmi0 is then
dead until it is reopened.

Read such a packet in pieces. Without memory for it, read and drop it, so
that the next ones still arrive.

Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
 drivers/rpmsg/qcom_smd.c | 60 ++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 60 insertions(+)

diff --git a/drivers/rpmsg/qcom_smd.c b/drivers/rpmsg/qcom_smd.c
index 08c889321b23..7f4c0d547aa7 100644
--- a/drivers/rpmsg/qcom_smd.c
+++ b/drivers/rpmsg/qcom_smd.c
@@ -193,6 +193,8 @@ struct qcom_smd_endpoint {
  * @cb:			callback function registered for this channel
  * @recv_lock:		guard for rx info modifications and cb pointer
  * @pkt_size:		size of the currently handled packet
+ * @pkt_buf:		buffer for collecting a large packet
+ * @pkt_received:	number of bytes of a large packet collected so far
  * @drvdata:		driver private data
  * @list:		lite entry for @channels in qcom_smd_edge
  */
@@ -222,6 +224,8 @@ struct qcom_smd_channel {
 	spinlock_t recv_lock;
 
 	unsigned int pkt_size;
+	void *pkt_buf;
+	unsigned int pkt_received;
 
 	void *drvdata;
 
@@ -405,6 +409,7 @@ static void qcom_smd_channel_reset(struct qcom_smd_channel *channel)
 
 	channel->state = SMD_CHANNEL_CLOSED;
 	channel->pkt_size = 0;
+	channel->pkt_received = 0;
 }
 
 /*
@@ -574,6 +579,55 @@ static int qcom_smd_channel_recv_single(struct qcom_smd_channel *channel)
 	return 0;
 }
 
+/* The remote can keep the last word of the fifo free, so more never fits */
+static bool qcom_smd_channel_pkt_is_large(struct qcom_smd_channel *channel)
+{
+	return channel->pkt_size > channel->fifo_size - sizeof(u32);
+}
+
+/*
+ * Collect the available part of a large packet, deliver it once complete
+ */
+static int qcom_smd_channel_recv_large(struct qcom_smd_channel *channel,
+				       unsigned int avail)
+{
+	struct rpmsg_endpoint *ept = &channel->qsept->ept;
+	unsigned int len = min(avail, channel->pkt_size - channel->pkt_received);
+	int ret;
+
+	if (len && !channel->pkt_received) {
+		channel->pkt_buf = kmalloc(channel->pkt_size, GFP_ATOMIC | __GFP_NOWARN);
+		if (!channel->pkt_buf)
+			dev_err_ratelimited(&channel->edge->dev,
+					    "%s: dropping packet of %u bytes\n",
+					    channel->name, channel->pkt_size);
+	}
+
+	/* Without a buffer still read the packet, or the channel stalls */
+	if (channel->pkt_buf)
+		qcom_smd_channel_peek(channel, channel->pkt_buf + channel->pkt_received, len);
+	if (len)
+		qcom_smd_channel_advance(channel, len);
+	channel->pkt_received += len;
+
+	if (channel->pkt_received < channel->pkt_size)
+		return -EAGAIN;
+
+	if (channel->pkt_buf) {
+		ret = ept->cb(ept->rpdev, channel->pkt_buf, channel->pkt_size,
+			      ept->priv, RPMSG_ADDR_ANY);
+		if (ret < 0)
+			return ret;
+	}
+
+	kfree(channel->pkt_buf);
+	channel->pkt_buf = NULL;
+	channel->pkt_received = 0;
+	channel->pkt_size = 0;
+
+	return 0;
+}
+
 /*
  * Per channel interrupt handling
  */
@@ -618,6 +672,10 @@ static bool qcom_smd_channel_intr(struct qcom_smd_channel *channel)
 			qcom_smd_channel_peek(channel, &pktlen, sizeof(pktlen));
 			qcom_smd_channel_advance(channel, SMD_PACKET_HEADER_LEN);
 			channel->pkt_size = le32_to_cpu(pktlen);
+		} else if (qcom_smd_channel_pkt_is_large(channel)) {
+			ret = qcom_smd_channel_recv_large(channel, avail);
+			if (ret)
+				break;
 		} else if (channel->pkt_size && avail >= channel->pkt_size) {
 			ret = qcom_smd_channel_recv_single(channel);
 			if (ret)
@@ -826,6 +884,8 @@ static void qcom_smd_channel_close(struct qcom_smd_channel *channel)
 
 	kfree(channel->bounce_buffer);
 	channel->bounce_buffer = NULL;
+	kfree(channel->pkt_buf);
+	channel->pkt_buf = NULL;
 	spin_unlock_irqrestore(&channel->recv_lock, flags);
 }
 

-- 
2.43.0

