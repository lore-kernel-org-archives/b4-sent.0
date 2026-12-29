From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Tue, 29 Dec 2026 11:54:53 +0100
Subject: [PATCH] interconnect: qcom: msm8974: Don't send RPM votes that are
 refused
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-msm8974-icc-ap-owned-v1-1-d28ed9935973@atlr-engineering.com>
X-B4-Tracking: v=1; b=H4sIAHyRM2sC/y2N2w6CMBBEf4Xss5vQqlz8FeNDu11lTSiki0pC+
 Hcp+ngmM2cWUE7CCpdigcRvURniBuZQAHUuPhglbAy2tJWxtsFe+6atTyhE6EYcPpED+rKuzJn
 aEI4OtumY+C7zrr3efqwv/2Sasis3vFNGn1ykLkc7Rp4n/B8ZWNcvtoWK650AAAA=
X-Change-ID: 20261228-msm8974-icc-ap-owned-b07615c9dd3a
To: Georgi Djakov <djakov@kernel.org>
Cc: Brian Masney <bmasney@redhat.com>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-pm@vger.kernel.org, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798541692; l=5840;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=auTSQu2r0yVhPB8vr3t2IESnrxatd87feG1uh0wdIRg=;
 b=z2mQkj+m7aNDDHkpRF+GLckiBk6Nfs5JLZUpM0pO8RYzJdo0T60OEmpSOXTxSz9ihvaX/bgD7
 W1Qo+tzdXKqCGM7a1mXyM8IRMYcLsyQshAMdU7TCpMZPKLvqiNqI019
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RPM of the Fairphone 2 refuses the bandwidth votes of some nodes.
Each one logs an error, 20 lines with the GPU enabled:

  qcom_icc_rpm_smd_send mas 6 error -6

Most of them are programmed by the CPU downstream. Mark them as AP owned,
so no vote is sent. The others are on the OCMEM path, drop their refused
IDs.

QoS is still not programmed.

Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
Tested on two Fairphone 2 with next-20261218 and the GPU enabled locally,
voting on every node that has a route. The errors are gone, the other
votes and the bus clocks are the same, and the GPU still works.

Nodes without a route are not tested, so I kept ignore_enxio. Other
msm8974 phones are not tested either.

The kernel also had [1], [2], [3], Dmitry's IOMMU series [4] and some
debug code.

Assisted by Claude to find the bug and write the fix.

[1] https://lore.kernel.org/r/20261218-smem-msgram-device-v1-1-7866eb6a692d@atlr-engineering.com
[2] https://lore.kernel.org/r/20261221-mmssnoc-s0-axi-v1-1-60d7b7c6b508@atlr-engineering.com
[3] https://lore.kernel.org/r/20261221-msm8974-icc-pnoc-ddr-v1-1-d5e66e8d5c1c@atlr-engineering.com
[4] https://lore.kernel.org/r/20261219-msm8974-iommu-upstream-v2-0-12882002dc07@oss.qualcomm.com
---
 drivers/interconnect/qcom/msm8974.c | 32 ++++++++++++++++++++++++++------
 1 file changed, 26 insertions(+), 6 deletions(-)

