From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:44:06 +0200
Subject: [PATCH v2 34/35] usb: typec: ucsi: glink: merge pmic_glink_altmode
 driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-34-1f61ceb72f8f@oss.qualcomm.com>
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
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Dmitry Baryshkov <lumag@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=64877;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=FQk8rC8Fs9tvQjGJmEBwlbj8mJa9LasbCtReBljidQM=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SlcIy3P/bMqnbosjAYkIfHMoRWBZhv110rK
 qZ2d/+nkH2JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EpQAKCRCLPIo+Aiko
 1e56CACeLS5TnYFSShuLqBDX6MMKXvgAOMVr+vHpMQdgsPf8Mh76B64xjQRBT27zgJPDnQC4adJ
 3qxWMJ2N2hGMrqv8myE5k8vZtUrDLCYECWIBVBqS36U7BB5rEeNIi0k3z+yrrntz3btyp/YrkTe
 U5fuJ9E9Hus7Ug8Dd873fgCo15Xn/ML4KMDzYEBgGbL9oMG9lmpSjfhlAKl8U0ZtctBWLlXXTFd
 75k8ejNx2wqIqyf6wtNhu/U5ZcgHVUYPCA6F0epApJ+s1g72PeXrJf7wafA2CrblBBt+jIbidKi
 m4PwTWp3Ww+PYWzC3WGk/GGu3/Uom7twHh//ts08FcIQfwlU
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Dmitry Baryshkov <dmitry.baryshkov@linaro.org>

The firmware on PMIC GLINK platforms enters the alternate modes on its
own and reports them through separate PAN messages instead of UCSI. The
pmic_glink_altmode driver handles those by programming the muxes,
switches and retimers directly, racing with the UCSI driver, which
drives the same components, and without any link between the altmode
and the Type-C port.

Handle these messages in the UCSI glue instead, reporting them as a PPM
supporting the alternate mode details would. Unless the PPM lists them
itself, the port alternate modes are DisplayPort and, on SC8280XP,
Thunderbolt 3. The modes entered by the firmware are listed as the
partner alternate modes, a CAM change is flagged when the firmware
enters or exits one, and GET_CURRENT_CAM and GET_CAM_CS are answered
from the PAN notifications. The UCSI core then registers the partner
modes, and the DisplayPort alternate mode driver configures the pin
assignment chosen by the firmware, sets up the muxes and delivers HPD.

Thunderbolt 3 and USB4 are handled the same way. The PPM doesn't report
the cable, the glue answers GET_CABLE_PROPERTY and the cable plug modes
with the cable speed and type from the notification, flagging a CAM
change when they change. A USB4 partner is flagged in the connector
status, with a partner change. The Thunderbolt alternate mode driver then
configures the mux and the retimer for Thunderbolt 3, the UCSI core does
it for USB4. As the alternate mode drivers now set up the hardware,
imply them.

The PPM doesn't report the HPD state either. It is passed to the UCSI
core as an Attention: the glue flags it in the connector status and
answers GET_ATTENTION_VDO with the DP Status built from the notification.

Below UCSI 2.0 the core uses neither GET_CAM_CS and GET_ATTENTION_VDO
nor the USB4 partner flags. Set the quirks for them, the latter only on
the SoCs supporting USB4. Glymur reports UCSI 2.1 and needs neither.

The USB, safe and accessory states are left to the UCSI core, which
sets them from the connector status. The PAN messages don't report
accessories, an analog audio adapter shows up as a USB3 connection.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@linaro.org>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/soc/qcom/Makefile             |    1 -
 drivers/soc/qcom/pmic_glink_altmode.c |  764 ------------------------
 drivers/usb/typec/ucsi/Kconfig        |    2 +
 drivers/usb/typec/ucsi/ucsi_glink.c   | 1032 ++++++++++++++++++++++++++++++++-
 4 files changed, 1009 insertions(+), 790 deletions(-)

diff --git a/drivers/soc/qcom/Makefile b/drivers/soc/qcom/Makefile
index bddd6f0a5836..dd389e0598c8 100644
--- a/drivers/soc/qcom/Makefile
+++ b/drivers/soc/qcom/Makefile
@@ -11,7 +11,6 @@ obj-$(CONFIG_QCOM_PD_MAPPER)	+= qcom_pd_mapper.o
 obj-$(CONFIG_QCOM_PDR_HELPERS)	+= pdr_interface.o
 obj-$(CONFIG_QCOM_PDR_MSG)	+= qcom_pdr_msg.o
 obj-$(CONFIG_QCOM_PMIC_GLINK)	+= pmic_glink.o
-obj-$(CONFIG_QCOM_PMIC_GLINK)	+= pmic_glink_altmode.o
 obj-$(CONFIG_QCOM_PMIC_PDCHARGER_ULOG)	+= pmic_pdcharger_ulog.o
 CFLAGS_pmic_pdcharger_ulog.o	:=  -I$(src)
 obj-$(CONFIG_QCOM_QMI_TMD) += qmi_tmd.o
