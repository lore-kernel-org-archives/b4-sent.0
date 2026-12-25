From: Haipeng Lin <jimmie.lin@gmail.com>
Date: Fri, 25 Dec 2026 13:14:20 -0500
Subject: [PATCH] power: supply: mm8013: fix current_now sign
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-b4-mm8013-current-sign-v1-1-2755761a917b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQ5AMBBA0avIrE1iqkRcRSxaBrNQMkUk4u4ay
 7f4/4HIKhyhzR5QviTKFhIoz2BYXJgZZUwGU5iajKnQW1zXpqASh1OVw4FR5oCls7Ym5z1bghT
 vypPc/7jr3/cDrCoCr2gAAAA=
X-Change-ID: 20261225-b4-mm8013-current-sign-3a4461abbe41
To: Konrad Dybcio <konradybcio@kernel.org>, 
 Sebastian Reichel <sre@kernel.org>
Cc: Sebastian Reichel <sebastian.reichel@collabora.com>, 
 linux-pm@vger.kernel.org, Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798222470; l=2082;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=nuK0p+FiK00suKZ3/S2ik4ZUKgBAYIpgBp5sgQA2xxo=;
 b=WdCPxRn3C3MGZfAKKAcJ8ECEE42o5hlcLjbGQrqGiqR/KaO6tsiBU7/igg3KVexHZP482KBIe
 lEZRcMXFChdDXlhYVMG8T4uTSvrZ2t3mB9IVX0r7G4d12wJ7EHSXZb6
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MM8013 driver has the wrong current_now convention instead of using
negative values while discharging and positive values while charging
(per Documentation/ABI/testing/sysfs-class-power)

This was likely carried over from the Qualcomm downstream Android
driver it was adapted from.

The MM8013's AverageCurrent register 0x14 already uses the right sign
convention, so drop the negation in the driver when reporting
POWER_SUPPLY_PROP_CURRENT_NOW.

Tested on Moto Pad 2026 where 0x14 read -179 mA while discharging.

Fixes: c75f4bf6800b ("power: supply: Introduce MM8013 fuel gauge driver")
Signed-off-by: Haipeng Lin <jimmie.lin@gmail.com>
---
The MM8013 driver appears to have a wrong negation for AverageCurrent
that may have been carried from the downstream Android driver that it
was adapted from, leading to current_now reporting positive while
discharging and negative while charging, because userspace e.g. UPower
treats a negative current_now on a non-full battery as discharging
regardless of the status property.

Drop the negation when reporting POWER_SUPPLY_PROP_CURRENT_NOW. 

POWER_SUPPLY_PROP_CURRENT_MAX does not need a fix, as MaxLoadCurrent 
(0x1e) records a discharge current and reads negative.

Tested on Moto Pad 2026 on a downstream kernel based on 7.4.0-rc1.
---
 drivers/power/supply/mm8013.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/power/supply/mm8013.c b/drivers/power/supply/mm8013.c
index a8d4416e857f..0358f5c25df2 100644
--- a/drivers/power/supply/mm8013.c
+++ b/drivers/power/supply/mm8013.c
@@ -135,7 +135,7 @@ static int mm8013_get_property(struct power_supply *psy,
 		if (ret < 0)
 			return ret;
 
-		val->intval = -1000 * (s16)regval;
+		val->intval = 1000 * (s16)regval;
 		break;
 	case POWER_SUPPLY_PROP_CYCLE_COUNT:
 		ret = regmap_read(chip->regmap, REG_CYCLE_COUNT, &regval);

---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261225-b4-mm8013-current-sign-3a4461abbe41

Best regards,
-- 
Haipeng Lin <jimmie.lin@gmail.com>

