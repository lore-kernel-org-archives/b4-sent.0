From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Wed, 23 Dec 2026 02:19:02 +0200
Subject: [PATCH 08/14] arm64: dts: qcom: sm8150: wire LMh interrupts to
 cpufreq
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-qcom-cpufreq-hw-fixes-v1-8-5ac11efbcc23@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1232;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=nLgJgiN/6F4RLo4x+QifRbY/X22hemU91oQuv4XPF5w=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7a2cCm75XOGMM6InNN751cfPMFow8W0/n85d47o3seT5
 Mq++b/sZDRmYWDkYpAVU2TxKWiZGrMpOezDjqn1MINYmUCmMHBxCsBF7Nn/6ZsJPLF0/tH93Fp4
 14lGsSBGm8OheouKK3LueOx3+pif+S3qoIjIQ/aQ/Ut9EzVCz5W0PL5ll1omqxhYn9Y/M0sy74t
 6W8nbuVU3RXQbKrymSO6T7BVjCH+XdczOKbin44n+udinog/cft7umvrKfHPCNbkmrYvfks94nI
 wLXXwvrte3ju3ydnG322cZjunuD/ETXScufTfJ5sRWXs5grZrDtSvFfzi8F6/iMyv85yRdKPf1I
 JfPvA1XUwvXpvbL7gj+lLHygJpQrsMWudJ48QuXuSqMLv1aItIQ+Jh/nvH7LwfjRZccWcuUq2LK
 /7bD3X/+hAVhgRLei25lWAqKqgbq/rmWOl1Lm3GXPgA=
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Qualcomm SM8150 the LMh nodes are present, but the cpufreq node
doesn't reference their interrupts. Hardware throttling still happens,
but the driver never learns about it: cpuinfo_cur_freq keeps reporting
the requested frequency while the gold cluster is throttled by several
hundred MHz, and no HW pressure reaches the scheduler.

Wire the LMh interrupts as on SDM845. The prime core shares the gold
cluster's LMh, so its domain has no interrupt of its own.

Fixes: 2ffcfe791d05 ("arm64: dts: qcom: sm8150: Add support for LMh node")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/sm8150.dtsi | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sm8150.dtsi b/arch/arm64/boot/dts/qcom/sm8150.dtsi
index 5bf385abb1e6..0b7d3faf2734 100644
--- a/arch/arm64/boot/dts/qcom/sm8150.dtsi
+++ b/arch/arm64/boot/dts/qcom/sm8150.dtsi
@@ -4589,6 +4589,8 @@ cpufreq_hw: cpufreq@18323000 {
 			reg-names = "freq-domain0", "freq-domain1",
 				    "freq-domain2";
 
+			interrupts-extended = <&lmh_cluster0 0>, <&lmh_cluster1 0>;
+
 			clocks = <&rpmhcc RPMH_CXO_CLK>, <&gcc GPLL0>;
 			clock-names = "xo", "alternate";
 

-- 
2.47.3

