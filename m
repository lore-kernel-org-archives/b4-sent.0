From: Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
Date: Sun, 06 Dec 2026 19:39:46 +0000
Subject: [PATCH RESEND 2/2] media: mn88472: implement DVB-T BER statistics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-mn88472-stats-v1-2-e780bef4eaec@yahoo.co.uk>
References: <20261206-mn88472-stats-v1-0-e780bef4eaec@yahoo.co.uk>
In-Reply-To: <20261206-mn88472-stats-v1-0-e780bef4eaec@yahoo.co.uk>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, 
 Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796586004; l=3197;
 i=zackary12389@yahoo.co.uk; s=20261206; h=from:subject:message-id;
 bh=pPi/sBYyERfPfsYU7mOgPf7hT4OwC+4uRLhHH6tElik=;
 b=R34xOiz5NUs3+M0TUuam6hTOcg2h4evho7wX+WDfl4kWK7FrMk8whwo2YfmAbvVQEsLKgbj/I
 ueSPsUg7uhtBJFGxp2VVT/FW6UaYdCDkBuxjbtlJSbguo2hmK1pAtyV
X-Developer-Key: i=zackary12389@yahoo.co.uk; a=ed25519;
 pk=yRSeMhBHcIKS4OJ9N5oEFPFHnV/c552TaZ1tgN95lzw=
X-Endpoint-Received: by B4 Relay for zackary12389@yahoo.co.uk/20261206 with auth_id=1768
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MN88472 has a DVB-T bit error counter after the Viterbi decoder at
bank 0 registers 0x9f-0xa3: a 24-bit error count followed by a 16-bit
measurement period in packets. It has the same layout as the MN88473
block at 0x92-0x96, which mn88473_read_status() already reports as
DVBv5 post_bit_error/post_bit_count. Report it the same way here,
scaling the period by 8 * 204 bits per packet as the MN88473 driver
does.

Benjamin Larsson identified these registers in 2014 in a patch for the
then-staging driver. It used the legacy DVBv3 read_ber() callback, and
the review asked for DVBv5 statistics instead. This is that version.

Measured on an Xbox One Digital TV Tuner (MN88472 + TDA18250) on three
UK DVB-T muxes (8K, 64-QAM, 2/3). The period reads 0x37b4 (14260
packets) whenever DVB-T is locked:

  mux       CNR       BER        errored packets (PER window)
  482 MHz   28.7 dB   0          0/512
  634 MHz   19.9 dB   ~7.5e-4    0/512
  658 MHz   17.2 dB   ~3.8e-2    ~490/512

Without DVB-T lock the block reads ff ff ff 00 00, so the counters are
only updated under lock and with a non-zero period. DVB-T2 and DVB-C are
left unreported: on DVB-T2 the block reads the same no-lock pattern, and
DVB-C could not be tested.

The register readings were captured from the I2C bus, and this patch
was drafted with an AI coding assistant (Claude Code).

Link: https://lore.kernel.org/linux-media/1418429925-16342-4-git-send-email-benjamin@southpole.se/
Signed-off-by: Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
---
 drivers/media/dvb-frontends/mn88472.c | 25 +++++++++++++++++++++++++
 1 file changed, 25 insertions(+)

diff --git a/drivers/media/dvb-frontends/mn88472.c b/drivers/media/dvb-frontends/mn88472.c
index 5f6d9a72c..9a180dceb 100644
--- a/drivers/media/dvb-frontends/mn88472.c
+++ b/drivers/media/dvb-frontends/mn88472.c
@@ -170,6 +170,29 @@ static int mn88472_read_status(struct dvb_frontend *fe, enum fe_status *status)
 		c->cnr.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
 	}
 
+	/* BER, DVB-T only */
+	if (*status & FE_HAS_LOCK && c->delivery_system == SYS_DVBT) {
+		ret = regmap_bulk_read(dev->regmap[0], 0x9f, buf, 5);
+		if (ret)
+			goto err;
+
+		utmp1 = buf[0] << 16 | buf[1] << 8 | buf[2] << 0;
+		utmp2 = buf[3] << 8 | buf[4] << 0;
+		utmp2 = utmp2 * 8 * 204;
+		dev_dbg(&client->dev, "post_bit_error=%u post_bit_count=%u\n",
+			utmp1, utmp2);
+
+		if (utmp2) {
+			c->post_bit_error.stat[0].scale = FE_SCALE_COUNTER;
+			c->post_bit_error.stat[0].uvalue += utmp1;
+			c->post_bit_count.stat[0].scale = FE_SCALE_COUNTER;
+			c->post_bit_count.stat[0].uvalue += utmp2;
+		}
+	} else {
+		c->post_bit_error.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
+		c->post_bit_count.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
+	}
+
 	/* PER */
 	if (*status & FE_HAS_SYNC) {
 		ret = regmap_bulk_read(dev->regmap[0], 0xe1, buf, 4);
@@ -670,6 +693,8 @@ static int mn88472_probe(struct i2c_client *client)
 	c = &dev->fe.dtv_property_cache;
 	c->strength.len = 1;
 	c->cnr.len = 1;
+	c->post_bit_error.len = 1;
+	c->post_bit_count.len = 1;
 	c->block_error.len = 1;
 	c->block_count.len = 1;
 

-- 
2.43.0

