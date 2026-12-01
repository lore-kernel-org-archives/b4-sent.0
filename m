From: Manivannan Sadhasivam <mani@kernel.org>
Subject: [PATCH 0/2] Add HP OmniBook X Laptop
Date: Tue, 01 Dec 2026 07:33:49 +0100
Message-Id: <20261201-omnibook-v1-0-48e94b2e4414@kernel.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAE1qDmsC/yXMyw5AMBCF4VeRWWvSuvMqYtEyGKKVFpGId1csv
 +Q/5wKHltBBFVxg8SBHRnuIMIB2lHpARp03RDzKhIg5M4smZczMlEplVuQ552UCPl8t9nR+V3X
 z2+1qwnZ793DfD9fqEUVsAAAA
X-Change-ID: 20261130-omnibook-bb5a68770094
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mani@kernel.org, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1619; i=mani@kernel.org;
 h=from:subject:message-id; bh=UpcF/tZmQC2UCrYP2Rp8G9Aaiu519AjXYmYFfHnQteA=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrDmpVkqWc8HxQtlxcCGlbBCRlNB/QijleXSJCb
 FCS+/LvljOJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaw5qVQAKCRBVnxHm/pHO
 9adbB/98E1bJ0F/eUDsCTdtweRkL5oMIpWEMW1Ni4TVv+XgQpTWkv+yWj9ZM0WPZ0rowqnbUdxV
 RIxcAVosWCzjI67sMzhE+SnIIciFi8sCi675FkY70tOE9aC5FydudmXTZeD0fP0FU/oq0I5X0zE
 7t2Haso/QIGqBMbTTmuEw/eZUX1HeIA/pcFQXpwTvG3AaArFovxnKNX/8wrUycpU/Tkm/NaWMJz
 LKFwSfK36cz58INjn/BTVW0Ib5FqdCNeXSOVxZOQSdiFzG+kXPnbEa1GwPzkf7zwfUk3r14jXq0
 eBoLoy3mrKZebnQjUxCCSsv/3JT/Xk8lBfwgNJcUA1gVLQvq
X-Developer-Key: i=mani@kernel.org; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for mani@kernel.org/default with auth_id=787
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds devicetree support for the HP OmniBook X Laptop 14-kr1xxx, a
laptop based on the Snapdragon X2 Plus SoC (X2P-42-100) codenamed Kalambo, which
is the 6-core variant of the Mahua SoC.

Product info:
https://support.hp.com/us-en/document/ish_14274700-14274744-16

Dependency
==========

The internal eDP panel stays dark without the eDP fixes below. Nothing else
in this series depends on them.

Posted:

  phy: qcom: edp: split power-on sequencing by PHY version
  phy: qcom: edp: update v8 power-on programming sequence
  https://lore.kernel.org/r/20260622-glymur-edp-phy-v1-1-814b45089ac9@oss.qualcomm.com

  drm/msm/dp: clear force_link_train flag when link training succeeds
  https://lore.kernel.org/r/20260824-qcom-dp-typec-reconnect-fixes-v1-2-2825e5bf8a96@oss.qualcomm.com

Not posted yet:

  drm/msm/dp: make the eDP 1.4 LINK_RATE_SET path actually reachable
  drm/msm/dp: keep eDP at its native lane count after an EQ failure

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
Manivannan Sadhasivam (2):
      dt-bindings: arm: qcom: Add HP OmniBook X Laptop
      arm64: dts: qcom: Add HP OmniBook X Laptop

 Documentation/devicetree/bindings/arm/qcom.yaml    |   1 +
 arch/arm64/boot/dts/qcom/Makefile                  |   1 +
 .../dts/qcom/kalambo-hp-omnibook-x-14-kr1xxx.dts   | 658 +++++++++++++++++++++
 3 files changed, 660 insertions(+)
---
base-commit: 6a53a618c8f193eb5d8cc30c03565f9190f34e9d
change-id: 20261130-omnibook-bb5a68770094

Best regards,
--  
மணிவண்ணன் சதாசிவம்

