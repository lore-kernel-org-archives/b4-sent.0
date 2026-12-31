From: Long Zhao <longzhao@ambarella.com>
Date: Thu, 31 Dec 2026 16:48:30 +0800
Subject: [PATCH 3/3] arm64: dts: ambarella: cv75: add the SDIO IOMUX window
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-cv75-mmc-pinctrl-v1-3-0584847679f4@ambarella.com>
References: <20261231-b4-cv75-mmc-pinctrl-v1-0-0584847679f4@ambarella.com>
In-Reply-To: <20261231-b4-cv75-mmc-pinctrl-v1-0-0584847679f4@ambarella.com>
To: Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-gpio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, soc@lists.linux.dev, 
 Long Zhao <longzhao@ambarella.com>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798706916; l=929;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=8oKu6DbDfvR5KOTs0vlc/mGL8d4fp0Jd0wbQ6tOmME0=;
 b=fzbtbfgZLB3yj0TxfvdDd6VU0iJyQZCWY5bBB+x8RqkoE2Ro1sAFlcQd5sxytJ8cYGm3q1wyf
 kVyya3+sMnjAqcgicDBF4QPKcYRpYvKxBw8mMN7BDqvGCY8G6LmCYMa
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The pin controller also owns the SDIO IOMUX block at 0xe4011000.
Describe it as the second register window so the SD pin groups are
programmed in the right block.

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
 arch/arm64/boot/dts/ambarella/cv75.dtsi | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/ambarella/cv75.dtsi b/arch/arm64/boot/dts/ambarella/cv75.dtsi
index c36b6af48237..0222d2e031f5 100644
--- a/arch/arm64/boot/dts/ambarella/cv75.dtsi
+++ b/arch/arm64/boot/dts/ambarella/cv75.dtsi
@@ -87,7 +87,8 @@ uart0: serial@e4000000 {
 
 			pinctrl: pinctrl@e4010000 {
 				compatible = "ambarella,cv75-pinctrl";
-				reg = <0xe4010000 0x1000>;
+				reg = <0xe4010000 0x1000>, <0xe4011000 0x1000>;
+				reg-names = "iomux", "sdio-iomux";
 				ambarella,drive-strength-syscon = <&rct>;
 				ambarella,pull-syscon = <&s_scratchpad_syscon>;
 

-- 
2.34.1

