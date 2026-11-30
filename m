From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:57:17 +0400
Subject: [PATCH 1/2] serial: pic32_uart: do not free an IRQ that failed to
 be requested
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-v02-v1-1-3d50322ceb25@mbzuai.ac.ae>
References: <20261201-s2p-v02-v1-0-3d50322ceb25@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-v02-v1-0-3d50322ceb25@mbzuai.ac.ae>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, Alan Cox <alan@linux.intel.com>, 
 Joshua Henderson <joshua.henderson@microchip.com>, 
 Ralf Baechle <ralf@linux-mips.org>, 
 Andrei Pistirica <andrei.pistirica@microchip.com>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079439; l=1870;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=yG4erdoRW+uompUnGP01KJtFw8Ymx1HfL0tKStlh7qI=;
 b=SJo9ZtxL2d8P18AJy3LKbloyUtNXbISU4f+rFDC6XngSQr+Efsa4WyPxFUv6W9x7zhVKkIwC8
 7dooTYcXv1rDmDqCOMwaKP3UY8NiWjWS93UmfMFoDpf9PY0vkHE0K5U
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When one of the three request_irq() calls in pic32_uart_startup()
fails, the error path jumps to the label that frees that same IRQ:
out_f after the fault IRQ, out_r after the RX IRQ and out_t after the
TX IRQ. free_irq() then finds no action for the port and warns
"Trying to free already-free IRQ".

Jump past the free_irq() of the IRQ that was not requested and only
free its name.

Fixes: 157b9394709e ("serial: pic32_uart: Add PIC32 UART driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 drivers/tty/serial/pic32_uart.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/drivers/tty/serial/pic32_uart.c b/drivers/tty/serial/pic32_uart.c
index a645b646bf8d..6c8874e50fa4 100644
--- a/drivers/tty/serial/pic32_uart.c
+++ b/drivers/tty/serial/pic32_uart.c
@@ -498,7 +498,7 @@ static int pic32_uart_startup(struct uart_port *port)
 		dev_err(port->dev, "%s: request irq(%d) err! ret:%d name:%s\n",
 			__func__, sport->irq_fault, ret,
 			pic32_uart_type(port));
-		goto out_f;
+		goto out_f_name;
 	}
 
 	sport->irq_rx_name = kasprintf(GFP_KERNEL, "%s%d-rx",
@@ -516,7 +516,7 @@ static int pic32_uart_startup(struct uart_port *port)
 		dev_err(port->dev, "%s: request irq(%d) err! ret:%d name:%s\n",
 			__func__, sport->irq_rx, ret,
 			pic32_uart_type(port));
-		goto out_r;
+		goto out_r_name;
 	}
 
 	sport->irq_tx_name = kasprintf(GFP_KERNEL, "%s%d-tx",
@@ -557,13 +557,14 @@ static int pic32_uart_startup(struct uart_port *port)
 	return 0;
 
 out_t:
-	free_irq(sport->irq_tx, port);
 	kfree(sport->irq_tx_name);
 out_r:
 	free_irq(sport->irq_rx, port);
+out_r_name:
 	kfree(sport->irq_rx_name);
 out_f:
 	free_irq(sport->irq_fault, port);
+out_f_name:
 	kfree(sport->irq_fault_name);
 out_disable_clk:
 	clk_disable_unprepare(sport->clk);

-- 
Git-157)

