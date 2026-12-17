From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 17 Dec 2026 18:34:24 +0000
Subject: [PATCH wpan v3 2/2] mac802154: Fix the cleanup after a failed
 start
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-wpan-v3-2-dd4004475a78@gmail.com>
References: <20261217-wpan-v3-0-dd4004475a78@gmail.com>
In-Reply-To: <20261217-wpan-v3-0-dd4004475a78@gmail.com>
To: miquel.raynal@bootlin.com, alex.aring@gmail.com
Cc: davem@davemloft.net, linux-wpan@vger.kernel.org, 
 michael.hennerich@analog.com, linux-kernel@vger.kernel.org, 
 pabeni@redhat.com, horms@kernel.org, kuba@kernel.org, edumazet@kernel.org, 
 netdev@vger.kernel.org, andrew+netdev@lunn.ch
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797532463; l=5393;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=DIBTufzqTOIudut3QiiWuY9kB6gU4JnkCpbXktUCt+w=;
 b=MR4ymTZ6hmp5zq//8mMhuJauz1RpSqFaX6alm92C2AXRHJUhEDYmfl8YnkW3WSFVElrNNFzzG
 mw03EaXkfJ5ByN+8zwjPn4x8RSrgvSjV/js2jDSllB/4tO+6mVf2r3U
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

at86rf230_start(), adf7242_start() and mcr20a_start() enable the
interrupt and then do more work that can fail. They return the error
with the interrupt still enabled. adf7242 also leaves its RX calibration
work queued.

mac802154 does not handle a failed start() the same way everywhere. When
the interface is opened, it returns the error and does not call stop().
The interrupt stays enabled, and the next start() enables it again. When
the scan worker restarts the device, the scan cleanup calls stop() after
the failed start().

Let start() clean up after itself when it fails, as atusb_start()
already does, and do not call stop() for it:

 - Clear local->started in drv_start() if start() fails, so that
   drv_stop() returns early.
 - Disable the interrupt on the error paths of the three drivers, and
   cancel the calibration work in adf7242.

Both parts are in one patch, because each of them alone would leave the
interrupt unbalanced when a restart fails during a scan.

Calling stop() from drv_start() instead would not be safe for at86rf230.
When its state change times out, at86rf230_start() returns while an
asynchronous recovery still uses lp->state, and at86rf230_stop() would
use the same object again right away.

Found with a static analysis tool and checked by hand.

Fixes: e6f7ed9dc116 ("at86rf230: add support for sleep state")
Fixes: 7302b9d90117 ("ieee802154/adf7242: Driver for ADF7242 MAC IEEE802154")
Fixes: 22e8860cf8f7 ("net: ieee802154: fix missing checks for regmap_update_bits")
Cc: stable@vger.kernel.org
Reviewed-by: Miquel Raynal <miquel.raynal@bootlin.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/net/ieee802154/adf7242.c   | 10 +++++++++-
 drivers/net/ieee802154/at86rf230.c |  7 ++++++-
 drivers/net/ieee802154/mcr20a.c    |  8 ++++++--
 include/net/mac802154.h            |  2 ++
 net/mac802154/driver-ops.h         |  4 ++++
 5 files changed, 27 insertions(+), 4 deletions(-)

diff --git a/drivers/net/ieee802154/adf7242.c b/drivers/net/ieee802154/adf7242.c
index cc7ddc40020f..47e71788b1ed 100644
--- a/drivers/net/ieee802154/adf7242.c
+++ b/drivers/net/ieee802154/adf7242.c
@@ -697,13 +697,21 @@ static int adf7242_ed(struct ieee802154_hw *hw, u8 *level)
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
diff --git a/drivers/net/ieee802154/at86rf230.c b/drivers/net/ieee802154/at86rf230.c
index f1adca942e3d..416ed8e210d8 100644
--- a/drivers/net/ieee802154/at86rf230.c
+++ b/drivers/net/ieee802154/at86rf230.c
@@ -913,11 +913,16 @@ static int
 at86rf230_start(struct ieee802154_hw *hw)
 {
 	struct at86rf230_local *lp = hw->priv;
+	int ret;
 
 	at86rf230_awake(lp);
 	enable_irq(lp->spi->irq);
 
-	return at86rf230_sync_state_change(lp, STATE_RX_AACK_ON);
+	ret = at86rf230_sync_state_change(lp, STATE_RX_AACK_ON);
+	if (ret)
+		disable_irq(lp->spi->irq);
+
+	return ret;
 }
 
 static void
diff --git a/drivers/net/ieee802154/mcr20a.c b/drivers/net/ieee802154/mcr20a.c
index d7e076397550..7d4a7f8f6e07 100644
--- a/drivers/net/ieee802154/mcr20a.c
+++ b/drivers/net/ieee802154/mcr20a.c
@@ -533,16 +533,20 @@ mcr20a_start(struct ieee802154_hw *hw)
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
 
 	return 0;
+
+err_disable_irq:
+	disable_irq(lp->spi->irq);
+	return ret;
 }
 
 static void
diff --git a/include/net/mac802154.h b/include/net/mac802154.h
index d72006a85f02..5aa5de396ebc 100644
--- a/include/net/mac802154.h
+++ b/include/net/mac802154.h
@@ -134,6 +134,8 @@ enum ieee802154_hw_flags {
  *
  * start: Handler that 802.15.4 module calls for device initialization.
  *	  This function is called before the first interface is attached.
+ *	  If it fails, it must undo what it did, because stop is
+ *	  not called after a failed start.
  *
  * stop:  Handler that 802.15.4 module calls for device cleanup.
  *	  This function is called after the last interface is removed.
diff --git a/net/mac802154/driver-ops.h b/net/mac802154/driver-ops.h
index 1f5fe1df3e10..4e6c5c6d920e 100644
--- a/net/mac802154/driver-ops.h
+++ b/net/mac802154/driver-ops.h
@@ -209,6 +209,10 @@ static inline int drv_start(struct ieee802154_local *local,
 	smp_mb();
 	ret = local->ops->start(&local->hw);
 	trace_802154_drv_return_int(local, ret);
+	/* A failed start() cleans up after itself, do not call stop() for it */
+	if (ret)
+		local->started = false;
+
 	return ret;
 }
 

-- 
2.34.1

