In-Reply-To: <20261222-smooth-sly-cassowary-01d89c-mkl@pengutronix.de>
References: <20261222-smooth-sly-cassowary-01d89c-mkl@pengutronix.de>
From: Peng Shun <pengshun2007@gmail.com>
Date: Tue, 22 Dec 2026 20:53:02 +0800
Subject: [PATCH] can: flexcan: read ESR only once per IRQ handler
To: Marc Kleine-Budde <mkl@pengutronix.de>
Cc: Vincent Mailhol <mailhol@kernel.org>, 
 Angelo Dureghello <angelo@kernel-space.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, kernel@pengutronix.de, 
 linux-can@vger.kernel.org, devicetree@vger.kernel.org, 
 Ciprian Marian Costea <ciprianmarian.costea@oss.nxp.com>, 
 Haibo Chen <haibo.chen@nxp.com>, 
 Enric Balletbo i Serra <eballetb@redhat.com>
Message-ID: <179794398253.1828896.9113415542735178329.flexcan-esr@gmail.com>
X-Mailer: b4 0.15.2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797943999; l=5104;
 i=pengshun2007@gmail.com; h=from:subject:message-id;
 bh=euiqjZN2VOvEqIS6uB1mfQvS1cYscvEVXnnBpta/IBA=;
 b=ytM60vTCsXfhCe5QhVwA4zt1ZX5xyOGMRJSZGCHofO5T5E0wnwYJ9exuAY9OToMCGh3dPoWRl
 alsQCf4+b1JAZLcXekeyq0no3WrBGZtk74JhqmFjt7i6bZLtmpTFHty
X-Developer-Key: i=pengshun2007@gmail.com; a=ed25519;
 pk=PcxB1P611n3ND8UiPiuKGNas9VBq2nchxephyca3YYk=
X-Endpoint-Received: by B4 Relay for pengshun2007@gmail.com/default with auth_id=1927
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The bus error status bits in ESR (FLEXCAN_ESR_ERR_BUS) are cleared
on read.

In flexcan_irq(), flexcan_do_state() is called before
flexcan_do_berr(), and both helpers read ESR independently. The
first read clears the bus error bits before flexcan_do_berr() can
inspect them.

FLEXCAN_ESR_ERR_INT remains set, so flexcan_do_berr() acknowledges
the interrupt and returns IRQ_HANDLED. However, the bus error bits
are already cleared, causing flexcan_irq_bus_err() to be skipped
even when bus error reporting is enabled.

Read ESR once in each IRQ handler that needs it and pass the value
to flexcan_do_state() and flexcan_do_berr() as appropriate.

This also avoids a second ESR read in flexcan_irq_berr() when
FLEXCAN_QUIRK_BROKEN_PERR_STATE is set.

Link: https://lore.kernel.org/all/CAAYdFTeaWLKq+=aJaPki8iioubmrCwpWpfxfSjmfA5UUnO_whA@mail.gmail.com/
Signed-off-by: Peng Shun <pengshun2007@gmail.com>
---
Hi Marc,

This is incremental to v8 1/6.

I tested this on a SpacemiT K3 with the driver built as an external
module against the vendor kernel (6.18.3-generic). I registered the
combined handler on both IRQ lines. Only the error IRQ fired.

At 50 kbit/s with berr-reporting enabled, I got the following
results:

                         IRQs    BIT0 error frames
Before patch 1/6           32                   32
With patch 1/6             32                    0
With this change           32                   32

I ran each test twice with identical results. Warning, passive and
bus-off were reported correctly in all runs.

The new flexcan_irq_esr() in patch 5/6 will also need to pass the
same ESR value to both helpers.

As Sashiko pointed out, on platforms with separate BOFF and error
IRQs, flexcan_irq_boff() could still clear the bus error bits before
flexcan_irq_berr() sees them. This patch doesn't address that case.

OpenAI Codex helped with the test setup, provided a reference
implementation, reviewed my changes and helped refine the commit
message.

Thanks,
Peng Shun

 drivers/net/can/flexcan/flexcan-core.c | 26 +++++++++++++-------------
 1 file changed, 13 insertions(+), 13 deletions(-)

