From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 03 Dec 2026 22:29:17 -0300
Subject: [PATCH] clk: qcom: gcc-sdm660: Use floor ops for the QUP SPI
 clocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-sdm660-qup-spi-floor-v1-1-4836670e274c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBA0auQWTtJW6SNXMW4wDKVIUJrB4wJ4
 e5WXL7F/xsIZSaBttog05uF41ygTxX4oZsfhNwXg1HGaqNqlH6yVuFrTSiJMTxjzGjOnXeNcsH
 pC5Q0ZQr8ObbX29+y3kfyy+8F+/4FjxKX03gAAAA=
X-Change-ID: 20261203-sdm660-qup-spi-floor-24ac7507f719
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: Rob Herring <robh@kernel.org>, Craig Tatlor <ctatlor97@gmail.com>, 
 Taniya Das <taniya.das@oss.qualcomm.com>, linux-arm-msm@vger.kernel.org, 
 linux-clk@vger.kernel.org, Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796347756; l=4459;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=zFiBo6GtIZ+HPtCEe8NnyRl/6y19t+kmFUsPvMnOwyc=;
 b=97WQ/sl84aE2hB+F10zU9yEIYxSEG7zJxOLtGi9XDlcvi/0zGe26XblpXD5yynMAEXkOHaDRr
 6iIpkWQbKnDAas2cRXUsu58DYf0eMfuzUL0epCwp13jaFFzgGcOf1D8
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The QUP SPI driver sets each transfer's speed as the rate of its core
clock, and the SPI core takes that speed as a maximum. These clocks
round a request up to the next rate in their table instead, so a device
whose spi-max-frequency is 26 MHz is clocked at 50 MHz, the rate after
25 MHz.

Use floor ops for them, as is done for the SDCC clocks.

Fixes: f2a76a2955c0 ("clk: qcom: Add Global Clock controller (GCC) driver for SDM660")
Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
Found on a Motorola Moto X4 (SDM630), whose board file is not in
mainline yet, on sdm660-mainline's kernel: its CS47L35 codec, with
spi-max-frequency at 26 MHz, was clocked at 50 MHz,
gcc_blsp2_qup3_spi_apps_clk reading 50000000; with this patch it reads
25000000, and the codec's register map, read back over SPI 1000 times,
does not change. Only that clock was exercised; the other seven have the
same table.

The vendor's kernel runs that bus at 25 MHz, its SPI driver picking the
highest rate at or below the request:
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/drivers/spi/spi_qsd.c#L235-L283
and the codec's limit in its device tree:
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/arch/arm/boot/dts/qcom/sdm660-moto-audio.dtsi#L239
---
 drivers/clk/qcom/gcc-sdm660.c | 16 ++++++++--------
 1 file changed, 8 insertions(+), 8 deletions(-)

diff --git a/drivers/clk/qcom/gcc-sdm660.c b/drivers/clk/qcom/gcc-sdm660.c
index 5d00f1fd4d53..8ef4bed8ec3c 100644
--- a/drivers/clk/qcom/gcc-sdm660.c
+++ b/drivers/clk/qcom/gcc-sdm660.c
@@ -307,7 +307,7 @@ static struct clk_rcg2 blsp1_qup1_spi_apps_clk_src = {
 		.name = "blsp1_qup1_spi_apps_clk_src",
 		.parent_data = gcc_parent_data_xo_gpll0_gpll0_early_div,
 		.num_parents = ARRAY_SIZE(gcc_parent_data_xo_gpll0_gpll0_early_div),
-		.ops = &clk_rcg2_ops,
+		.ops = &clk_rcg2_floor_ops,
 	},
 };
 
@@ -335,7 +335,7 @@ static struct clk_rcg2 blsp1_qup2_spi_apps_clk_src = {
 		.name = "blsp1_qup2_spi_apps_clk_src",
 		.parent_data = gcc_parent_data_xo_gpll0_gpll0_early_div,
 		.num_parents = ARRAY_SIZE(gcc_parent_data_xo_gpll0_gpll0_early_div),
-		.ops = &clk_rcg2_ops,
+		.ops = &clk_rcg2_floor_ops,
 	},
 };
 
@@ -363,7 +363,7 @@ static struct clk_rcg2 blsp1_qup3_spi_apps_clk_src = {
 		.name = "blsp1_qup3_spi_apps_clk_src",
 		.parent_data = gcc_parent_data_xo_gpll0_gpll0_early_div,
 		.num_parents = ARRAY_SIZE(gcc_parent_data_xo_gpll0_gpll0_early_div),
-		.ops = &clk_rcg2_ops,
+		.ops = &clk_rcg2_floor_ops,
 	},
 };
 
@@ -391,7 +391,7 @@ static struct clk_rcg2 blsp1_qup4_spi_apps_clk_src = {
 		.name = "blsp1_qup4_spi_apps_clk_src",
 		.parent_data = gcc_parent_data_xo_gpll0_gpll0_early_div,
 		.num_parents = ARRAY_SIZE(gcc_parent_data_xo_gpll0_gpll0_early_div),
-		.ops = &clk_rcg2_ops,
+		.ops = &clk_rcg2_floor_ops,
 	},
 };
 
@@ -466,7 +466,7 @@ static struct clk_rcg2 blsp2_qup1_spi_apps_clk_src = {
 		.name = "blsp2_qup1_spi_apps_clk_src",
 		.parent_data = gcc_parent_data_xo_gpll0_gpll0_early_div,
 		.num_parents = ARRAY_SIZE(gcc_parent_data_xo_gpll0_gpll0_early_div),
-		.ops = &clk_rcg2_ops,
+		.ops = &clk_rcg2_floor_ops,
 	},
 };
 
@@ -494,7 +494,7 @@ static struct clk_rcg2 blsp2_qup2_spi_apps_clk_src = {
 		.name = "blsp2_qup2_spi_apps_clk_src",
 		.parent_data = gcc_parent_data_xo_gpll0_gpll0_early_div,
 		.num_parents = ARRAY_SIZE(gcc_parent_data_xo_gpll0_gpll0_early_div),
-		.ops = &clk_rcg2_ops,
+		.ops = &clk_rcg2_floor_ops,
 	},
 };
 
@@ -522,7 +522,7 @@ static struct clk_rcg2 blsp2_qup3_spi_apps_clk_src = {
 		.name = "blsp2_qup3_spi_apps_clk_src",
 		.parent_data = gcc_parent_data_xo_gpll0_gpll0_early_div,
 		.num_parents = ARRAY_SIZE(gcc_parent_data_xo_gpll0_gpll0_early_div),
-		.ops = &clk_rcg2_ops,
+		.ops = &clk_rcg2_floor_ops,
 	},
 };
 
@@ -550,7 +550,7 @@ static struct clk_rcg2 blsp2_qup4_spi_apps_clk_src = {
 		.name = "blsp2_qup4_spi_apps_clk_src",
 		.parent_data = gcc_parent_data_xo_gpll0_gpll0_early_div,
 		.num_parents = ARRAY_SIZE(gcc_parent_data_xo_gpll0_gpll0_early_div),
-		.ops = &clk_rcg2_ops,
+		.ops = &clk_rcg2_floor_ops,
 	},
 };
 

---
base-commit: 799dd936553182df5770dde7f38d94c8337df75a
change-id: 20261203-sdm660-qup-spi-floor-24ac7507f719

Best regards,
--  
Fabricio Akio <fabricioakio@gmail.com>

