From: George Moussalem <george.moussalem@outlook.com>
Subject: [PATCH v2 0/2] IPQ5018: Swap clock assignments of the MDIO
 controllers
Date: Tue, 08 Dec 2026 08:58:58 +0400
Message-Id: <20261208-ipq5018-mdio-swap-v2-0-04e695bff013@outlook.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/0XMsQ6CMBCA4VchN3vkrqS1OvEexqGxB9wAxdagC
 eHdbVwcv+H/dyiSVQpcmx2ybFo0LRXm1MBjCssoqLEaDBnHhjzq+rTEHueoCcs7rGgtO8sUL50
 EqN2aZdDP73m7Vw85zfiasoT/idmwtZ64dUznjpAxhk1jH8vYaoHj+AJZM0dFmgAAAA==
X-Change-ID: 20261208-ipq5018-mdio-swap-5516510d93ea
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 George Moussalem <george.moussalem@outlook.com>, 
 Jie Luo <jie.luo@oss.qualcomm.com>
Cc: =?utf-8?q?Dav=C3=AD=C3=B0_Steinn_Geirsson?= <david@dsg.is>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796705946; l=1433;
 i=george.moussalem@outlook.com; s=20250321; h=from:subject:message-id;
 bh=PT5koYiSOEpcDpb4SKfqY2uq9tKWBOXEdWyMT6G/J3c=;
 b=tWOM6UXYkD2XFr340nkbk8K/r7ux9PIrsujbWpGDQ8QIW8gqnhbfAozaGO/I3cuAQ0/nx843W
 3bosUYGA4H0CLMQ1eULPuc0OOYdYSMYtJAuc4fDgQuyq+9HC4SLjlZk
X-Developer-Key: i=george.moussalem@outlook.com; a=ed25519;
 pk=/PuRTSI9iYiHwcc6Nrde8qF4ZDhJBlUgpHdhsIjnqIk=
X-Endpoint-Received: by B4 Relay for george.moussalem@outlook.com/20250321 with auth_id=364
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The clock assignments for the MDIO controllers on IPQ5018 are reversed.
This series corrects the clock definitions and updates the node labels
to match the hardware layout.

Testing on an IPQ5018 board showed that the controller at 0x88000 uses
GCC_MDIO1_AHB_CLK, while the controller at 0x90000 uses
GCC_MDIO0_AHB_CLK.

The series first swaps the clock assignments, then aligns the mdio0 and
mdio1 node labels and the RDP432-C2 board reference with the corrected
hardware mapping.

---
Changes in v2:
- Revert the changes made to the hardware registers directly in the GCC
  and swap the clock assignments in the SoC device tree instead as per
  Jie Luo's suggestion to match the actual hardware mapping.
- Added commit to swap the mdio0 and mdio1 node labels in the SoC device
  tree to match the clock assignments.

Signed-off-by: George Moussalem <george.moussalem@outlook.com>

---
George Moussalem (2):
      arm64: dts: qcom: ipq5018: fix clock assignments of the MDIO controllers
      arm64: dts: qcom: ipq5018: swap labels for mdio0 and mdio1

 arch/arm64/boot/dts/qcom/ipq5018-rdp432-c2.dts | 2 +-
 arch/arm64/boot/dts/qcom/ipq5018.dtsi          | 8 ++++----
 2 files changed, 5 insertions(+), 5 deletions(-)
---
base-commit: 065bc586f60ad077f3887e9d1ebf3b8b9600aecf
change-id: 20261208-ipq5018-mdio-swap-5516510d93ea

Best regards,
-- 
George Moussalem <george.moussalem@outlook.com>