diff --git a/drivers/soc/qcom/pmic_glink_altmode.c b/drivers/soc/qcom/pmic_glink_altmode.c
deleted file mode 100644
index b62583d5f7d5..000000000000
--- a/drivers/soc/qcom/pmic_glink_altmode.c
+++ /dev/null
@@ -1,764 +0,0 @@
-// SPDX-License-Identifier: GPL-2.0-only
-/*
- * Copyright (c) 2019-2020, The Linux Foundation. All rights reserved.
- * Copyright (c) 2022, Linaro Ltd
- */
-#include <linux/auxiliary_bus.h>
-#include <linux/bitfield.h>
-#include <linux/cleanup.h>
-#include <linux/module.h>
-#include <linux/of.h>
-#include <linux/of_device.h>
-#include <linux/mutex.h>
-#include <linux/property.h>
-#include <linux/soc/qcom/pdr.h>
-#include <drm/bridge/aux-bridge.h>
-
-#include <linux/usb/pd.h>
-#include <linux/usb/typec_altmode.h>
-#include <linux/usb/typec_dp.h>
-#include <linux/usb/typec_mux.h>
-#include <linux/usb/typec_retimer.h>
-#include <linux/usb/typec_tbt.h>
-
-#include <linux/soc/qcom/pmic_glink.h>
-
-#define PMIC_GLINK_MAX_PORTS	3
-
-#define USBC_SC8180X_NOTIFY_IND	0x13
-#define USBC_CMD_WRITE_REQ      0x15
-#define USBC_NOTIFY_IND		0x16
-
-#define ALTMODE_PAN_EN		0x10
-#define ALTMODE_PAN_ACK		0x11
-
-/* These fields are ignored on older FWs */
-#define PAN_EN_OS_TYPE		GENMASK(6, 3)
- #define PAN_EN_OS_DEFAULT	1
- #define PAN_EN_OS_INSTALLER	2
-#define PAN_EN_VERSION		GENMASK(2, 0)
-
-struct usbc_write_req {
-	struct pmic_glink_hdr   hdr;
-	__le32 cmd;
-	__le32 arg;
-	__le32 reserved;
-};
-
-struct usbc_sc8280x_dp_data {
-	u8 pin_assignment : 6;
-	u8 hpd_state : 1;
-	u8 hpd_irq : 1;
-	u8 res[7];
-};
-
-/* Used for both TBT and USB4 notifications */
-struct usbc_sc8280x_tbt_data {
-	u8 usb_speed : 3;
-	u8 cable_type : 3;
-	/* This field is NOP on USB4, all cables support rounded rates by spec */
-	u8 rounded_cable : 1;
-	u8 power_limited : 1;
-	u8 res[7];
-};
-
-struct usbc_notify {
-	struct pmic_glink_hdr hdr;
-	u8 port_idx;
-	u8 orientation;
-	u8 mux_ctrl;
-#define MUX_CTRL_STATE_NO_CONN			0
-#define MUX_CTRL_STATE_USB3_ONLY		1
-#define MUX_CTRL_STATE_DP4LN			2
-#define MUX_CTRL_STATE_USB3_DP			3
-#define MUX_CTRL_STATE_TUNNELING		4
-
-	u8 res;
-	__le16 vid;
-	__le16 svid;
-	union usbc_sc8280x_extended_data {
-		struct usbc_sc8280x_dp_data dp;
-		struct usbc_sc8280x_tbt_data tbt;
-	} extended_data;
-	u32 reserved;
-};
-
-struct usbc_sc8180x_notify {
-	struct pmic_glink_hdr hdr;
-	__le32 notification;
-	__le32 reserved[2];
-};
-
-enum pmic_glink_altmode_pin_assignment {
-	DPAM_HPD_OUT,
-	DPAM_HPD_A,
-	DPAM_HPD_B,
-	DPAM_HPD_C,
-	DPAM_HPD_D,
-	DPAM_HPD_E,
-	DPAM_HPD_F,
-};
-
-struct pmic_glink_altmode;
-
-#define work_to_altmode_port(w) container_of((w), struct pmic_glink_altmode_port, work)
-
-struct pmic_glink_altmode_port {
-	struct pmic_glink_altmode *altmode;
-	unsigned int index;
-
-	struct typec_switch *typec_switch;
-	struct typec_mux *typec_mux;
-	struct typec_mux_state state;
-	struct typec_retimer *typec_retimer;
-	struct typec_retimer_state retimer_state;
-	struct typec_altmode dp_alt;
-	struct typec_altmode tbt_alt;
-
-	struct work_struct work;
-
-	struct auxiliary_device *bridge;
-
-	enum typec_orientation orientation;
-	u16 svid;
-	struct usbc_sc8280x_tbt_data tbt_data;
-	u8 dp_data;
-	u8 mode;
-	u8 hpd_state;
-	u8 hpd_irq;
-	u8 mux_ctrl;
-};
-
-#define work_to_altmode(w) container_of((w), struct pmic_glink_altmode, enable_work)
-
-struct pmic_glink_altmode {
-	struct device *dev;
-
-	unsigned int owner_id;
-
-	/* To synchronize WRITE_REQ acks */
-	struct mutex lock;
-
-	struct completion pan_ack;
-	struct pmic_glink_client *client;
-
-	struct work_struct enable_work;
-
-	struct pmic_glink_altmode_port ports[PMIC_GLINK_MAX_PORTS];
-};
-
-static int pmic_glink_altmode_request(struct pmic_glink_altmode *altmode, u32 cmd, u32 arg)
-{
-	struct usbc_write_req req = {};
-	unsigned long left;
-	int ret;
-
-	/*
-	 * The USBC_CMD_WRITE_REQ ack doesn't identify the request, so wait for
-	 * one ack at a time.
-	 */
-	guard(mutex)(&altmode->lock);
-
-	req.hdr.owner = cpu_to_le32(altmode->owner_id);
-	req.hdr.type = cpu_to_le32(PMIC_GLINK_REQ_RESP);
-	req.hdr.opcode = cpu_to_le32(USBC_CMD_WRITE_REQ);
-	req.cmd = cpu_to_le32(cmd);
-	req.arg = cpu_to_le32(arg);
-
-	ret = pmic_glink_send(altmode->client, &req, sizeof(req));
-	if (ret) {
-		dev_err(altmode->dev, "failed to send altmode request: %#x (%d)\n", cmd, ret);
-		return ret;
-	}
-
-	left = wait_for_completion_timeout(&altmode->pan_ack, 5 * HZ);
-	if (!left) {
-		dev_err(altmode->dev, "timeout waiting for altmode request ack for: %#x\n", cmd);
-		return -ETIMEDOUT;
-	}
-
-	return 0;
-}
-
-static void pmic_glink_altmode_enable_dp(struct pmic_glink_altmode *altmode,
-					 struct pmic_glink_altmode_port *port,
-					 u8 mode, bool hpd_state,
-					 bool hpd_irq)
-{
-	struct typec_displayport_data dp_data = {};
-	int ret;
-
-	dp_data.status = DP_STATUS_ENABLED;
-	if (hpd_state)
-		dp_data.status |= DP_STATUS_HPD_STATE;
-	if (hpd_irq)
-		dp_data.status |= DP_STATUS_IRQ_HPD;
-	dp_data.conf = DP_CONF_SET_PIN_ASSIGN(mode);
-
-	port->state.alt = &port->dp_alt;
-	port->state.data = &dp_data;
-	port->state.mode = TYPEC_MODAL_STATE(mode);
-
-	ret = typec_mux_set(port->typec_mux, &port->state);
-	if (ret)
-		dev_err(altmode->dev, "failed to switch mux to DP: %d\n", ret);
-
-	port->retimer_state.alt = &port->dp_alt;
-	port->retimer_state.data = &dp_data;
-	port->retimer_state.mode = TYPEC_MODAL_STATE(mode);
-
-	ret = typec_retimer_set(port->typec_retimer, &port->retimer_state);
-	if (ret)
-		dev_err(altmode->dev, "failed to setup retimer to DP: %d\n", ret);
-}
-
-static void pmic_glink_altmode_enable_tbt(struct pmic_glink_altmode *altmode,
-					  struct pmic_glink_altmode_port *port)
-{
-	struct usbc_sc8280x_tbt_data *tbt = &port->tbt_data;
-	struct typec_thunderbolt_data tbt_data = {};
-	u32 cable_speed;
-	int ret;
-
-	/* Device Discover Mode VDO */
-	tbt_data.device_mode = TBT_MODE;
-	tbt_data.device_mode |= TBT_SET_ADAPTER(TBT_ADAPTER_TYPE_TBT2_LEGACY);
-
-	/* Cable Discover Mode VDO */
-	tbt_data.cable_mode = TBT_MODE;
-
-	if (tbt->usb_speed == 0) {
-		cable_speed = TBT_CABLE_USB3_PASSIVE;
-	} else if (tbt->usb_speed == 1) {
-		cable_speed = TBT_CABLE_10_AND_20GBPS;
-	} else {
-		dev_err(altmode->dev,
-			"Got illegal TBT3 cable speed value (%u), falling back to passive\n",
-			tbt->usb_speed);
-		cable_speed = TBT_CABLE_USB3_PASSIVE;
-	}
-	tbt_data.cable_mode |= TBT_SET_CABLE_SPEED(cable_speed);
-
-	if (tbt->cable_type) {
-		tbt_data.cable_mode |= TBT_CABLE_ACTIVE_PASSIVE;
-		tbt_data.cable_mode |= TBT_SET_CABLE_ROUNDED(tbt->rounded_cable);
-	}
-
-	/* Enter Mode VDO */
-	tbt_data.enter_vdo |= TBT_MODE;
-	tbt_data.enter_vdo |= TBT_ENTER_MODE_CABLE_SPEED(cable_speed);
-
-	if (tbt->cable_type) {
-		tbt_data.enter_vdo |= TBT_CABLE_ACTIVE_PASSIVE;
-		tbt_data.enter_vdo |= TBT_SET_CABLE_ROUNDED(tbt->rounded_cable);
-	}
-
-	port->state.alt = &port->tbt_alt;
-	port->state.data = &tbt_data;
-	port->state.mode = TYPEC_MODAL_STATE(port->mode);
-
-	ret = typec_mux_set(port->typec_mux, &port->state);
-	if (ret)
-		dev_err(altmode->dev, "failed to switch mux to USB: %d\n", ret);
-
-	port->retimer_state.alt = &port->tbt_alt;
-	port->retimer_state.data = &tbt_data;
-	port->retimer_state.mode = TYPEC_MODAL_STATE(port->mode);
-
-	ret = typec_retimer_set(port->typec_retimer, &port->retimer_state);
-	if (ret)
-		dev_err(altmode->dev, "failed to setup retimer to USB: %d\n", ret);
-}
-
-static void pmic_glink_altmode_enable_usb4(struct pmic_glink_altmode *altmode,
-					   struct pmic_glink_altmode_port *port)
-{
-	struct usbc_sc8280x_tbt_data *tbt = &port->tbt_data;
-	struct enter_usb_data data = {};
-	int ret;
-
-	data.eudo = FIELD_PREP(EUDO_USB_MODE_MASK, EUDO_USB_MODE_USB4);
-
-	if (tbt->usb_speed == 0) {
-		data.eudo |= FIELD_PREP(EUDO_CABLE_SPEED_MASK, EUDO_CABLE_SPEED_USB4_GEN2);
-	} else if (tbt->usb_speed == 1) {
-		data.eudo |= FIELD_PREP(EUDO_CABLE_SPEED_MASK, EUDO_CABLE_SPEED_USB4_GEN3);
-	} else {
-		pr_err("Got illegal USB4 cable speed value (%u), falling back to G2\n",
-		       tbt->usb_speed);
-		data.eudo |= FIELD_PREP(EUDO_CABLE_SPEED_MASK, EUDO_CABLE_SPEED_USB4_GEN2);
-	}
-
-	data.eudo |= FIELD_PREP(EUDO_CABLE_TYPE_MASK, tbt->cable_type);
-
-	port->state.alt = NULL;
-	port->state.data = &data;
-	port->state.mode = TYPEC_MODE_USB4;
-
-	ret = typec_mux_set(port->typec_mux, &port->state);
-	if (ret)
-		dev_err(altmode->dev, "failed to switch mux to USB: %d\n", ret);
-
-	port->retimer_state.alt = NULL;
-	port->retimer_state.data = &data;
-	port->retimer_state.mode = TYPEC_MODE_USB4;
-
-	ret = typec_retimer_set(port->typec_retimer, &port->retimer_state);
-	if (ret)
-		dev_err(altmode->dev, "failed to setup retimer to USB: %d\n", ret);
-}
-
-static void pmic_glink_altmode_enable_usb(struct pmic_glink_altmode *altmode,
-					  struct pmic_glink_altmode_port *port)
-{
-	int ret;
-
-	port->state.alt = NULL;
-	port->state.data = NULL;
-	port->state.mode = TYPEC_STATE_USB;
-
-	ret = typec_mux_set(port->typec_mux, &port->state);
-	if (ret)
-		dev_err(altmode->dev, "failed to switch mux to USB: %d\n", ret);
-
-	port->retimer_state.alt = NULL;
-	port->retimer_state.data = NULL;
-	port->retimer_state.mode = TYPEC_STATE_USB;
-
-	ret = typec_retimer_set(port->typec_retimer, &port->retimer_state);
-	if (ret)
-		dev_err(altmode->dev, "failed to setup retimer to USB: %d\n", ret);
-}
-
-static void pmic_glink_altmode_safe(struct pmic_glink_altmode *altmode,
-				    struct pmic_glink_altmode_port *port)
-{
-	int ret;
-
-	port->state.alt = NULL;
-	port->state.data = NULL;
-	port->state.mode = TYPEC_STATE_SAFE;
-
-	ret = typec_mux_set(port->typec_mux, &port->state);
-	if (ret)
-		dev_err(altmode->dev, "failed to switch mux to safe mode: %d\n", ret);
-
-	port->retimer_state.alt = NULL;
-	port->retimer_state.data = NULL;
-	port->retimer_state.mode = TYPEC_STATE_SAFE;
-
-	ret = typec_retimer_set(port->typec_retimer, &port->retimer_state);
-	if (ret)
-		dev_err(altmode->dev, "failed to setup retimer to USB: %d\n", ret);
-}
-
-static void pmic_glink_altmode_worker(struct work_struct *work)
-{
-	struct pmic_glink_altmode_port *alt_port = work_to_altmode_port(work);
-	struct pmic_glink_altmode *altmode = alt_port->altmode;
-	enum drm_connector_status conn_status;
-
-	typec_switch_set(alt_port->typec_switch, alt_port->orientation);
-
-	/*
-	 * MUX_CTRL_STATE_DP4LN/USB3_DP may only be set if SVID=DP, but we need
-	 * to special-case the SVID=DP && mux_ctrl=NO_CONN case to deliver a
-	 * HPD notification
-	 */
-	if (alt_port->svid == USB_TYPEC_DP_SID) {
-		if (alt_port->mux_ctrl == MUX_CTRL_STATE_NO_CONN) {
-			pmic_glink_altmode_safe(altmode, alt_port);
-		} else {
-			pmic_glink_altmode_enable_dp(altmode, alt_port,
-						     alt_port->mode,
-						     alt_port->hpd_state,
-						     alt_port->hpd_irq);
-		}
-
-		if (alt_port->hpd_state)
-			conn_status = connector_status_connected;
-		else
-			conn_status = connector_status_disconnected;
-
-		drm_aux_hpd_bridge_notify(&alt_port->bridge->dev, conn_status);
-	} else if (alt_port->mux_ctrl == MUX_CTRL_STATE_TUNNELING) {
-		if (alt_port->svid == USB_TYPEC_TBT_SID)
-			pmic_glink_altmode_enable_tbt(altmode, alt_port);
-		else
-			pmic_glink_altmode_enable_usb4(altmode, alt_port);
-	} else if (alt_port->mux_ctrl == MUX_CTRL_STATE_USB3_ONLY) {
-		pmic_glink_altmode_enable_usb(altmode, alt_port);
-	} else if (alt_port->mux_ctrl == MUX_CTRL_STATE_NO_CONN) {
-		pmic_glink_altmode_safe(altmode, alt_port);
-	} else {
-		dev_err(altmode->dev, "Got unknown mux_ctrl: %u on port %u, forcing safe mode\n",
-			alt_port->mux_ctrl, alt_port->index);
-		pmic_glink_altmode_safe(altmode, alt_port);
-	}
-
-	pmic_glink_altmode_request(altmode, ALTMODE_PAN_ACK, alt_port->index);
-}
-
-static enum typec_orientation pmic_glink_altmode_orientation(unsigned int orientation)
-{
-	if (orientation == 0)
-		return TYPEC_ORIENTATION_NORMAL;
-	else if (orientation == 1)
-		return TYPEC_ORIENTATION_REVERSE;
-	else
-		return TYPEC_ORIENTATION_NONE;
-}
-
-#define SC8180X_PORT_MASK		0x000000ff
-#define SC8180X_ORIENTATION_MASK	0x0000ff00
-#define SC8180X_MUX_MASK		0x00ff0000
-#define SC8180X_MODE_MASK		0x3f000000
-#define SC8180X_HPD_STATE_MASK		0x40000000
-#define SC8180X_HPD_IRQ_MASK		0x80000000
-
-static void pmic_glink_altmode_sc8180xp_notify(struct pmic_glink_altmode *altmode,
-					       const void *data, size_t len)
-{
-	struct pmic_glink_altmode_port *alt_port;
-	const struct usbc_sc8180x_notify *msg;
-	u32 notification;
-	u8 orientation;
-	u8 hpd_state;
-	u8 hpd_irq;
-	u16 svid;
-	u8 port;
-	u8 mode;
-	u8 mux;
-
-	if (len != sizeof(*msg)) {
-		dev_warn(altmode->dev, "invalid length of USBC_NOTIFY indication: %zd\n", len);
-		return;
-	}
-
-	msg = data;
-	notification = le32_to_cpu(msg->notification);
-	port = FIELD_GET(SC8180X_PORT_MASK, notification);
-	orientation = FIELD_GET(SC8180X_ORIENTATION_MASK, notification);
-	mux = FIELD_GET(SC8180X_MUX_MASK, notification);
-	mode = FIELD_GET(SC8180X_MODE_MASK, notification) - DPAM_HPD_A;
-	hpd_state = FIELD_GET(SC8180X_HPD_STATE_MASK, notification);
-	hpd_irq = FIELD_GET(SC8180X_HPD_IRQ_MASK, notification);
-
-	if (mux == MUX_CTRL_STATE_DP4LN || mux == MUX_CTRL_STATE_USB3_DP)
-		svid = USB_TYPEC_DP_SID;
-	else
-		svid = 0;
-
-	if (port >= ARRAY_SIZE(altmode->ports) || !altmode->ports[port].altmode) {
-		dev_dbg(altmode->dev, "notification on undefined port %d\n", port);
-		return;
-	}
-
-	alt_port = &altmode->ports[port];
-	alt_port->orientation = pmic_glink_altmode_orientation(orientation);
-	alt_port->mux_ctrl = mux;
-	alt_port->svid = svid;
-	alt_port->mode = mode;
-	alt_port->hpd_state = hpd_state;
-	alt_port->hpd_irq = hpd_irq;
-	queue_work(system_freezable_wq, &alt_port->work);
-}
-
-#define SC8280XP_DPAM_MASK	0x3f
-#define SC8280XP_HPD_STATE_MASK BIT(6)
-#define SC8280XP_HPD_IRQ_MASK	BIT(7)
-
-static void pmic_glink_altmode_sc8280xp_notify(struct pmic_glink_altmode *altmode,
-					       u16 svid, const void *data, size_t len)
-{
-	struct pmic_glink_altmode_port *alt_port;
-	const struct usbc_sc8280x_tbt_data *tbt;
-	const struct usbc_sc8280x_dp_data *dp;
-	const struct usbc_notify *notify;
-	u8 orientation;
-	u8 port;
-
-	if (len != sizeof(*notify)) {
-		dev_warn(altmode->dev, "invalid length USBC_NOTIFY_IND: %zd\n",
-			 len);
-		return;
-	}
-
-	notify = data;
-
-	port = notify->port_idx;
-	orientation = notify->orientation;
-
-	if (port >= ARRAY_SIZE(altmode->ports) || !altmode->ports[port].altmode) {
-		dev_dbg(altmode->dev, "notification on undefined port %d\n", port);
-		return;
-	}
-
-	alt_port = &altmode->ports[port];
-	alt_port->orientation = pmic_glink_altmode_orientation(orientation);
-	alt_port->svid = svid;
-	alt_port->mux_ctrl = notify->mux_ctrl;
-
-	if (svid == USB_TYPEC_DP_SID) {
-		dp = &notify->extended_data.dp;
-
-		alt_port->mode = dp->pin_assignment - DPAM_HPD_A;
-		alt_port->hpd_state = dp->hpd_state;
-		alt_port->hpd_irq = dp->hpd_irq;
-	} else if (alt_port->mux_ctrl == MUX_CTRL_STATE_TUNNELING) {
-		/* Valid for both USB4 and TBT3 */
-		tbt = &notify->extended_data.tbt;
-
-		alt_port->tbt_data = *tbt;
-	}
-
-	queue_work(system_freezable_wq, &alt_port->work);
-}
-
-static void pmic_glink_altmode_callback(const void *data, size_t len, void *priv)
-{
-	struct pmic_glink_altmode *altmode = priv;
-	const struct pmic_glink_hdr *hdr = data;
-	u16 opcode;
-	u16 svid;
-
-	opcode = le32_to_cpu(hdr->opcode) & 0xff;
-	svid = le32_to_cpu(hdr->opcode) >> 16;
-
-	switch (opcode) {
-	case USBC_CMD_WRITE_REQ:
-		complete(&altmode->pan_ack);
-		break;
-	case USBC_NOTIFY_IND:
-		pmic_glink_altmode_sc8280xp_notify(altmode, svid, data, len);
-		break;
-	case USBC_SC8180X_NOTIFY_IND:
-		pmic_glink_altmode_sc8180xp_notify(altmode, data, len);
-		break;
-	}
-}
-
-static void pmic_glink_altmode_put_retimer(void *data)
-{
-	typec_retimer_put(data);
-}
-
-static void pmic_glink_altmode_put_mux(void *data)
-{
-	typec_mux_put(data);
-}
-
-static void pmic_glink_altmode_put_switch(void *data)
-{
-	typec_switch_put(data);
-}
-
-static void pmic_glink_altmode_disable_work(void *data)
-{
-	struct pmic_glink_altmode *altmode = data;
-	struct pmic_glink_altmode_port *alt_port;
-	unsigned int port;
-
-	disable_work_sync(&altmode->enable_work);
-
-	for (port = 0; port < ARRAY_SIZE(altmode->ports); port++) {
-		alt_port = &altmode->ports[port];
-		if (!alt_port->altmode)
-			continue;
-
-		disable_work_sync(&alt_port->work);
-	}
-}
-
-static void pmic_glink_altmode_enable_worker(struct work_struct *work)
-{
-	struct pmic_glink_altmode *altmode = work_to_altmode(work);
-	u32 val = 0;
-	int ret;
-
-	/* Set OS to installer for now to restrict USB4/TBT negotiation */
-	if (device_is_compatible(altmode->dev, "qcom,glymur-pmic-glink")) {
-		val = FIELD_PREP(PAN_EN_VERSION, 1) |
-		      FIELD_PREP(PAN_EN_OS_TYPE, PAN_EN_OS_INSTALLER);
-	}
-
-	ret = pmic_glink_altmode_request(altmode, ALTMODE_PAN_EN, val);
-	if (ret)
-		dev_err(altmode->dev, "failed to request altmode notifications: %d\n", ret);
-}
-
-static void pmic_glink_altmode_pdr_notify(void *priv, int state)
-{
-	struct pmic_glink_altmode *altmode = priv;
-
-	if (state == SERVREG_SERVICE_STATE_UP)
-		schedule_work(&altmode->enable_work);
-}
-
-static const struct of_device_id pmic_glink_altmode_of_quirks[] = {
-	{ .compatible = "qcom,sc8180x-pmic-glink", .data = (void *)PMIC_GLINK_OWNER_USBC },
-	{}
-};
-
-static int pmic_glink_altmode_probe(struct auxiliary_device *adev,
-				    const struct auxiliary_device_id *id)
-{
-	struct pmic_glink_altmode_port *alt_port;
-	struct pmic_glink_altmode *altmode;
-	const struct of_device_id *match;
-	struct fwnode_handle *fwnode;
-	struct device *dev = &adev->dev;
-	u32 port;
-	int ret;
-
-	altmode = devm_kzalloc_obj(dev, *altmode);
-	if (!altmode)
-		return -ENOMEM;
-
-	altmode->dev = dev;
-
-	match = of_match_device(pmic_glink_altmode_of_quirks, dev->parent);
-	if (match)
-		altmode->owner_id = (unsigned long)match->data;
-	else
-		altmode->owner_id = PMIC_GLINK_OWNER_USBC_PAN;
-
-	INIT_WORK(&altmode->enable_work, pmic_glink_altmode_enable_worker);
-	init_completion(&altmode->pan_ack);
-	mutex_init(&altmode->lock);
-
-	device_for_each_child_node(dev, fwnode) {
-		ret = fwnode_property_read_u32(fwnode, "reg", &port);
-		if (ret < 0) {
-			dev_err(dev, "missing reg property of %pfwP\n", fwnode);
-			fwnode_handle_put(fwnode);
-			return ret;
-		}
-
-		if (port >= ARRAY_SIZE(altmode->ports)) {
-			dev_warn(dev, "invalid connector number, ignoring\n");
-			continue;
-		}
-
-		if (altmode->ports[port].altmode) {
-			dev_err(dev, "multiple connector definition for port %u\n", port);
-			fwnode_handle_put(fwnode);
-			return -EINVAL;
-		}
-
-		alt_port = &altmode->ports[port];
-		alt_port->altmode = altmode;
-		alt_port->index = port;
-		INIT_WORK(&alt_port->work, pmic_glink_altmode_worker);
-
-		alt_port->bridge = devm_drm_dp_hpd_bridge_alloc(dev, to_of_node(fwnode));
-		if (IS_ERR(alt_port->bridge)) {
-			fwnode_handle_put(fwnode);
-			return PTR_ERR(alt_port->bridge);
-		}
-
-		alt_port->dp_alt.svid = USB_TYPEC_DP_SID;
-		alt_port->dp_alt.mode = USB_TYPEC_DP_MODE;
-		alt_port->dp_alt.active = 1;
-
-		alt_port->tbt_alt.svid = USB_TYPEC_TBT_SID;
-		alt_port->tbt_alt.mode = TYPEC_TBT_MODE;
-		alt_port->tbt_alt.active = 1;
-
-		alt_port->typec_mux = fwnode_typec_mux_get(fwnode);
-		if (IS_ERR(alt_port->typec_mux)) {
-			fwnode_handle_put(fwnode);
-			return dev_err_probe(dev, PTR_ERR(alt_port->typec_mux),
-					     "failed to acquire mode-switch for port: %d\n",
-					     port);
-		}
-
-		ret = devm_add_action_or_reset(dev, pmic_glink_altmode_put_mux,
-					       alt_port->typec_mux);
-		if (ret) {
-			fwnode_handle_put(fwnode);
-			return ret;
-		}
-
-		alt_port->typec_retimer = fwnode_typec_retimer_get(fwnode);
-		if (IS_ERR(alt_port->typec_retimer)) {
-			fwnode_handle_put(fwnode);
-			return dev_err_probe(dev, PTR_ERR(alt_port->typec_retimer),
-					     "failed to acquire retimer-switch for port: %d\n",
-					     port);
-		}
-
-		ret = devm_add_action_or_reset(dev, pmic_glink_altmode_put_retimer,
-					       alt_port->typec_retimer);
-		if (ret) {
-			fwnode_handle_put(fwnode);
-			return ret;
-		}
-
-		alt_port->typec_switch = fwnode_typec_switch_get(fwnode);
-		if (IS_ERR(alt_port->typec_switch)) {
-			fwnode_handle_put(fwnode);
-			return dev_err_probe(dev, PTR_ERR(alt_port->typec_switch),
-					     "failed to acquire orientation-switch for port: %d\n",
-					     port);
-		}
-
-		ret = devm_add_action_or_reset(dev, pmic_glink_altmode_put_switch,
-					       alt_port->typec_switch);
-		if (ret) {
-			fwnode_handle_put(fwnode);
-			return ret;
-		}
-	}
-
-	for (port = 0; port < ARRAY_SIZE(altmode->ports); port++) {
-		alt_port = &altmode->ports[port];
-		if (!alt_port->bridge)
-			continue;
-
-		ret = devm_drm_dp_hpd_bridge_add(dev, alt_port->bridge);
-		if (ret)
-			return ret;
-	}
-
-	altmode->client = devm_pmic_glink_client_alloc(dev,
-						       altmode->owner_id,
-						       pmic_glink_altmode_callback,
-						       pmic_glink_altmode_pdr_notify,
-						       altmode);
-	if (IS_ERR(altmode->client))
-		return PTR_ERR(altmode->client);
-
-	/*
-	 * Registered after the client, so that on unbind the workers are
-	 * disabled, and any in-flight instance is waited for, before the
-	 * client, the typec handles and the altmode context go away. The
-	 * client callbacks may still fire until the client is released, so
-	 * disable rather than cancel the works to keep them from being
-	 * requeued.
-	 */
-	ret = devm_add_action_or_reset(dev, pmic_glink_altmode_disable_work, altmode);
-	if (ret)
-		return ret;
-
-	pmic_glink_client_register(altmode->client);
-
-	return 0;
-}
-
-static const struct auxiliary_device_id pmic_glink_altmode_id_table[] = {
-	{ .name = "pmic_glink.altmode", },
-	{},
-};
-MODULE_DEVICE_TABLE(auxiliary, pmic_glink_altmode_id_table);
-
-static struct auxiliary_driver pmic_glink_altmode_driver = {
-	.name = "pmic_glink_altmode",
-	.probe = pmic_glink_altmode_probe,
-	.id_table = pmic_glink_altmode_id_table,
-};
-
-module_auxiliary_driver(pmic_glink_altmode_driver);
-
-MODULE_DESCRIPTION("Qualcomm PMIC GLINK Altmode driver");
-MODULE_LICENSE("GPL");
diff --git a/drivers/usb/typec/ucsi/Kconfig b/drivers/usb/typec/ucsi/Kconfig
index 7c42f59a07ca..5d399846d52d 100644
--- a/drivers/usb/typec/ucsi/Kconfig
+++ b/drivers/usb/typec/ucsi/Kconfig
@@ -62,6 +62,8 @@ config UCSI_STM32G0
 config UCSI_PMIC_GLINK
 	tristate "UCSI Qualcomm PMIC GLINK Interface Driver"
 	depends on QCOM_PMIC_GLINK
