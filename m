From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Fri, 11 Dec 2026 04:48:12 +0000
Subject: [PATCH v4 1/2] arm64: dts: allwinner: orangepi-zero2: Keep VDD-SYS
 at or above 900 mV
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-h616-zero2-dt-v4-1-51730d5bcd90@gmail.com>
References: <20261211-h616-zero2-dt-v4-0-51730d5bcd90@gmail.com>
In-Reply-To: <20261211-h616-zero2-dt-v4-0-51730d5bcd90@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>, Ryan Walklin <ryan@testtoast.com>, 
 Andre Przywara <andre.przywara@arm.com>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796964492; l=1135;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=ro/WVVeFRExLTSX3U6h3F9l+kQXPj1CjldeIPBihqPU=;
 b=lf28fxloFVBY09M3gvrdYDmoSJnDACXARsFcBWfwIGd5pcfV7sPb+/HXY0TqdPter56Qo+XlX
 SYawhJ+ykMPAbNsiKC5jDer6HPpJQ1B0zmFkUPp6xQETfFjcTglAk2/
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Orange Pi Zero2 the AXP305 DCDCC rail feeds the Mali-G31 and
VDD-SYS, which includes the video engine. With GPU DVFS the rail drops
to 810 mV at the lowest GPU OPPs, and 4K H.265 decodes then produce
corrupted CTBs. Raise the regulator minimum to 900 mV, the DCDCC power-on
default, which is still within the allowed range of the lower GPU OPPs.

Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 arch/arm64/boot/dts/allwinner/sun50i-h616-orangepi-zero2.dts | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/allwinner/sun50i-h616-orangepi-zero2.dts b/arch/arm64/boot/dts/allwinner/sun50i-h616-orangepi-zero2.dts
index 2f8a16d1c9aa..7053b725e3b9 100644
--- a/arch/arm64/boot/dts/allwinner/sun50i-h616-orangepi-zero2.dts
+++ b/arch/arm64/boot/dts/allwinner/sun50i-h616-orangepi-zero2.dts
@@ -114,7 +114,7 @@ reg_dcdca: dcdca {
 
 			reg_dcdcc: dcdcc {
 				regulator-always-on;
-				regulator-min-microvolt = <810000>;
+				regulator-min-microvolt = <900000>;
 				regulator-max-microvolt = <990000>;
 				regulator-name = "vdd-gpu-sys";
 			};

-- 
2.55.0

