From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Mon, 21 Dec 2026 16:15:29 +0100
Subject: [PATCH] interconnect: qcom: msm8974: Add the missing route from
 PNoC to DDR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-msm8974-icc-pnoc-ddr-v1-1-d5e66e8d5c1c@atlr-engineering.com>
X-B4-Tracking: v=1; b=H4sIAJBCKWsC/yWNwQ6CMBBEf4Xs2U3cItL6K8RDu12lJhTSoiEh/
 LsUjm8y82aFLClIhke1QpJfyGGMO9ClAu5tfAsGvzOoq7qTUoRDHrRpbxiYcYojo/cJiWxt20Y
 bUzewT6ckr7Ac2u55cv66j/BcXKXhbBZ0yUbuS3RglGXG84g0bNsfpSStmZ0AAAA=
X-Change-ID: 20261221-msm8974-icc-pnoc-ddr-11a3a7589935
To: Georgi Djakov <djakov@kernel.org>
Cc: Brian Masney <bmasney@redhat.com>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-pm@vger.kernel.org, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797866128; l=1408;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=bWuhrvaz6Z4VqjCya4lr+nVCtn5yQpqL/zMSk7xriJg=;
 b=tGjp1MGso0ejNyVKL07DQvZur/fsbbhUeW5ovi3vHWBTrhWDnbZVNpAh7PkAqREDYYXleWQBY
 iOIoR0/2SseDGuJxmuVeO/aCshESVrIerEUtJkya9yzJHjHXqsIvc8U
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

snoc_to_pnoc only links back to pnoc_to_snoc, so no PNoC master (SDCC,
USB, BLSP) has a path to DDR and icc_get() returns -EPROBE_DEFER forever.

Link it to snoc_to_bimc, like the PNoC gateway on qcs404. On a
Fairphone 2 the SDCC1 to EBI path now resolves and accepts votes.

Fixes: 4e60a9568dc6 ("interconnect: qcom: add msm8974 driver")
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
Tested on next-20261218 plus the pending smem fix [1], with the
interconnect debugfs client. No device tree uses this route yet.

[1] https://lore.kernel.org/r/20261218-smem-msgram-device-v1-1-7866eb6a692d@atlr-engineering.com
---
 drivers/interconnect/qcom/msm8974.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/interconnect/qcom/msm8974.c b/drivers/interconnect/qcom/msm8974.c
index c020c61126ca..bf8d94daae0a 100644
--- a/drivers/interconnect/qcom/msm8974.c
+++ b/drivers/interconnect/qcom/msm8974.c
@@ -1359,7 +1359,8 @@ static struct qcom_icc_node snoc_to_cnoc = {
 };
 
 static const u16 snoc_to_pnoc_links[] = {
-	MSM8974_PNOC_TO_SNOC
+	MSM8974_PNOC_TO_SNOC,
+	MSM8974_SNOC_TO_BIMC
 };
 
 static struct qcom_icc_node snoc_to_pnoc = {

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261221-msm8974-icc-pnoc-ddr-11a3a7589935

Best regards,
--  
Alexandre Rapaille <arapaille@atlr-engineering.com>

