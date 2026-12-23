From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Wed, 23 Dec 2026 02:19:08 +0200
Subject: [PATCH 14/14] arm64: dts: qcom: sdm845: add the 2764.8 and 2784.0
 MHz big-cluster OPPs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-qcom-cpufreq-hw-fixes-v1-14-5ac11efbcc23@oss.qualcomm.com>
References: <20261223-qcom-cpufreq-hw-fixes-v1-0-5ac11efbcc23@oss.qualcomm.com>
In-Reply-To: <20261223-qcom-cpufreq-hw-fixes-v1-0-5ac11efbcc23@oss.qualcomm.com>
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1480;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=fBVJgDDRP9FQBOPDLyJaihPNAPKER1PBomGMXE8nE0A=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrKxN4e8ogXdftqmPS9OeyBTGkwHMjvQCWYqfln
 RIssEURQfqJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCaysTeAAKCRCLPIo+Aiko
 1c8+B/9mogcPS2o64Oohgt/O9Kki0X4C1BVuJTOoBwjgwr1GwadRlXgFq84WzYjbEXsZ6ZPDioR
 TOQiFzut92aV4dM+NsyyukaDeziItMH23hsDyd670MdsS1Pr/Hkhm1VSxI+coen3giGGS6GurBl
 QqhtFdps4fwfyLMbS4z2zElJD95I7niIlzzwz/BvGr40eSScCs327Cg/vR+3o22Xp6iY96FEc0y
 cxwUAJ0LFeCCN0qUrUrq5x5IAtEORKTb6jIFiIpGEqPTz2Tc2k7wIcELutG5dQo1kBWOslHLrBM
 bh5qIERaw1lC5bBqSLt6IdiGZY8UfGNy/EfVYX6m48W1qKXH
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The big-cluster LUT of Qualcomm SDM845 has turbo rows at 2707.2, 2764.8,
2784.0 and 2803.2 MHz, but the OPP table only covers 2803.2 MHz, so
cpufreq can't use the others.

Add OPPs for 2764.8 and 2784.0 MHz, which the hardware runs at their
nominal frequency while a single core is active. Vote the same bandwidth
as for the neighbouring 2745.6 and 2803.2 MHz OPPs, following the
downstream frequency-to-bandwidth maps, which keep the same votes from
2745.6 MHz up.

Leave out 2707.2 MHz: with one core active, requesting it runs the
cluster at about 2646 MHz, slower than requesting 2649.6 MHz, which then
runs at about 2704 MHz.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/sdm845.dtsi | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845.dtsi b/arch/arm64/boot/dts/qcom/sdm845.dtsi
index c69fe753fabe..99981bf86511 100644
--- a/arch/arm64/boot/dts/qcom/sdm845.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845.dtsi
@@ -635,6 +635,16 @@ cpu4_opp31: opp-2745600000 {
 			opp-peak-kBps = <7216000 25497600>;
 		};
 
+		opp-2764800000 {
+			opp-hz = /bits/ 64 <2764800000>;
+			opp-peak-kBps = <7216000 25497600>;
+		};
+
+		opp-2784000000 {
+			opp-hz = /bits/ 64 <2784000000>;
+			opp-peak-kBps = <7216000 25497600>;
+		};
+
 		cpu4_opp32: opp-2803200000 {
 			opp-hz = /bits/ 64 <2803200000>;
 			opp-peak-kBps = <7216000 25497600>;

-- 
2.47.3

