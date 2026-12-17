From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Thu, 17 Dec 2026 14:02:36 +0100
Subject: [PATCH v2 1/8] clk: qcom: allow gate clocks at register offset 0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-qcom-sm8750-support-v2-1-c3270d36bfa4@gmail.com>
References: <20261217-qcom-sm8750-support-v2-0-c3270d36bfa4@gmail.com>
In-Reply-To: <20261217-qcom-sm8750-support-v2-0-c3270d36bfa4@gmail.com>
To: Sumit Garg <sumit.garg@kernel.org>, u-boot@lists.u-boot-project.org, 
 u-boot-qcom@groups.io
Cc: Tom Rini <trini@konsulko.com>, Lukasz Majewski <lukma@nabladev.com>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Marek Vasut <marek.vasut+usb@mailbox.org>, 
 Sumit Garg <sumit.garg@oss.qualcomm.com>, Linus Walleij <linusw@kernel.org>, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797512562; l=1230;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=Gwe0xn8t8Ksiq/E9LzLcBpbaQr18vE6hTsIgz3wWUqw=;
 b=ZL1hFUHDwKB+JtZL7TugiZ9nMx+h5pEokNn1V98S+HXeNK+1NawXIKNmOV8GX/wqdtqnsCrlb
 pSSr1VaC0OnATqhaBTCF6Oq3SyR442AslHNCoP3Hj/3qODM0YP6VuyC
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

qcom_gate_clk_en() rejects entries with reg == 0 to catch unpopulated
slots in sparse gate_clk arrays. However, register offset 0x0000 is
valid for clock controllers such as SM8750 TCSRCC (where
TCSR_PCIE_0_CLKREF_EN sits at offset 0x0000).

Check !en_val instead, since unpopulated slots always have a zero
enable mask while every valid gate clock specifies a non-zero mask.

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Changes in v2:
- New patch to support TCSR_PCIE_0_CLKREF_EN at offset 0x0000.
---
 drivers/clk/qcom/clock-qcom.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clk/qcom/clock-qcom.c b/drivers/clk/qcom/clock-qcom.c
index fbb0552a..0383c313 100644
--- a/drivers/clk/qcom/clock-qcom.c
+++ b/drivers/clk/qcom/clock-qcom.c
@@ -76,7 +76,7 @@ void clk_enable_vote_clk(phys_addr_t base, const struct vote_clk *vclk)
 
 int qcom_gate_clk_en(const struct msm_clk_priv *priv, unsigned long id)
 {
-	if (id >= priv->data->num_clks || priv->data->clks[id].reg == 0) {
+	if (id >= priv->data->num_clks || !priv->data->clks[id].en_val) {
 		log_err("gcc@%#08llx: unknown clock ID %lu!\n",
 			priv->base, id);
 		return -ENOENT;

-- 
2.56.1

