From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:20:25 +0400
Subject: [PATCH 2/2] serial: pic32_uart: unmap the registers in
 release_port
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-lpr-tty-v1-2-599ae5139f12@mbzuai.ac.ae>
References: <20261201-s2p-lpr-tty-v1-0-599ae5139f12@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-lpr-tty-v1-0-599ae5139f12@mbzuai.ac.ae>
To: Jiri Slaby <jirislaby@kernel.org>, John Crispin <john@phrozen.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152826; l=1023;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=KkfAkq7eZK0Bf/PFYLYH1KyW/kc3Qskd1wv4uxqHUPE=;
 b=e4w5lL1bBwtuqtEK8RW+aNzqWtqC/9jAFN2HrezPMhtzfd9UW+it1QS5ZKcR/NX6LYqqZSW/k
 2GnXsfYHVVzC5xUfCGinLJk01bKD/WMYbE7sfWEJb+ZujpybUMl5PsS
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pic32_uart_request_port() maps the registers with devm_ioremap(), but
pic32_uart_release_port() only releases the memory region. The serial
core calls release_port and then config_port on every TIOCSERCONFIG,
so each call adds a mapping that stays until the driver is unbound.

Unmap the registers in pic32_uart_release_port().

Fixes: 157b9394709e ("serial: pic32_uart: Add PIC32 UART driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 drivers/tty/serial/pic32_uart.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/tty/serial/pic32_uart.c b/drivers/tty/serial/pic32_uart.c
index a645b646bf8d..9a0f5073d273 100644
--- a/drivers/tty/serial/pic32_uart.c
+++ b/drivers/tty/serial/pic32_uart.c
@@ -710,6 +710,8 @@ static void pic32_uart_release_port(struct uart_port *port)
 		return;
 	res_size = resource_size(res_mem);
 
+	devm_iounmap(port->dev, port->membase);
+	port->membase = NULL;
 	release_mem_region(port->mapbase, res_size);
 }
 

-- 
Git-157)

