From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:17:51 +0400
Subject: [PATCH 1/2] serial: owl: Disable the clock when
 uart_add_one_port() fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-tty1-v1-1-731a5142143c@mbzuai.ac.ae>
References: <20261201-s2p-tty1-v1-0-731a5142143c@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-tty1-v1-0-731a5142143c@mbzuai.ac.ae>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, 
 =?utf-8?q?Andreas_F=C3=A4rber?= <afaerber@suse.de>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Amit Singh Tomar <amittomer25@gmail.com>, 
 Peter Korsgaard <jacmet@sunsite.dk>, 
 Shubhrajyoti Datta <shubhrajyoti.datta@amd.com>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-actions@lists.infradead.org, 
 kernel test robot <lkp@intel.com>, Dan Carpenter <error27@gmail.com>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152730; l=1353;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=1S1Qn3f702TwQppKkg0HqL12lsbCFbfO+E8SW0uAPsQ=;
 b=Hu8QvalKAZZlAKMpP2eKok+7NtZ64TXX/T7oq7OHLURo05P1tFId8vjs7gpi+4/CJ4qPd0AIP
 xt1IFaKBUOODiN3HBdFYQ8aCRKj9CreoYXshZOQDEaIuZoHKUdgT3sO
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

owl_uart_probe() enables the port clock with clk_prepare_enable()
before it registers the port. If uart_add_one_port() fails, probe
clears the owl_uart_ports[] slot and returns the error, but the clock
is left prepared and enabled. owl_uart_remove() is not called after a
failed probe, so nothing disables it.

Call clk_disable_unprepare() on this path too, as is already done when
the clock rate is zero.

Fixes: abf42d2f333b ("tty: serial: owl: add "much needed" clk_prepare_enable()")
Reported-by: kernel test robot <lkp@intel.com>
Reported-by: Dan Carpenter <error27@gmail.com>
Closes: https://lore.kernel.org/r/202609160937.OilPQS0m-lkp@intel.com/
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 drivers/tty/serial/owl-uart.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/tty/serial/owl-uart.c b/drivers/tty/serial/owl-uart.c
index 863363ddad00..98e6c1fec66f 100644
--- a/drivers/tty/serial/owl-uart.c
+++ b/drivers/tty/serial/owl-uart.c
@@ -713,8 +713,10 @@ static int owl_uart_probe(struct platform_device *pdev)
 	platform_set_drvdata(pdev, owl_port);
 
 	ret = uart_add_one_port(&owl_uart_driver, &owl_port->port);
-	if (ret)
+	if (ret) {
 		owl_uart_ports[pdev->id] = NULL;
+		clk_disable_unprepare(owl_port->clk);
+	}
 
 	return ret;
 }

-- 
Git-157)

