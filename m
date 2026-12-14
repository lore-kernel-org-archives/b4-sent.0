From: Anubhav Gupta <anubhav.gupta@rubrik.com>
Date: Mon, 14 Dec 2026 18:33:33 +0000
Subject: [PATCH v3] serial: 8250: always disable IRQ during UART_BUG_TXEN
 startup test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-fix-uart-bug-txen-race-v3-1-0817ab67779c@rubrik.com>
X-B4-Tracking: v=1; b=H4sIAHw2IGsC/3WNyw6CMBQFf4V07TV9EBRX/odx0ZZbqEYwbWkwh
 H+3xZjoguVJ5szMxKOz6MmpmInDaL0d+jTEriC6k32LYJu0Cae8YpwKMHaCUboAamwhTNiDkxq
 Bqdo0pjxyrhVJ56fDRK7iy/Wz/ahuqEO2ZaKzPgzutZYjy9w3Um9FIgMGpawpFaVoDlSe3aicv
 e/18CC5EvmPh7FND08eRE21kYyiqf48y7K8AVZU0kUXAQAA
X-Change-ID: 20261203-fix-uart-bug-txen-race-1b9fdf4822cb
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 Peng Zhang <zhangpeng.00@bytedance.com>, stable@vger.kernel.org, 
 Anubhav Gupta <anubhav.gupta@rubrik.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797273212; l=2999;
 i=anubhav.gupta@rubrik.com; s=20261203; h=from:subject:message-id;
 bh=vnDs5dzhz2cBZeoMZK4/VVpo3dkSWanDOn8wP82lIq8=;
 b=6ffUGQ0QNH7A6yzlUitaeS5s87MmiRxAMccgU6of51TM+46fCl3pheowA8cEALhVuaMeJ1lfa
 w2f/FCPYOvDDsVb2TpeehOC9Gp2fSVQ9vH0fNy/TyNwl8kzPiyEk1QS
X-Developer-Key: i=anubhav.gupta@rubrik.com; a=ed25519;
 pk=SrvaJv28vz+1w046msUeF6SgDLZ6dshk9u9HNx0hy6g=
X-Endpoint-Received: by B4 Relay for anubhav.gupta@rubrik.com/20261203 with auth_id=1730
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

serial8250_initialize() runs serial8250_iir_txen_test() while port->irq
is already enabled. Because uart_port_lock_irqsave() only disables
interrupts on the local CPU, enabling UART_IER_THRI during the test can
fire port->irq on another CPU, where serial8250_default_handle_irq()
reads UART_IIR before taking port->lock and clears the pending interrupt.
The test then sees UART_IIR_NO_INT and falsely sets UART_BUG_TXEN.

On an Aspeed AST2500 eSPI virtual UART, falsely enabling UART_BUG_TXEN
causes writes to UART_TX before UART_IIR is read, which can leave the
edge-triggered IRQ stuck high and hang the serial console at boot.

Disable port->irq around the critical section in serial8250_initialize()
when port->irq is non-zero, matching commit 24b98e8664e1 ("serial: 8250:
always disable IRQ during THRE test") in serial8250_THRE_test().

Tested on a Supermicro X11DPT-B (Aspeed AST2500):
- Before fix: 146/10,000 false UART_BUG_TXEN flags in cross-CPU probe
  trials; 21/6,047 boots hit the race (14 hangs, vs. 0/6,026 normal
  boots).
- After fix: 0/30,000 false flags in probe trials; 0/10,118 hangs or
  false flags across warm and cold reboots (7,107 warm, 3,011 cold).

Fixes: 55d3b282b906 ("[PATCH] Serial: Mobility's 16550A ports need a helping hand")
Cc: stable@vger.kernel.org
Signed-off-by: Anubhav Gupta <anubhav.gupta@rubrik.com>
---
Changes in v3:
- Rewrite the commit message to be concise and readable.
- Link to v2: https://patch.msgid.link/20261211-fix-uart-bug-txen-race-v2-1-eec0cfa10ef6@rubrik.com

Changes in v2:
- Update Fixes: tag to 55d3b282b906 ("[PATCH] Serial: Mobility's 16550A
  ports need a helping hand") so affected pre-6.1 stable kernels (such
  as 5.15) are covered.
- Link to v1: https://patch.msgid.link/20261209-fix-uart-bug-txen-race-v1-1-4a900343d70a@rubrik.com
---
 drivers/tty/serial/8250/8250_port.c | 15 +++++++++++----
 1 file changed, 11 insertions(+), 4 deletions(-)

diff --git a/drivers/tty/serial/8250/8250_port.c b/drivers/tty/serial/8250/8250_port.c
index 36b2b0a2c0..7a5b5fd92a 100644
--- a/drivers/tty/serial/8250/8250_port.c
+++ b/drivers/tty/serial/8250/8250_port.c
@@ -2319,11 +2319,18 @@ static void serial8250_iir_txen_test(struct uart_port *port)
 
 static void serial8250_initialize(struct uart_port *port)
 {
-	guard(uart_port_lock_irqsave)(port);
-	serial_port_out(port, UART_LCR, UART_LCR_WLEN8);
+	if (port->irq)
+		disable_irq(port->irq);
+
+	scoped_guard(uart_port_lock_irqsave, port) {
+		serial_port_out(port, UART_LCR, UART_LCR_WLEN8);
+
+		serial8250_init_mctrl(port);
+		serial8250_iir_txen_test(port);
+	}
 
-	serial8250_init_mctrl(port);
-	serial8250_iir_txen_test(port);
+	if (port->irq)
+		enable_irq(port->irq);
 }
 
 int serial8250_do_startup(struct uart_port *port)

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261203-fix-uart-bug-txen-race-1b9fdf4822cb

Best regards,
--  
Anubhav Gupta <anubhav.gupta@rubrik.com>

