From: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
Subject: [PATCH v3 0/7] irqchip: Add NXP S32N79 MRU MSI controller
Date: Tue, 15 Dec 2026 13:51:39 +0200
Message-Id: <20261215-b4-s32n79-mru-msi-v3-0-6a6aa759cdff@oss.nxp.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAMspIWsC/22QzW7EIAyEXyXiXFZAEgg59T2qHsDYXSrlZyGJt
 lrtu5ckl1ba41jjb8Z+sIwpYmZ99WAJt5jjNBZRv1UMrm78Qh5D0UwJpaVUmvuG51qNxvIhrXz
 IkTeoWy8IDNmOlb05IcX7wfz4PHVe/TfCsoN2xzXmZUo/R+gmd9/JV6J5wd8kFxy1JutFIGfs+
 5TzZbzPF5gGtids6g9DilcMVRjSaadNsFZA95/xPGsmvK3lA8vZnc1ugWu5v6+kU8bbDuoGZAe
 eQoveElmwum6FacuorbU7zvcuIy/UIS59JYiMCaBIYRBWIEowAYUE5cvbOmobTZqCKRWevzet5
 n6MAQAA
X-Change-ID: 20261126-b4-s32n79-mru-msi-4e65b0fc7f98
To: Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Jassi Brar <jassisinghbrar@gmail.com>, Thomas Gleixner <tglx@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Rob Herring <robh@kernel.org>, 
 Frank Li <Frank.Li@nxp.com>, Sascha Hauer <s.hauer@pengutronix.de>
Cc: echanude@redhat.com, imx@lists.linux.dev, devicetree@vger.kernel.org, 
 NXP S32 Linux Team <s32@nxp.com>, eballetb@redhat.com, 
 Fabio Estevam <festevam@gmail.com>, clizzi@redhat.com, 
 linux-arm-kernel@lists.infradead.org, ghennadi.procopciuc@oss.nxp.com, 
 Radu Rendec <radu@rendec.net>, linux-kernel@vger.kernel.org, 
 aruizrui@redhat.com, Pengutronix Kernel Team <kernel@pengutronix.de>
X-Mailer: b4 0.15.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797335516; l=7960;
 i=ghennadi.procopciuc@oss.nxp.com; s=20261113; h=from:subject:message-id;
 bh=jV23AIvi7xX0Q2eL0uMb/53jJQJSTzWbUN+yMFLREiI=;
 b=GyjNvq7jCByYinZlpHYCP7plImUMKPNM165nVXu9cTiTZVL7eFt3OakcU8GYTpcHT/Ea2mCi8
 22Oh6vIt8MkBIGYGog0bT8kmGms8f7q+7xncxf2QQBOeNxsRdRcz6uu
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

The MRU instances used as MSI frames are children of one
nxp,s32n79-mru-msi node, because they have to form one MSI domain. An
MRU has three channels and every vector takes a channel of its own, so
that the IOMMU can keep the functions apart. One PCI function, the NETC
PF, uses one vector per Rx ring, up to the number of CPUs, plus one. The
children reuse the nxp,s32n79-mru compatible and the parent gives them
their role. As a result the mailbox binding cannot require #mbox-cells.
If a separate compatible for the frames is preferred, for example
nxp,s32n79-mru-msi-frame, I will change it in the next version.

The driver creates one MSI parent domain over all the instances:

 - Each vector gets a channel of its own, so PCI functions that are
   isolated by the IOMMU cannot write to each other's mailboxes.
 - The channels of all the instances are handed out channel index first,
   so consecutive vectors land on different MRUs and different SPIs.
 - When the endpoint sits behind an IOMMU, the mailbox page is mapped
   with iommu_dma_prepare_msi(). That helper is not exported, so the
   driver can only be built in.

Patch 1 is meant for the mailbox tree, patches 2-4 for the irqchip tree
and patches 5-7 for the i.MX/S32 DT tree. Patch 2 references the schema
of patch 1.

The series is based on tip irq/drivers, the tree of the irqchip
patches.

