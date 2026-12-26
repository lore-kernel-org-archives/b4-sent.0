From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:37 +0200
Subject: [PATCH v2 05/35] usb: typec: ucsi: displayport: let a rebound
 driver configure the mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-5-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1644;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=/MFrFRL6MGdGxIO18EqGKsFpVGzrkF56LChcjT2wUd4=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SR5GPDzrfzJADJFCnwzBmema6X8zrWPQX8R
 awor/icGpiJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EkQAKCRCLPIo+Aiko
 1es5B/9Jg7WCTvDu0YWZarjyeTUErUG3MxCSdsBHSWUZcZvBxuypdcAD3p2xMUCUj/lpaA7CVsE
 1i3Vriwr68rEmiMmYGZndHtuTE0Voi2mBToYRPUiea7Ol9AtNw8p8mf18abThke2Eg0GCnDTEE1
 somjb6p9cLnEObNm85ZjOx3KR9xJry9zItwfl59ibF5agjsq0jNqbL6CEbV0TAKgZIFSyFvLvX5
 +vkTGy9fZEW++Jo5NS2ILXOIQoy/20fk8PgJX7SyRuSKrSWoHi+F2SVkfKLWCE9lxKUMe+U+0iL
 0tlEDIC+zbSa8gpN3XYoh2gbluMhjbQLFffOAE5m4H68ZwPg
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Without alternate mode override, the mode can only be entered and
configured once. When the DisplayPort alternate mode driver is unbound,
the typec bus marks the partner mode inactive and moves the mux to the
safe state, but the port mode stays initialized. Once the driver is
bound again its Enter Mode is refused, and the display stays off until
the partner is reconnected.

The Enter Mode only reaches the port for an inactive partner mode, so an
initialized port mode means that the driver is starting over. Let it
enter and configure the mode again.

Fixes: af8622f6a585 ("usb: typec: ucsi: Support for DisplayPort alt mode")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/displayport.c | 9 +++------
 1 file changed, 3 insertions(+), 6 deletions(-)

diff --git a/drivers/usb/typec/ucsi/displayport.c b/drivers/usb/typec/ucsi/displayport.c
index 2111c7f70a6f..4f2fc9b07e6d 100644
--- a/drivers/usb/typec/ucsi/displayport.c
+++ b/drivers/usb/typec/ucsi/displayport.c
@@ -57,13 +57,10 @@ static int ucsi_displayport_enter(struct typec_altmode *alt, u32 *vdo)
 	if (!ucsi_con_mutex_lock(dp->con))
 		return -ENOTCONN;
 
+	/* A newly bound alternate mode driver starts over */
 	if (!dp->override && dp->initialized) {
-		const struct typec_altmode *p = typec_altmode_get_partner(alt);
-
-		dev_warn(&p->dev,
-			 "firmware doesn't support alternate mode overriding\n");
-		ret = -EOPNOTSUPP;
-		goto err_unlock;
+		dp->initialized = false;
+		dp->data.conf = 0;
 	}
 
 	command = UCSI_GET_CURRENT_CAM | UCSI_CONNECTOR_NUMBER(dp->con->num);

-- 
2.47.3

