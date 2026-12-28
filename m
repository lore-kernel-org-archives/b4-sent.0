From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Mon, 28 Dec 2026 09:47:21 -0600
Subject: [PATCH] phy: qcom: qmp-pcie: Fix the second lane PCS writes of the
 SDX65
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-qmp-pcie-sdx65-lane1-v1-1-979e4642cf00@gmail.com>
X-B4-Tracking: v=1; b=H4sIAIiEMmsC/yXMQQ6CQAxA0auQrm1Ci4DxKsbFOFSp0XGYqiEh3
 J0Blm/x/wQmScXgXEyQ5K+mn5BBhwJ878JDULts4JIbYj7h8I4YvQpaNzY1vlwQQi7royeqKnI
 t5DQmueu4bS/X3fa7PcV/1xfM8wKJ7ANTeAAAAA==
X-Change-ID: 20261228-qmp-pcie-sdx65-lane1-2054c11331a7
To: Vinod Koul <vkoul@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>
Cc: Manivannan Sadhasivam <mani@kernel.org>, 
 Dmitry Baryshkov <lumag@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-phy@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798472840; l=1756;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=YrVW1V/p6oQcpZecf5U7sJwWveoeo/CVL8ttVVbwfs4=;
 b=JN5UFs4k6JiJ9kt23exDQfYqYtIl2KdVsmyN7+mY8zOR4bGxMdoTvJNDGe4h4gK8TS4CvUsD6
 nq4/dTlsNUCCPh8iMWztd6ApA54Y3fUhHgCCIiJA2mIfr5gs/Kk0UTx
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The init sequence of the SDX65 PHY sets two registers in the PCS block of
the second lane, at 0x1e24 and 0x1e28. They used to be in the PCS_MISC
table, with offsets from that block. When they moved to a table of their
own, qmp_pcie_offsets_v5_20 got the offset of the new block, but
qmp_pcie_offsets_v6_20, which the SDX65 uses, did not. Since then the two
writes go to 0x24 and 0x28 from the start of the PHY, in the TX block of
the first lane, and the intended registers are not written.

Add the offset. The SDX65 is the only user of qmp_pcie_offsets_v6_20 that
has a table for this block, so nothing changes for the others.

Found by reading the code.

Fixes: f9d35dd39bf4 ("phy: qualcomm: qmp-pcie: split PCS_LANE1 region")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
Compile tested only. I have no SDX65, so neither the wrong writes nor the
fix were seen on hardware.

This work was written with Claude, an AI coding assistant, from the
analysis to the text.
---
 drivers/phy/qualcomm/phy-qcom-qmp-pcie.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/phy/qualcomm/phy-qcom-qmp-pcie.c b/drivers/phy/qualcomm/phy-qcom-qmp-pcie.c
index 85c04c506..089bc48f8 100644
--- a/drivers/phy/qualcomm/phy-qcom-qmp-pcie.c
+++ b/drivers/phy/qualcomm/phy-qcom-qmp-pcie.c
@@ -4231,6 +4231,7 @@ static const struct qmp_pcie_offsets qmp_pcie_offsets_v6_20 = {
 	.serdes		= 0x1000,
 	.pcs		= 0x1200,
 	.pcs_misc	= 0x1400,
+	.pcs_lane1	= 0x1e00,
 	.tx		= 0x0000,
 	.rx		= 0x0200,
 	.tx2		= 0x0800,

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261228-qmp-pcie-sdx65-lane1-2054c11331a7

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

