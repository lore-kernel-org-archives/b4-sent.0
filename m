From: Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
Date: Mon, 07 Dec 2026 19:43:12 +0000
Subject: [PATCH] media: mn88472: stop the firmware download spilling into
 other registers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-mn88472-fwload-v1-1-3f95fc35d2b0@yahoo.co.uk>
X-B4-Tracking: v=1; b=H4sIAE8MF2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNz3dw8CwsTcyPdtPKc/MQUXQPLZCNjy0TjVBOLJCWgpoKi1LTMCrC
 B0bG1tQAhSsD9YAAAAA==
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, Benjamin Larsson <banan@ludd.ltu.se>, 
 Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796672606; l=4561;
 i=zackary12389@yahoo.co.uk; s=20261206; h=from:subject:message-id;
 bh=Lm1l6TQGEfeaIDjGesZzBylvfmePDPVSODSRUwcLI4U=;
 b=VZHdtP7NuN312EyAgfTc+lQszuoFKaF9oOFDrjCVDya+zN56nUc6eVpGAcBCZEgYM3IAnaBwy
 GnQwGjx/3zxDVILms/vAPlwZ7f62OqmqMU8cMOroV19u7sYBdfjIQ0h
X-Developer-Key: i=zackary12389@yahoo.co.uk; a=ed25519;
 pk=yRSeMhBHcIKS4OJ9N5oEFPFHnV/c552TaZ1tgN95lzw=
X-Endpoint-Received: by B4 Relay for zackary12389@yahoo.co.uk/20261206 with auth_id=1768
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The firmware is written to the program port at bank 0 register 0xf6 in
chunks of up to i2c_wr_max - 1 bytes. Unless bit 5 of register 0xf0 is
set first, the chip auto-increments the register address within each
write, as it does for any other register. The rest of every chunk then
lands in 0xf7-0xff and wraps to 0x00-0x0a.

Two things go wrong as a result, and neither is visible to the driver.
The parity flag (0xf8 bit 4) is clear, and the "already running" check
(0xf5 bit 0) passes.

1. The firmware never starts. Under the current driver, on two Xbox One
   Digital TV Tuners (DiB0700, i2c_wr_max = 22):
   - 0xf1, which the firmware's main loop sets to its revision (0x22 for
     dvb-demod-mn88472-02.fw), reads 0x00;
   - 0xf9/0xfa, which read back its program counter, stay at 0x0000.

2. The DVB-T acquisition settings at 0x02-0x0a are overwritten with
   firmware bytes. They read 10 00 c0 07 d5 26 1f c0 07 instead of the
   reset values 80 ba 91 40 e7 26 ff 1b 09, and nothing writes them
   again.

Panasonic's own driver, as shipped in several set-top box SDKs, writes
0xf0 = 0x20 before every download. With that write first and Linux's
unchanged 21-byte chunks, nothing spills: 0xf7, 0xfd and 0x02-0x0a keep
their values. The firmware also starts at once: 0xf1 reads 0x22 and the
program counter runs. Without it, a download that does run needs one byte
per write.

This has been seen before. In 2014, single-byte writes were found to be
needed and the parity check was found not to show it. In 2015, a smaller
chunk size made the download work on an Astrometa stick. Both were
treated as I2C limits. This patch keeps the chunked download and adds the
missing setup write instead.

Tested with this patch on v6.8, on a cold Xbox One Digital TV Tuner:
- the driver's own download starts the firmware (0xf1 = 0x22, program
  counter running);
- 0xf7, 0xfd and 0x02-0x0a keep their reset values;
- DVBv5 CNR reads 24.8 dB on a UK DVB-T2 mux (32K, 256-QAM).

With the firmware running, its adaptive control works as the vendor
intended: P1 search, interference canceller, LDPC iteration limits and
DVB-T filter modes. On the author's UK DVB-T and DVB-T2 signals, a
side-by-side comparison with a stick without the firmware showed no
reception difference either way.

The MN88473 driver uploads its firmware the same way and probably needs
the same change. It is left alone here because no MN88473 hardware was
available to test it.

The register readings were captured from the I2C bus, and this patch
was drafted with an AI coding assistant (Claude Code).

Fixes: ca25cb54ace0 ("[media] mn88472: Panasonic MN88472 demod driver (DVB-C only)")
Link: https://lore.kernel.org/linux-media/1417990203-758-2-git-send-email-benjamin@southpole.se/
Link: https://lore.kernel.org/linux-media/1424337200-6446-1-git-send-email-a.seppala@gmail.com/
Signed-off-by: Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
---
This is independent of my pending series "media: mn88472: fix PER
counting, add DVB-T BER" (2026-12-06) and applies on its own.

In short: the MN88472 firmware has never run under Linux. The download
leaves the program port auto-incrementing, so most of every chunk lands
in other registers. One setup write before the download fixes it. The
commit message has the evidence, the history and the hardware test.
---
 drivers/media/dvb-frontends/mn88472.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/drivers/media/dvb-frontends/mn88472.c b/drivers/media/dvb-frontends/mn88472.c
index 42b78b9ab..3ef78b832 100644
--- a/drivers/media/dvb-frontends/mn88472.c
+++ b/drivers/media/dvb-frontends/mn88472.c
@@ -428,6 +428,17 @@ static int mn88472_init(struct dvb_frontend *fe)
 
 	dev_info(&client->dev, "downloading firmware from file '%s'\n", name);
 
+	/*
+	 * Keep the program port at 0xf6 from auto-incrementing the register
+	 * address within each write. Without this, all but the first byte
+	 * of every chunk spill into 0xf7-0xff and wrap to 0x00-0x0a, the
+	 * firmware never starts, and the DVB-T acquisition settings at
+	 * 0x02-0x0a are overwritten.
+	 */
+	ret = regmap_write(dev->regmap[0], 0xf0, 0x20);
+	if (ret)
+		goto err_release_firmware;
+
 	ret = regmap_write(dev->regmap[0], 0xf5, 0x03);
 	if (ret)
 		goto err_release_firmware;

---
base-commit: 55b53566aca7ffffa2b0447ffc02e6b1dabca634
change-id: 20261207-mn88472-fwload-09c239a3e48b

Best regards,
-- 
Zack Eckersley Pallett <zackary12389@yahoo.co.uk>

