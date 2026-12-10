From: Daniel Scheller <d.scheller@gmx.net>
Date: Thu, 10 Dec 2026 12:23:26 +0100
Subject: [PATCH 5/6] media: dvb-frontends: mxl5xx: Report FW state only on
 FW failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mxl5xx-improvements-v1-5-c4443f31b5ef@gmx.net>
References: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
In-Reply-To: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Daniel Scheller <d.scheller@gmx.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796901815; l=1260;
 i=d.scheller@gmx.net; s=20261129; h=from:subject:message-id;
 bh=VzE0uYVBDLmdcrIvIocQlks6BSZCVxGmcT35HT7w06E=;
 b=xNXR/vYKIB0XAaqdvZ1xPgP6/lP5AG/Q/lESaJ/Gjmz4NClPWfRpuMONO+oP2Tm/Yrv3Ij/P7
 qaKAt6e7/XMAMn+TTY7VjqeLLkWwoTXmZkFaR8m+HQBI6wtL3w414Yl
X-Developer-Key: i=d.scheller@gmx.net; a=ed25519;
 pk=2LcH+xQ4VWOYJQT3ZdSU/QHVsQ0fbgmqrzjNQvHryDw=
X-Endpoint-Received: by B4 Relay for d.scheller@gmx.net/20261129 with auth_id=1685
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Remove the informational message printed when the Hydra firmware is running
successfully. Instead, log a warning when the firmware check indicates that
the firmware is not running.

Fixes: 3c4e04153f9a ("media: dvb-frontends: MaxLinear MxL5xx DVB-S/S2 tuner-demodulator driver")
Signed-off-by: Daniel Scheller <d.scheller@gmx.net>
---
 drivers/media/dvb-frontends/mxl5xx.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/drivers/media/dvb-frontends/mxl5xx.c b/drivers/media/dvb-frontends/mxl5xx.c
index 6d7e611a56fa..95fac6f9b644 100644
--- a/drivers/media/dvb-frontends/mxl5xx.c
+++ b/drivers/media/dvb-frontends/mxl5xx.c
@@ -325,8 +325,11 @@ static int firmware_is_alive(struct mxl *state)
 	msleep(20);
 	if (read_register(state, HYDRA_HEAR_BEAT, &hb1))
 		return 0;
-	if (hb1 == hb0)
+	if (hb1 == hb0) {
+		dev_warn(state->i2cdev, "Hydra FW not running!\n");
 		return 0;
+	}
+
 	return 1;
 }
 
@@ -1012,8 +1015,6 @@ static int firmware_download(struct mxl *state, u8 *mbin, u32 mbin_len)
 	if (!firmware_is_alive(state))
 		return -1;
 
-	dev_info(state->i2cdev, "Hydra FW alive. Hail!\n");
-
 	/* sometimes register values are wrong shortly
 	 * after first heart beats
 	 */

-- 
2.56.1

