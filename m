From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Thu, 03 Dec 2026 15:09:20 +0400
Subject: [PATCH v2] serial: uartlite: Disable the clock after the port is
 removed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-uartlite-remove-clk-v2-1-920d6ba90074@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Nyw6CMBBFf4XM2iG00Rpc+R+GRSlTGeWVtjQq4
 d8tuHd5knvPWcCTY/JwyRZwFNnzOCSQhwxMq4c7ITeJQRZSCVkInLULHQdCR/0YCU33xLKxRoq
 zssqUkJ6TI8uv3Xqrfuzn+kEmbKpt0bIPo3vv2Si23f9CFCiwbqw1x/KkUuja159Zc65Nrgmqd
 V2/RsJY9csAAAA=
X-Change-ID: 20261201-uartlite-remove-clk-9dfc2176f6c9
To: Peter Korsgaard <jacmet@sunsite.dk>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, 
 Shubhrajyoti Datta <shubhrajyoti.datta@amd.com>
Cc: linux-serial@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796296167; l=2923;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=SNEVlkxenegLIPt1Qh8VIg86t5ZywSWe6yp5wA5gyFQ=;
 b=R7NUxDxOqINYKQSLRs6GMMAI5Rjf4DlN7YbqQz9uXcaFHXpolriE/72QZdFwjIYceqWJ4QkO2
 jY05K0DC87PBWE2Dhcp/JBduDMMnCg+qp1SEz1HWkXMxKdiZ0EeNxAb
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ulite_remove() calls clk_disable_unprepare() before ulite_release().
When the port is open, ulite_startup() holds a second clk_enable(), so
the clock is unprepared while still enabled, and then
uart_remove_one_port() runs ulite_shutdown(), which writes
ULITE_CONTROL and calls clk_disable() on the unprepared clock. For a
console port the clock is gated before the console is unregistered.

The device can also runtime suspend during the remove. The
pm_runtime_put_sync() that the driver core calls before ->remove()
arms the autosuspend timer, or suspends at once when
autosuspend_delay_ms is 0. ulite_runtime_suspend() then disables the
clock a second time, and after ulite_release() it dereferences the
cleared drvdata.

Hold a runtime PM reference across ulite_release(), so the device is
resumed and cannot suspend while the port is torn down. Disable the
clock after runtime PM is disabled, and only if the device is not
runtime suspended, then unprepare it.

Fixes: 14288befeb57 ("tty: serial: uartlite: Add clock adaptation")
Fixes: 5bbe10a6942d ("tty: serial: uartlite: Add runtime pm support")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
I noticed this while reviewing a related fix in the same driver. With
the help of an AI coding assistant (Claude); I reviewed the analysis and
the fix. Compile-tested only, not tested on hardware.
---
Changes in v2:
- Disable and unprepare the clock after ulite_release(), so
  ulite_shutdown() and the console unregister run with the clock on
  (Sashiko review).
- Skip clk_disable() if the device stayed suspended because
  pm_runtime_get_sync() failed.
- Fixes: add 14288befeb57, which added the clock calls in this order,
  instead of 6a7ce07d6cb7.
- New subject.
- Link to v1: https://patch.msgid.link/20261201-uartlite-remove-clk-v1-1-bdffc49566f6@mbzuai.ac.ae
---
 drivers/tty/serial/uartlite.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/tty/serial/uartlite.c b/drivers/tty/serial/uartlite.c
index b9a14dc2f2fd..b6d5cd462886 100644
--- a/drivers/tty/serial/uartlite.c
+++ b/drivers/tty/serial/uartlite.c
@@ -893,9 +893,13 @@ static void ulite_remove(struct platform_device *pdev)
 	struct uart_port *port = dev_get_drvdata(&pdev->dev);
 	struct uartlite_data *pdata = port->private_data;
 
-	clk_disable_unprepare(pdata->clk);
+	pm_runtime_get_sync(&pdev->dev);
 	ulite_release(&pdev->dev);
 	pm_runtime_disable(&pdev->dev);
+	if (!pm_runtime_status_suspended(&pdev->dev))
+		clk_disable(pdata->clk);
+	clk_unprepare(pdata->clk);
+	pm_runtime_put_noidle(&pdev->dev);
 	pm_runtime_set_suspended(&pdev->dev);
 	pm_runtime_dont_use_autosuspend(&pdev->dev);
 }

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261201-uartlite-remove-clk-9dfc2176f6c9

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

