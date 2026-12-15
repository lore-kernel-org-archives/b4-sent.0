From: Charlie Jenkins <charjenkins@tesla.com>
Date: Mon, 14 Dec 2026 22:42:21 -0800
Subject: [PATCH v2] tty: serial: samsung: Use clk_is_match() in
 set_termios()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-samsung_tty_enable-v2-1-60286f850444@tesla.com>
X-B4-Tracking: v=1; b=H4sIAEzhIGsC/32NQQ6CMBBFr0JmbU1bDY2uvIchZCgD1EBrOoVIC
 HcXcO/yJe+/vwBTdMRwzxaINDl2wW+gTxnYDn1LwtUbg5Y6V1pdBePAo2/LlOaSPFY9CXuzEk0
 tc2MkbMN3pMZ9juiz+DGP1Yts2ku70TlOIc7H66R27+/BpIQSzSVXjUFtsDaPRNzj2YYBinVdv
 3OuuZjGAAAA
X-Change-ID: 20261214-samsung_tty_enable-c9c0a7d06770
To: Krzysztof Kozlowski <krzk@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>
Cc: linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 Charlie Jenkins <charjenkins@tesla.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797316945; l=1984;
 i=charjenkins@tesla.com; s=20261111; h=from:subject:message-id;
 bh=7+ru4MaMr3+tOoSuepcuBnsKD0vhglfBNjEeDO1K5BM=;
 b=25df87LXSMpH0I8LDY1II3SZ2q27nnQMLYLXJUplFGVz4ZEUb5uqz3e7lCM2Qq1n6QgHewuGi
 NwDSC5zMjijDkp0cvpLWTqOSEHObSxDvF4m14ToLfA240OPvklUTzn0
X-Developer-Key: i=charjenkins@tesla.com; a=ed25519;
 pk=UcHY2MxMlGrG4OWEpbHAPZ2iB7xhVAktL8U7+7y1MhU=
X-Endpoint-Received: by B4 Relay for charjenkins@tesla.com/20261111 with auth_id=1484
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Each call of set_termios() on this samsung serial driver ends up calling
clk_get() to populate the value of clk. clk_get() always returns a new
struct clk. ourport->baudclk will never match clk since the clk reference
is newly allocated. As a result, every set_termios() call needlessly
prepares and enables the clock handle again, and then disables and
unprepares the old handle.

Use clk_is_match() to compare the underlying clocks so this is skipped when
the clock source has not changed.

Signed-off-by: Charlie Jenkins <charjenkins@tesla.com>
---
Changes in v2:
- Fixed up clock setup when the clock doesn't change [sashiko]
- Link to v1: https://patch.msgid.link/20261214-samsung_tty_enable-v1-1-f361f7a27ad7@tesla.com
---
 drivers/tty/serial/samsung_tty.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/tty/serial/samsung_tty.c b/drivers/tty/serial/samsung_tty.c
index 782d0175cfe5e..76da9bd065ff7 100644
--- a/drivers/tty/serial/samsung_tty.c
+++ b/drivers/tty/serial/samsung_tty.c
@@ -1494,7 +1494,7 @@ static void s3c24xx_serial_set_termios(struct uart_port *port,
 
 	/* check to see if we need  to change clock source */
 
-	if (ourport->baudclk != clk) {
+	if (!clk_is_match(ourport->baudclk, clk)) {
 		clk_prepare_enable(clk);
 
 		s3c24xx_serial_setsource(port, clk_sel);
@@ -1506,11 +1506,14 @@ static void s3c24xx_serial_set_termios(struct uart_port *port,
 		}
 
 		ourport->baudclk = clk;
-		ourport->baudclk_rate = clk ? clk_get_rate(clk) : 0;
 	} else {
+		s3c24xx_serial_setsource(port, clk_sel);
 		clk_put(clk);
 	}
 
+	ourport->baudclk_rate = ourport->baudclk ?
+				clk_get_rate(ourport->baudclk) : 0;
+
 	if (ourport->info->has_divslot) {
 		unsigned int div = ourport->baudclk_rate / baud;
 

---
base-commit: c1bfad76b83cd66f588688f3bed274c497bd9677
change-id: 20261214-samsung_tty_enable-c9c0a7d06770

Best regards,
--  
Charlie Jenkins <charjenkins@tesla.com>

