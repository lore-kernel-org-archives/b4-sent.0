From: Anubhav Gupta <anubhav.gupta@rubrik.com>
Date: Fri, 11 Dec 2026 04:50:30 +0000
Subject: [PATCH v2] serial: 8250: always disable IRQ during UART_BUG_TXEN
 startup test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-fix-uart-bug-txen-race-v2-1-eec0cfa10ef6@rubrik.com>
X-B4-Tracking: v=1; b=H4sIABWBG2sC/3WNQQ6CMBBFr0Jm7Zi2EBVX3sOwaMsA1Qhk2hIM4
 e4WjEuXL3n/vwU8sSMP12wBpsl5N/QJ1CED2+m+JXR1YlBCnaQSOTZuxqg5oIkthpl6ZG0JpSm
 buikuSlkDaTwyJXM/vldf9tE8yIbtbTM658PA7708yc37Rcp/kUmixEKXQuRFXp+FvnE07J5HO
 7ygWtf1AyUCC8rPAAAA
X-Change-ID: 20261203-fix-uart-bug-txen-race-1b9fdf4822cb
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 Peng Zhang <zhangpeng.00@bytedance.com>, stable@vger.kernel.org, 
 Anubhav Gupta <anubhav.gupta@rubrik.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796964629; l=4777;
 i=anubhav.gupta@rubrik.com; s=20261203; h=from:subject:message-id;
 bh=hfoi1NjwT234MgUifBWu5qRY2Sb/UVaeUm61atPKia4=;
 b=r7Hbla5iuhdn1OywwTH8c6FhLlL75KIQsIKS6gQFe5N6nmEzx8uSkGgp+JPxQr5eOr1F3xOxi
 4/I5aoIp76PCZC3UZB5Db8+oCRtfsw9umoIUSptApAs1woaNmgWmYSI
X-Developer-Key: i=anubhav.gupta@rubrik.com; a=ed25519;
 pk=SrvaJv28vz+1w046msUeF6SgDLZ6dshk9u9HNx0hy6g=
X-Endpoint-Received: by B4 Relay for anubhav.gupta@rubrik.com/20261203 with auth_id=1730
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 55d3b282b906 ("[PATCH] Serial: Mobility's 16550A ports need a
helping hand") added the UART_BUG_TXEN startup self-test at a point
where port->irq is already registered and enabled. Commit 24b98e8664e1
("serial: 8250: always disable IRQ during THRE test") later added
unconditional disable_irq(port->irq) / enable_irq() around
serial8250_THRE_test() because the live interrupt handler races with
the test's UART_IIR reads on SMP systems.

However, the second startup self-test immediately below it --
serial8250_iir_txen_test(), called from serial8250_initialize() --
toggles UART_IER_THRI and reads UART_IIR in the exact same way without
disabling port->irq:

	serial_port_out(port, UART_IER, UART_IER_THRI);
	lsr_temt = serial_port_in(port, UART_LSR) & UART_LSR_TEMT;
	iir_noint = serial_port_in(port, UART_IIR) & UART_IIR_NO_INT;
	serial_port_out(port, UART_IER, 0);

guard(uart_port_lock_irqsave)(port) only disables interrupts on the CPU
calling open(), while serial8250_default_handle_irq() on the IRQ-owning
CPU reads UART_IIR before acquiring port->lock:

	iir = serial_port_in(port, UART_IIR);
	ret = serial8250_handle_irq(port, iir);

When open() runs on a CPU other than the IRQ owner, enabling
UART_IER_THRI legitimately asserts THRE and fires port->irq. If the
IRQ-owning CPU executes its lockless serial_port_in(port, UART_IIR)
before the startup CPU reads UART_IIR, that read clears the pending
THRE interrupt in hardware (0xc2 -> 0xc1). The startup CPU then reads
UART_IIR_NO_INT (0xc1) with UART_LSR_TEMT (0x60) and falsely sets
up->bugs |= UART_BUG_TXEN while the port remains open (for /dev/console,
the remainder of the boot).

While spurious UART_BUG_THRE merely arms a backup timer, spurious
UART_BUG_TXEN is fatal on Supermicro X11DPT-B servers with an Aspeed
AST2500 eSPI virtual UART (ttyS1, 0x2f8, IRQ 3): writing THR before
UART_IIR is read (1,039 / 100,000 [1.04%] guaranteed write-first bursts;
1,872 / 300,000 across all UART_BUG_TXEN test arms, 100% with internal
IIR=0xc2 pending, vs. 0 / 150,000 in normal read-first mode) leaves the
edge-triggered eSPI Virtual Wire stuck HIGH, permanently silencing IRQ 3
and blocking PID 1 once the 4 KB console xmit buffer fills.

Empirical hardware verification on Supermicro X11DPT-B / AST2500:
  - Startup probe (different CPU, IRQ 3 enabled): 146 / 10,000 (1.46%)
  - Startup probe (same CPU as IRQ 3):              0 / 10,000 (0.000%)
  - Startup probe (with IRQ 3 disabled):            0 / 30,000 (0.000%)
  - Full OS reboots (unpatched, normal mode):       0 /  6,026 hangs
  - Full OS reboots (UART_BUG_TXEN, nat + forced): 79 /    136 hangs
  - Full OS reboots (patched, warm + cold soak):    0 / 10,118 hangs
    and 0 / 10,118 false UART_BUG_TXEN flags (7,107 warm + 3,011 cold).

Guard the scoped_guard(uart_port_lock_irqsave, port) block in
serial8250_initialize() with disable_irq(port->irq) / enable_irq() when
port->irq is non-zero (since serial8250_initialize() also runs for
polled ports with port->irq == 0), matching serial8250_THRE_test() in
sleepable open() context.

Fixes: 55d3b282b906 ("[PATCH] Serial: Mobility's 16550A ports need a helping hand")
Cc: stable@vger.kernel.org
Signed-off-by: Anubhav Gupta <anubhav.gupta@rubrik.com>
---
Changes in v2:
- Update Fixes: tag to 55d3b282b906 ("[PATCH] Serial: Mobility's 16550A
  ports need a helping hand") and adjust the opening paragraph so
  affected pre-6.1 stable kernels (such as 5.15) are covered.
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

