From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 13:20:54 -0600
Subject: [PATCH] arm64: dts: qcom: sdm630: fix anoc2_smmu context bank IRQ
 trigger flags
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-sdm630-anoc2-smmu-irq-v1-1-c87f86fd5742@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBA0auQWTtJWyK1XsWwoO2gY9KiHSAmh
 LtbZfkW/28gVJgErs0GhVYWnnKFPjUQHkO+E3KsBqOMVVpplJi6VuGQp2BQUlqQyxvt2V6c835
 sXYTavgqN/Pl/b/1hWfyTwvybwb5/Ad+W7Ut5AAAA
X-Change-ID: 20270101-sdm630-anoc2-smmu-irq-757899bbf39d
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Konrad Dybcio <konradybcio@gmail.com>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798831253; l=3202;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=cCOIDXKY74AQon45vp5xlIR1RLKwfltIMGF95jA8Jb4=;
 b=phY38RsafMpjvk2CELq6ANhv2SJrtB0TNgclmNCr2vdn+4+1ocOrEpgAOp311aiol69LlpY7Q
 ovmp/xuYX+kCSWORlmwTfH4PQyQThU/MyX+UTJ2lyZqzhHiUASccVUW
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ARM GICv3 SPIs only support IRQ_TYPE_LEVEL_HIGH or IRQ_TYPE_EDGE_RISING
trigger modes. Five context bank interrupts on anoc2_smmu (GIC_SPI
374..378) are currently declared as IRQ_TYPE_LEVEL_LOW, causing
gic_set_type() to reject the request with -EINVAL when a device (such as
IPA v2.6L on motorola-payton) attaches to CB 1:

  genirq: Setting trigger mode 8 for irq 25 failed (gic_set_type+0x0/0x1d0)
  arm-smmu 16c0000.iommu: error -EINVAL: request_irq(25)
  arm_smmu_context_fault

Downstream msm-arm-smmu-660.dtsi carried the same IRQ_TYPE_LEVEL_LOW typo
on GIC_SPI 374..378 (copied into mainline b190fb010664), while all other
context bank interrupts on anoc2_smmu use IRQ_TYPE_LEVEL_HIGH.

Change GIC_SPI 374..378 to IRQ_TYPE_LEVEL_HIGH. Verified live on
Motorola Moto X4 (sdm630-motorola-payton, 7.4.0-sdm660+ with IPA v2.6L):
the -EINVAL warning is gone and /proc/interrupts reports both CB 0 and
CB 1 registered cleanly as active-high level interrupts (GICv3 405 Level
and GICv3 406 Level).

Fixes: b190fb010664 ("arm64: dts: qcom: sdm630: Add sdm630 dts file")
Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
Tool-Generated Content Disclosure:
- Tools used: Google Antigravity (patch and commit message drafting),
  scripts/checkpatch.pl --strict, and dtc / CHECK_DTBS=y.
- Scope: The 5-line DTS fix and commit message were drafted with AI
  assistance after live hardware root-cause diagnosis on Motorola Moto X4
  (sdm630-motorola-payton).
- Verification: Live boot-tested on sdm630-motorola-payton
  (7.4.0-sdm660+ with IPA v2.6L): the -EINVAL warning is gone and both
  GICv3 405 Level and GICv3 406 Level register cleanly in
  /proc/interrupts. Passed scripts/checkpatch.pl --strict (0 errors,
  0 warnings, 0 checks) and CHECK_DTBS=y on
  sdm630-sony-xperia-nile-pioneer.dtb (0 errors, 0 warnings).
- Not tested: Other SDM630/SDM660 boards beyond motorola-payton, and
  anoc2_smmu context banks 2..5 which currently have no active consumers
  on motorola-payton.
---
 arch/arm64/boot/dts/qcom/sdm630.dtsi | 10 +++++-----
 1 file changed, 5 insertions(+), 5 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm630.dtsi b/arch/arm64/boot/dts/qcom/sdm630.dtsi
index 3a1014804fb0..fedbd7f94d2a 100644
--- a/arch/arm64/boot/dts/qcom/sdm630.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm630.dtsi
@@ -647,11 +647,11 @@ anoc2_smmu: iommu@16c0000 {
 				<GIC_SPI 231 IRQ_TYPE_LEVEL_HIGH>,
 
 				<GIC_SPI 373 IRQ_TYPE_LEVEL_HIGH>,
-				<GIC_SPI 374 IRQ_TYPE_LEVEL_LOW>,
-				<GIC_SPI 375 IRQ_TYPE_LEVEL_LOW>,
-				<GIC_SPI 376 IRQ_TYPE_LEVEL_LOW>,
-				<GIC_SPI 377 IRQ_TYPE_LEVEL_LOW>,
-				<GIC_SPI 378 IRQ_TYPE_LEVEL_LOW>,
+				<GIC_SPI 374 IRQ_TYPE_LEVEL_HIGH>,
+				<GIC_SPI 375 IRQ_TYPE_LEVEL_HIGH>,
+				<GIC_SPI 376 IRQ_TYPE_LEVEL_HIGH>,
+				<GIC_SPI 377 IRQ_TYPE_LEVEL_HIGH>,
+				<GIC_SPI 378 IRQ_TYPE_LEVEL_HIGH>,
 				<GIC_SPI 462 IRQ_TYPE_LEVEL_HIGH>,
 				<GIC_SPI 463 IRQ_TYPE_LEVEL_HIGH>,
 				<GIC_SPI 464 IRQ_TYPE_LEVEL_HIGH>,

---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20270101-sdm630-anoc2-smmu-irq-757899bbf39d

Best regards,
--  
Edward Jessen <edwardjessen@gmail.com>

