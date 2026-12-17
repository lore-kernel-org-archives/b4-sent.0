From: Qianyou Wu <qianywu@gmail.com>
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 linux-bluetooth@vger.kernel.org
Cc: Kiran K <kiran.k@intel.com>, 
 Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH 0/2] Bluetooth: btintel_pcie: Fix PTL DMAR MGAW faults and
 enable runtime PM
Date: Thu, 17 Dec 2026 15:45:17 +0800
Message-Id: <20261217-btintel-pcie-ptl-0-1797493497@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797493518; l=1347;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=0a19D06rLCBbXnvmi/gxdhBT6Vk20k0kbyhLC9fsCwA=;
 b=TIW3F9RkzsXYZebzhq1oCymyVvrYD7piO6lQ5jigKTsaizdthQeW5eQZWUgwMqZMiqhhpigLZ
 o5LaIBpmPdnADTTl9B1Vv1H6edbZsqPj/KuncH2tgGC4C8UxPCVZJGB
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Intel Panther Lake CNVi Bluetooth (8086:e476, 0000:00:14.7) under
VT-d with Host Address Width (MGAW) = 42, btintel_pcie currently hits
two issues across radio power toggles and idle states:

1. Thousands of VT-d DMAR faults ([fault reason 0x04] Access beyond MGAW
   at fault addr 0xd500ee910000) when cycling Bluetooth power off/on,
   triggered under 64-bit DMA mapping and barrier-less RX descriptor /
   doorbell writes.
2. The PCIe Bluetooth function stays permanently in D0 even when Powered
   is off because open()/close() are no-ops and dev_pm_ops lacks
   runtime PM callbacks.

Patch 1 enforces a 32-bit DMA mask and adds dma_wmb() ordering barriers in
btintel_pcie_submit_rx(). Patch 2 wires pm_runtime into open()/close()
and adds runtime_suspend/runtime_resume transitions to D3hot / D0.

Tested on Xiaomi Book Pro 14 2026 (Intel Core Ultra X7 358H / 8086:e476):
repeated radio power off/on cycles cleanly transition 0000:00:14.7
between D3 and D0 with zero DMAR faults and without disturbing sibling
Wi-Fi (wlan0).

Qianyou Wu (2):
  Bluetooth: btintel_pcie: Enforce 32-bit DMA and add RX barriers
  Bluetooth: btintel_pcie: Enable PCIe runtime PM in open/close

 drivers/bluetooth/btintel_pcie.c | 67 +++++++++++++++++++++++++++-----
 1 file changed, 57 insertions(+), 10 deletions(-)

-- 
2.56.1


