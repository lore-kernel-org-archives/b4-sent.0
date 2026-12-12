From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:33:18 +0100
Subject: [PATCH 1/2] i2c: aspeed: clear bus->msgs under lock on transfer
 timeout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-i2c-aspeed-v1-1-eb797754ee51@microsoft.com>
References: <20261212-i2c-aspeed-v1-0-eb797754ee51@microsoft.com>
In-Reply-To: <20261212-i2c-aspeed-v1-0-eb797754ee51@microsoft.com>
To: Ryan Chen <ryan_chen@aspeedtech.com>, 
 Benjamin Herrenschmidt <benh@kernel.crashing.org>, 
 Joel Stanley <joel@jms.id.au>, Andi Shyti <andi.shyti@kernel.org>, 
 Andrew Jeffery <andrew@codeconstruct.com.au>, 
 Billy Tsai <billy_tsai@aspeedtech.com>
Cc: Brendan Higgins <brendan.higgins@linux.dev>, 
 Tommy Huang <tommy_huang@aspeedtech.com>, linux-i2c@vger.kernel.org, 
 openbmc@lists.ozlabs.org, linux-arm-kernel@lists.infradead.org, 
 linux-aspeed@lists.ozlabs.org, linux-kernel@vger.kernel.org, 
 Felix Marti <felixmarti@microsoft.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797068000; l=5516;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=QT+M6yzdZ6Bye4P/e56eY6dKR/NQuL0J46t9bUTqn8M=;
 b=RyBIpSALfcPRrocly6TwjIM5em0vQFgZJB2OgMmBIXRBfMoKwrNjHJMF//wltlArSS69zbaeK
 2FcaoT8XPh9DTFC3dB84fLpd4PVQi/NfDpM+BWVBAd2ybz7NJX80YEs
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Callers such as i2c_smbus_xfer_emulated() allocate their i2c_msg array
and data buffers on the kernel stack. When wait_for_completion_timeout()
expires in aspeed_i2c_master_xfer(), bus->msgs is left pointing at the
caller's stack frame while bus recovery or controller reset runs
unlocked, and bus->master_state is only cleared when it equals
ASPEED_I2C_MASTER_PENDING. A racing interrupt on another CPU before
recovery/reset masks interrupts can therefore dereference bus->msgs
after aspeed_i2c_master_xfer() returns -ETIMEDOUT. In addition,
aspeed_i2c_recover_bus() issues ASPEED_I2CD_M_STOP_CMD when bus->msgs is
NULL (both at transfer start and after timeout), which previously hit
the !bus->msgs error path in aspeed_i2c_master_irq() instead of
completing bus->cmd_complete.

Acquire bus->lock first on timeout; if an IRQ already completed the
transfer (bus->msgs == NULL), return bus->master_xfer_result directly.
Otherwise clear bus->msgs, bus->msgs_index, bus->msgs_count,
bus->master_state, and bus->cmd_err under bus->lock, mask any armed
master command bits before running bus recovery or controller reset, and
allow ASPEED_I2C_MASTER_STOP to complete bus->cmd_complete when
bus->msgs is NULL.

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5) during OpenBMC AST2600 I2C timeout
debugging; the cross-CPU timeout-vs-IRQ race window was not triggered
directly, and the patch was compile-tested (W=1) on i2c/i2c-fixes and
regression-tested on 1e78a080.i2c under 2-SMP qemu-system-arm (-M
ast2600-evb, CONFIG_PROVE_LOCKING=y; no physical AST2400/AST2500/AST2600
silicon attached) using a loadable module inducing timeouts via
disable_irq().

Fixes: f327c686d3ba ("i2c: aspeed: added driver for Aspeed I2C")
Fixes: fee465150b45 ("i2c: aspeed: Reset the i2c controller when timeout occurs")
Cc: stable@vger.kernel.org
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/i2c/busses/i2c-aspeed.c | 59 +++++++++++++++++++++++++++++------------
 1 file changed, 42 insertions(+), 17 deletions(-)

diff --git a/drivers/i2c/busses/i2c-aspeed.c b/drivers/i2c/busses/i2c-aspeed.c
index 0ff95416fcf1..22732409c658 100644
--- a/drivers/i2c/busses/i2c-aspeed.c
+++ b/drivers/i2c/busses/i2c-aspeed.c
@@ -458,16 +458,14 @@ static u32 aspeed_i2c_master_irq(struct aspeed_i2c_bus *bus, u32 irq_status)
 		goto out_no_complete;
 
 	/* We are in an invalid state; reset bus to a known state. */
