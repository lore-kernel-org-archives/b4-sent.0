From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:21 +0200
Subject: [PATCH v16 55/70] arm64: dts: qcom: msm8996pro: read the GPU speed
 bin from its own fuse
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-55-34de6f321794@oss.qualcomm.com>
References: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
In-Reply-To: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jordan Crouse <jordan@cosmicpenguin.net>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Oleksij Rempel <o.rempel@pengutronix.de>, 
 Jon Hunter <jonathanh@nvidia.com>, 
 Romain Gantois <romain.gantois@bootlin.com>, 
 Robert Marko <robimarko@gmail.com>, Bjorn Andersson <andersson@kernel.org>, 
 Lee Jones <lee@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Ulf Hansson <ulfh@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Ilia Lin <ilia.lin@kernel.org>, Harry Austen <hpausten@protonmail.com>, 
 Yassine Oudjana <y.oudjana@protonmail.com>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, mfd@lists.linux.dev, 
 linux-clk@vger.kernel.org, Krzysztof Kozlowski <krzk@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1876;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=jNWBLk2xii4lzZc+5s0Q4aMvHX/rPlPYzqQdwSLfSyM=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb3Bn2xGk1VZpeuG6blAymLqVLheFVhr42M/x
 I/gTYcS4/SJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9wQAKCRCLPIo+Aiko
 1TJaB/oC1FbicKL17zXixSC0kCsfG4ZYX59eO9laZOI9TceP4M5d1vLFEVCIMIUS4yv1/UzZiQh
 y6VEcs8oeYDaa7A3JyYP6zzhxGAdYRUN378M3BbFsCABmuBWF6yZAZBxMtxELx5+RfGycpACsUB
 woXyIbVDly1DPHd4viuhGE7nJ4R7M96j3qkkcRehZYMOuroxgPlp6szMPslx3Qh5JxcRDlgI7kB
 4GDs1t6ItrPHmPKpgyo0mOQ0YUILob+kBPuiMYkqajEKi1GaSQTVmZtfqMz9wHOpn8bhMOhmi/t
 4Zo6JQGxoTHSlM/5DUtwFZA+Q/zEnch6YsVhhoWoZdLmrPqR
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MSM8996 Pro GPU OPP table is filtered by the speed bin read from
the MSM8996 GPU fuse at 0x133, but MSM8996 Pro fuses the GPU speed bin
separately, in bits 4 and 5 of 0x13f, which is where the vendor kernel
reads it from. The value at 0x133 is the CPU speed bin, so a part whose
CPU and GPU bins differ gets the wrong set of GPU frequencies.

Describe the MSM8996 Pro GPU speed bin fuse and use it for the GPU.

Fixes: 1ae55caf9e93 ("arm64: dts: qcom: msm8996pro: expand Adreno OPP table")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/msm8996.dtsi    |  2 +-
 arch/arm64/boot/dts/qcom/msm8996pro.dtsi | 11 +++++++++++
 2 files changed, 12 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/msm8996.dtsi b/arch/arm64/boot/dts/qcom/msm8996.dtsi
index a75347a2d4f8..fb31882d9a4c 100644
--- a/arch/arm64/boot/dts/qcom/msm8996.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996.dtsi
@@ -751,7 +751,7 @@ rpm_msg_ram: sram@68000 {
 			reg = <0x00068000 0x6000>;
 		};
 
-		qfprom@74000 {
+		qfprom: qfprom@74000 {
 			compatible = "qcom,msm8996-qfprom", "qcom,qfprom";
 			reg = <0x00074000 0x8ff>;
 			#address-cells = <1>;
diff --git a/arch/arm64/boot/dts/qcom/msm8996pro.dtsi b/arch/arm64/boot/dts/qcom/msm8996pro.dtsi
index 60e2d4270f08..a2c6a263878f 100644
--- a/arch/arm64/boot/dts/qcom/msm8996pro.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996pro.dtsi
@@ -312,6 +312,10 @@ opp-2342400000 {
 	};
 };
 
+&gpu {
+	nvmem-cells = <&gpu_speed_bin>;
+};
+
 &gpu_opp_table {
 	/*
 	 * Unlike CPU opp tables, the GPU driver does not shift speed bins.
@@ -344,3 +348,10 @@ &cbf {
 &kryocc {
 	compatible = "qcom,msm8996pro-apcc", "qcom,msm8996-apcc";
 };
+
+&qfprom {
+	gpu_speed_bin: gpu-speed-bin@13f {
+		reg = <0x13f 0x1>;
+		bits = <4 2>;
+	};
+};

-- 
2.47.3

