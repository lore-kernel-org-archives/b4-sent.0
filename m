From: Igor Velkov <iav@iav.lv>
Date: Mon, 30 Nov 2026 22:01:46 +0000
Subject: [PATCH 2/5] arm: dts: meson-g12b-odroid-n2-u-boot: resample the
 eMMC input
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-n2-emmc-adj-ddr52-v1-2-95dbefeda608@iav.lv>
References: <20261130-n2-emmc-adj-ddr52-v1-0-95dbefeda608@iav.lv>
In-Reply-To: <20261130-n2-emmc-adj-ddr52-v1-0-95dbefeda608@iav.lv>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Sean Anderson <sanderson@brivo.com>, u-boot-amlogic@groups.io, 
 u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, Peng Fan <peng.fan@nxp.com>, 
 Jaehoon Chung <jh80.chung@samsung.com>, 
 Tanmay Kathpalia <tanmay.kathpalia@altera.com>, Nick Xie <nick@khadas.com>, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2660; i=iav@iav.lv;
 h=from:subject:message-id; bh=Jg2VHqyDliYUTnvbuZ9Q6t0WCOh2DQU+HxjardxYxmc=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNm8n4LnHpy16tpMdxkH9jPc+TWzsh6vfME1zSNDcf8Jm
 Wl7jF597ihlYRDjYpAVU2SZcEjjVsaSq3/9PcwfwMxhZQIZwsDFKQAT+SnIyHBhtZBF01bjovio
 T1uWHYl+0xJxQaDq5JmLrz69T+K/33KEkeEn26vWeLPf/d9Zv8+9P8PTi7nhAt+M1wt3bRK6avd
 021pOAA==
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit f7e3eaebd300 ("mmc: meson: Parse devicetree properties") the
max-frequency from the devicetree, 200 MHz for the ODROID-N2 eMMC,
replaces the 40 MHz limit of the driver, and high speed mode runs at
50 MHz. With core phase 180, TX phase 0 and ADJUST not written, at that
clock:

- N2+, Kingston Y29128: CRC errors in the 8-bit and 4-bit bus tests,
  fallback to 1 bit, multi-block reads fail there.
- N2, Kingston Y29128: about 120 of 121 boots passed on one day, 0 of 15
  reads of 256 MiB over 5 cold boots on another.
- N2, SanDisk SDW32G: reads and writes fail.

A clock phase does not fix all modes: on N2+ with SDW32G 8-bit high speed
mode needs TX phase = core phase + 90 degrees, and legacy mode reads fail
with that setting.

With ADJ_EN set, core phase 180 and TX phase 0, the failing ADJ_DELAY
values out of 0..19 in high speed mode (the clock divider at 50 MHz is
20) are 10 on N2 with Y29128 and with SDW32G, 9..10 on N2+ with SDW32G.
Set the delay to 4; it applies at all clock rates, including card
identification. Debug builds writing ADJUST = 0x00042000 (ADJ_EN,
ADJ_DELAY 4) passed 240 of 240 reads of 256 MiB and 80 of 80 writes of
16 MiB over 20 cold boots of four board and module pairs: N2+ with
SDW32G, N2 with Kingston Y29256, Y29128 and SDW32G.

Tested with this and the previous patch, started with "go" from an
Armbian build of U-Boot v2026.07. Reads are 256 MiB compared with a read
from that U-Boot, writes are 16 MiB read back, with CLOCK = 0x254 and
ADJUST = 0x00042000 on the eMMC each time:

- N2, SanDisk SDW32G, 3 cold boots: "MMC High Speed (52MHz)", 8-bit;
  9 of 9 reads, 3 of 3 writes.
- N2+, Kingston Y29256, 2 warm resets: "MMC High Speed (52MHz)", 8-bit;
  6 of 6 reads, 2 of 2 writes.

Linux runs these boards in HS200, and its resampling tuning sets ADJ_EN
with a delay of its own: 2 on N2 with Y29256, 0 on N2+ with SDW32G.

ODROID-N2 and N2+ run the same U-Boot build with this devicetree.

Fixes: f7e3eaebd300 ("mmc: meson: Parse devicetree properties")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 arch/arm/dts/meson-g12b-odroid-n2-u-boot.dtsi | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/arch/arm/dts/meson-g12b-odroid-n2-u-boot.dtsi b/arch/arm/dts/meson-g12b-odroid-n2-u-boot.dtsi
index a92f9e9ff13..d1da59563ed 100644
--- a/arch/arm/dts/meson-g12b-odroid-n2-u-boot.dtsi
+++ b/arch/arm/dts/meson-g12b-odroid-n2-u-boot.dtsi
@@ -11,3 +11,8 @@
 	status = "okay";
 	vref-supply = <&vddao_1v8>;
 };
+
+/* The driver does not tune the input resampling, use a fixed delay */
+&sd_emmc_c {
+	amlogic,adj-delay = <4>;
+};

-- 
2.43.0

