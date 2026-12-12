From: Han Gao <gaohan@iscas.ac.cn>
Subject: [PATCH v2 0/2] PCI: Disable native PCIe port services on and below
 Sophgo SG2042 root ports
Date: Sat, 12 Dec 2026 21:40:45 +0800
Message-Id: <20261212-b4-sg2042-port-services-v2-0-1743d0a56c9a@iscas.ac.cn>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAN1OHWsC/x3MwQpAUBBG4VfRrE1dQ5RXkQXjx2zQHUnJu7tZn
 sV3HnJEg1ObPRRxmdu+pZA8I12HbQHblJokSF1IITxW7IuESvjY48mJX6ZwDjrWTQnVAaCkj4j
 Z7v/c9e/7ATd3nZlpAAAA
X-Change-ID: 20261212-b4-sg2042-port-services-0cb673eccaee
To: Bjorn Helgaas <bhelgaas@google.com>
Cc: Lukas Wunner <lukas@wunner.de>, Manivannan Sadhasivam <mani@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Kees Cook <kees@kernel.org>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 Chen Wang <unicorn_wang@outlook.com>, Inochi Amaoto <inochiama@gmail.com>, 
 Yao Zi <me@ziyao.cc>, Icenowy Zheng <zhengxingda@iscas.ac.cn>, 
 linux-kernel@vger.kernel.org, linux-riscv@lists.infradead.org, 
 sophgo@lists.linux.dev, linux-pci@vger.kernel.org, 
 Jonathan Cameron <jic23@kernel.org>, stable@vger.kernel.org, 
 Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797082877; l=3206;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=uVQmZMGqqyrzq0iwMWGwiDO1Ha43FyarAeW9Ex8BKu0=;
 b=vGi5ulRmGHSrnskdUiMRrAcKTWZxzZO6HPDPTw1OpD4moospTqJxG2NZYp9PgOYHn3U/27Z4a
 9CImPPitPzUB5mw1KAKl4nuXd+zp2PrfF6tfexPZgAQG7cRpi6Ul2xq
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series stops portdrv from binding to Sophgo SG2042 root ports and
to all PCI-to-PCI bridges below them. Patch 1 adds
PCI_DEV_FLAGS_NO_PORT_SERVICES. Patch 2 sets it from a quirk. Without
this series, amdgpu fails with -ENOSPC on Milk-V Pioneer with an RX
6400, because the switch ports and the endpoints allocate all 16 SG2042
MSI vectors. Patch 2 describes the vector shortage in detail.

Tested on Milk-V Pioneer v1.1 (one SG2042, four root ports, on-board
ASMedia ASM2824 switch, AMD RX 6400), booted from an initramfs that
counts allocated vectors:

  v1 quirk (root ports only):  16 of 16 vectors in use, 9 bwctrl ports,
                               amdgpu fails with -ENOSPC
  pcie_ports=compat:           7 of 16 vectors in use before amdgpu,
                               amdgpu gets past its interrupt setup
  v2, default command line:    15 bridges flagged, 0 bwctrl ports,
                               7 of 16 vectors in use before amdgpu,
                               amdgpu gets past its interrupt setup

Regarding the v1 review:

- no_msi on the root ports (Lukas): the SG2042 root ports have no INTx,
  so their services would have no interrupt. The switch downstream ports
  below them would still allocate MSI vectors, so the shortage would
  remain.
- Board scope (Lukas): you asked to limit the quirk to products that
  need it. A user can plug a card with a PCIe switch or bridge into any
  SG2042 board, and a board-specific match cannot cover that case. So
  v2 matches every SG2042 root port and all bridges below it.
- Devicetree (Lukas, Mani): PCI bridge nodes have no binding for an
  interrupt override. The vector limit is a property of the MSI
  controller, not of a bridge. v2 does not use DT.
- Command line parameter (Mani): a parameter does not fix the default
  boot. On SG2042 the MSI controller design sets the limit: each vector
  is one doorbell bit, there are 16 vectors, and there is no multiple
  MSI. So v2 treats the limit as a SoC property.

Changes in v2:
- Apply the quirk to the SG2042 root ports and all bridges below them.
  v1 flagged only the root ports, and the switch ports below them still
  allocated vectors.
- Describe the vector shortage as the cause. v1 described an MSI
  delivery failure. Icenowy identified the vector shortage in the v1
  thread.
- Use named Sophgo vendor and SG2042 device IDs, defined locally in
  quirks.c, instead of literal values.
- Build the quirk only when CONFIG_PCIE_SG2042_HOST is enabled.
- Check the flag after the declarations in pcie_portdrv_probe().

v1: https://lore.kernel.org/r/20260331175658.1015829-1-gaohan@iscas.ac.cn

---
Han Gao (2):
      PCI/portdrv: Add per-device flag to disable native PCIe port services
      PCI: Disable native PCIe port services on and below Sophgo SG2042 root ports

 drivers/pci/pcie/portdrv.c |  3 +++
 drivers/pci/quirks.c       | 24 ++++++++++++++++++++++++
 include/linux/pci.h        |  2 ++
 3 files changed, 29 insertions(+)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261212-b4-sg2042-port-services-0cb673eccaee

Best regards,
-- 
Han Gao <gaohan@iscas.ac.cn>

