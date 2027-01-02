From: Daniel Nagy <andy1210@gmail.com>
Date: Sat, 02 Jan 2027 15:55:49 +0100
Subject: [PATCH] arm64: dts: qcom: sm8350: Fix the IPA interrupt
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-sm8350-ipa-irq-v1-1-c6c4d371d4da@gmail.com>
X-B4-Tracking: v=1; b=H4sIAPQPOWsC/yXMQQ5EQBBA0atIrVXSSkSbq4gFrZqSDKZrRiTi7
 tpYvsX/BygHYYVXckDgTVSWOSJLE3BjOw+M0kcDGSpNZgj1bfPCoKwtSvggVd4X1lVk8w5itAb
 2sv+HdfNYf93E7ntf4Dwvs9hNZnIAAAA=
X-Change-ID: 20270102-sm8350-ipa-irq-29ff58c9283b
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Daniel Nagy <info@danielnagy.dev>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798901748; l=1967;
 i=andy1210@gmail.com; s=openduo20270102; h=from:subject:message-id;
 bh=bkCRq2Us+M7g51pIW56iLZKzNLp2RvT3rZ/HoFs7l6k=;
 b=W3e4lk1iwHBKjhmwZrc4/7OiAi2Mt//Q7dCoLvsZtjYPawRD9q9WqSjYHAz+8frMLiH1SqIQR
 rfAAU7bcv6PBxa7yBcNJCWgKQbQ8Dvp5Z/k2qVRIZzTE/beWwH4eqJb
X-Developer-Key: i=andy1210@gmail.com; a=ed25519;
 pk=/BLXJ/3rm31bumQicp0btL7AGbOzYt8CW9yJEr7e+J4=
X-Endpoint-Received: by B4 Relay for andy1210@gmail.com/openduo20270102 with auth_id=2098
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Daniel Nagy <info@danielnagy.dev>

The IPA interrupt of SM8350 is SPI 654, as in the downstream device tree of
the Microsoft Surface Duo 2 and as on SC7280 and SM8550, not SPI 655.

With the wrong number no IPA interrupt ever arrives. The response of the
IPA microcontroller to its initialisation is not seen, so the driver keeps
its power reference and never suspends the IPA. On the Surface Duo 2 a
modem that is started a second time, for example after a crash, then
asserts after some seconds, each time again:

  ipa_hwp_init.c:420:IPA Assert: 0 failed: ipa_hwp_init_rsp_timer_cb

Use the right interrupt.

The bug was found and the fix was written with the help of Claude, an AI
coding assistant.

Fixes: f11d3e7da32e ("arm64: dts: qcom: sm8350: add IPA information")
Cc: stable@vger.kernel.org
Signed-off-by: Daniel Nagy <info@danielnagy.dev>
---
Tested on a Microsoft Surface Duo 2 with v7.3.4; on linux-next this is
build-tested only. I have no other SM8350 device: a test on the HDK, the MTP
or a Sony Xperia (sagami) would be welcome, since their IPA gets its
interrupts for the first time with this.
---
 arch/arm64/boot/dts/qcom/sm8350.dtsi | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8350.dtsi b/arch/arm64/boot/dts/qcom/sm8350.dtsi
index a4ef0cd7f..1dee0ad40 100644
--- a/arch/arm64/boot/dts/qcom/sm8350.dtsi
+++ b/arch/arm64/boot/dts/qcom/sm8350.dtsi
@@ -2209,7 +2209,7 @@ ipa: ipa@1e40000 {
 				    "ipa-shared",
 				    "gsi";
 
-			interrupts-extended = <&intc GIC_SPI 655 IRQ_TYPE_EDGE_RISING>,
+			interrupts-extended = <&intc GIC_SPI 654 IRQ_TYPE_EDGE_RISING>,
 					      <&intc GIC_SPI 432 IRQ_TYPE_LEVEL_HIGH>,
 					      <&ipa_smp2p_in 0 IRQ_TYPE_EDGE_RISING>,
 					      <&ipa_smp2p_in 1 IRQ_TYPE_EDGE_RISING>;

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-sm8350-ipa-irq-29ff58c9283b

Best regards,
--  
Daniel Nagy <andy1210@gmail.com>