+	imply TYPEC_DP_ALTMODE
+	imply TYPEC_TBT_ALTMODE
 	help
 	  This driver enables UCSI support on platforms that expose UCSI
 	  interface as PMIC GLINK device.
diff --git a/drivers/usb/typec/ucsi/ucsi_glink.c b/drivers/usb/typec/ucsi/ucsi_glink.c
index 03a525f3792f..8ab5d5e89c64 100644
--- a/drivers/usb/typec/ucsi/ucsi_glink.c
+++ b/drivers/usb/typec/ucsi/ucsi_glink.c
@@ -4,15 +4,23 @@
  * Copyright (c) 2023, Linaro Ltd
  */
 #include <linux/auxiliary_bus.h>
+#include <linux/bitfield.h>
 #include <linux/module.h>
 #include <linux/mutex.h>
 #include <linux/of.h>
 #include <linux/of_device.h>
 #include <linux/property.h>
 #include <linux/soc/qcom/pdr.h>
-#include <linux/usb/typec_mux.h>
+#include <linux/usb/pd.h>
+#include <linux/usb/pd_vdo.h>
+#include <linux/usb/typec_altmode.h>
+#include <linux/usb/typec_dp.h>
+#include <linux/usb/typec_tbt.h>
 #include <linux/gpio/consumer.h>
 #include <linux/soc/qcom/pmic_glink.h>
