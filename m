From: Igor Velkov <iav@iav.lv>
Date: Sun, 13 Dec 2026 20:08:00 +0000
Subject: [PATCH] serial: meson: Restore the port after hibernation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-b4-meson-uart-pm-v1-1-af88955dc669@iav.lv>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MTQqAIBBA4avErBtI7f8q0SJrqlmooRWBdPek5
 bd4L0IgzxSgzyJ4ujmwswkiz2DeJ7sR8pIMspC1kEKhLtFQcBavyZ94GNRtJTu1lFo0NaTs8LT
 y8y+H8X0/DVjCjGIAAAA=
X-Change-ID: 20261213-b4-meson-uart-pm-b85293d4b176
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 linux-serial@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3282; i=iav@iav.lv;
 h=from:subject:message-id; bh=f3k/Sp+/7McplGhM5HUwts8YZ5e1nez6+fDbfN9ORxY=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNlyv5UNv/nYnkz6IJWUtbnAgvGmsuR1nn+WL4yV9UKrt
 MtWM+Z2lLIwiHExyIopskw4pHErY8nVv/4e5g9g5rAygQxh4OIUgIl0+DAy9NzfOj+5suhZX2fS
 /D1rIiI+eKpH9uZkvM3vNV3GnHJiOiPDlJJnTz7wvWapqyyqLVW6eGyffoO2pr6R1IFEwWLZ/QF
 sAA==
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

meson_uart has no system sleep callbacks, so after resume from
hibernation the UART registers stay as the kernel that loaded the
image left them. On ODROID-HC4 that kernel does not open ttyAML0:
AML_UART_CONTROL has RX_INT_EN and TX_INT_EN cleared, and
AML_UART_MISC keeps an RX interrupt threshold of 15 bytes, which the
driver never sets. The console prints, but input, SysRq included, is
lost.

Suspend and resume the ports with uart_suspend_port() and
uart_resume_port(). With no_console_suspend the serial core resumes
the console with set_termios() and start_rx() only, so add a
start_rx() that writes AML_UART_MISC as startup() does and enables
the receiver and its interrupt.

Tested on the ODROID-HC4 console: input works after 5 of 5
hibernation cycles with no_console_suspend and 3 of 3 without it,
0 of 4 before. s2idle and deep pass, 3 of 3 each.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/tty/serial/meson_uart.c | 32 ++++++++++++++++++++++++++++++++
 1 file changed, 32 insertions(+)

diff --git a/drivers/tty/serial/meson_uart.c b/drivers/tty/serial/meson_uart.c
index 03faa39de51a..7cfe8acbbbe2 100644
--- a/drivers/tty/serial/meson_uart.c
+++ b/drivers/tty/serial/meson_uart.c
@@ -122,6 +122,19 @@ static void meson_uart_stop_rx(struct uart_port *port)
 	writel(val, port->membase + AML_UART_CONTROL);
 }
 
+static void meson_uart_start_rx(struct uart_port *port)
+{
+	u32 val;
+
+	/* A hibernation restore leaves these as the boot stages set them */
+	writel(AML_UART_RECV_IRQ(1) | AML_UART_XMIT_IRQ(port->fifosize / 2),
+	       port->membase + AML_UART_MISC);
+
+	val = readl(port->membase + AML_UART_CONTROL);
+	val |= AML_UART_RX_EN | AML_UART_RX_INT_EN;
+	writel(val, port->membase + AML_UART_CONTROL);
+}
+
 static void meson_uart_shutdown(struct uart_port *port)
 {
 	unsigned long flags;
@@ -516,6 +529,7 @@ static const struct uart_ops meson_uart_ops = {
 	.start_tx	= meson_uart_start_tx,
 	.stop_tx	= meson_uart_stop_tx,
 	.stop_rx	= meson_uart_stop_rx,
+	.start_rx	= meson_uart_start_rx,
 	.startup	= meson_uart_startup,
 	.shutdown	= meson_uart_shutdown,
 	.set_termios	= meson_uart_set_termios,
@@ -805,6 +819,23 @@ static void meson_uart_remove(struct platform_device *pdev)
 	uart_unregister_driver(uart_driver);
 }
 
+static int meson_uart_suspend(struct device *dev)
+{
+	struct uart_port *port = dev_get_drvdata(dev);
+
+	return uart_suspend_port(meson_uart_current(port->private_data), port);
+}
+
+static int meson_uart_resume(struct device *dev)
+{
+	struct uart_port *port = dev_get_drvdata(dev);
+
+	return uart_resume_port(meson_uart_current(port->private_data), port);
+}
+
+static DEFINE_SIMPLE_DEV_PM_OPS(meson_uart_pm_ops, meson_uart_suspend,
+				meson_uart_resume);
+
 static struct meson_uart_data meson_g12a_uart_data = {
 	.has_xtal_div2 = true,
 };
@@ -846,6 +877,7 @@ static  struct platform_driver meson_uart_platform_driver = {
 	.driver		= {
 		.name		= "meson_uart",
 		.of_match_table	= meson_uart_dt_match,
+		.pm		= pm_sleep_ptr(&meson_uart_pm_ops),
 	},
 };
 

---
base-commit: 9fad79584d4dfea535eb3c43a83d2ed639a6537f
change-id: 20261213-b4-meson-uart-pm-b85293d4b176

Best regards,
-- 
Igor Velkov <iav@iav.lv>

