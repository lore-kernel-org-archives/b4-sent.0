From: David Heidelberg <david@ixit.cz>
Date: Fri, 25 Dec 2026 20:28:54 +0100
Subject: [PATCH v2 2/4] power: supply: qcom_smbx: Factor out
 smb_init_regs() helper
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-smbx-dcin-v2-2-fc07f2c9d1ab@ixit.cz>
References: <20261225-smbx-dcin-v2-0-fc07f2c9d1ab@ixit.cz>
In-Reply-To: <20261225-smbx-dcin-v2-0-fc07f2c9d1ab@ixit.cz>
To: Casey Connolly <casey.connolly@linaro.org>, 
 Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 devicetree@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2315; i=david@ixit.cz;
 h=from:subject:message-id; bh=dJTIRtnmSOh+L8K0RfgHLpk17ZzJ1FvnK1D0cIshr18=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrLsP3ywek38DxWw2QHcS5lUTX/4Zh1+8a7rULn
 t2i2aMAeAGJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCay7D9wAKCRBgAj/E00kg
 cu5XD/4yCp5AjJjKd4Ci0Mpy9lOdNJnBLlr2uZBaN7N+a+yt7JUSBpG6pCzRqOfSeN29n0i1BI0
 xlegqGgCMIsFsXIObgW9bhhf9GVCOaGo61mZHKIFJBMfuuFZLzKNMrnfCtIRDBs17gzhp+mKpRO
 dga8tvoS8KnAE1DlX37LeeO2rwy7s/QPdyU9zyqSZGJ+93JGUB6OAz2BpNR8SpJG18SapH/+nYm
 Vhdf+RWlPmEWLZpo4K3JiNkKfvMGAeGp/mlLvUbnDWMuyakxf8bKn6/t6OJ5PQV43cLBGadFJ3o
 7WnSZQd74A0/Fifmk8a9+n1sDWdUKYgVWyFOXPeuXlJUnRHCwcr4pgaxizYsp9XPUhlLT5Tp3AF
 Jw2CDq9msp44AmVtb2v3Zem5IwWRqQR95rOXhD4N4N3A+oXOHInlAce5lx+Exgq5gpDfPnFV7G0
 mwei9xaMAjmq31pNOaXOvut2HsoTgGcN6dsbE3Vdob91YA+BWU2BVsIVF08jb+bPfl2kQdbYads
 TDpHTOLy2A+cNRDy9a8KYQDdQ7rLLFqHn97jaKiqVasPlX8Z/jKjX5lu3l5KWDewKAJc8k6jZRK
 1K1DQkQ/X6PuEjppc9bTZaSKL44grr+vP1jOiyUkaCnNBE+JK2wYb+EQ/BDXXaIB2NMIQ5iIr5Y
 SkRiw8DcIRKCxwQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Extract the register-sequence loop from smb_init_hw() into a generic
smb_init_regs() helper so subsequent changes can conditionally apply
additional register sequences (such as DCIN configuration) without
duplicating the write loop.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 drivers/power/supply/qcom_smbx.c | 31 +++++++++++++++++++++----------
 1 file changed, 21 insertions(+), 10 deletions(-)

diff --git a/drivers/power/supply/qcom_smbx.c b/drivers/power/supply/qcom_smbx.c
index a4f5ffd3cd6e5..fb6370cff1398 100644
--- a/drivers/power/supply/qcom_smbx.c
+++ b/drivers/power/supply/qcom_smbx.c
@@ -885,36 +885,47 @@ static const struct smb_init_register smb_init_seq[] = {
 	 * and prevents the device from pulling more than ~1A. This is done
 	 * to minimise potential fire hazard risks.
 	 */
 	{ .addr = FAST_CHARGE_CURRENT_CFG,
 	  .mask = FAST_CHARGE_CURRENT_SETTING_MASK,
 	  .val = 1000000 / CURRENT_SCALE_FACTOR },
 };
 
-static int smb_init_hw(struct smb_chip *chip)
+static int smb_init_regs(struct smb_chip *chip,
+			 const struct smb_init_register *regs, size_t count)
 {
-	int rc, i;
+	int rc;
 
-	for (i = 0; i < ARRAY_SIZE(smb_init_seq); i++) {
-		dev_dbg(chip->dev, "%d: Writing 0x%02x to 0x%02x\n", i,
-			smb_init_seq[i].val, smb_init_seq[i].addr);
+	for (size_t i = 0; i < count; i++) {
+		dev_dbg(chip->dev, "%zu: Writing 0x%02x to 0x%02x\n", i,
+			regs[i].val, regs[i].addr);
 		rc = regmap_update_bits(chip->regmap,
-					chip->base + smb_init_seq[i].addr,
-					smb_init_seq[i].mask,
-					smb_init_seq[i].val);
+					chip->base + regs[i].addr,
+					regs[i].mask, regs[i].val);
 		if (rc < 0)
 			return dev_err_probe(chip->dev, rc,
-					     "%s: init command %d failed\n",
-					     __func__, i);
+					     "init command %zu (0x%03x) failed\n",
+					     i, regs[i].addr);
 	}
 
 	return 0;
 }
 
+static int smb_init_hw(struct smb_chip *chip)
+{
+	int rc;
+
+	rc = smb_init_regs(chip, smb_init_seq, ARRAY_SIZE(smb_init_seq));
+	if (rc < 0)
+		return rc;
+
+	return 0;
+}
+
 static void smb_restore_charge_enable(void *data)
 {
 	struct smb_chip *chip = data;
 	int rc;
 
 	rc = regmap_update_bits(chip->regmap,
 				chip->base + CHARGING_ENABLE_CMD,
 				CHARGING_ENABLE_CMD_BIT,

-- 
2.55.0

