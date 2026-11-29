From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:28:45 +0400
Subject: [PATCH] i2c: iop3xx: Delete the adapter and free the IRQ on remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d14-v1-1-10505712b89f@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBCF4VeRWWvSC4pXEQuXwVggHUTSeHfF8
 kv+czwwOkKGMvLg8CSmdQlQcQTd1CwjCuqDQUudKaULwXoTvUqELKxJTW5lbg2EenM40PU9VfV
 vPtoZu/2dw30/Os1lvWsAAAA=
X-Change-ID: 20261129-s2p-d14-097353870873
To: Andi Shyti <andi.shyti@kernel.org>
Cc: linux-i2c@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937328; l=2046;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=oemNL5dFT+xnY5QM63ZSBceEUjB+0ckPwmgFsixV+CU=;
 b=b/BGi1LUe/knjqbavXldfFoI8bpCtwr7bAzLQNJeCUC97/hMpEGOMW3L6cdrMgfV39tUzUvir
 JxokU/N5fj6AZ8pxScjBhP2SDnXNBicO/IV/8RY2XYKsiMI50tcebD7
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iop3xx_i2c_remove() frees the adapter and its algo data with kfree(),
but it never calls i2c_del_adapter() and never frees the interrupt
requested in probe. After an unbind the adapter device stays registered
in freed memory, the interrupt handler stays installed with the freed
algo data as dev_id, and a new bind fails to request the IRQ.

Delete the adapter first, then mask the interrupts as before and free
the IRQ before the registers are unmapped and the memory is freed.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/i2c/busses/i2c-iop3xx.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/i2c/busses/i2c-iop3xx.c b/drivers/i2c/busses/i2c-iop3xx.c
index 4c67c5d18f34..cdfe2a5c7d95 100644
--- a/drivers/i2c/busses/i2c-iop3xx.c
+++ b/drivers/i2c/busses/i2c-iop3xx.c
@@ -392,15 +392,20 @@ iop3xx_i2c_remove(struct platform_device *pdev)
 	struct i2c_algo_iop3xx_data *adapter_data =
 		(struct i2c_algo_iop3xx_data *)padapter->algo_data;
 	struct resource *res = platform_get_resource(pdev, IORESOURCE_MEM, 0);
-	unsigned long cr = __raw_readl(adapter_data->ioaddr + CR_OFFSET);
+	unsigned long cr;
+
+	i2c_del_adapter(padapter);
 
 	/*
 	 * Disable the actual HW unit
 	 */
+	cr = __raw_readl(adapter_data->ioaddr + CR_OFFSET);
 	cr &= ~(IOP3XX_ICR_ALD_IE | IOP3XX_ICR_BERR_IE |
 		IOP3XX_ICR_RXFULL_IE | IOP3XX_ICR_TXEMPTY_IE);
 	__raw_writel(cr, adapter_data->ioaddr + CR_OFFSET);
 
+	free_irq(platform_get_irq(pdev, 0), adapter_data);
+
 	iounmap(adapter_data->ioaddr);
 	release_mem_region(res->start, IOP3XX_I2C_IO_SIZE);
 	kfree(adapter_data);

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d14-097353870873

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

