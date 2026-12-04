From: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
Subject: [PATCH 0/6] irqchip: Add NXP S32N79 MRU MSI controller
Date: Fri, 04 Dec 2026 14:56:45 +0200
Message-Id: <20261204-b4-s32n79-mru-msi-v1-0-e66f9b0dfa79@oss.nxp.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAI24EmsC/yXMQQqDMBBA0avIrDtgUo3aq0gXJk50BNOSqUUQ7
 27U5Vv8v4FQZBJ4ZRtE+rPwJySoRwZu7MJAyH0y6FwbpbRBW6A8daganOOCszAWZEqbe1f5pob
 UfSN5Xq9n+74ti53I/c4R7PsBUa36h3UAAAA=
X-Change-ID: 20261126-b4-s32n79-mru-msi-4e65b0fc7f98
To: Thomas Gleixner <tglx@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Sascha Hauer <s.hauer@pengutronix.de>, Rob Herring <robh@kernel.org>, 
 Frank Li <Frank.Li@nxp.com>, Conor Dooley <conor+dt@kernel.org>
Cc: Pengutronix Kernel Team <kernel@pengutronix.de>, imx@lists.linux.dev, 
 devicetree@vger.kernel.org, NXP S32 Linux Team <s32@nxp.com>, 
 linux-kernel@vger.kernel.org, Fabio Estevam <festevam@gmail.com>, 
 Radu Rendec <radu@rendec.net>, linux-arm-kernel@lists.infradead.org, 
 echanude@redhat.com, clizzi@redhat.com, aruizrui@redhat.com, 
 ghennadi.procopciuc@oss.nxp.com, eballetb@redhat.com
X-Mailer: b4 0.15.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796389048; l=2713;
 i=ghennadi.procopciuc@oss.nxp.com; s=20261113; h=from:subject:message-id;
 bh=bqKo+fTMv5BkHHXCWDSNTvxmTCcN0rfpRNuWV5Z0RxE=;
 b=EnhM0+1ftNUwR4vyAmydNIutgS6tC8mxiF37m1QxFeYn5W8cZ0x46Z4DbIy29xXkNblpNibQ5
 B9TaudlrQIFA09Si4ipdPI+QRwkNbr5vxWN7XxEhCfRQ3OHaXoIYtV6
X-Developer-Key: i=ghennadi.procopciuc@oss.nxp.com; a=ed25519;
 pk=hNLk4ZpONFOVJg3NdDWRU2LtaL+HBg4W2I1KU0+XBmo=
X-Endpoint-Received: by B4 Relay for ghennadi.procopciuc@oss.nxp.com/20261113 with auth_id=1509
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On S32N79, a hardware erratum prevents the MSI and MSI-X writes of the
integrated NETC endpoints from being translated by the GIC ITS, so their
interrupts never fire. The PCIe controllers of the SoC are not affected
and keep using the ITS.

This series uses the Message Receive Unit (MRU) blocks as the MSI
controller for the NETC endpoints instead. An MRU instance has three
channels, each with its own 64 KiB mailbox page. A write to the first
mailbox of a channel raises the channel interrupt, and the channel
interrupts of an instance are ORed into one GIC SPI.

The driver groups several MRU instances into one MSI parent domain:

 - Each vector gets a channel of its own, so PCI functions that are
   isolated by the IOMMU cannot write to each other's mailboxes.
 - The channels of all the instances are handed out channel index first,
   so consecutive vectors land on different MRUs and different SPIs.
 - When the endpoint sits behind an IOMMU, the mailbox page is mapped
   with iommu_dma_prepare_msi(). That helper is not exported, so the
   driver can only be built in.

Patches 1-3 are meant for the irqchip tree and patches 4-6 for the
i.MX/S32 DT tree. Patches 1-5 apply on mainline as they are.

Patch 6 depends on commit 821b90b0e9cb ("arm64: dts: s32n79: add NETC
IEP18 ECAM node for ENETC PPM ports"), which is only in net-next for now.
The series is based on net-next/main for that reason. Patch 6 can only be
applied to the i.MX/S32 DT tree once that commit has reached mainline.

Signed-off-by: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
---
Ghennadi Procopciuc (6):
      dt-bindings: interrupt-controller: Add NXP S32N79 MRU MSI controller
      irqchip: Add NXP S32N79 MRU MSI controller driver
      MAINTAINERS: Add entry for NXP S32N79 MRU MSI controller driver
      arm64: dts: s32n79: add MRU MSI controller node
      arm64: dts: s32n79-rdb: enable the MRU MSI controller
      arm64: dts: s32n79: route the NETC IEP18 MSIs to the MRU

 .../interrupt-controller/nxp,s32n79-mru-msi.yaml   |  86 +++++
 MAINTAINERS                                        |   9 +
 arch/arm64/boot/dts/freescale/s32n79-rdb.dts       |   4 +
 arch/arm64/boot/dts/freescale/s32n79.dtsi          |  32 +-
 drivers/irqchip/Kconfig                            |  21 ++
 drivers/irqchip/Makefile                           |   1 +
 drivers/irqchip/irq-mru-msi.c                      | 402 +++++++++++++++++++++
 7 files changed, 554 insertions(+), 1 deletion(-)
---
base-commit: 5f049e811762d6784392d9984ce910257224824b
change-id: 20261126-b4-s32n79-mru-msi-4e65b0fc7f98

Best regards,
--  
Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>

