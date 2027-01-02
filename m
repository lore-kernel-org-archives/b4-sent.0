From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 20:55:23 -0600
Subject: [PATCH] iommu/arm-smmu-qcom: Fix A2NOC SMMU context bank count on
 SDM630
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-sdm630-a2noc-smmu-cb-v1-1-ef7b412e1618@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrB1IomjxKsVFHMd2CokloyKId
 ze2y4/H+w9QTsIKXXFA4k1U5phhywLo7eOLUcZscMa1xhqLOoamMuhdnAk1hBVpQKa8uto/pqa
 FfP0mnmT/ZZ/937oOH6blbsF5XmXOfCV4AAAA
X-Change-ID: 20270101-sdm630-a2noc-smmu-cb-ec27024a8f67
To: Rob Clark <robin.clark@oss.qualcomm.com>, Will Deacon <will@kernel.org>, 
 Robin Murphy <robin.murphy@arm.com>, "Joerg Roedel (AMD)" <joro@8bytes.org>, 
 Dmitry Baryshkov <lumag@kernel.org>, Bjorn Andersson <andersson@kernel.org>
Cc: iommu@lists.linux.dev, linux-arm-msm@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, 
 Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798858523; l=2566;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=BqWeCQ6EYzL2xn284OVBYJRki6Oq+uk0F3l90pw5LEU=;
 b=9PEjiT6/NQR1kr8/gV6xRsxfq1gZ0emnz+npjUoU74LVaADKUMHVgEc3YeDnpphLAjrWKKxSE
 7ZRACiqb5huDTqghx+jEZZSyHk1sKfuNbn5Xh9KTvHv+QvU2andnpgC
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On actual Qualcomm SDM630 silicon (tested on Motorola Moto X4 / payton),
the A2NOC SMMU (16c0000.iommu, compatible "qcom,sdm630-smmu-v2") reports
11 context banks in IDR1.NUMCB rather than the 21 context banks reported
on SDM660 / SDM636.

Inspection of the QHEE hypervisor (hyp.mbn) Stage-2 MMIO page tables on
SDM630 confirms that, just like SDM660, only the first 7 context banks
(CB 0..6, 0x016e0000..0x016e6fff) are mapped to HLOS, while CB 7..10
(0x016e7000..0x016eafff) are unmapped/protected.

Because qcom_smmu_cfg_probe() previously only checked for
num_context_banks == 21, SDM630 fell through unclamped and selected
bypass_cbndx = 10 (11 - 1) for the S2CR bypass quirk, causing an
immediate CPU hard-lockup on the first write to CB 10's SCTLR register
during arm_smmu_init.

Clamp num_context_banks to 7 when num_context_banks == 11 as well,
allowing all four SDM630 SMMUs (A2NOC, KGSL/Adreno 508, LPASS, and MMSS)
to probe cleanly.

Fixes: 19eb465c969f ("iommu/arm-smmu-qcom: apply num_context_bank fixes for SDM630 / SDM660")
Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
Tested on Motorola Moto X4 (XT1900-1, SDM630): all four SDM630 SMMUs
(A2NOC, KGSL, LPASS, MMSS) probe cleanly without hard-locking on
bypass_cbndx = 10.

Tool-Generated Content Disclosure: Patch analysis and commit message
drafted with assistance from Google Antigravity and reviewed,
hardware-tested, and signed off by Edward Jessen.
---
 drivers/iommu/arm/arm-smmu/arm-smmu-qcom.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/iommu/arm/arm-smmu/arm-smmu-qcom.c b/drivers/iommu/arm/arm-smmu/arm-smmu-qcom.c
index 795e8ec7e8fa..714c28e470a1 100644
--- a/drivers/iommu/arm/arm-smmu/arm-smmu-qcom.c
+++ b/drivers/iommu/arm/arm-smmu/arm-smmu-qcom.c
@@ -464,7 +464,8 @@ static int qcom_smmu_cfg_probe(struct arm_smmu_device *smmu)
 	    smmu->num_context_banks == 13) {
 		smmu->num_context_banks = 12;
 	} else if (of_device_is_compatible(smmu->dev->of_node, "qcom,sdm630-smmu-v2")) {
-		if (smmu->num_context_banks == 21) /* SDM630 / SDM660 A2NOC SMMU */
+		if (smmu->num_context_banks == 21 ||
+		    smmu->num_context_banks == 11) /* SDM630 / SDM660 A2NOC SMMU */
 			smmu->num_context_banks = 7;
 		else if (smmu->num_context_banks == 14) /* SDM630 / SDM660 LPASS SMMU */
 			smmu->num_context_banks = 13;

---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20270101-sdm630-a2noc-smmu-cb-ec27024a8f67

Best regards,
--  
Edward Jessen <edwardjessen@gmail.com>

