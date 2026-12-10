From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH 0/2] arm64: dts: qcom: Add Motorola Moto G5S (montana)
Date: Thu, 10 Dec 2026 03:53:06 +0100
Message-Id: <20261210-b4-montana-dts-v1-0-8a6069e1070b@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB1IQrHVq4iLxBnbKRglk5aCe
 HejXb7F/xsoJ2GFrtog8VdUllhg6wrGl49PRqFicMY11lmD4YbzErOPHikr3ieiRxvIN85Aidb
 Ek/yuYT/8rZ/w5jGfF9j3AzAXLLxyAAAA
X-Change-ID: 20261210-b4-montana-dts-7fdd89bda620
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796871186; l=1172;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=MxcrLFXf0+yi+gscj8LwLIMzP3sZMed0iDDwT94JuLg=;
 b=oa252o5rA7U9Inb8TzBWHKXoLcrsJy1u0C0PPIDampte8244uJ6JecO97KxDSCvo4lCcpGuEP
 6/EoaPrmPxIDMh2kEIOJ2IBcdet5EtV3TVWYIOJ42O663EkwYPoeKec
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds baseline Device Tree support for the Motorola
Moto G5S (montana), based on the Qualcomm MSM8937 SoC.

The first patch documents the motorola,montana compatible in
qcom.yaml. The second patch adds a minimal board devicetree
enabling the PM8937 regulators, eMMC and microSD storage, the
USB peripheral controller, WCNSS WLAN, NFC, the Synaptics
touchscreen, the Lite-On light/proximity sensor and the volume
keys.

Panel, audio and modem support depend on drivers that are not
mainline yet and are intentionally omitted for now.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Devon Openheim (2):
      dt-bindings: arm: qcom: Document Motorola Moto G5S (montana)
      arm64: dts: qcom: Add Motorola Moto G5S (montana)

 Documentation/devicetree/bindings/arm/qcom.yaml    |   1 +
 arch/arm64/boot/dts/qcom/Makefile                  |   1 +
 .../boot/dts/qcom/msm8937-motorola-montana.dts     | 409 +++++++++++++++++++++
 3 files changed, 411 insertions(+)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261210-b4-montana-dts-7fdd89bda620

Best regards,
--  
Devon Openheim <devopenm@proton.me>

