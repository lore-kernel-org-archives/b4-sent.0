From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH v16 0/7] mtd: rawnand: Add Cortina CS7542 NAND controller
 support
Date: Sat, 19 Dec 2026 17:39:03 +0300
Message-Id: <20261219-b4-cs7542-nand-v16-0-76c5fac6bae5@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XU227jIBAG4FepfL00MwPm0Kt9j1UvOAyNV4lT2
 WnUqsq7F9JKyxrt9hLM98vgH78PKy8Tr8PD3fuw8GVap9NcBqh/3A3PC+fp9fbw1+PneH0Jvzm
 ey8wwlJn9tJ5Py9tNX7CuGwhII5IUQYm4mlGRmP2cxAUFCBMZjYuAyPTz6einw308HYcafqH/c
 yrcJZfBarCjVFsuWz52XBYOQSdUGBGIt1y1XHdcFS4tK2uzzjbglo8tNx0fC1djQO8oJJRpy/U
 fToAd14WzDpBMCS85W25aTh03hVtMkpMsuzdmy23LVcdt4SGAtlqpbDBvuWt5f3SucuPKvpWxg
 eOWI7S+PzssH07EjMwBRjRguwD8JuDWvNFqrbORFH0XQG2A7QNq9wLZRN6CJIYuQH4TUNuXnM/
 KOg0Jxi5AtQGuD6j9U1kRsZcawXUBTQEJ+wpgbSAa6ym4BBr+6v+1JMS9n59YTKle7X9dQmucM
 ywBwLh6/YNfWYTFz3FfWfldrDt/OJ7m9Hx4WXdfb+N2x3MSM7+eh+v1A3A7riJxBAAA
X-Change-ID: 20261123-b4-cs7542-nand-87997e300079
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>, 
 Arseniy Krasnov <AVKrasnov@sberdevices.ru>, 
 Thomas Gleixner <tglx@inhell4.tec.linutronix.de>, 
 David Woodhouse <dwmw2@infradead.org>, Fil Dunsky <filipp.dunsky@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-mtd@lists.infradead.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797691144; l=2987;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=RJuVemvdO1u/yOBIbyBYDWEKBjlDuf+7RJ4igXTUeas=;
 b=gI6tDcY0fyKAvvnjYcfZpgrhPppt9C7/VRxSUAH46lCCHHspnCuJB/YNbjWsahobudoaJJVg3
 dP8no8OEDHdCMvbJMo6L9mCt/EN9KLn1aKdA3oL++fxwLqtB8wvO2xA
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CS7542 flash controller supports one 8-bit NAND target on either
chip select. This series adds programmed I/O and supports the Hamming
ECC layout used by Almond+ firmware, software ECC and raw transfers.

The first four patches cover raw NAND page I/O, Macronix OTP locking
and error handling, and software ECC read errors. The last three add
the binding, controller driver and MAINTAINERS entry.

Changes since v15
- Drop the MTD core dependency and the private MTD get/put callbacks.
  Use managed allocations and call nand_cleanup() after unregister.
- Serialize register access and Hamming correction with detach.
- Check ECC strength before scanning a flash-based bad block table.
- Select the default OOB layout before maximizing software BCH.
- Check the ECC region before the first flash BBT access.
- Opt in to monolithic transfers explicitly when ECC is disabled.
- Serialize Macronix OTP transfers and retain the original I/O error.
- Stop software ECC on transfer errors and restore read retry mode.
- Validate SPI NOR and SPI NAND on both chip selects.

I booted these seven patches on an Almond+ from RAM with local board
support on top. The MTD sources and headers matched this series.
All 16 partitions were read-only. Two reads of the first 256 KiB of
the kernel partition matched the SHA-256 digest from Debian. The
Hamming ECC counters showed no corrections or failures.

This test did not cover writes, erase, software ECC or Macronix OTP.
The driver does not guarantee that an open file can survive forced
unbind. I did not test that case on the board.

OpenAI Codex assisted with the changes, review and tests.

Link to v15: https://lore.kernel.org/all/20261212-b4-cs7542-nand-v15-0-178a2b9d060e@gmail.com/

---
Fil Dunsky (7):
      mtd: rawnand: allow explicit monolithic page I/O without ECC
      mtd: rawnand: macronix: serialize OTP access with page I/O
      mtd: rawnand: macronix: preserve OTP errors on mode exit
      mtd: rawnand: stop software ECC on raw read failure
      dt-bindings: mtd: Describe the Cortina CS7542 flash controller
      mtd: rawnand: Add Cortina CS7542 controller support
      MAINTAINERS: Add Cortina CS7542 NAND controller entry

 .../bindings/mtd/cortina,cs7542-flash.yaml         |  336 +++++++
 MAINTAINERS                                        |    7 +
 drivers/mtd/nand/raw/Kconfig                       |   11 +
 drivers/mtd/nand/raw/Makefile                      |    1 +
 drivers/mtd/nand/raw/cs752x_nand.c                 | 1061 ++++++++++++++++++++
 drivers/mtd/nand/raw/internals.h                   |    2 +
 drivers/mtd/nand/raw/nand_base.c                   |   41 +-
 drivers/mtd/nand/raw/nand_macronix.c               |   16 +-
 8 files changed, 1454 insertions(+), 21 deletions(-)
---
base-commit: 714477f6119df563d305f4e231a12bda5e812cbb
change-id: 20261123-b4-cs7542-nand-87997e300079

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

