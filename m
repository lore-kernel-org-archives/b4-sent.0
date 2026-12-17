From: Qianyou Wu <qianywu@gmail.com>
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 linux-bluetooth@vger.kernel.org
Cc: Kiran K <kiran.k@intel.com>, 
 Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH 1/2] Bluetooth: btintel_pcie: Enforce 32-bit DMA and add RX
 barriers
Date: Thu, 17 Dec 2026 15:45:18 +0800
Message-Id: <20261217-btintel-pcie-ptl-1-1797493497@gmail.com>
In-Reply-To: <20261217-btintel-pcie-ptl-0-1797493497@gmail.com>
References: <20261217-btintel-pcie-ptl-0-1797493497@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797493518; l=1915;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=WefQwQfMSFFRmqes6Kr0d+7MPJIDNBoLOl2v+uAIyaw=;
 b=1tvqd7S8Uj9it63t50jfBWD4M1ZCl/h+leDTL6lo5Oh6qhAofElwutEnflrTw/utxlzpuXrtF
 DnOMcYyWsXSD8wDhz8LLa5aNBSpy6HeqBObxMPDcgVOX2ejTF4oZ4NV
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Panther Lake CNVi Bluetooth (8086:e476) running under Intel VT-d
with MGAW = 42, enabling 64-bit DMA hands >32-bit IOVAs to the
controller, triggering thousands of DMAR faults on radio power cycles:

  DMAR: [DMA Write NO_PASID] Request device [0000:00:14.7]
        fault addr 0xd500ee910000 [fault reason 0x04] Access beyond MGAW

Enforce a 32-bit DMA mask in btintel_pcie_config_pcie(), and insert
dma_wmb() barriers between writing the FRBD descriptor, updating the RX
index array tr_hia, and ringing the RX doorbell register in
btintel_pcie_submit_rx(). Tested on Panther Lake 8086:e476 with zero
DMAR faults across repeated radio cycles.

Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---
 drivers/bluetooth/btintel_pcie.c | 11 +++++------
 1 file changed, 5 insertions(+), 6 deletions(-)

diff --git a/drivers/bluetooth/btintel_pcie.c b/drivers/bluetooth/btintel_pcie.c
index 2ed0cf4..95a3e3e 100644
--- a/drivers/bluetooth/btintel_pcie.c
+++ b/drivers/bluetooth/btintel_pcie.c
@@ -796,9 +796,11 @@ static int btintel_pcie_submit_rx(struct btintel_pcie_data *data)
 	 * buffer
 	 */
 	btintel_pcie_prepare_rx(rxq, frbd_index);
+	dma_wmb();
 
 	frbd_index = (frbd_index + 1) % rxq->count;
 	data->ia.tr_hia[BTINTEL_PCIE_RXQ_NUM] = frbd_index;
+	dma_wmb();
 	ipc_print_ia_ring(data->hdev, &data->ia, BTINTEL_PCIE_RXQ_NUM);
 
 	/* Set the doorbell to notify the device */
@@ -3869,12 +3871,9 @@ static int btintel_pcie_config_pcie(struct pci_dev *pdev,
 
 	pci_set_master(pdev);
 
-	err = dma_set_mask_and_coherent(&pdev->dev, DMA_BIT_MASK(64));
-	if (err) {
-		err = dma_set_mask_and_coherent(&pdev->dev, DMA_BIT_MASK(32));
-		if (err)
-			return err;
-	}
+	err = dma_set_mask_and_coherent(&pdev->dev, DMA_BIT_MASK(32));
+	if (err)
+		return err;
 
 	data->base_addr = pcim_iomap_region(pdev, 0, KBUILD_MODNAME);
 	if (IS_ERR(data->base_addr))
-- 
2.56.1


