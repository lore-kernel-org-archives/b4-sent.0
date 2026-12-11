From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Fri, 11 Dec 2026 04:48:13 +0000
Subject: [PATCH v4 2/2] arm64: dts: allwinner: orangepi-zero2: Enable GPU
 DVFS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-h616-zero2-dt-v4-2-51730d5bcd90@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796964492; l=943;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=2VPQ89LdbQIbYeJKcI9d/UV/x0hgMKQXQJH7Qt7dD5E=;
 b=gRWfMbVPEr8Wz+Dd836E6DWm+Og4VlmT7CV1a68g+umcGYz7SCRrNOw9V1jtxD2Sf8pw1F6JO
 nzoRBoXOGY3D7ej/jTlc3poH/GFeLIlikXkvKxI2pbOWO9T18E2SKDj
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Mali-G31 on the Orange Pi Zero2 runs at a fixed clock. Include the
H616 GPU OPP table so that the GPU can be scaled between 306 and
600 MHz with load. The voltage window of every operating point overlaps
the 900 to 990 mV range of the GPU supply (AXP305 DCDCC).

Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 arch/arm64/boot/dts/allwinner/sun50i-h616-orangepi-zero2.dts | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/allwinner/sun50i-h616-orangepi-zero2.dts b/arch/arm64/boot/dts/allwinner/sun50i-h616-orangepi-zero2.dts
index 7053b725e3b9..cb096817c461 100644
--- a/arch/arm64/boot/dts/allwinner/sun50i-h616-orangepi-zero2.dts
+++ b/arch/arm64/boot/dts/allwinner/sun50i-h616-orangepi-zero2.dts
@@ -7,6 +7,7 @@
 
 #include "sun50i-h616-orangepi-zero.dtsi"
 #include "sun50i-h616-cpu-opp.dtsi"
+#include "sun50i-h616-gpu-opp.dtsi"
 
 / {
 	model = "OrangePi Zero2";

-- 
2.55.0

