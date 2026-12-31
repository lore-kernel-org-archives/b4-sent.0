From: Petr Hodina <petr.hodina@protonmail.com>
Date: Thu, 31 Dec 2026 20:23:19 +0100
Subject: [PATCH v3 14/14] configs: pinephone-pro-rk3399: add a DFU alt
 setting for the SPI NOR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-pinephone-pro-defconfig-v3-14-6695bcd44f80@protonmail.com>
References: <20261231-b4-pinephone-pro-defconfig-v3-0-6695bcd44f80@protonmail.com>
In-Reply-To: <20261231-b4-pinephone-pro-defconfig-v3-0-6695bcd44f80@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Simon Glass <sjg@chromium.org>, 
 Philipp Tomsich <philipp.tomsich@vrull.eu>, 
 Kever Yang <kever.yang@rock-chips.com>, 
 Quentin Schulz <quentin.schulz@cherry.de>, 
 Peter Robinson <pbrobinson@gmail.com>, Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, Ondrej Jirman <megi@xff.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>, 
 Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 David Heidelberg <david@ixit.cz>, Rudraksha Gupta <guptarud@gmail.com>, 
 Lukasz Majewski <lukma@nabladev.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798744990; l=1056;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=kXDZI1uU8Leym3B3a2Vx+m7gvMve3IsqrMTsceYRopA=;
 b=kxxQJ+cvlIfGxCLmKHU3E1XViaYUeNhvb78cb4dOLzrkoaBvWdBigujOadJn1g/o7BahIntlA
 B1WMJWmTXXRB55qwFUJS5ObkRjY6jBB7ubRHSCCDOCHDw6bHc7CuA4/
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Define dfu_alt_info with a single entry that maps the whole 16 MiB
SPI NOR on bus 1, chip select 0 to "u-boot-spi". With this
"dfu 0" from the U-Boot prompt exposes it, so u-boot-rockchip-spi.bin
can be flashed over USB without going through maskrom:

  dfu-util -a u-boot-spi -D u-boot-rockchip-spi.bin

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
Acked-by: Quentin Schulz <quentin.schulz@cherry.de>
---
 include/configs/pinephone-pro-rk3399.h | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/include/configs/pinephone-pro-rk3399.h b/include/configs/pinephone-pro-rk3399.h
index 9cd44473439..9e5d3800347 100644
--- a/include/configs/pinephone-pro-rk3399.h
+++ b/include/configs/pinephone-pro-rk3399.h
@@ -10,7 +10,8 @@
 #define ROCKCHIP_DEVICE_SETTINGS \
 		"stdin=serial,usbkbd\0" \
 		"stdout=serial,vidconsole\0" \
-		"stderr=serial,vidconsole\0"
+		"stderr=serial,vidconsole\0" \
+		"dfu_alt_info=sf 1:0=u-boot-spi raw 0x0 0x1000000\0"
 
 #include <configs/rk3399_common.h>
 

-- 
2.56.1

