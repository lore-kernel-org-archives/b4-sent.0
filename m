From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:57:18 +0400
Subject: [PATCH 2/2] serial: pic32_uart: do not disable the clock in remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-v02-v1-2-3d50322ceb25@mbzuai.ac.ae>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079439; l=1330;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=25KQDbcJYQrsXh/8D4U5wAHljKR85TZ9dyBQoetQV1I=;
 b=uWebjx4iUCBsDUfxnhysT/WHPuIklSRm/lou2C3AO/Xj9CJoA5K0pEixOTW8cvyIbmbEafaJr
 Bc8cKEY6HjpA5zE4Nk/Q0K8wJmcqeQArr3Tr8Imfek/IIDwDXGsrvDV
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The UART clock is enabled by pic32_uart_startup() and by the console
setup. The first is undone by pic32_uart_shutdown(), the second in
probe. pic32_uart_remove() nevertheless calls clk_disable_unprepare()
after uart_remove_one_port() has shut the port down, so every unbind
drops an enable this driver no longer holds.

On PIC32MZDA this clock is PB2CLK, which the clock driver enables once
as a critical clock and which all UARTs share. The first unbind can
gate it while other users still need it, and later unbinds make the
clock core warn.

Drop the call from pic32_uart_remove().

Fixes: 157b9394709e ("serial: pic32_uart: Add PIC32 UART driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 drivers/tty/serial/pic32_uart.c | 1 -
 1 file changed, 1 deletion(-)

diff --git a/drivers/tty/serial/pic32_uart.c b/drivers/tty/serial/pic32_uart.c
index 6c8874e50fa4..1dfee267c3ed 100644
--- a/drivers/tty/serial/pic32_uart.c
+++ b/drivers/tty/serial/pic32_uart.c
@@ -943,7 +943,6 @@ static void pic32_uart_remove(struct platform_device *pdev)
 	struct pic32_sport *sport = to_pic32_sport(port);
 
 	uart_remove_one_port(&pic32_uart_driver, port);
-	clk_disable_unprepare(sport->clk);
 	platform_set_drvdata(pdev, NULL);
 	pic32_sports[sport->idx] = NULL;
 }

-- 
Git-157)

