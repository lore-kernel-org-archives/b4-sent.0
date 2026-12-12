From: Han Gao <gaohan@iscas.ac.cn>
Date: Sat, 12 Dec 2026 21:40:46 +0800
Subject: [PATCH v2 1/2] PCI/portdrv: Add per-device flag to disable native
 PCIe port services
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-sg2042-port-services-v2-1-1743d0a56c9a@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797082877; l=1894;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=ueGjFs3cHexgialUWo4ztIUv6+a0bpJR+TlMYwmARNo=;
 b=PmLJFWE3bWNmQ3lzbbnxrTfi1S4R4XWlz7rM/4LbntuNPc4O9RoiBf+aiA366PPXw+VhhSCb3
 Mu5D5LvZgI4AdbKj8rcRbT1/iLR2GB6fZu3dKL35df18swmce8ohUH2
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

portdrv allocates one interrupt vector for each port that it binds with
at least one service. On a platform whose MSI controller has few
vectors, the ports of a PCIe switch can allocate all vectors before the
endpoints below them are probed.

The pci_host_bridge native_* flags cannot prevent this. They do not
cover bwctrl, which is often the only service on a switch downstream
port.

Add PCI_DEV_FLAGS_NO_PORT_SERVICES. portdrv does not bind to a port
that has this flag. The port then gets no AER, PME, DPC, hotplug or
bwctrl service and allocates no vector.

Cc: stable@vger.kernel.org
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/pci/pcie/portdrv.c | 3 +++
 include/linux/pci.h        | 2 ++
 2 files changed, 5 insertions(+)

diff --git a/drivers/pci/pcie/portdrv.c b/drivers/pci/pcie/portdrv.c
index 32fc623dd41087c7f92552117499359fae4c73d8..a9eb711614cffac6fe25f1fb4929b4d0ee6c6e86 100644
--- a/drivers/pci/pcie/portdrv.c
+++ b/drivers/pci/pcie/portdrv.c
@@ -688,6 +688,9 @@ static int pcie_portdrv_probe(struct pci_dev *dev,
 	int type = pci_pcie_type(dev);
 	int status;
 
+	if (dev->dev_flags & PCI_DEV_FLAGS_NO_PORT_SERVICES)
+		return -ENODEV;
+
 	if (!pci_is_pcie(dev) ||
 	    ((type != PCI_EXP_TYPE_ROOT_PORT) &&
 	     (type != PCI_EXP_TYPE_UPSTREAM) &&
diff --git a/include/linux/pci.h b/include/linux/pci.h
index 4c1b1e557a60762b7095f05d83605200ad7a8a01..922b5f9cc55ca589d4c8b2db82d59304f3906514 100644
--- a/include/linux/pci.h
+++ b/include/linux/pci.h
@@ -266,6 +266,8 @@ enum pci_dev_flags {
 	 * integrated with the downstream devices and doesn't use real PCI.
 	 */
 	PCI_DEV_FLAGS_PCI_BRIDGE_NO_ALIAS = (__force pci_dev_flags_t) (1 << 14),
+	/* portdrv does not bind to this port */
+	PCI_DEV_FLAGS_NO_PORT_SERVICES = (__force pci_dev_flags_t) (1 << 15),
 };
 
 enum pci_irq_reroute_variant {

-- 
2.47.3

