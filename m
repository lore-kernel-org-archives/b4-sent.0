From: Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
Date: Sun, 06 Dec 2026 19:39:45 +0000
Subject: [PATCH RESEND 1/2] media: mn88472: ignore PER readings with no
 packets counted
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-mn88472-stats-v1-1-e780bef4eaec@yahoo.co.uk>
References: <20261206-mn88472-stats-v1-0-e780bef4eaec@yahoo.co.uk>
In-Reply-To: <20261206-mn88472-stats-v1-0-e780bef4eaec@yahoo.co.uk>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, 
 Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796586004; l=2275;
 i=zackary12389@yahoo.co.uk; s=20261206; h=from:subject:message-id;
 bh=A+8eoQXCf7IdU8L2HPIrG8nC0CuPGodT2lnS0F9KcqI=;
 b=rX0bWw3UzjK1cEpcGhpSG84TKQvlvLIrV4BjPugoAjVcbunnf2ky3D7gQEX6IkFwBVc8aW/Wp
 9R079LN38/LCEsRPInjLMiBoKkgVOcC2RIQVS9EHGiciT4xvWbfqzit
X-Developer-Key: i=zackary12389@yahoo.co.uk; a=ed25519;
 pk=yRSeMhBHcIKS4OJ9N5oEFPFHnV/c552TaZ1tgN95lzw=
X-Endpoint-Received: by B4 Relay for zackary12389@yahoo.co.uk/20261206 with auth_id=1768
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the demodulator has sync but has not measured any packets, the PER
registers 0xe1-0xe4 read back ff ff 00 00: 0xffff errored packets out of
a count of 0. mn88472_read_status() adds both halves to the DVBv5
counters on every poll, so block_error grows by 65535 per poll while
block_count stays put.

Seen on an Xbox One Digital TV Tuner (MN88472 + TDA18250) locked to a
weak DVB-T2 mux that delivered no transport stream packets:
DTV_STAT_ERROR_BLOCK_COUNT rose by 131070 in 4 s with
DTV_STAT_TOTAL_BLOCK_COUNT unchanged. On locked muxes that do deliver
packets the registers hold a 512-packet window (count 0x0200), and the
error half matched the transport error indicator count measured on the
TS.

Only update the counters when the packet count is non-zero.

The register readings were captured from the I2C bus, and this patch
was drafted with an AI coding assistant (Claude Code).

Fixes: 0fc66c1949f9 ("[media] mn88472: implement PER statistics")
Signed-off-by: Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
---
 drivers/media/dvb-frontends/mn88472.c | 14 ++++++++++----
 1 file changed, 10 insertions(+), 4 deletions(-)

diff --git a/drivers/media/dvb-frontends/mn88472.c b/drivers/media/dvb-frontends/mn88472.c
index 42b78b9ab..5f6d9a72c 100644
--- a/drivers/media/dvb-frontends/mn88472.c
+++ b/drivers/media/dvb-frontends/mn88472.c
@@ -181,10 +181,16 @@ static int mn88472_read_status(struct dvb_frontend *fe, enum fe_status *status)
 		dev_dbg(&client->dev, "block_error=%u block_count=%u\n",
 			utmp1, utmp2);
 
-		c->block_error.stat[0].scale = FE_SCALE_COUNTER;
-		c->block_error.stat[0].uvalue += utmp1;
-		c->block_count.stat[0].scale = FE_SCALE_COUNTER;
-		c->block_count.stat[0].uvalue += utmp2;
+		/*
+		 * With no packets in the window the chip reports 0xffff errors
+		 * out of 0 packets. Skip that rather than count it as errors.
+		 */
+		if (utmp2) {
+			c->block_error.stat[0].scale = FE_SCALE_COUNTER;
+			c->block_error.stat[0].uvalue += utmp1;
+			c->block_count.stat[0].scale = FE_SCALE_COUNTER;
+			c->block_count.stat[0].uvalue += utmp2;
+		}
 	} else {
 		c->block_error.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
 		c->block_count.stat[0].scale = FE_SCALE_NOT_AVAILABLE;

-- 
2.43.0