+
+#include <drm/bridge/aux-bridge.h>
+
 #include "ucsi.h"
 
 #define PMIC_GLINK_MAX_PORTS		3
@@ -27,6 +35,22 @@
 #define UC_UCSI_WRITE_BUF_REQ           0x12
 #define UC_UCSI_USBC_NOTIFY_IND         0x13
 
+/*
+ * On sc8180x these requests use UCSI owner,
+ * on other platforms they use USBC_PAN.
+ */
+#define USBC_CMD_WRITE_REQ		0x15
+#define USBC_PAN_NOTIFY_IND		0x16
+
+#define ALTMODE_PAN_EN		0x10
+#define ALTMODE_PAN_ACK		0x11
+
+/* These fields are ignored on older FWs */
+#define PAN_EN_OS_TYPE		GENMASK(6, 3)
+ #define PAN_EN_OS_DEFAULT	1
+ #define PAN_EN_OS_INSTALLER	2
+#define PAN_EN_VERSION		GENMASK(2, 0)
+
 struct ucsi_read_buf_req_msg {
 	struct pmic_glink_hdr   hdr;
 };
@@ -61,23 +85,135 @@ struct __packed ucsi_notify_ind_msg {
 	u32                     reserved;
 };
 
+struct usbc_write_req_msg {
+	struct pmic_glink_hdr   hdr;
+	__le32			cmd;
+	__le32			arg;
+	u32                     reserved;
+};
+
+struct usbc_dp_data {
+	u8 pin_assignment : 6;
+	u8 hpd_state : 1;
+	u8 hpd_irq : 1;
+	u8 res[7];
+};
+
+/* Used for both TBT and USB4 notifications */
+struct usbc_tbt_data {
+	u8 usb_speed : 3;
+	u8 cable_type : 3;
+	/* This field is NOP on USB4, all cables support rounded rates by spec */
+	u8 rounded_cable : 1;
+	u8 power_limited : 1;
+	u8 res[7];
+};
+
+struct usbc_pan_notify_ind_msg {
+	struct pmic_glink_hdr	hdr;
+	u8			port_idx;
+	u8			orientation;
+	u8			mux_ctrl;
+	u8			res;
+	__le16			vid;
+	__le16			svid;
+	union {
+		struct usbc_dp_data dp;
+		struct usbc_tbt_data tbt;
+	} extended_data;
+	u32			reserved;
+};
+
+enum pmic_glink_ucsi_orientation {
+	USBC_ORIENTATION_NORMAL,
+	USBC_ORIENTATION_REVERSE,
+	USBC_ORIENTATION_NONE,
+};
+
+/* sc8180x uses the same values for its mux field */
+#define MUX_CTRL_STATE_NO_CONN		0
+#define MUX_CTRL_STATE_USB3_ONLY	1
+#define MUX_CTRL_STATE_DP4LN		2
+#define MUX_CTRL_STATE_USB3_DP		3
+#define MUX_CTRL_STATE_TUNNELING	4
+
+enum pmic_glink_altmode_pin_assignment {
+	DPAM_HPD_OUT,
+	DPAM_HPD_A,
+	DPAM_HPD_B,
+	DPAM_HPD_C,
+	DPAM_HPD_D,
+	DPAM_HPD_E,
+	DPAM_HPD_F,
+};
+
+#define SC8180X_PORT_MASK		GENMASK(7, 0)
+#define SC8180X_ORIENTATION_MASK	GENMASK(15, 8)
+#define SC8180X_MUX_MASK		GENMASK(23, 16)
+#define SC8180X_MODE_MASK		GENMASK(29, 24)
+#define SC8180X_HPD_STATE_MASK		BIT(30)
+#define SC8180X_HPD_IRQ_MASK		BIT(31)
+
+struct pmic_glink_ucsi_port {
+	spinlock_t lock;	/* protects the altmode state */
+
+	struct work_struct altmode_work;
+
+	struct pmic_glink_ucsi *ucsi;
+	struct gpio_desc *port_orientation;
+	struct auxiliary_device *bridge;
+
+	int idx;
+
+	enum typec_orientation orientation;
+
+	u8 mux_ctrl;
+	u8 mode;
+	u16 svid;
+	u8 hpd_state;
+	u8 hpd_irq;
+	bool ack_pending;
+	bool attention_pending;
+	bool attention_signalled;
+	u8 attention_seq;
+	bool cam_pending;
+	u16 cam_svid;
+	u8 partner_modes;
+	u32 cable_vdo;
+	bool usb4;
+	bool partner_pending;
+
+	struct usbc_tbt_data tbt_data;
+};
+
+#define PMIC_GLINK_UCSI_PARTNER_DP	BIT(0)
+#define PMIC_GLINK_UCSI_PARTNER_TBT	BIT(1)
+
 struct pmic_glink_ucsi {
 	struct device *dev;
 
-	struct gpio_desc *port_orientation[PMIC_GLINK_MAX_PORTS];
+	struct pmic_glink_ucsi_port ports[PMIC_GLINK_MAX_PORTS];
 
+	unsigned int altmode_id;
+	struct pmic_glink_client *altmode_client;
 	struct pmic_glink_client *client;
 
 	struct ucsi *ucsi;
 	struct completion read_ack;
 	struct completion write_ack;
+	struct completion pan_ack;
 	struct mutex lock;	/* protects concurrent access to PMIC Glink interface */
 
 	struct work_struct notify_work;
 	struct work_struct register_work;
+	struct mutex register_lock;	/* serializes altmode handling against (un)registration */
 	spinlock_t state_lock;
 	bool ucsi_registered;
 	bool pd_running;
+	bool emulated_ack_pending;
+	bool ppm_altmode_details;
+	bool ppm_cable_details;
+	bool tbt_port;
 
 	u8 read_buf[UCSI_BUF_V2_SIZE];
 };
@@ -194,37 +330,571 @@ static int pmic_glink_ucsi_async_control(struct ucsi *__ucsi, u64 command)
 	return ret;
 }
 
