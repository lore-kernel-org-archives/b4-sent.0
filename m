From: Robert Ijtsma <robertijtsma@gmail.com>
Subject: [PATCH v3 0/2] arm64: dts: qcom: sc8180x: add IMEM and IPA nodes
Date: Mon, 30 Nov 2026 21:11:15 +0100
Message-Id: <20261130-sc8180x-dts-ipa-v3-0-141ff9b0d2ef@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNywrCMBBFf6Vk7UiSmj5c+R/iIo+xjdgHSQ2V0
 n83qZuCyKwO3HNmIR6dRU/O2UIcBuvt0EfIDxnRrewbBGsiE055wRgX4HXFKjqDmTzYUQKlFdY
 ohK6VIdEaHd7tvBWvty/7l3qgnlImLVrrp8G9t5eBpd3/emAQj6M46RJZrsSl6aR9HvXQkVQPf
 O8Xvz4HCtKIUjGFpS7p3l/X9QNdoOAfAAEAAA==
X-Change-ID: 20261125-sc8180x-dts-ipa-008e9e55c9bd
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Abel Vesa <abelvesa@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796069476; l=2210;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=V0j68VUikChW4YG+6DfMwTYZ9HaSpa1E5Gb+zRzSjcg=;
 b=72YvOrqmyS4P9M5z4zeizb5eCo33FCWAY46UEfFAl8Pd33/EQ7Z0W/w6VvfbrxVKtCMan6IEQ
 TzdFDWbUsraDCrpFeKDEOLVVup3F5KtW0MedKBrhjbmoR+TD3Ie0mz6
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the SC8180X on-chip SRAM (IMEM) compatible string under the
generic mmio-sram binding and add the IMEM (sram@14680000) and disabled
IPA v4.1 (ipa@1e40000) nodes to sc8180x.dtsi so board devicetrees can
enable IPA with their board-specific firmware and reserved memory region.

Note: Patch 2/2 references the "qcom,sc8180x-ipa" compatible string
documented in the companion net-next IPA v4.1 series [1].

[1] https://lore.kernel.org/r/20261126-qcom-ipa-sc8180x-v2-0-89eba621da95@gmail.com

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
Changes in v3:
- Update ipa@1e40000 reg sizes in sc8180x.dtsi to 0x19000 for
  ipa-shared and 0x28000 for gsi (Konrad Dybcio).
- Leave iommus at the two streams allowed by qcom,ipa.yaml (maxItems: 2,
  AP 0x520 and uC 0x522), as upstream drivers/net/ipa does not handle
  the 0x521 IPA<->WLAN stream.
- Link to v2: https://patch.msgid.link/20261126-sc8180x-dts-ipa-v2-0-ad57b1be7c70@gmail.com

Changes in v2:
- Document qcom,sc8180x-imem in Documentation/devicetree/bindings/sram/sram.yaml
  as generic mmio-sram.
- Add sram@14680000 with modem-tables-sram@3d000 to sc8180x.dtsi and
  reference it via sram = <&ipa_modem_tables> from ipa@1e40000 so the
  IPA driver obtains the IMEM slice from Devicetree (Konrad Dybcio).
- Link to v1: https://patch.msgid.link/20261125-sc8180x-dts-ipa-v1-1-12e54c7e13b5@gmail.com

To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Bjorn Andersson <andersson@kernel.org>
To: Konrad Dybcio <konradybcio@kernel.org>
To: Abel Vesa <abelvesa@kernel.org>
Cc: devicetree@vger.kernel.org
Cc: linux-arm-msm@vger.kernel.org

---
Robert Ijtsma (2):
      dt-bindings: sram: document qcom,sc8180x-imem compatible
      arm64: dts: qcom: sc8180x: add IMEM and IPA nodes

 Documentation/devicetree/bindings/sram/sram.yaml |  1 +
 arch/arm64/boot/dts/qcom/sc8180x.dtsi            | 60 ++++++++++++++++++++++++
 2 files changed, 61 insertions(+)
---
base-commit: 4843f6873f7c4835e62f2c73ba0fd538e57a2f22
change-id: 20261125-sc8180x-dts-ipa-008e9e55c9bd

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

