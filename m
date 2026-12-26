From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:35 +0200
Subject: [PATCH v2 03/35] usb: typec: Balance the module reference of an
 active alternate mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-3-1f61ceb72f8f@oss.qualcomm.com>
References: <20261226-ucsi-glink-altmode-v2-0-1f61ceb72f8f@oss.qualcomm.com>
In-Reply-To: <20261226-ucsi-glink-altmode-v2-0-1f61ceb72f8f@oss.qualcomm.com>
To: Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 RD Babiera <rdbabiera@google.com>, Benson Leung <bleung@chromium.org>, 
 Abhishek Pandit-Subedi <abhishekpandit@chromium.org>, 
 Pengyu Luo <mitltlatltl@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Bjorn Andersson <andersson@kernel.org>, Jameson Thies <jthies@google.com>, 
 Andrei Kuchynski <akuchynski@chromium.org>, 
 Tzung-Bi Shih <tzungbi@kernel.org>, Sven Peter <sven@kernel.org>, 
 Guenter Roeck <groeck@chromium.org>, Konrad Dybcio <konradybcio@kernel.org>, 
 Abel Vesa <abelvesa@kernel.org>
Cc: linux-usb@vger.kernel.org, chrome-platform@lists.linux.dev, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2283;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=ql5E4QBdROnA72O63CksF6rfMIrcIt6TWmB9SLBcoU4=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SQPPaDplbAqALGGjQmFMdPtgqMcJOFHAyec
 pTKxMXb/VCJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EkAAKCRCLPIo+Aiko
 1dx+CACJxKctgGMI4Q4GGs02izK9opn4escd474jaCZPHZUl9W32RqvKRODPgtPcPwYXXw1wXML
 ooI8slKUI97KaFPyP8cSreGF7nyMROiuqD+xUuq9SgvnEBSpnM0XmzacmXMhUCAdEJNDLcQDqUG
 r9PXlOY72uFvIXjGr93SyLHs0TiB7JNd7XoKg39Z4bz0/qBmw70VTVUmKP+qwPMbP8Ul+gCRbuv
 Pwk9a2zokl45ncuayjL5NyKtn+g/gbhvlMmoWpby2+9mfQUy06KlZNohNycboZ8Tk1V4gY1+Vvm
 0NZNEebWLQfC0Q+8KL8ejy6T5LUe77GZwoNPMb8paC5S2Ppz
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

typec_altmode_update_active() takes a reference to the alternate mode
driver module when the mode becomes active and drops it when the mode
becomes inactive, in both cases only if a driver is bound at that point.
If the port driver marks the mode active before the alternate mode driver
is bound to it, no reference is taken, but one is still dropped later.
The reference count gets too low, and the following activations and
deactivations trigger the warnings in typec_altmode_update_active() and
module_put().

Remember the module the reference was taken to and drop only that one.

Fixes: 8a37d87d72f0 ("usb: typec: Bus type for alternate modes")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/bus.h   |  2 ++
 drivers/usb/typec/class.c | 13 ++++++++-----
 2 files changed, 10 insertions(+), 5 deletions(-)

diff --git a/drivers/usb/typec/bus.h b/drivers/usb/typec/bus.h
index 7df5deb1dd3a..1bb108b1d01a 100644
--- a/drivers/usb/typec/bus.h
+++ b/drivers/usb/typec/bus.h
@@ -23,6 +23,8 @@ struct altmode {
 
 	struct altmode			*partner;
 	struct altmode			*plug[2];
+
+	struct module			*active_owner;
 };
 
 #define to_altmode(d) container_of(d, struct altmode, adev)
diff --git a/drivers/usb/typec/class.c b/drivers/usb/typec/class.c
index cbd90d36ea95..f95418d020b5 100644
--- a/drivers/usb/typec/class.c
+++ b/drivers/usb/typec/class.c
@@ -299,16 +299,19 @@ static void typec_altmode_put_partner(struct altmode *altmode)
  */
 void typec_altmode_update_active(struct typec_altmode *adev, bool active)
 {
+	struct altmode *altmode = to_altmode(adev);
 	char dir[6];
 
 	if (adev->active == active)
 		return;
 
-	if (!is_typec_port(adev->dev.parent) && adev->dev.driver) {
-		if (!active)
-			module_put(adev->dev.driver->owner);
-		else
-			WARN_ON(!try_module_get(adev->dev.driver->owner));
+	/* The driver can get bound to a mode that is already active */
+	if (!active) {
+		module_put(altmode->active_owner);
+		altmode->active_owner = NULL;
+	} else if (!is_typec_port(adev->dev.parent) && adev->dev.driver) {
+		if (!WARN_ON(!try_module_get(adev->dev.driver->owner)))
+			altmode->active_owner = adev->dev.driver->owner;
 	}
 
 	adev->active = active;

-- 
2.47.3