+static bool pmic_glink_ucsi_port_dp_active(struct pmic_glink_ucsi_port *port)
+{
+	return port->svid == USB_TYPEC_DP_SID &&
+		port->mux_ctrl != MUX_CTRL_STATE_NO_CONN &&
+		port->mode < DP_PIN_ASSIGN_MAX;
+}
+
+static bool pmic_glink_ucsi_port_tbt_active(struct pmic_glink_ucsi_port *port)
+{
+	return port->svid == USB_TYPEC_TBT_SID &&
+		port->mux_ctrl == MUX_CTRL_STATE_TUNNELING;
+}
+
+/* The PPM doesn't track the alternate modes, answer from the last USBC_PAN */
+static int pmic_glink_ucsi_get_current_cam(struct pmic_glink_ucsi *ucsi, u64 command,
+					   u32 *cci, void *data, size_t size)
+{
+	unsigned int con_num = UCSI_DEFAULT_GET_CONNECTOR_NUMBER(command);
+	struct pmic_glink_ucsi_port *port;
+	struct ucsi_connector *con;
+	unsigned long flags;
+	u16 svid = 0;
+	u8 cur = 0xff;
+	int i;
+
+	if (!con_num || con_num > PMIC_GLINK_MAX_PORTS ||
+	    con_num > ucsi->ucsi->cap.num_connectors || !ucsi->ucsi->connector)
+		return -EINVAL;
+
+	port = &ucsi->ports[con_num - 1];
+	con = &ucsi->ucsi->connector[con_num - 1];
+
+	spin_lock_irqsave(&port->lock, flags);
+	if (pmic_glink_ucsi_port_dp_active(port))
+		svid = USB_TYPEC_DP_SID;
+	else if (pmic_glink_ucsi_port_tbt_active(port))
+		svid = USB_TYPEC_TBT_SID;
+	spin_unlock_irqrestore(&port->lock, flags);
+
+	for (i = 0; svid && i < UCSI_MAX_ALTMODES && con->port_altmode[i]; i++) {
+		if (con->port_altmode[i]->svid == svid) {
+			cur = i;
+			break;
+		}
+	}
+
+	if (data && size)
+		memcpy(data, &cur, sizeof(cur));
+
+	*cci = UCSI_CCI_COMMAND_COMPLETE | UCSI_SET_CCI_LENGTH(sizeof(cur));
+	ucsi->emulated_ack_pending = true;
+
+	return 0;
+}
+
+static struct pmic_glink_ucsi_port *pmic_glink_ucsi_cmd_port(struct pmic_glink_ucsi *ucsi,
+							     unsigned int con_num)
+{
+	if (!con_num || con_num > PMIC_GLINK_MAX_PORTS ||
+	    con_num > ucsi->ucsi->cap.num_connectors || !ucsi->ucsi->connector)
+		return NULL;
+
+	return &ucsi->ports[con_num - 1];
+}
+
+/* The alternate mode details are emulated from the USBC_PAN notifications */
+static int pmic_glink_ucsi_get_capability(struct pmic_glink_ucsi *ucsi, u64 command,
+					  u32 *cci, void *data, size_t size,
+					  void *msg_out, size_t msg_out_size)
+{
+	struct ucsi_capability *cap = data;
+	int ret;
+
+	ret = ucsi_sync_control_common(ucsi->ucsi, command, cci, data, size,
+				       msg_out, msg_out_size);
+	if (ret || !cap || size < sizeof(*cap))
+		return ret;
+
+	ucsi->ppm_altmode_details = cap->features & UCSI_CAP_ALT_MODE_DETAILS;
+	ucsi->ppm_cable_details = cap->features & UCSI_CAP_CABLE_DETAILS;
+	cap->features |= UCSI_CAP_ALT_MODE_DETAILS | UCSI_CAP_GET_ATTENTION_VDO |
+			 UCSI_CAP_CABLE_DETAILS;
+
+	return 0;
+}
+
+static int pmic_glink_ucsi_get_connector_status(struct pmic_glink_ucsi *ucsi, u64 command,
+						u32 *cci, void *data, size_t size,
+						void *msg_out, size_t msg_out_size)
+{
+	struct pmic_glink_ucsi_port *port;
+	unsigned long flags;
+	u8 *status = data;
+	int ret;
+
+	ret = ucsi_sync_control_common(ucsi->ucsi, command, cci, data, size,
+				       msg_out, msg_out_size);
+	if (ret || !status || size < 2)
+		return ret;
+
+	port = pmic_glink_ucsi_cmd_port(ucsi, UCSI_DEFAULT_GET_CONNECTOR_NUMBER(command));
+	if (!port)
+		return 0;
+
+	spin_lock_irqsave(&port->lock, flags);
+	if (port->cam_pending) {
+		status[1] |= UCSI_CONSTAT_CAM_CHANGE >> 8;
+		port->cam_pending = false;
+	}
+	if (port->partner_pending) {
+		status[1] |= UCSI_CONSTAT_PARTNER_CHANGE >> 8;
+		port->partner_pending = false;
+	}
+	/* The USB4 Gen3 partner flag */
+	if (port->usb4 && size > 2)
+		status[2] |= BIT(7);
+	if (port->attention_pending) {
+		status[0] |= UCSI_CONSTAT_ATTENTION_CHANGE;
+		port->attention_signalled = true;
+	}
+	spin_unlock_irqrestore(&port->lock, flags);
+
+	return 0;
+}
+
+static u32 pmic_glink_ucsi_dp_status(u8 pin, bool hpd, bool irq)
+{
+	u32 status = DP_STATUS_ENABLED | DP_STATUS_CON_UFP_D;
+
+	if (pin == DP_PIN_ASSIGN_D)
+		status |= DP_STATUS_PREFER_MULTI_FUNC;
+	if (hpd)
+		status |= DP_STATUS_HPD_STATE;
+	if (hpd && irq)
+		status |= DP_STATUS_IRQ_HPD;
+
+	return status;
+}
+
+static int pmic_glink_ucsi_get_attention_vdo(struct pmic_glink_ucsi *ucsi, u64 command,
+					     u32 *cci, void *data, size_t size)
+{
+	unsigned int con_num = UCSI_DEFAULT_GET_CONNECTOR_NUMBER(command);
+	struct ucsi_attention_vdo att = { .alt_mode_index = 0xff };
+	struct pmic_glink_ucsi_port *port;
+	struct ucsi_connector *con;
+	bool dp_active, hpd, irq;
+	unsigned long flags;
+	u8 pin, seq;
+	int i;
+
+	port = pmic_glink_ucsi_cmd_port(ucsi, con_num);
+	if (!port)
+		return -EINVAL;
+
+	con = &ucsi->ucsi->connector[con_num - 1];
+
+	spin_lock_irqsave(&port->lock, flags);
+	dp_active = pmic_glink_ucsi_port_dp_active(port);
+	hpd = port->hpd_state;
+	irq = port->hpd_irq;
+	pin = port->mode;
+	seq = port->attention_seq++;
+	port->attention_pending = false;
+	port->attention_signalled = false;
+	spin_unlock_irqrestore(&port->lock, flags);
+
+	for (i = 0; dp_active && i < UCSI_MAX_ALTMODES && con->port_altmode[i]; i++) {
+		if (con->port_altmode[i]->svid != USB_TYPEC_DP_SID)
+			continue;
+
+		att.alt_mode_index = i;
+		att.flags = 1 | FIELD_PREP(GENMASK(7, 5), seq);
+		att.header = VDO(USB_TYPEC_DP_SID, 1, SVDM_VER_2_0, CMD_ATTENTION) |
+			     VDO_OPOS(USB_TYPEC_DP_MODE);
+		att.vdo = pmic_glink_ucsi_dp_status(pin, hpd, irq);
+		break;
+	}
+
+	if (data && size)
+		memcpy(data, &att, min(size, sizeof(att)));
+
+	*cci = UCSI_CCI_COMMAND_COMPLETE | UCSI_SET_CCI_LENGTH(sizeof(att));
+	ucsi->emulated_ack_pending = true;
+
+	return 0;
+}
+
+static int pmic_glink_ucsi_get_cam_cs(struct pmic_glink_ucsi *ucsi, u64 command,
+				      u32 *cci, void *data, size_t size)
+{
+	unsigned int con_num = UCSI_DEFAULT_GET_CONNECTOR_NUMBER(command);
+	struct pmic_glink_ucsi_port *port;
+	struct ucsi_cam_cs cs = {};
+	struct typec_altmode *alt;
+	struct ucsi_connector *con;
+	size_t len = offsetof(struct ucsi_cam_cs, vdo);
+	unsigned long flags;
+	bool dp_active, hpd;
+	u8 pin;
+
+	port = pmic_glink_ucsi_cmd_port(ucsi, con_num);
+	if (!port)
+		return -EINVAL;
+
+	con = &ucsi->ucsi->connector[con_num - 1];
+	cs.cur = FIELD_GET(UCSI_GET_CAM_CS_OFFSET_MASK, command);
+
+	spin_lock_irqsave(&port->lock, flags);
+	dp_active = pmic_glink_ucsi_port_dp_active(port);
+	hpd = port->hpd_state;
+	pin = port->mode;
+	spin_unlock_irqrestore(&port->lock, flags);
+
+	alt = cs.cur < UCSI_MAX_ALTMODES ? con->port_altmode[cs.cur] : NULL;
+	if (dp_active && alt && alt->svid == USB_TYPEC_DP_SID) {
+		cs.status = pmic_glink_ucsi_dp_status(pin, hpd, false);
+		cs.num_vdos = 1;
+		cs.vdo[0] = DP_CONF_UFP_U_AS_UFP_D | DP_CONF_SET_PIN_ASSIGN(BIT(pin));
+		len = offsetof(struct ucsi_cam_cs, vdo[1]);
+	}
+
+	if (data && size)
+		memcpy(data, &cs, min(size, len));
+
+	*cci = UCSI_CCI_COMMAND_COMPLETE | UCSI_SET_CCI_LENGTH(len);
+	ucsi->emulated_ack_pending = true;
+
+	return 0;
+}
+
+/*
+ * A connector change can be dropped while another one is processed, signal the
+ * changes still pending again.
+ */
+static int pmic_glink_ucsi_ack(struct pmic_glink_ucsi *ucsi, u64 command, u32 *cci)
+{
+	unsigned long flags;
+	bool raise;
+	int ret, i;
+
+	ret = ucsi_sync_control_common(ucsi->ucsi, command, cci, NULL, 0, NULL, 0);
+	if (ret || !(command & UCSI_ACK_CONNECTOR_CHANGE))
+		return ret;
+
+	for (i = 0; i < PMIC_GLINK_MAX_PORTS; i++) {
+		struct pmic_glink_ucsi_port *port = &ucsi->ports[i];
+
+		spin_lock_irqsave(&port->lock, flags);
+		raise = port->cam_pending || port->partner_pending ||
+			(port->attention_pending && !port->attention_signalled);
+		spin_unlock_irqrestore(&port->lock, flags);
+
+		if (raise && i < ucsi->ucsi->cap.num_connectors)
+			ucsi_connector_change(ucsi->ucsi, i + 1);
+	}
+
+	return 0;
+}
+
+/* PAN cable_type uses the Enter_USB encoding */
+static u32 pmic_glink_ucsi_tbt_cable_vdo(const struct usbc_tbt_data *tbt)
+{
+	u32 vdo = TBT_MODE | TBT_SET_CABLE_SPEED(tbt->usb_speed == 1 ? TBT_CABLE_10_AND_20GBPS :
+							     TBT_CABLE_USB3_PASSIVE);
+
+	if (tbt->cable_type != EUDO_CABLE_TYPE_PASSIVE)
+		vdo |= TBT_CABLE_ACTIVE_PASSIVE | TBT_SET_CABLE_ROUNDED(tbt->rounded_cable);
+	if (tbt->cable_type == EUDO_CABLE_TYPE_RE_TIMER)
+		vdo |= TBT_CABLE_RETIMER;
+	if (tbt->cable_type == EUDO_CABLE_TYPE_OPTICAL)
+		vdo |= TBT_CABLE_OPTICAL;
+
+	return vdo;
+}
+
+static int pmic_glink_ucsi_get_alternate_modes(struct pmic_glink_ucsi *ucsi, u64 command,
+					       u32 *cci, void *data, size_t size,
+					       void *msg_out, size_t msg_out_size)
+{
+	unsigned int recipient = UCSI_ALTMODE_RECIPIENT(command);
+	unsigned int con_num = UCSI_GET_ALTMODE_GET_CONNECTOR_NUMBER(command);
+	unsigned int offset = UCSI_ALTMODE_OFFSET(command);
+	struct ucsi_altmode modes[2] = {};
+	struct pmic_glink_ucsi_port *port;
+	unsigned long flags;
+	unsigned int num = 0;
+	size_t len = 0;
+	u8 partner_modes;
+
+	if ((recipient == UCSI_RECIPIENT_CON && ucsi->ppm_altmode_details) ||
+	    (recipient == UCSI_RECIPIENT_SOP_P && ucsi->ppm_cable_details))
+		return ucsi_sync_control_common(ucsi->ucsi, command, cci, data, size,
+						msg_out, msg_out_size);
+
+	if (!con_num || con_num > PMIC_GLINK_MAX_PORTS)
+		return -EINVAL;
+
+	port = &ucsi->ports[con_num - 1];
+
+	if (recipient == UCSI_RECIPIENT_CON) {
+		modes[num].svid = USB_TYPEC_DP_SID;
+		modes[num++].mid = DP_CAP_DFP_D;
+
+		if (ucsi->tbt_port) {
+			modes[num].svid = USB_TYPEC_TBT_SID;
+			modes[num++].mid = TBT_MODE | TBT_SET_ADAPTER(TBT_ADAPTER_TYPE_TBT2_LEGACY);
+		}
+	} else if (recipient == UCSI_RECIPIENT_SOP) {
+		spin_lock_irqsave(&port->lock, flags);
+		partner_modes = port->partner_modes;
+		spin_unlock_irqrestore(&port->lock, flags);
+
+		/* The firmware chooses the pin assignment out of these */
+		if (partner_modes & PMIC_GLINK_UCSI_PARTNER_DP) {
+			modes[num].svid = USB_TYPEC_DP_SID;
+			modes[num++].mid = DP_CAP_UFP_D | DP_CAP_RECEPTACLE |
+				FIELD_PREP(GENMASK(23, 16), BIT(DP_PIN_ASSIGN_C) |
+					   BIT(DP_PIN_ASSIGN_D) | BIT(DP_PIN_ASSIGN_E));
+		}
+
+		if (partner_modes & PMIC_GLINK_UCSI_PARTNER_TBT) {
+			modes[num].svid = USB_TYPEC_TBT_SID;
+			modes[num++].mid = TBT_MODE | TBT_SET_ADAPTER(TBT_ADAPTER_TYPE_TBT2_LEGACY);
+		}
+	} else if (recipient == UCSI_RECIPIENT_SOP_P) {
+		spin_lock_irqsave(&port->lock, flags);
+		if (port->cable_vdo) {
+			modes[num].svid = USB_TYPEC_TBT_SID;
+			modes[num++].mid = port->cable_vdo;
+		}
+		spin_unlock_irqrestore(&port->lock, flags);
+	}
+
+	if (offset < num) {
+		len = min(size, (num - offset) * sizeof(modes[0]));
+		len -= len % sizeof(modes[0]);
+		memcpy(data, &modes[offset], len);
+	}
+
+	*cci = UCSI_CCI_COMMAND_COMPLETE | UCSI_SET_CCI_LENGTH(len);
+	ucsi->emulated_ack_pending = true;
+
+	return 0;
+}
+
+/* The cable details are only known from the TBT / USB4 notifications */
+static int pmic_glink_ucsi_get_cable_property(struct pmic_glink_ucsi *ucsi, u64 command,
+					      u32 *cci, void *data, size_t size)
+{
+	struct ucsi_cable_property prop = {
+		.flags = FIELD_PREP(GENMASK(4, 3), UCSI_CABLE_PROPERTY_PLUG_TYPE_C),
+	};
+	unsigned int con_num = UCSI_DEFAULT_GET_CONNECTOR_NUMBER(command);
+	struct pmic_glink_ucsi_port *port;
+	unsigned long flags;
+	u32 cable_vdo;
+
+	if (!con_num || con_num > PMIC_GLINK_MAX_PORTS)
+		return -EINVAL;
+
+	port = &ucsi->ports[con_num - 1];
+
+	spin_lock_irqsave(&port->lock, flags);
+	cable_vdo = port->cable_vdo;
+	spin_unlock_irqrestore(&port->lock, flags);
+
+	if (cable_vdo) {
+		u16 gbps = TBT_CABLE_SPEED(cable_vdo) == TBT_CABLE_10_AND_20GBPS ? 20 : 10;
+
+		/* bits 1:0 exponent (3 == Gb/s), 15:2 mantissa */
+		prop.speed_supported = FIELD_PREP(GENMASK(15, 2), gbps) |
+				       FIELD_PREP(GENMASK(1, 0), 3);
+		prop.flags |= UCSI_CABLE_PROP_FLAG_MODE_SUPPORT;
+		if (cable_vdo & TBT_CABLE_ACTIVE_PASSIVE)
+			prop.flags |= UCSI_CABLE_PROP_FLAG_ACTIVE_CABLE;
+	}
+
+	if (data && size)
+		memcpy(data, &prop, min(size, sizeof(prop)));
+
+	*cci = UCSI_CCI_COMMAND_COMPLETE | UCSI_SET_CCI_LENGTH(sizeof(prop));
+	ucsi->emulated_ack_pending = true;
+
+	return 0;
+}
+
+static int pmic_glink_ucsi_sync_control(struct ucsi *__ucsi, u64 command, u32 *cci,
+					void *data, size_t size, void *msg_out,
+					size_t msg_out_size)
+{
+	struct pmic_glink_ucsi *ucsi = ucsi_get_drvdata(__ucsi);
+
+	if (UCSI_COMMAND(command) == UCSI_GET_CURRENT_CAM)
+		return pmic_glink_ucsi_get_current_cam(ucsi, command, cci, data, size);
+
+	if (UCSI_COMMAND(command) == UCSI_GET_ALTERNATE_MODES)
+		return pmic_glink_ucsi_get_alternate_modes(ucsi, command, cci, data, size,
+							   msg_out, msg_out_size);
+
+	if (UCSI_COMMAND(command) == UCSI_GET_CAPABILITY)
+		return pmic_glink_ucsi_get_capability(ucsi, command, cci, data, size,
+						      msg_out, msg_out_size);
+
+	if (UCSI_COMMAND(command) == UCSI_GET_CONNECTOR_STATUS)
+		return pmic_glink_ucsi_get_connector_status(ucsi, command, cci, data, size,
+							    msg_out, msg_out_size);
+
+	if (UCSI_COMMAND(command) == UCSI_GET_ATTENTION_VDO)
+		return pmic_glink_ucsi_get_attention_vdo(ucsi, command, cci, data, size);
+
+	if (UCSI_COMMAND(command) == UCSI_GET_CAM_CS)
+		return pmic_glink_ucsi_get_cam_cs(ucsi, command, cci, data, size);
+
+	if (UCSI_COMMAND(command) == UCSI_GET_CABLE_PROPERTY && !ucsi->ppm_cable_details)
+		return pmic_glink_ucsi_get_cable_property(ucsi, command, cci, data, size);
+
+	/* The PPM doesn't report the CAM changes itself */
+	if (UCSI_COMMAND(command) == UCSI_SET_NOTIFICATION_ENABLE && !ucsi->ppm_altmode_details)
+		command &= ~UCSI_ENABLE_NTFY_CAM_CHANGE;
+
+	/* The PPM has not seen the emulated command, don't pass its ACK on */
+	if (ucsi->emulated_ack_pending &&
+	    command == (UCSI_ACK_CC_CI | UCSI_ACK_COMMAND_COMPLETE)) {
+		ucsi->emulated_ack_pending = false;
+		if (cci)
+			*cci = UCSI_CCI_ACK_COMPLETE;
+		return 0;
+	}
+
+	if (UCSI_COMMAND(command) == UCSI_ACK_CC_CI)
+		return pmic_glink_ucsi_ack(ucsi, command, cci);
+
+	return ucsi_sync_control_common(__ucsi, command, cci, data, size,
+					msg_out, msg_out_size);
+}
+
 static void pmic_glink_ucsi_update_connector(struct ucsi_connector *con)
 {
-	struct pmic_glink_ucsi *ucsi = ucsi_get_drvdata(con->ucsi);
+	con->typec_cap.orientation_aware = true;
+}
 
