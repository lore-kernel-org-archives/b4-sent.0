From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 03 Dec 2026 23:25:59 -0300
Subject: [PATCH] spi: qup: Decide HS mode from the rate set
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-spi-qup-hs-rate-v1-1-7beeb89dbcfd@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBBA0avIrE1CSYOriEXpYCyoDiIRd1cs3
 +L/C4Q8k0AVXeDpYOFlDkjjCLrRzAMh22BQidKpSjIUx7juDkdBbzZC3WdlUapct9ZCqJynns/
 vWDe/ZW8n6rZ3A/f9ALpu5lRzAAAA
X-Change-ID: 20261203-spi-qup-hs-rate-6f3989246bdd
To: Mark Brown <broonie@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-spi@vger.kernel.org, 
 Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796351160; l=2174;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=zm6mYAk3scQdtMMiF/MrZNe0AtWgg7taVqdYA38Vf28=;
 b=ODh8UV6HHGsIgd8Wum2LKGc+RvZGPLoDOnIqSGdRyjojzOy9YNoyFDp3tPe4ejFjsdzk8ZYHO
 NJx1JWBDZqVABJyH3Y5K+69yVeQbZVG3RPi8N6+hdZuCJkD3ZOcC5U8
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

HS mode is chosen from the transfer's requested speed, but the core
clock is set to a rate from its table, which can be below or above
that speed. A transfer at 26 MHz on a clock that rounds down to 25 MHz
then runs with HS mode, and one at 25.5 MHz on a clock that rounds up
to 50 MHz runs without it.

Decide it from the rate the clock was set to.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
Found on a Motorola Moto X4 (SDM630), whose board file is not in
mainline yet, on sdm660-mainline's kernel, with the gcc-sdm660 patch
that makes the SDM660's QUP SPI clocks round down:
https://lore.kernel.org/r/20261203-sdm660-qup-spi-floor-v1-1-4836670e274c@gmail.com
Its codec asks for 26 MHz and ran at 25 MHz with HS mode on. With this
patch the HS_MODE bit of SPI_CONFIG, read as each transfer starts, is
clear there; and with the codec at 25.5 MHz on a clock rounding up to
50 MHz, it is set where it was clear. The codec's register map, read
back over SPI 1000 times, does not change in any of the four cases.

No error was seen with HS mode on at 25 MHz; this follows the vendor's
driver, which compares the rate it set:
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/drivers/spi/spi_qsd.c#L615-L622
---
 drivers/spi/spi-qup.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/spi/spi-qup.c b/drivers/spi/spi-qup.c
index 6be0b942d7c4..3ec9dced67a3 100644
--- a/drivers/spi/spi-qup.c
+++ b/drivers/spi/spi-qup.c
@@ -829,7 +829,8 @@ static int spi_qup_io_config(struct spi_device *spi, struct spi_transfer *xfer)
 	 * HS_MODE improves signal stability for spi-clk high rates,
 	 * but is invalid in loop back mode.
 	 */
-	if ((xfer->speed_hz >= SPI_HS_MIN_RATE) && !(spi->mode & SPI_LOOP))
+	if (clk_get_rate(controller->cclk) >= SPI_HS_MIN_RATE &&
+	    !(spi->mode & SPI_LOOP))
 		config |= SPI_CONFIG_HS_MODE;
 	else
 		config &= ~SPI_CONFIG_HS_MODE;

---
base-commit: 799dd936553182df5770dde7f38d94c8337df75a
change-id: 20261203-spi-qup-hs-rate-6f3989246bdd

Best regards,
--  
Fabricio Akio <fabricioakio@gmail.com>