-	if (!bus->msgs) {
+	if (!bus->msgs && bus->master_state != ASPEED_I2C_MASTER_STOP) {
 		dev_err(bus->dev, "bus in unknown state. irq_status: 0x%x\n",
 			irq_status);
 		bus->cmd_err = -EIO;
-		if (bus->master_state != ASPEED_I2C_MASTER_STOP &&
-		    bus->master_state != ASPEED_I2C_MASTER_INACTIVE)
-			aspeed_i2c_do_stop(bus);
+		aspeed_i2c_do_stop(bus);
 		goto out_no_complete;
 	}
-	msg = &bus->msgs[bus->msgs_index];
+	msg = bus->msgs ? &bus->msgs[bus->msgs_index] : NULL;
 
 	/*
 	 * START is a special case because we still have to handle a subsequent
@@ -714,27 +712,50 @@ static int aspeed_i2c_master_xfer(struct i2c_adapter *adap,
 						bus->adap.timeout);
 
 	if (time_left == 0) {
+		enum aspeed_i2c_master_state orig_state;
+		bool do_recover;
+		u32 cmd_reg;
+
+		/*
+		 * Clear bus->msgs and reset master_state under bus->lock first
+		 * so a racing IRQ on another CPU cannot dereference the
+		 * caller's stack-allocated msgs[] after we return. If an IRQ
+		 * already completed the transfer in the race window, return
+		 * its result directly.
+		 */
+		spin_lock_irqsave(&bus->lock, flags);
+		if (!bus->msgs) {
+			int res = bus->master_xfer_result;
+
+			spin_unlock_irqrestore(&bus->lock, flags);
+			return res;
+		}
+		orig_state = bus->master_state;
+		bus->msgs = NULL;
+		bus->msgs_index = 0;
+		bus->msgs_count = 0;
+		bus->master_state = ASPEED_I2C_MASTER_INACTIVE;
+		bus->cmd_err = 0;
+		cmd_reg = readl(bus->base + ASPEED_I2C_CMD_REG);
+		if (orig_state != ASPEED_I2C_MASTER_PENDING &&
+		    (cmd_reg & ASPEED_I2CD_MASTER_CMDS_MASK))
+			writel(cmd_reg & ~ASPEED_I2CD_MASTER_CMDS_MASK,
+			       bus->base + ASPEED_I2C_CMD_REG);
+
 		/*
 		 * In a multi-master setup, if a timeout occurs, attempt
 		 * recovery. But if the bus is idle, we still need to reset the
 		 * i2c controller to clear the remaining interrupts.
 		 */
-		if (bus->multi_master &&
-		    (readl(bus->base + ASPEED_I2C_CMD_REG) &
-		     ASPEED_I2CD_BUS_BUSY_STS))
+		do_recover = bus->multi_master &&
+			     (cmd_reg & ASPEED_I2CD_BUS_BUSY_STS);
+		spin_unlock_irqrestore(&bus->lock, flags);
+
+		if (do_recover)
 			aspeed_i2c_recover_bus(bus);
 		else
 			aspeed_i2c_reset(bus);
 
-		/*
-		 * If timed out and the state is still pending, drop the pending
-		 * master command.
-		 */
-		spin_lock_irqsave(&bus->lock, flags);
-		if (bus->master_state == ASPEED_I2C_MASTER_PENDING)
-			bus->master_state = ASPEED_I2C_MASTER_INACTIVE;
-		spin_unlock_irqrestore(&bus->lock, flags);
-
 		return -ETIMEDOUT;
 	}
 
@@ -970,6 +991,10 @@ static int aspeed_i2c_reset(struct aspeed_i2c_bus *bus)
 	/* Disable and ack all interrupts. */
 	writel(0, bus->base + ASPEED_I2C_INTR_CTRL_REG);
 	writel(0xffffffff, bus->base + ASPEED_I2C_INTR_STS_REG);
+	bus->msgs = NULL;
+	bus->msgs_index = 0;
+	bus->msgs_count = 0;
+	bus->master_state = ASPEED_I2C_MASTER_INACTIVE;
 
 	ret = aspeed_i2c_init(bus, pdev);
 

-- 
Git-157)

