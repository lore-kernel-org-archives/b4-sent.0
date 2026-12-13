From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:32 +0530
Subject: [PATCH 09/11] usb: typec: tcpm: Support BC1.2 charger detection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-mt6375-v1-9-ec9d2d66f980@yahoo.com>
References: <20261213-aries-mt6375-v1-0-ec9d2d66f980@yahoo.com>
In-Reply-To: <20261213-aries-mt6375-v1-0-ec9d2d66f980@yahoo.com>
To: Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Chunfeng Yun <chunfeng.yun@mediatek.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, Lee Jones <lee@kernel.org>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Badhri Jagan Sridharan <badhri@google.com>, 
 Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-usb@vger.kernel.org, 
 mfd@lists.linux.dev, linux-iio@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150863; l=8960;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=z48uxS+Qu0KaNwUsQd2MBwSDhDTZAOqx3u52jbhBZ1c=;
 b=7QHetuEpzL0XhbL2sbcWFGBeaMWi24Tqib7kZqU+Tb1H1PowTA692dRSZVjKbjRyGqkCH6sPs
 OWcLBH2sjlQDk+KOCD8gmJayg10F4L46HoiA9gLeSlcTkcg4Hl4QjHm
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a Type-C source only advertises the default USB current, BC1.2 can
tell a dedicated or charging downstream port, which allow 1.5 A, from a
standard one. Some port controllers have a BC1.2 detector, which has to
own the USB2 data lines during the detection.

Add optional start_bc12 and stop_bc12 port controller operations. When
the port attaches as a sink and device with default Rp, TCPM starts the
detection and keeps the USB data role off until it has a result, then
reports the port type and current limit in its power supply, and
connects the USB device role, unless the port is a dedicated charger.
The detection is stopped when the port detaches, when PD takes over, or
when the port is unregistered.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/usb/typec/tcpm/tcpm.c | 104 ++++++++++++++++++++++++++++++++++++++++--
 include/linux/usb/tcpm.h      |  10 ++++
 2 files changed, 111 insertions(+), 3 deletions(-)

diff --git a/drivers/usb/typec/tcpm/tcpm.c b/drivers/usb/typec/tcpm/tcpm.c
index b95946d42162..8802d8f25008 100644
--- a/drivers/usb/typec/tcpm/tcpm.c
+++ b/drivers/usb/typec/tcpm/tcpm.c
@@ -516,6 +516,8 @@ struct tcpm_port {
 	bool vbus_never_low;
 	bool vbus_source;
 	bool vbus_charge;
+	bool bc12_running;
+	enum power_supply_usb_type bc12_type;
 
 	bool op_vsafe5v;
 
@@ -536,6 +538,7 @@ struct tcpm_port {
 	u32 pd_events;
 
 	struct kthread_work event_work;
+	struct kthread_delayed_work bc12_work;
 	struct hrtimer state_machine_timer;
 	struct kthread_work state_machine;
 	struct hrtimer vdm_state_machine_timer;
@@ -1285,6 +1288,11 @@ static u32 tcpm_get_current_limit(struct tcpm_port *port)
 		limit = 3000;
 		break;
 	case TYPEC_CC_RP_DEF:
+		if (port->bc12_type == POWER_SUPPLY_USB_TYPE_DCP ||
+		    port->bc12_type == POWER_SUPPLY_USB_TYPE_CDP)
+			return 1500;
+		if (port->bc12_type != POWER_SUPPLY_USB_TYPE_UNKNOWN)
+			return 500;
 		if (port->tcpc->get_current_limit)
 			limit = port->tcpc->get_current_limit(port->tcpc);
 		else
@@ -1357,6 +1365,10 @@ static int tcpm_set_roles(struct tcpm_port *port, bool attached, int state,
 		}
 	}
 
+	if (role == TYPEC_SINK && usb_role == USB_ROLE_DEVICE &&
+	    (port->bc12_running || port->bc12_type == POWER_SUPPLY_USB_TYPE_DCP))
+		usb_role = USB_ROLE_NONE;
+
 	ret = tcpm_mux_set(port, state, usb_role, orientation);
 	if (ret < 0)
 		return ret;
@@ -5185,8 +5197,68 @@ static void tcpm_partner_source_caps_reset(struct tcpm_port *port)
 	port->spr_avs_data.active = false;
 }
 
