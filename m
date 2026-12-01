From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:19:52 +0400
Subject: [PATCH] serial: mvebu-uart: do not leave a stale port behind when
 probe fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-v08b-v1-1-add40eb9ffee@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwND3TIDiyRdg7SUNJNEU5NUSxMjJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tANy0YnJoAAAA
X-Change-ID: 20261201-v08b-0fdf4a54e942
To: =?utf-8?q?Pali_Roh=C3=A1r?= <pali@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, 
 Gregory CLEMENT <gregory.clement@bootlin.com>, 
 Miquel Raynal <miquel.raynal@bootlin.com>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152795; l=2935;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=hKFKLyOxXa02gr/ViPodTNtl4WVBnUGrRA4m1FKUpdY=;
 b=Y8yKGqr0GI+tLlclPv/1542tL4u7Sfmw3DNZnAZ4cEJ9WRWtAr5kaLNYv9lxZKs+dOHX1WEOb
 iUq2nWAlzOwAWAguXwjAXAEPM8xDcHBRy57UE0j2ftixlMgQtBJSsYm
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mvebu_uart_probe() stores the devm mapping in mvebu_uart_ports[] before
it gets the clock and the interrupts. If one of them fails or defers,
devres unmaps the registers and frees the private data, but the static
port keeps membase, mapbase and private_data.

mvebu_uart_console_setup() only checks membase and mapbase. When
another port registers the console first, for example with
console=ttyMV1 and ttyMV1 still waiting for its clock, the setup
callback uses the stale port and accesses the unmapped registers.

Keep the mapping in a local variable and store it in the port only
after the last step that can fail before uart_add_one_port().

Fixes: 68a0db1d7da2 ("serial: mvebu-uart: add function to change baudrate")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
The static port array keeps pointers into devm memory after a failed
or deferred probe. This patch only moves the assignment of membase and
mapbase. It is independent of my earlier clock patch for this driver
and applies with or without it.

I noticed this while working on "serial: mvebu-uart: disable the clock
when probe fails":
https://lore.kernel.org/r/20261129-s2p-v08-v1-1-342b7170e692@mbzuai.ac.ae
The Sashiko review pointed at it. With the help of an AI coding
assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.
---
 drivers/tty/serial/mvebu-uart.c | 11 +++++++----
 1 file changed, 7 insertions(+), 4 deletions(-)

diff --git a/drivers/tty/serial/mvebu-uart.c b/drivers/tty/serial/mvebu-uart.c
index 8a61517d81f2..9f59fa5a706e 100644
--- a/drivers/tty/serial/mvebu-uart.c
+++ b/drivers/tty/serial/mvebu-uart.c
@@ -868,6 +868,7 @@ static int mvebu_uart_probe(struct platform_device *pdev)
 {
 	const struct of_device_id *match = of_match_device(mvebu_uart_of_match,
 							   &pdev->dev);
+	void __iomem *base;
 	struct uart_port *port;
 	struct mvebu_uart *mvuart;
 	struct resource *reg;
@@ -908,10 +909,9 @@ static int mvebu_uart_probe(struct platform_device *pdev)
 	port->irq        = 0;
 	port->irqflags   = 0;
 
-	port->membase = devm_platform_get_and_ioremap_resource(pdev, 0, &reg);
-	if (IS_ERR(port->membase))
-		return PTR_ERR(port->membase);
-	port->mapbase    = reg->start;
+	base = devm_platform_get_and_ioremap_resource(pdev, 0, &reg);
+	if (IS_ERR(base))
+		return PTR_ERR(base);
 
 	mvuart = devm_kzalloc_obj(&pdev->dev, struct mvebu_uart);
 	if (!mvuart)
@@ -966,6 +966,9 @@ static int mvebu_uart_probe(struct platform_device *pdev)
 		mvuart->irq[UART_TX_IRQ] = irq;
 	}
 
+	port->membase = base;
+	port->mapbase = reg->start;
+
 	/* UART Soft Reset*/
 	writel(CTRL_SOFT_RST, port->membase + UART_CTRL(port));
 	udelay(1);

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261201-v08b-0fdf4a54e942

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

