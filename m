From: Charlie Jenkins <charjenkins@tesla.com>
Date: Mon, 14 Dec 2026 20:08:33 -0800
Subject: [PATCH] tty: serial: samsung: Use clk_is_match() in set_termios()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-samsung_tty_enable-v1-1-f361f7a27ad7@tesla.com>
X-B4-Tracking: v=1; b=H4sIAEC9IGsC/yXMQQqDMBBA0avIrBtIQjHoVUQkxlFH2lgysSji3
 Y26fIv/d2AMhAxltkPAPzHNPkG9MnCj9QMK6pJBS50rrd6C7ZcXPzQxbg16235QuMJJazqZGyM
 hhb+APa33tKof89JO6OJ1guM4AQPgBGZ2AAAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797307714; l=1369;
 i=charjenkins@tesla.com; s=20261111; h=from:subject:message-id;
 bh=nS0MKt1nk4K37sUdWp30YtUCf2yR4dANDbwKyD3kZgQ=;
 b=tzy9dqwH8N2dt55NzJzM8EIu+r/PLjlPitF++jGjB3xEaKF5n6gguLbxabRg4at5IyNk9idqh
 lQSkwvYLLNaCO8KB+FVFcrNr/M9qoabTYrCa8nMQQ6Au3VOKtrRe8eZ
X-Developer-Key: i=charjenkins@tesla.com; a=ed25519;
 pk=UcHY2MxMlGrG4OWEpbHAPZ2iB7xhVAktL8U7+7y1MhU=
X-Endpoint-Received: by B4 Relay for charjenkins@tesla.com/20261111 with auth_id=1484
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Each call of set_termios() on this samsung serial driver ends up calling
clk_get() to populate the value of clk. clk_get() always returns a new
struct clk. ourport->baudclk will never match clk since the clk reference
is newly allocated. As a result, every set_termios() call needlessly
prepares and enables the clock again, reprograms the clock source, and then
disables and unprepares the old handle.

Use clk_is_match() to compare the underlying clocks so this is skipped when
the clock source has not changed.

Signed-off-by: Charlie Jenkins <charjenkins@tesla.com>
---
 drivers/tty/serial/samsung_tty.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/tty/serial/samsung_tty.c b/drivers/tty/serial/samsung_tty.c
index 782d0175cfe5e..8ab30074b0e66 100644
--- a/drivers/tty/serial/samsung_tty.c
+++ b/drivers/tty/serial/samsung_tty.c
@@ -1494,7 +1494,7 @@ static void s3c24xx_serial_set_termios(struct uart_port *port,
 
 	/* check to see if we need  to change clock source */
 
-	if (ourport->baudclk != clk) {
+	if (!clk_is_match(ourport->baudclk, clk)) {
 		clk_prepare_enable(clk);
 
 		s3c24xx_serial_setsource(port, clk_sel);

---
base-commit: c1bfad76b83cd66f588688f3bed274c497bd9677
change-id: 20261214-samsung_tty_enable-c9c0a7d06770

Best regards,
--  
Charlie Jenkins <charjenkins@tesla.com>