-	if (con->num > PMIC_GLINK_MAX_PORTS ||
-	    !ucsi->port_orientation[con->num - 1])
+static int pmic_glink_altmode_request(struct pmic_glink_ucsi *ucsi, u32 cmd, u32 arg)
+{
+	struct usbc_write_req_msg req = {};
+	unsigned long left;
+	int ret;
+
+	/*
+	 * The USBC_CMD_WRITE_REQ ack doesn't identify the request, so wait for
+	 * one ack at a time.
+	 */
+	mutex_lock(&ucsi->lock);
+
+	req.hdr.owner = cpu_to_le32(ucsi->altmode_id);
+	req.hdr.type = cpu_to_le32(PMIC_GLINK_REQ_RESP);
+	req.hdr.opcode = cpu_to_le32(USBC_CMD_WRITE_REQ);
+	req.cmd = cpu_to_le32(cmd);
+	req.arg = cpu_to_le32(arg);
+
+	reinit_completion(&ucsi->pan_ack);
+	ret = pmic_glink_send(ucsi->altmode_client, &req, sizeof(req));
+	if (ret) {
+		dev_err(ucsi->dev, "failed to send altmode request: %#x (%d)\n", cmd, ret);
+		goto out_unlock;
+	}
+
+	left = wait_for_completion_timeout(&ucsi->pan_ack, 5 * HZ);
+	if (!left) {
+		dev_err(ucsi->dev, "timeout waiting for altmode request ack for: %#x\n", cmd);
+		ret = -ETIMEDOUT;
+	}
+
+out_unlock:
+	mutex_unlock(&ucsi->lock);
+	return ret;
+}
+
+static void pmic_glink_ucsi_set_orientation(struct ucsi_connector *con,
+					    struct pmic_glink_ucsi_port *port,
+					    bool connected)
+{
+	enum typec_orientation orientation;
+	unsigned long flags;
+
+	if (!connected) {
+		typec_set_orientation(con->port, TYPEC_ORIENTATION_NONE);
 		return;
+	}
 
-	con->typec_cap.orientation_aware = true;
+	spin_lock_irqsave(&port->lock, flags);
+	orientation = port->orientation;
+	spin_unlock_irqrestore(&port->lock, flags);
+
+	if (port->port_orientation) {
+		int val = gpiod_get_value(port->port_orientation);
+
+		if (val >= 0)
+			orientation = val ?
+				TYPEC_ORIENTATION_REVERSE :
+				TYPEC_ORIENTATION_NORMAL;
+	}
+
+	typec_set_orientation(con->port, orientation);
+}
+
+static void pmic_glink_ucsi_forget_partner(struct pmic_glink_ucsi_port *port)
+{
+	unsigned long flags;
+
+	spin_lock_irqsave(&port->lock, flags);
+	port->partner_modes = 0;
+	port->cam_svid = 0;
+	port->cable_vdo = 0;
+	port->usb4 = false;
+	port->partner_pending = false;
+	port->cam_pending = false;
+	port->attention_pending = false;
+	port->attention_signalled = false;
+	spin_unlock_irqrestore(&port->lock, flags);
 }
 
 static void pmic_glink_ucsi_connector_status(struct ucsi_connector *con)
 {
 	struct pmic_glink_ucsi *ucsi = ucsi_get_drvdata(con->ucsi);
-	int orientation;
+	struct pmic_glink_ucsi_port *port;
+
+	if (con->num > PMIC_GLINK_MAX_PORTS) {
+		if (!UCSI_CONSTAT(con, CONNECTED))
+			typec_set_orientation(con->port, TYPEC_ORIENTATION_NONE);
+		return;
+	}
+
+	port = &ucsi->ports[con->num - 1];
 
 	if (!UCSI_CONSTAT(con, CONNECTED)) {
 		typec_set_orientation(con->port, TYPEC_ORIENTATION_NONE);
+		pmic_glink_ucsi_forget_partner(port);
 		return;
 	}
 
-	if (con->num > PMIC_GLINK_MAX_PORTS ||
-	    !ucsi->port_orientation[con->num - 1])
-		return;
+	pmic_glink_ucsi_set_orientation(con, port, true);
+}
+
+/*
+ * The firmware reports the current state as soon as the notifications are
+ * enabled, possibly before the connectors are there to handle it.
+ */
+static void pmic_glink_ucsi_registered(struct ucsi *ucsi)
+{
+	struct pmic_glink_ucsi *glink = ucsi_get_drvdata(ucsi);
+	struct pmic_glink_ucsi_port *port;
+	unsigned long flags;
+	bool connected;
+	int i;
 
-	orientation = gpiod_get_value(ucsi->port_orientation[con->num - 1]);
-	if (orientation >= 0) {
-		typec_set_orientation(con->port,
-				      orientation ?
-				      TYPEC_ORIENTATION_REVERSE :
-				      TYPEC_ORIENTATION_NORMAL);
+	for (i = 0; i < PMIC_GLINK_MAX_PORTS; i++) {
+		port = &glink->ports[i];
+
+		spin_lock_irqsave(&port->lock, flags);
+		connected = port->mux_ctrl != MUX_CTRL_STATE_NO_CONN;
+		spin_unlock_irqrestore(&port->lock, flags);
+
+		if (connected)
+			queue_work(system_freezable_wq, &port->altmode_work);
 	}
 }
 
@@ -233,10 +903,11 @@ static const struct ucsi_operations pmic_glink_ucsi_ops = {
 	.read_cci = pmic_glink_ucsi_read_cci,
 	.poll_cci = pmic_glink_ucsi_read_cci,
 	.read_message_in = pmic_glink_ucsi_read_message_in,
-	.sync_control = ucsi_sync_control_common,
+	.sync_control = pmic_glink_ucsi_sync_control,
 	.async_control = pmic_glink_ucsi_async_control,
 	.update_connector = pmic_glink_ucsi_update_connector,
 	.connector_status = pmic_glink_ucsi_connector_status,
+	.ucsi_registered = pmic_glink_ucsi_registered,
 };
 
 static void pmic_glink_ucsi_read_ack(struct pmic_glink_ucsi *ucsi, const void *data, size_t len)
@@ -316,6 +987,211 @@ static void pmic_glink_ucsi_notify_ind(struct pmic_glink_ucsi *ucsi, const void
 	ucsi_notify_common(ucsi->ucsi, le32_to_cpu(msg->notification));
 }
 
+static enum typec_orientation pmic_glink_altmode_orientation(unsigned int orientation)
+{
+	if (orientation == USBC_ORIENTATION_NORMAL)
+		return TYPEC_ORIENTATION_NORMAL;
+	else if (orientation == USBC_ORIENTATION_REVERSE)
+		return TYPEC_ORIENTATION_REVERSE;
+
+	WARN_ON(orientation != USBC_ORIENTATION_NONE);
+	return TYPEC_ORIENTATION_NONE;
+}
+
+static void pmic_glink_ucsi_notify_ind_sc8180x(struct pmic_glink_ucsi *ucsi,
+					       const void *data, size_t len)
+{
+	const struct ucsi_notify_ind_msg *msg;
+	struct pmic_glink_ucsi_port *port;
+	unsigned long flags;
+	u32 notification;
+	unsigned int idx;
+	unsigned int orientation;
+
+	if (len != sizeof(*msg)) {
+		dev_err_ratelimited(ucsi->dev, "Unexpected altmode notify struct size %zd\n", len);
+		return;
+	}
+
+	msg = data;
+
+	notification = le32_to_cpu(msg->notification);
+
+	idx = FIELD_GET(SC8180X_PORT_MASK, notification);
+	if (idx == 0x80) {
+		schedule_work(&ucsi->notify_work);
+		return;
+	}
+
+	if (idx >= ARRAY_SIZE(ucsi->ports)) {
+		dev_err_ratelimited(ucsi->dev, "notification port index out of range (%d)\n", idx);
+		return;
+	}
+
+	port = &ucsi->ports[idx];
+
+	spin_lock_irqsave(&port->lock, flags);
+
+	orientation = FIELD_GET(SC8180X_ORIENTATION_MASK, notification);
+	port->orientation = pmic_glink_altmode_orientation(orientation);
+	port->mux_ctrl = FIELD_GET(SC8180X_MUX_MASK, notification);
+	port->mode = FIELD_GET(SC8180X_MODE_MASK, notification) - DPAM_HPD_A;
+	port->hpd_state = FIELD_GET(SC8180X_HPD_STATE_MASK, notification);
+	port->hpd_irq = FIELD_GET(SC8180X_HPD_IRQ_MASK, notification);
+
+	if (port->mux_ctrl == MUX_CTRL_STATE_DP4LN ||
+	    port->mux_ctrl == MUX_CTRL_STATE_USB3_DP)
+		port->svid = USB_TYPEC_DP_SID;
+	else
+		port->svid = USB_SID_PD;
+
+	port->ack_pending = true;
+
+	spin_unlock_irqrestore(&port->lock, flags);
+
+	queue_work(system_freezable_wq, &port->altmode_work);
+}
+
+/* used everywhere except sc8180x */
+static void pmic_glink_ucsi_altmode_notify_ind(struct pmic_glink_ucsi *ucsi, u16 svid,
+					       const void *data, size_t len)
+{
+	const struct usbc_pan_notify_ind_msg *msg;
+	const struct usbc_dp_data *dp;
+	struct pmic_glink_ucsi_port *port;
+	unsigned long flags;
+	unsigned int idx;
+
+	if (len != sizeof(*msg)) {
+		dev_err_ratelimited(ucsi->dev, "Unexpected altmode notify struct size %zd\n", len);
+		return;
+	}
+
+	msg = data;
+
+	idx = msg->port_idx;
+	if (idx >= ARRAY_SIZE(ucsi->ports)) {
+		dev_err_ratelimited(ucsi->dev, "notification port index out of range (%d)\n", idx);
+		return;
+	}
+
+	port = &ucsi->ports[idx];
+
+	spin_lock_irqsave(&port->lock, flags);
+
+	port->orientation = pmic_glink_altmode_orientation(msg->orientation);
+	port->mux_ctrl = msg->mux_ctrl;
+	port->svid = svid;
+
+	if (svid == USB_TYPEC_DP_SID) {
+		dp = &msg->extended_data.dp;
+
+		port->mode = dp->pin_assignment - DPAM_HPD_A;
+		port->hpd_state = dp->hpd_state;
+		port->hpd_irq = dp->hpd_irq;
+	} else {
+		port->hpd_state = 0;
+		port->hpd_irq = 0;
+		port->tbt_data = msg->extended_data.tbt;
+	}
+
+	port->ack_pending = true;
+
+	spin_unlock_irqrestore(&port->lock, flags);
+
+	queue_work(system_freezable_wq, &port->altmode_work);
+}
+
+static void pmic_glink_ucsi_handle_altmode(struct pmic_glink_ucsi_port *port)
+{
+	struct pmic_glink_ucsi *ucsi = port->ucsi;
+	struct ucsi_connector *con;
+	bool ack, dp_active, tbt_active, usb4;
+	bool change = false;
+	unsigned long flags;
+	int idx = port->idx;
+	u32 cable_vdo = 0;
+	u8 mux_ctrl;
+	u16 svid;
+
+	spin_lock_irqsave(&port->lock, flags);
+	ack = port->ack_pending;
+	port->ack_pending = false;
+	dp_active = pmic_glink_ucsi_port_dp_active(port);
+	tbt_active = pmic_glink_ucsi_port_tbt_active(port);
+	mux_ctrl = port->mux_ctrl;
+	if (mux_ctrl == MUX_CTRL_STATE_TUNNELING)
+		cable_vdo = pmic_glink_ucsi_tbt_cable_vdo(&port->tbt_data);
+	usb4 = mux_ctrl == MUX_CTRL_STATE_TUNNELING && !tbt_active;
+	spin_unlock_irqrestore(&port->lock, flags);
+
+	mutex_lock(&ucsi->register_lock);
+
+	if (!ucsi->ucsi_registered || !ucsi->ucsi->connector ||
+	    idx >= ucsi->ucsi->cap.num_connectors)
+		goto out;
+
+	con = &ucsi->ucsi->connector[idx];
+
+	mutex_lock(&con->lock);
+
+	if (!con->port) {
+		mutex_unlock(&con->lock);
+		goto out;
+	}
+
+	pmic_glink_ucsi_set_orientation(con, port,
+					mux_ctrl != MUX_CTRL_STATE_NO_CONN);
+
+	mutex_unlock(&con->lock);
+
+	if (dp_active)
+		svid = USB_TYPEC_DP_SID;
+	else if (tbt_active)
+		svid = USB_TYPEC_TBT_SID;
+	else
+		svid = 0;
+
+	spin_lock_irqsave(&port->lock, flags);
+	if (dp_active)
+		port->partner_modes |= PMIC_GLINK_UCSI_PARTNER_DP;
+	if (tbt_active)
+		port->partner_modes |= PMIC_GLINK_UCSI_PARTNER_TBT;
+	if (port->cam_svid != svid || port->cable_vdo != cable_vdo) {
+		port->cam_svid = svid;
+		port->cable_vdo = cable_vdo;
+		port->cam_pending = true;
+		change = true;
+	}
+	if (port->usb4 != usb4) {
+		port->usb4 = usb4;
+		port->partner_pending = true;
+		change = true;
+	}
+	if (dp_active) {
+		port->attention_pending = true;
+		change = true;
+	}
+	spin_unlock_irqrestore(&port->lock, flags);
+
+	if (change)
+		ucsi_connector_change(ucsi->ucsi, idx + 1);
+
+out:
+	mutex_unlock(&ucsi->register_lock);
+
+	if (ack)
+		pmic_glink_altmode_request(ucsi, ALTMODE_PAN_ACK, idx);
+}
+
+static void pmic_glink_ucsi_altmode_work(struct work_struct *work)
+{
+	struct pmic_glink_ucsi_port *port =
+		container_of(work, struct pmic_glink_ucsi_port, altmode_work);
+
+	pmic_glink_ucsi_handle_altmode(port);
+}
+
 static void pmic_glink_ucsi_notify(struct work_struct *work)
 {
 	struct pmic_glink_ucsi *ucsi = container_of(work, struct pmic_glink_ucsi, notify_work);
@@ -331,6 +1207,14 @@ static void pmic_glink_ucsi_notify(struct work_struct *work)
 	ucsi_notify_common(ucsi->ucsi, cci);
 }
 
+static void pmic_glink_ucsi_forget_altmodes(struct pmic_glink_ucsi *ucsi)
+{
+	int i;
+
+	for (i = 0; i < PMIC_GLINK_MAX_PORTS; i++)
+		pmic_glink_ucsi_forget_partner(&ucsi->ports[i]);
+}
+
 static void pmic_glink_ucsi_register(struct work_struct *work)
 {
 	struct pmic_glink_ucsi *ucsi = container_of(work, struct pmic_glink_ucsi, register_work);
@@ -341,13 +1225,31 @@ static void pmic_glink_ucsi_register(struct work_struct *work)
 	pd_running = ucsi->pd_running;
 	spin_unlock_irqrestore(&ucsi->state_lock, flags);
 
+	mutex_lock(&ucsi->register_lock);
+
 	if (!ucsi->ucsi_registered && pd_running) {
+		u32 val = 0;
+		int ret;
+
+		/* Set OS to installer for now to restrict USB4/TBT negotiation */
+		if (device_is_compatible(ucsi->dev, "qcom,glymur-pmic-glink")) {
+			val = FIELD_PREP(PAN_EN_VERSION, 1) |
+			      FIELD_PREP(PAN_EN_OS_TYPE, PAN_EN_OS_INSTALLER);
+		}
+
+		ret = pmic_glink_altmode_request(ucsi, ALTMODE_PAN_EN, val);
+		if (ret)
+			dev_err(ucsi->dev, "failed to request altmode notification: %d\n", ret);
+
 		ucsi_register(ucsi->ucsi);
 		ucsi->ucsi_registered = true;
 	} else if (ucsi->ucsi_registered && !pd_running) {
 		ucsi_unregister(ucsi->ucsi);
 		ucsi->ucsi_registered = false;
+		pmic_glink_ucsi_forget_altmodes(ucsi);
 	}
+
+	mutex_unlock(&ucsi->register_lock);
 }
 
 static void pmic_glink_ucsi_callback_sc8180x(const void *data, size_t len, void *priv)
@@ -363,7 +1265,10 @@ static void pmic_glink_ucsi_callback_sc8180x(const void *data, size_t len, void
 		pmic_glink_ucsi_write_ack(ucsi, data, len);
 		break;
 	case UC_UCSI_USBC_NOTIFY_IND:
-		schedule_work(&ucsi->notify_work);
+		pmic_glink_ucsi_notify_ind_sc8180x(ucsi, data, len);
+		break;
+	case USBC_CMD_WRITE_REQ:
+		complete(&ucsi->pan_ack);
 		break;
 	}
 }
