From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Mon, 28 Dec 2026 15:22:51 +0100
Subject: [PATCH 3/4] rpmsg: qcom_smd: Make the packet size unsigned
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-smd-rx-fixes-send-v1-3-fe09cb9bc14d@atlr-engineering.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798467768; l=845;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=03FU7ExtRSqh/jcBxXOG30sNv+KJnoE/Uy+A4MFK328=;
 b=UlrACKdnKGyyW8QNYKutrxmx/hYvK15OB9P2grpKnqaNjr9SA/sbi6UM9iVbYbTk0fg53QXO7
 fZHZJWVy3V8AknUN9gPw28uwg34g4JfZ/t6d/dqZbvQJAmo2CuUV4X3
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A size of 2 GiB or more in a packet header becomes negative and passes
the check that the whole packet has arrived. The driver then copies too
much data or gives the callback a negative length.

Seen on a Fairphone 2 by changing the size in a received header, never
with a real packet.

Fixes: 53e2822e56c7 ("rpmsg: Introduce Qualcomm SMD backend")
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
 drivers/rpmsg/qcom_smd.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/rpmsg/qcom_smd.c b/drivers/rpmsg/qcom_smd.c
index e86a15e7a51c..08c889321b23 100644
--- a/drivers/rpmsg/qcom_smd.c
+++ b/drivers/rpmsg/qcom_smd.c
@@ -221,7 +221,7 @@ struct qcom_smd_channel {
 
 	spinlock_t recv_lock;
 
-	int pkt_size;
+	unsigned int pkt_size;
 
 	void *drvdata;
 

-- 
2.43.0

