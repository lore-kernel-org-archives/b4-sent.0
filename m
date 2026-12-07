From: Igor Velkov <iav@iav.lv>
Date: Mon, 07 Dec 2026 18:04:52 +0000
Subject: [PATCH] arm64: dts: amlogic: meson-g12b-odroid-n2: use FAST_READ
 for the SPI NOR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-b4-n2-spi-nor-fast-read-v1-1-43ca235e658c@iav.lv>
X-B4-Tracking: v=1; b=H4sIAEP1FmsC/x3MwQqDMAyA4VeRnA20mXS4VxkeoqYulyrJGELx3
 Vc8fof/r+BiKg6vroLJT1330hD7DpYPl01Q12agQClSeOI8YCH0Q7Hshpn9iya84jgknjNFHpc
 HtPowyXre5/d0XX88q58jaQAAAA==
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>
Cc: Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1433; i=iav@iav.lv;
 h=from:subject:message-id; bh=SgvZJYRBt5btlzQS+F8nTAp3uClZhYdts9Q2y7VxPaA=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNliX121CjIqAnd3sggkMG47/u/qsRfXE8+9YpixK67ZW
 TjFZT9/RykLgxgXg6yYIsuEQxq3MpZc/evvYf4AZg4rE8gQBi5OAZiI/StGhj7FbUWCx+W2rrzK
 tfj0jf93Kj6eubbg5RPeDbbSbNqT+qMYGZYv7LJbaD7rtavWTtWw8PJd12/NsJm3u13tm3kh43L
 PjSwA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MX25U6435F is rated for 104 MHz with FAST_READ (0Bh) but 50 MHz
with READ (03h). The node asks for 104 MHz without m25p,fast-read, so
the SPI NOR core reads with 03h above its rating: on ODROID-N2+ at
111 MHz, 36 of 50 4 KiB blocks read back wrong.

Set m25p,fast-read. 0Bh read 200 of 200 blocks correctly at both
111 MHz and 74 MHz, the rate spifc picks once its divider rounds up.

Fixes: a084eaf3096c ("arm64: dts: meson-g12b-odroid-n2: add SPIFC controller node")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
Tested with an overlay enabling spifc (eMMC at 4 bits, SW1 at SPI).
Divider fix: e547ac8cabe6, spi for-7.5. 03h at 74 MHz also passed but
exceeds its 50 MHz rating.
---
 arch/arm64/boot/dts/amlogic/meson-g12b-odroid-n2.dtsi | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/amlogic/meson-g12b-odroid-n2.dtsi b/arch/arm64/boot/dts/amlogic/meson-g12b-odroid-n2.dtsi
index edb7ed6b0ec0..ada12e5ae0c3 100644
--- a/arch/arm64/boot/dts/amlogic/meson-g12b-odroid-n2.dtsi
+++ b/arch/arm64/boot/dts/amlogic/meson-g12b-odroid-n2.dtsi
@@ -300,6 +300,7 @@ mx25u64: flash@0 {
 		compatible = "mxicy,mx25u6435f", "jedec,spi-nor";
 		reg = <0>;
 		spi-max-frequency = <104000000>;
+		m25p,fast-read;
 	};
 };
 

---
base-commit: 49db8ad2807a09ca535c26eaac1b4dfe13b8db9f
change-id: 20261207-b4-n2-spi-nor-fast-read-946abf21a9c3

Best regards,
-- 
Igor Velkov <iav@iav.lv>