@@ -386,6 +1291,26 @@ static void pmic_glink_ucsi_callback(const void *data, size_t len, void *priv)
 	}
 }
 
+static void pmic_glink_ucsi_altmode_callback(const void *data, size_t len, void *priv)
+{
+	struct pmic_glink_ucsi *ucsi = priv;
+	const struct pmic_glink_hdr *hdr = data;
+	u16 opcode;
+	u16 svid;
+
+	opcode = le32_to_cpu(hdr->opcode) & 0xff;
+	svid = le32_to_cpu(hdr->opcode) >> 16;
+
+	switch (opcode) {
+	case USBC_CMD_WRITE_REQ:
+		complete(&ucsi->pan_ack);
+		break;
+	case USBC_PAN_NOTIFY_IND:
+		pmic_glink_ucsi_altmode_notify_ind(ucsi, svid, data, len);
+		break;
+	}
+}
+
 static void pmic_glink_ucsi_pdr_notify(void *priv, int state)
 {
 	struct pmic_glink_ucsi *ucsi = priv;
@@ -397,13 +1322,21 @@ static void pmic_glink_ucsi_pdr_notify(void *priv, int state)
 	schedule_work(&ucsi->register_work);
 }
 
+static void pmic_glink_ucsi_altmode_pdr_notify(void *priv, int state)
+{
+	/* do nothing */
+}
+
 static void pmic_glink_ucsi_destroy(void *data)
 {
 	struct pmic_glink_ucsi *ucsi = data;
+	int i;
 
 	/* Drain the work items before ucsi_destroy() frees the ucsi instance */
 	cancel_work_sync(&ucsi->notify_work);
 	cancel_work_sync(&ucsi->register_work);
+	for (i = 0; i < PMIC_GLINK_MAX_PORTS; i++)
+		cancel_work_sync(&ucsi->ports[i].altmode_work);
 
 	/* Protect to make sure we're not in a middle of a transaction from a glink callback */
 	mutex_lock(&ucsi->lock);
@@ -411,14 +1344,16 @@ static void pmic_glink_ucsi_destroy(void *data)
 	mutex_unlock(&ucsi->lock);
 }
 