Patch 7 also depends on commit 821b90b0e9cb ("arm64: dts: s32n79: add
NETC IEP18 ECAM node for ENETC PPM ports"), which is only in net-next for
now. It is listed as a prerequisite below. Patch 7 can only be applied to
the i.MX/S32 DT tree once that commit has reached mainline.

Signed-off-by: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
---
Changes in v3:
- Rebase on tip irq/drivers. v2 was based on net-next/main.
- irqchip: replace the chained handler with a regular handler requested
  with IRQF_NO_THREAD. (Thomas)
- irqchip: request the SPIs from the init callback of the domain, before
  the domain is published. (Thomas)
- irqchip: read back the status clear in mru_msi_clear(), so it reaches
  the MRU before the vector is handled. Drop the read-back at the end of
  the handler. (Sashiko)
- irqchip: dispose the SPI mapping of an MRU instance when the probe
  fails. (Sashiko)
- irqchip: hold cpus_read_lock() while the SPIs are spread. (Sashiko)
- irqchip: spread the SPIs over the online CPUs of the default IRQ
  affinity, instead of cpumask_local_spread(), which ignores the
  default affinity.
- irqchip: clear a message for a channel without a mapping, so that it
  does not keep the SPI asserted, as described in the documentation of
  generic_handle_demux_domain_irq(). (Thomas)
- irqchip: name each SPI after its MRU instance.
- irqchip: use the 100 column limit and drop the needless line breaks.
  (Thomas)
- irqchip: make the hwirq and mailbox address helpers static inline.
  (Thomas)
- irqchip: reword the mask comment. The mask applies to the MRU channel,
  not to the MSI/MSI-X entry of the device. (Thomas)
- irqchip: use the reverse fir tree order in mru_msi_init_frame() and
  mru_msi_handler(). (Thomas)
- irqchip: shorten two messages, so that the if bodies fit on one line.
  (Thomas)
- dt-bindings: mailbox: use an MRU instance outside the MSI controller in
  the example. (Sashiko)
- dt-bindings, dts: list clocks and clock-names before interrupts.
  (Sashiko)
- Add the Tested-by of Enric on patches 5-7. Drop it from patch 3, which
  changed in this version.
- Link to v2: https://patch.msgid.link/20261210-b4-s32n79-mru-msi-v2-0-1a6a67d990c8@oss.nxp.com

Changes in v2:
- dt-bindings: add the binding of the MRU itself, nxp,s32n79-mru, as
  patch 1. The MSI binding refers to it for its child nodes.
- dt-bindings: describe one MRU instance per child node of the MSI
  controller node, with its own reg, interrupt and clock, instead of the
  reg and interrupts arrays. (Sashiko)
- dt-bindings: put the example properties in the usual order. (Sashiko)
- irqchip: parse the MRU child nodes and enable their clocks. All the
  instances still form one MSI parent domain, with one vector per
  channel, handed out channel index first.
- irqchip: mask a vector by clearing the interrupt enable of its channel,
  with MSI_FLAG_PCI_MSI_MASK_PARENT. A message that comes in while the
  vector is masked stays pending. The mailbox is enabled when the vector
  is allocated and disabled when it is freed. This replaces the empty ack
  and the enable of the channel at allocation. (Thomas, Sashiko)
- irqchip: reset the channels at probe.
- irqchip: ack a vector by clearing its mailbox status, from
  irq_pre_redirect() on SMP and from irq_ack() otherwise. (Thomas)
- irqchip: clear the mailbox status when a vector is freed, so the next
  user does not see a stale message. (Sashiko)
- irqchip: a channel without a vector has its mailbox and its interrupt
  disabled, so it cannot store a message or raise the SPI. The handler
  only dispatches channels with an unmasked vector, and the message for
  a channel without a vector is gone. (Thomas, Sashiko)
- irqchip: read back the status once after the dispatch, so the clears
  reach the MRU before the SPI is deactivated. (Sashiko)
- irqchip: set IRQCHIP_AFFINITY_PRE_STARTUP, so the redirection target
  is known before a vector is unmasked. (Sashiko)
- irqchip: spread the SPI affinity only on SMP. (Sashiko)
- irqchip: tip style for the structs. (Thomas)
- irqchip: use devm_kzalloc_flex() and add the blank line after the
  header comment. (Frank)
- irqchip: guard_chained_irq() is not in the base of this series, so the
  handler still uses chained_irq_enter() and chained_irq_exit(). It can
  be converted once the guard is merged. (Thomas)
- MAINTAINERS: add the MRU binding.
- dts: rename aps-bus to bus@40a00000. (Sashiko)
- dts: describe the eight MRU instances as children of the MSI
  controller node, each with its clock.
- Link to v1: https://patch.msgid.link/20261204-b4-s32n79-mru-msi-v1-0-e66f9b0dfa79@oss.nxp.com

---
Ghennadi Procopciuc (7):
      dt-bindings: mailbox: Add NXP S32N79 MRU
      dt-bindings: interrupt-controller: Add NXP S32N79 MRU MSI controller
      irqchip: Add NXP S32N79 MRU MSI controller driver
      MAINTAINERS: Add entry for NXP S32N79 MRU MSI controller driver
      arm64: dts: s32n79: add the MRU MSI controller
      arm64: dts: s32n79-rdb: enable the MRU MSI controller
      arm64: dts: s32n79: route the NETC IEP18 MSIs to the MRU

 .../interrupt-controller/nxp,s32n79-mru-msi.yaml   | 103 ++++
 .../bindings/mailbox/nxp,s32n79-mru.yaml           |  70 +++
 MAINTAINERS                                        |  10 +
 arch/arm64/boot/dts/freescale/s32n79-rdb.dts       |  36 ++
 arch/arm64/boot/dts/freescale/s32n79.dtsi          |  99 +++-
 drivers/irqchip/Kconfig                            |  21 +
 drivers/irqchip/Makefile                           |   1 +
 drivers/irqchip/irq-mru-msi.c                      | 525 +++++++++++++++++++++
 8 files changed, 864 insertions(+), 1 deletion(-)
---
base-commit: 0ff77dc2f2ed090ee1c7de01c2b4e68f546f6fd7
change-id: 20261126-b4-s32n79-mru-msi-4e65b0fc7f98
prerequisite-patch-id: 1a27b98c34c18cbfd5eb9ff9c9635075cbf536a8

Best regards,
--  
Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>

