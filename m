From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:49:31 +0000
Subject: [PATCH v4 3/5] regulator: max77693: Preserve the MAX77843 OTG
 current limit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-power-supply-max77843-charger-v4-3-3ed918e7fe64@gmail.com>
References: <20261226-power-supply-max77843-charger-v4-0-3ed918e7fe64@gmail.com>
In-Reply-To: <20261226-power-supply-max77843-charger-v4-0-3ed918e7fe64@gmail.com>
To: lee@kernel.org, sre@kernel.org, krzk@kernel.org, cw00.choi@samsung.com
Cc: linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, mfd@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285768; l=1892;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=ePXKSVdy7o7D1emm+TUJbAZYN6LQhI3LbL+Z7Lcog90=;
 b=2lBhUOSbslIaWPl85av8+RXG0WiNMjTeHwrS6h4PolDE7cnJvRlQlFRTth8gCGdzkHLrqNhxQ
 9ITwRSwOjffDi2mabzBxZrvM9+Vbbt5sb8WyMrj4A2UUMdKDoBM4aip
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MAX77843 uses the low six bits of CHG_CNFG_02 for fast charge
current. Writing the entire register resets the OTG current limit
in bits 7 and 6, even though it is independent of charging.

Bound the selector search to the per-device mask and update only the
current field. This also preserves the unrelated high bit of
CHG_CNFG_09 on MAX77693 and rejects out-of-range 2560-2580 mA
requests (selectors 0x80-0x81) with -EINVAL instead of wrapping
to 60 mA.

Fixes: 9e9a08e86733 ("regulator: max77693: Add support for MAX77843 device")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/regulator/max77693-regulator.c | 11 +++++++----
 1 file changed, 7 insertions(+), 4 deletions(-)

diff --git a/drivers/regulator/max77693-regulator.c b/drivers/regulator/max77693-regulator.c
index a8b3a20..1ac29b1 100644
--- a/drivers/regulator/max77693-regulator.c
+++ b/drivers/regulator/max77693-regulator.c
@@ -85,18 +85,21 @@ static int max77693_chg_set_current_limit(struct regulator_dev *rdev,
 {
 	const struct chg_reg_data *reg_data = rdev_get_drvdata(rdev);
 	unsigned int chg_min_uA = rdev->constraints->min_uA;
-	int sel = 0;
+	unsigned int max_sel = reg_data->linear_mask - reg_data->min_sel;
+	unsigned int sel = 0;
 
-	while (chg_min_uA + reg_data->uA_step * sel < min_uA)
+	while (sel <= max_sel &&
+	       chg_min_uA + reg_data->uA_step * sel < min_uA)
 		sel++;
 
-	if (chg_min_uA + reg_data->uA_step * sel > max_uA)
+	if (sel > max_sel || chg_min_uA + reg_data->uA_step * sel > max_uA)
 		return -EINVAL;
 
 	/* the first four codes for charger current are all 60mA */
 	sel += reg_data->min_sel;
 
-	return regmap_write(rdev->regmap, reg_data->linear_reg, sel);
+	return regmap_update_bits(rdev->regmap, reg_data->linear_reg,
+				  reg_data->linear_mask, sel);
 }
 /* end of CHARGER regulator ops */
 

-- 
2.98.0

