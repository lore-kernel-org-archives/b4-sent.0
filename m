From: Karp Arabachyan <karpacho8@gmail.com>
Date: Tue, 15 Dec 2026 02:15:01 +0300
Subject: [PATCH] spi: gpio: Move SCK to its idle level before chip select
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-spi-gpio-sck-idle-v1-1-6183fda950ef@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4auEWXcgCaaVXqV0oclop5YkZGwRx
 Lsb6/Lj8f4VhAqTwF2tUOjHwilWmIsC/+riSMihGqy2V2ONQ8mMY+aE4qe6fQj1zQ2uCTa0voP
 6y4UGXv7Nx/O0fPs3+fkIwbbt8L0Fh3UAAAA=
X-Change-ID: 20261215-spi-gpio-sck-idle-075f54d2d8ca
To: Mark Brown <broonie@kernel.org>
Cc: linux-spi@vger.kernel.org, stable@vger.kernel.org, 
 Karp Arabachyan <karpacho8@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797290102; l=3875;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=2ONscS6l84ENC3zxx5HFDCKxlXEZ8Z338Ssh78H9dlk=;
 b=67zmbYCVoVj7l/srBrHpuWj9cJ0ydvk8tZe1fw6F/bs9/bV5AAHhvbxgtkveSMOfrrCZl0+aT
 POqvTFsk8RjCCn9dBvoncJnFsREB43UBbaII6Nq6jypq3SwoMmWimMZ
X-Developer-Key: i=karpacho8@gmail.com; a=ed25519;
 pk=isAeDsLzAggQuxLMx36bYb1MGG32Hqe0nigmU/noZRY=
X-Endpoint-Received: by B4 Relay for karpacho8@gmail.com/20261214 with auth_id=1881
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With a GPIO chip select, spi_set_cs() drives the CS line first and only
then calls ->set_cs(), which SPI_CONTROLLER_GPIO_SS makes call
spi_gpio_chipselect(). That is where SCK goes to the idle level of the
mode, so it moves while the device is already selected. SCK starts low,
as it is requested low, so the first transfer to a CPOL=1 device starts
with a rising edge on a selected device, and the device shifts in one
bit too many. The same happens on every switch from a CPOL=0 device to
a CPOL=1 one on a shared bus.

The SCK setup used to come before CS in spi_gpio_chipselect(). It was
lost when the SPI core took over the CS GPIO in the DT case, and commit
2922d1cc1696 ("spi: gpio: Add SPI_MASTER_GPIO_SS flag") brought it back,
but after CS.

Set SCK in ->prepare_message(), which the core calls before it asserts
CS for the message.

Fixes: 249e2632dcd0 ("spi: gpio: Don't request CS GPIO in DT use-case")
Cc: stable@vger.kernel.org
Signed-off-by: Karp Arabachyan <karpacho8@gmail.com>
---
Found on a Samsung Galaxy A13 (SM-A137F), which has an ST LIS2DS12
accelerometer in mode 3 on spi-gpio with a GPIO chip select. Its first
read at probe, WHO_AM_I (0x8f), reached the chip one bit late: the chip
took it as a write of 0x80 to register 0x47 and left MISO undriven, so
the driver logged "WhoAmI mismatch (0xff)" at every boot, while every
later transfer, starting with SCK already high, was fine. The
st_accel fixes for this chip are a separate series on linux-iio.

What ran on the phone (v7.3) set SCK in ->setup() instead; with it the
mismatch was gone at boot. That covers a bus whose devices all use one
mode, but not a switch between CPOL=0 and CPOL=1 devices, so the
version posted here sets SCK in ->prepare_message(). It is rebased onto
next-20261214, builds without new warnings with W=1 (arm64) and passes
checkpatch --strict, but has not run on the phone.

How this patch was made: the fix comes from my port of Linux to this
phone, whose code Claude (an AI coding assistant by Anthropic) and I
write together. I decided what to fix and how, and tested the fix on
the phone. The version posted here is Claude's work: Claude brought it
to upstream standards, rebased it onto linux-next, checked the order
of the chip select and the SCK setup in the SPI core and wrote this
message. I have read the code and I am responsible for it.
---
 drivers/spi/spi-gpio.c | 18 ++++++++++++++++++
 1 file changed, 18 insertions(+)

diff --git a/drivers/spi/spi-gpio.c b/drivers/spi/spi-gpio.c
index 1b18b623a..32928afbe 100644
--- a/drivers/spi/spi-gpio.c
+++ b/drivers/spi/spi-gpio.c
@@ -215,6 +215,23 @@ static void spi_gpio_set_mosi_idle(struct spi_device *spi)
 				 !!(spi->mode & SPI_MOSI_IDLE_HIGH));
 }
 
+static int spi_gpio_prepare_message(struct spi_controller *host,
+				    struct spi_message *msg)
+{
+	struct spi_gpio *spi_gpio = spi_to_spi_gpio(msg->spi);
+
+	/*
+	 * The core asserts a GPIO chip select before it calls
+	 * spi_gpio_chipselect(), which moves SCK to the idle level of the
+	 * mode. Do it here instead, before the device is selected: with
+	 * SCK low, a CPOL=1 device sees a rising edge while selected and
+	 * shifts in one bit too many.
+	 */
+	gpiod_set_value_cansleep(spi_gpio->sck, !!(msg->spi->mode & SPI_CPOL));
+
+	return 0;
+}
+
 static int spi_gpio_setup(struct spi_device *spi)
 {
 	struct gpio_desc	*cs;
@@ -378,6 +395,7 @@ static int spi_gpio_probe(struct platform_device *pdev)
 
 	host->bus_num = pdev->id;
 	host->setup = spi_gpio_setup;
+	host->prepare_message = spi_gpio_prepare_message;
 	host->cleanup = spi_gpio_cleanup;
 
 	bb = &spi_gpio->bitbang;

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-spi-gpio-sck-idle-075f54d2d8ca

Best regards,
--  
Karp Arabachyan <karpacho8@gmail.com>

