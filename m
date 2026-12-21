From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Mon, 21 Dec 2026 00:35:02 +0000
Subject: [PATCH v3 1/4] mfd: sec: Skip IRQ handling during sleep without an
 IRQ chip
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-regulator-s2mpb02-v3-1-98160fd7eabf@gmail.com>
References: <20261221-regulator-s2mpb02-v3-0-98160fd7eabf@gmail.com>
In-Reply-To: <20261221-regulator-s2mpb02-v3-0-98160fd7eabf@gmail.com>
To: krzk+dt@kernel.org, andre.draszik@linaro.org, conor+dt@kernel.org, 
 lee@kernel.org, broonie@kernel.org, lgirdwood@gmail.com, robh@kernel.org
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-leds@vger.kernel.org, mfd@lists.linux.dev, 
 linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797813301; l=1699;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=5Pf9deFdjbkaIFhN7KW7Vw3u8zq23ZbLJpnSKMSP4Ug=;
 b=QSLe2mWSvHcTmfo2gC2XvjjvJoJf3eh/s8NhUY3TK1rzSJneDA1CrkHLv2gXyRm15j1j8lauE
 oTvjInmjoOvD3Da2rJ+G8RtC+YQGW7pxus2XkfM5XoxrKn5g4ipSOOJ
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PM callbacks unconditionally disable and enable the PMIC IRQ.
Without an interrupt in DT this operates on IRQ 0. For S2DOS05 the
IRQ setup also returns NULL even if firmware supplies an interrupt,
so the driver could mask an IRQ it never requested.

Clear the saved IRQ number when no IRQ chip was registered and skip
both the wake and interrupt operations in that case.

Fixes: 360d15d6ef6f ("mfd: sec-core: Fix IRQ handling after resume if this is not a wakeup source")
Fixes: bf231e5febcf ("mfd: sec-core: Add support for the Samsung s2dos05")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/mfd/sec-common.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/drivers/mfd/sec-common.c b/drivers/mfd/sec-common.c
index f852564..81d8ea8 100644
--- a/drivers/mfd/sec-common.c
+++ b/drivers/mfd/sec-common.c
@@ -220,6 +220,8 @@ int sec_pmic_probe(struct device *dev, int device_type, unsigned int irq,
 	irq_data = sec_irq_init(sec_pmic);
 	if (IS_ERR(irq_data))
 		return PTR_ERR(irq_data);
+	if (!irq_data)
+		sec_pmic->irq = 0;
 
 	dev->coherent_dma_mask = 0;
 	dev->dma_mask = &dev->coherent_dma_mask;
@@ -324,6 +326,9 @@ static int sec_pmic_suspend(struct device *dev)
 {
 	struct sec_pmic_dev *sec_pmic = dev_get_drvdata(dev);
 
+	if (!sec_pmic->irq)
+		return 0;
+
 	if (device_may_wakeup(dev))
 		enable_irq_wake(sec_pmic->irq);
 	/*
@@ -344,6 +349,9 @@ static int sec_pmic_resume(struct device *dev)
 {
 	struct sec_pmic_dev *sec_pmic = dev_get_drvdata(dev);
 
+	if (!sec_pmic->irq)
+		return 0;
+
 	if (device_may_wakeup(dev))
 		disable_irq_wake(sec_pmic->irq);
 	enable_irq(sec_pmic->irq);

-- 
2.56.1

