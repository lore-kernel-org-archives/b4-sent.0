From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Fri, 18 Dec 2026 08:20:01 +0100
Subject: [PATCH] soc: qcom: smem: map the RPM message RAM as Device memory
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-smem-msgram-device-v1-1-7866eb6a692d@atlr-engineering.com>
X-B4-Tracking: v=1; b=H4sIAKDeJGsC/yWM0QrCMAxFf2Xk2cBaRNRfER/SNN0qtEriRBj7d
 9v5eC73nBVMNIvBdVhB5ZMtP2sDdxiAZ6qTYI6NwY/+5Lw7oxUpWGxSKhibwIIcKIUxpiNdHDT
 xpZLyd4/e7n+2JTyE373UH4FMMChVnvu0N/sG2/YD75SiHZIAAAA=
X-Change-ID: 20261218-smem-msgram-device-cbafb0df4a91
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: linux-kernel@vger.kernel.org, Abel Vesa <abelvesa@kernel.org>, 
 linux-arm-msm@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797578400; l=1961;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=MZqX5ryOrOq8nSYj76ZN8yXZPf1tp7o/mDIBP73NnTE=;
 b=fl4/mZitTa+3J/34lUHeqzAm8R1Qt60LyaC/QBH3qRAhwGPB+R0ZS9JiWvMZ6iSRT+7z+bFDr
 WBVDtTP8oOSDHjv97/pQxoytb1sjr0hYvfkIvOIAEfcT+27eDdmKp95
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RPM message RAM (qcom,rpm-msg-ram) has been mapped write-combined
like main SMEM since afd356dfb3a4. On msm8974 an APPS access to it can
hang right after the RPM acks a request that woke it from sleep, and the
SoC warm-resets through PS_HOLD without an oops.

Map it as Device memory, like glink-rpm, rpm-master-stats and the MPM
irqchip already do. Main SMEM stays write-combined.

On a Fairphone 2 driving two RPM regulators back to back, linux-next
reset within 3 minutes; with this patch it ran 13.6 h without a reset.

Fixes: afd356dfb3a4 ("soc: qcom: smem: Use write-combine remap for SMEM")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
afd356dfb3a4 also cites unaligned accesses on arm64. The message RAM
users only do aligned accesses (qcom_smd reads the channel info field
by field and copies the FIFOs with __ioread32_copy()/memcpy_fromio()).
Tested on msm8974 (arm32) only.
---
 drivers/soc/qcom/smem.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/soc/qcom/smem.c b/drivers/soc/qcom/smem.c
index 78b9d8b9229b..74bf1ceb0b15 100644
--- a/drivers/soc/qcom/smem.c
+++ b/drivers/soc/qcom/smem.c
@@ -1231,9 +1231,9 @@ static int qcom_smem_probe(struct platform_device *pdev)
 		return ret;
 
 	for (i = 1; i < num_regions; i++) {
-		smem->regions[i].virt_base = devm_ioremap_wc(&pdev->dev,
-							     smem->regions[i].aux_base,
-							     smem->regions[i].size);
+		smem->regions[i].virt_base = devm_ioremap(&pdev->dev,
+							  smem->regions[i].aux_base,
+							  smem->regions[i].size);
 		if (!smem->regions[i].virt_base) {
 			dev_err(&pdev->dev, "failed to remap %pa\n", &smem->regions[i].aux_base);
 			return -ENOMEM;

---
base-commit: 7689e5ba871e9f586cf016f475187f3a31f645bd
change-id: 20261218-smem-msgram-device-cbafb0df4a91

Best regards,
--  
Alexandre Rapaille <arapaille@atlr-engineering.com>

