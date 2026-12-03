From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Thu, 03 Dec 2026 11:57:01 +0100
Subject: [PATCH v2 2/2] soc: qcom: smsm: Don't log an error for hosts
 without a mailbox
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-smsm-null-mbox-v2-2-b4b6e224b127@atlr-engineering.com>
References: <20261203-smsm-null-mbox-v2-0-b4b6e224b127@atlr-engineering.com>
In-Reply-To: <20261203-smsm-null-mbox-v2-0-b4b6e224b127@atlr-engineering.com>
To: Jassi Brar <jassisinghbrar@gmail.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Luca Weiss <luca@lucaweiss.eu>
Cc: linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796295420; l=1476;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=dMQvAYGPe3c+sp28INvEQm88cBGejZbJz3Oo8QhUS98=;
 b=FaFHrVObPUaYz6foiAmHV7QsYETk282LUbY40pjlhDwex2n3hvrnAiLliJjz9yDFaiwiW/z40
 bKyLzsT48YtD22D246gWLrJ6KzEOWXlTvpG12l1NZCqsBPFbU3wmtmN
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

smsm_parse_mbox() calls mbox_request_channel() for every host, so the
mailbox core logs an error for each host that has no mailbox before smsm
falls back to qcom,ipc. On msm8974 SMEM reports 5 hosts while mboxes has
4 entries, the first a null placeholder for the local host, so every
boot prints twice:

  qcom-smsm smsm: mbox_request_channel: can't parse "mboxes" property

Use mbox_request_channel_optional() and fall back quietly when the entry
is null or missing.

Tested on a Fairphone 2 with next-20261127: both lines are gone, hosts
1-3 still get their mailbox channel, and the modem comes back after
forced restarts.

Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
 drivers/soc/qcom/smsm.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/soc/qcom/smsm.c b/drivers/soc/qcom/smsm.c
index f6b7266a5af0..9623146da8c7 100644
--- a/drivers/soc/qcom/smsm.c
+++ b/drivers/soc/qcom/smsm.c
@@ -370,10 +370,12 @@ static int smsm_parse_mbox(struct qcom_smsm *smsm, unsigned int host_id)
 	struct smsm_host *host = &smsm->hosts[host_id];
 	int ret = 0;
 
-	host->mbox_chan = mbox_request_channel(&smsm->mbox_client, host_id);
+	host->mbox_chan = mbox_request_channel_optional(&smsm->mbox_client, host_id);
 	if (IS_ERR(host->mbox_chan)) {
 		ret = PTR_ERR(host->mbox_chan);
 		host->mbox_chan = NULL;
+	} else if (!host->mbox_chan) {
+		ret = -ENOENT;
 	}
 
 	return ret;

-- 
2.43.0

