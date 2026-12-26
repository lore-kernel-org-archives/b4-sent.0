From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:49:32 +0000
Subject: [PATCH v4 4/5] mfd: max77843: Match the charger and fuel gauge by
 platform name
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-power-supply-max77843-charger-v4-4-3ed918e7fe64@gmail.com>
References: <20261226-power-supply-max77843-charger-v4-0-3ed918e7fe64@gmail.com>
In-Reply-To: <20261226-power-supply-max77843-charger-v4-0-3ed918e7fe64@gmail.com>
To: lee@kernel.org, sre@kernel.org, krzk@kernel.org, cw00.choi@samsung.com
Cc: linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, mfd@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285768; l=1159;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=S3pFWA6bHJtUg/+gdRvNN58KEjWvEJtS4u9J/HsafMo=;
 b=jszS4DPKL/JJF2rcKu1IPpYHGYgAF57vH4ZiiQZPywiUHvigx6g5gKCTLqhj2U9icAw/cAeoG
 pcAvavrKZLUDcqcI4XJs7jTy2NvyTeMWAsM1lY8DvyZPSwEIsuvo6rm
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MAX77843 binding describes neither a charger nor a fuel gauge
child. With of_compatible strings the MFD core warns when it cannot
find such nodes, but still registers the platform devices.

Drop both lookups. Keep the cell names for platform matching. No
in-tree DT uses either proposed compatible. The charger driver uses
the parent's shared regmap and needs no separate firmware resources.

Fixes: c7f585fe46d8 ("mfd: max77843: Add max77843 MFD driver core driver")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/mfd/max77843.c | 2 --
 1 file changed, 2 deletions(-)

diff --git a/drivers/mfd/max77843.c b/drivers/mfd/max77843.c
index 21fcdfd..2cf3512 100644
--- a/drivers/mfd/max77843.c
+++ b/drivers/mfd/max77843.c
@@ -26,10 +26,8 @@ static const struct mfd_cell max77843_devs[] = {
 		.of_compatible = "maxim,max77843-regulator",
 	}, {
 		.name = "max77843-charger",
-		.of_compatible = "maxim,max77843-charger"
 	}, {
 		.name = "max77843-fuelgauge",
-		.of_compatible = "maxim,max77843-fuelgauge",
 	}, {
 		.name = "max77843-haptic",
 		.of_compatible = "maxim,max77843-haptic",

-- 
2.98.0