+static int tcpm_stop_bc12(struct tcpm_port *port)
+{
+	if (!port->bc12_running)
+		return 0;
+
+	port->bc12_running = false;
+
+	return port->tcpc->stop_bc12(port->tcpc);
+}
+
+static void tcpm_finish_bc12(struct tcpm_port *port, bool use_result)
+{
+	int type, ret;
+	u32 ma;
+
+	if (!port->bc12_running &&
+	    (use_result || port->bc12_type != POWER_SUPPLY_USB_TYPE_DCP))
+		return;
+
+	type = tcpm_stop_bc12(port);
+	if (!port->attached || !port->vbus_present ||
+	    port->pwr_role != TYPEC_SINK || port->data_role != TYPEC_DEVICE ||
+	    tcpm_port_is_disconnected(port))
+		return;
+
+	if (use_result && !port->pd_capable) {
+		port->bc12_type = type > 0 ? type : POWER_SUPPLY_USB_TYPE_C;
+		port->usb_type = port->bc12_type;
+		if (port->vbus_charge) {
+			ma = tcpm_get_current_limit(port);
+			if (port->slow_charger_loop && port->state != SNK_READY)
+				ma = min_t(u32, ma, PD_P_SNK_STDBY_MW / 5);
+			tcpm_set_current_limit(port, ma, 5000);
+		} else {
+			power_supply_changed(port->psy);
+		}
+	} else {
+		/* A PD source can appear after BC1.2 detection finishes. */
+		port->bc12_type = POWER_SUPPLY_USB_TYPE_UNKNOWN;
+	}
+
+	if (port->bc12_type == POWER_SUPPLY_USB_TYPE_DCP)
+		return;
+
+	ret = tcpm_mux_set(port, TYPEC_STATE_USB, USB_ROLE_DEVICE,
+			   typec_get_orientation(port->typec_port));
+	if (ret)
+		tcpm_log_force(port, "Failed to enable USB data after BC1.2: %d", ret);
+}
+
+static void tcpm_bc12_work(struct kthread_work *work)
+{
+	struct tcpm_port *port = container_of(work, struct tcpm_port, bc12_work.work);
+
+	guard(mutex)(&port->lock);
+	tcpm_finish_bc12(port, true);
+}
+
 static void tcpm_reset_port(struct tcpm_port *port)
 {
+	tcpm_stop_bc12(port);
+	port->bc12_type = POWER_SUPPLY_USB_TYPE_UNKNOWN;
 	tcpm_enable_auto_vbus_discharge(port, false);
 	port->in_ams = false;
 	port->ams = NONE_AMS;
@@ -5254,6 +5326,9 @@ static void tcpm_src_detach(struct tcpm_port *port)
 
 static int tcpm_snk_attach(struct tcpm_port *port)
 {
+	enum typec_data_role data = tcpm_data_role_for_sink(port);
+	enum typec_cc_status cc;
+	int bc12_ms = 0;
 	int ret;
 
 	if (port->attached)
@@ -5266,10 +5341,23 @@ static int tcpm_snk_attach(struct tcpm_port *port)
 
 	tcpm_enable_auto_vbus_discharge(port, true);
 
-	ret = tcpm_set_roles(port, true, TYPEC_STATE_USB,
-			     TYPEC_SINK, tcpm_data_role_for_sink(port));
-	if (ret < 0)
+	cc = port->polarity == TYPEC_POLARITY_CC1 ? port->cc1 : port->cc2;
+	if (port->registered && port->tcpc->start_bc12 &&
+	    data == TYPEC_DEVICE && cc == TYPEC_CC_RP_DEF) {
+		bc12_ms = port->tcpc->start_bc12(port->tcpc);
+		port->bc12_running = bc12_ms > 0;
+	}
+
+	ret = tcpm_set_roles(port, true, TYPEC_STATE_USB, TYPEC_SINK, data);
+	if (ret < 0) {
+		tcpm_stop_bc12(port);
 		return ret;
+	}
+
+	/* Leave the gadget disconnected while PD proceeds on the CC pins. */
+	if (port->bc12_running)
+		kthread_mod_delayed_work(port->wq, &port->bc12_work,
+					 msecs_to_jiffies(bc12_ms));
 
 	port->pd_capable = false;
 
@@ -5925,6 +6013,7 @@ static void run_state_machine(struct tcpm_port *port)
 				       port->timings.sink_wait_cap_time);
 		break;
 	case SNK_NEGOTIATE_CAPABILITIES:
+		tcpm_finish_bc12(port, false);
 		port->pd_capable = true;
 		tcpm_set_partner_usb_comm_capable(port,
 						  !!(port->source_caps[0] & PDO_FIXED_USB_COMM));
@@ -8860,6 +8949,10 @@ static int devm_tcpm_psy_register(struct tcpm_port *port)
 				   BIT(POWER_SUPPLY_USB_TYPE_PD_PPS) |
 				   BIT(POWER_SUPPLY_USB_TYPE_PD_PPS_SPR_AVS) |
 				   BIT(POWER_SUPPLY_USB_TYPE_PD_SPR_AVS);
+	if (port->tcpc->start_bc12)
+		port->psy_desc.usb_types |= BIT(POWER_SUPPLY_USB_TYPE_SDP) |
+					    BIT(POWER_SUPPLY_USB_TYPE_CDP) |
+					    BIT(POWER_SUPPLY_USB_TYPE_DCP);
 	port->psy_desc.properties = tcpm_psy_props;
 	port->psy_desc.num_properties = ARRAY_SIZE(tcpm_psy_props);
 	port->psy_desc.get_property = tcpm_psy_get_prop;
@@ -8939,6 +9032,7 @@ struct tcpm_port *tcpm_register_port(struct device *dev, struct tcpc_dev *tcpc)
 	kthread_init_work(&port->state_machine, tcpm_state_machine_work);
 	kthread_init_work(&port->vdm_state_machine, vdm_state_machine_work);
 	kthread_init_work(&port->event_work, tcpm_pd_event_handler);
+	kthread_init_delayed_work(&port->bc12_work, tcpm_bc12_work);
 	kthread_init_work(&port->enable_frs, tcpm_enable_frs_work);
 	kthread_init_work(&port->vdm_discovery_work, tcpm_vdm_discovery_work);
 	hrtimer_setup(&port->state_machine_timer, state_machine_timer_handler, CLOCK_MONOTONIC,
@@ -9048,6 +9142,10 @@ void tcpm_unregister_port(struct tcpm_port *port)
 	int i;
 
 	port->registered = false;
+	mutex_lock(&port->lock);
+	tcpm_stop_bc12(port);
+	mutex_unlock(&port->lock);
+	kthread_cancel_delayed_work_sync(&port->bc12_work);
 	/*
 	 * A timer handler that saw port->registered still set may queue
 	 * work: wait for it before the worker goes away. Works that run
diff --git a/include/linux/usb/tcpm.h b/include/linux/usb/tcpm.h
index 93079450bba0..8e64a1f02466 100644
--- a/include/linux/usb/tcpm.h
+++ b/include/linux/usb/tcpm.h
@@ -65,6 +65,14 @@ enum tcpm_transmit_type {
  *		current-limit detection method for the cc=Rp-def case.
  *		For example, some tcpcs may include BC1.2 charger detection
  *		and use that in this case.
+ * @start_bc12:
+ *		Optional; starts BC1.2 detection with USB data disconnected
+ *		when attaching as a sink with default Rp. Returns the time in
+ *		ms before checking the result, or a negative error.
+ * @stop_bc12:
+ *		Required with start_bc12. Stops detection, restores the USB
+ *		data path and returns a POWER_SUPPLY_USB_TYPE_SDP, CDP, DCP,
+ *		or UNKNOWN result, or a negative error.
  * @set_cc:	Called to set value of CC pins
  * @apply_rc:	Optional; Needed to move TCPCI based chipset to APPLY_RC state
  *		as stated by the TCPCI specification.
@@ -137,6 +145,8 @@ struct tcpc_dev {
 	int (*init)(struct tcpc_dev *dev);
 	int (*get_vbus)(struct tcpc_dev *dev);
 	int (*get_current_limit)(struct tcpc_dev *dev);
+	int (*start_bc12)(struct tcpc_dev *dev);
+	int (*stop_bc12)(struct tcpc_dev *dev);
 	int (*set_cc)(struct tcpc_dev *dev, enum typec_cc_status cc);
 	int (*apply_rc)(struct tcpc_dev *dev, enum typec_cc_status cc,
 			enum typec_cc_polarity polarity);

-- 
2.56.1

