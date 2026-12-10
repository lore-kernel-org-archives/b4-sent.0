From: Daniel Scheller <d.scheller@gmx.net>
Date: Thu, 10 Dec 2026 12:23:25 +0100
Subject: [PATCH 4/6] media: dvb-frontends: mxl5xx: Improve SNR and signal
 strength reporting
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mxl5xx-improvements-v1-4-c4443f31b5ef@gmx.net>
References: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
In-Reply-To: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Daniel Scheller <d.scheller@gmx.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796901815; l=1470;
 i=d.scheller@gmx.net; s=20261129; h=from:subject:message-id;
 bh=UZkBQzZCjlXc4PArHLAP6GjYejqW8NclbRkES4VhLdw=;
 b=oXESfsHcWmTCgJY916XveIENFfqg7MdzX6l6pLybisFPw2G2WgKkLINYQA75aTRFt3TjPfBrV
 RRRzyjfMGPCCTUFH7gQ2boXgt6vPwmYBrfUidAT9SroZlQD5cJMlJ18
X-Developer-Key: i=d.scheller@gmx.net; a=ed25519;
 pk=2LcH+xQ4VWOYJQT3ZdSU/QHVsQ0fbgmqrzjNQvHryDw=
X-Endpoint-Received: by B4 Relay for d.scheller@gmx.net/20261129 with auth_id=1685
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The retrieved register values may contain bits outside the valid 16-bit
range. Mask off those bits before interpreting the values as signed 16-bit
integers.

Cast the resulting values to s64 before scaling them by 10 to match the
type of the DVB frontend statistics values.

This aligns the reporting with the out-of-tree driver.

Fixes: 3c4e04153f9a ("media: dvb-frontends: MaxLinear MxL5xx DVB-S/S2 tuner-demodulator driver")
Signed-off-by: Daniel Scheller <d.scheller@gmx.net>
---
 drivers/media/dvb-frontends/mxl5xx.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/media/dvb-frontends/mxl5xx.c b/drivers/media/dvb-frontends/mxl5xx.c
index 9ec57cc3329f..6d7e611a56fa 100644
--- a/drivers/media/dvb-frontends/mxl5xx.c
+++ b/drivers/media/dvb-frontends/mxl5xx.c
@@ -525,7 +525,7 @@ static int read_snr(struct dvb_frontend *fe)
 	mutex_unlock(&state->base->status_lock);
 
 	p->cnr.stat[0].scale = FE_SCALE_DECIBEL;
-	p->cnr.stat[0].svalue = (s16)reg_data * 10;
+	p->cnr.stat[0].svalue = (s64)(s16)(reg_data & 0xffff) * 10;
 
 	return stat;
 }
@@ -583,7 +583,7 @@ static int read_signal_strength(struct dvb_frontend *fe)
 	mutex_unlock(&state->base->status_lock);
 
 	p->strength.stat[0].scale = FE_SCALE_DECIBEL;
-	p->strength.stat[0].svalue = (s16) reg_data * 10; /* fix scale */
+	p->strength.stat[0].svalue = (s64)(s16)(reg_data & 0xffff) * 10; /* fix scale */
 
 	return stat;
 }

-- 
2.56.1

