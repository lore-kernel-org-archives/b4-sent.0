From: Andrei-Lucian Bogza <andreilucianbogza@gmail.com>
Date: Sun, 20 Dec 2026 18:55:52 +0200
Subject: [PATCH] power: supply: qcom_battmgr: Report charge capacity on
 SM8350 and SM8550
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-fix-battmgr-units-v1-1-91214a32205f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSwqEMBBF0a1IjbsgBnHgVqQH+VS0BGOTio0Q3
 LtRhwfeuwWEEpPA0BRI9GfhLVa0nwbcbOJEyL4atNJ9q7XCwAdak/M6JdwjZ0FrQxe8603wCur
 vl6iOnub4fS27XcjlOwTneQGsDafvdQAAAA==
X-Change-ID: 20261220-fix-battmgr-units-bbf4fdc6afd0
To: Sebastian Reichel <sre@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>
Cc: Sebastian Reichel <sebastian.reichel@collabora.com>, 
 linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 Andrei-Lucian Bogza <andreilucianbogza@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797785755; l=1984;
 i=andreilucianbogza@gmail.com; s=20261220; h=from:subject:message-id;
 bh=vBX3ZihRs2A4xyw5F6+wpSfHTvCPKzPGT/wU9BxExPA=;
 b=xt/Y8d82nae5Dws1/cxEtExGK2yistjURG2Xg17J6/bgBLHMd1QoHahPADqpTDVF5lF6gKCun
 +iEAU9cm7coBNxG6At5uBxcctW95x19H6OUNmhcLn5lSDOpJ8QGR1ZV
X-Developer-Key: i=andreilucianbogza@gmail.com; a=ed25519;
 pk=gSjsIM/k6grqTsVb+qCdydHCwYH5Q8QbPmETmkF3BvE=
X-Endpoint-Received: by B4 Relay for andreilucianbogza@gmail.com/20261220 with auth_id=1941
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SM8350 and SM8550 firmware reports the battery capacity in uAh
through the BATT_CHG_FULL and BATT_CHG_FULL_DESIGN properties, and both
variants list POWER_SUPPLY_PROP_CHARGE_FULL{,_DESIGN}. The unit is only
ever set from the BATTMGR_BAT_INFO response, which is used on SC8280XP
and X1E80100 alone, so on the other variants it stays at its zero value,
QCOM_BATTMGR_UNIT_mWh. Reading charge_full or charge_full_design then
always fails with -ENODATA.

Set the unit to mAh for these variants at probe.

Fixes: 29e8142b5623 ("power: supply: Introduce Qualcomm PMIC GLINK power supply")
Signed-off-by: Andrei-Lucian Bogza <andreilucianbogza@gmail.com>
---
This patch was prepared with the help of an AI coding assistant
(Claude, from Anthropic), which wrote the change and the commit
message and ran a W=1 build and checkpatch. Tested on the Motorola Edge
50 Pro (SM7550, SM8550 battmgr variant): charge_full and
charge_full_design report 4365000 uAh with it, and fail with -ENODATA
without it. The SM8350 variant takes the same path but is not tested,
I have no such device.
---
 drivers/power/supply/qcom_battmgr.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/power/supply/qcom_battmgr.c b/drivers/power/supply/qcom_battmgr.c
index 58e238e6fb2a..69dd4dabcbfa 100644
--- a/drivers/power/supply/qcom_battmgr.c
+++ b/drivers/power/supply/qcom_battmgr.c
@@ -1685,6 +1685,10 @@ static int qcom_battmgr_probe(struct auxiliary_device *adev,
 	else
 		battmgr->variant = QCOM_BATTMGR_SM8350;
 
+	if (battmgr->variant == QCOM_BATTMGR_SM8350 ||
+	    battmgr->variant == QCOM_BATTMGR_SM8550)
+		battmgr->unit = QCOM_BATTMGR_UNIT_mAh;
+
 	ret = qcom_battmgr_charge_control_thresholds_init(battmgr);
 	if (ret < 0)
 		return dev_err_probe(dev, ret,

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261220-fix-battmgr-units-bbf4fdc6afd0

Best regards,
--  
Andrei-Lucian Bogza <andreilucianbogza@gmail.com>

