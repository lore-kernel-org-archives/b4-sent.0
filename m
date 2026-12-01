From: Shigeaki Asai <y-asai.0816@docomonet.jp>
Date: Tue, 01 Dec 2026 10:32:28 +0900
Subject: [PATCH] ARM: dts: exynos: Increase minimal ACLK400_DISP1 frequency
 on Odroid XU3/XU4
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-odroid-aclk400-disp1-v1-1-bb2e79570996@docomonet.jp>
X-B4-Tracking: v=1; b=H4sIAKsjDmsC/yXMwQ6CMAyA4VchPdtkXYiAr2I8zLVo0TCyqiEhv
 DsTjt/h/xcwySoGl2qBLD81TWMBnSqIzzA+BJWLwTt/Ju8IE+ekjCG+X7VzyGoTYd02Dbcd9SF
 6KOmUpdd5315vh+17HyR+/i9Y1w0leJh6eAAAAA==
X-Change-ID: 20261201-odroid-aclk400-disp1-4877d891fac2
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Shigeaki Asai <y-asai.0816@docomonet.jp>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796088764; l=2677;
 i=y-asai.0816@docomonet.jp; s=20261004; h=from:subject:message-id;
 bh=ygWOzhM6DezHQArYbEN9wXaaC8geZZ2g0J3XCGzyhi0=;
 b=9bnrB8C23OI8vl7XHX0xYXSDLACipxV8mLZiiF6K7WapU/hhZB1QtZN++D/4TbWc/bR4xSfGX
 bfT0umjGrdYClQNQJif9Mu+3ljMecwEcv8ExrfeRL5Q6k89QhLbxUeY
X-Developer-Key: i=y-asai.0816@docomonet.jp; a=ed25519;
 pk=jkd95ViSn8i/X3oPMHYG1A8mae8IOwOKGE64kzLqC5c=
X-Endpoint-Received: by B4 Relay for y-asai.0816@docomonet.jp/20261004 with auth_id=1110
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ACLK400_DISP1 feeds internal buses of the display subsystem, including
the Mixer. When it is set to 120MHz, the Mixer cannot handle two XRGB
planes at FullHD 60Hz: DMA underruns make it read past the configured
buffer, which causes an IOMMU page fault and a kernel panic:

  exynos-sysmmu 14650000.sysmmu: 14450000.mixer: [READ] PAGE FAULT occurred at 0x22fe9000
  Kernel panic - not syncing: Unrecoverable System MMU Fault!

devfreq lowers the bus to 120MHz because the Mixer traffic is not
visible in the PPMU events.

The same change was proposed for exynos5420.dtsi in 2019, and Krzysztof
agreed to this workaround if a TODO comment explains it, but it was not
resent. The bus OPP tables are now in exynos5422-odroid-core.dtsi, so
use 150MHz, derived from the 600MHz DPLL, as the lowest OPP of bus_disp1
there and add the TODO comment. This affects all boards using that file
(XU3, XU3 Lite, XU4 and HC1).

Tested on an ODROID-XU4 (Exynos5422) with Kodi on a 7.3.4 kernel
(LibreELEC), showing the GUI and a video as two FullHD XRGB planes.
At 120MHz the page fault happened within a minute (within 10 seconds
with bus_disp1 fixed to 120MHz). At 150MHz it did not happen in about
10 minutes.

The problem was investigated and this patch was prepared with the help
of Claude (AI).

Link: https://lore.kernel.org/all/20190319132601.3589-1-m.szyprowski@samsung.com/
Suggested-by: Marek Szyprowski <m.szyprowski@samsung.com>
Signed-off-by: Shigeaki Asai <y-asai.0816@docomonet.jp>
---
 arch/arm/boot/dts/samsung/exynos5422-odroid-core.dtsi | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/arch/arm/boot/dts/samsung/exynos5422-odroid-core.dtsi b/arch/arm/boot/dts/samsung/exynos5422-odroid-core.dtsi
index 2f5b8602e020..a74d07ac264c 100644
--- a/arch/arm/boot/dts/samsung/exynos5422-odroid-core.dtsi
+++ b/arch/arm/boot/dts/samsung/exynos5422-odroid-core.dtsi
@@ -248,9 +248,15 @@ opp01 {
 	bus_disp1_opp_table: opp-table-14 {
 		compatible = "operating-points-v2";
 
-		/* derived from 600MHz DPLL */
+		/*
+		 * derived from 600MHz DPLL
+		 * TODO: below 150MHz the Mixer cannot handle two XRGB FullHD
+		 * planes at 60Hz, because devfreq does not see the Mixer
+		 * traffic. Remove this once the Mixer requests its bandwidth
+		 * via the interconnect framework.
+		 */
 		opp00 {
-			opp-hz = /bits/ 64 <120000000>;
+			opp-hz = /bits/ 64 <150000000>;
 		};
 		opp01 {
 			opp-hz = /bits/ 64 <200000000>;

---
base-commit: e8ea0df3106d95bc48a14a275e49946510351cba
change-id: 20261201-odroid-aclk400-disp1-4877d891fac2

Best regards,
--  
Shigeaki Asai <y-asai.0816@docomonet.jp>

