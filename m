From: Igor Velkov <iav@iav.lv>
Date: Mon, 30 Nov 2026 22:01:49 +0000
Subject: [PATCH 5/5] arm: dts: meson-g12b-odroid-n2-u-boot: use DDR52 on
 the eMMC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-n2-emmc-adj-ddr52-v1-5-95dbefeda608@iav.lv>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1780; i=iav@iav.lv;
 h=from:subject:message-id; bh=0tLEoRxvK3I2/Teiryj6y9n+hSzTLaIMu+wb4XX+ROY=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNm8n0LcCycvfnzi0opTrTvNTF3P7N7l9a5tWusujUd2z
 61sOHh8O0pZGMS4GGTFFFkmHNK4lbHk6l9/D/MHMHNYmUCGMHBxCsBELhsy/DOdpqg8p/u2+sUj
 l26yZDYkdL+7LXCB5eQlzcc7OfccqkxmZPh6gvuurXySxJIeyfcS85UfcBunmp733dit/vlOA/e
 pOewA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Set "u-boot,mmc-ddr52" on the eMMC controller of ODROID-N2 and N2+.

In DDR52 the module clock is 100 MHz, clock divider 10. With ADJ_EN set
the failing ADJ_DELAY values are 0 on N2 with Kingston Y29128, 9 on N2
with SanDisk SDW32G and 8..9 on N2+ with SDW32G, so the delay of 4 fits
this mode too. Debug builds setting CFG_DDR and doubling the module
clock, with ADJ_DELAY 4, selected 8-bit DDR52 on all 20 cold boots of
four board and module pairs, N2+ with SDW32G and N2 with Kingston Y29256,
Y29128 and SDW32G, with no read or write errors.

Tested as in "arm: dts: meson-g12b-odroid-n2-u-boot: resample the eMMC
input", with CLOCK = 0x24a:

- N2, SanDisk SDW32G, 3 cold boots: "MMC DDR52 (52MHz)", 8-bit DDR;
  9 of 9 reads, 3 of 3 writes.
- N2+, Kingston Y29256, 2 warm resets: "MMC DDR52 (52MHz)", 8-bit DDR;
  6 of 6 reads, 2 of 2 writes.

The microSD of the N2+ (SanDisk SN256) with the same image runs in "SD
High Speed (50MHz)", 4-bit: 6 of 6 reads, 2 of 2 writes; ADJUST of its
controller reads 0.

On N2 with SDW32G a read of 256 MiB plus crc32 takes 13.8 s at 24 MHz in
the Armbian build of U-Boot v2026.07, 7.5 s in 8-bit high speed mode at
50 MHz and 4.9 s in 8-bit DDR52.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 arch/arm/dts/meson-g12b-odroid-n2-u-boot.dtsi | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm/dts/meson-g12b-odroid-n2-u-boot.dtsi b/arch/arm/dts/meson-g12b-odroid-n2-u-boot.dtsi
index d1da59563ed..915dfd9f05b 100644
--- a/arch/arm/dts/meson-g12b-odroid-n2-u-boot.dtsi
+++ b/arch/arm/dts/meson-g12b-odroid-n2-u-boot.dtsi
@@ -15,4 +15,5 @@
 /* The driver does not tune the input resampling, use a fixed delay */
 &sd_emmc_c {
 	amlogic,adj-delay = <4>;
+	u-boot,mmc-ddr52;
 };

-- 
2.43.0

