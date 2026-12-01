From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:20:24 +0400
Subject: [PATCH 1/2] serial: lantiq: release the memory region in
 release_port
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-lpr-tty-v1-1-599ae5139f12@mbzuai.ac.ae>
References: <20261201-s2p-lpr-tty-v1-0-599ae5139f12@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-lpr-tty-v1-0-599ae5139f12@mbzuai.ac.ae>
To: Jiri Slaby <jirislaby@kernel.org>, John Crispin <john@phrozen.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 stable@vger.kernel.org, Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152826; l=1333;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=jDGfH2gsN3TgKTPNN9qpJp3oOOIrqnz7ZxFu2gs0BfA=;
 b=WKPoYjAEhuMLZMNImF7/FvbgEpotWvqmmCiDhk0GwfxVhMVQLInzSg0RAYyjBUAwU3mdOJ6cw
 7e/7ex/Bo2jDwxMKOx2dWGto3LHtBCnkG+ob9pWNacbnC/HOEZDeGtG
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

lqasc_request_port() requests the memory region with
devm_request_mem_region(), but lqasc_release_port() only unmaps the
registers. After TIOCSERCONFIG, which calls release_port and then
config_port, the region is still busy and lqasc_request_port() fails.
lqasc_config_port() ignores the error, and lqasc_startup() then
accesses the registers through a NULL membase.

Release the region in lqasc_release_port().

Fixes: 2f0fc4159a6a ("SERIAL: Lantiq: Add driver for MIPS Lantiq SOCs.")
Cc: stable@vger.kernel.org
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 drivers/tty/serial/lantiq.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/tty/serial/lantiq.c b/drivers/tty/serial/lantiq.c
index fc75476c0935..37f74ecae937 100644
--- a/drivers/tty/serial/lantiq.c
+++ b/drivers/tty/serial/lantiq.c
@@ -498,11 +498,17 @@ static void
 lqasc_release_port(struct uart_port *port)
 {
 	struct platform_device *pdev = to_platform_device(port->dev);
+	struct resource *res;
 
 	if (port->flags & UPF_IOREMAP) {
 		devm_iounmap(&pdev->dev, port->membase);
 		port->membase = NULL;
 	}
+
+	res = platform_get_resource(pdev, IORESOURCE_MEM, 0);
+	if (res)
+		devm_release_mem_region(&pdev->dev, res->start,
+					resource_size(res));
 }
 
 static int

-- 
Git-157)

