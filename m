From: Devon Openheim <devopenm@proton.me>
Date: Thu, 24 Dec 2026 08:50:22 +0100
Subject: [PATCH v3 5/6] arm64: dts: qcom: msm8937: switch Venus IOMMU
 context bank to secure mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-msm8937-venus-v3-5-9e01cb0176b4@proton.me>
References: <20261224-b4-msm8937-venus-v3-0-9e01cb0176b4@proton.me>
In-Reply-To: <20261224-b4-msm8937-venus-v3-0-9e01cb0176b4@proton.me>
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798098618; l=1109;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=AksTFEGbfMOIVwwR5fH7HBzVaIti21IIH8tIsM1Il0Q=;
 b=RY5fhiUYuFzkuyhQjMpiIo7N/fcancHEeduYYcse6/8eLSqRb86tTXZjWKCVGUx0bRWKpq1/r
 g73aeriaUfYCCtv5hXnUYl+nLaK/Rla4qBAh4U+sI9j16mqv9giT4ac
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On MSM8937, the Venus firmware runs in secure mode and is authenticated
via SCM PAS. Switch iommu-ctx@16000 (VENUS_NS) from
qcom,msm-iommu-v1-ns to qcom,msm-iommu-v1-sec so the IOMMU driver
initializes the secure page table via qcom_iommu_sec_ptbl_init();
without this, qcom_scm_pas_auth_and_reset() fails with -EINVAL.

With qcom,msm-iommu-v1-sec, the secure page table initializes cleanly
(pgtable size 135168) before the Venus node is enabled.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 arch/arm64/boot/dts/qcom/msm8937.dtsi | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/msm8937.dtsi b/arch/arm64/boot/dts/qcom/msm8937.dtsi
index 7de6447de..9931f4ebb 100644
--- a/arch/arm64/boot/dts/qcom/msm8937.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8937.dtsi
@@ -1394,7 +1394,7 @@ iommu-ctx@15000 {
 
 			/* VENUS_NS */
 			iommu-ctx@16000 {
-				compatible = "qcom,msm-iommu-v1-ns";
+				compatible = "qcom,msm-iommu-v1-sec";
 				reg = <0x16000 0x1000>;
 				interrupts = <GIC_SPI 113 IRQ_TYPE_LEVEL_HIGH>;
 			};

-- 
2.56.1

