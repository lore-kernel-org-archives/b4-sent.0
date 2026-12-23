From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Subject: [PATCH 00/14] cpufreq: qcom-cpufreq-hw: fix frequency readout and
 boost handling
Date: Wed, 23 Dec 2026 02:18:54 +0200
Message-Id: <20261223-qcom-cpufreq-hw-fixes-v1-0-5ac11efbcc23@oss.qualcomm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAG4TK2sC/yXM3QqCQBDF8VeRuW7A3SihV4kudDqTI+THTlYgv
 ntrXv44/M9CjmRwuhQLJbzNbegzwqEgaev+AbZ7NsUynkOMgScZnizjrAkTtx9W+8L52FRaBzk
 ptKLcjgn/IafX226fmw7y2s5oXX92TkuZeQAAAA==
X-Change-ID: 20261221-qcom-cpufreq-hw-fixes-3b7fa1c5fef7
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 devicetree@vger.kernel.org, 
 Vivek Aknurwar <vivek.aknurwar@oss.qualcomm.com>, 
 Mike Tipton <mike.tipton@oss.qualcomm.com>, 
 Jagadeesh Kona <jagadeesh.kona@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3147;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=FBBsyG61I4AeSuR1bY7XWFy2MyswDAGJLURFOHAcMM4=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7a2cEHWrY47cxjVygL2bTp0753asqDPyp5WmwzFIr1lr
 qSf7jHvZDRmYWDkYpAVU2TxKWiZGrMpOezDjqn1MINYmUCmMHBxCsBEok+z/+H8f1A8JJU5/NmE
 rg/d01/r1q02vtP+r3F60L/w8HlaZZEaa603d9glG8cz93xKtem2FcvaO8XXq8hYj12o39FMufR
 bZUxKsO/br+ZWa3pY9h/0MWT7PmsJy7ScpJmT3ITSTkuWZjQ3VrxrnXLXWfakUUJOh8+qP11aEq
 nmhvKnPfTqdgc9nfwq5ZzRtSOOZ5gcC4/r3NzRdnNb9TrFu/ObmJ7PyRVnvnt8y49vR74nnvE5P
 k1Vl2VG+TLDhhr3ZLkSppar/+OnFZpqPfwRcnxPWfWEmkkdXSeFi0pYiqfdzfsj2d/apzotedtF
 +6X3hdazLPj8Mdt1cW9fj55NbAH3l4k1H+SLJJ9LbV0CAA==
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Measurements on the Qualcomm boards in my lab show several mismatches
between what qcom-cpufreq-hw reports and what the hardware does:

- On OSM platforms with LMh, such as Qualcomm SDM845 and QCM2290,
  cpuinfo_cur_freq reports the LMh limit register, so it reads
  2995.2 MHz whenever the CPU is not throttled.
- Clusters running their GPLL0-sourced lowest row report 288 MHz
  instead of 300 MHz.
- On EPSS platforms rows with a reduced core count (2803.2 MHz on SM8550
  CPUs 3-6, granted only while CPU7 is idle, and 2496.0 MHz on SM8450
  CPUs 4-6) are offered as normal frequencies, while on OSM platforms
  only the last turbo row is offered, so SDM845 loses its 2764.8 and
  2784.0 MHz steps.
- The LMh polling loop can leave stale HW pressure behind, and with
  boost enabled it reports core-count fallbacks as HW pressure.

Several of the fixes come from Qualcomm's downstream kernel, where they
have been in use for a while. Boost is enabled by default before more
rows are classified as boost frequencies, so that the default top
frequency of the affected clusters doesn't drop.

The DT part wires the SM8150 LMh interrupts into cpufreq, without which
the driver doesn't see the throttling there, and drops the CPU cooling
maps on the platforms where LMh already handles CPU thermal mitigation,
as was done earlier for SDM845. Finally it adds the missing SDM845 turbo
OPPs.

---
Dmitry Baryshkov (10):
      cpufreq: qcom-cpufreq-hw: report the applied frequency on OSM platforms
      cpufreq: qcom-cpufreq-hw: report the GPLL0 row at its real frequency
      cpufreq: qcom-cpufreq-hw: skip LUT rows without an OPP quietly
      arm64: dts: qcom: sm8150: wire LMh interrupts to cpufreq
      arm64: dts: qcom: sm8150: drop CPU cooling maps
      arm64: dts: qcom: sm8250: drop CPU cooling maps
      arm64: dts: qcom: sm8350: drop CPU cooling maps
      arm64: dts: qcom: kodiak: drop CPU cooling maps
      arm64: dts: qcom: sar2130p: drop CPU cooling maps
      arm64: dts: qcom: sdm845: add the 2764.8 and 2784.0 MHz big-cluster OPPs

Jagadeesh Kona (1):
      cpufreq: qcom-cpufreq-hw: offer all reduced core-count rows as boost frequencies

Vivek Aknurwar (3):
      cpufreq: qcom-cpufreq-hw: clear hw pressure when throttling ends
      cpufreq: qcom-cpufreq-hw: don't report boost fallbacks as HW pressure
      cpufreq: qcom-cpufreq-hw: enable boost by default

 arch/arm64/boot/dts/qcom/kodiak.dtsi   | 204 --------------------------------
 arch/arm64/boot/dts/qcom/sar2130p.dtsi |  72 ------------
 arch/arm64/boot/dts/qcom/sdm845.dtsi   |  10 ++
 arch/arm64/boot/dts/qcom/sm8150.dtsi   | 206 +--------------------------------
 arch/arm64/boot/dts/qcom/sm8250.dtsi   | 204 --------------------------------
 arch/arm64/boot/dts/qcom/sm8350.dtsi   | 204 --------------------------------
 drivers/cpufreq/qcom-cpufreq-hw.c      | 104 ++++++++++-------
 7 files changed, 77 insertions(+), 927 deletions(-)
---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261221-qcom-cpufreq-hw-fixes-3b7fa1c5fef7

Best regards,
--  
With best wishes
Dmitry