diff --git a/drivers/interconnect/qcom/msm8974.c b/drivers/interconnect/qcom/msm8974.c
index c020c61126ca..6d576e58d93c 100644
--- a/drivers/interconnect/qcom/msm8974.c
+++ b/drivers/interconnect/qcom/msm8974.c
@@ -187,6 +187,8 @@ static struct qcom_icc_node mas_ampss_m0 = {
 	.buswidth = 8,
 	.mas_rpm_id = 0,
 	.slv_rpm_id = -1,
+	.qos.ap_owned = true,
+	.qos.qos_mode = NOC_QOS_MODE_INVALID,
 };
 
 static struct qcom_icc_node mas_ampss_m1 = {
@@ -195,6 +197,8 @@ static struct qcom_icc_node mas_ampss_m1 = {
 	.buswidth = 8,
 	.mas_rpm_id = 0,
 	.slv_rpm_id = -1,
+	.qos.ap_owned = true,
+	.qos.qos_mode = NOC_QOS_MODE_INVALID,
 };
 
 static struct qcom_icc_node mas_mss_proc = {
@@ -215,6 +219,8 @@ static struct qcom_icc_node bimc_to_mnoc = {
 	.buswidth = 8,
 	.mas_rpm_id = 2,
 	.slv_rpm_id = -1,
+	.qos.ap_owned = true,
+	.qos.qos_mode = NOC_QOS_MODE_INVALID,
 	.num_links = ARRAY_SIZE(bimc_to_mnoc_links),
 	.links = bimc_to_mnoc_links,
 };
@@ -623,6 +629,8 @@ static struct qcom_icc_node mas_graphics_3d = {
 	.buswidth = 16,
 	.mas_rpm_id = 6,
 	.slv_rpm_id = -1,
+	.qos.ap_owned = true,
+	.qos.qos_mode = NOC_QOS_MODE_INVALID,
 	.num_links = ARRAY_SIZE(mas_graphics_3d_links),
 	.links = mas_graphics_3d_links,
 };
@@ -637,6 +645,8 @@ static struct qcom_icc_node mas_jpeg = {
 	.buswidth = 16,
 	.mas_rpm_id = 7,
 	.slv_rpm_id = -1,
+	.qos.ap_owned = true,
+	.qos.qos_mode = NOC_QOS_MODE_INVALID,
 	.num_links = ARRAY_SIZE(mas_jpeg_links),
 	.links = mas_jpeg_links,
 };
@@ -651,6 +661,8 @@ static struct qcom_icc_node mas_mdp_port0 = {
 	.buswidth = 16,
 	.mas_rpm_id = 8,
 	.slv_rpm_id = -1,
+	.qos.ap_owned = true,
+	.qos.qos_mode = NOC_QOS_MODE_INVALID,
 	.num_links = ARRAY_SIZE(mas_mdp_port0_links),
 	.links = mas_mdp_port0_links,
 };
@@ -681,6 +693,8 @@ static struct qcom_icc_node mas_vfe = {
 	.buswidth = 16,
 	.mas_rpm_id = 11,
 	.slv_rpm_id = -1,
+	.qos.ap_owned = true,
+	.qos.qos_mode = NOC_QOS_MODE_INVALID,
 	.num_links = ARRAY_SIZE(mas_vfe_links),
 	.links = mas_vfe_links,
 };
@@ -703,6 +717,8 @@ static struct qcom_icc_node mnoc_to_bimc = {
 	.buswidth = 16,
 	.mas_rpm_id = -1,
 	.slv_rpm_id = 16,
+	.qos.ap_owned = true,
+	.qos.qos_mode = NOC_QOS_MODE_INVALID,
 	.num_links = ARRAY_SIZE(mnoc_to_bimc_links),
 	.links = mnoc_to_bimc_links,
 };
@@ -860,7 +876,7 @@ static struct qcom_icc_node ocmem_noc_to_ocmem_vnoc = {
 	.id = MSM8974_OCMEM_NOC_TO_OCMEM_VNOC,
 	.buswidth = 16,
 	.mas_rpm_id = 54,
-	.slv_rpm_id = 78,
+	.slv_rpm_id = -1,
 	.num_links = ARRAY_SIZE(ocmem_noc_to_ocmem_vnoc_links),
 	.links = ocmem_noc_to_ocmem_vnoc_links,
 };
@@ -938,8 +954,8 @@ static struct qcom_icc_node ocmem_vnoc_to_onoc = {
 	.name = "ocmem_vnoc_to_onoc",
 	.id = MSM8974_OCMEM_VNOC_TO_OCMEM_NOC,
 	.buswidth = 16,
-	.mas_rpm_id = 56,
-	.slv_rpm_id = 79,
+	.mas_rpm_id = -1,
+	.slv_rpm_id = -1,
 	.num_links = ARRAY_SIZE(ocmem_vnoc_to_onoc_links),
 	.links = ocmem_vnoc_to_onoc_links,
 };
@@ -960,7 +976,7 @@ static struct qcom_icc_node mas_v_ocmem_gfx3d = {
 	.name = "mas_v_ocmem_gfx3d",
 	.id = MSM8974_OCMEM_VNOC_MAS_GFX3D,
 	.buswidth = 8,
-	.mas_rpm_id = 55,
+	.mas_rpm_id = -1,
 	.slv_rpm_id = -1,
 	.num_links = ARRAY_SIZE(mas_v_ocmem_gfx3d_links),
 	.links = mas_v_ocmem_gfx3d_links,
@@ -1380,8 +1396,8 @@ static struct qcom_icc_node snoc_to_ocmem_vnoc = {
 	.name = "snoc_to_ocmem_vnoc",
 	.id = MSM8974_SNOC_TO_OCMEM_VNOC,
 	.buswidth = 8,
-	.mas_rpm_id = 53,
-	.slv_rpm_id = 77,
+	.mas_rpm_id = -1,
+	.slv_rpm_id = -1,
 	.num_links = ARRAY_SIZE(snoc_to_ocmem_vnoc_links),
 	.links = snoc_to_ocmem_vnoc_links,
 };
@@ -1396,6 +1412,8 @@ static struct qcom_icc_node mas_crypto_core0 = {
 	.buswidth = 8,
 	.mas_rpm_id = 23,
 	.slv_rpm_id = -1,
+	.qos.ap_owned = true,
+	.qos.qos_mode = NOC_QOS_MODE_INVALID,
 	.num_links = ARRAY_SIZE(mas_crypto_core0_links),
 	.links = mas_crypto_core0_links,
 };
@@ -1472,6 +1490,8 @@ static struct qcom_icc_node mas_usb3 = {
 	.buswidth = 8,
 	.mas_rpm_id = 32,
 	.slv_rpm_id = -1,
+	.qos.ap_owned = true,
+	.qos.qos_mode = NOC_QOS_MODE_INVALID,
 	.num_links = ARRAY_SIZE(mas_usb3_links),
 	.links = mas_usb3_links,
 };

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261228-msm8974-icc-ap-owned-b07615c9dd3a

Best regards,
--  
Alexandre Rapaille <arapaille@atlr-engineering.com>

