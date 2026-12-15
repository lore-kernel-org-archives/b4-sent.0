From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Subject: [PATCH v3 0/5] Rework M.2 Bluetooth instantiation using the
 auxiliary bus
Date: Tue, 15 Dec 2026 14:02:02 +0530
Message-Id: <20261215-pci-m2-bt-rework-v3-0-f4b4640f886c@oss.qualcomm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2WNwQ6CMBBEf4X07JK6JFA8+R+GAyyLrArFFlBD+
 HcLHr1M8pKZN4vy7IS9OkWLcjyLF9sHSA6RorbsrwxSB1aoMdVGpzCQQIdQjeD4Zd0dMlMTUo5
 po7UKs8FxI+9deSl+7KfqxjRunq3Rih+t++yfM269XX88JvpfPyNoyBEbKmtjcpOdrffxcyofZ
 LsuDqGKdV2/JUT3oMkAAAA=
X-Change-ID: 20260806-pci-m2-bt-rework-78dc2c926f00
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Song Xue <song.xue_1@nxp.com>, 
 Alex Zhou <alex.zhou@nxp.com>, Amitkumar Karwar <amitkumar.karwar@nxp.com>, 
 Neeraj Kale <neeraj.sanjaykale@nxp.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-kernel@vger.kernel.org, linux-bluetooth@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-pci@vger.kernel.org, 
 linux-pm@vger.kernel.org, Wei Deng <wei.deng@oss.qualcomm.com>, 
 Andy Shevchenko <andriy.shevchenko@linux.intel.com>, 
 Rahul Samana <rahul.samana@oss.qualcomm.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>, 
 Bartosz Golaszewski <bartosz.golaszewski@oss.qualcomm.com>, 
 Sherry Sun <sherry.sun@nxp.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2878;
 i=manivannan.sadhasivam@oss.qualcomm.com; h=from:subject:message-id;
 bh=KUY9yNRB/LjoLaVQssk8klrIvelhBeQncIod9/zwtqc=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrIPsEtqfBnDgSH0wEaAKbxnvH5sfpQj7OtmfP1
 uIqTs0o/ZuJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCayD7BAAKCRBVnxHm/pHO
 9Z3rB/0VxEzA5sq5VXabOcBFhKFZgSRm+OHsg4Db/T9Nzw9CkBUrwHIhMIlzw1f7D0r38MPW+Vv
 qM3sMB1F+YSKqKDkEJpOVP7gkF6afX5TNQF9Gwl4luiYvedDqP58qF5PAZBBHSDQATZPbMBG9Sn
 6rhnTNa5NaVQPvnMhwdEVPFiwBIUpsxG5XifHcvo9lAYXmtRX47A2qhQdAejeHUbP6NyAuEC8+l
 ILoKp6vpZ93rY1JwO7ybDhys1a+oOXN4gUW0EsS+75EcgOlgrI+1XKQErQb91oUaUYyAZupIY0w
 hc3EKbaV1Fb/FGaPchyB9FV9URazcx2f2nVwN9eC67URKw2m
X-Developer-Key: i=manivannan.sadhasivam@oss.qualcomm.com; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for manivannan.sadhasivam@oss.qualcomm.com/default with auth_id=461
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

This series reworks the PCIe M.2 Bluetooth instantiation using the auxiliary
bus.

The Bluetooth interface of the QCA2066, WCN6855, WCN7850 and NXP 88W8987
M.2 modules is accessed over UART, but the modules show up at runtime over
PCIe and are not described in firmware like devicetree. To make the serdev
bus match the Bluetooth driver, the power sequencing driver creates a
devicetree node at runtime using an of_changeset. But, creating a node just for
driver matching is not recommended as per Krzysztof.

So this series reworks the instantiation to use the auxiliary bus instead. The
power sequencing driver still allocates the UART serdev, but now hands it over
through an auxiliary device along with the power sequencing target. Add
auxiliary drivers to hci_qca and btnxpuart that bind to this device and
bring up the controller over the existing UART transport. Then drop the
serdev based M.2 code that is no longer reachable.

Dependency
==========

This series applies on top of bluetooth-next/master.

Merge Strategy
==============

All patches should go through bluetooth tree due to dependency.

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
Changes in v3:
- Fixed NULL deref in qca_dmp_hdr()
- Added the missing PM and coredump callbacks to both auxiliary drivers
- Held a serdev reference for the lifetime of the auxiliary device
- Checked the registration return values in qca_init()
- Rebased on top of bluetooth-next/master
- Link to v2: https://patch.msgid.link/20261130-pci-m2-bt-rework-v2-0-922fcad88987@oss.qualcomm.com

Changes in v2:
- Rebased on top of bluetooth-next/master
- Incorporated comments from Andy on patch 2 and implemented the same for patch
  1
- Collected tags

---
Manivannan Sadhasivam (5):
      Bluetooth: hci_qca: Add auxiliary driver for PCIe M.2 modules
      Bluetooth: btnxpuart: Add auxiliary driver for PCIe M.2 modules
      power: sequencing: pcie-m2: Create auxiliary device for the M.2 BT interface
      Bluetooth: hci_qca: Drop serdev based M.2 power sequencing code
      Bluetooth: btnxpuart: Drop serdev based M.2 power sequencing code

 MAINTAINERS                               |   1 +
 drivers/bluetooth/Kconfig                 |   2 +
 drivers/bluetooth/btnxpuart.c             | 220 ++++++++++++++++++++----------
 drivers/bluetooth/hci_qca.c               | 198 ++++++++++++++++++---------
 drivers/power/sequencing/Kconfig          |   2 +-
 drivers/power/sequencing/pwrseq-pcie-m2.c | 151 +++++++++++---------
 include/linux/pwrseq/pcie-m2-bt.h         |  38 ++++++
 7 files changed, 406 insertions(+), 206 deletions(-)
---
base-commit: 9e5794dc5cbaf0469998cc094aa6c567e73c7484
change-id: 20260806-pci-m2-bt-rework-78dc2c926f00

Best regards,
--  
மணிவண்ணன் சதாசிவம்

