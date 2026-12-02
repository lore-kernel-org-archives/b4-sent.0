From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Wed, 02 Dec 2026 14:49:20 +0100
Subject: [PATCH 1/2] remoteproc: qcom_wcnss: Request the MX and PX
 regulators on pronto-v1/v2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-pronto-v1-send-v1-1-dff86afc652f@atlr-engineering.com>
References: <20261202-pronto-v1-send-v1-0-dff86afc652f@atlr-engineering.com>
In-Reply-To: <20261202-pronto-v1-send-v1-0-dff86afc652f@atlr-engineering.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, 
 Val Packett <val@packett.cool>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Luca Weiss <luca@lucaweiss.eu>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 Luca Weiss <luca.weiss@fairphone.com>, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796219360; l=1885;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=JZUgUXDk2q6T622Sb37/pn06F1p6yEh0AR6wOod6Cjk=;
 b=Zl/DSc0UNyaHpzZlzfnRspQeb7PR+T6ElZU5DBsRhRTpD/H5VnL1+/25CRDugcdCKjOnMsUhk
 pfIJtkvabAxBmeOe64KacOdfD2wZoGFzYyB3tl3XWPoQBN1K5PsIa4k
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The pronto-v3 check added by commit 3dbc90b9c22e ("remoteproc:
qcom_wcnss: Fix handling the lack of PD regulators in v3") compares the
number of power domain names with num_vregs, which counts only the
non-PD regulators. On pronto-v1/v2 that is 2 >= 1, so the PD regulators
are skipped there too: the driver requests only the first entry,
"vddcx" (a dummy when CX is a power domain), and never votes VDD_MX or
VDD_PX.

Only skip when the vregs list has no PD regulators. Reverting that commit
would bring back the pronto-v3 out-of-bounds read it fixed.

Fixes: 3dbc90b9c22e ("remoteproc: qcom_wcnss: Fix handling the lack of PD regulators in v3")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
 drivers/remoteproc/qcom_wcnss.c | 8 ++------
 1 file changed, 2 insertions(+), 6 deletions(-)

diff --git a/drivers/remoteproc/qcom_wcnss.c b/drivers/remoteproc/qcom_wcnss.c
index 02f38fe29f20..e73c4ed0b513 100644
--- a/drivers/remoteproc/qcom_wcnss.c
+++ b/drivers/remoteproc/qcom_wcnss.c
@@ -445,19 +445,15 @@ static int wcnss_init_regulators(struct qcom_wcnss *wcnss,
 {
 	const struct wcnss_vreg_info *info = data->vregs;
 	struct regulator_bulk_data *bulk;
-	size_t i, possible_pds = 0, num_vregs = data->num_vregs;
+	size_t i, num_vregs = data->num_vregs;
 	int ret;
 
-	for (i = 0; i < WCNSS_MAX_PDS; i++)
-		if (data->pd_names[i])
-			possible_pds++;
-
 	/*
 	 * If attaching the power domains suceeded we can skip requesting
 	 * the regulators for the power domains. For old device trees we need to
 	 * reserve extra space to manage them through the regulator interface.
 	 */
-	if (possible_pds >= num_vregs) {
+	if (!data->num_pd_vregs) {
 		/* Do nothing if vregs do not include PD regulators (pronto-v3) */
 	} else if (wcnss->num_pds) {
 		info += wcnss->num_pds;

-- 
2.43.0

