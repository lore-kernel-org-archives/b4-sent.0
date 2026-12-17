From: Karp Arabachyan <karpacho8@gmail.com>
Subject: [PATCH v2 0/2] iio: accel: st_accel: Fix the LIS2DS12
Date: Thu, 17 Dec 2026 14:53:21 +0300
Message-Id: <20261217-st-accel-lis2ds12-v2-0-ec9e5383b73c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Nyw6CQAxFf4V0bc20EyBx5X8YFjAUqOFhpkg0h
 H8XdO/yJOeeu4JJVDG4JCtEWdR0GnfgUwKhK8dWUOudgR1nxJSizViGID32alwbMdY+J+Y8T0N
 g2HePKI2+vs1b8WN7VncJ8xE6jE5tnuL7e7rQ4f3rL4QOyfkqdZJ539C1HUrtz2EaoNi27QMw7
 5XCxAAAAA==
X-Change-ID: 20261215-st-accel-lis2ds12-d37122775cc2
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: Kaustabh Chakraborty <kauschluss@disroot.org>, 
 Joshua Crofts <crofts@kernel.org>, linux-iio@vger.kernel.org, 
 stable@vger.kernel.org, Karp Arabachyan <karpacho8@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797508402; l=2869;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=7aiaoNIQ/fJS3b8ro2uO+FCLHQjkHMn9jkuzVZNtil8=;
 b=4HHdQCHQ966BI9o+1IBmetndwv4ezZZJa0vRRNf4U+JE/WVmg+Jyas8InQ0UNpmgsgkRnIT+W
 CTamTZ1fGEpCM6hwDsA8Dgi6171zRA09dyfCLT5KBZWZQMC5fvYrqU5
X-Developer-Key: i=karpacho8@gmail.com; a=ed25519;
 pk=isAeDsLzAggQuxLMx36bYb1MGG32Hqe0nigmU/noZRY=
X-Endpoint-Received: by B4 Relay for karpacho8@gmail.com/20261214 with auth_id=1881
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The LIS2DS12 support added in v6.11 does not work over SPI and reports
a wrong scale over any bus. Found on a Samsung Galaxy A13 (SM-A137F),
which has the LIS2DS12 on a bit-banged SPI bus (spi-gpio, mode 3):

1. The entry sets multi_read_bit, which this chip does not have, so
   every SPI read addresses the wrong register: "WhoAmI mismatch
   (0xff)" at probe, and every channel reads -1.

2. The entry writes the default axis enable bits, which on this chip
   are FS0, HF_ODR and BDU in CTRL1: the range becomes +-16 g while
   the driver reports the +-2 g scale.

With both, CTRL1 keeps FS = 00 and the phone lying flat reads z =
16424 counts, 9.82 m/s^2 at the reported scale of 0.000598 (before
the second patch: 1960 counts, 1.17 m/s^2, with CTRL1 = 0x07).

On spi-gpio the very first transfer was also lost, for a reason in
spi-gpio itself (SCK is not at its idle level when CS first goes
active); that fix will be sent separately to the SPI list.

Tested over SPI only, in 4-wire mode. Over I2C the first patch changes
nothing: the datasheet takes only the 7 low bits of the I2C sub-address
as the register address, and auto-increment comes from IF_ADD_INC on
both buses.

Datasheet: https://www.st.com/resource/en/datasheet/lis2ds12.pdf
(SPI protocol in 6.2, I2C sub-address in 6.1.1, CTRL1 in 8.9)

These were tested on v7.3 with our tree for the phone; the series is
rebased onto next-20261214, where it builds without new warnings with
W=1 (arm64) and passes checkpatch --strict.

How these patches were made: the fixes come from my port of Linux to
this phone, whose code Claude (an AI coding assistant by Anthropic)
and I write together. I decided what to fix and how, and tested the
fixes on the phone. The versions posted here are Claude's work: Claude
brought them to upstream standards, rebased them onto linux-next,
checked the facts against the LIS2DS12 datasheet and wrote these
messages. I have read the code and I am responsible for them.

---
Changes in v2:
- 1/2: keep CTRL2.IF_ADD_INC set in the 3-wire mode write to CTRL2,
  which replaced the whole register (Sashiko, forwarded by Joshua
  Crofts). On the phone CTRL2 reads 0x04 after reset; the 3-wire mode
  itself is not tested, the phone's bus is 4-wire.
- 2/2: add Joshua's Reviewed-by.
- Link to v1: https://patch.msgid.link/20261215-st-accel-lis2ds12-v1-0-103b50e633f1@gmail.com

---
Karp Arabachyan (2):
      iio: accel: st_accel: Fix register reads over SPI on the LIS2DS12
      iio: accel: st_accel: Don't write axis enable bits on the LIS2DS12

 drivers/iio/accel/st_accel_core.c | 11 +++++------
 1 file changed, 5 insertions(+), 6 deletions(-)
---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-st-accel-lis2ds12-d37122775cc2

Best regards,
--  
Karp Arabachyan <karpacho8@gmail.com>

