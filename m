From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Mon, 21 Dec 2026 13:27:37 +0000
Subject: [PATCH v3 1/2] mfd: max77843: Register the charger by platform
 name
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-power-supply-max77843-charger-v3-1-eb4a87daa112@gmail.com>
References: <20261221-power-supply-max77843-charger-v3-0-eb4a87daa112@gmail.com>
In-Reply-To: <20261221-power-supply-max77843-charger-v3-0-eb4a87daa112@gmail.com>
To: cw00.choi@samsung.com, krzk@kernel.org, lee@kernel.org, sre@kernel.org
Cc: mfd@lists.linux.dev, linux-pm@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859656; l=916;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=cyhlR9LqfqWtm++0hZLdHiO4//ICKx6qpLP8DglQ2Xk=;
 b=BtMvAxv9SujSrsVeRlc1PGd1TYQVpyFXhPk9W2tXx1br9GdI3tFP3L5NIGgWBQrhxhZEmRBMq
 tQogaLc5RHqAq7tTJJzKElAZQdwPYMzLOVF6PMshGOIZlBYVO/0K/En
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The charger uses the regmap created by the PMIC and has no separate
firmware resources. The binding does not define a charger child.
Remove the compatible lookup so the MFD core can create the existing
platform device without looking for a missing node. Keep the cell name
for platform matching and module autoloading.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/mfd/max77843.c | 1 -
 1 file changed, 1 deletion(-)

diff --git a/drivers/mfd/max77843.c b/drivers/mfd/max77843.c
index d38f1da..5b5bb61 100644
--- a/drivers/mfd/max77843.c
+++ b/drivers/mfd/max77843.c
@@ -24,7 +24,6 @@ static const struct mfd_cell max77843_devs[] = {
 		.of_compatible = "maxim,max77843-regulator",
 	}, {
 		.name = "max77843-charger",
-		.of_compatible = "maxim,max77843-charger"
 	}, {
 		.name = "max77843-fuelgauge",
 		.of_compatible = "maxim,max77843-fuelgauge",

-- 
2.56.1

