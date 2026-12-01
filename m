From: Birk Skyum <birk.skyum@pm.me>
Date: Tue, 01 Dec 2026 12:36:42 +0100
Subject: [PATCH 2/3] firmware: qcom: scm: Allow QSEECOM on the Acer Aspire
 14 AI and 16 AI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-qcom-acer-aspire-ai-v1-2-384ff2fe30fe@pm.me>
References: <20261201-qcom-acer-aspire-ai-v1-0-384ff2fe30fe@pm.me>
In-Reply-To: <20261201-qcom-acer-aspire-ai-v1-0-384ff2fe30fe@pm.me>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Birk Skyum <birk.skyum@pm.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796125000; l=1037;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=f/yfu8z3r0HO7GfgEPEHQJhlJOD5utjaeFCpC7RMOkM=;
 b=DHgJVUOZ1VoedEl/BITm5EZOQlnYxWdqu0KdSpUSo1YgGlcA65sJtEP/BxjckAiKlgOluuhJg
 7AbszEd67GpA2I9QE62WsTz99w4SjHAYR3POh/S/LFmIgLxTNO2HvYk
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Acer Aspire 14 AI (A14-11M) and Aspire 16 AI (A16-11M) ship with
UEFI firmware that exposes UEFI variable storage through Qualcomm's
QSEECOM interface.

Add both compatibles to the QSEECOM allowlist so efivars works out of
the box.

Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
 drivers/firmware/qcom/qcom_scm.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/firmware/qcom/qcom_scm.c b/drivers/firmware/qcom/qcom_scm.c
index fcb04441d..3e78b4c8b 100644
--- a/drivers/firmware/qcom/qcom_scm.c
+++ b/drivers/firmware/qcom/qcom_scm.c
@@ -2225,6 +2225,8 @@ EXPORT_SYMBOL_GPL(qcom_scm_qseecom_app_send);
  + any potential issues with this, only allow validated machines for now.
  */
 static const struct of_device_id qcom_scm_qseecom_allowlist[] __maybe_unused = {
+	{ .compatible = "acer,aspire-a14-11m" },
+	{ .compatible = "acer,aspire-a16-11m" },
 	{ .compatible = "acer,swift-go-sfa14-11" },
 	{ .compatible = "asus,ascent-qn10" },
 	{ .compatible = "asus,vivobook-s15" },

-- 
2.56.0

