From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Tue, 22 Dec 2026 21:43:09 +0100
Subject: [PATCH] usb: dwc3: qcom: Base vbus override on the next role
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-usb_dwc3_vbus_override-v1-1-1b4c7948b255@oldschoolsolutions.biz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqDMBBG4avIrBswE1prr1IkqPlrZ6NlBqMg3
 t3Q5bd47yCDCoxe1UGKLCbLXOBvFY3ffp7gJBUT1/zwzOxWG2LaxhDzsFpcMlQlwTUtnvfGtyk
 EUIl/io/s//G7O88L56YigGgAAAA=
X-Change-ID: 20261222-usb_dwc3_vbus_override-79e85719d33e
To: Thinh Nguyen <Thinh.Nguyen@synopsys.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Krishna Kurapati <krishna.kurapati@oss.qualcomm.com>
Cc: linux-arm-msm@vger.kernel.org, linux-usb@vger.kernel.org, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797972193; l=1874;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=oxbkMN11Fb+5J0rhWzXuLV8S9FUbxOpAwjMES/qN+Co=;
 b=9jyHj3wmalwDHEkPuus9pYvngQh6eNL9KqavFB0X7vtgS/VrHhiFs4P5vVlkjnqH5mHwIeoiw
 ICAgsXlnF6TDpQEzTBKdkm+gD2fA6Xu8+CHelsULOmWjrKRR7CybtOA
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dwc3_qcom_set_role_notifier() decides whether to set the QSCRATCH vbus
override from the current role instead of the role being entered. Leaving
device mode clears it as intended, but any switch away from host or none
sets it, including none -> host. A dual-role port that enters host mode
through the role switch then runs xHCI with UTMI_OTG_VBUS_VALID,
SW_SESSVLD_SEL and LANE0_PWR_PRESENT forced.

On the X1E001DE devkit with usb_1_ss1 configured as otg, the root hubs
come up on attach but no connect is ever seen on either the USB 2.0 or
the USB 3 port, while the same port works with dr_mode = "host".

Set the override only when entering device mode and clear it for every
other role, which matches what the commit adding the callback describes.

Fixes: 21188e8d6d75 ("usb: dwc3: qcom: Implement glue callbacks to facilitate runtime suspend")
Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 drivers/usb/dwc3/dwc3-qcom.c | 5 +----
 1 file changed, 1 insertion(+), 4 deletions(-)

diff --git a/drivers/usb/dwc3/dwc3-qcom.c b/drivers/usb/dwc3/dwc3-qcom.c
index d9f7bfcdc0cd3..484b05cf18875 100644
--- a/drivers/usb/dwc3/dwc3-qcom.c
+++ b/drivers/usb/dwc3/dwc3-qcom.c
@@ -653,10 +653,7 @@ static void dwc3_qcom_set_role_notifier(struct dwc3 *dwc, enum usb_role next_rol
 		return;
 	}
 
-	if (qcom->current_role == USB_ROLE_DEVICE)
-		dwc3_qcom_vbus_override_enable(qcom, false);
-	else if (qcom->current_role != USB_ROLE_DEVICE)
-		dwc3_qcom_vbus_override_enable(qcom, true);
+	dwc3_qcom_vbus_override_enable(qcom, next_role == USB_ROLE_DEVICE);
 
 	pm_runtime_mark_last_busy(qcom->dev);
 	pm_runtime_put_sync(qcom->dev);

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261222-usb_dwc3_vbus_override-79e85719d33e

Best regards,
-- 
Jens Glathe <jens.glathe@oldschoolsolutions.biz>

