From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:19:25 +0400
Subject: [PATCH] serial: uartlite: Resume the device before disabling the
 clock on remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-uartlite-remove-clk-v1-1-bdffc49566f6@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBG4auQWTsJ7aIGrmJc4PBXRxDMtBASw
 t2tuvwW7+2UYIpEbbWTYdWk81TgThXJo5vuYO2Lydc+OF87XjrLo2aw4TWvYBkHbvoo3p1DDNJ
 QKd+GqNvvern+nZbbE5K/KzqODzpGw2V3AAAA
X-Change-ID: 20261201-uartlite-remove-clk-9dfc2176f6c9
To: Peter Korsgaard <jacmet@sunsite.dk>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, Chuhong Yuan <hslester96@gmail.com>
Cc: linux-serial@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152767; l=1949;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=SiYugob5buVRGSePC5tkRYcOHpmzh/isNk6RlNLOlJQ=;
 b=vRZ+bADPbWdcynPLWZfhZ/CFtyqxmuha1swyrmUuKm2B5V3GZcFNG1xeH2zcrNMbQ9vmYqkxM
 +W1iyTOV4LvBrHW8RH2juEAJnTt/iiHYMekWZWvJGePHbI6s4z7ghxG
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ulite_runtime_suspend() disables the clock, and ulite_remove() calls
clk_disable_unprepare() without looking at the runtime PM state. A
port that is not a console and is not open is runtime suspended after
probe, so unbinding it disables the clock a second time and the clk
core warns "already disabled".

Take a runtime PM reference at the start of ulite_remove(), so the
clock is on when it is disabled and no runtime suspend can run during
the remove, and drop it after runtime PM is disabled.

Fixes: 6a7ce07d6cb7 ("tty: serial: uartlite: use clk_disable_unprepare to match clk_prepare_enable")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
ulite_remove() disables the clock even when the port is runtime
suspended and the clock is already off. The patch resumes the device
first.

I noticed this while reviewing a related fix in the same driver. With
the help of an AI coding assistant (Claude); I reviewed the analysis and
the fix. Compile-tested only, not tested on hardware.
---
 drivers/tty/serial/uartlite.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/tty/serial/uartlite.c b/drivers/tty/serial/uartlite.c
index b9a14dc2f2fd..993569d3432d 100644
--- a/drivers/tty/serial/uartlite.c
+++ b/drivers/tty/serial/uartlite.c
@@ -893,10 +893,12 @@ static void ulite_remove(struct platform_device *pdev)
 	struct uart_port *port = dev_get_drvdata(&pdev->dev);
 	struct uartlite_data *pdata = port->private_data;
 
+	pm_runtime_get_sync(&pdev->dev);
 	clk_disable_unprepare(pdata->clk);
 	ulite_release(&pdev->dev);
 	pm_runtime_disable(&pdev->dev);
 	pm_runtime_set_suspended(&pdev->dev);
+	pm_runtime_put_noidle(&pdev->dev);
 	pm_runtime_dont_use_autosuspend(&pdev->dev);
 }
 

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261201-uartlite-remove-clk-9dfc2176f6c9

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

