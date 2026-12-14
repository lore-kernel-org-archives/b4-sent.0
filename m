From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Mon, 14 Dec 2026 09:18:33 +0100
Subject: [PATCH v3] mailbox: Don't log an error for a missing mboxes entry
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-smsm-null-mbox-v3-1-90d88f24a64f@atlr-engineering.com>
X-B4-Tracking: v=1; b=H4sIAFimH2sC/3WPzQ6CMBCEX4X07Bq6xfpz8j2Mh25ZoAaKaZFoD
 O8uxYMHw3FmZ7+dfYvIwXEUp+wtAo8uut7PQm0yYRvjawZXzlpgjlpK1BC72IF/tC101D9B7ZQ
 pFR2K447FvHQPXLnnArxcvzo+6MZ2SJSUIBMZKBhvm2QtvOSlWePi0IfX0maUibF6eJQgodJWl
 9aiUVSdzdAGYF87z/NPvt7avhOpw4g/Eubqj4SQAxWkGbEgifsV0jRNH5+Py0gvAQAA
X-Change-ID: 20261126-smsm-null-mbox-353ad3b8495e
To: Jassi Brar <jassisinghbrar@gmail.com>
Cc: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Luca Weiss <luca@lucaweiss.eu>, Peng Fan <peng.fan@nxp.com>, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797236313; l=2274;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=Bbw9t8NudUr1PmaFohJlIyR16CaJU9f79UCmG/oMeG0=;
 b=wnquoZaybYMLDpqDJSLvFyxpwd+tDnMxFXCcCC9e9NqRDkUgrix55dWQJWPbmsgzxMKRN6u5R
 uVkPlm9tbY3DLNvmT6Szz2GjZJW0drN1ypgIF3hnZJk2NJXRgIDeWmo
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 8da4988b6e64 ("mailbox: Use dev_err when there is error"),
a missing 'mboxes' entry is logged as an error, although qcom_smsm,
qcom_smp2p, qcom_smd and mtk_crtc expect it and fall back. On msm8974
every boot prints, twice:

  qcom-smsm smsm: mbox_request_channel: can't parse "mboxes" property

Log -ENOENT at debug level again. Other parse errors stay errors.

Fixes: 8da4988b6e64 ("mailbox: Use dev_err when there is error")
Suggested-by: Jassi Brar <jassisinghbrar@gmail.com>
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
Tested on a Fairphone 2 (next-20261127): the line is gone, smsm still
probes and the modem recovers from 3 forced crashes.
---
Changes in v3:
- Fix the log level in the core instead of adding
  mbox_request_channel_optional(), drop the smsm patch (Jassi)
- Link to v2: https://patch.msgid.link/20261203-smsm-null-mbox-v2-0-b4b6e224b127@atlr-engineering.com

Changes in v2:
- Add mbox_request_channel_optional() to the mailbox core and use it,
  instead of parsing "mboxes" in smsm (Konrad)
- Drop Fixes: from the smsm patch, it now depends on patch 1
- Link to v1: https://patch.msgid.link/20261126-smsm-null-mbox-v1-1-f6c6dcc2a3bf@atlr-engineering.com
---
 drivers/mailbox/mailbox.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/mailbox/mailbox.c b/drivers/mailbox/mailbox.c
index efacd24a085d..d1389808045a 100644
--- a/drivers/mailbox/mailbox.c
+++ b/drivers/mailbox/mailbox.c
@@ -451,7 +451,11 @@ struct mbox_chan *mbox_request_channel(struct mbox_client *cl, int index)
 	ret = fwnode_property_get_reference_args(fwnode, "mboxes", "#mbox-cells",
 						 0, index, &fwspec);
 	if (ret) {
-		dev_err(dev, "%s: can't parse \"%s\" property\n", __func__, "mboxes");
+		/* A missing entry may be expected: let the client decide. */
+		if (ret == -ENOENT)
+			dev_dbg(dev, "%s: can't parse \"%s\" property\n", __func__, "mboxes");
+		else
+			dev_err(dev, "%s: can't parse \"%s\" property\n", __func__, "mboxes");
 		return ERR_PTR(ret);
 	}
 

---
base-commit: 20eef29b7c8465ac98d7dd6d6f2ac07a8d8056ca
change-id: 20261126-smsm-null-mbox-353ad3b8495e

Best regards,
--  
Alexandre Rapaille <arapaille@atlr-engineering.com>

