From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH v5 0/7] PCI: cortina: Add CS7542 PCIe host and PHY support
Date: Sat, 12 Dec 2026 11:19:48 +0300
Message-Id: <20261212-b4-cs7542-pcie-v5-0-896fa694d6f6@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33QzW7CMAwA4FdBPpPJcZM05cR7TDs0jguZoEUNq
 zahvvtSdoCBtqN/Psv2BbKMSTJsVhcYZUo5DX0J7HoFp1G69Hmtvb79xPkjvAufSwagZPYpn4f
 x64onvfQBITmtqVLBKM61NaROnERNWqEyHMUS6mjQbHfHNh1eeDjCMnyi/zkV3lnftA1HDNI98
 uqe10+8Kjygq31t2brYPnJz44T2iZvCXUSNOpDX4dfyc/G8b/udqBSXz/x1A5GRyjbsXeNhnr8
 BIag+8XsBAAA=
X-Change-ID: 20261123-b4-cs7542-pcie-224e359c8698
To: Manivannan Sadhasivam <mani@kernel.org>, Vinod Koul <vkoul@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Jingoo Han <jingoohan1@gmail.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 Krzysztof Wilczynski <kwilczynski@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Stephen Boyd <sboyd@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, linux-pci@vger.kernel.org, 
 linux-phy@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797063589; l=3476;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=KwmdSAJDVvrsM8MVtugb5lRSTNbPmZ8H7rtaY9fQaUo=;
 b=CVRW66iAc/kNNIiUtNQGPOuIeHZ4TFIxI9bkQC19vLx0wklrJBTDFw9o34qw3wrXnB2sJi8DU
 JX0MxFQkxtoCVunv/vHRzr0Dd27NlnzuxLu+cSQP0uwAaOX4E3IsFpp
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds the Snow Bush SerDes PHY and the DesignWare PCIe
host driver used on the Securifi Almond+. The first two patches
export the common MSI dispatcher and let a host explicitly reuse a
live link when registering a new Root Port bus.

On this board both Wi-Fi cards share PERST# with the USB controller
on the third port. Retraining a Wi-Fi link on host rebind can leave
the card inaccessible. Resetting all three endpoints also disrupts
USB storage. The new host driver keeps the two Wi-Fi links active
when their buses are removed. A rebind recreates the windows and
interrupt domains and checks for a live link before scanning.

Changes in v5
- Limit the binding to one Root Port and reject extra properties.
- Make the examples independent of local clock and reset headers.
- Use the reset framework for the shared endpoint reset.
- Mask the application sources before requesting the parent IRQ.
  Synchronize dispatch before releasing the MSI domain and free the
  parent IRQ before disposing of the INTx mappings.
- Use level handling for INTx and leave disabled assertions latched
  until the child can service them.
- Reject nonzero Root Port devfn values and arm Link Down after
  initial training.

The series applies to v7.4-rc6 without board DTS changes. The test
kernel also included local clock and reset providers. The reduced
clock v7 series does not supply the three PCIe gates. Their parents
are still under investigation, so board enablement remains separate.

ARM builds and DT binding checks passed. In a RAM boot on Almond+
I unbound and rebound the two Wi-Fi hosts individually and then
removed both before binding them in turn. Both radios scanned again.
All twelve passive scans on ath9k saw networks and INTx activity.
The xHCI controller on PCIe2 stayed bound throughout 167 direct reads
with matching checksums and continuing MSI activity.

OpenAI Codex helped review the v4 feedback, draft the driver and
binding changes, prepare this message and run the board tests.

Link to v4: https://lore.kernel.org/all/20261205-b4-cs7542-pcie-v4-0-6d0101b281b4@gmail.com/

---
Fil Dunsky (7):
      PCI: dwc: Export the multiplexed MSI interrupt handler
      PCI: dwc: Allow a host to reuse a configured link
      dt-bindings: phy: Describe CS7542 Snow Bush SerDes
      phy: Add CS7542 PCIe SerDes support
      dt-bindings: PCI: Describe the CS7542 host controller
      PCI: cs7542: Add CS7542 PCIe host support
      MAINTAINERS: Add CS7542 PCIe support

 .../bindings/pci/cortina,cs7542-pcie.yaml          |  165 +++
 .../bindings/phy/cortina,cs7542-serdes.yaml        |   67 ++
 MAINTAINERS                                        |   10 +
 drivers/pci/controller/dwc/Kconfig                 |   12 +
 drivers/pci/controller/dwc/Makefile                |    1 +
 drivers/pci/controller/dwc/pcie-cs7542.c           | 1098 ++++++++++++++++++++
 drivers/pci/controller/dwc/pcie-designware-host.c  |   27 +-
 drivers/pci/controller/dwc/pcie-designware.h       |    2 +
 drivers/phy/Kconfig                                |   11 +
 drivers/phy/Makefile                               |    2 +
 drivers/phy/phy-cs7542-pcie.c                      |  237 +++++
 11 files changed, 1624 insertions(+), 8 deletions(-)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261123-b4-cs7542-pcie-224e359c8698

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

