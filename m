From: Ruiqi Liu <Pnut@vip.qq.com>
Date: Fri, 25 Dec 2026 00:19:18 +0800
Subject: [PATCH v2 2/3] dt-bindings: soc: rockchip: grf: Add USB mass
 storage reboot mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-b4-rk3588-reboot-mode-v2-2-0135b767204d@vip.qq.com>
References: <20261225-b4-rk3588-reboot-mode-v2-0-0135b767204d@vip.qq.com>
In-Reply-To: <20261225-b4-rk3588-reboot-mode-v2-0-0135b767204d@vip.qq.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798129158; l=1854;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=6PcwazLLNTPl3UFvW0/Zaob62k+Fp0bYd7WIKwTQQGQ=;
 b=hgeHKaS9A/x3MSmGixuoxQuTSYxaguzg93svYZwZzg38w5YF/mJDtYaMVVhf+2bGCY3TFh4eu
 09zkwWXh3sZDssUXqQHmVItBFk2aOtrb+MtyvuHwKl0OH519p4svzQ/
X-Developer-Key: i=Pnut@vip.qq.com; a=ed25519;
 pk=CdIoF9l3A1vHgPJXQ58zcWntxB44bGqWSczMOfSm8Xk=
X-Endpoint-Received: by B4 Relay for Pnut@vip.qq.com/20261224 with auth_id=1990
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add BOOT_UMS (REBOOT_FLAG + 12, 0x5242c30c) to the Rockchip boot-mode
header and allow the "mode-ums" property in the GRF reboot-mode schema.

The +12 offset (leaving +10 unused and +11 for BOOT_CHARGING) matches
the fixed ABI already defined in upstream U-Boot
(arch/arm/include/asm/arch-rockchip/boot_mode.h) and handled by
arch/arm/mach-rockchip/boot_mode.c to enter USB Mass Storage mode on
"reboot ums".

Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
 Documentation/devicetree/bindings/soc/rockchip/grf.yaml | 2 +-
 include/dt-bindings/soc/rockchip,boot-mode.h            | 2 ++
 2 files changed, 3 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/soc/rockchip/grf.yaml b/Documentation/devicetree/bindings/soc/rockchip/grf.yaml
index 25bdf1875..b781f8a71 100644
--- a/Documentation/devicetree/bindings/soc/rockchip/grf.yaml
+++ b/Documentation/devicetree/bindings/soc/rockchip/grf.yaml
@@ -248,7 +248,7 @@ allOf:
           patternProperties:
             # Negative look-ahead to disallow unsupported modes. The '$' has to be
             # part of lookahead group to work, instead of trailing outside of ().
-            "^mode-(?!(bootloader$|fastboot$|loader$|normal$|recovery$))": false
+            "^mode-(?!(bootloader$|fastboot$|loader$|normal$|recovery$|ums$))": false
 
   - if:
       properties:
diff --git a/include/dt-bindings/soc/rockchip,boot-mode.h b/include/dt-bindings/soc/rockchip,boot-mode.h
index 4b0914c09..6d4f55613 100644
--- a/include/dt-bindings/soc/rockchip,boot-mode.h
+++ b/include/dt-bindings/soc/rockchip,boot-mode.h
@@ -12,5 +12,7 @@
 #define BOOT_RECOVERY		(REBOOT_FLAG + 3)
  /* enter fastboot mode */
 #define BOOT_FASTBOOT		(REBOOT_FLAG + 9)
+/* enter usb mass storage mode */
+#define BOOT_UMS		(REBOOT_FLAG + 12)
 
 #endif

-- 
Git-157)

