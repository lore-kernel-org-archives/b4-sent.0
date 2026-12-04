From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Subject: [PATCH 0/2] PCI: endpoint: Add a generic PCI Endpoint Controller
 driver
Date: Fri, 04 Dec 2026 19:30:46 +0530
Message-Id: <20261204-pci-ep-generic-v1-0-30c0e44e170f@oss.qualcomm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ5AMBBA4avIrE1Cib+riAVjylhU0yIScXfF8
 lu8d4FnJ+yhiS5wfIiX1QSkcQQ092ZilDEYVKKKVCUZWhJkixObEBJmlOu8Lmtd9RWEyDrWcn7
 Dtvvt92Fh2t4L3PcD45vsYXIAAAA=
X-Change-ID: 20261203-pci-ep-generic-3c4f4979f8a8
To: Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Rob Herring <robh@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-pci@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1512;
 i=manivannan.sadhasivam@oss.qualcomm.com; h=from:subject:message-id;
 bh=zTfK1JH7yifuCLGrPEFRoqMCJfv7X/Zh3hiV0ZjNgxc=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrEsesjAM/dLnyd9RXYuqdK2tKOYlcR3ibTF7xf
 ubrdOGJRVSJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaxLHrAAKCRBVnxHm/pHO
 9f/2CACLpZw+3tHhdQT45S76OFChMyXsDmnQDlSbtE0xvgizB03YQGekA+Ft7u0y+DXsp+tzLIx
 vAQd4mP3yaFP9Ziu6icLUTp8AhHbaU/A9AJzKan1wbqRw8w7IO4B0aa51/VbziN1kugWAkXn570
 NMSr4HNcBfH3MRM7acnrdeObSQB/2E4sDZaU7W+S7bJOOEjk8M5WHD9nu9JGh6RgqUmWghatcLo
 aN39TRxZuWPNaR2ZCQKpF/UjbVsikkhVwQCExIVCX4ySPfilWeLLckeyq/zPt6DcI8UYeGe268/
 PyezNipod0QcJqiRYWSRoMxsTp8vqaHCkV7lMbak5KAR5SL9
X-Developer-Key: i=manivannan.sadhasivam@oss.qualcomm.com; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for manivannan.sadhasivam@oss.qualcomm.com/default with auth_id=461
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

This series adds a generic PCI Endpoint Controller driver for the
firmware-initialised and emulated PCI Endpoint controllers. For a firmware
initialised controller, all the resources such as Clocks, Regulators, PHY are
configured by the firmware. So the controller driver just need to program the
MMIO interface to configure the controller.

So this driver fetches 'ctrl' and 'outbound' MMIO regions from DT and configures
them based on the Function driver.

Testing
=======

This generic EP controller driver was tested with the below QEMU patchset:
https://lore.kernel.org/qemu-devel/20261204-pcie-ep-emulation-v2-0-ce3b3a393e7f@kernel.org/

Instructions to test this driver with QEMU is provided in the cover letter of
the above mentioned QEMU patchset.

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
Manivannan Sadhasivam (2):
      dt-bindings: PCI: Add generic PCI Endpoint Controller
      PCI: endpoint: Add generic PCI Endpoint Controller driver

 .../devicetree/bindings/pci/pci-ep-generic.yaml    |  48 +++
 drivers/pci/controller/Kconfig                     |  12 +
 drivers/pci/controller/Makefile                    |   1 +
 drivers/pci/controller/pci-ep-generic.c            | 387 +++++++++++++++++++++
 4 files changed, 448 insertions(+)
---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261203-pci-ep-generic-3c4f4979f8a8

Best regards,
--  
மணிவண்ணன் சதாசிவம்

