From: Devon Openheim <devopenm@proton.me>
Date: Tue, 08 Dec 2026 08:27:38 +0100
Subject: [PATCH] soc: qcom: smsm: propagate -EPROBE_DEFER from
 smsm_parse_mbox()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-b4-smsm-probe-defer-v1-1-617956f59a78@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywrCQAxG4VcpWRvopCriq4iLmek/GqEXEhWh9
 N076vJbnLOQwxRO52Yhw1tdp7Ei7BrK9zjewNpXk7RyDNKeOO3ZBx94timBexQYS8wHidLFEgL
 VcjYU/fyul+vf/koP5Od3Reu6AWY/rcd3AAAA
X-Change-ID: 20261208-b4-smsm-probe-defer-2ac52a23af11
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796714858; l=1415;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=Iws/F2DeOCBAdtq5CicD+6xRwQMjelAmzTBNCEoTZW8=;
 b=nIbkWfMeyDDKifG0FCLoQpBhjd7ZaZ8q759/7GHHDh1N4GQCUIbzDdEPOaPk/iWnllAVNeL8M
 GHWDyNWHlkgC7UkRuERaZMvt6r81vXSaKRgLcaVy7Z0KNLUQPklPGYv
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an smsm DT node specifies a sparse mboxes list containing a mix of
empty phandles and valid mailbox cells (for example,
mboxes = <0>, <&apcs1 13>, <0>, <&apcs1 19>), fw_devlink skips creating
a supplier link for the mailbox controller. qcom-smsm can therefore
probe before the mailbox controller is ready, causing smsm_parse_mbox()
to return -EPROBE_DEFER.

Because qcom_smsm_probe() only checks for !ret and unconditionally falls
back to smsm_parse_ipc(), which returns 0 when no qcom,ipc-%d property
exists, -EPROBE_DEFER is silently ignored and hosts[id].mbox_chan stays
NULL. Propagate -EPROBE_DEFER to the driver core so qcom-smsm reprobes
once the mailbox controller has bound.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/soc/qcom/smsm.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/soc/qcom/smsm.c b/drivers/soc/qcom/smsm.c
index 021e9d1f6..0f3003ca1 100644
--- a/drivers/soc/qcom/smsm.c
+++ b/drivers/soc/qcom/smsm.c
@@ -565,6 +565,8 @@ static int qcom_smsm_probe(struct platform_device *pdev)
 		ret = smsm_parse_mbox(smsm, id);
 		if (!ret)
 			continue;
+		if (ret == -EPROBE_DEFER)
+			goto out_put;
 
 		ret = smsm_parse_ipc(smsm, id);
 		if (ret < 0)

---
base-commit: 15c904f9ffe013d23bbd71d3d2113b4e8ef12687
change-id: 20261208-b4-smsm-probe-defer-2ac52a23af11

Best regards,
--  
Devon Openheim <devopenm@proton.me>

