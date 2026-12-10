From: Daniel Scheller <d.scheller@gmx.net>
Date: Thu, 10 Dec 2026 12:23:24 +0100
Subject: [PATCH 3/6] media: dvb-frontends: mxl5xx: Fix BER reporting
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mxl5xx-improvements-v1-3-c4443f31b5ef@gmx.net>
References: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
In-Reply-To: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Daniel Scheller <d.scheller@gmx.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796901815; l=4046;
 i=d.scheller@gmx.net; s=20261129; h=from:subject:message-id;
 bh=pobtcE6C8DAtoFnBHEtrRRKxvbz3hpS+NJrhTwbZS04=;
 b=0s4NAaOhO6COkloBzQH8Ic4e4nzYeAK1RooA684MA7gf7cCeR3pL1oh1krmuepKV12fovZG/Y
 QNrcRAyP413A6ZmG7GBfV2/MR9bk6XJPOMXdkkBj7ETHc6Ac/KY5V8A
X-Developer-Key: i=d.scheller@gmx.net; a=ed25519;
 pk=2LcH+xQ4VWOYJQT3ZdSU/QHVsQ0fbgmqrzjNQvHryDw=
X-Endpoint-Received: by B4 Relay for d.scheller@gmx.net/20261129 with auth_id=1685
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The BER statistics are reported incorrectly. Change the implementation to
follow the logic of the out-of-tree driver:

 * For DVB-S, report pre-bit errors and derive the pre-bit count from the
   number of received transport stream packets, using the correct
   registers.
 * For DVB-S2, report block errors and block count instead of
   using the post-bit error and count statistics.

SYS_DSS BER statistics are not supported, so remove that case and put a
note regarding that fact in the default case.

Fixes: 3c4e04153f9a ("media: dvb-frontends: MaxLinear MxL5xx DVB-S/S2 tuner-demodulator driver")
Signed-off-by: Daniel Scheller <d.scheller@gmx.net>
---
 drivers/media/dvb-frontends/mxl5xx.c | 51 +++++++++++-------------------------
 1 file changed, 16 insertions(+), 35 deletions(-)

diff --git a/drivers/media/dvb-frontends/mxl5xx.c b/drivers/media/dvb-frontends/mxl5xx.c
index b06435e854f0..9ec57cc3329f 100644
--- a/drivers/media/dvb-frontends/mxl5xx.c
+++ b/drivers/media/dvb-frontends/mxl5xx.c
@@ -343,10 +343,10 @@ static int init(struct dvb_frontend *fe)
 	p->pre_bit_error.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
 	p->pre_bit_count.len = 1;
 	p->pre_bit_count.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
-	p->post_bit_error.len = 1;
-	p->post_bit_error.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
-	p->post_bit_count.len = 1;
-	p->post_bit_count.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
+	p->block_error.len = 1;
+	p->block_error.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
+	p->block_count.len = 1;
+	p->block_count.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
 
 	return 0;
 }
@@ -539,50 +539,31 @@ static int read_ber(struct dvb_frontend *fe)
 	mutex_lock(&state->base->status_lock);
 	HYDRA_DEMOD_STATUS_LOCK(state, state->demod);
 	read_register_block(state,
-		(HYDRA_DMD_DVBS_1ST_CORR_RS_ERRORS_ADDR_OFFSET +
+		(HYDRA_DMD_DVBS2_CRC_ERRORS_ADDR_OFFSET +
 		 HYDRA_DMD_STATUS_OFFSET(state->demod)),
-		(4 * sizeof(u32)),
+		(7 * sizeof(u32)),
 		(u8 *) &reg[0]);
 	HYDRA_DEMOD_STATUS_UNLOCK(state, state->demod);
+	mutex_unlock(&state->base->status_lock);
 
 	switch (p->delivery_system) {
-	case SYS_DSS:
 	case SYS_DVBS:
 		p->pre_bit_error.stat[0].scale = FE_SCALE_COUNTER;
-		p->pre_bit_error.stat[0].uvalue = reg[2];
+		p->pre_bit_error.stat[0].uvalue = reg[5];
 		p->pre_bit_count.stat[0].scale = FE_SCALE_COUNTER;
-		p->pre_bit_count.stat[0].uvalue = reg[3];
-		break;
-	default:
-		break;
-	}
-
-	read_register_block(state,
-		(HYDRA_DMD_DVBS2_CRC_ERRORS_ADDR_OFFSET +
-		 HYDRA_DMD_STATUS_OFFSET(state->demod)),
-		(7 * sizeof(u32)),
-		(u8 *) &reg[0]);
-
-	switch (p->delivery_system) {
-	case SYS_DSS:
-	case SYS_DVBS:
-		p->post_bit_error.stat[0].scale = FE_SCALE_COUNTER;
-		p->post_bit_error.stat[0].uvalue = reg[5];
-		p->post_bit_count.stat[0].scale = FE_SCALE_COUNTER;
-		p->post_bit_count.stat[0].uvalue = reg[6];
+		p->pre_bit_count.stat[0].uvalue = 8 * 188 * (u64) reg[6];
 		break;
 	case SYS_DVBS2:
-		p->post_bit_error.stat[0].scale = FE_SCALE_COUNTER;
-		p->post_bit_error.stat[0].uvalue = reg[1];
-		p->post_bit_count.stat[0].scale = FE_SCALE_COUNTER;
-		p->post_bit_count.stat[0].uvalue = reg[2];
+		p->block_error.stat[0].scale = FE_SCALE_COUNTER;
+		p->block_error.stat[0].uvalue = reg[1];
+		p->block_count.stat[0].scale = FE_SCALE_COUNTER;
+		p->block_count.stat[0].uvalue = reg[2];
 		break;
 	default:
+		/* SYS_DSS not supported */
 		break;
 	}
 
-	mutex_unlock(&state->base->status_lock);
-
 	return 0;
 }
 
@@ -638,8 +619,8 @@ static int read_status(struct dvb_frontend *fe, enum fe_status *status)
 	else {
 		p->pre_bit_error.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
 		p->pre_bit_count.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
-		p->post_bit_error.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
-		p->post_bit_count.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
+		p->block_error.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
+		p->block_count.stat[0].scale = FE_SCALE_NOT_AVAILABLE;
 	}
 
 	return 0;

-- 
2.56.1