-static unsigned long quirk_sc8180x = UCSI_NO_PARTNER_PDOS;
-static unsigned long quirk_sc8280xp = UCSI_NO_PARTNER_PDOS | UCSI_DELAY_DEVICE_PDOS;
-static unsigned long quirk_sm8450 = UCSI_DELAY_DEVICE_PDOS;
+static unsigned long quirk_glymur = UCSI_DELAY_DEVICE_PDOS;
+static unsigned long quirk_sc8180x = UCSI_NO_PARTNER_PDOS | UCSI_ALTMODE_STATUS;
+static unsigned long quirk_sc8280xp = UCSI_NO_PARTNER_PDOS | UCSI_DELAY_DEVICE_PDOS |
+				      UCSI_ALTMODE_STATUS | UCSI_USB4_PARTNER_FLAGS;
+static unsigned long quirk_sm8450 = UCSI_DELAY_DEVICE_PDOS | UCSI_ALTMODE_STATUS;
 static unsigned long quirk_x1e80100 = UCSI_DELAY_DEVICE_PDOS | UCSI_USB4_IMPLIES_USB |
-				      UCSI_USB4_PARTNER_FLAGS;
+				      UCSI_USB4_PARTNER_FLAGS | UCSI_ALTMODE_STATUS;
 
 static const struct of_device_id pmic_glink_ucsi_of_quirks[] = {
-	{ .compatible = "qcom,glymur-pmic-glink", .data = &quirk_sm8450, },
+	{ .compatible = "qcom,glymur-pmic-glink", .data = &quirk_glymur, },
 	{ .compatible = "qcom,kaanapali-pmic-glink", .data = &quirk_sm8450, },
 	{ .compatible = "qcom,qcm6490-pmic-glink", .data = &quirk_sc8280xp, },
 	{ .compatible = "qcom,sc8180x-pmic-glink", .data = &quirk_sc8180x, },
@@ -437,7 +1372,7 @@ static int pmic_glink_ucsi_probe(struct auxiliary_device *adev,
 	struct device *dev = &adev->dev;
 	const struct of_device_id *match;
 	bool sc8180x_glink;
-	int ret;
+	int i, ret;
 
 	ucsi = devm_kzalloc_obj(dev, *ucsi);
 	if (!ucsi)
@@ -451,7 +1386,17 @@ static int pmic_glink_ucsi_probe(struct auxiliary_device *adev,
 	init_completion(&ucsi->read_ack);
 	init_completion(&ucsi->write_ack);
 	spin_lock_init(&ucsi->state_lock);
+	init_completion(&ucsi->pan_ack);
 	mutex_init(&ucsi->lock);
+	mutex_init(&ucsi->register_lock);
+
+	for (i = 0; i < PMIC_GLINK_MAX_PORTS; i++) {
+		ucsi->ports[i].idx = i;
+		ucsi->ports[i].ucsi = ucsi;
+		spin_lock_init(&ucsi->ports[i].lock);
+		INIT_WORK(&ucsi->ports[i].altmode_work,
+			  pmic_glink_ucsi_altmode_work);
+	}
 
 	ucsi->ucsi = ucsi_create(dev, &pmic_glink_ucsi_ops);
 	if (IS_ERR(ucsi->ucsi))
@@ -483,6 +1428,11 @@ static int pmic_glink_ucsi_probe(struct auxiliary_device *adev,
 			continue;
 		}
 
+		ucsi->ports[port].bridge = devm_drm_dp_hpd_bridge_alloc(ucsi->dev,
+									to_of_node(fwnode));
+		if (IS_ERR(ucsi->ports[port].bridge))
+			return PTR_ERR(ucsi->ports[port].bridge);
+
 		desc = devm_gpiod_get_index_optional(&adev->dev, "orientation", port, GPIOD_IN);
 
 		/* If GPIO isn't found, continue */
@@ -493,11 +1443,22 @@ static int pmic_glink_ucsi_probe(struct auxiliary_device *adev,
 			return dev_err_probe(dev, PTR_ERR(desc),
 					     "unable to acquire orientation gpio\n");
 
-		ucsi->port_orientation[port] = desc;
+		ucsi->ports[port].port_orientation = desc;
+	}
+
+	for (i = 0; i < PMIC_GLINK_MAX_PORTS; i++) {
+		if (!ucsi->ports[i].bridge)
+			continue;
+
+		ret = devm_drm_dp_hpd_bridge_add(dev, ucsi->ports[i].bridge);
+		if (ret)
+			return ret;
 	}
 
 	sc8180x_glink = of_device_is_compatible(dev->parent->of_node,
 						"qcom,sc8180x-pmic-glink");
+	ucsi->tbt_port = of_device_is_compatible(dev->parent->of_node,
+						 "qcom,sc8280xp-pmic-glink");
 
 	ucsi->client = devm_pmic_glink_client_alloc(dev, PMIC_GLINK_OWNER_USBC,
 						    sc8180x_glink ?
@@ -508,6 +1469,24 @@ static int pmic_glink_ucsi_probe(struct auxiliary_device *adev,
 	if (IS_ERR(ucsi->client))
 		return PTR_ERR(ucsi->client);
 
+	ucsi->altmode_id = PMIC_GLINK_OWNER_USBC;
+
+	if (sc8180x_glink) {
+		ucsi->altmode_client = ucsi->client;
+	} else {
+		ucsi->altmode_id = PMIC_GLINK_OWNER_USBC_PAN;
+
+		ucsi->altmode_client =
+			devm_pmic_glink_client_alloc(dev, ucsi->altmode_id,
+						     pmic_glink_ucsi_altmode_callback,
+						     pmic_glink_ucsi_altmode_pdr_notify,
+						     ucsi);
+		if (IS_ERR(ucsi->altmode_client))
+			return PTR_ERR(ucsi->altmode_client);
+
+		pmic_glink_client_register(ucsi->altmode_client);
+	}
+
 	pmic_glink_client_register(ucsi->client);
 
 	return 0;
@@ -516,10 +1495,13 @@ static int pmic_glink_ucsi_probe(struct auxiliary_device *adev,
 static void pmic_glink_ucsi_remove(struct auxiliary_device *adev)
 {
 	struct pmic_glink_ucsi *ucsi = dev_get_drvdata(&adev->dev);
+	int i;
 
 	/* Callbacks can queue work until devres releases the client */
 	disable_work_sync(&ucsi->notify_work);
 	disable_work_sync(&ucsi->register_work);
+	for (i = 0; i < PMIC_GLINK_MAX_PORTS; i++)
+		disable_work_sync(&ucsi->ports[i].altmode_work);
 
 	/* register_work may have unregistered the instance already */
 	if (ucsi->ucsi_registered) {

-- 
2.47.3

