From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Tue, 15 Dec 2026 21:48:08 +0900
Subject: [PATCH 1/2] power: supply: bq25980: Fix minimum BUSOCP limits
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-bq25980-input-limits-v1-1-cbf56ca8fedc@gmail.com>
References: <20261215-bq25980-input-limits-v1-0-cbf56ca8fedc@gmail.com>
In-Reply-To: <20261215-bq25980-input-limits-v1-0-cbf56ca8fedc@gmail.com>
To: Sebastian Reichel <sre@kernel.org>
Cc: linux-pm@vger.kernel.org, Minase Ray <nemu1.2500.o.o@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797338887; l=2405;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=cr3sC3Z6K2j4htK9ny2xUlyhR59ghz07TmZVyl18Uk4=;
 b=89C2xl6FHytLTNuolcluIKYeDluuhFBBU1irz7+wdGWhYx7vnqVH6uqUjDioelQPbJ82R0FH0
 9kT2O3oC+ZGB/C59bzTZ8wxwjT9eTkBrT9yLGnnRQ8Ikn09Whxb3W3I
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Several minimum input current limits are set to *_BUSOCP_SC_MAX_uA. On
BQ25975 and BQ25960, the default limit is below that minimum, so probe
fails with -EINVAL when the device tree does not set the limits. On
BQ25980, limits below 3.75 A are rejected in switched capacitor mode,
including the 2 A used in the binding example.

Use BQ25980_BUSOCP_MIN_uA, the lowest value the register can encode, as
the bypass limits of BQ25980 and BQ25975 already do.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message.

Fixes: 5069185fc18e ("power: supply: bq25980: Add support for the BQ259xx family")
Cc: stable@vger.kernel.org
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/power/supply/bq25980_charger.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/drivers/power/supply/bq25980_charger.c b/drivers/power/supply/bq25980_charger.c
index 57e9ffa3c..a024fec02 100644
--- a/drivers/power/supply/bq25980_charger.c
+++ b/drivers/power/supply/bq25980_charger.c
@@ -963,7 +963,7 @@ static const struct bq25980_chip_info bq25980_chip_info_tbl[] = {
 		.regmap_config = &bq25980_regmap_config,
 
 		.busocp_def = BQ25980_BUSOCP_DFLT_uA,
-		.busocp_sc_min = BQ25960_BUSOCP_SC_MAX_uA,
+		.busocp_sc_min = BQ25980_BUSOCP_MIN_uA,
 		.busocp_sc_max = BQ25980_BUSOCP_SC_MAX_uA,
 		.busocp_byp_max = BQ25980_BUSOCP_BYP_MAX_uA,
 		.busocp_byp_min = BQ25980_BUSOCP_MIN_uA,
@@ -994,7 +994,7 @@ static const struct bq25980_chip_info bq25980_chip_info_tbl[] = {
 		.regmap_config = &bq25975_regmap_config,
 
 		.busocp_def = BQ25975_BUSOCP_DFLT_uA,
-		.busocp_sc_min = BQ25975_BUSOCP_SC_MAX_uA,
+		.busocp_sc_min = BQ25980_BUSOCP_MIN_uA,
 		.busocp_sc_max = BQ25975_BUSOCP_SC_MAX_uA,
 		.busocp_byp_min = BQ25980_BUSOCP_MIN_uA,
 		.busocp_byp_max = BQ25975_BUSOCP_BYP_MAX_uA,
@@ -1025,9 +1025,9 @@ static const struct bq25980_chip_info bq25980_chip_info_tbl[] = {
 		.regmap_config = &bq25960_regmap_config,
 
 		.busocp_def = BQ25960_BUSOCP_DFLT_uA,
-		.busocp_sc_min = BQ25960_BUSOCP_SC_MAX_uA,
+		.busocp_sc_min = BQ25980_BUSOCP_MIN_uA,
 		.busocp_sc_max = BQ25960_BUSOCP_SC_MAX_uA,
-		.busocp_byp_min = BQ25960_BUSOCP_SC_MAX_uA,
+		.busocp_byp_min = BQ25980_BUSOCP_MIN_uA,
 		.busocp_byp_max = BQ25960_BUSOCP_BYP_MAX_uA,
 
 		.busovp_sc_def = BQ25975_BUSOVP_DFLT_uV,

-- 
2.53.0

