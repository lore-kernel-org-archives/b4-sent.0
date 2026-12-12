From: Suyuan Wang <shyckless@gmail.com>
Date: Sat, 12 Dec 2026 13:50:04 +0000
Subject: [PATCH wpan 1/2] ieee802154: adf7242: Undo a failed start and skip
 stop when not started
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-ieee802154-start-v1-1-ef74692a0b69@gmail.com>
References: <20261212-ieee802154-start-v1-0-ef74692a0b69@gmail.com>
In-Reply-To: <20261212-ieee802154-start-v1-0-ef74692a0b69@gmail.com>
To: alex.aring@gmail.com, michael.hennerich@analog.com, 
 miquel.raynal@bootlin.com
Cc: edumazet@kernel.org, linux-kernel@vger.kernel.org, kuba@kernel.org, 
 andrew+netdev@lunn.ch, linux-wpan@vger.kernel.org, pabeni@redhat.com, 
 netdev@vger.kernel.org, davem@davemloft.net
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797083404; l=2600;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=AxbYoCCiNYKaBfhehVwS9dpdoi6MXtfpcEefK3A5Xxc=;
 b=IXHOVKntZphz4jsjBdgZohgrFGjdWDeNqDmEu/Rmbl6DriG2W1+pKgg0bhX5pFao9PoiMLro2
 lbz0a9rcltrBMu2FJtRZOYZl67cfVgpMI0+gOP9zowO16FnUTaJuGIk
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

adf7242_start() enables the interrupt and sets FLAG_START before it
puts the radio into RX mode:

	enable_irq(lp->spi->irq);
	set_bit(FLAG_START, &lp->flags);

	return adf7242_cmd_rx(lp);

adf7242_cmd_rx() also queues the 400 ms RX calibration work before it
sends CMD_RC_RX. If sending that command fails, start() returns the
error with the interrupt enabled, the work queued and FLAG_START set.
When this happens while opening the interface, mac802154 does not call
adf7242_stop(), so these steps are never undone, and the next start
does a second enable_irq() on an already enabled interrupt.

Undo these steps when adf7242_cmd_rx() fails, in the same order as
adf7242_stop() and adf7242_xmit() do.

The scan code in mac802154 can also call stop() for a device that is
not started: the scan cleanup stops the device again after the scan
worker has already stopped it, or after a failed start. adf7242_stop()
then disables the interrupt a second time, and it stays disabled after
the next start. Return early from adf7242_stop() if FLAG_START is not
set.

Found with a static analysis tool and checked by hand.

Fixes: 7302b9d90117 ("ieee802154/adf7242: Driver for ADF7242 MAC IEEE802154")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/net/ieee802154/adf7242.c | 14 +++++++++++++-
 1 file changed, 13 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ieee802154/adf7242.c b/drivers/net/ieee802154/adf7242.c
index cc7ddc40020f..8f4ee8110430 100644
--- a/drivers/net/ieee802154/adf7242.c
+++ b/drivers/net/ieee802154/adf7242.c
@@ -697,19 +697,31 @@ static int adf7242_ed(struct ieee802154_hw *hw, u8 *level)
 static int adf7242_start(struct ieee802154_hw *hw)
 {
 	struct adf7242_local *lp = hw->priv;
+	int ret;
 
 	adf7242_cmd(lp, CMD_RC_PHY_RDY);
 	adf7242_clear_irqstat(lp);
 	enable_irq(lp->spi->irq);
 	set_bit(FLAG_START, &lp->flags);
 
-	return adf7242_cmd_rx(lp);
+	ret = adf7242_cmd_rx(lp);
+	if (ret) {
+		disable_irq(lp->spi->irq);
+		cancel_delayed_work_sync(&lp->work);
+		clear_bit(FLAG_START, &lp->flags);
+	}
+
+	return ret;
 }
 
 static void adf7242_stop(struct ieee802154_hw *hw)
 {
 	struct adf7242_local *lp = hw->priv;
 
+	/* Not started, or a failed start has already been undone */
+	if (!test_bit(FLAG_START, &lp->flags))
+		return;
+
 	disable_irq(lp->spi->irq);
 	cancel_delayed_work_sync(&lp->work);
 	adf7242_cmd(lp, CMD_RC_IDLE);

-- 
2.34.1

