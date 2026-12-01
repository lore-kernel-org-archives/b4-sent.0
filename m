From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:20:52 +0400
Subject: [PATCH] tty: serial: ip22zilog: Free the interrupt on unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-d26-v1-1-a39b4ded58a6@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDXRCSWuIhZtDcYC6SAScXfF8
 kv+9y4QCkwCdXJBoIOFlzlCpwn40c4DKe6iATM0GjOtBFfVoVHeeFOUOrfOVRDrNVDP5/fUtL9
 ldxP57Z3DfT8bItrhawAAAA==
X-Change-ID: 20261201-s2p-d26-c6c65714abb8
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, 
 Thomas Bogendoerfer <tsbogend@alpha.franken.de>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 stable@vger.kernel.org, Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152854; l=1818;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=dAl6ofPr9UZcZ2aPHI9qHhXRa+nqCMG2TpFftjJXB5U=;
 b=/7iGbKzSMiKyzmILYBjcyz42oLdXsgPbhOG9swm0H0pQVL3+L2qLEJxZKghDjYPMVgpo2XI36
 bSRtp2uJXPWAIvaV0kWT2sd3EIHpt76ezIQoM52B9ysE1Gd+S/1L6Ox
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ip22zilog_probe() requests the interrupt with request_irq(), and
nothing frees it. After the driver is unbound the handler stays
installed, and the next probe fails to request the interrupt and
calls panic().

Request the interrupt with devm_request_irq(), so it is freed when the
driver is unbound.

Fixes: 3fc36ae6abd2 ("tty: serial: ip22zilog: Use platform device for probing")
Cc: stable@vger.kernel.org
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
The interrupt is never freed, so binding the driver again panics.

I found this with spec2patch. It has formal specifications of kernel APIs
such as devres, runtime PM, clocks and locks. Each one says what a call
acquires and releases and what a driver has to undo on the error and
remove paths. I checked this driver against them. With the help of an AI
coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.
---
 drivers/tty/serial/ip22zilog.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/tty/serial/ip22zilog.c b/drivers/tty/serial/ip22zilog.c
index 3fb8fdf8a853..e887e01fb4d4 100644
--- a/drivers/tty/serial/ip22zilog.c
+++ b/drivers/tty/serial/ip22zilog.c
@@ -1091,8 +1091,8 @@ static int ip22zilog_probe(struct platform_device *pdev)
 	up->port.dev = &pdev->dev;
 	up->port.irq = irq;
 
-	if (request_irq(irq, ip22zilog_interrupt, 0,
-			"IP22-Zilog", NULL)) {
+	if (devm_request_irq(&pdev->dev, irq, ip22zilog_interrupt, 0,
+			     "IP22-Zilog", NULL)) {
 		panic("IP22-Zilog: Unable to register zs interrupt handler.\n");
 	}
 

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261201-s2p-d26-c6c65714abb8

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

