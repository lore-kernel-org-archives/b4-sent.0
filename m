From: Robert Ijtsma <robertijtsma@gmail.com>
Subject: [PATCH v4 0/3] arm64: dts: qcom: sc8180x: add IMEM and IPA nodes
Date: Sun, 06 Dec 2026 20:30:40 +0100
Message-Id: <20261206-sc8180x-dts-ipa-v4-0-ec706490b5bc@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XNyw6CMBAF0F8hXVvTKZSHK//DuKDtFGrkEYoEQ
 /h3W9wQiZnVTe65sxCHg0VHLtFCBpyss13rQ3KKiKrLtkJqtc+EM54CcEGdyiFnM9Wjo7YvKWM
 5FiiEKqQmXvUDGjtvi7f7N7uXfKAaw0xo1NaN3fDeXk4Qev/XJ6D+OIpEZQixFNeqKe3zrLqGh
 PWJ73169JwyWmqRSZCYqYz9+njnY3b0sfeQgDGFZJqj2ft1XT8hO3I1QAEAAA==
X-Change-ID: 20261125-sc8180x-dts-ipa-008e9e55c9bd
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Abel Vesa <abelvesa@kernel.org>
Cc: Alex Elder <elder@kernel.org>, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585442; l=2789;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=O64wKMNbdaYeJswIwtfVpwPbx5Q2VyVGHMAx4Wwsf7M=;
 b=RMS+hX75EMJpgsYiCOk5NDVSkhkGrofPuDhLn7xuNJvztlk5mM70o49wn/H4A4K4+hYROCYsc
 2MVmHgbNlYMCsrw3DuqTrtmOBNsVIvxc13ouLatw2OJZcg9tHTiuKYV
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the SC8180X on-chip SRAM (IMEM) compatible string under the
generic mmio-sram binding and add the IMEM (sram@14680000) and disabled
IPA v4.1 (ipa@1e40000) nodes to sc8180x.dtsi so board devicetrees can
enable IPA with their board-specific firmware.

Note: Patch 3/3 references the "qcom,sc8180x-ipa" compatible string,
which landed in net-next commit 46cc04db0cb0 ("dt-bindings: net:
qcom,ipa: add qcom,sc8180x-ipa compatible") [1].

[1] https://lore.kernel.org/r/20261126-qcom-ipa-sc8180x-v2-0-89eba621da95@gmail.com

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
Changes in v4:
- Split the IMEM (sram@14680000) and IPA (ipa@1e40000) additions into
  separate patches (2/3 and 3/3) and collect Konrad Dybcio's Reviewed-by
  on the IMEM patch.
- Incorporate commit 2279111cca4b ("arm64: dts: qcom: kodiak: consolidate
  IPA properties"): add ipa_fw_mem (0x98700000, 0x10000) and default
  qcom,gsi-loader = "self" + memory-region = <&ipa_fw_mem> to sc8180x.dtsi,
  and delete ipa_fw_mem / memory-region in sc8180x-primus.dts where
  adsp_mem overlaps the default PIL region (Konrad Dybcio).
- Leave Konrad Dybcio's Reviewed-by off patch 3/3 so the newly added
  ipa_fw_mem and sc8180x-primus.dts hunks can be double-checked.
- Link to v3: https://patch.msgid.link/20261130-sc8180x-dts-ipa-v3-0-141ff9b0d2ef@gmail.com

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

---
Robert Ijtsma (3):
      dt-bindings: sram: document qcom,sc8180x-imem compatible
      arm64: dts: qcom: sc8180x: add IMEM node
      arm64: dts: qcom: sc8180x: add IPA node

 Documentation/devicetree/bindings/sram/sram.yaml |  1 +
 arch/arm64/boot/dts/qcom/sc8180x-primus.dts      |  5 ++
 arch/arm64/boot/dts/qcom/sc8180x.dtsi            | 68 ++++++++++++++++++++++++
 3 files changed, 74 insertions(+)
---
base-commit: 4843f6873f7c4835e62f2c73ba0fd538e57a2f22
change-id: 20261125-sc8180x-dts-ipa-008e9e55c9bd

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

