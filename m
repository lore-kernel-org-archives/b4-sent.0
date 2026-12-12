From: Suyuan Wang <shyckless@gmail.com>
Date: Sat, 12 Dec 2026 13:50:05 +0000
Subject: [PATCH wpan 2/2] ieee802154: mcr20a: Undo a failed start and skip
 stop when not started
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-ieee802154-start-v1-2-ef74692a0b69@gmail.com>
References: <20261212-ieee802154-start-v1-0-ef74692a0b69@gmail.com>
In-Reply-To: <20261212-ieee802154-start-v1-0-ef74692a0b69@gmail.com>
To: alex.aring@gmail.com, michael.hennerich@analog.com, 
 miquel.raynal@bootlin.com
Cc: edumazet@kernel.org, linux-kernel@vger.kernel.org, kuba@kernel.org, 
 andrew+netdev@lunn.ch, linux-wpan@vger.kernel.org, pabeni@redhat.com, 
 netdev@vger.kernel.org, davem@davemloft.net
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797083404; l=2871;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=Q6jx3fFt/cDhe65EroY1D5+DHxl+A9skCk8dn4+nuHw=;
 b=tzpMlzrfDdHJ4MrDTkY628a84G7kq6axThj4beiPMuOkWXEkr81eTllVeAQn5C/uXvq9fyp8j
 s3V2a6s5ExWAn5+S5P2iIhQssZhF3E15dy+7xrQaCZppV/uhcQ8u+mi
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

mcr20a_start() enables the interrupt and then does two more register
updates. If one of them fails, it returns the error with the interrupt
still enabled:

	enable_irq(lp->spi->irq);

	ret = regmap_update_bits(lp->regmap_dar, DAR_PHY_CTRL2,
				 DAR_PHY_CTRL2_SEQMSK, 0x0);
	if (ret < 0)
		return ret;

When this happens while opening the interface, mac802154 does not call
mcr20a_stop(), so the enable_irq() is never balanced. The next start
then enables an already enabled interrupt.

Disable the interrupt again on these error paths.

The scan code in mac802154 can also call stop() for a device that is
not started: the scan cleanup stops the device again after the scan
worker has already stopped it, or after a failed start. mcr20a_stop()
then disables the interrupt a second time, and it stays disabled after
the next start. Record a successful start and return early from
mcr20a_stop() if the device is not started.

Found with a static analysis tool and checked by hand.

Fixes: 22e8860cf8f7 ("net: ieee802154: fix missing checks for regmap_update_bits")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/net/ieee802154/mcr20a.c | 16 ++++++++++++++--
 1 file changed, 14 insertions(+), 2 deletions(-)

diff --git a/drivers/net/ieee802154/mcr20a.c b/drivers/net/ieee802154/mcr20a.c
index d7e076397550..adee96cb6ef3 100644
--- a/drivers/net/ieee802154/mcr20a.c
+++ b/drivers/net/ieee802154/mcr20a.c
@@ -403,6 +403,8 @@ struct mcr20a_local {
 	u8 *buf;
 
 	bool is_tx;
+	/* the interrupt was enabled by a successful start() */
+	bool started;
 
 	/* for writing tx buffer */
 	struct spi_message tx_buf_msg;
@@ -533,16 +535,21 @@ mcr20a_start(struct ieee802154_hw *hw)
 	ret = regmap_update_bits(lp->regmap_dar, DAR_PHY_CTRL2,
 				 DAR_PHY_CTRL2_SEQMSK, 0x0);
 	if (ret < 0)
-		return ret;
+		goto err_disable_irq;
 
 	/* Start the RX sequence */
 	dev_dbg(printdev(lp), "start the RX sequence\n");
 	ret = regmap_update_bits(lp->regmap_dar, DAR_PHY_CTRL1,
 				 DAR_PHY_CTRL1_XCVSEQ_MASK, MCR20A_XCVSEQ_RX);
 	if (ret < 0)
-		return ret;
+		goto err_disable_irq;
 
+	lp->started = true;
 	return 0;
+
+err_disable_irq:
+	disable_irq(lp->spi->irq);
+	return ret;
 }
 
 static void
@@ -552,12 +559,17 @@ mcr20a_stop(struct ieee802154_hw *hw)
 
 	dev_dbg(printdev(lp), "%s\n", __func__);
 
+	/* Not started, or a failed start has already been undone */
+	if (!lp->started)
+		return;
+
 	/* stop all running sequence */
 	regmap_update_bits(lp->regmap_dar, DAR_PHY_CTRL1,
 			   DAR_PHY_CTRL1_XCVSEQ_MASK, MCR20A_XCVSEQ_IDLE);
 
 	/* disable irq */
 	disable_irq(lp->spi->irq);
+	lp->started = false;
 }
 
 static int

-- 
2.34.1