diff --git a/drivers/net/can/flexcan/flexcan-core.c b/drivers/net/can/flexcan/flexcan-core.c
index 11045496fcdc..8d28b242b803 100644
--- a/drivers/net/can/flexcan/flexcan-core.c
+++ b/drivers/net/can/flexcan/flexcan-core.c
@@ -1144,14 +1144,11 @@ static irqreturn_t flexcan_do_mb(struct net_device *dev)
 }
 
 /* Process bus error events */
-static irqreturn_t flexcan_do_berr(struct net_device *dev)
+static irqreturn_t flexcan_do_berr(struct net_device *dev, u32 reg_esr)
 {
 	struct flexcan_priv *priv = netdev_priv(dev);
 	struct flexcan_regs __iomem *regs = priv->regs;
 	irqreturn_t handled = IRQ_NONE;
-	u32 reg_esr;
-
-	reg_esr = priv->read(&regs->esr);
 
 	/* ACK bus error interrupt source */
 	if (reg_esr & FLEXCAN_ESR_ERR_INT) {
@@ -1168,16 +1165,13 @@ static irqreturn_t flexcan_do_berr(struct net_device *dev)
 }
 
 /* Process device state change events */
-static irqreturn_t flexcan_do_state(struct net_device *dev)
+static irqreturn_t flexcan_do_state(struct net_device *dev, u32 reg_esr)
 {
 	struct flexcan_priv *priv = netdev_priv(dev);
 	struct flexcan_regs __iomem *regs = priv->regs;
 	irqreturn_t handled = IRQ_NONE;
-	u32 reg_esr;
 	enum can_state last_state = priv->can.state;
 
-	reg_esr = priv->read(&regs->esr);
-
 	/* ACK state change and wake IRQ sources */
 	if (reg_esr & (FLEXCAN_ESR_ERR_STATE | FLEXCAN_ESR_WAK_INT)) {
 		handled = IRQ_HANDLED;
@@ -1238,10 +1232,14 @@ static irqreturn_t flexcan_irq(int irq, void *dev_id)
 	struct net_device *dev = dev_id;
 	struct flexcan_priv *priv = netdev_priv(dev);
 	irqreturn_t handled;
+	u32 reg_esr;
 
 	handled = flexcan_do_mb(dev);
-	handled |= flexcan_do_state(dev);
-	handled |= flexcan_do_berr(dev);
+
+	/* Bus error bits of ESR are cleared on read */
+	reg_esr = priv->read(&priv->regs->esr);
+	handled |= flexcan_do_state(dev, reg_esr);
+	handled |= flexcan_do_berr(dev, reg_esr);
 
 	if (handled)
 		can_rx_offload_irq_finish(&priv->offload);
@@ -1269,12 +1267,13 @@ static irqreturn_t flexcan_irq_berr(int irq, void *dev_id)
 {
 	struct net_device *dev = dev_id;
 	struct flexcan_priv *priv = netdev_priv(dev);
+	u32 reg_esr = priv->read(&priv->regs->esr);
 	irqreturn_t handled;
 
-	handled = flexcan_do_berr(dev);
+	handled = flexcan_do_berr(dev, reg_esr);
 
 	if (priv->devtype_data.quirks & FLEXCAN_QUIRK_BROKEN_PERR_STATE)
-		handled |= flexcan_do_state(dev);
+		handled |= flexcan_do_state(dev, reg_esr);
 
 	if (handled)
 		can_rx_offload_irq_finish(&priv->offload);
@@ -1287,9 +1286,10 @@ static irqreturn_t flexcan_irq_boff(int irq, void *dev_id)
 {
 	struct net_device *dev = dev_id;
 	struct flexcan_priv *priv = netdev_priv(dev);
+	u32 reg_esr = priv->read(&priv->regs->esr);
 	irqreturn_t handled;
 
-	handled = flexcan_do_state(dev);
+	handled = flexcan_do_state(dev, reg_esr);
 
 	if (handled)
 		can_rx_offload_irq_finish(&priv->offload);

