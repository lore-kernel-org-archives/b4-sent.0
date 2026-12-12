From: Han Gao <gaohan@iscas.ac.cn>
Date: Sat, 12 Dec 2026 21:40:47 +0800
Subject: [PATCH v2 2/2] PCI: Disable native PCIe port services on and below
 Sophgo SG2042 root ports
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-sg2042-port-services-v2-2-1743d0a56c9a@iscas.ac.cn>
References: <20261212-b4-sg2042-port-services-v2-0-1743d0a56c9a@iscas.ac.cn>
In-Reply-To: <20261212-b4-sg2042-port-services-v2-0-1743d0a56c9a@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797082877; l=2887;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=v3D3RgEL/jUr0iQV6+W/zk1oOKjWgAqxD7nw+J47GSc=;
 b=i5f/Y1EBaKa3/w64ww6cUfJ6K6/Qpxgl/sr9xb9+7wc4HJZe3TU/YC8VdSrkuoHM8CU73X4VS
 4T0qo2npmxFBEgpINh0uZTJdFJ29p/hPiMpEiftQ4WVyZrDPQpaiihz
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SG2042 MSI controller has 16 vectors. Each vector is one bit of a
single doorbell register, so the controller does not support multiple
MSI. The SG2042 PCIe host binding and driver provide no INTx.

portdrv allocates one vector for each port that it binds with at least
one service. On a PCIe switch, portdrv binds bwctrl to each downstream
port, so each downstream port allocates one vector.

On Milk-V Pioneer, the on-board ASMedia switch has eight downstream
ports below one root port. An RX 6400 card adds one more downstream
port in its internal switch. These nine ports, the NVMe drive, two USB
controllers, two Ethernet controllers, the SATA controller and the GPU
audio function allocate all 16 vectors. amdgpu then fails to probe:

  amdgpu 0001:03:00.0: Failed to alloc msi vectors
  amdgpu 0001:03:00.0: sw_init of IP block <navi10_ih> failed -28

With pcie_ports=compat, 7 of the 16 vectors are in use before amdgpu
probes, and amdgpu gets past its interrupt setup.

Set PCI_DEV_FLAGS_NO_PORT_SERVICES on each SG2042 root port and on
every PCI-to-PCI bridge below it. No root port or switch port in that
hierarchy then allocates a vector. The quirk does not change the
hierarchies below other host bridges.

Fixes: 1c72774df028 ("PCI: sg2042: Add Sophgo SG2042 PCIe driver")
Cc: stable@vger.kernel.org
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/pci/quirks.c | 24 ++++++++++++++++++++++++
 1 file changed, 24 insertions(+)

diff --git a/drivers/pci/quirks.c b/drivers/pci/quirks.c
index 4a02fc80755da8888bfecbc7aded0c0804be95e9..c0feac1bb402edf60ff2281318141027cba8a667 100644
--- a/drivers/pci/quirks.c
+++ b/drivers/pci/quirks.c
@@ -6596,3 +6596,27 @@ static void pci_mask_replay_timer_timeout(struct pci_dev *pdev)
 DECLARE_PCI_FIXUP_FINAL(PCI_VENDOR_ID_GLI, 0x9750, pci_mask_replay_timer_timeout);
 DECLARE_PCI_FIXUP_FINAL(PCI_VENDOR_ID_GLI, 0x9755, pci_mask_replay_timer_timeout);
 #endif
+
+#if defined(CONFIG_PCIE_SG2042_HOST) || defined(CONFIG_PCIE_SG2042_HOST_MODULE)
+#define PCI_VENDOR_ID_SOPHGO		0x1f1c
+#define PCI_DEVICE_ID_SOPHGO_SG2042	0x2042
+
+/*
+ * The SG2042 MSI controller provides only 16 vectors. The SG2042 PCIe host
+ * has no INTx. Each port that portdrv binds allocates one vector, so keep
+ * portdrv off the SG2042 root ports and all bridges below them.
+ */
+static void quirk_sg2042_no_port_services(struct pci_dev *dev)
+{
+	struct pci_dev *root = pcie_find_root_port(dev);
+
+	if (!root || root->vendor != PCI_VENDOR_ID_SOPHGO ||
+	    root->device != PCI_DEVICE_ID_SOPHGO_SG2042)
+		return;
+
+	pci_info(dev, "SG2042: disabling native PCIe port services\n");
+	dev->dev_flags |= PCI_DEV_FLAGS_NO_PORT_SERVICES;
+}
+DECLARE_PCI_FIXUP_CLASS_EARLY(PCI_ANY_ID, PCI_ANY_ID, PCI_CLASS_BRIDGE_PCI, 8,
+			      quirk_sg2042_no_port_services);
+#endif

-- 
2.47.3

