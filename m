From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Tue, 15 Dec 2026 21:48:09 +0900
Subject: [PATCH 2/2] power: supply: bq25980: Fix swapped input current
 limit clamps
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-bq25980-input-limits-v1-2-cbf56ca8fedc@gmail.com>
References: <20261215-bq25980-input-limits-v1-0-cbf56ca8fedc@gmail.com>
In-Reply-To: <20261215-bq25980-input-limits-v1-0-cbf56ca8fedc@gmail.com>
To: Sebastian Reichel <sre@kernel.org>
Cc: linux-pm@vger.kernel.org, Minase Ray <nemu1.2500.o.o@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797338887; l=1364;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=aGUrYnjFx5WKcnTxdemSLErdy247VuSBYwOn+a1/dFg=;
 b=neW/nFxwTWaE1WO2vhQL4qu2fda67u7BFPTndYai6SxvKAs5sPbO34m/1sEz2s6lwKsVJFpsc
 kREigA5nuVYA9gLzw/oCXMrlr4eS9K7DxyQkt+Ne0YSw91lnx0EkujH
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

bq25980_set_input_curr_lim() clamps to the switched capacitor maximum in
bypass mode and to the bypass maximum in switched capacitor mode. The
limit can thus be set above the switched capacitor maximum, while valid
bypass limits are reduced.

Swap the two maximums, as in bq25980_set_input_volt_lim().

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message.

Fixes: 5069185fc18e ("power: supply: bq25980: Add support for the BQ259xx family")
Cc: stable@vger.kernel.org
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/power/supply/bq25980_charger.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/power/supply/bq25980_charger.c b/drivers/power/supply/bq25980_charger.c
index a024fec02..5a03dff6d 100644
--- a/drivers/power/supply/bq25980_charger.c
+++ b/drivers/power/supply/bq25980_charger.c
@@ -303,9 +303,9 @@ static int bq25980_set_input_curr_lim(struct bq25980_device *bq, int busocp)
 		busocp = BQ25980_BUSOCP_MIN_uA;
 
 	if (bq->state.bypass)
-		busocp = min(busocp, bq->chip_info->busocp_sc_max);
-	else
 		busocp = min(busocp, bq->chip_info->busocp_byp_max);
+	else
+		busocp = min(busocp, bq->chip_info->busocp_sc_max);
 
 	busocp_reg_code = (busocp - BQ25980_BUSOCP_OFFSET_uA)
 						/ BQ25980_BUSOCP_STEP_uA;

-- 
2.53.0

