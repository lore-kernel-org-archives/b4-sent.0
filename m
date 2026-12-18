From: Haipeng Lin <jimmie.lin@gmail.com>
Date: Fri, 18 Dec 2026 00:02:12 -0500
Subject: [PATCH 6/6] arm64: dts: mediatek: add Motorola Moto Pad 2026
 (sycamore)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-mt6835-minimal-v1-6-3020a777e8e6@gmail.com>
References: <20261218-b4-mt6835-minimal-v1-0-3020a777e8e6@gmail.com>
In-Reply-To: <20261218-b4-mt6835-minimal-v1-0-3020a777e8e6@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Sean Wang <sean.wang@mediatek.com>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Thomas Gleixner <tglx@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 linux-watchdog@vger.kernel.org, Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797570141; l=2039;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=f26xWelbtUutd260Y8RYRcyoZGZzgb4lUBUjHaGNzFo=;
 b=TC0WQPHzeWIBXrjglBVe14Pm5FESJwvVqWn7Zq4snT3PzvLvzo74830Ll1BcDl6EyzbraU/hv
 Iv0SjRCdx6XAA28zpnyjbGRaor+fXCNYa9dJP+Qp8zt0VJErdwfqANW
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the initial board devicetree for the Motorola Moto Pad 2026
(XT2575), an MT6835 tablet with 8 GiB of RAM manufactured by Lenovo
under the codename "sycamore".

Describes the board and its memory node. The bootloader updates the
memory node at boot with the detected DRAM layout.

Signed-off-by: Haipeng Lin <jimmie.lin@gmail.com>
---
 arch/arm64/boot/dts/mediatek/Makefile              |  1 +
 .../boot/dts/mediatek/mt6835-lenovo-sycamore.dts   | 22 ++++++++++++++++++++++
 2 files changed, 23 insertions(+)

diff --git a/arch/arm64/boot/dts/mediatek/Makefile b/arch/arm64/boot/dts/mediatek/Makefile
index a86fb313b1a9..fd33d1de83c7 100644
--- a/arch/arm64/boot/dts/mediatek/Makefile
+++ b/arch/arm64/boot/dts/mediatek/Makefile
@@ -6,6 +6,7 @@ dtb-$(CONFIG_ARCH_MEDIATEK) += mt6795-evb.dtb
 dtb-$(CONFIG_ARCH_MEDIATEK) += mt6795-sony-xperia-m5.dtb
 dtb-$(CONFIG_ARCH_MEDIATEK) += mt6797-evb.dtb
 dtb-$(CONFIG_ARCH_MEDIATEK) += mt6797-x20-dev.dtb
+dtb-$(CONFIG_ARCH_MEDIATEK) += mt6835-lenovo-sycamore.dtb
 dtb-$(CONFIG_ARCH_MEDIATEK) += mt7622-rfb1.dtb
 dtb-$(CONFIG_ARCH_MEDIATEK) += mt7622-bananapi-bpi-r64.dtb
 dtb-$(CONFIG_ARCH_MEDIATEK) += mt7981b-cudy-wr3000-v1.dtb
diff --git a/arch/arm64/boot/dts/mediatek/mt6835-lenovo-sycamore.dts b/arch/arm64/boot/dts/mediatek/mt6835-lenovo-sycamore.dts
new file mode 100644
index 000000000000..1856789602ef
--- /dev/null
+++ b/arch/arm64/boot/dts/mediatek/mt6835-lenovo-sycamore.dts
@@ -0,0 +1,22 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+/*
+ * Motorola Moto Pad (2026) (XT2575, Lenovo codename "sycamore").
+ *
+ * Copyright (c) 2026 Haipeng Lin <jimmie.lin@gmail.com>
+ */
+
+/dts-v1/;
+
+#include "mt6835.dtsi"
+
+/ {
+	model = "Motorola Moto Pad (2026) (XT2575)";
+	compatible = "lenovo,sycamore", "mediatek,mt6835";
+	chassis-type = "tablet";
+
+	/* 8 GiB. This node is updated by the bootloader at boot. */
+	memory@40000000 {
+		device_type = "memory";
+		reg = <0 0x40000000 2 0>;
+	};
+};

-- 
2.56.1

