From: Birk Skyum <birk.skyum@pm.me>
Date: Tue, 01 Dec 2026 12:36:34 +0100
Subject: [PATCH] soc: qcom: aoss: Fix the prevent_aoss_sleep message
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-qcom-aoss-prevent-sleep-v1-1-aaf987147148@pm.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0Q6CMBAEf4Xcs5e0jULjrxgfsKx6BFvk0JgQ/
 t1THie7MwspJoHSsVpowltUSjbwu4rSvc03sHTGFFyofXCen6k8uC2qPNofeWYdgJEb10Qc3B5
 djGS2rVf5/Mun88b6uvRI8y9H6/oF/aN3gXsAAAA=
X-Change-ID: 20261201-qcom-aoss-prevent-sleep-7078e504ed88
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Birk Skyum <birk.skyum@pm.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796124994; l=1829;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=EEu4QjG3gSnJi+t2cka1Uz6yTwjpIMDD2HaA5ORJUK8=;
 b=3cbr8aJ3+RRNZ1dEERYQX9exXpnLuCrjhq1ETuT2bGfTdqdKnIX7CY6hTQMcmLZINyfB0/2VV
 r+VQRK/px6cB1TuvVtxtE9ZzQPA2A7wk4o0X+pZVwo6p9DelvrSmlGF
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AOP keeps the AOSS out of sleep on {class: aoss_slp, res: sleep,
val: disable}. The prevent_aoss_sleep debugfs entry sends "res: sleep:
%s" without the val key, and maps Y, which asks to prevent sleep, to
"enable".

On a Samsung Galaxy Book4 Edge 14 (X1E-80-100), writing either Y or N
to the entry left the AOSD residency at 97 to 98 % of a suspend, while
the message above kept it at 0. Send that message, with "disable" for
Y and "enable" for N.

Fixes: d51d984c5525 ("soc: qcom: aoss: Add debugfs interface for sending messages")
Link: https://github.com/omacom/omarchy/discussions/15860#discussioncomment-19640176
Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
Compiled drivers/soc/qcom/qcom_aoss.o cleanly with W=1 and tested on a
Samsung Galaxy Book4 Edge 14 (X1E-80-100).
---
 drivers/soc/qcom/qcom_aoss.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/soc/qcom/qcom_aoss.c b/drivers/soc/qcom/qcom_aoss.c
index a6b673cd7..5ca8af4fc 100644
--- a/drivers/soc/qcom/qcom_aoss.c
+++ b/drivers/soc/qcom/qcom_aoss.c
@@ -498,7 +498,7 @@ struct qmp_debugfs_entry {
 
 static const struct qmp_debugfs_entry qmp_debugfs_entries[QMP_DEBUGFS_FILES] = {
 	{ "ddr_frequency_mhz", "{class: ddr, res: fixed, val: %u}", false },
-	{ "prevent_aoss_sleep", "{class: aoss_slp, res: sleep: %s}", true, "enable", "disable" },
+	{ "prevent_aoss_sleep", "{class: aoss_slp, res: sleep, val: %s}", true, "disable", "enable" },
 	{ "prevent_cx_collapse", "{class: cx_mol, res: cx, val: %s}", true, "mol", "off" },
 	{ "prevent_ddr_collapse", "{class: ddr_mol, res: ddr, val: %s}", true, "mol", "off" },
 };

---
base-commit: ef922b721a5e99348fc1f5801fdeb427ee14ee9f
change-id: 20261201-qcom-aoss-prevent-sleep-7078e504ed88

Best regards,
--  
Birk Skyum <birk.skyum@pm.me>

