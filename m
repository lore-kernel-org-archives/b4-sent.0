From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:56 +0200
Subject: [PATCH v2 24/35] usb: typec: add typec_enter_usb()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-24-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=4156;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=qVgqRByvv2vmxpag0+BGUazW8dAtw/MJT20W1D7ul+U=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SellnUaIEMF8lsRhc+fFMjJk5vjaicF6e4J
 KSODxyWpu+JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EngAKCRCLPIo+Aiko
 1c5tB/wPuiXGNVsBMo8IZdYDgWcJSC1hxsEdSMmfKTFElL6PvGme4+AnWwePl/D1JG2bPj/GMOm
 XDy4PQ8B7RtlereLJH/IiH1qix687HMa61MqWoBu3/K7/k7oV9+stYohYbbAVm8pMxhiOtVCifx
 0FsAjq9L3MPDZwMVjWhpTECBOFKm2qR6hEnnDxOvLd/F6tkG8omFfj30pu6MXxhhDJ6D4XjRdh+
 QqfJ4wrvIUxYP7yaChy5KjZfWbO00otHPPQVp/sdELF02/uwpwe2aM0Xhn0OeWKR57WAl1clAzw
 Rp5BNKAhLTl6W7fFUrTyVWpIhOA08R0KleQz3YZRVg5g5UNX
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

typec_set_mode() can configure the muxes and the retimers of a port only
for the states without any data. After the Enter_USB Message the muxes
and the retimers need the Enter_USB Data Object, so every port driver
supporting USB4 looks up and drives its own mux and retimer handles.

Add typec_enter_usb(), configuring the port for the USB Mode entered
with the Enter_USB Message and passing the message details to the muxes
and the retimers.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/class.c | 57 +++++++++++++++++++++++++++++++++++++++--------
 include/linux/usb/typec.h |  1 +
 2 files changed, 49 insertions(+), 9 deletions(-)

diff --git a/drivers/usb/typec/class.c b/drivers/usb/typec/class.c
index ee7eca8a1a5a..4a4d6f6d019a 100644
--- a/drivers/usb/typec/class.c
+++ b/drivers/usb/typec/class.c
@@ -6,11 +6,13 @@
  * Author: Heikki Krogerus <heikki.krogerus@linux.intel.com>
  */
 
+#include <linux/bitfield.h>
 #include <linux/module.h>
 #include <linux/mutex.h>
 #include <linux/property.h>
 #include <linux/slab.h>
 #include <linux/string_choices.h>
+#include <linux/usb/pd.h>
 #include <linux/usb/pd_vdo.h>
 #include <linux/usb/typec_mux.h>
 #include <linux/usb/typec_retimer.h>
@@ -2494,22 +2496,16 @@ enum typec_orientation typec_get_orientation(struct typec_port *port)
 }
 EXPORT_SYMBOL_GPL(typec_get_orientation);
 
-/**
- * typec_set_mode - Set mode of operation for USB Type-C connector
- * @port: USB Type-C connector
- * @mode: Accessory Mode, USB Operation or Safe State
- *
- * Configure @port for Accessory Mode @mode. This function will configure the
- * muxes and retimers needed for @mode.
- */
-int typec_set_mode(struct typec_port *port, int mode)
+static int typec_set_mode_data(struct typec_port *port, int mode, void *data)
 {
 	struct typec_retimer_state retimer_state = { };
 	struct typec_mux_state state = { };
 	int ret;
 
 	retimer_state.mode = mode;
+	retimer_state.data = data;
 	state.mode = mode;
+	state.data = data;
 
 	ret = typec_retimer_set(port->retimer, &retimer_state);
 	if (ret)
@@ -2517,8 +2513,51 @@ int typec_set_mode(struct typec_port *port, int mode)
 
 	return typec_mux_set(port->mux, &state);
 }
+
+/**
+ * typec_set_mode - Set mode of operation for USB Type-C connector
+ * @port: USB Type-C connector
+ * @mode: Accessory Mode, USB Operation or Safe State
+ *
+ * Configure @port for Accessory Mode @mode. This function will configure the
+ * muxes and retimers needed for @mode.
+ */
+int typec_set_mode(struct typec_port *port, int mode)
+{
+	return typec_set_mode_data(port, mode, NULL);
+}
 EXPORT_SYMBOL_GPL(typec_set_mode);
 
+/**
+ * typec_enter_usb - Configure USB Type-C connector for an entered USB Mode
+ * @port: USB Type-C connector
+ * @data: Enter_USB Message details
+ *
+ * Configure the muxes and retimers of @port for the USB Mode that was entered
+ * with the Enter_USB Message described by @data.
+ */
+int typec_enter_usb(struct typec_port *port, const struct enter_usb_data *data)
+{
+	int mode;
+
+	switch (FIELD_GET(EUDO_USB_MODE_MASK, data->eudo)) {
+	case EUDO_USB_MODE_USB2:
+		mode = TYPEC_MODE_USB2;
+		break;
+	case EUDO_USB_MODE_USB3:
+		mode = TYPEC_MODE_USB3;
+		break;
+	case EUDO_USB_MODE_USB4:
+		mode = TYPEC_MODE_USB4;
+		break;
+	default:
+		return -EINVAL;
+	}
+
+	return typec_set_mode_data(port, mode, (void *)data);
+}
+EXPORT_SYMBOL_GPL(typec_enter_usb);
+
 /* --------------------------------------- */
 
 /**
diff --git a/include/linux/usb/typec.h b/include/linux/usb/typec.h
index 10a783b738ef..b1ada82b4380 100644
--- a/include/linux/usb/typec.h
+++ b/include/linux/usb/typec.h
@@ -353,6 +353,7 @@ int typec_set_orientation(struct typec_port *port,
 			  enum typec_orientation orientation);
 enum typec_orientation typec_get_orientation(struct typec_port *port);
 int typec_set_mode(struct typec_port *port, int mode);
+int typec_enter_usb(struct typec_port *port, const struct enter_usb_data *data);
 
 void *typec_get_drvdata(struct typec_port *port);
 

-- 
2.47.3

