From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 14 Dec 2026 04:06:20 +0800
Subject: [PATCH 2/2] PCI: sg2042: Disable the Completion Timeout on Sophgo
 SG2042 Root Ports
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-sg2042-pcie-cto-v1-2-2135fb251015@iscas.ac.cn>
References: <20261214-b4-sg2042-pcie-cto-v1-0-2135fb251015@iscas.ac.cn>
In-Reply-To: <20261214-b4-sg2042-pcie-cto-v1-0-2135fb251015@iscas.ac.cn>
To: Aksh Garg <a-garg7@ti.com>, Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Rob Herring <robh@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, Chen Wang <unicorn_wang@outlook.com>
Cc: Chen Wang <chen.wang@linux.dev>, Inochi Amaoto <inochiama@gmail.com>, 
 Han Gao <rabenda.cn@gmail.com>, linux-pci@vger.kernel.org, 
 sophgo@lists.linux.dev, Jingkun Zheng <zhengjingkun@iscas.ac.cn>, 
 stable@vger.kernel.org, Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797192389; l=1548;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=K2Tvn206zz5y49W51xIjaJJxjmeFRWScxQ5k7XmN+kM=;
 b=bD8ja5ZBIw8L3U5DyOL5HE1UGJ3tPnj1jDQjQ0WTSPAcziNlwgJ8771mSqMiYmzGTHO//SByw
 h0Z9bb83YNJBGHvkCaZOCtPRZTD9Ek65EBIMwPxCJDux0R4xEZWmyEa
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Milk-V Pioneer v1.3 with an AMD Radeon RX 6400, the Root Port records
Completion Timeout and Unexpected Completion errors during every amdgpu
PSP memory training. Some boots hang during the training.

During the training, a single register read can take more than 400 ms.
The SG2042 Root Ports support only Completion Timeout range B, which
ends at 210 ms, so no supported timeout value is long enough.

Disable the Completion Timeout on the SG2042 Root Ports, as pcie-qcom
does for some Qualcomm controllers. With this change, the Root Port
recorded neither error in 40 consecutive cold boots, and amdgpu
initialization completed in all of them.

Reported-by: Jingkun Zheng <zhengjingkun@iscas.ac.cn>
Fixes: 1c72774df028 ("PCI: sg2042: Add Sophgo SG2042 PCIe driver")
Cc: stable@vger.kernel.org # 7.1.x
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/pci/controller/cadence/pcie-sg2042.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/pci/controller/cadence/pcie-sg2042.c b/drivers/pci/controller/cadence/pcie-sg2042.c
index 265246aa18fdee98c09ccc28671138e04a77d31f..d226afdd303ac695e08122a8eb3607d7a154e046 100644
--- a/drivers/pci/controller/cadence/pcie-sg2042.c
+++ b/drivers/pci/controller/cadence/pcie-sg2042.c
@@ -49,6 +49,7 @@ static int sg2042_pcie_probe(struct platform_device *pdev)
 	rc = pci_host_bridge_priv(bridge);
 	rc->quirk_broken_aspm_l0s = 1;
 	rc->quirk_broken_aspm_l1 = 1;
+	rc->quirk_disable_cpl_timeout = 1;
 	pcie = &rc->pcie;
 	pcie->dev = dev;
 

-- 
2.47.3

