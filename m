From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:12:03 +0800
Subject: [PATCH] mfd: qcom-pm8xxx: Mask stale bootloader and unmapped
 sub-IRQs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-13-pm8xxx-unmapped-irq-v1-1-eb05c64f3d73@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHIDMGsC/yXMQQ7CIBAAwK80e3aTsk2k+hXjAWHbbiOIIIak6
 d9FPc5lNsichDOcuw0SvyXLIzSoQwd2MWFmFNcM1NNREWm8Fy8G1YDRj7VWLMGbGNmhpCcaq8n
 xxMNJj9CKmHiS+usv179zua1sX98T9v0D2FaFcoAAAAA=
X-Change-ID: 20261227-lumia-13-pm8xxx-unmapped-irq-ac72defe3978
To: Lee Jones <lee@kernel.org>
Cc: mfd@lists.linux.dev, linux-kernel@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308724; l=3326;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=LvwWvC35JwmynannAw9Bo5q+oY6wrrBE+Fu7FvuG3KQ=;
 b=3H/OiEvFNnGzWmocfhyTIXFdEilq8SslM6dCC1BGYpbBCvyWUIjRE+joAGKEz9K/h4gJqqsE3
 SQHqPI3Nr1cAWDamaOagvtmXyRDJth0WtZGvTmfQnRS4aRFdNIyG5Le
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Boot firmware such as UEFI on MSM8960 Lumia devices leaves PM8921
hardware sub-IRQs (for example charger and BMS events) unmasked. Because
the parent PM8xxx interrupt is level-triggered, any pending sub-IRQ that
has no mapped Linux handler causes an endless interrupt storm as soon as
pm8xxx_probe() requests the parent IRQ, starving CPU0 and locking up
boot.

Mask and clear all PM8xxx hardware IRQ lines in pm8xxx_probe() before
requesting the parent IRQ, mask and clear any unmapped sub-IRQ if
generic_handle_domain_irq() returns an error in
pm8xxx_irq_block_handler(), and return IRQ_NONE from
pm8xxx_irq_handler() when no master bits are asserted.

Tested on Nokia Lumia 1020 (MSM8960 + PM8921): cold boots cleanly from
UEFI with no spurious PMIC IRQ storm.

Fixes: c013f0a56c56 ("mfd: Add pm8xxx irq support")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with diagnosing the
PM8921 UEFI boot IRQ storm on MSM8960 and drafting this patch; verified
on real PM8921 hardware (Nokia Lumia 1020 RM-875) running Linux 6.12
and rebased onto linux-next (next-20261221).
---
 drivers/mfd/qcom-pm8xxx.c | 27 ++++++++++++++++++++++++++-
 1 file changed, 26 insertions(+), 1 deletion(-)

diff --git a/drivers/mfd/qcom-pm8xxx.c b/drivers/mfd/qcom-pm8xxx.c
index f2c931339..0ce7cae13 100644
--- a/drivers/mfd/qcom-pm8xxx.c
+++ b/drivers/mfd/qcom-pm8xxx.c
@@ -141,7 +141,13 @@ static int pm8xxx_irq_block_handler(struct pm_irq_chip *chip, int block)
 	for (i = 0; i < 8; i++) {
 		if (bits & (1 << i)) {
 			pmirq = block * 8 + i;
-			generic_handle_domain_irq(chip->irqdomain, pmirq);
+			if (generic_handle_domain_irq(chip->irqdomain, pmirq) < 0) {
+				u8 cfg = (i << PM_IRQF_BITS_SHIFT) |
+					 PM_IRQF_MASK_ALL | PM_IRQF_CLR;
+				pr_warn_ratelimited("masking unmapped pmirq %d (block %d bit %d)\n",
+						    pmirq, block, i);
+				pm8xxx_config_irq(chip, block, cfg);
+			}
 		}
 	}
 	return 0;
@@ -185,6 +191,8 @@ static irqreturn_t pm8xxx_irq_handler(int irq, void *data)
 
 	/* on pm8xxx series masters start from bit 1 of the root */
 	masters = root >> 1;
+	if (!masters)
+		return IRQ_NONE;
 
 	/* Read allowed masters for blocks. */
 	for (i = 0; i < chip->num_masters; i++)
@@ -564,6 +572,23 @@ static int pm8xxx_probe(struct platform_device *pdev)
 	if (!chip->irqdomain)
 		return -ENODEV;
 
+	/*
+	 * Boot firmware may leave PM8xxx hardware IRQs unmasked. Mask and
+	 * clear all lines before registering the level-triggered parent IRQ
+	 * so an unmapped sub-IRQ cannot trigger an interrupt storm.
+	 */
+	if (data->irq_handler == pm8xxx_irq_handler) {
+		unsigned int block, bit;
+
+		for (block = 0; block < chip->num_blocks; block++) {
+			for (bit = 0; bit < 8; bit++) {
+				u8 cfg = (bit << PM_IRQF_BITS_SHIFT) |
+					 PM_IRQF_MASK_ALL | PM_IRQF_CLR;
+				pm8xxx_config_irq(chip, block, cfg);
+			}
+		}
+	}
+
 	rc = devm_request_irq(&pdev->dev, irq, data->irq_handler, IRQF_NO_THREAD,
 			      dev_name(&pdev->dev), chip);
 	if (rc)

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261227-lumia-13-pm8xxx-unmapped-irq-ac72defe3978

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

