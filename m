From: Yuanjiang Li <yuanjiang.li@amlogic.com>
Date: Thu, 31 Dec 2026 22:16:26 +0800
Subject: [PATCH 2/2] wifi: amlogic: Add Amlogic W165X1 driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-amlogic-w165x1-v1-2-547e6d36a35c@amlogic.com>
References: <20261231-amlogic-w165x1-v1-0-547e6d36a35c@amlogic.com>
In-Reply-To: <20261231-amlogic-w165x1-v1-0-547e6d36a35c@amlogic.com>
To: Xianwei Zhao <xianwei.zhao@amlogic.com>, 
 Johannes Berg <johannes@sipsolutions.net>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-wireless@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Yuanjiang Li <yuanjiang.li@amlogic.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798726626; l=353230;
 i=yuanjiang.li@amlogic.com; s=20261231; h=from:subject:message-id;
 bh=ZwCWCqzqU8yu4NF5fUztvogvVtWugYWqzrvRJHJ1InQ=;
 b=XjTfxeCxVh6Zu36Ka/7/BL59A3Woga9hgPOLfNVwwTNjlpixqc4r74exZ8StbxW/wLuaxSvsv
 xJWHif/HGFGDIYUuNIzPP4Nx+KsULBPkNoUH4W1eUHZA5pci05s5UsY
X-Developer-Key: i=yuanjiang.li@amlogic.com; a=ed25519;
 pk=ufEk4kD2Osp5lVLYZEa4mcIHqsisXGf23J0wOuS4bdg=
X-Endpoint-Received: by B4 Relay for yuanjiang.li@amlogic.com/20261231 with auth_id=2061
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a mac80211 driver for the Amlogic W165X1 family, supporting
station and AP modes over the SDIO (W165S1) and USB (W165U1) interfaces.

Signed-off-by: Yuanjiang Li <yuanjiang.li@amlogic.com>
---
 MAINTAINERS                                   |    8 +
 drivers/net/wireless/Kconfig                  |    1 +
 drivers/net/wireless/Makefile                 |    1 +
 drivers/net/wireless/amlogic/Kconfig          |   17 +
 drivers/net/wireless/amlogic/Makefile         |    3 +
 drivers/net/wireless/amlogic/w165x1/Kconfig   |   32 +
 drivers/net/wireless/amlogic/w165x1/Makefile  |    9 +
 drivers/net/wireless/amlogic/w165x1/aml.h     |  299 ++++++
 drivers/net/wireless/amlogic/w165x1/cali.c    |  990 ++++++++++++++++++
 drivers/net/wireless/amlogic/w165x1/cmdevt.c  | 1357 +++++++++++++++++++++++++
 drivers/net/wireless/amlogic/w165x1/cmdevt.h  |  467 +++++++++
 drivers/net/wireless/amlogic/w165x1/efuse.c   |  313 ++++++
 drivers/net/wireless/amlogic/w165x1/fw.h      | 1183 +++++++++++++++++++++
 drivers/net/wireless/amlogic/w165x1/fw_load.c |  358 +++++++
 drivers/net/wireless/amlogic/w165x1/hif.h     |  340 +++++++
 drivers/net/wireless/amlogic/w165x1/init.c    |  630 ++++++++++++
 drivers/net/wireless/amlogic/w165x1/irq.c     |   82 ++
 drivers/net/wireless/amlogic/w165x1/mac.c     |  471 +++++++++
 drivers/net/wireless/amlogic/w165x1/mac.h     |  139 +++
 drivers/net/wireless/amlogic/w165x1/msg.c     |  157 +++
 drivers/net/wireless/amlogic/w165x1/msg.h     |  122 +++
 drivers/net/wireless/amlogic/w165x1/rx.c      |  357 +++++++
 drivers/net/wireless/amlogic/w165x1/rx.h      |   32 +
 drivers/net/wireless/amlogic/w165x1/sdio.c    | 1030 +++++++++++++++++++
 drivers/net/wireless/amlogic/w165x1/sdio.h    |   81 ++
 drivers/net/wireless/amlogic/w165x1/tx.c      | 1154 +++++++++++++++++++++
 drivers/net/wireless/amlogic/w165x1/tx.h      |  117 +++
 drivers/net/wireless/amlogic/w165x1/tx_mpdu.c |  233 +++++
 drivers/net/wireless/amlogic/w165x1/usb.c     |  970 ++++++++++++++++++
 drivers/net/wireless/amlogic/w165x1/usb.h     |   77 ++
 30 files changed, 11030 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index aefdb00f6a61..7d5cac3c3273 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -1475,6 +1475,14 @@ S:	Maintained
 F:	Documentation/devicetree/bindings/spi/amlogic,a4-spisg.yaml
 F:	drivers/spi/spi-amlogic-spisg.c
 
+AMLOGIC WIFI DRIVER
+M:	Yuanjiang Li <yuanjiang.li@amlogic.com>
+M:	Xianwei Zhao <xianwei.zhao@amlogic.com>
+L:	linux-wireless@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/net/wireless/amlogic,w165s1-wifi.yaml
+F:	drivers/net/wireless/amlogic
+
 AMPHENOL CHIPCAP 2 DRIVER
 M:	Javier Carrasco <javier.carrasco.cruz@gmail.com>
 L:	linux-hwmon@vger.kernel.org
diff --git a/drivers/net/wireless/Kconfig b/drivers/net/wireless/Kconfig
index 978976ce8e85..b554757ae999 100644
--- a/drivers/net/wireless/Kconfig
+++ b/drivers/net/wireless/Kconfig
@@ -19,6 +19,7 @@ menuconfig WLAN
 if WLAN
 
 source "drivers/net/wireless/admtek/Kconfig"
+source "drivers/net/wireless/amlogic/Kconfig"
 source "drivers/net/wireless/ath/Kconfig"
 source "drivers/net/wireless/atmel/Kconfig"
 source "drivers/net/wireless/broadcom/Kconfig"
diff --git a/drivers/net/wireless/Makefile b/drivers/net/wireless/Makefile
index 26f471a92719..ec0bc3ca6682 100644
--- a/drivers/net/wireless/Makefile
+++ b/drivers/net/wireless/Makefile
@@ -4,6 +4,7 @@
 #
 
 obj-$(CONFIG_WLAN_VENDOR_ADMTEK) += admtek/
+obj-$(CONFIG_WLAN_VENDOR_AMLOGIC) += amlogic/
 obj-$(CONFIG_WLAN_VENDOR_ATH) += ath/
 obj-$(CONFIG_WLAN_VENDOR_ATMEL) += atmel/
 obj-$(CONFIG_WLAN_VENDOR_BROADCOM) += broadcom/
diff --git a/drivers/net/wireless/amlogic/Kconfig b/drivers/net/wireless/amlogic/Kconfig
new file mode 100644
index 000000000000..e1e895fb6430
--- /dev/null
+++ b/drivers/net/wireless/amlogic/Kconfig
@@ -0,0 +1,17 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+config WLAN_VENDOR_AMLOGIC
+	bool "Amlogic devices"
+	default y
+	help
+	  If you have a wireless card belonging to this class, say Y.
+
+	  Note that the answer to this question doesn't directly affect the
+	  kernel: saying N will just cause the configurator to skip all the
+	  questions about these cards. If you say Y, you will be asked for
+	  your specific card in the following questions.
+
+if WLAN_VENDOR_AMLOGIC
+
+source "drivers/net/wireless/amlogic/w165x1/Kconfig"
+
+endif # WLAN_VENDOR_AMLOGIC
diff --git a/drivers/net/wireless/amlogic/Makefile b/drivers/net/wireless/amlogic/Makefile
new file mode 100644
index 000000000000..aefa5753e597
--- /dev/null
+++ b/drivers/net/wireless/amlogic/Makefile
@@ -0,0 +1,3 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+
+obj-$(CONFIG_AMLOGIC_W165X1)		+= w165x1/
diff --git a/drivers/net/wireless/amlogic/w165x1/Kconfig b/drivers/net/wireless/amlogic/w165x1/Kconfig
new file mode 100644
index 000000000000..f5fe4fb7c9ea
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/Kconfig
@@ -0,0 +1,32 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+config AMLOGIC_W165X1
+	tristate "Amlogic W165X1 Wi-Fi support"
+	depends on MAC80211
+	help
+	  This option enables support for the Amlogic W165X1 family of
+	  chipsets. The driver is a SoftMAC driver that uses the mac80211
+	  stack.
+
+	  It has to work with at least one of the hardware interface support.
+
+config AMLOGIC_W165X1_SDIO
+	bool "Amlogic W165X1 SDIO support (W165S1)"
+	depends on AMLOGIC_W165X1
+	depends on MMC
+	help
+	  This option enables the SDIO interface support for
+	  Amlogic W165X1 driver.
+
+	  Say Y if you want to use the driver for a SDIO wireless
+	  module.
+
+config AMLOGIC_W165X1_USB
+	bool "Amlogic W165X1 USB support (W165U1)"
+	depends on AMLOGIC_W165X1
+	depends on USB
+	help
+	  This option enables the USB interface support for
+	  Amlogic W165X1 driver.
+
+	  Say Y if you want to use the driver for a USB wireless
+	  module.
diff --git a/drivers/net/wireless/amlogic/w165x1/Makefile b/drivers/net/wireless/amlogic/w165x1/Makefile
new file mode 100644
index 000000000000..bfb71a64e22e
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/Makefile
@@ -0,0 +1,9 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+
+obj-$(CONFIG_AMLOGIC_W165X1) += w165x1.o
+
+w165x1-y += init.o irq.o mac.o cmdevt.o fw_load.o cali.o efuse.o
+w165x1-y += tx_mpdu.o tx.o rx.o msg.o
+
+w165x1-$(CONFIG_AMLOGIC_W165X1_SDIO) += sdio.o
+w165x1-$(CONFIG_AMLOGIC_W165X1_USB) += usb.o
diff --git a/drivers/net/wireless/amlogic/w165x1/aml.h b/drivers/net/wireless/amlogic/w165x1/aml.h
new file mode 100644
index 000000000000..8002850a315b
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/aml.h
@@ -0,0 +1,299 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR MIT) */
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * aml.h - Core driver private structures.
+ */
+#ifndef _AML_WIFI_H_
+#define _AML_WIFI_H_
+
+#include <linux/atomic.h>
+#include <linux/bitmap.h>
+#include <linux/cleanup.h>
+#include <linux/completion.h>
+#include <linux/list.h>
+#include <linux/mutex.h>
+#include <linux/netdevice.h>
+#include <linux/skbuff.h>
+#include <linux/spinlock.h>
+#include <linux/wait.h>
+#include <linux/workqueue.h>
+#include <net/cfg80211.h>
+#include <net/mac80211.h>
+
+#include "fw.h"
+#include "hif.h"
+#include "mac.h"
+
+enum aml_wifi_vid {
+	AML_VID_STA	= 0,
+	AML_VID_P2P	= 1,
+	AML_VID_MAX
+};
+
+/**
+ * struct aml_wifi - per adapter state.
+ * @hif:		shared bus handle, registered by the bus driver
+ * @hw:			mac80211 hardware
+ * @bands:		supported bands/channels, duplicated per device
+ *			because cfg80211 writes the regulatory state in place
+ * @fw_sects:		parsed firmware image
+ * @fw_dl_done:		firmware download + start completed
+ * @started:		mac80211 .start()/.stop() window; RX is handed to
+ *			mac80211 only while set
+ * @fw_dumped:		a WCN_DUMP_EVENT reported a firmware assert/fatal
+ *			exception; the firmware log prints only once
+ * @cmd_mutex:		serialises firmware commands
+ * @hw_config:		struct aml_wifi_hw_config shared with the firmware
+ * @fw_caps:		bitmap of supported enum aml_wifi_capa_flags entries
+ *			reported by AML_WIFI_CMD_GET_FW_CAPA
+ * @fw_caps_valid:	@fw_caps is valid; false when the query failed and
+ *			the bitmap must not be consulted
+ * @sta_id_map:		firmware station id pool, one global first-fit
+ *			allocation over AML_WIFI_MAX_STA_NUM entries shared
+ *			by every interface (bit set = in use)
+ * @tx_frames:		frame tracking, indexed by host_callback_id
+ * @tx_mpdus:		preallocated per-MPDU assembly area, owned only by
+ *			the TX worker on the ordered single-thread workqueue
+ * @tx_frame_id:	next host_callback_id to hand out
+ * @tx_send_id:	next host_callback_id to push over the bus; together with
+ *		@tx_frame_id it is the window of frames prepared by the
+ *		dequeue stage and waiting for aml_tx_send_pending()
+ * @tx_queue:		direct frames parked for the TX work (skb + sta)
+ * @tx_queue_lock:	protects @tx_queue
+ * @tx_wait:		woken on TXC and TX worker progress; aml_tx_flush()
+ *			waits on it until the driver TX path is drained
+ * @tx_work:		TX worker (assembles pages, pushes to the bus)
+ * @tx_retry_work:	retries frames parked on a live TX slot once the
+ *			slot timeout expires (no TXC arrival wakes the worker)
+ * @tx_page_offset:	next free TX page index in the firmware page table
+ * @tx_frame_done:	frames completed by the firmware (8 bit txc counter)
+ * @tx_page_done:	pages completed by the firmware (8 bit txc counter)
+ * @tx_busy_seen:	a commit hit a slot still tracked by the firmware; the
+ *			worker re-reads the TXC ring before retrying
+ * @tx_page_free:	free TX page credit
+ * @txc:		last read TX completion buffer
+ * @txc_lock:		protects the TX page pool and frame tracking
+ * @txc_mutex:		serialises TXC ring read and processing; the ring
+ *			buffer is shared between irq work and the TX worker
+ * @aggr_nmpdu:		number of subframes of the A-MPDU currently being
+ *			reported by aml_tx_report_skb()
+ * @aggr_nmpdu_acked:	number of acked subframes of that A-MPDU
+ * @rx_host_offset:	host RX read pointer in the RX ring (byte units)
+ * @rx_lock:		protects the @rx_batch ownership flags
+ * @rx_batch:		persistent firmware RX ring copy buffer
+ * @rx_batch_len:	size of @rx_batch in bytes
+ * @rx_batch_busy:	@rx_batch holds copied frames owned by NAPI
+ * @rx_refill:		an interrupt found the batch busy; the NAPI poll
+ *			re-runs the irq work after draining
+ * @rx_batch_used:	bytes copied into @rx_batch by the current owner
+ * @rx_batch_off:	parser progress inside @rx_batch
+ * @rx_skb_q:		USB RX skbs, one per EP2 IN URB, drained by
+ *			aml_rx_poll()
+ * @rx_ampdu_ref:	reference of the A-MPDU being received, bumped on
+ *			every first MPDU of a PPDU; reported through
+ *			status->ampdu_reference
+ * @napi:		NAPI instance of the RX data path
+ * @napi_dev:		dummy net_device the NAPI instance is attached to
+ * @fw_event_data:	scratch buffer the firmware event payload is read
+ *			into before parsing (aml_event_handler())
+ * @wq:			ordered highpri workqueue for TX and beacon work
+ * @irq_work:		firmware IRQ bottom half: ring copy, TXC and
+ *			firmware events
+ * @irq_wq:		ordered highpri workqueue carrying @irq_work; kept
+ *			separate from @wq so a synchronous bus write in the
+ *			TX worker cannot delay RX/TXC
+ * @chandef:		operating (connect) channel
+ * @cur_chandef:	channel the phy is currently programmed to, including
+ *			scan hops
+ * @mcc_ready:		MCC cmd/event buffers discovered
+ * @chsw_cmd_addr:	firmware sram address of the channel switch cmd
+ * @chsw_sn:		channel switch sequence number
+ * @chsw_mutex:		serialises the whole write-then-wait channel
+ *			switch; mac80211 can issue the next .config()
+ *			while a switch is still blocked
+ * @chsw_done:		completed on CHANNEL_SWITCH_EVENT
+ * @scanning:		a mac80211 scan is in progress; the channel switch
+ *			command carries the scan flag and skips the
+ *			identical-channel shortcut while set
+ * @scan_gate:		host page feed gate, closed for the whole scan and
+ *			the connect channel re-issue at scan end (the
+ *			firmware MAC cannot transmit on the hop channel while
+ *			the scan state machine runs)
+ * @regdom_tbl:		parsed aml_country_pwr_limit.txt table, reused on
+ *			every country change
+ * @regdom_idx:		regdom index last applied to the firmware, 0 =
+ *			global certification limits
+ * @suspend_ack:	completed on FW SUSPEND_ACK
+ * @resume_ack:		completed on FW RESUME_ACK, separate from
+ *			@suspend_ack so a late ack cannot satisfy the wrong
+ *			phase
+ * @wowlan_event:	completed on the WOWLAN_WAKE event
+ * @wowlan_active:	the suspended session was a wowlan session
+ * @fw_suspended:	the firmware suspend handshake completed
+ * @wowlan_wake_reason:	last wowlan wake reason from the fw (enum
+ *			aml_wifi_wowlan_wake_reason)
+ * @wowlan_wake_valid:	@wowlan_wake_reason holds a wake worth reporting
+ * @wowlan_vif:		station vif used by the suspend handshake, stays
+ *			valid until drv_resume runs (wiphy lock held)
+ * @wowlan_vid:		firmware vif id paired with @wowlan_vif
+ * @removed:		set during aml_wifi_remove()
+ * @registered:		ieee80211_register_hw() succeeded; teardown only
+ *			unregisters when set
+ * @chip_is_revd:	revD chip detected (different firmware file)
+ */
+struct aml_wifi {
+	struct aml_wifi_hif *hif;
+	struct ieee80211_hw *hw;
+
+	struct ieee80211_supported_band bands[NUM_NL80211_BANDS];
+
+	struct aml_wifi_fw_sects fw_sects;
+	bool fw_dl_done;
+	bool started;
+	bool fw_dumped;
+
+	struct mutex cmd_mutex;		/* serialises firmware commands */
+
+	struct aml_wifi_hw_config hw_config;
+
+	DECLARE_BITMAP(fw_caps, NUM_AML_WIFI_CAPA_FLAGS);
+	bool fw_caps_valid;
+
+	DECLARE_BITMAP(sta_id_map, AML_WIFI_MAX_STA_NUM);
+
+	struct aml_wifi_tx_frame tx_frames[AML_WIFI_MAX_TXFRAME];
+	struct aml_tx_mpdu tx_mpdus[AML_TX_AGGR_MAX_SUB];
+	u8 tx_frame_id;
+	u8 tx_send_id;
+	struct list_head tx_queue;
+	spinlock_t tx_queue_lock;	/* protects @tx_queue */
+	wait_queue_head_t tx_wait;
+	struct work_struct tx_work;
+	struct delayed_work tx_retry_work;
+	u8 tx_page_offset;
+	u8 tx_frame_done;
+	u8 tx_page_done;
+	bool tx_busy_seen;
+	atomic_t tx_page_free;
+	spinlock_t txc_lock;		/* TX page/frame tracking lock */
+	struct mutex txc_mutex;		/* serialises TXC ring processing */
+	struct aml_wifi_txc_info *txc;
+	u16 aggr_nmpdu, aggr_nmpdu_acked;
+
+	u32 rx_host_offset;
+	spinlock_t rx_lock;		/* protects @rx_batch ownership flags */
+	u8 *rx_batch;
+	u32 rx_batch_len;
+	bool rx_batch_busy;
+	bool rx_refill;
+	u32 rx_batch_used;
+	u32 rx_batch_off;
+	struct sk_buff_head rx_skb_q;
+	struct napi_struct napi;
+	struct net_device *napi_dev;
+	u32 rx_ampdu_ref;
+
+	u8 fw_event_data[AML_WIFI_EVENT_DATA_LEN];
+	struct workqueue_struct *wq;
+	struct work_struct irq_work;
+	struct workqueue_struct *irq_wq;
+
+	struct cfg80211_chan_def chandef;
+	struct cfg80211_chan_def cur_chandef;
+	bool mcc_ready;
+	u32 chsw_cmd_addr;
+	u16 chsw_sn;
+	struct mutex chsw_mutex;	/* serialises channel switches */
+	struct completion chsw_done;
+	bool scanning;
+	bool scan_gate;
+	struct aml_wifi_regdom_pwr_limit_tbl regdom_tbl;
+	u8 regdom_idx;
+
+	struct completion suspend_ack;
+	struct completion resume_ack;
+	struct completion wowlan_event;
+	bool wowlan_active;
+	bool fw_suspended;
+	u32 wowlan_wake_reason;
+	bool wowlan_wake_valid;
+	struct ieee80211_vif *wowlan_vif;
+	enum aml_wifi_vid wowlan_vid;
+	bool removed;
+	bool registered;
+	bool chip_is_revd;
+};
+
+static inline bool aml_fw_capa_supported(struct aml_wifi *aml,
+					 enum aml_wifi_capa_flags flag)
+{
+	return aml->fw_caps_valid && test_bit(flag, aml->fw_caps);
+}
+
+/**
+ * struct aml_wifi_vif - per interface state.
+ * @vif:		mac80211 vif
+ * @aml:		back pointer to the adapter
+ * @vid:		firmware virtual interface id
+ * @bcn_sent:		beacon transmission enabled in the firmware
+ * @bcn_addr:		firmware beacon buffer address (Bcn_Frm_Addr_Cmd)
+ * @bcn_work:		deferred beacon re-upload (set_tim, tim_lock safe)
+ * @bssid:		firmware BSSID match registers shadow, programmed
+ *			from the first unicast management frame
+ * @txpn:		TX packet number for the group cipher, written to
+ *			the descriptor tx_option.pn and bumped per MPDU
+ */
+struct aml_wifi_vif {
+	struct ieee80211_vif *vif;
+	struct aml_wifi *aml;
+	enum aml_wifi_vid vid;
+	bool bcn_sent;
+	u32 bcn_addr;
+	struct work_struct bcn_work;
+	u8 bssid[ETH_ALEN];
+	u64 txpn;
+};
+
+/**
+ * struct aml_wifi_sta - per peer state.
+ * @sta:	mac80211 station
+ * @aml:	back pointer to the adapter
+ * @sta_id:	firmware station id, AML_WIFI_INVALID_STA_ID when unallocated
+ * @vid:	firmware vif id of the vif the peer belongs to
+ * @avif:	vif the peer belongs to
+ * @uploaded:	true only after aml_cmd_sta_alloc() registered the peer in
+ *		firmware; mac80211 inserts the AP sta before authentication
+ *		with a zeroed drv_priv, so TX during auth must not use
+ *		sta_id
+ * @encrypted:	set once a pairwise key is installed for the peer; the
+ *		firmware station registration is refreshed with the
+ *		encrypted flag so the firmware decrypts its frames
+ * @txpn:	TX packet number for the pairwise cipher, written to the
+ *		descriptor tx_option.pn and bumped per MPDU
+ * @tx_ba:	per TID TX block-ack session state (host aggregation)
+ */
+struct aml_wifi_sta {
+	struct ieee80211_sta *sta;
+	struct aml_wifi *aml;
+	u8 sta_id;
+	enum aml_wifi_vid vid;
+	struct aml_wifi_vif *avif;
+	bool uploaded;
+	bool encrypted;
+	u64 txpn;
+	struct aml_wifi_tx_ba tx_ba[IEEE80211_NUM_TIDS];
+};
+
+#define aml_wifi_hw_from_mac80211(hw)	((struct aml_wifi *)(hw)->priv)
+#define aml_wifi_vif_from_mac80211(vif)	((struct aml_wifi_vif *)(vif)->drv_priv)
+#define aml_wifi_sta_from_mac80211(sta)	((struct aml_wifi_sta *)(sta)->drv_priv)
+
+int aml_wifi_probe(struct aml_wifi_hif *hif);
+void aml_wifi_remove(struct aml_wifi_hif *hif);
+int aml_of_probe(struct aml_wifi_hif *hif);
+
+void aml_wifi_irq(struct aml_wifi_hif *hif);
+void aml_wifi_irq_work(struct work_struct *work);
+
+#endif /* _AML_WIFI_H_ */
diff --git a/drivers/net/wireless/amlogic/w165x1/cali.c b/drivers/net/wireless/amlogic/w165x1/cali.c
new file mode 100644
index 000000000000..7745510187f6
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/cali.c
@@ -0,0 +1,990 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * cali.c - calibration, customer configuration and regulatory
+ * power limit file parsing.
+ */
+#include <linux/firmware.h>
+#include <linux/kernel.h>
+#include <linux/module.h>
+#include <linux/slab.h>
+#include <linux/string.h>
+
+#include "aml.h"
+#include "cmdevt.h"
+#include "fw.h"
+#include "hif.h"
+#include "msg.h"
+
+#define AML_CALI_ITEM_BUF_LEN	60
+
+MODULE_FIRMWARE(AML_WIFI_FW_DIR "w1*_rf.txt");
+MODULE_FIRMWARE(AML_WIFI_FW_DIR "w1*_cfg.txt");
+MODULE_FIRMWARE(AML_WIFI_FW_DIR "w1*_country_pwr_limit.txt");
+
+static const struct {
+	const char *alpha2;
+	u8 regdom_idx;
+} aml_regdom_alpha2[] = {
+	{ "US", 1 },
+	{ "AT", 2 }, { "BE", 2 }, { "BG", 2 }, { "HR", 2 },
+	{ "CY", 2 }, { "CZ", 2 }, { "DK", 2 }, { "EE", 2 },
+	{ "FI", 2 }, { "FR", 2 }, { "DE", 2 }, { "GR", 2 },
+	{ "HU", 2 }, { "IE", 2 }, { "IT", 2 }, { "LV", 2 },
+	{ "LT", 2 }, { "LU", 2 }, { "MT", 2 }, { "NL", 2 },
+	{ "PL", 2 }, { "PT", 2 }, { "RO", 2 }, { "SK", 2 },
+	{ "SI", 2 }, { "ES", 2 }, { "SE", 2 }, { "IS", 2 },
+	{ "LI", 2 }, { "NO", 2 },
+	{ "JP", 3 },
+	{ "CN", 4 },
+	{ "BR", 5 },
+};
+
+static u32 aml_cali_process_content(char *varbuf, u32 len)
+{
+	char *dp;
+	bool find_newline;
+	int column;
+	u32 buf_len, n;
+
+	dp = varbuf;
+	find_newline = false;
+	column = 0;
+
+	for (n = 0; n < len; n++) {
+		if (varbuf[n] == '\r')
+			continue;
+
+		if (find_newline && varbuf[n] != '\n')
+			continue;
+		find_newline = false;
+		if (varbuf[n] == '#') {
+			find_newline = true;
+			continue;
+		}
+		if (varbuf[n] == '\n') {
+			if (column == 0)
+				continue;
+			*dp++ = 0;
+			column = 0;
+			continue;
+		}
+		*dp++ = varbuf[n];
+		column++;
+	}
+	buf_len = (u32)(dp - varbuf);
+	if (buf_len % 4 && buf_len + 4 - buf_len % 4 <= len)
+		buf_len = ALIGN(buf_len, 4);
+
+	while (dp < varbuf + n)
+		*dp++ = 0;
+
+	return buf_len;
+}
+
+static int aml_cali_get_item(char *varbuf, int len, const char *item,
+			     void *item_value, size_t item_size)
+{
+	u32 item_len = strlen(item);
+	u32 n, pos = 0, index = 0;
+	char tmpbuf[AML_CALI_ITEM_BUF_LEN];
+	char *p = item_value;
+	bool match;
+	int ret;
+
+	while (pos < len) {
+		index = pos;
+		match = true;
+
+		while (pos < len && varbuf[pos] != 0 && varbuf[pos] != '=') {
+			if ((pos - index) >= item_len ||
+			    varbuf[pos] != item[pos - index]) {
+				match = false;
+				break;
+			}
+			pos++;
+		}
+
+		pos++;
+
+		if (match && item_len == pos - index - 1) {
+			do {
+				memset(tmpbuf, 0, sizeof(tmpbuf));
+				n = 0;
+				while (pos < len && varbuf[pos] != 0 &&
+				       varbuf[pos] != ',' &&
+				       n < sizeof(tmpbuf) - 1)
+					tmpbuf[n++] = varbuf[pos++];
+
+				if (item_size == sizeof(s8))
+					ret = kstrtos8(tmpbuf, 0, (s8 *)p);
+				else
+					ret = kstrtos16(tmpbuf, 0, (s16 *)p);
+				if (ret)
+					return ret;
+				p += item_size;
+			} while (pos < len && varbuf[pos++] == ',');
+
+			return 0;
+		}
+	}
+
+	return -ENOENT;
+}
+
+static int aml_cali_get_s8_item(char *varbuf, int len, const char *item,
+				void *item_value)
+{
+	return aml_cali_get_item(varbuf, len, item, item_value, sizeof(s8));
+}
+
+static int aml_cali_get_s16_item(char *varbuf, int len, const char *item,
+				 void *item_value)
+{
+	return aml_cali_get_item(varbuf, len, item, item_value, sizeof(s16));
+}
+
+static void aml_parse_tx_power_param(char *varbuf, int len,
+				     struct aml_wifi_cali_param_ex *cali_param)
+{
+	aml_cali_get_s8_item(varbuf, len, "wf2g_11b_tpwr",
+			     &cali_param->wf2g_11b_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_11g_tpwr",
+			     &cali_param->wf2g_11g_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ht20_tpwr",
+			     &cali_param->wf2g_ht20_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ht40_tpwr",
+			     &cali_param->wf2g_ht40_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_vht20_tpwr",
+			     &cali_param->wf2g_vht20_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_vht40_tpwr",
+			     &cali_param->wf2g_vht40_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_he20_tpwr",
+			     &cali_param->wf2g_he20_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_he40_tpwr",
+			     &cali_param->wf2g_he40_tpwr[0]);
+
+	aml_cali_get_s8_item(varbuf, len, "wf5g_11a_tpwr",
+			     &cali_param->wf5g_11a_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ht20_tpwr",
+			     &cali_param->wf5g_ht20_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ht40_tpwr",
+			     &cali_param->wf5g_ht40_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_vht20_tpwr",
+			     &cali_param->wf5g_vht20_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_vht40_tpwr",
+			     &cali_param->wf5g_vht40_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_vht80_tpwr",
+			     &cali_param->wf5g_vht80_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_he20_tpwr",
+			     &cali_param->wf5g_he20_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_he40_tpwr",
+			     &cali_param->wf5g_he40_tpwr[0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_he80_tpwr",
+			     &cali_param->wf5g_he80_tpwr[0]);
+}
+
+static void aml_parse_efuse_param(char *varbuf, int len,
+				  struct aml_wifi_cali_param_ex *cali_param)
+{
+	aml_cali_get_s8_item(varbuf, len, "FT_efuse_en",
+			     &cali_param->efuse_param.ft_efuse_en);
+
+	aml_cali_get_s8_item(varbuf, len, "customer_efuse_en",
+			     &cali_param->efuse_param.customer_efuse_en);
+
+	aml_cali_get_s8_item(varbuf, len, "absolute_power_wf0_2g_vld",
+			     &cali_param->efuse_param.absolute_power_wf0_2g_vld);
+	aml_cali_get_s8_item(varbuf, len, "absolute_power_wf0_5g_vld",
+			     &cali_param->efuse_param.absolute_power_wf0_5g_vld);
+	aml_cali_get_s8_item(varbuf, len, "offset_power_wf0_2g_vld",
+			     &cali_param->efuse_param.offset_power_wf0_2g_vld);
+	aml_cali_get_s8_item(varbuf, len, "offset_power_wf0_5g_vld",
+			     &cali_param->efuse_param.offset_power_wf0_5g_vld);
+	aml_cali_get_s8_item(varbuf, len, "pwr_delta_wf0_customer_vld",
+			     &cali_param->efuse_param.pwr_delta_wf0_customer_vld);
+	aml_cali_get_s8_item(varbuf, len, "absolute_power_wf0_2g_l",
+			     &cali_param->efuse_param.absolute_power_wf0_2g_l);
+	aml_cali_get_s8_item(varbuf, len, "absolute_power_wf0_2g_m",
+			     &cali_param->efuse_param.absolute_power_wf0_2g_m);
+	aml_cali_get_s8_item(varbuf, len, "absolute_power_wf0_2g_h",
+			     &cali_param->efuse_param.absolute_power_wf0_2g_h);
+	aml_cali_get_s8_item(varbuf, len, "absolute_power_wf0_5200",
+			     &cali_param->efuse_param.absolute_power_wf0_5200);
+	aml_cali_get_s8_item(varbuf, len, "absolute_power_wf0_5300",
+			     &cali_param->efuse_param.absolute_power_wf0_5300);
+	aml_cali_get_s8_item(varbuf, len, "absolute_power_wf0_5530",
+			     &cali_param->efuse_param.absolute_power_wf0_5530);
+	aml_cali_get_s8_item(varbuf, len, "absolute_power_wf0_5660",
+			     &cali_param->efuse_param.absolute_power_wf0_5660);
+	aml_cali_get_s8_item(varbuf, len, "absolute_power_wf0_5780",
+			     &cali_param->efuse_param.absolute_power_wf0_5780);
+
+	aml_cali_get_s8_item(varbuf, len, "offset_power_wf0_2g_l",
+			     &cali_param->efuse_param.offset_power_wf0_2g_l);
+	aml_cali_get_s8_item(varbuf, len, "offset_power_wf0_2g_m",
+			     &cali_param->efuse_param.offset_power_wf0_2g_m);
+	aml_cali_get_s8_item(varbuf, len, "offset_power_wf0_2g_h",
+			     &cali_param->efuse_param.offset_power_wf0_2g_h);
+	aml_cali_get_s8_item(varbuf, len, "offset_power_wf0_5200",
+			     &cali_param->efuse_param.offset_power_wf0_5200);
+	aml_cali_get_s8_item(varbuf, len, "offset_power_wf0_5300",
+			     &cali_param->efuse_param.offset_power_wf0_5300);
+	aml_cali_get_s8_item(varbuf, len, "offset_power_wf0_5530",
+			     &cali_param->efuse_param.offset_power_wf0_5530);
+	aml_cali_get_s8_item(varbuf, len, "offset_power_wf0_5660",
+			     &cali_param->efuse_param.offset_power_wf0_5660);
+	aml_cali_get_s8_item(varbuf, len, "offset_power_wf0_5780",
+			     &cali_param->efuse_param.offset_power_wf0_5780);
+
+	aml_cali_get_s8_item(varbuf, len, "second_offset_power_wf0_2g_l",
+			     &cali_param->efuse_param.second_offset_power_wf0_2g_l);
+	aml_cali_get_s8_item(varbuf, len, "second_offset_power_wf0_2g_m",
+			     &cali_param->efuse_param.second_offset_power_wf0_2g_m);
+	aml_cali_get_s8_item(varbuf, len, "second_offset_power_wf0_2g_h",
+			     &cali_param->efuse_param.second_offset_power_wf0_2g_h);
+	aml_cali_get_s8_item(varbuf, len, "second_offset_power_wf0_5200",
+			     &cali_param->efuse_param.second_offset_power_wf0_5200);
+	aml_cali_get_s8_item(varbuf, len, "second_offset_power_wf0_5300",
+			     &cali_param->efuse_param.second_offset_power_wf0_5300);
+	aml_cali_get_s8_item(varbuf, len, "second_offset_power_wf0_5530",
+			     &cali_param->efuse_param.second_offset_power_wf0_5530);
+	aml_cali_get_s8_item(varbuf, len, "second_offset_power_wf0_5660",
+			     &cali_param->efuse_param.second_offset_power_wf0_5660);
+	aml_cali_get_s8_item(varbuf, len, "second_offset_power_wf0_5780",
+			     &cali_param->efuse_param.second_offset_power_wf0_5780);
+
+	aml_cali_get_s8_item(varbuf, len, "txt_shift_value_wf0_2g_l",
+			     &cali_param->efuse_param.txt_shift_value_wf0_2g_l);
+	aml_cali_get_s8_item(varbuf, len, "txt_shift_value_wf0_2g_m",
+			     &cali_param->efuse_param.txt_shift_value_wf0_2g_m);
+	aml_cali_get_s8_item(varbuf, len, "txt_shift_value_wf0_2g_h",
+			     &cali_param->efuse_param.txt_shift_value_wf0_2g_h);
+	aml_cali_get_s8_item(varbuf, len, "txt_shift_value_wf0_5200",
+			     &cali_param->efuse_param.txt_shift_value_wf0_5200);
+	aml_cali_get_s8_item(varbuf, len, "txt_shift_value_wf0_5300",
+			     &cali_param->efuse_param.txt_shift_value_wf0_5300);
+	aml_cali_get_s8_item(varbuf, len, "txt_shift_value_wf0_5530",
+			     &cali_param->efuse_param.txt_shift_value_wf0_5530);
+	aml_cali_get_s8_item(varbuf, len, "txt_shift_value_wf0_5660",
+			     &cali_param->efuse_param.txt_shift_value_wf0_5660);
+	aml_cali_get_s8_item(varbuf, len, "txt_shift_value_wf0_5780",
+			     &cali_param->efuse_param.txt_shift_value_wf0_5780);
+
+	aml_cali_get_s8_item(varbuf, len, "xosc_ctune_vld",
+			     &cali_param->efuse_param.xosc_ctune_vld0);
+	aml_cali_get_s8_item(varbuf, len, "xosc_ctune",
+			     &cali_param->efuse_param.xosc_ctune);
+
+	aml_cali_get_s8_item(varbuf, len, "pmu_efuse_en",
+			     &cali_param->efuse_param.pmu_efuse_en);
+
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_bucka_efuse_trim_i_osc",
+			     &cali_param->efuse_param.rg_pmu_bucka_efuse_trim_i_osc);
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_bucka_rsv3",
+			     &cali_param->efuse_param.rg_pmu_bucka_rsv3);
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_buckd_efuse_trim_i_osc",
+			     &cali_param->efuse_param.rg_pmu_buckd_efuse_trim_i_osc);
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_buckd_efuse_trim_offset_vref",
+			     &cali_param->efuse_param.rg_pmu_buckd_efuse_trim_offset_vref);
+	aml_cali_get_s8_item(varbuf, len, "rg_aoldo_vosel",
+			     &cali_param->efuse_param.rg_aoldo_vosel);
+	aml_cali_get_s8_item(varbuf, len, "rg_strup_rsva",
+			     &cali_param->efuse_param.rg_strup_rsva);
+	aml_cali_get_s8_item(varbuf, len, "rg_ao_hifldo_vosel",
+			     &cali_param->efuse_param.rg_ao_hifldo_vosel);
+	aml_cali_get_s8_item(varbuf, len, "rg_aldo_vo_adj",
+			     &cali_param->efuse_param.rg_aldo_vo_adj);
+	aml_cali_get_s8_item(varbuf, len, "rg_bg_tc_adj",
+			     &cali_param->efuse_param.rg_bg_tc_adj);
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_32k_adj",
+			     &cali_param->efuse_param.rg_pmu_32k_adj);
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_bucka_efuse_trim_slp_csp",
+			     &cali_param->efuse_param.rg_pmu_bucka_efuse_trim_slp_csp);
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_bucka_efuse_trim_iref_vlreg",
+			     &cali_param->efuse_param.rg_pmu_bucka_efuse_trim_iref_vlreg);
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_bucka_efuse_trim_iref_vhreg",
+			     &cali_param->efuse_param.rg_pmu_bucka_efuse_trim_iref_vhreg);
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_buckd_ton_min_trim",
+			     &cali_param->efuse_param.rg_pmu_buckd_ton_min_trim);
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_buckd_cs_gain_ramp",
+			     &cali_param->efuse_param.rg_pmu_buckd_cs_gain_ramp);
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_buckd_vsel_vh",
+			     &cali_param->efuse_param.rg_pmu_buckd_vsel_vh);
+	aml_cali_get_s8_item(varbuf, len, "rg_pmu_buckd_capslp_ramp",
+			     &cali_param->efuse_param.rg_pmu_buckd_capslp_ramp);
+
+	aml_cali_get_s8_item(varbuf, len, "rf_vld0",
+			     &cali_param->efuse_param.rf_vld0);
+	aml_cali_get_s8_item(varbuf, len, "da_wf2g_tx_gaincal",
+			     &cali_param->efuse_param.da_wf2g_tx_gaincal);
+	aml_cali_get_s8_item(varbuf, len, "pwr2G_offset_dig_gain",
+			     &cali_param->efuse_param.pwr2G_offset_dig_gain);
+	aml_cali_get_s8_item(varbuf, len, "rf_vld1",
+			     &cali_param->efuse_param.rf_vld1);
+	aml_cali_get_s8_item(varbuf, len, "da_wf5g_tx_gaincal",
+			     &cali_param->efuse_param.da_wf5g_tx_gaincal);
+	aml_cali_get_s8_item(varbuf, len, "pwr5G_offset_dig_gain",
+			     &cali_param->efuse_param.pwr5G_offset_dig_gain);
+	aml_cali_get_s8_item(varbuf, len, "sx_vld",
+			     &cali_param->efuse_param.sx_vld);
+	aml_cali_get_s8_item(varbuf, len, "sx_corner",
+			     &cali_param->efuse_param.sx_corner);
+}
+
+static void aml_update_rf_cali_efuse_param(struct aml_wifi *aml,
+					   struct aml_wifi_cali_param_ex *cali_param)
+{
+	cali_param->efuse_param.offset_power_wf0_2g_vld =
+		aml_read_efuse_domain(aml, PWR_1ST_VLD);
+	cali_param->efuse_param.offset_power_wf0_5g_vld =
+		aml_read_efuse_domain(aml, PWR_1ST_VLD);
+
+	cali_param->efuse_param.pwr_delta_wf0_customer_vld =
+		aml_read_efuse_domain(aml, PWR_2ND_VLD);
+
+	cali_param->efuse_param.offset_power_wf0_2g_l =
+		aml_read_efuse_domain(aml, PWR2G_L_1ST);
+	cali_param->efuse_param.offset_power_wf0_2g_m =
+		aml_read_efuse_domain(aml, PWR2G_M_1ST);
+	cali_param->efuse_param.offset_power_wf0_2g_h =
+		aml_read_efuse_domain(aml, PWR2G_H_1ST);
+
+	cali_param->efuse_param.offset_power_wf0_5200 =
+		aml_read_efuse_domain(aml, PWR5G_BAND0_1ST);
+	cali_param->efuse_param.offset_power_wf0_5300 =
+		aml_read_efuse_domain(aml, PWR5G_BAND1_1ST);
+	cali_param->efuse_param.offset_power_wf0_5530 =
+		aml_read_efuse_domain(aml, PWR5G_BAND2_1ST);
+	cali_param->efuse_param.offset_power_wf0_5660 =
+		aml_read_efuse_domain(aml, PWR5G_BAND3_1ST);
+	cali_param->efuse_param.offset_power_wf0_5780 =
+		aml_read_efuse_domain(aml, PWR5G_BAND4_1ST);
+
+	cali_param->efuse_param.second_offset_power_wf0_2g_l =
+		aml_read_efuse_domain(aml, PWR2G_L_2ND);
+	cali_param->efuse_param.second_offset_power_wf0_2g_m =
+		aml_read_efuse_domain(aml, PWR2G_M_2ND);
+	cali_param->efuse_param.second_offset_power_wf0_2g_h =
+		aml_read_efuse_domain(aml, PWR2G_H_2ND);
+
+	cali_param->efuse_param.second_offset_power_wf0_5200 =
+		aml_read_efuse_domain(aml, PWR5G_BAND0_2ND);
+	cali_param->efuse_param.second_offset_power_wf0_5300 =
+		aml_read_efuse_domain(aml, PWR5G_BAND1_2ND);
+	cali_param->efuse_param.second_offset_power_wf0_5530 =
+		aml_read_efuse_domain(aml, PWR5G_BAND2_2ND);
+	cali_param->efuse_param.second_offset_power_wf0_5660 =
+		aml_read_efuse_domain(aml, PWR5G_BAND3_2ND);
+	cali_param->efuse_param.second_offset_power_wf0_5780 =
+		aml_read_efuse_domain(aml, PWR5G_BAND4_2ND);
+
+	if (aml_read_efuse_domain(aml, PWR_SHIFT_VLD)) {
+		cali_param->efuse_param.txt_shift_value_wf0_2g_l =
+			aml_read_efuse_domain(aml, PWR_SHIFT2G_L);
+		cali_param->efuse_param.txt_shift_value_wf0_2g_m =
+			aml_read_efuse_domain(aml, PWR_SHIFT2G_M);
+		cali_param->efuse_param.txt_shift_value_wf0_2g_h =
+			aml_read_efuse_domain(aml, PWR_SHIFT2G_H);
+
+		cali_param->efuse_param.txt_shift_value_wf0_5200 =
+			aml_read_efuse_domain(aml, PWR_SHIFT5G_BAND0);
+		cali_param->efuse_param.txt_shift_value_wf0_5300 =
+			aml_read_efuse_domain(aml, PWR_SHIFT5G_BAND1);
+		cali_param->efuse_param.txt_shift_value_wf0_5530 =
+			aml_read_efuse_domain(aml, PWR_SHIFT5G_BAND2);
+		cali_param->efuse_param.txt_shift_value_wf0_5660 =
+			aml_read_efuse_domain(aml, PWR_SHIFT5G_BAND3);
+		cali_param->efuse_param.txt_shift_value_wf0_5780 =
+			aml_read_efuse_domain(aml, PWR_SHIFT5G_BAND4);
+	}
+
+	cali_param->efuse_param.rf_vld0 =
+		aml_read_efuse_domain(aml, RF_VLD0);
+	cali_param->efuse_param.da_wf2g_tx_gaincal =
+		aml_read_efuse_domain(aml, DA_WF2G_TX_GAINCAL);
+	cali_param->efuse_param.pwr2G_offset_dig_gain =
+		aml_read_efuse_domain(aml, PWR2G_OFFSET_DIG_GAIN);
+	cali_param->efuse_param.rf_vld1 =
+		aml_read_efuse_domain(aml, RF_VLD1);
+	cali_param->efuse_param.da_wf5g_tx_gaincal =
+		aml_read_efuse_domain(aml, DA_WF5G_TX_GAINCAL);
+	cali_param->efuse_param.pwr5G_offset_dig_gain =
+		aml_read_efuse_domain(aml, PWR5G_OFFSET_DIG_GAIN);
+	cali_param->efuse_param.sx_vld =
+		aml_read_efuse_domain(aml, SX_VLD);
+	cali_param->efuse_param.sx_corner =
+		aml_read_efuse_domain(aml, SX_CORNER);
+
+	cali_param->efuse_param.xosc_ctune_vld0 =
+		aml_read_efuse_domain(aml, XOSC_CTUNE_VLD0);
+	cali_param->efuse_param.xosc_ctune =
+		aml_read_efuse_domain(aml, XOSC_CTUNE);
+	cali_param->efuse_param.xosc_ctune_vld1 =
+		aml_read_efuse_domain(aml, XOSC_CTUNE_VLD1);
+	cali_param->efuse_param.xosc_ctune_2nd =
+		aml_read_efuse_domain(aml, XOSC_CTUNE_DELTA);
+}
+
+static void aml_parse_cali_param(struct aml_wifi *aml,
+				 char *varbuf, int len,
+				 struct aml_wifi_cali_param_ex *cali_param)
+{
+	aml_cali_get_s8_item(varbuf, len, "version", &cali_param->version);
+	aml_cali_get_s16_item(varbuf, len, "cali_config", &cali_param->cali_config);
+	aml_cali_get_s8_item(varbuf, len, "freq_offset", &cali_param->freq_offset);
+	aml_cali_get_s8_item(varbuf, len, "htemp_freq_offset",
+			     &cali_param->htemp_freq_offset);
+	aml_cali_get_s8_item(varbuf, len, "tssi_2g_offset",
+			     &cali_param->tssi_2g_offset);
+	aml_cali_get_s8_item(varbuf, len, "tssi_5g_offset_5200",
+			     &cali_param->tssi_5g_offset[0]);
+	aml_cali_get_s8_item(varbuf, len, "tssi_5g_offset_5400",
+			     &cali_param->tssi_5g_offset[1]);
+	aml_cali_get_s8_item(varbuf, len, "tssi_5g_offset_5600",
+			     &cali_param->tssi_5g_offset[2]);
+	aml_cali_get_s8_item(varbuf, len, "tssi_5g_offset_5800",
+			     &cali_param->tssi_5g_offset[3]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_spur_rmen",
+			     &cali_param->wf2g_spur_rmen);
+	aml_cali_get_s16_item(varbuf, len, "spur_freq", &cali_param->spur_freq);
+
+	aml_parse_tx_power_param(varbuf, len, cali_param);
+
+	aml_parse_efuse_param(varbuf, len, cali_param);
+
+	if (cali_param->efuse_param.customer_efuse_en)
+		aml_update_rf_cali_efuse_param(aml, cali_param);
+
+	cali_param->efuse_param.xosc_ctune_ft_vld =
+		aml_read_efuse_domain(aml, XOSC_CTUNE_FT_VLD);
+	cali_param->efuse_param.xosc_ctune_ft =
+		aml_read_efuse_domain(aml, XOSC_CTUNE_FT);
+}
+
+static void aml_parse_customer_cfg_param(char *varbuf, int len,
+					 struct aml_wifi_cali_customer_cfg *cus_cfg)
+{
+	aml_cali_get_s8_item(varbuf, len, "sbt_flag", &cus_cfg->sbt_flag);
+	aml_cali_get_s8_item(varbuf, len, "sbt_power_limit",
+			     &cus_cfg->sbt_power_limit);
+	aml_cali_get_s8_item(varbuf, len, "sbt_coner_limit",
+			     &cus_cfg->sbt_coner_limit);
+	aml_cali_get_s8_item(varbuf, len, "sbt_module_loss",
+			     &cus_cfg->sbt_module_loss);
+	aml_cali_get_s8_item(varbuf, len, "sbt_power_variation",
+			     &cus_cfg->sbt_power_variation);
+}
+
+static void aml_parse_regdom_param(char *varbuf, int len,
+				   struct aml_wifi_regdom_pwr_limit_tbl *regdomain_param)
+{
+	aml_cali_get_s8_item(varbuf, len, "version", &regdomain_param->version);
+	aml_cali_get_s8_item(varbuf, len, "country_pwr_limit_en",
+			     &regdomain_param->country_pwr_limit_en);
+
+	if (regdomain_param->country_pwr_limit_en != 1)
+		return;
+
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch1_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[0][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch1_dsss",
+			     &regdomain_param->wf2g_dsss_limit[0][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch2_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[1][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch2_dsss",
+			     &regdomain_param->wf2g_dsss_limit[1][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch3_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[2][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch3_dsss",
+			     &regdomain_param->wf2g_dsss_limit[2][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch4_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[3][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch4_dsss",
+			     &regdomain_param->wf2g_dsss_limit[3][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch5_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[4][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch5_dsss",
+			     &regdomain_param->wf2g_dsss_limit[4][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch6_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[5][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch6_dsss",
+			     &regdomain_param->wf2g_dsss_limit[5][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch7_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[6][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch7_dsss",
+			     &regdomain_param->wf2g_dsss_limit[6][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch8_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[7][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch8_dsss",
+			     &regdomain_param->wf2g_dsss_limit[7][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch9_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[8][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch9_dsss",
+			     &regdomain_param->wf2g_dsss_limit[8][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch10_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[9][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch10_dsss",
+			     &regdomain_param->wf2g_dsss_limit[9][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch11_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[10][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch11_dsss",
+			     &regdomain_param->wf2g_dsss_limit[10][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch12_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[11][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch12_dsss",
+			     &regdomain_param->wf2g_dsss_limit[11][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch13_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[12][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch13_dsss",
+			     &regdomain_param->wf2g_dsss_limit[12][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch14_ofdm",
+			     &regdomain_param->wf2g_ofdm_limit[13][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf2g_ch14_dsss",
+			     &regdomain_param->wf2g_dsss_limit[13][0]);
+
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch36",
+			     &regdomain_param->wf5g_bw20_band0[0][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch40",
+			     &regdomain_param->wf5g_bw20_band0[1][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch44",
+			     &regdomain_param->wf5g_bw20_band0[2][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch48",
+			     &regdomain_param->wf5g_bw20_band0[3][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch52",
+			     &regdomain_param->wf5g_bw20_band0[4][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch56",
+			     &regdomain_param->wf5g_bw20_band0[5][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch60",
+			     &regdomain_param->wf5g_bw20_band0[6][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch64",
+			     &regdomain_param->wf5g_bw20_band0[7][0]);
+
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch100",
+			     &regdomain_param->wf5g_bw20_band1[0][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch104",
+			     &regdomain_param->wf5g_bw20_band1[1][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch108",
+			     &regdomain_param->wf5g_bw20_band1[2][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch112",
+			     &regdomain_param->wf5g_bw20_band1[3][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch116",
+			     &regdomain_param->wf5g_bw20_band1[4][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch120",
+			     &regdomain_param->wf5g_bw20_band1[5][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch124",
+			     &regdomain_param->wf5g_bw20_band1[6][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch128",
+			     &regdomain_param->wf5g_bw20_band1[7][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch132",
+			     &regdomain_param->wf5g_bw20_band1[8][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch136",
+			     &regdomain_param->wf5g_bw20_band1[9][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch140",
+			     &regdomain_param->wf5g_bw20_band1[10][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch144",
+			     &regdomain_param->wf5g_bw20_band1[11][0]);
+
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch149",
+			     &regdomain_param->wf5g_bw20_band2[0][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch153",
+			     &regdomain_param->wf5g_bw20_band2[1][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch157",
+			     &regdomain_param->wf5g_bw20_band2[2][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch161",
+			     &regdomain_param->wf5g_bw20_band2[3][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch165",
+			     &regdomain_param->wf5g_bw20_band2[4][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch169",
+			     &regdomain_param->wf5g_bw20_band2[5][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch173",
+			     &regdomain_param->wf5g_bw20_band2[6][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch177",
+			     &regdomain_param->wf5g_bw20_band2[7][0]);
+
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch38",
+			     &regdomain_param->wf5g_bw40_band0[0][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch46",
+			     &regdomain_param->wf5g_bw40_band0[1][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch54",
+			     &regdomain_param->wf5g_bw40_band0[2][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch62",
+			     &regdomain_param->wf5g_bw40_band0[3][0]);
+
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch102",
+			     &regdomain_param->wf5g_bw40_band1[0][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch110",
+			     &regdomain_param->wf5g_bw40_band1[1][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch118",
+			     &regdomain_param->wf5g_bw40_band1[2][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch126",
+			     &regdomain_param->wf5g_bw40_band1[3][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch134",
+			     &regdomain_param->wf5g_bw40_band1[4][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch142",
+			     &regdomain_param->wf5g_bw40_band1[5][0]);
+
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch151",
+			     &regdomain_param->wf5g_bw40_band2[0][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch159",
+			     &regdomain_param->wf5g_bw40_band2[1][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch167",
+			     &regdomain_param->wf5g_bw40_band2[2][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch175",
+			     &regdomain_param->wf5g_bw40_band2[3][0]);
+
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch42",
+			     &regdomain_param->wf5g_bw80_band0[0][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch58",
+			     &regdomain_param->wf5g_bw80_band0[1][0]);
+
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch106",
+			     &regdomain_param->wf5g_bw80_band1[0][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch122",
+			     &regdomain_param->wf5g_bw80_band1[1][0]);
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch138",
+			     &regdomain_param->wf5g_bw80_band1[2][0]);
+
+	aml_cali_get_s8_item(varbuf, len, "wf5g_ch155",
+			     &regdomain_param->wf5g_bw80_band2[0][0]);
+}
+
+static char *aml_cali_read_txt(struct aml_wifi *aml, const char *name,
+			       int *size)
+{
+	const struct firmware *fw;
+	char filename[AML_WIFI_FW_PATH_LEN];
+	bool retry = false;
+	char *buf;
+	int error;
+
+	if (aml->hif->board) {
+		snprintf(filename, sizeof(filename), "%s/%s/%s",
+			 AML_WIFI_FW_DIR, aml->hif->board, name);
+		retry = true;
+	} else {
+		snprintf(filename, sizeof(filename), "%s/%s", AML_WIFI_FW_DIR, name);
+	}
+
+	error = request_firmware(&fw, filename, aml->hif->dev);
+	if (retry && error) {
+		snprintf(filename, sizeof(filename), "%s/%s", AML_WIFI_FW_DIR, name);
+		error = request_firmware(&fw, filename, aml->hif->dev);
+	}
+	if (error)
+		return NULL;
+
+	buf = kzalloc(fw->size + 1, GFP_KERNEL);
+	if (buf) {
+		*size = fw->size;
+		memcpy(buf, fw->data, fw->size);
+	} else {
+		*size = 0;
+	}
+	release_firmware(fw);
+
+	return buf;
+}
+
+static void aml_get_customer_cfg_param(struct aml_wifi *aml,
+				       struct aml_wifi_cali_customer_cfg *cus_cfg)
+{
+	char *buf;
+	char filename[AML_WIFI_FW_PATH_LEN];
+	int size = 0, len;
+
+	scnprintf(filename, sizeof(filename), "%s_cfg.txt",
+		  aml->hif->firmware_name);
+
+	buf = aml_cali_read_txt(aml, filename, &size);
+	if (!buf) {
+		dev_dbg(aml->hif->dev, "failed to request firmware %s\n", filename);
+		return;
+	}
+
+	len = aml_cali_process_content(buf, size);
+	aml_parse_customer_cfg_param(buf, len, cus_cfg);
+
+	kfree(buf);
+}
+
+static bool aml_get_cali_param(struct aml_wifi *aml, struct aml_wifi_cali_param_ex *cali_param)
+{
+	char *buf;
+	char filename[AML_WIFI_FW_PATH_LEN];
+	int size = 0, len;
+
+	scnprintf(filename, sizeof(filename), "%s_rf.txt",
+		  aml->hif->firmware_name);
+
+	buf = aml_cali_read_txt(aml, filename, &size);
+	if (!buf) {
+		dev_err(aml->hif->dev, "failed to request firmware %s\n", filename);
+		return false;
+	}
+
+	len = aml_cali_process_content(buf, size);
+	aml_parse_cali_param(aml, buf, len, cali_param);
+	kfree(buf);
+
+	if (cali_param->version != AML_WIFI_CALI_VERSION) {
+		dev_err(aml->hif->dev, "%s out of date\n", filename);
+		return false;
+	}
+
+	return true;
+}
+
+static bool aml_get_regdom_tbl(struct aml_wifi *aml,
+			       struct aml_wifi_regdom_pwr_limit_tbl *regdom_param)
+{
+	char *buf;
+	char filename[AML_WIFI_FW_PATH_LEN];
+	int size = 0, len;
+
+	scnprintf(filename, sizeof(filename), "%s_country_pwr_limit.txt",
+		  aml->hif->firmware_name);
+
+	buf = aml_cali_read_txt(aml, filename, &size);
+	if (!buf) {
+		dev_err(aml->hif->dev, "failed to request firmware %s\n", filename);
+		return false;
+	}
+
+	len = aml_cali_process_content(buf, size);
+	aml_parse_regdom_param(buf, len, regdom_param);
+	kfree(buf);
+
+	if (regdom_param->version != AML_WIFI_REGDOM_VERSION) {
+		dev_err(aml->hif->dev, "%s out of date\n", filename);
+		return false;
+	}
+
+	return true;
+}
+
+static void aml_get_regdom_cfg(struct aml_wifi *aml,
+			       struct aml_wifi_regdom_pwr_limit_cfg *p_regdom_param,
+			       int regdom_idx)
+{
+	u32 i;
+	bool use_tbl = aml->regdom_tbl.country_pwr_limit_en == 1 &&
+		       regdom_idx > 0;
+
+	for (i = 0; i < AML_WIFI_2G_CHANNELS_NUM; i++) {
+		p_regdom_param->wf2g_ofdm_limit[i] =
+			use_tbl ?
+			aml->regdom_tbl.wf2g_ofdm_limit[i][regdom_idx - 1] :
+			AML_WIFI_CERT_GLOBAL_2G_PWR_LIMIT;
+		p_regdom_param->wf2g_dsss_limit[i] =
+			use_tbl ?
+			aml->regdom_tbl.wf2g_dsss_limit[i][regdom_idx - 1] :
+			AML_WIFI_CERT_GLOBAL_2G_PWR_LIMIT;
+
+		if (i >= AML_WIFI_CHAN_NUM_5G_BAND1_20M)
+			continue;
+		p_regdom_param->wf5g_bw20_band1[i] =
+			use_tbl ?
+			aml->regdom_tbl.wf5g_bw20_band1[i][regdom_idx - 1] :
+			AML_WIFI_CERT_GLOBAL_5G_PWR_LIMIT;
+
+		if (i >= AML_WIFI_CHAN_NUM_5G_BAND0_20M)
+			continue;
+		p_regdom_param->wf5g_bw20_band0[i] =
+			use_tbl ?
+			aml->regdom_tbl.wf5g_bw20_band0[i][regdom_idx - 1] :
+			AML_WIFI_CERT_GLOBAL_5G_PWR_LIMIT;
+		p_regdom_param->wf5g_bw20_band2[i] =
+			use_tbl ?
+			aml->regdom_tbl.wf5g_bw20_band2[i][regdom_idx - 1] :
+			AML_WIFI_CERT_GLOBAL_5G_PWR_LIMIT;
+
+		if (i >= AML_WIFI_CHAN_NUM_5G_BAND1_40M)
+			continue;
+		p_regdom_param->wf5g_bw40_band1[i] =
+			use_tbl ?
+			aml->regdom_tbl.wf5g_bw40_band1[i][regdom_idx - 1] :
+			AML_WIFI_CERT_GLOBAL_5G_PWR_LIMIT;
+
+		if (i >= AML_WIFI_CHAN_NUM_5G_BAND0_40M)
+			continue;
+		p_regdom_param->wf5g_bw40_band0[i] =
+			use_tbl ?
+			aml->regdom_tbl.wf5g_bw40_band0[i][regdom_idx - 1] :
+			AML_WIFI_CERT_GLOBAL_5G_PWR_LIMIT;
+		p_regdom_param->wf5g_bw40_band2[i] =
+			use_tbl ?
+			aml->regdom_tbl.wf5g_bw40_band2[i][regdom_idx - 1] :
+			AML_WIFI_CERT_GLOBAL_5G_PWR_LIMIT;
+
+		if (i >= AML_WIFI_CHAN_NUM_5G_BAND1_80M)
+			continue;
+		p_regdom_param->wf5g_bw80_band1[i] =
+			use_tbl ?
+			aml->regdom_tbl.wf5g_bw80_band1[i][regdom_idx - 1] :
+			AML_WIFI_CERT_GLOBAL_5G_PWR_LIMIT;
+		if (i >= AML_WIFI_CHAN_NUM_5G_BAND0_80M)
+			continue;
+		p_regdom_param->wf5g_bw80_band0[i] =
+			use_tbl ?
+			aml->regdom_tbl.wf5g_bw80_band0[i][regdom_idx - 1] :
+			AML_WIFI_CERT_GLOBAL_5G_PWR_LIMIT;
+		if (i >= AML_WIFI_CHAN_NUM_5G_BAND2_80M)
+			continue;
+		p_regdom_param->wf5g_bw80_band2[i] =
+			use_tbl ?
+			aml->regdom_tbl.wf5g_bw80_band2[i][regdom_idx - 1] :
+			AML_WIFI_CERT_GLOBAL_5G_PWR_LIMIT;
+	}
+}
+
+int aml_fw_cfg_cali_param(struct aml_wifi *aml)
+{
+	struct aml_wifi_cali_param_ex *cali_param;
+	struct aml_wifi_regdom_pwr_limit_tbl *regdom_tbl;
+	struct aml_wifi_cali_customer_cfg *cus_cfg;
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	struct aml_wifi_attr *attrs[AML_WIFI_ATTR_FW_ADDR + 1];
+	u32 fw_addr = 0;
+	int ret;
+
+	cali_param = kzalloc_obj(*cali_param);
+	regdom_tbl = kzalloc_obj(*regdom_tbl);
+	cus_cfg = kzalloc_obj(*cus_cfg);
+	if (!cali_param || !regdom_tbl || !cus_cfg) {
+		ret = -ENOMEM;
+		goto out;
+	}
+
+	aml_get_customer_cfg_param(aml, cus_cfg);
+	cali_param->sbt_info.sbt_flag = cus_cfg->sbt_flag;
+
+	if (!aml_get_cali_param(aml, cali_param)) {
+		ret = -EIO;
+		goto out;
+	}
+
+	if (!aml_get_regdom_tbl(aml, regdom_tbl)) {
+		ret = -EIO;
+		goto out;
+	}
+
+	if (!(cali_param->efuse_param.offset_power_wf0_2g_vld ||
+	      cali_param->efuse_param.pwr_delta_wf0_customer_vld)) {
+		u32 fix_txpwr = (1 << 31) | (40 & 0xff);
+
+		ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_FIX_TXPWR);
+		if (!ret) {
+			ret = -EINVAL;
+			goto out;
+		}
+		aml_msg_put_u32(req, sizeof(req), AML_WIFI_ATTR_FIX_TXPWR, fix_txpwr);
+		ret = aml_msg_xfer(aml, req, resp);
+		if (ret)
+			goto out;
+	}
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_GET_CALI_PARAM_EX);
+	if (!ret) {
+		ret = -EINVAL;
+		goto out;
+	}
+
+	ret = aml_msg_xfer(aml, req, resp);
+	if (ret)
+		goto out;
+
+	if (aml_msg_cmd(resp) != AML_WIFI_CMD_GET_CALI_PARAM_EX) {
+		ret = -EPROTO;
+		goto out;
+	}
+
+	ret = aml_msg_parse(attrs, AML_WIFI_ATTR_FW_ADDR, resp, sizeof(resp));
+	if (ret)
+		goto out;
+
+	if (attrs[AML_WIFI_ATTR_FW_ADDR])
+		fw_addr = aml_msg_attr_u32(attrs[AML_WIFI_ATTR_FW_ADDR]);
+	if (!fw_addr) {
+		ret = -EIO;
+		goto out;
+	}
+
+	ret = aml_hif_mem_write(aml->hif, cali_param, fw_addr, sizeof(*cali_param));
+	if (ret)
+		goto out;
+
+	memcpy(&aml->regdom_tbl, regdom_tbl, sizeof(*regdom_tbl));
+out:
+	kfree(cus_cfg);
+	kfree(regdom_tbl);
+	kfree(cali_param);
+
+	return ret;
+}
+
+int aml_fw_cfg_regdom_param(struct aml_wifi *aml, int regdom_idx)
+{
+	struct aml_wifi_regdom_pwr_limit_cfg regdom_param;
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	struct aml_wifi_attr *attrs[AML_WIFI_ATTR_FW_ADDR + 1];
+	u32 fw_addr = 0;
+	int ret;
+
+	aml_get_regdom_cfg(aml, &regdom_param, regdom_idx);
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_GET_REGDOM_PARAM);
+	if (!ret)
+		return -EINVAL;
+
+	ret = aml_msg_xfer(aml, req, resp);
+	if (ret)
+		return ret;
+
+	if (aml_msg_cmd(resp) != AML_WIFI_CMD_GET_REGDOM_PARAM)
+		return -EPROTO;
+
+	ret = aml_msg_parse(attrs, AML_WIFI_ATTR_FW_ADDR, resp, sizeof(resp));
+	if (ret)
+		return ret;
+
+	if (attrs[AML_WIFI_ATTR_FW_ADDR])
+		fw_addr = aml_msg_attr_u32(attrs[AML_WIFI_ATTR_FW_ADDR]);
+	if (!fw_addr)
+		return -EIO;
+
+	return aml_hif_mem_write(aml->hif, &regdom_param, fw_addr, sizeof(regdom_param));
+}
+
+void aml_reg_notifier(struct wiphy *wiphy, struct regulatory_request *request)
+{
+	struct ieee80211_hw *hw = wiphy_to_ieee80211_hw(wiphy);
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+	u8 regdom_idx = 0;
+	u32 i;
+	int ret;
+
+	for (i = 0; i < ARRAY_SIZE(aml_regdom_alpha2); i++) {
+		if (!memcmp(aml_regdom_alpha2[i].alpha2, request->alpha2, 2)) {
+			regdom_idx = aml_regdom_alpha2[i].regdom_idx;
+			break;
+		}
+	}
+
+	if (regdom_idx == aml->regdom_idx)
+		return;
+
+	ret = aml_fw_cfg_regdom_param(aml, regdom_idx);
+	if (ret) {
+		dev_err(aml->hif->dev,
+			"failed to apply regdom %u for %c%c: %d\n",
+			regdom_idx, request->alpha2[0],
+			request->alpha2[1], ret);
+		return;
+	}
+
+	aml->regdom_idx = regdom_idx;
+}
diff --git a/drivers/net/wireless/amlogic/w165x1/cmdevt.c b/drivers/net/wireless/amlogic/w165x1/cmdevt.c
new file mode 100644
index 000000000000..61cb6dac503f
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/cmdevt.c
@@ -0,0 +1,1357 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ */
+#include <linux/bitops.h>
+#include <linux/kernel.h>
+#include <linux/slab.h>
+#include <linux/string.h>
+
+#include <net/mac80211.h>
+
+#include "aml.h"
+#include "cmdevt.h"
+#include "hif.h"
+#include "msg.h"
+
+#define AML_CHAN_SWITCH_TIMEOUT_MS	200
+
+#define AML_WOWLAN_FILTER_ANY		BIT(1)
+#define AML_WOWLAN_FILTER_MAGIC_PACKET	BIT(2)
+#define AML_WOWLAN_FILTER_EAP_REQ		BIT(3)
+#define AML_WOWLAN_FILTER_4WAYHS		BIT(4)
+#define AML_WOWLAN_FILTER_DISCONNECT	BIT(5)
+#define AML_WOWLAN_FILTER_GTK_ERROR	BIT(6)
+
+#define AML_WOWLAN_PATTERN_SIZE		52
+#define AML_WOWLAN_PATTERN_MASK_SIZE	8
+
+#define AML_SUSPEND_ACK_TIMEOUT_MS	2000
+#define AML_RESUME_ACK_TIMEOUT_MS	2000
+#define AML_WOWLAN_EVENT_TIMEOUT_MS	200
+
+#define AML_MAC_FRAMETYPE_FILTER_CTRL_0		0xf7f878dc
+#define AML_FILTER_PROBE_REQ_EN			BIT(4)
+
+#define AML_MAC_LOCAL_ADDRLO0			0xf7f86080
+#define AML_MAC_LOCAL_ADDRHI0			0xf7f86084
+#define AML_MAC_LOCAL_ADDRLN(vid)		(AML_MAC_LOCAL_ADDRLO0 + (vid) * 8)
+#define AML_MAC_LOCAL_ADDRHN(vid)		(AML_MAC_LOCAL_ADDRHI0 + (vid) * 8)
+#define AML_MAC_BSSIDLO_N(vid)			(0xf7f860a0 + (vid) * 8)
+#define AML_MAC_BSSIDHI_N(vid)			(0xf7f860a4 + (vid) * 8)
+
+struct aml_wowlan_vif {
+	struct ieee80211_vif *vif;
+	u8 vid;
+	bool ap;
+};
+
+static void aml_wowlan_find_vif(void *data, u8 *mac, struct ieee80211_vif *vif)
+{
+	struct aml_wowlan_vif *ctx = data;
+
+	if (vif->type == NL80211_IFTYPE_AP)
+		ctx->ap = true;
+	if (!ctx->vif && vif->type == NL80211_IFTYPE_STATION) {
+		ctx->vif = vif;
+		ctx->vid = aml_wifi_vif_from_mac80211(vif)->vid;
+	}
+}
+
+static void aml_wowlan_mask(u8 *bits, const u8 *mask, u8 len)
+{
+	int i;
+
+	for (i = 0; i < len && i < AML_WOWLAN_PATTERN_MASK_SIZE * BITS_PER_BYTE; i++)
+		if (mask[i])
+			bits[i / BITS_PER_BYTE] |= BIT(i % BITS_PER_BYTE);
+}
+
+static int aml_add_pattern(struct aml_wifi *aml, u8 vid,
+			   const struct cfg80211_pkt_pattern *pattern, u8 id)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	u8 mask[AML_WOWLAN_PATTERN_MASK_SIZE] = { 0 };
+
+	if (!aml_msg_init(req, sizeof(req), AML_WIFI_CMD_ADD_PATTERN))
+		return -EINVAL;
+
+	aml_wowlan_mask(mask, pattern->mask, pattern->pattern_len);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_PATTERN_OFFSET, 0);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_PATTERN_LEN,
+		       pattern->pattern_len);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_PATTERN_ID, id);
+	aml_msg_put_attr(req, sizeof(req), AML_WIFI_ATTR_PATTERN_MASK, mask,
+			 sizeof(mask));
+	aml_msg_put_attr(req, sizeof(req), AML_WIFI_ATTR_PATTERN_DATA,
+			 pattern->pattern, pattern->pattern_len);
+
+	return aml_msg_xfer(aml, req, resp);
+}
+
+static u32 aml_wowlan_filters(const struct cfg80211_wowlan *wowlan)
+{
+	u32 filters = 0;
+
+	if (wowlan->any)
+		filters |= AML_WOWLAN_FILTER_ANY;
+	if (wowlan->magic_pkt)
+		filters |= AML_WOWLAN_FILTER_MAGIC_PACKET;
+	if (wowlan->gtk_rekey_failure)
+		filters |= AML_WOWLAN_FILTER_GTK_ERROR;
+	if (wowlan->eap_identity_req)
+		filters |= AML_WOWLAN_FILTER_EAP_REQ;
+	if (wowlan->four_way_handshake)
+		filters |= AML_WOWLAN_FILTER_4WAYHS;
+	if (wowlan->disconnect)
+		filters |= AML_WOWLAN_FILTER_DISCONNECT;
+
+	return filters;
+}
+
+static int aml_send_pm(struct aml_wifi *aml, u8 vid, bool enable,
+		       bool wowlan, u32 filters, u64 pn)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SUSPEND);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_SUSPEND_ENABLE,
+		       enable ? 1 : 0);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_SUSPEND_WOWLAN,
+		       wowlan ? 1 : 0);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_SUSPEND_DEEPSLEEP, 0);
+	aml_msg_put_u32(req, sizeof(req), AML_WIFI_ATTR_SUSPEND_FILTERS,
+			filters);
+	if (enable)
+		aml_msg_put_attr(req, sizeof(req), AML_WIFI_ATTR_SUSPEND_PN,
+				 &pn, sizeof(pn));
+
+	return aml_msg_xfer(aml, req, resp);
+}
+
+int aml_cmd_set_ps(struct aml_wifi *aml, u8 vid, bool enable)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_POWER_SAVE);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_PS_MODE,
+		       enable ? AML_WIFI_PS_DOZE : AML_WIFI_PS_ACTIVE);
+
+	return aml_msg_xfer(aml, req, resp);
+}
+
+static void aml_report_wowlan_wakeup(struct aml_wifi *aml)
+{
+	struct cfg80211_wowlan_wakeup wakeup = {
+		.pattern_idx = -1,
+	};
+	bool report = aml->wowlan_wake_valid;
+
+	aml->wowlan_wake_valid = false;
+	if (!report || !aml->wowlan_vif) {
+		aml->wowlan_vif = NULL;
+		return;
+	}
+
+	switch (aml->wowlan_wake_reason) {
+	case AML_WOWLAN_WAKE_MAGIC_PACKET:
+		wakeup.magic_pkt = true;
+		break;
+	case AML_WOWLAN_WAKE_UNCAST_PACKET:
+	case AML_WOWLAN_WAKE_PATTERN_PACKET:
+		wakeup.pattern_idx = 0;
+		break;
+	case AML_WOWLAN_WAKE_AP_DEAUTH:
+	case AML_WOWLAN_WAKE_AP_LOST:
+		wakeup.disconnect = true;
+		break;
+	case AML_WOWLAN_WAKE_KEY_CHANGE:
+		wakeup.four_way_handshake = true;
+		break;
+	case AML_WOWLAN_WAKE_MDNS:
+	case AML_WOWLAN_WAKE_NDO:
+	case AML_WOWLAN_WAKE_AP_FOUND:
+	case AML_WOWLAN_WAKE_AP_NO_INTERNET:
+		break;
+	default:
+		aml->wowlan_vif = NULL;
+		return;
+	}
+
+	ieee80211_report_wowlan_wakeup(aml->wowlan_vif, &wakeup, GFP_KERNEL);
+	aml->wowlan_vif = NULL;
+}
+
+int aml_cmd_suspend(struct aml_wifi *aml, struct cfg80211_wowlan *wowlan)
+{
+	struct aml_wifi_hif *hif = aml->hif;
+	struct aml_wowlan_vif ctx = { };
+	unsigned long timeout;
+	bool is_wowlan = !!wowlan;
+	u64 pn = 0;
+	int ret;
+
+	if (!aml->fw_dl_done)
+		return 0;
+
+	if (!aml_hif_can_wowlan(hif))
+		return 0;
+
+	cancel_delayed_work_sync(&aml->tx_retry_work);
+
+	ieee80211_iterate_active_interfaces_atomic(aml->hw,
+						   IEEE80211_IFACE_ITER_RESUME_ALL,
+						   aml_wowlan_find_vif, &ctx);
+
+	if (is_wowlan && (!ctx.vif || ctx.ap))
+		return 1;
+
+	if (!ctx.vif && !is_wowlan)
+		return aml_hif_suspend(hif, false);
+
+	aml->wowlan_vif = ctx.vif;
+	aml->wowlan_vid = ctx.vid;
+	aml->wowlan_wake_valid = false;
+	aml->wowlan_active = is_wowlan;
+	aml->fw_suspended = false;
+	reinit_completion(&aml->wowlan_event);
+
+	if (is_wowlan && ctx.vif) {
+		struct aml_wifi_vif *avif =
+			aml_wifi_vif_from_mac80211(ctx.vif);
+		int i;
+
+		ret = aml_fw_load_offload(aml);
+		if (ret) {
+			dev_err(hif->dev,
+				"failed to download wowlan offload: %d\n", ret);
+			aml->wowlan_vif = NULL;
+			aml->wowlan_active = false;
+			return -EIO;
+		}
+
+		pn = avif->txpn;
+		for (i = 0; i < wowlan->n_patterns; i++) {
+			const struct cfg80211_pkt_pattern *p =
+				&wowlan->patterns[i];
+
+			if (!p->pattern_len || p->pattern_len >
+			    AML_WOWLAN_PATTERN_SIZE)
+				continue;
+			aml_add_pattern(aml, ctx.vid, p, i);
+		}
+	}
+
+	reinit_completion(&aml->suspend_ack);
+	ret = aml_send_pm(aml, ctx.vid, true, is_wowlan,
+			  is_wowlan ? aml_wowlan_filters(wowlan) : 0, pn);
+	if (ret) {
+		aml->wowlan_vif = NULL;
+		aml->wowlan_active = false;
+		return -EIO;
+	}
+
+	timeout = wait_for_completion_timeout(&aml->suspend_ack,
+					      msecs_to_jiffies(AML_SUSPEND_ACK_TIMEOUT_MS));
+	if (!timeout && !aml->removed) {
+		dev_err(hif->dev, "fw suspend ack timeout\n");
+		aml_send_pm(aml, ctx.vid, false, false, 0, 0);
+		aml->wowlan_vif = NULL;
+		aml->wowlan_active = false;
+		return -EIO;
+	}
+
+	aml->fw_suspended = true;
+
+	ret = aml_hif_suspend(hif, is_wowlan);
+	if (ret) {
+		dev_err(hif->dev, "failed to suspend hif: %d\n", ret);
+		aml_send_pm(aml, ctx.vid, false, false, 0, 0);
+		aml->wowlan_vif = NULL;
+		aml->wowlan_active = false;
+		aml->fw_suspended = false;
+		return ret;
+	}
+
+	dev_dbg(hif->dev, "fw suspended, wowlan %d vid %u filters 0x%x\n",
+		is_wowlan, ctx.vid, is_wowlan ? aml_wowlan_filters(wowlan) : 0);
+	return 0;
+}
+
+int aml_cmd_resume(struct aml_wifi *aml)
+{
+	struct aml_wifi_hif *hif = aml->hif;
+	unsigned long timeout;
+	int ret;
+
+	if (!aml->fw_dl_done)
+		return 0;
+
+	if (!aml_hif_can_wowlan(hif))
+		return 0;
+
+	ret = aml_hif_resume(hif);
+	if (ret) {
+		dev_err(hif->dev, "failed to resume hif: %d\n", ret);
+		aml->wowlan_vif = NULL;
+		aml->wowlan_active = false;
+		aml->fw_suspended = false;
+		return 1;
+	}
+
+	if (aml->fw_suspended) {
+		reinit_completion(&aml->resume_ack);
+		ret = aml_send_pm(aml, aml->wowlan_vid, false, false, 0, 0);
+		if (ret) {
+			aml->wowlan_vif = NULL;
+			aml->wowlan_active = false;
+			aml->fw_suspended = false;
+			return 1;
+		}
+
+		timeout = wait_for_completion_timeout(&aml->resume_ack,
+						      msecs_to_jiffies(AML_RESUME_ACK_TIMEOUT_MS));
+		if (!timeout && !aml->removed)
+			dev_warn(hif->dev, "fw resume ack timeout\n");
+	}
+	aml->fw_suspended = false;
+
+	if (aml->wowlan_active) {
+		wait_for_completion_timeout(&aml->wowlan_event,
+					    msecs_to_jiffies(AML_WOWLAN_EVENT_TIMEOUT_MS));
+		aml->wowlan_active = false;
+	}
+
+	aml_report_wowlan_wakeup(aml);
+
+	if (aml->wq && !aml->removed)
+		queue_work(aml->wq, &aml->tx_work);
+	return 0;
+}
+
+int aml_cmd_mcc_init(struct aml_wifi *aml)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_MCC_PARAM);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_SUBCMD,
+		       AML_WIFI_MCC_SUBCMD_GET_CHAN_CMD_BUFFER);
+	return aml_msg_xfer(aml, req, resp);
+}
+
+int aml_cmd_get_fw_capa(struct aml_wifi *aml)
+{
+	struct device *dev = aml->hif->dev;
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	struct aml_wifi_attr *attrs[NUM_AML_WIFI_CAPA_FLAGS];
+	u32 n = 0;
+	int i, ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_GET_FW_CAPA);
+	if (!ret)
+		return -EINVAL;
+
+	ret = aml_msg_xfer(aml, req, resp);
+	if (ret)
+		return ret;
+
+	if (aml_msg_cmd(resp) != AML_WIFI_CMD_GET_FW_CAPA) {
+		dev_warn(dev, "fw capa: unexpected response cmd=%u\n", aml_msg_cmd(resp));
+		return -EPROTO;
+	}
+
+	ret = aml_msg_parse(attrs, NUM_AML_WIFI_CAPA_FLAGS - 1, resp, sizeof(resp));
+	if (ret) {
+		dev_warn(dev, "fw capa: invalid response len=%u: %d\n", aml_msg_len(resp), ret);
+		return ret;
+	}
+
+	bitmap_zero(aml->fw_caps, NUM_AML_WIFI_CAPA_FLAGS);
+	for (i = 0; i < NUM_AML_WIFI_CAPA_FLAGS; i++) {
+		if (!attrs[i])
+			continue;
+		if (aml_msg_attr_len(attrs[i]) && !aml_msg_attr_u8(attrs[i]))
+			continue;
+
+		__set_bit(i, aml->fw_caps);
+		n++;
+	}
+
+	aml->fw_caps_valid = true;
+	return 0;
+}
+
+int aml_cmd_reg_read32(struct aml_wifi *aml, u32 addr, u32 *val)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	struct aml_wifi_attr *attrs[AML_WIFI_ATTR_REG_VAL + 1];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_REG_OPERATE);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_SUBCMD, AML_WIFI_REG_OPERATE_SUB_READ);
+	aml_msg_put_u32(req, sizeof(req), AML_WIFI_ATTR_REG_ADDR, addr);
+
+	ret = aml_msg_xfer(aml, req, resp);
+	if (ret)
+		return ret;
+
+	if (aml_msg_cmd(resp) != AML_WIFI_CMD_REG_OPERATE) {
+		dev_err_ratelimited(aml->hif->dev, "reg read: unexpected response cmd=%u\n",
+				    aml_msg_cmd(resp));
+		return -EIO;
+	}
+
+	ret = aml_msg_parse(attrs, AML_WIFI_ATTR_REG_VAL, resp, sizeof(resp));
+	if (ret) {
+		dev_err_ratelimited(aml->hif->dev, "reg read: invalid response len=%u: %d\n",
+				    aml_msg_len(resp), ret);
+		return ret;
+	}
+
+	if (!attrs[AML_WIFI_ATTR_REG_VAL]) {
+		dev_err_ratelimited(aml->hif->dev, "reg read 0x%08x: no value in response\n", addr);
+		return -EIO;
+	}
+	*val = aml_msg_attr_u32(attrs[AML_WIFI_ATTR_REG_VAL]);
+
+	return 0;
+}
+
+int aml_cmd_reg_write32(struct aml_wifi *aml, u32 addr, u32 val)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_REG_OPERATE);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_SUBCMD, AML_WIFI_REG_OPERATE_SUB_WRITE);
+	aml_msg_put_u32(req, sizeof(req), AML_WIFI_ATTR_REG_ADDR, addr);
+	aml_msg_put_u32(req, sizeof(req), AML_WIFI_ATTR_REG_VAL, val);
+	return aml_msg_xfer(aml, req, resp);
+}
+
+int aml_cmd_vif_add(struct aml_wifi *aml, struct aml_wifi_vif *avif, int mode, const u8 *addr)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	u32 val;
+	int ret;
+
+	val = addr[0] | (addr[1] << 8) | (addr[2] << 16) | (addr[3] << 24);
+	ret = aml_cmd_reg_write32(aml, AML_MAC_LOCAL_ADDRLN(avif->vid), val);
+	if (ret)
+		return ret;
+	val = addr[4] | (addr[5] << 8);
+	ret = aml_cmd_reg_write32(aml, AML_MAC_LOCAL_ADDRHN(avif->vid), val);
+	if (ret)
+		return ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_CAM_MODE);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_CAM_MODE, mode);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_OP_MODE, mode);
+	ret = aml_msg_xfer(aml, req, resp);
+	if (ret)
+		return ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_PHY_INTERFACE);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_INTERFACE_ENABLE, 1);
+	ret = aml_msg_xfer(aml, req, resp);
+	if (ret)
+		return ret;
+
+	return 0;
+}
+
+int aml_cmd_vif_remove(struct aml_wifi *aml, struct aml_wifi_vif *avif)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret, err = 0;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_RESET_KEY);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+	aml_msg_put_u32(req, sizeof(req), AML_WIFI_ATTR_KEY_RST, AML_WIFI_ALL_KEY_RST);
+	ret = aml_msg_xfer(aml, req, resp);
+	if (ret)
+		err = ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_UNREG_ALL_STA_ID);
+	if (!ret)
+		return err ? err : -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+	ret = aml_msg_xfer(aml, req, resp);
+	if (ret && !err)
+		err = ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_PHY_INTERFACE);
+	if (!ret)
+		return err ? err : -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_INTERFACE_ENABLE, 0);
+	ret = aml_msg_xfer(aml, req, resp);
+	if (ret && !err)
+		err = ret;
+
+	return err;
+}
+
+int aml_cmd_chan_switch(struct aml_wifi *aml, u8 vid,
+			const struct cfg80211_chan_def *chandef, bool force)
+{
+	struct aml_wifi_hif *hif = aml->hif;
+	struct ieee80211_channel *chan;
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 flag = AML_WIFI_CHANNEL_MCC_SWITCH_FLAG;
+	u8 bw, center, primary, def_pri_ch;
+	u32 pri_chan = 0;
+	u32 req_len, irq;
+	int off, ret;
+
+	if (!chandef || !chandef->chan)
+		return -EINVAL;
+	chan = chandef->chan;
+
+	bw = to_aml_bw(chandef);
+
+	if (!aml->scanning)
+		flag |= AML_WIFI_CHANNEL_CONNECT_FLAG;
+
+	primary = chan->hw_value;
+	center = ieee80211_frequency_to_channel(chandef->center_freq1);
+
+	off = primary - center;
+	switch (off) {
+	case 2:
+		def_pri_ch = AML_WIFI_SW_COFF_U10M;
+		break;
+	case 6:
+		def_pri_ch = AML_WIFI_SW_COFF_U30M;
+		break;
+	case -2:
+		def_pri_ch = AML_WIFI_SW_COFF_L10M;
+		break;
+	case -6:
+		def_pri_ch = AML_WIFI_SW_COFF_L30M;
+		break;
+	default:
+		def_pri_ch = AML_WIFI_SW_COFF_0;
+		break;
+	}
+
+	guard(mutex)(&aml->chsw_mutex);
+	if (!aml->scanning) {
+		if (!force && aml->chandef.chan &&
+		    cfg80211_chandef_identical(chandef, &aml->chandef))
+			return 0;
+		if (chandef != &aml->chandef)
+			aml->chandef = *chandef;
+	}
+
+	aml->cur_chandef = *chandef;
+	if (!aml->mcc_ready) {
+		dev_warn_ratelimited(hif->dev, "drop chan %u, mcc not ready\n", primary);
+		return -EBUSY;
+	}
+
+	pri_chan |= FIELD_PREP(AML_WIFI_PRI_CHAN_PRIMARY_CHANNEL, primary);
+	pri_chan |= FIELD_PREP(AML_WIFI_PRI_CHAN_CENTRAL_FREQUENCY, chandef->center_freq1);
+	pri_chan |= FIELD_PREP(AML_WIFI_PRI_CHAN_DEF_PRI_CH, def_pri_ch);
+	pri_chan |= FIELD_PREP(AML_WIFI_PRI_CHAN_AP_BW, bw);
+	pri_chan |= FIELD_PREP(AML_WIFI_PRI_CHAN_RF_FS, AML_WIFI_RF_SMP_160);
+
+	reinit_completion(&aml->chsw_done);
+
+	req_len = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_CHANNEL_SWITCH);
+	if (!req_len)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_CHAN_FLAG, flag);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_BW, bw);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_RSSI, 0);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_DURATION, 0);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_CENTER_CHAN_NUM, center);
+	aml_msg_put_u32(req, sizeof(req), AML_WIFI_ATTR_PRI_CHAN, pri_chan);
+	aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_CHAN_SWITCH_SN, aml->chsw_sn++);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_CHAN_IDX,
+		       aml->scanning ? AML_WIFI_MCC_CHAN_SCAN_IDX : AML_WIFI_MCC_STA_CHAN_IDX);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_CHAN_LINK_BITMAP, BIT(vid));
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_NB_LINKED_VIF, 1);
+
+	if (aml_msg_magic(req) != AML_WIFI_MSG_MAGIC) {
+		dev_err_ratelimited(hif->dev, "failed to build chan %u switch req\n", primary);
+		return -EMSGSIZE;
+	}
+
+	ret = aml_hif_mem_write(hif, req, aml->chsw_cmd_addr, aml_msg_len(req));
+	if (ret) {
+		dev_err_ratelimited(hif->dev,
+				    "failed to write chan %u switch req: %d\n",
+				    primary, ret);
+		return ret;
+	}
+	irq = aml_hif_reg_read(hif, AML_HOST_FW_IRQ_SET);
+	aml_hif_reg_write(hif, AML_HOST_FW_IRQ_SET, irq | AML_WIFI_MAC_FI_IRQ_MCC);
+
+	if (!wait_for_completion_timeout(&aml->chsw_done,
+					 msecs_to_jiffies(AML_CHAN_SWITCH_TIMEOUT_MS))) {
+		dev_warn(hif->dev, "chan %u switch timeout\n", primary);
+		return -ETIMEDOUT;
+	}
+
+	return 0;
+}
+
+int aml_cmd_chan_update(struct aml_wifi *aml, u8 vid, u8 chan_idx, u8 chan_num)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_MCC_PARAM);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_SUBCMD, AML_WIFI_MCC_SUBCMD_CHAN_UPDATE);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_SCHE_CHAN_NUM, 1);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_CHAN_IDX, chan_idx);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_CHAN_NUM, chan_num);
+	return aml_msg_xfer(aml, req, resp);
+}
+
+int aml_cmd_update_vmac_chan_info(struct aml_wifi *aml, u8 vid, bool valid)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	struct ieee80211_channel *chan = aml->chandef.chan;
+	u8 bw, pri, center;
+	int ret;
+
+	if (!chan)
+		return -EINVAL;
+
+	bw = to_aml_bw(&aml->chandef);
+	pri = chan->hw_value;
+	center = ieee80211_frequency_to_channel(aml->chandef.center_freq1);
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_UPDATE_VMAC_CHAN_INFO);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_IS_VALID, valid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_BAND,
+		       chan->band == NL80211_BAND_2GHZ ? AML_WIFI_BAND_2G : AML_WIFI_BAND_5G);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_BW, bw);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_IS_HOME, 1);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_PRI_CHAN_NUM, pri);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_CENTER_CHAN_NUM, center);
+	aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_PRI_CHAN_FREQ,
+			(u16)ieee80211_channel_to_frequency(pri, chan->band));
+	aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_CENTER_CHAN_FREQ,
+			(u16)aml->chandef.center_freq1);
+	aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_CHAN_FLAG,
+			(chan->flags & IEEE80211_CHAN_RADAR) ? AML_WIFI_CHANNEL_DFS_FLAG : 0);
+
+	return aml_msg_xfer(aml, req, resp);
+}
+
+int aml_cmd_set_mvif_leave_time(struct aml_wifi *aml, u8 vid, u32 leave_time)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_MCC_PARAM);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_SUBCMD,
+		       AML_WIFI_MCC_SUBCMD_SET_MVIF_LEAVE_TIME);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+	aml_msg_put_u32(req, sizeof(req), AML_WIFI_ATTR_LEAVE_TIME, leave_time);
+	return aml_msg_xfer(aml, req, resp);
+}
+
+int aml_cmd_update_connect_status(struct aml_wifi *aml, u8 vid, u8 status)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_UPDATE_CONNECT_STATUS);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_CONNECT_STATUS, status);
+	return aml_msg_xfer(aml, req, resp);
+}
+
+void aml_cmd_set_bssid(struct aml_wifi *aml, u8 vid, const u8 *bssid)
+{
+	u32 val;
+
+	val = bssid[0] | (bssid[1] << 8) | (bssid[2] << 16) | (bssid[3] << 24);
+	aml_cmd_reg_write32(aml, AML_MAC_BSSIDLO_N(vid), val);
+	val = bssid[4] | (bssid[5] << 8);
+	aml_cmd_reg_write32(aml, AML_MAC_BSSIDHI_N(vid), val);
+}
+
+int aml_cmd_beacon_upload(struct aml_wifi *aml, struct aml_wifi_vif *avif)
+{
+	struct aml_wifi_tx_desc_page *page;
+	struct ieee80211_hdr *hdr;
+	struct sk_buff *skb;
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	struct aml_wifi_attr *attrs[AML_WIFI_ATTR_FW_ADDR + 1];
+	u32 first_write_len, offset, total, len;
+	int ret = 0;
+
+	skb = ieee80211_beacon_get(aml->hw, avif->vif, 0);
+	if (!skb)
+		return -ENOENT;
+
+	len = skb->len;
+	if (WARN_ON(len >= AML_WIFI_BEACON_BUFFER_SIZE -
+			    sizeof(struct aml_wifi_tx_desc_page) -
+			    sizeof(struct aml_wifi_tx_buffer_info))) {
+		dev_kfree_skb(skb);
+		return -EINVAL;
+	}
+
+	if (!avif->bcn_addr) {
+		ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_GET_BCN_FRM_ADDR);
+		if (!ret) {
+			dev_kfree_skb(skb);
+			return -EINVAL;
+		}
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+
+		ret = aml_msg_xfer(aml, req, resp);
+		if (ret) {
+			dev_kfree_skb(skb);
+			return ret;
+		}
+		if (aml_msg_cmd(resp) != AML_WIFI_CMD_GET_BCN_FRM_ADDR) {
+			dev_err(aml->hif->dev, "bcn addr: unexpected response cmd=%u\n",
+				aml_msg_cmd(resp));
+			dev_kfree_skb(skb);
+			return -EPROTO;
+		}
+		ret = aml_msg_parse(attrs, AML_WIFI_ATTR_FW_ADDR, resp, sizeof(resp));
+		if (ret) {
+			dev_err(aml->hif->dev, "bcn addr: invalid response len=%u: %d\n",
+				aml_msg_len(resp), ret);
+			dev_kfree_skb(skb);
+			return ret;
+		}
+		if (attrs[AML_WIFI_ATTR_FW_ADDR])
+			avif->bcn_addr = aml_msg_attr_u32(attrs[AML_WIFI_ATTR_FW_ADDR]);
+		if (!avif->bcn_addr) {
+			dev_err(aml->hif->dev, "no beacon buffer address\n");
+			dev_kfree_skb(skb);
+			return -EIO;
+		}
+	}
+
+	page = kzalloc(AML_WIFI_BEACON_BUFFER_SIZE, GFP_KERNEL);
+	if (!page) {
+		dev_kfree_skb(skb);
+		return -ENOMEM;
+	}
+
+	hdr = (struct ieee80211_hdr *)skb->data;
+	memcpy(page->txdata, skb->data, len);
+
+	page->buffer_info.mpdu_buf_flag = AML_WIFI_HW_FIRST_MPDUBUF_FLAG |
+				       AML_WIFI_HW_FIRST_AGG_FLAG |
+				       AML_WIFI_HW_LAST_MPDUBUF_FLAG |
+				       AML_WIFI_HW_LAST_AGG_FLAG |
+				       AML_WIFI_HW_MPDU_LEN_SET(len) |
+				       AML_WIFI_HW_BUFFER_LEN_SET(0);
+	page->buffer_info.mpdu_buf_next = 0;
+	page->buffer_info.mpdu_buf_addr = avif->bcn_addr + AML_WIFI_FW_TXDESC_DATAOFFSET;
+	page->tx_vector.tv_ctrl = cpu_to_le32(FIELD_PREP(AML_WIFI_TV_SQ_VALID, 1) |
+					      FIELD_PREP(AML_WIFI_TV_FC_VALID, 1) |
+					      FIELD_PREP(AML_WIFI_TV_BEACON_FLAG, 1) |
+					      FIELD_PREP(AML_WIFI_TV_BCMC, 1) |
+					      FIELD_PREP(AML_WIFI_TV_ACK_POLICY,
+							 AML_WIFI_ACK_POLICY_NO_ACK) |
+					      FIELD_PREP(AML_WIFI_TV_PROT_TYPE,
+							 AML_WIFI_PROT_NO_PROT) |
+					      FIELD_PREP(AML_WIFI_TV_CTRL_TYPE,
+							 AML_WIFI_CTRL_TYPE_NORMAL_SEQ));
+	page->tx_vector.tv_len_vif = cpu_to_le32(FIELD_PREP(AML_WIFI_TV_LENGTH, len + FCS_LEN) |
+						 FIELD_PREP(AML_WIFI_TV_WNET_VIF_ID, avif->vid));
+	page->tx_vector.tv_fc_seq = cpu_to_le32(FIELD_PREP(AML_WIFI_TV_FRAME_CONTROL,
+							   le16_to_cpu(hdr->frame_control)) |
+						FIELD_PREP(AML_WIFI_TV_SEQUENCE_NUM,
+							   le16_to_cpu(hdr->seq_ctrl)));
+	page->tx_vector.tv_retry_limits = cpu_to_le32(FIELD_PREP(AML_WIFI_TV_LONG_RETRY_LIMIT, 2) |
+						      FIELD_PREP(AML_WIFI_TV_RETRY_LIMIT0, 2));
+	page->tx_vector.rate_info0 = cpu_to_le32(AML_WIFI_RATE_CODE(AML_WIFI_FORMAT_NON_HT,
+								    AML_WIFI_HW_RATE_6M,
+								    AML_WIFI_BW_20,
+								    AML_WIFI_LONG_GI, 0, 0,
+								    AML_WIFI_FEC_CODING_BCC, 0));
+
+	page->tx_priv.flag = cpu_to_le32(AML_WIFI_TX_CTRL_IS_GROUP |
+					 AML_WIFI_TX_CTRL_IS_NOACK |
+					 (AML_WIFI_BW_20 << 8) |
+					 AML_WIFI_TX_CTRL_IS_BEACON |
+					 AML_WIFI_TX_CTRL_NOT_FREE_BUF);
+	page->tx_priv.sn = cpu_to_le32(FIELD_PREP(AML_WIFI_TXPRIV_AGGR_NUM, 1));
+	page->tx_priv.tid_sta = cpu_to_le32(FIELD_PREP(AML_WIFI_TXPRIV_TID, AML_WIFI_TID_BCN) |
+					    FIELD_PREP(AML_WIFI_TXPRIV_STA_ID,
+						       AML_WIFI_INVALID_STA_ID));
+	page->tx_priv.page_num = cpu_to_le32(FIELD_PREP(AML_WIFI_TXPRIV_PAGE_NUM, 1) |
+					     FIELD_PREP(AML_WIFI_TXPRIV_VID, avif->vid));
+	page->tx_priv.tx_current_rate = page->tx_vector.rate_info0;
+	page->tx_priv.aggr_len = cpu_to_le32(len + FCS_LEN);
+
+	first_write_len = offsetof(struct aml_wifi_tx_desc_page, tx_priv.aggr_len);
+	offset = AML_WIFI_FW_TXDESC_DATAOFFSET - first_write_len;
+	total = len + sizeof(*page);
+
+	ret = aml_hif_mem_write(aml->hif, page, avif->bcn_addr, first_write_len);
+	if (!ret)
+		ret = aml_hif_mem_write(aml->hif,
+					(u8 *)page + first_write_len + offset,
+					avif->bcn_addr + first_write_len + offset,
+					total - first_write_len - offset);
+	if (ret)
+		dev_err_ratelimited(aml->hif->dev,
+				    "failed to write beacon: %d\n", ret);
+
+	kfree(page);
+	dev_kfree_skb(skb);
+	return ret;
+}
+
+int aml_cmd_set_beacon_int(struct aml_wifi *aml, u8 vid, u16 beacon_int)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_BCN_INTERVAL);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+	aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_BCN_INTERVAL, beacon_int);
+	return aml_msg_xfer(aml, req, resp);
+}
+
+int aml_cmd_beacon_enable(struct aml_wifi *aml, struct aml_wifi_vif *avif, bool enable)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_BEACON_ENABLE);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_BEACON_ENABLE, enable ? 1 : 0);
+	ret = aml_msg_xfer(aml, req, resp);
+	if (ret)
+		return ret;
+
+	avif->bcn_sent = enable;
+	return 0;
+}
+
+int aml_cmd_ap_filter(struct aml_wifi *aml, bool in)
+{
+	u32 val;
+	int ret;
+
+	ret = aml_cmd_reg_read32(aml, AML_MAC_FRAMETYPE_FILTER_CTRL_0, &val);
+	if (ret)
+		return ret;
+	if (in)
+		val |= AML_FILTER_PROBE_REQ_EN;
+	else
+		val &= ~AML_FILTER_PROBE_REQ_EN;
+	return aml_cmd_reg_write32(aml, AML_MAC_FRAMETYPE_FILTER_CTRL_0, val);
+}
+
+void aml_cmd_beacon_update_work(struct work_struct *work)
+{
+	struct aml_wifi_vif *avif = container_of(work, struct aml_wifi_vif, bcn_work);
+
+	if (avif->bcn_sent)
+		aml_cmd_beacon_upload(avif->aml, avif);
+}
+
+static const u8 aml_ac_wme_aci[IEEE80211_NUM_ACS] = {
+	[IEEE80211_AC_VO] = 3,
+	[IEEE80211_AC_VI] = 2,
+	[IEEE80211_AC_BE] = 0,
+	[IEEE80211_AC_BK] = 1,
+};
+
+int aml_cmd_conf_tx(struct aml_wifi *aml, struct aml_wifi_vif *avif, u16 ac,
+		    const struct ieee80211_tx_queue_params *params)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ecwmin = fls(params->cw_min);
+	int ecwmax = fls(params->cw_max);
+	int ret;
+
+	if (ac >= IEEE80211_NUM_ACS)
+		return -EINVAL;
+
+	if (!ecwmin || !ecwmax || !params->aifs)
+		return -EINVAL;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_AC_PARAM);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_AC, aml_ac_wme_aci[ac]);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_AIFS, params->aifs);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_ECWMIN, ecwmin);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_ECWMAX, ecwmax);
+	aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_TXOP, params->txop);
+	return aml_msg_xfer(aml, req, resp);
+}
+
+static int aml_cmd_reg_sta(struct aml_wifi *aml, u8 vid, u8 sta_id,
+			   u16 assoc_id, const u8 *mac, u8 encrypt)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_REG_STA_ID);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+	aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_STA_ID, sta_id);
+	aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_ASSOC_ID, assoc_id);
+	aml_msg_put_attr(req, sizeof(req), AML_WIFI_ATTR_STA_MAC, mac, ETH_ALEN);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_ENCRYPT, encrypt);
+	return aml_msg_xfer(aml, req, resp);
+}
+
+int aml_cmd_sta_alloc(struct aml_wifi *aml, struct aml_wifi_vif *avif,
+		      struct ieee80211_sta *sta, const u8 *addr)
+{
+	struct aml_wifi_sta *asta = aml_wifi_sta_from_mac80211(sta);
+	u8 sta_id;
+	int ret;
+
+	BUILD_BUG_ON(AML_WIFI_INVALID_STA_ID < AML_WIFI_MAX_STA_NUM);
+
+	for (sta_id = 0; sta_id < AML_WIFI_MAX_STA_NUM; sta_id++)
+		if (!test_bit(sta_id, aml->sta_id_map))
+			break;
+	if (sta_id == AML_WIFI_MAX_STA_NUM) {
+		dev_err(aml->hif->dev, "no free firmware station id\n");
+		return -ENOSPC;
+	}
+	set_bit(sta_id, aml->sta_id_map);
+
+	asta->aml = aml;
+	asta->vid = avif->vid;
+	asta->avif = avif;
+	asta->sta_id = sta_id;
+	asta->uploaded = true;
+	asta->txpn = 1;
+
+	ret = aml_cmd_reg_sta(aml, avif->vid, asta->sta_id,
+			      avif->vif->type == NL80211_IFTYPE_STATION ?
+			      avif->vif->cfg.aid : sta->aid, addr,
+			      AML_WIFI_NO_CIPHER);
+	if (ret) {
+		clear_bit(sta_id, aml->sta_id_map);
+		asta->sta_id = AML_WIFI_INVALID_STA_ID;
+		asta->uploaded = false;
+		asta->avif = NULL;
+		return ret;
+	}
+
+	return 0;
+}
+
+int aml_cmd_sta_free(struct aml_wifi *aml, struct aml_wifi_vif *avif,
+		     struct aml_wifi_sta *asta)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	if (asta->sta_id >= AML_WIFI_MAX_STA_NUM)
+		return 0;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_UNREG_STA_ID);
+	if (!ret) {
+		ret = -EINVAL;
+	} else {
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+		aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_STA_ID, asta->sta_id);
+		ret = aml_msg_xfer(aml, req, resp);
+	}
+
+	clear_bit(asta->sta_id, aml->sta_id_map);
+	asta->sta_id = AML_WIFI_INVALID_STA_ID;
+	asta->uploaded = false;
+	asta->avif = NULL;
+
+	return ret;
+}
+
+int aml_cmd_key_set(struct aml_wifi *aml, enum set_key_cmd cmd,
+		    struct ieee80211_vif *vif, struct ieee80211_sta *sta,
+		    struct ieee80211_key_conf *key)
+{
+	struct aml_wifi_vif *avif = aml_wifi_vif_from_mac80211(vif);
+	struct aml_wifi_sta *asta = sta ? aml_wifi_sta_from_mac80211(sta) : NULL;
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	u8 keybuf[WLAN_MAX_KEY_LEN] = { 0 };
+	int ret = 0;
+	u8 cipher;
+
+	cipher = to_aml_cipher(key->cipher);
+	if (cipher == AML_WIFI_NO_CIPHER)
+		return -EOPNOTSUPP;
+
+	key->hw_key_idx = key->keyidx;
+
+	if (key->flags & IEEE80211_KEY_FLAG_RX_MGMT)
+		key->flags |= IEEE80211_KEY_FLAG_SW_MGMT_TX;
+
+	if (cmd == SET_KEY) {
+		if (sta) {
+			if (cipher != AML_WIFI_WEP64 && cipher != AML_WIFI_WEP128 &&
+			    !asta->encrypted) {
+				ret = aml_cmd_reg_sta(aml, avif->vid,
+						      asta->sta_id,
+						      vif->type ==
+						      NL80211_IFTYPE_STATION ?
+						      vif->cfg.aid : sta->aid,
+						      sta->addr, 1);
+				if (ret)
+					return ret;
+				asta->encrypted = true;
+			}
+
+			memcpy(keybuf, key->key, key->keylen);
+			if (cipher == AML_WIFI_TKIP) {
+				memcpy(keybuf + 16,
+				       key->key + NL80211_TKIP_DATA_OFFSET_RX_MIC_KEY, 8);
+				memcpy(keybuf + 24,
+				       key->key + NL80211_TKIP_DATA_OFFSET_TX_MIC_KEY, 8);
+			}
+
+			ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_UNICAST_KEY);
+			if (!ret)
+				return -EINVAL;
+
+			aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+			aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_STA_ID,
+					asta->sta_id);
+			aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_KEY_TYPE, cipher);
+			aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_KEY_LEN,
+				       WLAN_MAX_KEY_LEN);
+			aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_KEY_ID, key->keyidx);
+			aml_msg_put_attr(req, sizeof(req), AML_WIFI_ATTR_KEY, keybuf,
+					 WLAN_MAX_KEY_LEN);
+			aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_PN_STEP,
+				       cipher == AML_WIFI_WPI ? 2 : 1);
+			ret = aml_msg_xfer(aml, req, resp);
+			if (ret)
+				return ret;
+			if (asta)
+				asta->txpn = 1;
+		} else {
+			u8 key_len;
+
+			key_len = (cipher == AML_WIFI_WEP64 || cipher == AML_WIFI_WEP128) ?
+				  min_t(u32, key->keylen, sizeof(keybuf)) : WLAN_MAX_KEY_LEN;
+			memcpy(keybuf, key->key, key_len);
+
+			ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_MULTICAST_KEY);
+			if (!ret)
+				return -EINVAL;
+
+			aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+			aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_KEY_ID, key->keyidx);
+			aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_KEY_TYPE, cipher);
+			aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_KEY_LEN, key_len);
+
+			if (cipher == AML_WIFI_TKIP) {
+				memcpy(keybuf + 16,
+				       key->key + NL80211_TKIP_DATA_OFFSET_RX_MIC_KEY, 8);
+				memcpy(keybuf + 24,
+				       key->key + NL80211_TKIP_DATA_OFFSET_TX_MIC_KEY, 8);
+			}
+			aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_AUTH_ROLE, 1);
+			aml_msg_put_attr(req, sizeof(req), AML_WIFI_ATTR_KEY, keybuf, key_len);
+			aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_PN_STEP, 1);
+			ret = aml_msg_xfer(aml, req, resp);
+			if (ret)
+				return ret;
+			avif->txpn = 1;
+		}
+	} else if (sta) {
+		ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_RESET_KEY);
+		if (!ret)
+			return -EINVAL;
+
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, avif->vid);
+		aml_msg_put_u32(req, sizeof(req), AML_WIFI_ATTR_KEY_RST, asta->sta_id);
+		ret = aml_msg_xfer(aml, req, resp);
+	}
+
+	return ret;
+}
+
+int aml_cmd_ampdu_en(struct aml_wifi *aml, u8 vid, u8 sta_id, u8 tid,
+		     u8 buf_size, u16 ssn, bool enable)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	if (!enable) {
+		ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_DEL_BA);
+		if (!ret)
+			return -EINVAL;
+
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+		aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_STA_ID, sta_id);
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_TID, tid);
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_AUTH_ROLE,
+			       AML_WIFI_BA_INITIATOR);
+		return aml_msg_xfer(aml, req, resp);
+	}
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_ADDBA_OK);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_TID, tid);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_BA_TYPE,
+		       AML_WIFI_BA_IMMEDIATE);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_AUTH_ROLE,
+		       AML_WIFI_BA_INITIATOR);
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_BA_SIZE, buf_size);
+	aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_STA_ID, sta_id);
+	aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_SSN, ssn);
+	return aml_msg_xfer(aml, req, resp);
+}
+
+int aml_cmd_ampdu_rx_en(struct aml_wifi *aml, u8 vid, u8 sta_id, u8 tid,
+			u8 buf_size, u16 ssn, bool enable)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	if (enable) {
+		ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_ADDBA_OK);
+		if (!ret)
+			return -EINVAL;
+
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_TID, tid);
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_BA_TYPE,
+			       AML_WIFI_BA_IMMEDIATE);
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_AUTH_ROLE, AML_WIFI_BA_RESPONDER);
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_BA_SIZE, buf_size);
+		aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_STA_ID, sta_id);
+		aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_SSN, ssn);
+	} else {
+		ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_DEL_BA);
+		if (!ret)
+			return -EINVAL;
+
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_VID, vid);
+		aml_msg_put_u16(req, sizeof(req), AML_WIFI_ATTR_STA_ID,
+				sta_id);
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_TID, tid);
+		aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_AUTH_ROLE, AML_WIFI_BA_RESPONDER);
+	}
+
+	return aml_msg_xfer(aml, req, resp);
+}
+
+static void aml_event_tx_error(struct aml_wifi *aml, struct aml_wifi_attr *attrs[])
+{
+	const struct aml_wifi_attr *attr;
+	u32 err_type = 0, frame_type = 0;
+
+	attr = attrs[AML_WIFI_EVENT_ATTR_TX_ERR_TYPE];
+	if (attr)
+		err_type = aml_msg_attr_u32(attr);
+	attr = attrs[AML_WIFI_EVENT_ATTR_TX_FRAME_TYPE];
+	if (attr)
+		frame_type = aml_msg_attr_u32(attr);
+	dev_err_ratelimited(aml->hif->dev,
+			    "fw reports TX_ERROR type=0x%x frame=0x%x\n",
+			    err_type, frame_type);
+}
+
+static void aml_event_mcc(struct aml_wifi *aml, struct aml_wifi_attr *attrs[])
+{
+	const struct aml_wifi_attr *attr;
+	const struct aml_wifi_attr *cmd_addr;
+
+	attr = attrs[AML_WIFI_EVENT_ATTR_MCC_TAG];
+	if (!attr || aml_msg_attr_u8(attr) != AML_WIFI_MCC_EVENT_FW_BUFFER_INIT)
+		return;
+
+	cmd_addr = attrs[AML_WIFI_EVENT_ATTR_MCC_CMD_ADDR];
+	if (!cmd_addr) {
+		dev_warn_ratelimited(aml->hif->dev, "mcc event without buffers\n");
+		return;
+	}
+
+	aml->chsw_cmd_addr = aml_msg_attr_u32(cmd_addr);
+	aml->mcc_ready = true;
+}
+
+static void aml_event_wcn_dump(struct aml_wifi *aml, struct aml_wifi_attr *attrs[])
+{
+	const struct aml_wifi_attr *attr;
+	u8 func[AML_WIFI_FW_DUMP_FUNC_LEN] = { 0 };
+	u8 reason = 0;
+	u16 line = 0;
+	u16 len;
+
+	if (aml->fw_dumped)
+		return;
+
+	attr = attrs[AML_WIFI_EVENT_ATTR_DUMP_REASON];
+	if (attr)
+		reason = aml_msg_attr_u8(attr);
+
+	attr = attrs[AML_WIFI_EVENT_ATTR_DUMP_LINE];
+	if (attr)
+		line = aml_msg_attr_u16(attr);
+
+	attr = attrs[AML_WIFI_EVENT_ATTR_DUMP_FUNC];
+	len = aml_msg_attr_len(attr);
+	if (attr && len <= sizeof(func))
+		memcpy(func, aml_msg_attr_data(attr), len);
+
+	aml->fw_dumped = true;
+	dev_err(aml->hif->dev, "fw dump: reason=%u file=%.*s line=%u\n",
+		reason, (int)sizeof(func), func, line);
+}
+
+static void aml_event_wowlan_wake(struct aml_wifi *aml, struct aml_wifi_attr *attrs[])
+{
+	const struct aml_wifi_attr *attr;
+	u32 reason = AML_WOWLAN_WAKE_UNSET;
+
+	attr = attrs[AML_WIFI_EVENT_ATTR_WAKE_REASON];
+	if (attr)
+		reason = aml_msg_attr_u32(attr);
+	aml->wowlan_wake_reason = reason;
+	aml->wowlan_wake_valid = reason != AML_WOWLAN_WAKE_UNSET;
+	if (aml->wowlan_wake_valid)
+		complete(&aml->wowlan_event);
+
+	dev_dbg(aml->hif->dev, "fw wowlan wake reason %u\n", reason);
+}
+
+typedef void (*aml_event_handler_t)(struct aml_wifi *aml, struct aml_wifi_attr *attrs[]);
+
+static aml_event_handler_t aml_event_handlers[AML_WIFI_EVENT_MAX + 1] = {
+	[AML_WIFI_EVENT_TX_ERROR] = aml_event_tx_error,
+	[AML_WIFI_EVENT_MCC] = aml_event_mcc,
+	[AML_WIFI_EVENT_WCN_DUMP] = aml_event_wcn_dump,
+	[AML_WIFI_EVENT_WOWLAN_WAKE] = aml_event_wowlan_wake,
+};
+
+void aml_event_handler(struct aml_wifi *aml)
+{
+	struct aml_wifi_attr *attrs[AML_WIFI_EVENT_ATTR_MAX + 1];
+	u8 *evt_data = aml->fw_event_data;
+	u32 evt_addr = aml->hw_config.fw_event_address;
+	u16 len, data_len = AML_WIFI_EVENT_DATA_LEN;
+	u8 magic, event;
+	int ret;
+
+	ret = aml_hif_mem_read(aml->hif, evt_data, evt_addr, data_len);
+	if (ret) {
+		dev_err(aml->hif->dev, "failed to read event: %d\n", ret);
+		return;
+	}
+
+	len = aml_msg_len(evt_data);
+	event = aml_msg_event(evt_data);
+	if (len > data_len) {
+		dev_err(aml->hif->dev, "invalid len=%u/event=%u\n", len, event);
+		return;
+	}
+
+	magic = aml_msg_magic(evt_data);
+	if (magic != AML_WIFI_MSG_MAGIC || !event || event > AML_WIFI_EVENT_MAX)
+		return;
+
+	ret = aml_msg_parse(attrs, AML_WIFI_EVENT_ATTR_MAX, evt_data, data_len);
+	if (ret) {
+		dev_warn_ratelimited(aml->hif->dev, "bad fw event %u\n", event);
+		return;
+	}
+
+	if (!aml_event_handlers[event])
+		return;
+
+	aml_event_handlers[event](aml, attrs);
+}
diff --git a/drivers/net/wireless/amlogic/w165x1/cmdevt.h b/drivers/net/wireless/amlogic/w165x1/cmdevt.h
new file mode 100644
index 000000000000..4505b0545858
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/cmdevt.h
@@ -0,0 +1,467 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR MIT) */
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * cmdevt.h - the host/firmware command ids and attribute types
+ */
+#ifndef _AML_WIFI_CMDEVT_H_
+#define _AML_WIFI_CMDEVT_H_
+
+#include <linux/types.h>
+#include <linux/workqueue.h>
+#include <net/mac80211.h>
+
+#include "fw.h"
+
+struct aml_wifi;
+struct aml_wifi_vif;
+struct aml_wifi_sta;
+
+/**
+ * enum aml_wifi_cmd - host to firmware command ids
+ * @AML_WIFI_CMD_UNSPEC: catch-all, never sent.
+ * @AML_WIFI_CMD_GET_FW_CAPA: read the firmware capability set. Request:
+ *   header only. Response: one attribute per capability the firmware
+ *   supports.
+ * @AML_WIFI_CMD_SET_CAM_MODE: set one vif interface mode.
+ * @AML_WIFI_CMD_SET_PHY_INTERFACE: enable/disable one vif.
+ * @AML_WIFI_CMD_SET_BCN_INTERVAL: beacon period.
+ * @AML_WIFI_CMD_GET_BCN_FRM_ADDR: query the firmware beacon buffer sram
+ *   address. Response: @FW_ADDR.
+ * @AML_WIFI_CMD_SET_BEACON_ENABLE: start/stop the beacon engine.
+ * @AML_WIFI_CMD_SET_POWER_SAVE: set the vif power save mode.
+ * @AML_WIFI_CMD_UPDATE_CONNECT_STATUS: update the firmware power save
+ *   bookkeeping of the connect progress.
+ * @AML_WIFI_CMD_SET_AC_PARAM: set one EDCA access category. The WME ACI
+ *   travels as the @AC attribute.
+ * @AML_WIFI_CMD_SET_UNICAST_KEY: set a pairwise key.
+ * @AML_WIFI_CMD_SET_MULTICAST_KEY: set a group key.
+ * @AML_WIFI_CMD_RESET_KEY: clear key slots, @KEY_RST selects what.
+ * @AML_WIFI_CMD_REG_STA_ID: register a firmware station id for a peer.
+ * @AML_WIFI_CMD_UNREG_STA_ID: unregister one peer.
+ * @AML_WIFI_CMD_UNREG_ALL_STA_ID: unregister every peer of the vif.
+ * @AML_WIFI_CMD_ADDBA_OK: establish a BA session.
+ * @AML_WIFI_CMD_DEL_BA: delete a BA session.
+ * @AML_WIFI_CMD_SET_MCC_PARAM: MCC parameters, the leave time travels as
+ *   the @LEAVE_TIME attribute.
+ * @AML_WIFI_CMD_UPDATE_VMAC_CHAN_INFO: update the per-vif firmware channel
+ *   view.
+ * @AML_WIFI_CMD_SET_MAC_SCAN: set the firmware scanning flag.
+ * @AML_WIFI_CMD_REG_OPERATE: MAC/PHY/RF main region register access;
+ *   @SUBCMD selects read/write, a read answers with @REG_VAL.
+ * @AML_WIFI_CMD_EFUSE_OPERATE: efuse word access; @SUBCMD selects
+ *   read/write, a read answers with @EFUSE_VAL.
+ * @AML_WIFI_CMD_GET_CALI_PARAM_EX: handshake for the rf calibration
+ *   download. Request: header only. Response: @FW_ADDR, the sram address of
+ *   the firmware calibration parameter block; the host then sram-writes the
+ *   whole struct aml_wifi_cali_param_ex there (fw.h).
+ * @AML_WIFI_CMD_GET_REGDOM_PARAM: handshake for the regdom power limit
+ *   download. Request: header only. Response: @FW_ADDR, the sram address of
+ *   the firmware regdomain power limit block; the host then sram-writes one
+ *   struct aml_wifi_regdom_pwr_limit_cfg there (fw.h).
+ * @AML_WIFI_CMD_SET_FIX_TXPWR: fixed tx power fallback when no efuse
+ *   customer power offset is valid.
+ * @AML_WIFI_CMD_SET_FWLOG_MODE: set the firmware log channel mode.
+ * @AML_WIFI_CMD_SUSPEND: enter or leave firmware suspend. enable=1 arms
+ *   wowlan patterns/filters and the PN, enable=0 resumes and makes the
+ *   firmware publish the saved wake reason.
+ * @AML_WIFI_CMD_ADD_PATTERN: one wowlan pattern; sent after
+ *   @AML_WIFI_CMD_SUSPEND with enable=1 and before the firmware resumes.
+ * @AML_WIFI_CMD_CHANNEL_SWITCH: switch one vif channel. The payload carries
+ *   the @VID, the @CHAN_FLAG switch flags (CHANNEL_*_FLAG, fw.h), @BW,
+ *   @RSSI, @DURATION, the @CENTER_CHAN_NUM / @PRI_CHAN_NUM channel numbers
+ *   and the @CENTER_CHAN_FREQ / @START_FREQ frequencies, @DEF_PRI_CH,
+ *   @PRI_CH_CFG_SEL, @AP_BW, @RF_FS, @CHAN_IDX, @CHAN_SWITCH_SN,
+ *   @CHAN_LINK_BITMAP, @NB_LINKED_VIF, @USE_CTS and @P2P_ACTIVE attributes.
+ * @__AML_WIFI_CMD_AFTER_LAST: internal sentinel, not a command id
+ * @AML_WIFI_CMD_MAX: highest valid command id
+ */
+enum aml_wifi_cmd {
+	AML_WIFI_CMD_UNSPEC = 0,
+	AML_WIFI_CMD_GET_FW_CAPA = 1,
+	AML_WIFI_CMD_SET_CAM_MODE = 2,
+	AML_WIFI_CMD_SET_PHY_INTERFACE = 3,
+	AML_WIFI_CMD_SET_BCN_INTERVAL = 4,
+	AML_WIFI_CMD_GET_BCN_FRM_ADDR = 5,
+	AML_WIFI_CMD_SET_BEACON_ENABLE = 6,
+	AML_WIFI_CMD_SET_POWER_SAVE = 7,
+	AML_WIFI_CMD_UPDATE_CONNECT_STATUS = 8,
+	AML_WIFI_CMD_SET_AC_PARAM = 9,
+	AML_WIFI_CMD_SET_UNICAST_KEY = 10,
+	AML_WIFI_CMD_SET_MULTICAST_KEY = 11,
+	AML_WIFI_CMD_RESET_KEY = 12,
+	AML_WIFI_CMD_REG_STA_ID = 13,
+	AML_WIFI_CMD_UNREG_STA_ID = 14,
+	AML_WIFI_CMD_UNREG_ALL_STA_ID = 15,
+	AML_WIFI_CMD_ADDBA_OK = 16,
+	AML_WIFI_CMD_DEL_BA = 17,
+	AML_WIFI_CMD_SET_MCC_PARAM = 18,
+	AML_WIFI_CMD_UPDATE_VMAC_CHAN_INFO = 19,
+	AML_WIFI_CMD_SET_MAC_SCAN = 20,
+	AML_WIFI_CMD_REG_OPERATE = 21,
+	AML_WIFI_CMD_EFUSE_OPERATE = 22,
+	AML_WIFI_CMD_GET_CALI_PARAM_EX = 23,
+	AML_WIFI_CMD_GET_REGDOM_PARAM = 24,
+	AML_WIFI_CMD_SET_FIX_TXPWR = 25,
+	AML_WIFI_CMD_SET_FWLOG_MODE = 26,
+	AML_WIFI_CMD_SUSPEND = 27,
+	AML_WIFI_CMD_ADD_PATTERN = 28,
+	AML_WIFI_CMD_CHANNEL_SWITCH = 29,
+
+	__AML_WIFI_CMD_AFTER_LAST,
+	AML_WIFI_CMD_MAX = __AML_WIFI_CMD_AFTER_LAST - 1,
+};
+
+/**
+ * enum aml_wifi_attrs - attribute ids carried in command and event messages
+ * @AML_WIFI_ATTR_CMD: echo of the command id.
+ * @AML_WIFI_ATTR_SUBCMD: sub command selector, MCC_SUBCMD_* for
+ *   SET_MCC_PARAM, REG_OPERATE_SUB_* for REG_OPERATE, EFUSE_OPERATE_* for
+ *   EFUSE_OPERATE.
+ * @AML_WIFI_ATTR_VID: virtual interface id.
+ *
+ * @AML_WIFI_ATTR_SCHE_CHAN_NUM: scheduled traffic channel count.
+ * @AML_WIFI_ATTR_TBTT_MOVE_MODE: TBTT move mode.
+ * @AML_WIFI_ATTR_ROC_RUNNING: roc running flag.
+ * @AML_WIFI_ATTR_CHAN_IDX: firmware channel pool index.
+ * @AML_WIFI_ATTR_CHAN_NUM: channel number.
+ * @AML_WIFI_ATTR_LEAVE_TIME: MCC leave time in us.
+ * @AML_WIFI_ATTR_RESUME_TX_BIT: resume txq bitmap.
+ * @AML_WIFI_ATTR_RESUME_CHAN_IDX: resume channel index.
+ *
+ * @AML_WIFI_ATTR_REG_ADDR: register address.
+ * @AML_WIFI_ATTR_REG_VAL: register value, written by the host on a write and
+ *   by the firmware into the response of a read.
+ * @AML_WIFI_ATTR_EFUSE_ADDR: efuse word address.
+ * @AML_WIFI_ATTR_EFUSE_VAL: efuse word value, filled by the firmware into the
+ *   response of a read.
+ *
+ * @AML_WIFI_ATTR_BCN_INTERVAL: beacon period in TU.
+ * @AML_WIFI_ATTR_BEACON_ENABLE: 1 start, 0 stop the beacon engine.
+ * @AML_WIFI_ATTR_FW_ADDR: firmware sram buffer address, the answer of
+ *   GET_BCN_FRM_ADDR, GET_CALI_PARAM_EX and GET_REGDOM_PARAM.
+ *
+ * @AML_WIFI_ATTR_PS_MODE: AML_WIFI_PS_ACTIVE..AML_WIFI_PS_NETWORK_SLEEP
+ *   (fw.h).
+ * @AML_WIFI_ATTR_CONNECT_STATUS: CONNECT_* (fw.h).
+ *
+ * @AML_WIFI_ATTR_CAM_MODE: hal_op_mode encoding, STA 1 / HOSTAP 2.
+ * @AML_WIFI_ATTR_OP_MODE: firmware op mode, STA 1 / HOSTAP 2.
+ * @AML_WIFI_ATTR_INTERFACE_ENABLE: 1 enable, 0 disable the vif.
+ * @AML_WIFI_ATTR_AC: WME ACI, 0 BE / 1 BK / 2 VI / 3 VO.
+ * @AML_WIFI_ATTR_AIFS: arbitration interframe space number.
+ * @AML_WIFI_ATTR_ECWMIN: fls(cw_min), the ecwmin nibble.
+ * @AML_WIFI_ATTR_ECWMAX: fls(cw_max), the ecwmax nibble.
+ * @AML_WIFI_ATTR_TXOP: txop limit in 32us units.
+ *
+ * @AML_WIFI_ATTR_STA_ID: firmware station id, u16 on the wire.
+ * @AML_WIFI_ATTR_KEY_TYPE: cipher type, AML_WIFI_WEP64..AML_WIFI_WPI
+ *   (fw.h).
+ * @AML_WIFI_ATTR_KEY_LEN: key length in bytes.
+ * @AML_WIFI_ATTR_KEY_ID: key index.
+ * @AML_WIFI_ATTR_KEY_RSC: 16 byte receive sequence counter; the host never
+ *   fills it.
+ * @AML_WIFI_ATTR_KEY: key material, up to 32 bytes binary.
+ * @AML_WIFI_ATTR_KEY_PN: 16 byte packet number; the host never fills it.
+ * @AML_WIFI_ATTR_PN_STEP: packet number step, 2 for WPI else 1.
+ * @AML_WIFI_ATTR_AUTH_ROLE: AML_WIFI_BA_INITIATOR/AML_WIFI_BA_RESPONDER
+ *   (fw.h) for the BA commands, 1 for the group key.
+ * @AML_WIFI_ATTR_KEY_RST: what RESET_KEY clears, AML_WIFI_ALL_KEY_RST /
+ *   AML_WIFI_ALL_UNIKEY_RST / AML_WIFI_MULTI_KEY_RST or one station id
+ *   (fw.h).
+ *
+ * @AML_WIFI_ATTR_ASSOC_ID: association id.
+ * @AML_WIFI_ATTR_STA_MAC: 6 byte station mac address.
+ * @AML_WIFI_ATTR_ENCRYPT: peer encrypted flag carried in the station
+ *   registration.
+ *
+ * @AML_WIFI_ATTR_TID: traffic id.
+ * @AML_WIFI_ATTR_BA_TYPE: AML_WIFI_BA_DELAY/AML_WIFI_BA_IMMEDIATE (fw.h).
+ * @AML_WIFI_ATTR_BA_SIZE: ba window size.
+ * @AML_WIFI_ATTR_SSN: ba window start sequence number.
+ *
+ * @AML_WIFI_ATTR_IS_VALID: channel view valid flag.
+ * @AML_WIFI_ATTR_BAND: AML_WIFI_BAND_2G/AML_WIFI_BAND_5G (fw.h).
+ * @AML_WIFI_ATTR_BW: channel bandwidth, AML_WIFI_BW_20/40/80.
+ * @AML_WIFI_ATTR_IS_HOME: home channel flag.
+ * @AML_WIFI_ATTR_PRI_CHAN_NUM: primary channel number.
+ * @AML_WIFI_ATTR_CENTER_CHAN_NUM: center channel number.
+ * @AML_WIFI_ATTR_PRI_CHAN_FREQ: primary channel frequency in MHz.
+ * @AML_WIFI_ATTR_CENTER_CHAN_FREQ: center frequency in MHz.
+ * @AML_WIFI_ATTR_CHAN_FLAG: channel flags, CHANNEL_*_FLAG (fw.h),
+ *   AML_WIFI_CHANNEL_DFS_FLAG for a radar channel.
+ * @AML_WIFI_ATTR_CHAN_INFO_RAW: MAC_RX_CH_INFO / DF_PHY_REG_A139 register
+ *   image; the host never fills it.
+ *
+ * @AML_WIFI_ATTR_SCAN_START: 1 scan start, 0 scan end (stop_noa << 8 | 1,
+ *   the host never sets stop_noa).
+ * @AML_WIFI_ATTR_FIX_TXPWR: bit 31 enable flag plus the fixed tx power in
+ *   0.25dB units in the low byte.
+ * @AML_WIFI_ATTR_FWLOG_MODE: firmware log mode, 1 = WRITE_SRAM_MODE.
+ *
+ * @AML_WIFI_ATTR_SUSPEND_ENABLE: 1 suspend, 0 resume.
+ * @AML_WIFI_ATTR_SUSPEND_WOWLAN: 1 wowlan mode, 0 plain suspend.
+ * @AML_WIFI_ATTR_SUSPEND_DEEPSLEEP: deep sleep flag, the host keeps it 0 for
+ *   now.
+ * @AML_WIFI_ATTR_SUSPEND_FILTERS: WOW_FILTER_OPTION_* bitmap.
+ * @AML_WIFI_ATTR_SUSPEND_PN: packet number, 8 bytes, the firmware zero fills
+ *   the remaining PN bytes.
+ *
+ * @AML_WIFI_ATTR_PATTERN_OFFSET: match offset, kept 0.
+ * @AML_WIFI_ATTR_PATTERN_LEN: pattern length, at most WOWLAN_PATTERN_SIZE
+ *   (52).
+ * @AML_WIFI_ATTR_PATTERN_ID: pattern id, 0 based.
+ * @AML_WIFI_ATTR_PATTERN_MASK: byte mask, 8 bytes.
+ * @AML_WIFI_ATTR_PATTERN_DATA: pattern bytes.
+ *
+ * @AML_WIFI_ATTR_RSSI: channel rssi, the host keeps it 0.
+ * @AML_WIFI_ATTR_DURATION: mcc window duration.
+ * @AML_WIFI_ATTR_PRI_CHAN: packed primary channel config, the
+ *   AML_WIFI_PRI_CHAN_* fields in fw.h.
+ * @AML_WIFI_ATTR_CHAN_SWITCH_SN: channel switch sequence number, filled by
+ *   the firmware.
+ * @AML_WIFI_ATTR_CHAN_LINK_BITMAP: bitmap of the linked vifs, filled by the
+ *   firmware.
+ * @AML_WIFI_ATTR_NB_LINKED_VIF: number of linked vifs, filled by the
+ *   firmware.
+ * @__AML_WIFI_ATTR_AFTER_LAST: host side bound, not a firmware attribute id
+ * @AML_WIFI_ATTR_MAX: highest valid attribute id
+ */
+enum aml_wifi_attrs {
+	AML_WIFI_ATTR_CMD = 0,
+	AML_WIFI_ATTR_SUBCMD,
+	AML_WIFI_ATTR_VID,
+
+	AML_WIFI_ATTR_SCHE_CHAN_NUM,
+	AML_WIFI_ATTR_TBTT_MOVE_MODE,
+	AML_WIFI_ATTR_ROC_RUNNING,
+	AML_WIFI_ATTR_CHAN_IDX,
+	AML_WIFI_ATTR_CHAN_NUM,
+	AML_WIFI_ATTR_LEAVE_TIME,
+	AML_WIFI_ATTR_RESUME_TX_BIT,
+	AML_WIFI_ATTR_RESUME_CHAN_IDX,
+
+	AML_WIFI_ATTR_REG_ADDR,
+	AML_WIFI_ATTR_REG_VAL,
+	AML_WIFI_ATTR_EFUSE_ADDR,
+	AML_WIFI_ATTR_EFUSE_VAL,
+
+	AML_WIFI_ATTR_BCN_INTERVAL,
+	AML_WIFI_ATTR_BEACON_ENABLE,
+	AML_WIFI_ATTR_FW_ADDR,
+
+	AML_WIFI_ATTR_PS_MODE,
+	AML_WIFI_ATTR_CONNECT_STATUS,
+
+	AML_WIFI_ATTR_CAM_MODE,
+	AML_WIFI_ATTR_OP_MODE,
+	AML_WIFI_ATTR_INTERFACE_ENABLE,
+	AML_WIFI_ATTR_AC,
+	AML_WIFI_ATTR_AIFS,
+	AML_WIFI_ATTR_ECWMIN,
+	AML_WIFI_ATTR_ECWMAX,
+	AML_WIFI_ATTR_TXOP,
+
+	AML_WIFI_ATTR_STA_ID,
+	AML_WIFI_ATTR_KEY_TYPE,
+	AML_WIFI_ATTR_KEY_LEN,
+	AML_WIFI_ATTR_KEY_ID,
+	AML_WIFI_ATTR_KEY_RSC,
+	AML_WIFI_ATTR_KEY,
+	AML_WIFI_ATTR_KEY_PN,
+	AML_WIFI_ATTR_PN_STEP,
+	AML_WIFI_ATTR_AUTH_ROLE,
+	AML_WIFI_ATTR_KEY_RST,
+
+	AML_WIFI_ATTR_ASSOC_ID,
+	AML_WIFI_ATTR_STA_MAC,
+	AML_WIFI_ATTR_ENCRYPT,
+
+	AML_WIFI_ATTR_TID,
+	AML_WIFI_ATTR_BA_TYPE,
+	AML_WIFI_ATTR_BA_SIZE,
+	AML_WIFI_ATTR_SSN,
+
+	AML_WIFI_ATTR_IS_VALID,
+	AML_WIFI_ATTR_BAND,
+	AML_WIFI_ATTR_BW,
+	AML_WIFI_ATTR_IS_HOME,
+	AML_WIFI_ATTR_PRI_CHAN_NUM,
+	AML_WIFI_ATTR_CENTER_CHAN_NUM,
+	AML_WIFI_ATTR_PRI_CHAN_FREQ,
+	AML_WIFI_ATTR_CENTER_CHAN_FREQ,
+	AML_WIFI_ATTR_CHAN_FLAG,
+	AML_WIFI_ATTR_CHAN_INFO_RAW,
+
+	AML_WIFI_ATTR_SCAN_START,
+	AML_WIFI_ATTR_FIX_TXPWR,
+	AML_WIFI_ATTR_FWLOG_MODE,
+
+	AML_WIFI_ATTR_SUSPEND_ENABLE,
+	AML_WIFI_ATTR_SUSPEND_WOWLAN,
+	AML_WIFI_ATTR_SUSPEND_DEEPSLEEP,
+	AML_WIFI_ATTR_SUSPEND_FILTERS,
+	AML_WIFI_ATTR_SUSPEND_PN,
+
+	AML_WIFI_ATTR_PATTERN_OFFSET,
+	AML_WIFI_ATTR_PATTERN_LEN,
+	AML_WIFI_ATTR_PATTERN_ID,
+	AML_WIFI_ATTR_PATTERN_MASK,
+	AML_WIFI_ATTR_PATTERN_DATA,
+
+	AML_WIFI_ATTR_RSSI,
+	AML_WIFI_ATTR_DURATION,
+	AML_WIFI_ATTR_PRI_CHAN,
+	AML_WIFI_ATTR_CHAN_SWITCH_SN,
+	AML_WIFI_ATTR_CHAN_LINK_BITMAP,
+	AML_WIFI_ATTR_NB_LINKED_VIF,
+
+	__AML_WIFI_ATTR_AFTER_LAST,
+	AML_WIFI_ATTR_MAX = __AML_WIFI_ATTR_AFTER_LAST - 1,
+};
+
+/**
+ * enum aml_wifi_event - firmware event ids
+ * @AML_WIFI_EVENT_UNSPEC: unspecified event
+ * @AML_WIFI_EVENT_TX_ERROR: TX error event
+ * @AML_WIFI_EVENT_MCC: MCC event
+ * @AML_WIFI_EVENT_WCN_DUMP: WCN dump event
+ * @AML_WIFI_EVENT_WOWLAN_WAKE: wowlan wake event
+ * @__AML_WIFI_EVENT_AFTER_LAST: host side bound, not a firmware event id
+ * @AML_WIFI_EVENT_MAX: highest firmware event id
+ */
+enum aml_wifi_event {
+	AML_WIFI_EVENT_UNSPEC = 0,
+	AML_WIFI_EVENT_TX_ERROR = 1,
+	AML_WIFI_EVENT_MCC = 2,
+	AML_WIFI_EVENT_WCN_DUMP = 3,
+	AML_WIFI_EVENT_WOWLAN_WAKE = 4,
+	__AML_WIFI_EVENT_AFTER_LAST,
+	AML_WIFI_EVENT_MAX = __AML_WIFI_EVENT_AFTER_LAST - 1,
+};
+
+/**
+ * enum aml_wifi_event_attrs - attribute ids carried in firmware events
+ * @AML_WIFI_EVENT_ATTR_VID: virtual interface id.
+ * @AML_WIFI_EVENT_ATTR_MCC_TAG: MCC_EVENT_* sub event tag.
+ * @AML_WIFI_EVENT_ATTR_MCC_CMD_ADDR: sram address of the mcc channel switch
+ *   command buffer (AML_WIFI_MCC_EVENT_FW_BUFFER_INIT).
+ * @AML_WIFI_EVENT_ATTR_MCC_EVT_ADDR: sram address of the mcc channel switch
+ *   event buffer (AML_WIFI_MCC_EVENT_FW_BUFFER_INIT).
+ * @AML_WIFI_EVENT_ATTR_TX_ERR_TYPE: MAC tx error status word.
+ * @AML_WIFI_EVENT_ATTR_TX_FRAME_TYPE: tx error frame type.
+ * @AML_WIFI_EVENT_ATTR_DUMP_REASON: WCN_DUMP_EVENT reason.
+ * @AML_WIFI_EVENT_ATTR_DUMP_LINE: WCN_DUMP_EVENT line number.
+ * @AML_WIFI_EVENT_ATTR_DUMP_FUNC: WCN_DUMP_EVENT function name.
+ * @AML_WIFI_EVENT_ATTR_WAKE_REASON: enum aml_wifi_wowlan_wake_reason of the
+ *   WOWLAN_WAKE event.
+ * @__AML_WIFI_EVENT_ATTR_AFTER_LAST: host side bound, not a firmware event
+ *   attribute id
+ * @AML_WIFI_EVENT_ATTR_MAX: highest valid event attribute id
+ */
+enum aml_wifi_event_attrs {
+	AML_WIFI_EVENT_ATTR_VID = 0,
+	AML_WIFI_EVENT_ATTR_MCC_TAG,
+	AML_WIFI_EVENT_ATTR_MCC_CMD_ADDR,
+	AML_WIFI_EVENT_ATTR_MCC_EVT_ADDR,
+	AML_WIFI_EVENT_ATTR_TX_ERR_TYPE,
+	AML_WIFI_EVENT_ATTR_TX_FRAME_TYPE,
+	AML_WIFI_EVENT_ATTR_DUMP_REASON,
+	AML_WIFI_EVENT_ATTR_DUMP_LINE,
+	AML_WIFI_EVENT_ATTR_DUMP_FUNC,
+	AML_WIFI_EVENT_ATTR_WAKE_REASON,
+
+	__AML_WIFI_EVENT_ATTR_AFTER_LAST,
+	AML_WIFI_EVENT_ATTR_MAX = __AML_WIFI_EVENT_ATTR_AFTER_LAST - 1,
+};
+
+/* wowlan wake reason reported by the firmware */
+enum aml_wifi_wowlan_wake_reason {
+	AML_WOWLAN_WAKE_UNSET,
+	AML_WOWLAN_WAKE_UNKNOWN,
+	AML_WOWLAN_WAKE_MAGIC_PACKET,
+	AML_WOWLAN_WAKE_UNCAST_PACKET,
+	AML_WOWLAN_WAKE_PATTERN_PACKET,
+	AML_WOWLAN_WAKE_AP_DEAUTH,
+	AML_WOWLAN_WAKE_AP_LOST,
+	AML_WOWLAN_WAKE_AP_FOUND,
+	AML_WOWLAN_WAKE_KEY_CHANGE,
+	AML_WOWLAN_WAKE_AP_NO_INTERNET,
+	AML_WOWLAN_WAKE_NDO,
+	AML_WOWLAN_WAKE_MDNS,
+};
+
+static inline u8 to_aml_bw(const struct cfg80211_chan_def *chandef)
+{
+	switch (chandef->width) {
+	case NL80211_CHAN_WIDTH_40:
+		return AML_WIFI_BW_40;
+	case NL80211_CHAN_WIDTH_80:
+	case NL80211_CHAN_WIDTH_80P80:
+	case NL80211_CHAN_WIDTH_160:
+		return AML_WIFI_BW_80;
+	default:
+		return AML_WIFI_BW_20;
+	}
+}
+
+static inline u8 to_aml_cipher(u32 cipher)
+{
+	switch (cipher) {
+	case WLAN_CIPHER_SUITE_WEP40:
+		return AML_WIFI_WEP64;
+	case WLAN_CIPHER_SUITE_WEP104:
+		return AML_WIFI_WEP128;
+	case WLAN_CIPHER_SUITE_TKIP:
+		return AML_WIFI_TKIP;
+	case WLAN_CIPHER_SUITE_CCMP:
+		return AML_WIFI_AES;
+	case WLAN_CIPHER_SUITE_GCMP:
+		return AML_WIFI_GCMP128;
+	case WLAN_CIPHER_SUITE_GCMP_256:
+		return AML_WIFI_GCMP256;
+	case WLAN_CIPHER_SUITE_SMS4:
+		return AML_WIFI_WPI;
+	default:
+		return AML_WIFI_NO_CIPHER;
+	}
+}
+
+/* cmdevt.c - firmware command helpers */
+int aml_cmd_reg_write32(struct aml_wifi *aml, u32 addr, u32 val);
+int aml_cmd_reg_read32(struct aml_wifi *aml, u32 addr, u32 *val);
+int aml_cmd_mcc_init(struct aml_wifi *aml);
+int aml_cmd_set_ps(struct aml_wifi *aml, u8 vid, bool enable);
+int aml_cmd_suspend(struct aml_wifi *aml, struct cfg80211_wowlan *wowlan);
+int aml_cmd_resume(struct aml_wifi *aml);
+int aml_cmd_chan_switch(struct aml_wifi *aml, u8 vid,
+			const struct cfg80211_chan_def *chandef, bool force);
+void aml_event_handler(struct aml_wifi *aml);
+void aml_cmd_set_bssid(struct aml_wifi *aml, u8 vid, const u8 *bssid);
+int aml_cmd_update_connect_status(struct aml_wifi *aml, u8 vid, u8 status);
+int aml_cmd_chan_update(struct aml_wifi *aml, u8 vid, u8 chan_idx, u8 chan_num);
+int aml_cmd_set_mvif_leave_time(struct aml_wifi *aml, u8 vid, u32 leave_time);
+int aml_cmd_update_vmac_chan_info(struct aml_wifi *aml, u8 vid, bool valid);
+int aml_cmd_beacon_enable(struct aml_wifi *aml, struct aml_wifi_vif *avif, bool enable);
+int aml_cmd_beacon_upload(struct aml_wifi *aml, struct aml_wifi_vif *avif);
+int aml_cmd_set_beacon_int(struct aml_wifi *aml, u8 vid, u16 beacon_int);
+int aml_cmd_ap_filter(struct aml_wifi *aml, bool in);
+int aml_cmd_conf_tx(struct aml_wifi *aml, struct aml_wifi_vif *avif, u16 ac,
+		    const struct ieee80211_tx_queue_params *params);
+void aml_cmd_beacon_update_work(struct work_struct *work);
+int aml_cmd_vif_add(struct aml_wifi *aml, struct aml_wifi_vif *avif, int mode, const u8 *addr);
+int aml_cmd_vif_remove(struct aml_wifi *aml, struct aml_wifi_vif *avif);
+int aml_cmd_sta_alloc(struct aml_wifi *aml, struct aml_wifi_vif *avif,
+		      struct ieee80211_sta *sta, const u8 *addr);
+int aml_cmd_sta_free(struct aml_wifi *aml, struct aml_wifi_vif *avif,
+		     struct aml_wifi_sta *asta);
+int aml_cmd_key_set(struct aml_wifi *aml, enum set_key_cmd cmd,
+		    struct ieee80211_vif *vif, struct ieee80211_sta *sta,
+		    struct ieee80211_key_conf *key);
+int aml_cmd_ampdu_en(struct aml_wifi *aml, u8 vid, u8 sta_id, u8 tid,
+		     u8 buf_size, u16 ssn, bool enable);
+int aml_cmd_ampdu_rx_en(struct aml_wifi *aml, u8 vid, u8 sta_id, u8 tid,
+			u8 buf_size, u16 ssn, bool enable);
+int aml_cmd_get_fw_capa(struct aml_wifi *aml);
+
+#endif /* _AML_WIFI_CMDEVT_H_ */
diff --git a/drivers/net/wireless/amlogic/w165x1/efuse.c b/drivers/net/wireless/amlogic/w165x1/efuse.c
new file mode 100644
index 000000000000..6f77d935ec14
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/efuse.c
@@ -0,0 +1,313 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * efuse.c - efuse access over the firmware message protocol.
+ */
+#include "aml.h"
+#include "cmdevt.h"
+#include "fw.h"
+#include "msg.h"
+
+static int aml_read_efuse_word(struct aml_wifi *aml, u32 efuse_addr,
+			       u32 *efuse_val)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	struct aml_wifi_attr *attrs[AML_WIFI_ATTR_EFUSE_VAL + 1];
+	const struct aml_wifi_attr *val;
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_EFUSE_OPERATE);
+	if (!ret)
+		return -EINVAL;
+
+	ret = aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_SUBCMD,
+			     EFUSE_OPERATE_READ);
+	if (ret)
+		return ret;
+
+	ret = aml_msg_put_u32(req, sizeof(req), AML_WIFI_ATTR_EFUSE_ADDR,
+			      efuse_addr);
+	if (ret)
+		return ret;
+
+	ret = aml_msg_xfer(aml, req, resp);
+	if (ret)
+		return ret;
+
+	if (aml_msg_cmd(resp) != AML_WIFI_CMD_EFUSE_OPERATE)
+		return -EPROTO;
+
+	ret = aml_msg_parse(attrs, AML_WIFI_ATTR_EFUSE_VAL, resp, sizeof(resp));
+	if (ret)
+		return ret;
+
+	val = attrs[AML_WIFI_ATTR_EFUSE_VAL];
+	if (!val || aml_msg_attr_len(val) < sizeof(*efuse_val))
+		return -EPROTO;
+
+	*efuse_val = aml_msg_attr_u32(val);
+	return 0;
+}
+
+int aml_fw_get_mac(struct aml_wifi *aml, u8 *mac)
+{
+	u32 addr1, addr2, addr3;
+	u32 mac_hi, mac_lo;
+	int ret;
+
+	ret = aml_read_efuse_word(aml, AML_WIFI_EFUSE_ADDR_1, &addr1);
+	if (ret)
+		return ret;
+	ret = aml_read_efuse_word(aml, AML_WIFI_EFUSE_ADDR_2, &addr2);
+	if (ret)
+		return ret;
+	ret = aml_read_efuse_word(aml, AML_WIFI_EFUSE_ADDR_3, &addr3);
+	if (ret)
+		return ret;
+
+	if ((addr2 & GENMASK(31, 16)) || addr3) {
+		mac_hi = addr3;
+		mac_lo = (addr2 & GENMASK(31, 16)) >> 16;
+		put_unaligned_be32(mac_hi, mac);
+		mac[4] = mac_lo >> 8;
+		mac[5] = mac_lo & 0xff;
+	} else if (addr1 || (addr2 & GENMASK(15, 0))) {
+		mac_hi = addr2 & GENMASK(15, 0);
+		mac_lo = addr1;
+		mac[0] = mac_hi >> 8;
+		mac[1] = mac_hi & 0xff;
+		put_unaligned_be32(mac_lo, &mac[2]);
+	} else {
+		return -ENOENT;
+	}
+
+	if (!is_valid_ether_addr(mac))
+		return -EINVAL;
+
+	return 0;
+}
+
+u32 aml_read_efuse_domain(struct aml_wifi *aml, enum aml_wifi_efuse_domain domain)
+{
+	u32 efuse_addr = 0, efuse_val = 0;
+	u32 mask = 0, offset = 0;
+	int ret;
+
+	switch (domain) {
+	case XOSC_CTUNE_FT_VLD:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_A;
+		mask = AML_WIFI_XOSC_CTUNE_FT_VLD_MASK;
+		offset = AML_WIFI_XOSC_CTUNE_FT_VLD_OFFSET;
+		break;
+	case XOSC_CTUNE_FT:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_7;
+		mask = AML_WIFI_XOSC_CTUNE_FT_MASK;
+		offset = AML_WIFI_XOSC_CTUNE_FT_OFFSET;
+		break;
+	case SX_VLD:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_9;
+		mask = AML_WIFI_SX_VLD_MASK;
+		offset = AML_WIFI_SX_VLD_OFFSET;
+		break;
+	case SX_CORNER:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_9;
+		mask = AML_WIFI_SX_CORNER_MASK;
+		offset = AML_WIFI_SX_CORNER_OFFSET;
+		break;
+	case XOSC_CTUNE_VLD1:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_14;
+		mask = AML_WIFI_XOSC_CTUNE_VLD1_MASK;
+		offset = AML_WIFI_XOSC_CTUNE_VLD1_OFFSET;
+		break;
+	case XOSC_CTUNE_VLD0:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_14;
+		mask = AML_WIFI_XOSC_CTUNE_VLD0_MASK;
+		offset = AML_WIFI_XOSC_CTUNE_VLD0_OFFSET;
+		break;
+	case RF_VLD1:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_14;
+		mask = AML_WIFI_RF_VLD1_MASK;
+		offset = AML_WIFI_RF_VLD1_OFFSET;
+		break;
+	case RF_VLD0:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_14;
+		mask = AML_WIFI_RF_VLD0_MASK;
+		offset = AML_WIFI_RF_VLD0_OFFSET;
+		break;
+	case DA_WF5G_TX_GAINCAL:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_14;
+		mask = AML_WIFI_DA_WF5G_TX_GAINCAL_MASK;
+		offset = AML_WIFI_DA_WF5G_TX_GAINCAL_OFFSET;
+		break;
+	case DA_WF2G_TX_GAINCAL:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_14;
+		mask = AML_WIFI_DA_WF2G_TX_GAINCAL_MASK;
+		offset = AML_WIFI_DA_WF2G_TX_GAINCAL_OFFSET;
+		break;
+	case PWR2G_OFFSET_DIG_GAIN:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_14;
+		mask = AML_WIFI_PWR2G_OFFSET_DIG_GAIN_MASK;
+		offset = AML_WIFI_PWR2G_OFFSET_DIG_GAIN_OFFSET;
+		break;
+	case PWR5G_OFFSET_DIG_GAIN:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_14;
+		mask = AML_WIFI_PWR5G_OFFSET_DIG_GAIN_MASK;
+		offset = AML_WIFI_PWR5G_OFFSET_DIG_GAIN_OFFSET;
+		break;
+	case XOSC_CTUNE:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_15;
+		mask = AML_WIFI_XOSC_CTUNE_MASK;
+		offset = AML_WIFI_XOSC_CTUNE_OFFSET;
+		break;
+	case XOSC_CTUNE_DELTA:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_15;
+		mask = AML_WIFI_XOSC_CTUNE_DELTA_MASK;
+		offset = AML_WIFI_XOSC_CTUNE_DELTA_OFFSET;
+		break;
+	case PWR2G_M_1ST:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_15;
+		mask = AML_WIFI_PWR2G_M_1ST_MASK;
+		offset = AML_WIFI_PWR2G_M_1ST_OFFSET;
+		break;
+	case PWR_1ST_VLD:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_15;
+		mask = AML_WIFI_PWR_1ST_VLD_MASK;
+		offset = AML_WIFI_PWR_1ST_VLD_OFFSET;
+		break;
+	case PWR2G_M_2ND:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_15;
+		mask = AML_WIFI_PWR2G_M_2ND_MASK;
+		offset = AML_WIFI_PWR2G_M_2ND_OFFSET;
+		break;
+	case PWR_2ND_VLD:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_15;
+		mask = AML_WIFI_PWR_2ND_VLD_MASK;
+		offset = AML_WIFI_PWR_2ND_VLD_OFFSET;
+		break;
+	case PWR2G_L_1ST:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_16;
+		mask = AML_WIFI_PWR2G_L_1ST_MASK;
+		offset = AML_WIFI_PWR2G_L_1ST_OFFSET;
+		break;
+	case PWR2G_L_2ND:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_16;
+		mask = AML_WIFI_PWR2G_L_2ND_MASK;
+		offset = AML_WIFI_PWR2G_L_2ND_OFFSET;
+		break;
+	case PWR2G_H_1ST:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_16;
+		mask = AML_WIFI_PWR2G_H_1ST_MASK;
+		offset = AML_WIFI_PWR2G_H_1ST_OFFSET;
+		break;
+	case PWR2G_H_2ND:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_16;
+		mask = AML_WIFI_PWR2G_H_2ND_MASK;
+		offset = AML_WIFI_PWR2G_H_2ND_OFFSET;
+		break;
+	case PWR5G_BAND0_1ST:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_17;
+		mask = AML_WIFI_PWR5G_BAND0_1ST_MASK;
+		offset = AML_WIFI_PWR5G_BAND0_1ST_OFFSET;
+		break;
+	case PWR5G_BAND0_2ND:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_17;
+		mask = AML_WIFI_PWR5G_BAND0_2ND_MASK;
+		offset = AML_WIFI_PWR5G_BAND0_2ND_OFFSET;
+		break;
+	case PWR5G_BAND1_1ST:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_17;
+		mask = AML_WIFI_PWR5G_BAND1_1ST_MASK;
+		offset = AML_WIFI_PWR5G_BAND1_1ST_OFFSET;
+		break;
+	case PWR5G_BAND1_2ND:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_17;
+		mask = AML_WIFI_PWR5G_BAND1_2ND_MASK;
+		offset = AML_WIFI_PWR5G_BAND1_2ND_OFFSET;
+		break;
+	case PWR5G_BAND2_1ST:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_18;
+		mask = AML_WIFI_PWR5G_BAND2_1ST_MASK;
+		offset = AML_WIFI_PWR5G_BAND2_1ST_OFFSET;
+		break;
+	case PWR5G_BAND2_2ND:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_18;
+		mask = AML_WIFI_PWR5G_BAND2_2ND_MASK;
+		offset = AML_WIFI_PWR5G_BAND2_2ND_OFFSET;
+		break;
+	case PWR5G_BAND3_1ST:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_18;
+		mask = AML_WIFI_PWR5G_BAND3_1ST_MASK;
+		offset = AML_WIFI_PWR5G_BAND3_1ST_OFFSET;
+		break;
+	case PWR5G_BAND3_2ND:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_18;
+		mask = AML_WIFI_PWR5G_BAND3_2ND_MASK;
+		offset = AML_WIFI_PWR5G_BAND3_2ND_OFFSET;
+		break;
+	case PWR5G_BAND4_1ST:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_19;
+		mask = AML_WIFI_PWR5G_BAND4_1ST_MASK;
+		offset = AML_WIFI_PWR5G_BAND4_1ST_OFFSET;
+		break;
+	case PWR5G_BAND4_2ND:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_19;
+		mask = AML_WIFI_PWR5G_BAND4_2ND_MASK;
+		offset = AML_WIFI_PWR5G_BAND4_2ND_OFFSET;
+		break;
+	case PWR_SHIFT_VLD:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_19;
+		mask = AML_WIFI_PWR_SHIFT_VLD_MASK;
+		offset = AML_WIFI_PWR_SHIFT_VLD_OFFSET;
+		break;
+	case PWR_SHIFT2G_L:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_19;
+		mask = AML_WIFI_PWR_SHIFT2G_L_MASK;
+		offset = AML_WIFI_PWR_SHIFT2G_L_OFFSET;
+		break;
+	case PWR_SHIFT2G_M:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_19;
+		mask = AML_WIFI_PWR_SHIFT2G_M_MASK;
+		offset = AML_WIFI_PWR_SHIFT2G_M_OFFSET;
+		break;
+	case PWR_SHIFT2G_H:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_19;
+		mask = AML_WIFI_PWR_SHIFT2G_H_MASK;
+		offset = AML_WIFI_PWR_SHIFT2G_H_OFFSET;
+		break;
+	case PWR_SHIFT5G_BAND4:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_19;
+		mask = AML_WIFI_PWR_SHIFT5G_BAND4_MASK;
+		offset = AML_WIFI_PWR_SHIFT5G_BAND4_OFFSET;
+		break;
+	case PWR_SHIFT5G_BAND0:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_1A;
+		mask = AML_WIFI_PWR_SHIFT5G_BAND0_MASK;
+		offset = AML_WIFI_PWR_SHIFT5G_BAND0_OFFSET;
+		break;
+	case PWR_SHIFT5G_BAND1:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_1A;
+		mask = AML_WIFI_PWR_SHIFT5G_BAND1_MASK;
+		offset = AML_WIFI_PWR_SHIFT5G_BAND1_OFFSET;
+		break;
+	case PWR_SHIFT5G_BAND2:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_1A;
+		mask = AML_WIFI_PWR_SHIFT5G_BAND2_MASK;
+		offset = AML_WIFI_PWR_SHIFT5G_BAND2_OFFSET;
+		break;
+	case PWR_SHIFT5G_BAND3:
+		efuse_addr = AML_WIFI_EFUSE_ADDR_1A;
+		mask = AML_WIFI_PWR_SHIFT5G_BAND3_MASK;
+		offset = AML_WIFI_PWR_SHIFT5G_BAND3_OFFSET;
+		break;
+	default:
+		return 0;
+	}
+
+	ret = aml_read_efuse_word(aml, efuse_addr, &efuse_val);
+	if (ret)
+		return 0;
+
+	return (efuse_val & mask) >> offset;
+}
diff --git a/drivers/net/wireless/amlogic/w165x1/fw.h b/drivers/net/wireless/amlogic/w165x1/fw.h
new file mode 100644
index 000000000000..694d89f05093
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/fw.h
@@ -0,0 +1,1183 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR MIT) */
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * fw.h - host/firmware ABI: address map, shared constants and TX/RX
+ * descriptor formats; firmware image loading, efuse access and
+ * calibration/regulatory power limit interfaces.
+ */
+#ifndef _AML_WIFI_FW_H_
+#define _AML_WIFI_FW_H_
+
+#include <linux/bitfield.h>
+#include <linux/bitops.h>
+#include <linux/stddef.h>
+#include <linux/types.h>
+
+struct aml_wifi;
+struct wiphy;
+struct regulatory_request;
+
+#define AML_WIFI_MAC_ICCM_ROM_AHB_BASE		0xf7800000
+#define AML_WIFI_MEM_ICCM_RAM_AHB_BASE		0xf7838000
+#define AML_WIFI_MAC_DCCM_AHB_BASE		0xf7be8000
+#define AML_WIFI_MAC_SHARE_MEM_CODE_BASE	0xf7c64000
+#define AML_WIFI_MAC_SRAM_BASE			0xf7c74000
+
+#define AML_WIFI_CHIP_VERSION_ADDR	(AML_WIFI_MAC_ICCM_ROM_AHB_BASE + 224 * 1024 - 4)
+#define AML_WIFI_CHIP_ID_REVD		0x04040404
+
+#define AML_WIFI_VENDOR_AMLOGIC		0x8888
+#define AML_WIFI_VENDOR_AMLOGIC_ADDR	(AML_WIFI_MAC_SRAM_BASE + 0x000004)
+#define AML_WIFI_HOST_VERSION_ADDR	(AML_WIFI_MAC_SRAM_BASE + 0x00000c)
+#define AML_WIFI_HW_CONFIG_ADDR		(AML_WIFI_MAC_SRAM_BASE + 0x000010)
+#define AML_WIFI_FW_IRQ_TIME_ADDR \
+	(AML_WIFI_HW_CONFIG_ADDR + sizeof(struct aml_wifi_hw_config))
+#define AML_WIFI_HOST_TO_FIRMWARE_FLAGS	(AML_WIFI_FW_IRQ_TIME_ADDR + 0x4)
+
+struct aml_wifi_hw_config {
+	u16 tx_page_num;
+	u16 rx_page1_num;
+	u16 rx_page2_num;
+	u16 rx_page1_gapsize;
+	u16 rx_page2_gapsize;
+	u16 page_len;
+
+	u32 beacon_frame_address;
+	u32 rx_frame_address;
+	u32 tx_complete_address;
+
+	u8 bcn_page_num;
+	u8 tx_sbuf_page_num;
+	u8 tx_mbuf_page_num;
+	u8 tx_lbuf_page_num;
+	u16 tx_sbuf_len;
+	u16 tx_mbuf_len;
+	u16 tx_lbuf_len;
+	u8 la_debug_en;
+	u8 reserved0;
+
+	u32 fw_event_address;
+	u8 ep1_cmd_len;
+	u8 reserved1[3];
+} __packed;
+
+#define AML_WIFI_CMD_BUF_LEN		128
+#define AML_WIFI_CMD_DOWN_IRQ_ADDR	(AML_WIFI_HOST_TO_FIRMWARE_FLAGS + 0xc)
+#define AML_WIFI_CMD_BASE_ADDR		(AML_WIFI_HOST_TO_FIRMWARE_FLAGS + 0x14)
+
+#define AML_WIFI_MAC_SHARE_MEM_BASE	0xf7c30000
+
+#define AML_WIFI_PAGE_LEN			512
+#define AML_WIFI_PAGE_LEN_USB			1212
+
+/* virtual interface and station limits */
+#define AML_WIFI_MAX_STA_NUM		16
+#define AML_WIFI_INVALID_STA_ID		0xff
+#define AML_WIFI_MAX_TXFRAME		128
+
+/* size of one firmware beacon buffer (GET_BCN_FRM_ADDR target) */
+#define AML_WIFI_BEACON_BUFFER_SIZE	1024
+
+/* interface modes seen by the firmware, AML_WIFI_ATTR_CAM_MODE */
+#define AML_WIFI_MODE_STA		1
+#define AML_WIFI_MODE_AP		2
+
+/* encrypt types carried in the key commands and TX descriptors */
+#define AML_WIFI_NO_CIPHER		0x0
+#define AML_WIFI_WEP64			0x1
+#define AML_WIFI_TKIP			0x2
+#define AML_WIFI_WPI			0x3
+#define AML_WIFI_AES			0x4
+#define AML_WIFI_WEP128			0x5
+#define AML_WIFI_GCMP256		0x6
+#define AML_WIFI_GCMP128		0x7
+
+/* CCMP/GCMP/TKIP PN length */
+#define AML_WIFI_PN_LEN			6
+
+#define AML_WIFI_SW_COFF_0		0
+#define AML_WIFI_SW_COFF_U10M		1
+#define AML_WIFI_SW_COFF_L10M		2
+#define AML_WIFI_SW_COFF_U30M		3
+#define AML_WIFI_SW_COFF_L30M		4
+
+/* rf sample rate, struct aml_wifi_pri_chan_bits.rf_fs */
+#define AML_WIFI_RF_SMP_160		0x2
+
+/* host to firmware interrupt request bits (HOST_FW_IRQ_SET register) */
+#define AML_WIFI_MAC_FI_IRQ_TX		BIT(0)
+#define AML_WIFI_MAC_FI_IRQ_RX		BIT(1)
+#define AML_WIFI_MAC_FI_IRQ_MCC		BIT(2)
+
+/* primary_channel: bits 7:0 */
+#define AML_WIFI_PRI_CHAN_PRIMARY_CHANNEL	GENMASK(7, 0)
+/* central_frequency: bits 15:8 */
+#define AML_WIFI_PRI_CHAN_CENTRAL_FREQUENCY	GENMASK(15, 8)
+#define AML_WIFI_PRI_CHAN_START_FREQUENCY	GENMASK(23, 16)
+/* def_pri_ch: bits 26:24 */
+#define AML_WIFI_PRI_CHAN_DEF_PRI_CH		GENMASK(26, 24)
+#define AML_WIFI_PRI_CHAN_PRI_CH_CFG_SEL	GENMASK(27, 27)
+/* ap_bw: bits 29:28 */
+#define AML_WIFI_PRI_CHAN_AP_BW		GENMASK(29, 28)
+/* rf_fs: bits 31:30 */
+#define AML_WIFI_PRI_CHAN_RF_FS		GENMASK(31, 30)
+
+#define AML_WIFI_REG_OPERATE_SUB_READ	1
+#define AML_WIFI_REG_OPERATE_SUB_WRITE	2
+
+/* TxBA_TYPE, AML_WIFI_ATTR_BA_TYPE */
+#define AML_WIFI_BA_DELAY		0
+#define AML_WIFI_BA_IMMEDIATE		1
+
+/* AuthRole, AML_WIFI_ATTR_AUTH_ROLE */
+#define AML_WIFI_BA_INITIATOR		0
+#define AML_WIFI_BA_RESPONDER		1
+
+/**
+ * enum - MCC sub commands, AML_WIFI_ATTR_SUBCMD of AML_WIFI_CMD_SET_MCC_PARAM
+ * @AML_WIFI_MCC_SUBCMD_CHAN_UPDATE: channel update
+ * @AML_WIFI_MCC_SUBCMD_SEND_CTS_TO_SELF: send CTS to self
+ * @AML_WIFI_MCC_SUBCMD_SEND_CFEND: send CF-End
+ * @AML_WIFI_MCC_SUBCMD_SET_TBTT_MOVE_MODE: set TBTT move mode
+ * @AML_WIFI_MCC_SUBCMD_SET_ROC_STATE: set ROC state
+ * @AML_WIFI_MCC_SUBCMD_GET_CHAN_CMD_BUFFER: get channel command buffer
+ * @AML_WIFI_MCC_SUBCMD_SET_MVIF_LEAVE_TIME: set MVIF leave time, for
+ *   mcc_param_ex
+ * @AML_WIFI_MCC_SUBCMD_TEMP_SENSOR_IDLE: handle temp sensor event in
+ *   non-connected state
+ * @AML_WIFI_MCC_SUBCMD_RESUME_TX: fw resume txq
+ */
+enum {
+	AML_WIFI_MCC_SUBCMD_CHAN_UPDATE			= BIT(0),
+	AML_WIFI_MCC_SUBCMD_SEND_CTS_TO_SELF			= BIT(1),
+	AML_WIFI_MCC_SUBCMD_SEND_CFEND				= BIT(2),
+	AML_WIFI_MCC_SUBCMD_SET_TBTT_MOVE_MODE			= BIT(3),
+	AML_WIFI_MCC_SUBCMD_SET_ROC_STATE			= BIT(4),
+	AML_WIFI_MCC_SUBCMD_GET_CHAN_CMD_BUFFER		= BIT(5),
+	AML_WIFI_MCC_SUBCMD_SET_MVIF_LEAVE_TIME		= BIT(6),
+	AML_WIFI_MCC_SUBCMD_TEMP_SENSOR_IDLE,
+	AML_WIFI_MCC_SUBCMD_RESUME_TX,
+};
+
+enum {
+	AML_WIFI_MCC_EVENT_TBTT_MOVE_END,
+	AML_WIFI_MCC_EVENT_FW_BUFFER_INIT,
+};
+
+/* AML_WIFI_ATTR_PS_MODE values */
+#define AML_WIFI_PS_ACTIVE		0x0	/* active, no power save */
+#define AML_WIFI_PS_AWAKE		0x1	/* awake, in power save */
+#define AML_WIFI_PS_DOZE		0x2	/* doze/sleep, in power save */
+#define AML_WIFI_PS_NETWORK_SLEEP	0x3	/* one vmac sleep, keep awake */
+
+/* AML_WIFI_ATTR_KEY_RST values, what RESET_KEY clears */
+#define AML_WIFI_ALL_KEY_RST		0xffff	/* every key of the vif */
+
+enum {
+	AML_WIFI_CONNECT_IDLE = 0,
+	AML_WIFI_CONNECT_CONNECTING,
+	AML_WIFI_CONNECT_CONNECTED,
+	AML_WIFI_CONNECT_FOUR_WAY_HANDSHAKE_COMPLETED,
+	AML_WIFI_CONNECT_DHCP_GET_ACK,
+	AML_WIFI_CONNECT_DISCONNECTING,
+	AML_WIFI_CONNECT_DISCONNECTED,
+};
+
+/* AML_WIFI_ATTR_BAND values: band reported by the firmware */
+#define AML_WIFI_BAND_2G			0
+#define AML_WIFI_BAND_5G			1
+
+enum {
+	AML_WIFI_CHANNEL_PNO_FLAG				= BIT(0),
+	AML_WIFI_CHANNEL_CONNECT_FLAG				= BIT(1),
+	AML_WIFI_CHANNEL_NO_EVENT_FLAG				= BIT(2),
+	AML_WIFI_CHANNEL_MCC_SWITCH_FLAG			= BIT(5),
+	AML_WIFI_CHANNEL_TEMPERATURE_INT_FLAG			= BIT(6),
+	AML_WIFI_CHANNEL_DFS_FLAG				= BIT(7),
+	AML_WIFI_CHANNEL_BT_TIME_SLOT_VALID_FLAG		= BIT(13),
+	AML_WIFI_CHANNEL_FORCE_PROG_CMNREG_FLAG		= BIT(14),
+	AML_WIFI_CHANNEL_FORCE_CALI_FLAG			= BIT(15),
+};
+
+#define AML_WIFI_MCC_CHAN_SCAN_IDX	3
+#define AML_WIFI_MCC_INVALID_CHAN_IDX	0xff
+#define AML_WIFI_MCC_STA_CHAN_IDX	0
+#define AML_WIFI_MCC_STA_LEAVE_TIME	6000
+
+#define AML_WIFI_FW_DUMP_FUNC_LEN	26
+#define AML_WIFI_EVENT_DATA_LEN		64
+
+enum {
+	EFUSE_OPERATE_READ = 1,
+	EFUSE_OPERATE_WRITE = 2,
+};
+
+#define AML_WIFI_EFUSE_ADDR_1		0x01
+#define AML_WIFI_EFUSE_ADDR_2		0x02
+#define AML_WIFI_EFUSE_ADDR_3		0x03
+#define AML_WIFI_EFUSE_ADDR_7		0x07
+#define AML_WIFI_EFUSE_ADDR_9		0x09
+#define AML_WIFI_EFUSE_ADDR_A		0x0a
+#define AML_WIFI_EFUSE_ADDR_14		0x14
+#define AML_WIFI_EFUSE_ADDR_15		0x15
+#define AML_WIFI_EFUSE_ADDR_16		0x16
+#define AML_WIFI_EFUSE_ADDR_17		0x17
+#define AML_WIFI_EFUSE_ADDR_18		0x18
+#define AML_WIFI_EFUSE_ADDR_19		0x19
+#define AML_WIFI_EFUSE_ADDR_1A		0x1a
+
+/* calibration field extraction MASK/OFFSET pairs */
+#define AML_WIFI_XOSC_CTUNE_FT_VLD_MASK		BIT(7)
+#define AML_WIFI_XOSC_CTUNE_FT_VLD_OFFSET	7
+#define AML_WIFI_XOSC_CTUNE_FT_MASK		GENMASK(15, 8)
+#define AML_WIFI_XOSC_CTUNE_FT_OFFSET		8
+#define AML_WIFI_SX_VLD_MASK			BIT(20)
+#define AML_WIFI_SX_VLD_OFFSET			20
+#define AML_WIFI_SX_CORNER_MASK			GENMASK(22, 21)
+#define AML_WIFI_SX_CORNER_OFFSET		21
+#define AML_WIFI_PWR2G_OFFSET_DIG_GAIN_MASK	GENMASK(3, 0)
+#define AML_WIFI_PWR2G_OFFSET_DIG_GAIN_OFFSET	0
+#define AML_WIFI_PWR5G_OFFSET_DIG_GAIN_MASK	GENMASK(11, 8)
+#define AML_WIFI_PWR5G_OFFSET_DIG_GAIN_OFFSET	8
+#define AML_WIFI_DA_WF2G_TX_GAINCAL_MASK	GENMASK(6, 4)
+#define AML_WIFI_DA_WF2G_TX_GAINCAL_OFFSET	4
+#define AML_WIFI_DA_WF5G_TX_GAINCAL_MASK	GENMASK(14, 12)
+#define AML_WIFI_DA_WF5G_TX_GAINCAL_OFFSET	12
+#define AML_WIFI_RF_VLD0_MASK			BIT(7)
+#define AML_WIFI_RF_VLD0_OFFSET			7
+#define AML_WIFI_RF_VLD1_MASK			BIT(15)
+#define AML_WIFI_RF_VLD1_OFFSET			15
+#define AML_WIFI_XOSC_CTUNE_VLD0_MASK		BIT(24)
+#define AML_WIFI_XOSC_CTUNE_VLD0_OFFSET		24
+#define AML_WIFI_XOSC_CTUNE_VLD1_MASK		BIT(25)
+#define AML_WIFI_XOSC_CTUNE_VLD1_OFFSET		25
+#define AML_WIFI_XOSC_CTUNE_MASK		GENMASK(7, 0)
+#define AML_WIFI_XOSC_CTUNE_OFFSET		0
+#define AML_WIFI_XOSC_CTUNE_DELTA_MASK		GENMASK(15, 8)
+#define AML_WIFI_XOSC_CTUNE_DELTA_OFFSET	8
+#define AML_WIFI_PWR_1ST_VLD_MASK		BIT(23)
+#define AML_WIFI_PWR_1ST_VLD_OFFSET		23
+#define AML_WIFI_PWR2G_M_1ST_MASK		GENMASK(22, 16)
+#define AML_WIFI_PWR2G_M_1ST_OFFSET		16
+#define AML_WIFI_PWR2G_L_1ST_MASK		GENMASK(6, 0)
+#define AML_WIFI_PWR2G_L_1ST_OFFSET		0
+#define AML_WIFI_PWR2G_H_1ST_MASK		GENMASK(22, 16)
+#define AML_WIFI_PWR2G_H_1ST_OFFSET		16
+#define AML_WIFI_PWR_2ND_VLD_MASK		BIT(31)
+#define AML_WIFI_PWR_2ND_VLD_OFFSET		31
+#define AML_WIFI_PWR2G_M_2ND_MASK		GENMASK(30, 24)
+#define AML_WIFI_PWR2G_M_2ND_OFFSET		24
+#define AML_WIFI_PWR2G_L_2ND_MASK		GENMASK(14, 8)
+#define AML_WIFI_PWR2G_L_2ND_OFFSET		8
+#define AML_WIFI_PWR2G_H_2ND_MASK		GENMASK(30, 24)
+#define AML_WIFI_PWR2G_H_2ND_OFFSET		24
+#define AML_WIFI_PWR5G_BAND0_1ST_MASK		GENMASK(6, 0)
+#define AML_WIFI_PWR5G_BAND0_1ST_OFFSET		0
+#define AML_WIFI_PWR5G_BAND0_2ND_MASK		GENMASK(14, 8)
+#define AML_WIFI_PWR5G_BAND0_2ND_OFFSET		8
+#define AML_WIFI_PWR5G_BAND1_1ST_MASK		GENMASK(22, 16)
+#define AML_WIFI_PWR5G_BAND1_1ST_OFFSET		16
+#define AML_WIFI_PWR5G_BAND1_2ND_MASK		GENMASK(30, 24)
+#define AML_WIFI_PWR5G_BAND1_2ND_OFFSET		24
+#define AML_WIFI_PWR5G_BAND2_1ST_MASK		GENMASK(6, 0)
+#define AML_WIFI_PWR5G_BAND2_1ST_OFFSET		0
+#define AML_WIFI_PWR5G_BAND2_2ND_MASK		GENMASK(14, 8)
+#define AML_WIFI_PWR5G_BAND2_2ND_OFFSET		8
+#define AML_WIFI_PWR5G_BAND3_1ST_MASK		GENMASK(22, 16)
+#define AML_WIFI_PWR5G_BAND3_1ST_OFFSET		16
+#define AML_WIFI_PWR5G_BAND3_2ND_MASK		GENMASK(30, 24)
+#define AML_WIFI_PWR5G_BAND3_2ND_OFFSET		24
+#define AML_WIFI_PWR5G_BAND4_1ST_MASK		GENMASK(6, 0)
+#define AML_WIFI_PWR5G_BAND4_1ST_OFFSET		0
+#define AML_WIFI_PWR5G_BAND4_2ND_MASK		GENMASK(14, 8)
+#define AML_WIFI_PWR5G_BAND4_2ND_OFFSET		8
+#define AML_WIFI_PWR_SHIFT_VLD_MASK		BIT(15)
+#define AML_WIFI_PWR_SHIFT_VLD_OFFSET		15
+#define AML_WIFI_PWR_SHIFT2G_L_MASK		GENMASK(19, 16)
+#define AML_WIFI_PWR_SHIFT2G_L_OFFSET		16
+#define AML_WIFI_PWR_SHIFT2G_M_MASK		GENMASK(23, 20)
+#define AML_WIFI_PWR_SHIFT2G_M_OFFSET		20
+#define AML_WIFI_PWR_SHIFT2G_H_MASK		GENMASK(27, 24)
+#define AML_WIFI_PWR_SHIFT2G_H_OFFSET		24
+#define AML_WIFI_PWR_SHIFT5G_BAND4_MASK		GENMASK(31, 28)
+#define AML_WIFI_PWR_SHIFT5G_BAND4_OFFSET	28
+#define AML_WIFI_PWR_SHIFT5G_BAND0_MASK		GENMASK(3, 0)
+#define AML_WIFI_PWR_SHIFT5G_BAND0_OFFSET	0
+#define AML_WIFI_PWR_SHIFT5G_BAND1_MASK		GENMASK(7, 4)
+#define AML_WIFI_PWR_SHIFT5G_BAND1_OFFSET	4
+#define AML_WIFI_PWR_SHIFT5G_BAND2_MASK		GENMASK(11, 8)
+#define AML_WIFI_PWR_SHIFT5G_BAND2_OFFSET	8
+#define AML_WIFI_PWR_SHIFT5G_BAND3_MASK		GENMASK(15, 12)
+#define AML_WIFI_PWR_SHIFT5G_BAND3_OFFSET	12
+
+#ifndef AML_WIFI_11B_RATE_NUM
+#define AML_WIFI_11B_RATE_NUM		4
+#endif
+#ifndef AML_WIFI_11G_RATE_NUM
+#define AML_WIFI_11G_RATE_NUM		8
+#endif
+#ifndef AML_WIFI_11N_RATE_NUM
+#define AML_WIFI_11N_RATE_NUM		8
+#endif
+#ifndef AML_WIFI_11AC_RATE_NUM
+#define AML_WIFI_11AC_RATE_NUM		10
+#endif
+#ifndef AML_WIFI_11AX_RATE_NUM
+#define AML_WIFI_11AX_RATE_NUM		12
+#endif
+#ifndef AML_WIFI_TSSI_5G_CAL_NUM
+#define AML_WIFI_TSSI_5G_CAL_NUM	4
+#endif
+#ifndef AML_WIFI_2G_CHANNELS_NUM
+#define AML_WIFI_2G_CHANNELS_NUM	14
+#endif
+#ifndef AML_WIFI_CHAN_NUM_5G_BAND0_20M
+#define AML_WIFI_CHAN_NUM_5G_BAND0_20M	8
+#endif
+#ifndef AML_WIFI_CHAN_NUM_5G_BAND1_20M
+#define AML_WIFI_CHAN_NUM_5G_BAND1_20M	12
+#endif
+#ifndef AML_WIFI_CHAN_NUM_5G_BAND2_20M
+#define AML_WIFI_CHAN_NUM_5G_BAND2_20M	8
+#endif
+#ifndef AML_WIFI_CHAN_NUM_5G_BAND0_40M
+#define AML_WIFI_CHAN_NUM_5G_BAND0_40M	4
+#endif
+#ifndef AML_WIFI_CHAN_NUM_5G_BAND1_40M
+#define AML_WIFI_CHAN_NUM_5G_BAND1_40M	6
+#endif
+#ifndef AML_WIFI_CHAN_NUM_5G_BAND2_40M
+#define AML_WIFI_CHAN_NUM_5G_BAND2_40M	4
+#endif
+#ifndef AML_WIFI_CHAN_NUM_5G_BAND0_80M
+#define AML_WIFI_CHAN_NUM_5G_BAND0_80M	2
+#endif
+#ifndef AML_WIFI_CHAN_NUM_5G_BAND1_80M
+#define AML_WIFI_CHAN_NUM_5G_BAND1_80M	3
+#endif
+#ifndef AML_WIFI_CHAN_NUM_5G_BAND2_80M
+#define AML_WIFI_CHAN_NUM_5G_BAND2_80M	1
+#endif
+#ifndef AML_WIFI_CALI_VERSION
+#define AML_WIFI_CALI_VERSION		16
+#endif
+#ifndef AML_WIFI_REGDOM_VERSION
+#define AML_WIFI_REGDOM_VERSION		1
+#endif
+#define AML_WIFI_CERT_GLOBAL_2G_PWR_LIMIT	(84)  /* 21dBm */
+#define AML_WIFI_CERT_GLOBAL_5G_PWR_LIMIT	(76)  /* 19dBm */
+
+enum aml_wifi_capa_flags {
+	AML_WIFI_SUPPORTS_PS,
+	AML_WIFI_PS_NULLFUNC_STACK,
+	AML_WIFI_SUPPORTS_DYNAMIC_PS,
+	AML_WIFI_CONNECTION_MONITOR,
+	AML_WIFI_TIMING_BEACON_ONLY,
+	AML_WIFI_SUPPORTS_TX_FRAG,
+	NUM_AML_WIFI_CAPA_FLAGS
+};
+
+/* host side domain selector for the efuse calibration fields */
+enum aml_wifi_efuse_domain {
+	XOSC_CTUNE_FT = 0x00,
+	SX_VLD,
+	SX_CORNER,
+	XOSC_CTUNE_FT_VLD,
+	PWR2G_OFFSET_DIG_GAIN,
+	DA_WF2G_TX_GAINCAL,
+	RF_VLD0,
+	PWR5G_OFFSET_DIG_GAIN,
+	DA_WF5G_TX_GAINCAL,
+	RF_VLD1,
+	XOSC_CTUNE_VLD0,
+	XOSC_CTUNE_VLD1,
+	XOSC_CTUNE,
+	XOSC_CTUNE_DELTA,
+	PWR2G_M_1ST,
+	PWR_1ST_VLD,
+	PWR2G_M_2ND,
+	PWR_2ND_VLD,
+	PWR2G_L_1ST,
+	PWR2G_L_2ND,
+	PWR2G_H_1ST,
+	PWR2G_H_2ND,
+	PWR5G_BAND0_1ST,
+	PWR5G_BAND0_2ND,
+	PWR5G_BAND1_1ST,
+	PWR5G_BAND1_2ND,
+	PWR5G_BAND2_1ST,
+	PWR5G_BAND2_2ND,
+	PWR5G_BAND3_1ST,
+	PWR5G_BAND3_2ND,
+	PWR5G_BAND4_1ST,
+	PWR5G_BAND4_2ND,
+	PWR_SHIFT_VLD,
+	PWR_SHIFT2G_L,
+	PWR_SHIFT2G_M,
+	PWR_SHIFT2G_H,
+	PWR_SHIFT5G_BAND4,
+	PWR_SHIFT5G_BAND0,
+	PWR_SHIFT5G_BAND1,
+	PWR_SHIFT5G_BAND2,
+	PWR_SHIFT5G_BAND3,
+	EFUSE_MAX_DOMAIN,
+};
+
+struct aml_wifi_efuse_param_ex {
+	u8 customer_efuse_en;
+	u8 ft_efuse_en;
+	u8 xosc_ctune_vld0;
+	u8 xosc_ctune;
+	u8 absolute_power_wf0_2g_vld;
+	u8 absolute_power_wf0_5g_vld;
+	u8 offset_power_wf0_2g_vld;
+	u8 offset_power_wf0_5g_vld;
+	u8 pwr_delta_wf0_customer_vld;
+	u8 absolute_power_wf0_2g_l;
+	u8 absolute_power_wf0_2g_m;
+	u8 absolute_power_wf0_2g_h;
+	u8 absolute_power_wf0_5200;
+	u8 absolute_power_wf0_5300;
+	u8 absolute_power_wf0_5530;
+	u8 absolute_power_wf0_5660;
+	u8 absolute_power_wf0_5780;
+	u8 offset_power_wf0_2g_l;
+	u8 offset_power_wf0_2g_m;
+	u8 offset_power_wf0_2g_h;
+	u8 offset_power_wf0_5200;
+	u8 offset_power_wf0_5300;
+	u8 offset_power_wf0_5530;
+	u8 offset_power_wf0_5660;
+	u8 offset_power_wf0_5780;
+	u8 second_offset_power_wf0_2g_l;
+	u8 second_offset_power_wf0_2g_m;
+	u8 second_offset_power_wf0_2g_h;
+	u8 second_offset_power_wf0_5200;
+	u8 second_offset_power_wf0_5300;
+	u8 second_offset_power_wf0_5530;
+	u8 second_offset_power_wf0_5660;
+	u8 second_offset_power_wf0_5780;
+	u8 txt_shift_value_wf0_2g_l;
+	u8 txt_shift_value_wf0_2g_m;
+	u8 txt_shift_value_wf0_2g_h;
+	u8 txt_shift_value_wf0_5200;
+	u8 txt_shift_value_wf0_5300;
+	u8 txt_shift_value_wf0_5530;
+	u8 txt_shift_value_wf0_5660;
+	u8 txt_shift_value_wf0_5780;
+	u8 pmu_efuse_en;
+	u8 rg_pmu_bucka_efuse_trim_i_osc_vld;
+	u8 rg_pmu_bucka_rsv3_vld;
+	u8 rg_pmu_buckd_efuse_trim_i_osc_vld;
+	u8 rg_pmu_buckd_efuse_trim_offset_vref_vld;
+	u8 rg_aoldo_vosel_vld;
+	u8 rg_strup_rsva_vld;
+	u8 rg_ao_hifldo_vosel_vld;
+	u8 rg_aldo_vo_adj_vld;
+	u8 rg_bg_tc_adj_vld;
+	u8 rg_pmu_32k_adj_vld;
+	u8 rg_pmu_bucka_efuse_trim_iref_vlreg_vld;
+	u8 rg_pmu_bucka_efuse_trim_iref_vhreg_vld;
+	u8 rg_pmu_buckd_ton_min_trim_vld;
+	u8 rg_pmu_buckd_cs_gain_ramp_vld;
+	u8 rg_pmu_buckd_vsel_vh_vld;
+	u8 rg_pmu_buckd_capslp_ramp_vld;
+	u8 rg_pmu_bucka_efuse_trim_i_osc;
+	u8 rg_pmu_bucka_rsv3;
+	u8 rg_pmu_buckd_efuse_trim_i_osc;
+	u8 rg_pmu_buckd_efuse_trim_offset_vref;
+	u8 rg_aoldo_vosel;
+	u8 rg_strup_rsva;
+	u8 rg_ao_hifldo_vosel;
+	u8 rg_aldo_vo_adj;
+	u8 rg_bg_tc_adj;
+	u8 rg_pmu_bucka_efuse_trim_slp_csp;
+	u8 rg_pmu_bucka_efuse_trim_iref_vlreg;
+	u8 rg_pmu_bucka_efuse_trim_iref_vhreg;
+	u8 rg_pmu_buckd_ton_min_trim;
+	u8 rg_pmu_buckd_cs_gain_ramp;
+	u8 rg_pmu_buckd_vsel_vh;
+	u8 rg_pmu_buckd_capslp_ramp;
+	u8 rg_pmu_32k_adj;
+	u8 reserved;
+	u8 rf_vld0;
+	u8 da_wf2g_tx_gaincal;
+	u8 pwr2G_offset_dig_gain;
+	u8 rf_vld1;
+	u8 da_wf5g_tx_gaincal;
+	u8 pwr5G_offset_dig_gain;
+	u8 sx_vld;
+	u8 sx_corner;
+	u8 xosc_ctune_vld1;
+	u8 xosc_ctune_2nd;
+	u8 xosc_ctune_ft_vld;
+	u8 xosc_ctune_ft;
+};
+
+/* customer calibration configuration */
+struct aml_wifi_cali_customer_cfg {
+	u8 sbt_flag;
+	u8 sbt_power_limit;
+	u8 sbt_coner_limit;
+	u8 sbt_module_loss;
+	u8 sbt_power_variation;
+	u8 reserved[3];
+};
+
+/**
+ * struct aml_wifi_cali_param_ex - rf calibration parameter block
+ * @cmd: calibration command id
+ * @version: calibration block version
+ * @cali_config: calibration configuration flags
+ * @addr: firmware calibration buffer address
+ * @efuse_param_addr: unused
+ * @freq_offset: frequency offset
+ * @htemp_freq_offset: high temperature frequency offset
+ * @tssi_2g_offset: 2.4G TSSI offset
+ * @tssi_5g_offset: 5G TSSI offset
+ * @wf2g_spur_rmen: 2.4G spur removal enable
+ * @spur_freq: spur frequency
+ * @rf_mode: RF mode
+ * @cw2mod: CW to modulation mapping
+ * @wf2g_11b_tpwr: 11b TX power, the number based on rates
+ * @wf2g_11g_tpwr: 2.4G 11g TX power table
+ * @wf2g_ht20_tpwr: 2.4G HT20 TX power table
+ * @wf2g_ht40_tpwr: 2.4G HT40 TX power table
+ * @wf2g_vht20_tpwr: 2.4G VHT20 TX power table
+ * @wf2g_vht40_tpwr: 2.4G VHT40 TX power table
+ * @wf2g_he20_tpwr: 2.4G HE20 TX power table
+ * @wf2g_he40_tpwr: 2.4G HE40 TX power table
+ * @wf5g_11a_tpwr: 5G 11a TX power table
+ * @wf5g_ht20_tpwr: 5G HT20 TX power table
+ * @wf5g_ht40_tpwr: 5G HT40 TX power table
+ * @wf5g_vht20_tpwr: 5G VHT20 TX power table
+ * @wf5g_vht40_tpwr: 5G VHT40 TX power table
+ * @wf5g_vht80_tpwr: 5G VHT80 TX power table
+ * @wf5g_he20_tpwr: 5G HE20 TX power table
+ * @wf5g_he40_tpwr: 5G HE40 TX power table
+ * @wf5g_he80_tpwr: 5G HE80 TX power table
+ * @reserved: reserved
+ * @efuse_param: efuse calibration parameters
+ * @sbt_info: SBT customer configuration
+ */
+struct aml_wifi_cali_param_ex {
+	u8 cmd;
+	u8 version;
+	u16 cali_config;
+	u32 addr;
+	u32 efuse_param_addr;
+	u8 freq_offset;
+	u8 htemp_freq_offset;
+	u8 tssi_2g_offset;
+	u8 tssi_5g_offset[AML_WIFI_TSSI_5G_CAL_NUM];
+	u8 wf2g_spur_rmen;
+	u16 spur_freq;
+	u8 rf_mode;
+	u8 cw2mod[6];
+	u8 wf2g_11b_tpwr[AML_WIFI_11B_RATE_NUM];
+	u8 wf2g_11g_tpwr[AML_WIFI_11G_RATE_NUM];
+	u8 wf2g_ht20_tpwr[AML_WIFI_11N_RATE_NUM];
+	u8 wf2g_ht40_tpwr[AML_WIFI_11N_RATE_NUM];
+	u8 wf2g_vht20_tpwr[AML_WIFI_11AC_RATE_NUM - 1];
+	u8 wf2g_vht40_tpwr[AML_WIFI_11AC_RATE_NUM];
+	u8 wf2g_he20_tpwr[AML_WIFI_11AX_RATE_NUM];
+	u8 wf2g_he40_tpwr[AML_WIFI_11AX_RATE_NUM];
+	u8 wf5g_11a_tpwr[AML_WIFI_11G_RATE_NUM];
+	u8 wf5g_ht20_tpwr[AML_WIFI_11N_RATE_NUM];
+	u8 wf5g_ht40_tpwr[AML_WIFI_11N_RATE_NUM];
+	u8 wf5g_vht20_tpwr[AML_WIFI_11AC_RATE_NUM - 1];
+	u8 wf5g_vht40_tpwr[AML_WIFI_11AC_RATE_NUM];
+	u8 wf5g_vht80_tpwr[AML_WIFI_11AC_RATE_NUM];
+	u8 wf5g_he20_tpwr[AML_WIFI_11AX_RATE_NUM];
+	u8 wf5g_he40_tpwr[AML_WIFI_11AX_RATE_NUM];
+	u8 wf5g_he80_tpwr[AML_WIFI_11AX_RATE_NUM];
+	u8 reserved[3];
+	struct aml_wifi_efuse_param_ex efuse_param;
+	struct aml_wifi_cali_customer_cfg sbt_info;
+};
+
+/**
+ * struct aml_wifi_regdom_pwr_limit_cfg - per regdomain power limit block
+ * @wf2g_ofdm_limit: 2.4G ofdm/dsss same
+ * @wf2g_dsss_limit: 2.4G dsss limit
+ * @wf5g_bw20_band0: ch36~ch64
+ * @wf5g_bw20_band1: ch100~ch144
+ * @wf5g_bw20_band2: ch149~ch177
+ * @wf5g_bw40_band0: ch38~ch62
+ * @wf5g_bw40_band1: ch102~ch142
+ * @wf5g_bw40_band2: ch151~ch175
+ * @wf5g_bw80_band0: ch42~ch58
+ * @wf5g_bw80_band1: ch106~ch138
+ * @wf5g_bw80_band2: ch155
+ */
+struct aml_wifi_regdom_pwr_limit_cfg {
+	u8 wf2g_ofdm_limit[AML_WIFI_2G_CHANNELS_NUM];
+	u8 wf2g_dsss_limit[AML_WIFI_2G_CHANNELS_NUM];
+	u8 wf5g_bw20_band0[AML_WIFI_CHAN_NUM_5G_BAND0_20M];
+	u8 wf5g_bw20_band1[AML_WIFI_CHAN_NUM_5G_BAND1_20M];
+	u8 wf5g_bw20_band2[AML_WIFI_CHAN_NUM_5G_BAND2_20M];
+	u8 wf5g_bw40_band0[AML_WIFI_CHAN_NUM_5G_BAND0_40M];
+	u8 wf5g_bw40_band1[AML_WIFI_CHAN_NUM_5G_BAND1_40M];
+	u8 wf5g_bw40_band2[AML_WIFI_CHAN_NUM_5G_BAND2_40M];
+	u8 wf5g_bw80_band0[AML_WIFI_CHAN_NUM_5G_BAND0_80M];
+	u8 wf5g_bw80_band1[AML_WIFI_CHAN_NUM_5G_BAND1_80M];
+	u8 wf5g_bw80_band2[AML_WIFI_CHAN_NUM_5G_BAND2_80M];
+};
+
+#define AML_WIFI_REGDOM_VARIANTS_NUM	5
+
+struct aml_wifi_regdom_pwr_limit_tbl {
+	u8 version;
+	u8 country_pwr_limit_en;
+	u8 wf2g_ofdm_limit[AML_WIFI_2G_CHANNELS_NUM][AML_WIFI_REGDOM_VARIANTS_NUM];
+	u8 wf2g_dsss_limit[AML_WIFI_2G_CHANNELS_NUM][AML_WIFI_REGDOM_VARIANTS_NUM];
+	u8 wf5g_bw20_band0[AML_WIFI_CHAN_NUM_5G_BAND0_20M][AML_WIFI_REGDOM_VARIANTS_NUM];
+	u8 wf5g_bw20_band1[AML_WIFI_CHAN_NUM_5G_BAND1_20M][AML_WIFI_REGDOM_VARIANTS_NUM];
+	u8 wf5g_bw20_band2[AML_WIFI_CHAN_NUM_5G_BAND2_20M][AML_WIFI_REGDOM_VARIANTS_NUM];
+	u8 wf5g_bw40_band0[AML_WIFI_CHAN_NUM_5G_BAND0_40M][AML_WIFI_REGDOM_VARIANTS_NUM];
+	u8 wf5g_bw40_band1[AML_WIFI_CHAN_NUM_5G_BAND1_40M][AML_WIFI_REGDOM_VARIANTS_NUM];
+	u8 wf5g_bw40_band2[AML_WIFI_CHAN_NUM_5G_BAND2_40M][AML_WIFI_REGDOM_VARIANTS_NUM];
+	u8 wf5g_bw80_band0[AML_WIFI_CHAN_NUM_5G_BAND0_80M][AML_WIFI_REGDOM_VARIANTS_NUM];
+	u8 wf5g_bw80_band1[AML_WIFI_CHAN_NUM_5G_BAND1_80M][AML_WIFI_REGDOM_VARIANTS_NUM];
+	u8 wf5g_bw80_band2[AML_WIFI_CHAN_NUM_5G_BAND2_80M][AML_WIFI_REGDOM_VARIANTS_NUM];
+};
+
+#define AML_WIFI_HW_FIRST_MPDUBUF_FLAG	BIT(0)
+#define AML_WIFI_HW_LAST_MPDUBUF_FLAG	BIT(1)
+#define AML_WIFI_HW_FIRST_AGG_FLAG	BIT(2)
+#define AML_WIFI_HW_LAST_AGG_FLAG	BIT(3)
+#define AML_WIFI_HW_USED_FLAG		BIT(4)
+#define AML_WIFI_HW_MPDU_LEN_SET(_len)		((_len) << 6)
+#define AML_WIFI_HW_MPDU_LEN_GET(mpduflag)	(((mpduflag) >> 6) & 0x3fff)
+#define AML_WIFI_HW_BUFFER_LEN_SET(_len)		((_len) << 20)
+#define AML_WIFI_HW_BUFFER_LEN_GET(mpduflag)	(((mpduflag) >> 20) & 0xfff)
+#define AML_WIFI_HW_MPDU_DELIM_NUM_SET(_num)	((_num) << 20)
+#define AML_WIFI_HW_MPDU_DELIM_NUM_GET(mpduflag)	(((mpduflag) >> 20) & 0xfff)
+
+#define AML_WIFI_MPDU_DELIM_LEN		4
+
+/**
+ * enum - tx frame format, struct aml_wifi_rate_info_bits.format
+ * @AML_WIFI_FORMAT_NON_HT: non-HT format
+ * @AML_WIFI_FORMAT_HT_MF: HT mixed format
+ * @AML_WIFI_FORMAT_HT_GF: HT greenfield, not used
+ * @AML_WIFI_FORMAT_VHT: VHT format
+ * @AML_WIFI_FORMAT_HE_SU: HE single-user format
+ * @AML_WIFI_FORMAT_HE_MU: HE multi-user format
+ * @AML_WIFI_FORMAT_HE_ER_SU: HE extended range single-user format
+ * @AML_WIFI_FORMAT_HE_TB: HE trigger-based format
+ * @AML_WIFI_FORMAT_MAX: number of formats
+ */
+enum {
+	AML_WIFI_FORMAT_NON_HT	= 0,
+	AML_WIFI_FORMAT_HT_MF	= 1,
+	AML_WIFI_FORMAT_HT_GF	= 2,
+	AML_WIFI_FORMAT_VHT	= 3,
+	AML_WIFI_FORMAT_HE_SU	= 4,
+	AML_WIFI_FORMAT_HE_MU	= 5,
+	AML_WIFI_FORMAT_HE_ER_SU	= 6,
+	AML_WIFI_FORMAT_HE_TB	= 7,
+	AML_WIFI_FORMAT_MAX	= 8,
+};
+
+enum {
+	AML_WIFI_HW_RATE_1M	= 0,
+	AML_WIFI_HW_RATE_2M	= 1,
+	AML_WIFI_HW_RATE_5M	= 2,
+	AML_WIFI_HW_RATE_11M	= 3,
+	AML_WIFI_HW_RATE_6M	= 4,
+	AML_WIFI_HW_RATE_9M	= 5,
+	AML_WIFI_HW_RATE_12M	= 6,
+	AML_WIFI_HW_RATE_18M	= 7,
+	AML_WIFI_HW_RATE_24M	= 8,
+	AML_WIFI_HW_RATE_36M	= 9,
+	AML_WIFI_HW_RATE_48M	= 10,
+	AML_WIFI_HW_RATE_54M	= 11,
+};
+
+/* ppdu rate steps, struct aml_wifi_fw_txpriv.retry_rate_step */
+enum {
+	AML_WIFI_HW_RATE_STEP0 = 0,
+	AML_WIFI_HW_RATE_STEP1,
+	AML_WIFI_HW_RATE_STEP2,
+	AML_WIFI_HW_RATE_STEP3,
+	AML_WIFI_HW_RATE_STEP_MAX,
+};
+
+/* bandwidth, struct aml_wifi_rate_info_bits.bw */
+enum {
+	AML_WIFI_BW_20 = 0,
+	AML_WIFI_BW_40 = 1,
+	AML_WIFI_BW_80 = 2,
+	AML_WIFI_BW_160 = 3,
+};
+
+#define AML_WIFI_BW20_40_NUM	(AML_WIFI_BW_40 + 1)
+#define AML_WIFI_BW20_40_80_NUM	(AML_WIFI_BW_80 + 1)
+
+/* gi type, struct aml_wifi_rate_info_bits.gi_preamble_type */
+enum {
+	AML_WIFI_GI_0_4			= 0,
+	AML_WIFI_GI_0_8			= 1,
+	AML_WIFI_GI_1_6			= 2,
+	AML_WIFI_GI_3_2			= 3,
+};
+
+/* aliases of the gi type field above */
+#define AML_WIFI_SHORT_GI		AML_WIFI_GI_0_4
+#define AML_WIFI_LONG_GI		AML_WIFI_GI_0_8
+
+/* traffic id, struct aml_wifi_fw_txpriv.tid */
+#define AML_WIFI_TID_MGMT		10
+#define AML_WIFI_TID_BCN		11
+
+/* fec coding, struct aml_wifi_rate_info_bits.fec_coding */
+#define AML_WIFI_FEC_CODING_BCC		0
+#define AML_WIFI_FEC_CODING_LDPC	1
+
+/* ack policy, struct aml_wifi_tx_vector_bits.tv_ack_policy */
+#define AML_WIFI_ACK_POLICY_NORMAL_ACK	0
+#define AML_WIFI_ACK_POLICY_NO_ACK	1
+#define AML_WIFI_ACK_POLICY_BLOCK_ACK	3
+
+/* protection type, struct aml_wifi_tx_vector_bits.tv_prot_type */
+#define AML_WIFI_PROT_NO_PROT		0
+#define AML_WIFI_PROT_RTS_EN		1
+#define AML_WIFI_PROT_CTS_EN		2
+
+/* control frame sequence type, tv_ctrl_type */
+#define AML_WIFI_CTRL_TYPE_NORMAL_SEQ	0
+#define AML_WIFI_CTRL_TYPE_SW_RTS_SEQ	1
+#define AML_WIFI_CTRL_TYPE_SW_CTS_SEQ	2
+#define AML_WIFI_CTRL_TYPE_SW_BAR_SEQ	3
+
+#define AML_WIFI_RX_PHY_NO_CIPHER	0
+#define AML_WIFI_RX_PHY_WEP64		1
+#define AML_WIFI_RX_PHY_TKIP		2
+#define AML_WIFI_RX_PHY_WAPI		3
+#define AML_WIFI_RX_PHY_CCMP		4
+#define AML_WIFI_RX_PHY_WEP128		5
+#define AML_WIFI_RX_PHY_GCMP256		6
+#define AML_WIFI_RX_PHY_GCMP128		7
+
+/* every rx descriptor of the firmware RX ring starts with this pattern */
+#define AML_WIFI_RX_UNIQUE_PATTERN	0xbaadf00d
+
+#define AML_WIFI_TX_CTRL_IS_AGGR		BIT(0)
+#define AML_WIFI_TX_CTRL_IS_NOACK		BIT(1)
+#define AML_WIFI_TX_CTRL_IS_GROUP		BIT(2)
+#define AML_WIFI_TX_CTRL_IS_BLOCKACK		BIT(3)
+#define AML_WIFI_TX_CTRL_IS_RTSEN		BIT(4)
+#define AML_WIFI_TX_CTRL_IS_CTSEN		BIT(5)
+#define AML_WIFI_TX_CTRL_IS_SW_RTS		BIT(6)
+#define AML_WIFI_TX_CTRL_IS_SW_CTS		BIT(7)
+#define AML_WIFI_TX_CTRL_IS_SW_BAR		BIT(8)
+#define AML_WIFI_TX_CTRL_IS_BEACON		BIT(9)
+#define AML_WIFI_TX_CTRL_IS_CF_END		BIT(10)
+#define AML_WIFI_TX_CTRL_IS_FTM			BIT(11)
+#define AML_WIFI_TX_CTRL_EN_HW_CKSUM		BIT(12)
+#define AML_WIFI_TX_CTRL_EN_HW_MIC		BIT(13)
+#define AML_WIFI_TX_CTRL_BYPASS_HW_ENCRYPT	BIT(14)
+#define AML_WIFI_TX_CTRL_NOT_INFORM_HOST	BIT(15)
+#define AML_WIFI_TX_CTRL_NOT_ALLOC_DESC		BIT(16)
+#define AML_WIFI_TX_CTRL_NOT_FREE_DESC		BIT(17)
+#define AML_WIFI_TX_CTRL_NOT_FREE_BUF		BIT(18)
+#define AML_WIFI_TX_CTRL_NOT_TOUCH_DURATION	BIT(19)
+#define AML_WIFI_TX_CTRL_USE_HDR_FC		BIT(20)
+#define AML_WIFI_TX_CTRL_USE_TXV_SC		BIT(21)
+#define AML_WIFI_TX_CTRL_DISABLE_INT		BIT(22)
+#define AML_WIFI_TX_CTRL_HOST_BUILD_FRAME	BIT(23)
+#define AML_WIFI_TX_CTRL_FW_RETRY_AMPDU		BIT(24)
+#define AML_WIFI_TX_CTRL_FORCE_NON_AGG_RETRY	AML_WIFI_TX_CTRL_FW_RETRY_AMPDU
+#define AML_WIFI_TX_CTRL_REPUSH			BIT(25)
+#define AML_WIFI_TX_CTRL_FLUSH			BIT(26)
+#define AML_WIFI_TX_CTRL_IS_OFF_CH_FRAME	BIT(27)
+#define AML_WIFI_TX_CTRL_UAPSD_TRIGGER		BIT(28)
+#define AML_WIFI_TX_CTRL_IS_BURST		BIT(29)
+#define AML_WIFI_TX_CTRL_FW_RETRY_NEED		BIT(30)
+
+#define AML_WIFI_RATE_FMT	GENMASK(3, 0)
+#define AML_WIFI_RATE_MCS	GENMASK(10, 4)
+#define AML_WIFI_RATE_BW	GENMASK(13, 11)
+#define AML_WIFI_RATE_GI	GENMASK(15, 14)
+#define AML_WIFI_RATE_LTF	GENMASK(17, 16)
+#define AML_WIFI_RATE_DCM	BIT(18)
+#define AML_WIFI_RATE_FEC	BIT(19)
+#define AML_WIFI_RATE_PAD	GENMASK(21, 20)
+
+#define AML_WIFI_RATE_CODE(fmt, mcs, bw, gi, ltf, dcm, fec, pad)	\
+	(FIELD_PREP(AML_WIFI_RATE_FMT, fmt) |				\
+	 FIELD_PREP(AML_WIFI_RATE_MCS, mcs) |				\
+	 FIELD_PREP(AML_WIFI_RATE_BW, bw) |				\
+	 FIELD_PREP(AML_WIFI_RATE_GI, gi) |				\
+	 FIELD_PREP(AML_WIFI_RATE_LTF, ltf) |				\
+	 FIELD_PREP(AML_WIFI_RATE_DCM, dcm) |				\
+	 FIELD_PREP(AML_WIFI_RATE_FEC, fec) |				\
+	 FIELD_PREP(AML_WIFI_RATE_PAD, pad))
+
+struct aml_wifi_tx_vector_back_info {
+	__le32 tv_ba_info;
+	__le32 tv_retry_status;
+	__le32 tv_tx_start_tsf;
+	__le32 tv_rx_resp_tsf;
+	__le32 tv_rx_info;
+};
+
+struct aml_wifi_tx_vector_bits {
+	__le32 tv_ctrl;
+	__le32 tv_len_vif;
+	__le32 tv_fc_seq;
+	__le32 tv_tsf_bar_ssn;
+	__le32 tv_spatial_reuse;
+	__le32 tv_retry_limits;
+	__le32 rate_info0;
+	__le32 rate_info1;
+	__le32 rate_info2;
+	__le32 rate_info3;
+	__le32 tv_tx_pwr;
+	__le32 tv_optlen0;
+	__le32 tv_optlen1;
+	struct aml_wifi_tx_vector_back_info hw_back_info;
+};
+
+#define AML_WIFI_TV_DURATION_VALID		BIT(0)
+#define AML_WIFI_TV_TXCSUM_ENABLE		BIT(1)
+#define AML_WIFI_TV_ENCRYPTED_DISABLE		BIT(2)
+#define AML_WIFI_TV_SQ_VALID			BIT(3)
+#define AML_WIFI_TV_FC_VALID			BIT(4)
+#define AML_WIFI_TV_BEACON_FLAG			BIT(5)
+#define AML_WIFI_TV_TKIP_MIC_ENABLE		BIT(6)
+#define AML_WIFI_TV_AMPDU_FLAG			BIT(7)
+#define AML_WIFI_TV_INT_MASK			BIT(8)
+#define AML_WIFI_TV_DROP_TO_VHT20_MCS9		BIT(9)
+#define AML_WIFI_TV_DURATION_OFFSET_EN		BIT(10)
+#define AML_WIFI_TV_FTM_FLAG			BIT(11)
+#define AML_WIFI_TV_BCMC			BIT(25)
+#define AML_WIFI_TV_ACK_POLICY			GENMASK(27, 26)
+#define AML_WIFI_TV_PROT_TYPE			GENMASK(29, 28)
+#define AML_WIFI_TV_CTRL_TYPE			GENMASK(31, 30)
+
+#define AML_WIFI_TV_LENGTH			GENMASK(19, 0)
+#define AML_WIFI_TV_WNET_VIF_ID			GENMASK(21, 20)
+#define AML_WIFI_TV_TID_NUM			GENMASK(25, 22)
+
+#define AML_WIFI_TV_FRAME_CONTROL		GENMASK(15, 0)
+#define AML_WIFI_TV_SEQUENCE_NUM		GENMASK(31, 16)
+
+#define AML_WIFI_TV_LIFETIME_TSF		GENMASK(19, 0)
+#define AML_WIFI_TV_BAR_SSN			GENMASK(31, 20)
+
+#define AML_WIFI_TV_SHORT_RETRY_LIMIT		GENMASK(7, 0)
+#define AML_WIFI_TV_LONG_RETRY_LIMIT		GENMASK(15, 8)
+#define AML_WIFI_TV_RETRY_LIMIT0		GENMASK(18, 16)
+#define AML_WIFI_TV_RETRY_LIMIT1		GENMASK(21, 19)
+#define AML_WIFI_TV_RETRY_LIMIT2		GENMASK(24, 22)
+#define AML_WIFI_TV_RETRY_LIMIT3		GENMASK(27, 25)
+
+#define AML_WIFI_TV_OPTLEN0			GENMASK(19, 0)
+#define AML_WIFI_TV_DESC_ID			GENMASK(31, 20)
+
+#define AML_WIFI_TV_OPTLEN1			GENMASK(19, 0)
+#define AML_WIFI_TV_OPT_BW20_SINGLE_MPDU	BIT(20)
+#define AML_WIFI_TV_OPT_BW40_SINGLE_MPDU	BIT(21)
+
+struct aml_wifi_fw_txpriv {
+	__le32 p_tx_info;
+	__le32 flag;
+	__le32 module_id;
+	__le32 sn;
+	__le32 tid_sta;
+	__le32 page_num;
+	__le32 tx_current_rate;
+	__le32 tx_rate[4];
+	u8 tx_retry[4];
+	u8 tx_pwr[4];
+	__le32 bc_encrypt;
+	__le32 aggr_len;
+	__le32 next_mpdu_addr;
+	__le32 pre_mpdu_addr;
+	__le32 mpdu_last_page;
+	__le32 mpdu_padding;
+	__le32 ppdu_last_page;
+	__le32 txdesc_addr;
+	__le32 ppdu_last_mpdu_addr;
+	__le32 band;
+	__le32 life_time;
+	__le32 pkt_flag;
+};
+
+#define AML_WIFI_TXPRIV_MODULE_ID		GENMASK(23, 16)
+#define AML_WIFI_TXPRIV_SN			GENMASK(15, 0)
+#define AML_WIFI_TXPRIV_HOST_CALLBACK_ID	GENMASK(23, 16)
+#define AML_WIFI_TXPRIV_AGGR_NUM		GENMASK(31, 24)
+#define AML_WIFI_TXPRIV_DELIMITER_SU		GENMASK(15, 4)
+#define AML_WIFI_TXPRIV_TID			GENMASK(23, 16)
+#define AML_WIFI_TXPRIV_STA_ID			GENMASK(31, 24)
+#define AML_WIFI_TXPRIV_PAGE_NUM		GENMASK(7, 0)
+#define AML_WIFI_TXPRIV_TX_STATUS		GENMASK(15, 8)
+#define AML_WIFI_TXPRIV_VID			GENMASK(23, 16)
+#define AML_WIFI_TXPRIV_IS_BC			GENMASK(7, 0)
+#define AML_WIFI_TXPRIV_ENCRYPT_TYPE		GENMASK(23, 16)
+#define AML_WIFI_TXPRIV_AGGR_PAGE_NUM		GENMASK(31, 24)
+#define AML_WIFI_TXPRIV_BAND			BIT(13)
+
+struct aml_wifi_tx_option {
+	u8 key_idx;
+	u8 reserved;
+	u8 pn[AML_WIFI_PN_LEN];
+};
+
+/**
+ * struct aml_wifi_tx_buffer_info - host TX buffer descriptor
+ * @mpdu_buf_flag: raw MPDU buffer flag word
+ * @hw_first_mpdubuf_flag: first MPDU buffer flag
+ * @hw_last_mpdubuf_flag: last MPDU buffer flag
+ * @hw_first_agg_flag: first A-MPDU subframe flag
+ * @hw_last_agg_flag: last A-MPDU subframe flag
+ * @reserved: reserved
+ * @hw_mpdu_len: MPDU length
+ * @hw_buffer_len_or_delimiter_num: buffer length or delimiter count
+ * @mpdu_buf_next: next buffer address
+ * @mpdu_buf_addr: current data buffer address
+ */
+struct aml_wifi_tx_buffer_info {
+	union {
+		u32 mpdu_buf_flag;
+		struct {
+			u32 hw_first_mpdubuf_flag:1,
+			    hw_last_mpdubuf_flag:1,
+			    hw_first_agg_flag:1,
+			    hw_last_agg_flag:1,
+			    reserved:2,
+			    hw_mpdu_len:14,
+			    hw_buffer_len_or_delimiter_num:12;
+		};
+	};
+	u32 mpdu_buf_next;
+	u32 mpdu_buf_addr;
+} __packed;
+
+struct aml_wifi_tx_desc {
+	union {
+		u32 mpdu_buf_flag;
+		struct {
+			u32 hw_first_mpdubuf_flag:1,
+			    hw_last_mpdubuf_flag:1,
+			    hw_first_agg_flag:1,
+			    hw_last_agg_flag:1,
+			    reserved:2,
+			    hw_mpdu_len:14,
+			    hw_buffer_len_or_delimiter_num:12;
+		};
+	};
+	struct aml_wifi_tx_option tx_option;
+	struct aml_wifi_tx_vector_bits tx_vector;
+	struct aml_wifi_fw_txpriv tx_priv;
+	u8 txdata[];
+} __packed;
+
+struct aml_wifi_tx_desc_page {
+	struct aml_wifi_tx_buffer_info buffer_info;
+	struct aml_wifi_tx_option tx_option;
+	struct aml_wifi_tx_vector_bits tx_vector;
+	struct aml_wifi_fw_txpriv tx_priv;
+	u8 txdata[];
+} __packed;
+
+#define AML_WIFI_HI_TXDESC_DATAOFFSET	offsetof(struct aml_wifi_tx_desc, txdata)
+#define AML_WIFI_FW_TXDESC_DATAOFFSET	offsetof(struct aml_wifi_tx_desc_page, txdata)
+
+/* size of the firmware TX page table, ring of page indices */
+#define AML_WIFI_TX_ADDRESSTABLE_NUM	256
+
+/**
+ * struct aml_wifi_txc_status - TX completion status of one frame
+ * @tx_status: TX_DESCRIPTOR_STATUS_*
+ * @wnet_vif_id: WLAN virtual interface id
+ * @is_host_tx: frame originated from the host
+ * @tid: traffic id
+ * @module_id: firmware module id
+ * @tx_retry_num: TX retry count
+ * @tx_s_retry_num: short retry count
+ * @callback_id: host TX callback id
+ * @ack_rssi: ACK RSSI magnitude
+ * @frame_ctrl: frame control field
+ * @txc_extend: TX completion extension word
+ */
+struct aml_wifi_txc_status {
+	u32 tx_status:5,
+	    wnet_vif_id:2,
+	    is_host_tx:1,
+	    tid:4,
+	    module_id:4,
+	    tx_retry_num:8,
+	    tx_s_retry_num:8;
+	u8 callback_id;
+	u8 ack_rssi;
+	u16 frame_ctrl;
+	u32 txc_extend;
+} __packed;
+
+/* TX completion status codes, struct aml_wifi_txc_status.tx_status */
+enum {
+	AML_WIFI_TX_DESCRIPTOR_STATUS_NEW,
+	AML_WIFI_TX_DESCRIPTOR_STATUS_SUCCESS,
+	AML_WIFI_TX_DESCRIPTOR_STATUS_FAIL,
+	AML_WIFI_TX_DESCRIPTOR_STATUS_RTS_FAIL,
+	AML_WIFI_TX_DESCRIPTOR_STATUS_ACK_FAIL,
+	AML_WIFI_TX_DESCRIPTOR_STATUS_AGED,
+	AML_WIFI_TX_DESCRIPTOR_STATUS_DISCARD,
+	AML_WIFI_TX_DESCRIPTOR_STATUS_DELBA,
+	AML_WIFI_TX_DESCRIPTOR_STATUS_P2P_NOA_WITHDRAW,
+	AML_WIFI_TX_DESCRIPTOR_STATUS_PHY_ERROR,
+	AML_WIFI_TX_DESCRIPTOR_STATUS_LENGTH_ERROR,
+	AML_WIFI_TX_DESCRIPTOR_STATUS_DELIMIT_ERROR,
+};
+
+/* modules that build frames inside the firmware, txpriv.module_id */
+#define AML_WIFI_TXC_HOST_TX_HAL_HANDLE_WITH_TXQ_MODULE_ID	1
+
+/**
+ * struct aml_wifi_txc_info - firmware TX completion ring
+ * @tx_done_frame_counter: frames tx completed
+ * @tx_manage_frame_counter: manage frame seq num, not used
+ * @tx_page_counter: pages tx completed
+ * @reserved: reserved
+ * @txc_status: per-slot TX completion status
+ */
+struct aml_wifi_txc_info {
+	u8 tx_done_frame_counter;
+	u8 tx_manage_frame_counter;
+	u8 tx_page_counter;
+	u8 reserved[5];
+	struct aml_wifi_txc_status txc_status[AML_WIFI_MAX_TXFRAME];
+} __packed;
+
+struct aml_wifi_rx_desc {
+	u32 rx_uniq_pattern;
+	u32 rx_rssi_ant0:8,
+	    rx_pow_diff:8,
+	    snr:8,
+	    reserved0:8;
+	u32 rx_chan_info;
+	u32 format:4,
+	    mcs_idx:7,
+	    bw:3,
+	    gi_preamble:2,
+	    he_ltf_type:2,
+	    dcm:1,
+	    fec_coding:1,
+	    ru_size:12;
+	u32 smooth:1,
+	    txop_ps_not_allowed:1,
+	    vht_mu_ppdu:1,
+	    uplink_flag:1,
+	    beam_change:1,
+	    doppler:1,
+	    bss_color:6,
+	    spatial_reuse:4,
+	    txop_duration:7,
+	    beamformed:1,
+	    stbc:2,
+	    reserved1:4,
+	    rx_ant_set:2;
+	u32 rx_timestamp;
+	u32 next_rxpage;
+	u32 rx_mpdu_length:16,
+	    rx_service:16;
+	u32 rx_decrypt_type:4,
+	    key_id:2,
+	    a1_match:1,
+	    bssid_match:1,
+	    a1_match_id:2,
+	    bssid_match_id:2,
+	    err_code:4,
+	    rx_frm_success:1,
+	    is_bcmc:1,
+	    upload2host_flag:1,
+	    is_ampdu:1,
+	    mpdu_idx:6,
+	    is_first_in_ampdu:1,
+	    csi_ready:1,
+	    has_cipher_header_tail:1,
+	    reserved2:3;
+	u32 pn_3_0;
+	u32 pn_7_4;
+	u32 pn_11_8;
+	u32 pn_15_12;
+	u32 msdu0_l3_cksum:2,
+	    msdu0_l4_cksum:2,
+	    msdu0_ip_err:4,
+	    msdu1_l3_cksum:2,
+	    msdu1_l4_cksum:2,
+	    msdu1_ip_err:4,
+	    msdu2_l3_cksum:2,
+	    msdu2_l4_cksum:2,
+	    msdu2_ip_err:4,
+	    msdu3_l3_cksum:2,
+	    msdu3_l4_cksum:2,
+	    msdu3_ip_err:4;
+	u32 msdu4_l3_cksum:2,
+	    msdu4_l4_cksum:2,
+	    msdu4_ip_err:4,
+	    msdu5_l3_cksum:2,
+	    msdu5_l4_cksum:2,
+	    msdu5_ip_err:4,
+	    msdu6_l3_cksum:2,
+	    msdu6_l4_cksum:2,
+	    msdu6_ip_err:4,
+	    msdu7_l3_cksum:2,
+	    msdu7_l4_cksum:2,
+	    msdu7_ip_err:4;
+	u32 rx_agc_code:8,
+	    rx_mpdu_id:16,
+	    rx_multipath_info:8;
+	u8 data[];
+} __packed;
+
+#define AML_WIFI_RX_HWDESC_LEN		sizeof(struct aml_wifi_rx_desc)
+#define AML_WIFI_FW_DIR			"amlogic"
+#define AML_WIFI_FW_PATH_LEN		100
+
+/**
+ * struct aml_wifi_fw_sects - parsed firmware image sections
+ * @iccm_rom: preburned ROM, verified if rom_verify
+ * @iccm_ram: into AML_WIFI_MEM_ICCM_RAM_AHB_BASE
+ * @dccm: into AML_WIFI_MAC_DCCM_AHB_BASE
+ * @sharemem: into AML_WIFI_MAC_SHARE_MEM_CODE_BASE
+ * @sram: NULL = zero fill, into AML_WIFI_MAC_SRAM_BASE
+ * @iccm_rom_len: ICCM ROM section length
+ * @iccm_ram_len: ICCM RAM section length
+ * @dccm_len: DCCM section length
+ * @sharemem_len: sharemem section length
+ * @sram_len: SRAM section length
+ * @shram1: SHRAM1_FOR_OFFLOAD_LEN, not downloaded
+ * @blob: backing store of all sections, core owned
+ */
+struct aml_wifi_fw_sects {
+	const u8 *iccm_rom;
+	u8 *iccm_ram;
+	u8 *dccm;
+	u8 *sharemem;
+	const u8 *sram;
+	u32 iccm_rom_len;
+	u32 iccm_ram_len;
+	u32 dccm_len;
+	u32 sharemem_len;
+	u32 sram_len;
+	u8 *shram1;
+	u8 *blob;
+};
+
+int aml_fw_download(struct aml_wifi *aml);
+int aml_fw_load_offload(struct aml_wifi *aml);
+
+u32 aml_read_efuse_domain(struct aml_wifi *aml, enum aml_wifi_efuse_domain domain);
+int aml_fw_get_mac(struct aml_wifi *aml, u8 *mac);
+
+int aml_fw_cfg_cali_param(struct aml_wifi *aml);
+int aml_fw_cfg_regdom_param(struct aml_wifi *aml, int regdom_idx);
+void aml_reg_notifier(struct wiphy *wiphy, struct regulatory_request *request);
+
+#endif /* _AML_WIFI_FW_H_ */
diff --git a/drivers/net/wireless/amlogic/w165x1/fw_load.c b/drivers/net/wireless/amlogic/w165x1/fw_load.c
new file mode 100644
index 000000000000..5e1cb64b17a0
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/fw_load.c
@@ -0,0 +1,358 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ */
+#include <linux/delay.h>
+#include <linux/firmware.h>
+#include <linux/kernel.h>
+#include <linux/minmax.h>
+#include <linux/module.h>
+#include <linux/slab.h>
+#include <linux/string.h>
+
+#include "aml.h"
+#include "fw.h"
+#include "hif.h"
+
+#define AML_ICCM_ROM_LEN	(224 * 1024)
+#define AML_ICCM_RAM_LEN	(96 * 1024)
+#define AML_DCCM_LEN		(96 * 1024)
+#define AML_SHAREMEM_LEN	(64 * 1024)
+#define AML_SRAM_LEN		(32 * 1024)
+#define AML_SHRAM1_OFFLOAD_LEN	(48 * 1024)
+#define AML_FW_LINE_BYTES	4
+#define AML_FW_LINE_CHARS	9	/* 8 hex chars per line + '\n' */
+#define AML_FW_CHUNK_BYTES	256	/* ICCM ROM verify chunk size */
+#define AML_FW_MIN_SIZE		(AML_ICCM_RAM_LEN + AML_DCCM_LEN + \
+				 AML_ICCM_ROM_LEN + AML_SHAREMEM_LEN)
+
+#define AML_HOST_VERSION	1234
+#define AML_IRQ_TIME_MAX_MS	200
+#define AML_IRQ_TIME_MIN_MS	1
+#define AML_FW_SYNC_DELAY_MS	5000
+#define AML_FW_SYNC_STEP_MS	10
+
+#define AML_ROM_DATA_START	0x0dc0006f
+
+#define AML_DEFAULT_TX_BUF_SIZE			(96 * 1024)
+#define AML_DEFAULT_RX_BUF_SIZE			(92 * 1024)
+#define AML_DEFAULT_RX_BUF2_SIZE		(2 * 1024)
+#define AML_DEFAULT_TX_BUF_LA_DIS_SIZE		(AML_DEFAULT_TX_BUF_SIZE + 32 * 1024)
+#define AML_DEFAULT_RX_BUF_LA_DIS_SIZE		(AML_DEFAULT_RX_BUF_SIZE + 16 * 1024)
+
+#define AML_TX_SML_BUF_NUM			6
+#define AML_TX_MID_BUF_NUM			3
+#define AML_TX_LAG_BUF_NUM			0
+
+#define AML_TXPAGE_NUM_MAX			255
+
+#define AML_TX_INT_BUF_HDR_LEN			4	/* == TX_INT_BUF_HDR_LEN */
+
+MODULE_FIRMWARE(AML_WIFI_FW_DIR "w1*.bin");
+
+static bool aml_fw_wait_alive(struct aml_wifi *aml)
+{
+	u32 vendor = 0;
+	int ret, delay = 0;
+
+	do {
+		ret = aml_hif_mem_read32(aml->hif, AML_WIFI_VENDOR_AMLOGIC_ADDR,
+					 &vendor);
+		if (!ret && vendor == AML_WIFI_VENDOR_AMLOGIC)
+			return true;
+		msleep(AML_FW_SYNC_STEP_MS);
+		delay += AML_FW_SYNC_STEP_MS;
+	} while (delay < AML_FW_SYNC_DELAY_MS);
+
+	dev_err(aml->hif->dev, "failed to check firmware alive: 0x%08x\n", vendor);
+	return false;
+}
+
+static int aml_fw_parse_section(const u8 *src, u8 *dst, u32 len)
+{
+	char tmp[AML_FW_LINE_CHARS];
+	u32 val;
+	int ret, i;
+
+	for (i = 0; i < len / AML_FW_LINE_BYTES; i++) {
+		memcpy(tmp, src, AML_FW_LINE_CHARS - 1);
+		tmp[AML_FW_LINE_CHARS - 1] = '\0';
+		ret = kstrtouint(tmp, 16, &val);
+		if (ret)
+			return ret;
+		put_unaligned(__swab32(val),
+			      (u32 *)(dst + AML_FW_LINE_BYTES * i));
+		src += AML_FW_LINE_CHARS;
+	}
+	return 0;
+}
+
+static int aml_fw_load_section(struct aml_wifi_hif *hif, u32 addr,
+			       const u8 *data, u32 len)
+{
+	u8 *zeros;
+	int ret;
+
+	if (!len)
+		return 0;
+
+	if (data)
+		return aml_hif_fw_download(hif, data, addr, len);
+
+	zeros = kzalloc(len, GFP_KERNEL);
+	if (!zeros)
+		return -ENOMEM;
+	ret = aml_hif_fw_download(hif, zeros, addr, len);
+	kfree(zeros);
+
+	return ret;
+}
+
+static int aml_fw_verify_rom(struct aml_wifi *aml)
+{
+	u8 *scratch;
+	u32 off;
+	int ret = 0;
+
+	scratch = kzalloc(AML_FW_CHUNK_BYTES, GFP_KERNEL);
+	if (!scratch)
+		return -ENOMEM;
+
+	for (off = 0; off < aml->fw_sects.iccm_rom_len;
+	     off += AML_FW_CHUNK_BYTES) {
+		u32 chunk = min_t(u32, aml->fw_sects.iccm_rom_len - off,
+				  AML_FW_CHUNK_BYTES);
+
+		ret = aml_hif_mem_read(aml->hif, scratch,
+				       AML_WIFI_MAC_ICCM_ROM_AHB_BASE + off, chunk);
+		if (ret) {
+			dev_err(aml->hif->dev,
+				"failed to read ICCM_ROM @%#x: %d\n", off, ret);
+			break;
+		}
+		if (memcmp(scratch, aml->fw_sects.iccm_rom + off, chunk)) {
+			dev_err(aml->hif->dev, "ICCM_ROM verify error @%#x\n",
+				off);
+			ret = -EIO;
+			break;
+		}
+	}
+
+	kfree(scratch);
+	return ret;
+}
+
+static void aml_set_hw_config(struct aml_wifi_hw_config *cfg, u32 page_len)
+{
+	u32 tx_buf_size = AML_DEFAULT_TX_BUF_LA_DIS_SIZE;
+	u32 rx_buf_size = AML_DEFAULT_RX_BUF_LA_DIS_SIZE;
+
+	/* boot handshake layout, fw.h: AML_WIFI_FW_IRQ_TIME_ADDR sits right behind
+	 * the struct, so a layout drift would misplace every later
+	 * sram handshake
+	 */
+	BUILD_BUG_ON(sizeof(struct aml_wifi_hw_config) != 44);
+	BUILD_BUG_ON(offsetof(struct aml_wifi_hw_config,
+			      fw_event_address) != 36);
+
+	memset(cfg, 0, sizeof(*cfg));
+
+	cfg->page_len = page_len;
+	cfg->tx_page_num = min_t(u32, AML_TXPAGE_NUM_MAX, tx_buf_size / page_len);
+	cfg->rx_page1_num = rx_buf_size / page_len;
+	cfg->rx_page2_num = AML_DEFAULT_RX_BUF2_SIZE / 1024;
+
+	cfg->bcn_page_num = 0;
+	cfg->tx_sbuf_page_num = AML_TX_SML_BUF_NUM;
+	cfg->tx_mbuf_page_num = AML_TX_MID_BUF_NUM;
+	cfg->tx_lbuf_page_num = AML_TX_LAG_BUF_NUM;
+	cfg->tx_sbuf_len = ALIGN(sizeof(struct aml_wifi_tx_desc_page) + 200 +
+				 AML_TX_INT_BUF_HDR_LEN, 4);
+	cfg->tx_mbuf_len = ALIGN(sizeof(struct aml_wifi_tx_desc_page) + 530 +
+				 AML_TX_INT_BUF_HDR_LEN, 4);
+	cfg->tx_lbuf_len = ALIGN(sizeof(struct aml_wifi_tx_desc_page) + 1560 +
+				 AML_TX_INT_BUF_HDR_LEN, 4);
+	cfg->la_debug_en = 0;
+}
+
+static int aml_fw_cfg(struct aml_wifi *aml)
+{
+	struct aml_wifi_hif *hif = aml->hif;
+	u16 irq_time[2] = { AML_IRQ_TIME_MAX_MS, AML_IRQ_TIME_MIN_MS };
+	int ret;
+
+	aml_set_hw_config(&aml->hw_config, hif->page_len);
+	ret = aml_hif_mem_write(hif, &aml->hw_config, AML_WIFI_HW_CONFIG_ADDR,
+				sizeof(struct aml_wifi_hw_config));
+	if (ret)
+		return ret;
+	ret = aml_hif_mem_write(hif, irq_time, AML_WIFI_FW_IRQ_TIME_ADDR, sizeof(irq_time));
+	if (ret)
+		return ret;
+	return aml_hif_mem_write32(hif, AML_WIFI_HOST_TO_FIRMWARE_FLAGS, 0);
+}
+
+int aml_fw_load_offload(struct aml_wifi *aml)
+{
+	if (!aml->fw_sects.shram1)
+		return -EINVAL;
+
+	return aml_hif_fw_download(aml->hif, aml->fw_sects.shram1,
+				   AML_WIFI_MAC_SHARE_MEM_BASE, AML_SHRAM1_OFFLOAD_LEN);
+}
+
+int aml_fw_download(struct aml_wifi *aml)
+{
+	struct aml_wifi_hif *hif = aml->hif;
+	char filename[AML_WIFI_FW_PATH_LEN];
+	const struct firmware *fw;
+	const u8 *src;
+	u8 *blob;
+	u32 blob_len = AML_ICCM_ROM_LEN + AML_ICCM_RAM_LEN + AML_DCCM_LEN +
+		       AML_SHRAM1_OFFLOAD_LEN + AML_SHAREMEM_LEN;
+	u32 chip_version;
+	u16 irq_time[2] = { AML_IRQ_TIME_MAX_MS, AML_IRQ_TIME_MIN_MS };
+	int ret;
+
+	ret = aml_hif_mem_read32(hif, AML_WIFI_CHIP_VERSION_ADDR, &chip_version);
+	if (ret) {
+		dev_err(hif->dev, "failed to read chip version: %d\n", ret);
+		return ret;
+	}
+	aml->chip_is_revd = chip_version == AML_WIFI_CHIP_ID_REVD;
+	dev_dbg(hif->dev, "download %s fw chip_version_addr:0x%x, val:0x%x\n",
+		aml->chip_is_revd ? "revD" : "revC", AML_WIFI_CHIP_VERSION_ADDR,
+		 chip_version);
+
+	snprintf(filename, sizeof(filename), "%s/%s.bin", AML_WIFI_FW_DIR, hif->firmware_name);
+	ret = request_firmware(&fw, filename, hif->dev);
+	if (ret) {
+		dev_err(hif->dev, "failed to request firmware: %d\n", ret);
+		return ret;
+	}
+
+	if (fw->size < AML_FW_MIN_SIZE) {
+		dev_err(hif->dev, "firmware too small %zu\n", fw->size);
+		release_firmware(fw);
+		return -EINVAL;
+	}
+
+	blob = kzalloc(blob_len, GFP_KERNEL);
+	if (!blob) {
+		release_firmware(fw);
+		return -ENOMEM;
+	}
+	memset(&aml->fw_sects, 0, sizeof(aml->fw_sects));
+	aml->fw_sects.blob = blob;
+	aml->fw_sects.iccm_rom = blob;
+	aml->fw_sects.iccm_rom_len = AML_ICCM_ROM_LEN;
+	aml->fw_sects.iccm_ram = blob + AML_ICCM_ROM_LEN;
+	aml->fw_sects.iccm_ram_len = AML_ICCM_RAM_LEN;
+	aml->fw_sects.dccm = aml->fw_sects.iccm_ram + AML_ICCM_RAM_LEN;
+	aml->fw_sects.dccm_len = AML_DCCM_LEN;
+	aml->fw_sects.shram1 = aml->fw_sects.dccm + AML_DCCM_LEN;
+	aml->fw_sects.sharemem = aml->fw_sects.shram1 + AML_SHRAM1_OFFLOAD_LEN;
+	aml->fw_sects.sharemem_len = AML_SHAREMEM_LEN;
+	aml->fw_sects.sram = NULL;
+	aml->fw_sects.sram_len = AML_SRAM_LEN;
+
+	src = fw->data;
+	ret = aml_fw_parse_section(src, blob, AML_ICCM_ROM_LEN);
+	if (ret)
+		goto err;
+	if (get_unaligned((__le32 *)blob) != cpu_to_le32(AML_ROM_DATA_START)) {
+		ret = -EINVAL;
+		goto err;
+	}
+
+	src += (AML_ICCM_ROM_LEN / AML_FW_LINE_BYTES) * AML_FW_LINE_CHARS;
+	ret = aml_fw_parse_section(src, blob + AML_ICCM_ROM_LEN, AML_ICCM_RAM_LEN);
+	if (ret)
+		goto err;
+
+	src += (AML_ICCM_RAM_LEN / AML_FW_LINE_BYTES) * AML_FW_LINE_CHARS;
+	ret = aml_fw_parse_section(src, aml->fw_sects.dccm, AML_DCCM_LEN);
+	if (ret)
+		goto err;
+
+	src += (AML_DCCM_LEN / AML_FW_LINE_BYTES) * AML_FW_LINE_CHARS;
+	ret = aml_fw_parse_section(src, aml->fw_sects.shram1, AML_SHRAM1_OFFLOAD_LEN);
+	if (ret)
+		goto err;
+
+	src += (AML_SHRAM1_OFFLOAD_LEN / AML_FW_LINE_BYTES) * AML_FW_LINE_CHARS;
+	ret = aml_fw_parse_section(src, aml->fw_sects.sharemem, AML_SHAREMEM_LEN);
+	if (ret)
+		goto err;
+
+	if (hif->rom_verify) {
+		ret = aml_fw_verify_rom(aml);
+		if (ret)
+			goto err;
+	}
+
+	ret = aml_fw_load_section(hif, AML_WIFI_MEM_ICCM_RAM_AHB_BASE,
+				  aml->fw_sects.iccm_ram,
+				  aml->fw_sects.iccm_ram_len);
+	if (ret)
+		goto err;
+	ret = aml_fw_load_section(hif, AML_WIFI_MAC_DCCM_AHB_BASE,
+				  aml->fw_sects.dccm,
+				  ALIGN(aml->fw_sects.dccm_len, 4) -
+				  hif->dccm_rsvd);
+	if (ret)
+		goto err;
+	ret = aml_fw_load_section(hif, AML_WIFI_MAC_SHARE_MEM_CODE_BASE,
+				  aml->fw_sects.sharemem,
+				  aml->fw_sects.sharemem_len);
+	if (ret)
+		goto err;
+	ret = aml_fw_load_section(hif, AML_WIFI_MAC_SRAM_BASE, NULL,
+				  aml->fw_sects.sram_len - hif->sram_rsvd);
+	if (ret)
+		goto err;
+
+	ret = aml_fw_cfg(aml);
+	if (ret)
+		goto err;
+
+	ret = aml_hif_fw_start(hif);
+	if (ret)
+		goto err;
+
+	if (!aml_fw_wait_alive(aml)) {
+		ret = -EIO;
+		goto err;
+	}
+
+	ret = aml_hif_mem_write32(hif, AML_WIFI_HOST_VERSION_ADDR, AML_HOST_VERSION);
+	if (ret)
+		goto err;
+	ret = aml_hif_mem_write(hif, irq_time, AML_WIFI_FW_IRQ_TIME_ADDR, sizeof(irq_time));
+	if (ret)
+		goto err;
+	hif->cmd_seq = 0;
+	WRITE_ONCE(hif->cmd_rsp, false);
+	ret = aml_hif_mem_write32(hif, AML_WIFI_CMD_DOWN_IRQ_ADDR, 0);
+	if (ret)
+		goto err;
+
+	aml_hif_reg_write(hif, AML_TXPAGE_TABLE_RPTR, 0);
+	aml_hif_reg_write(hif, AML_FW_HOST_RX_RPTR, 0);
+	ret = aml_hif_mem_read(hif, &aml->hw_config, AML_WIFI_HW_CONFIG_ADDR,
+			       sizeof(struct aml_wifi_hw_config));
+	if (ret)
+		goto err;
+
+	aml->fw_dl_done = true;
+	release_firmware(fw);
+
+	return 0;
+err:
+	kfree(blob);
+	aml->fw_sects.blob = NULL;
+	release_firmware(fw);
+
+	dev_err(hif->dev, "failed to load firmware: %d\n", ret);
+	return ret;
+}
diff --git a/drivers/net/wireless/amlogic/w165x1/hif.h b/drivers/net/wireless/amlogic/w165x1/hif.h
new file mode 100644
index 000000000000..d7d83d4fe8e2
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/hif.h
@@ -0,0 +1,340 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR MIT) */
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ */
+
+#ifndef _AML_WIFI_HIF_H_
+#define _AML_WIFI_HIF_H_
+
+#include <linux/bitops.h>
+#include <linux/bug.h>
+#include <linux/device.h>
+#include <linux/scatterlist.h>
+#include <linux/wait.h>
+
+#define AML_HIF_BLOCK_SIZE	512
+
+#define AML_HIF_SCAT_ITEMS_MAX		32
+
+#define AML_FW_HOST_IRQ_STS			0xf7f8507c
+#define AML_FW_HOST_IRQ_CLEAR			0xf7f85074
+#define AML_FW_HOST_IRQ_ENABLE			0xf7f85070
+#define AML_FW_HOST_IRQ_CFG			0xf7f85060
+#define AML_FW_HOST_RX_RPTR			0xf7f85080
+#define AML_HOST_FW_IRQ_SET			0xf7f85050	/* host -> fw */
+#define AML_TXPAGE_TABLE_WPTR			0xf7f850ac
+#define AML_TXPAGE_TABLE_RPTR			0xf7f850b0
+#define AML_FW_CMD_REG_BASE			0xf7f86000
+#define AML_FW_CMD_REG_END			0xf7f91000
+
+#define AML_IRQ_TX_ERROR			BIT(0)
+#define AML_IRQ_RX_ERROR			BIT(1)
+#define AML_IRQ_RX_OK				BIT(2)
+#define AML_IRQ_TX_DONE				BIT(3)
+#define AML_IRQ_BCN_SEND_OK_VID0		BIT(4)
+#define AML_IRQ_BCN_SEND_OK_VID1		BIT(5)
+#define AML_IRQ_GOTO_WAKEUP_VID0		BIT(6)
+#define AML_IRQ_GOTO_WAKEUP_VID1		BIT(7)
+#define AML_IRQ_P2P_OPPPS_CWEND_VID0		BIT(8)
+#define AML_IRQ_P2P_OPPPS_CWEND_VID1		BIT(9)
+#define AML_IRQ_FW_EVENT			BIT(10)
+#define AML_IRQ_P2P_NOA_START_VID1		BIT(11)
+#define AML_IRQ_BCN_RECV_OK_VID0		BIT(12)
+#define AML_IRQ_BCN_RECV_OK_VID1		BIT(13)
+#define AML_IRQ_BCN_MISS_VID0			BIT(14)
+#define AML_IRQ_BCN_MISS_VID1			BIT(15)
+#define AML_IRQ_CHAN_SWITCH_COMPLETE		BIT(16)
+#define AML_IRQ_SUSPEND_ACK			BIT(17)
+#define AML_IRQ_RESUME_ACK			BIT(18)
+#define AML_IRQ_CMD_RSP				BIT(22)
+
+#define AML_FW_IRQ_CFG_NO_READ_CLR		BIT(31)
+
+enum aml_wifi_bus_type {
+	AML_BUS_SDIO,
+	AML_BUS_USB,
+};
+
+struct aml_wifi;
+
+#define AML_SG_PAGE_MAX			80
+#define AML_SG_SIZE_MAX			(AML_SG_PAGE_MAX * 2)
+
+struct aml_wifi_hif_scat_item {
+	void *packet;
+	u32 len;
+	u32 page_num;
+};
+
+struct aml_wifi_hif_scat_req {
+	bool free;
+	int scat_count;
+	struct scatterlist sg[AML_SG_SIZE_MAX];
+	struct aml_wifi_hif_scat_item scat_list[AML_HIF_SCAT_ITEMS_MAX];
+};
+
+/**
+ * struct aml_wifi_hif - per-device bus context
+ * @bus:		bus type (SDIO or USB)
+ * @dev:		device backing this hif (SDIO function or USB interface)
+ * @ahw:		back pointer to the core adapter state
+ * @board:		board name from the device tree, selects board quirks
+ * @firmware_name:	firmware image file name
+ * @ops:		bus operations table
+ * @bus_priv:		private bus driver context (struct aml_wifi_sdio or
+ *			struct aml_wifi_usb)
+ * @waitq:		command engine wait queue, woken on AML_IRQ_CMD_RSP
+ * @cmd_seq:		doorbell sequence written to
+ *			AML_WIFI_CMD_DOWN_IRQ_ADDR
+ * @cmd_rsp:		set once AML_IRQ_CMD_RSP arrived and the response is
+ *			ready in the response area
+ * @page_len:		page length programmed in HW_CONFIG, cached for TX
+ *			splitting
+ * @scat_req:		the single preallocated scatter request, recycled
+ *			through @free
+ * @rom_verify:		verify the preburned ROM before download
+ * @dccm_rsvd:		bytes kept free at the end of DCCM
+ * @sram_rsvd:		bytes kept free at the end of SRAM
+ */
+struct aml_wifi_hif {
+	enum aml_wifi_bus_type bus;
+	struct device *dev;
+	struct aml_wifi *ahw;
+	const char *board;
+	const char *firmware_name;
+
+	const struct aml_wifi_hif_ops *ops;
+	void *bus_priv;
+
+	wait_queue_head_t waitq;
+	u32 cmd_seq;
+	bool cmd_rsp;
+
+	u32 page_len;
+
+	struct aml_wifi_hif_scat_req *scat_req;
+
+	bool rom_verify;
+	u32 dccm_rsvd;
+	u32 sram_rsvd;
+};
+
+/**
+ * struct aml_wifi_hif_ops - bus driver operations table
+ *
+ * @can_wowlan: a firmware wake source is wired, wowlan suspend is supported
+ * @rx_skb_queue: RX arrives as skbs the bus queues in aml->rx_skb_q;
+ *	the core never walks the firmware rx ring itself
+ * @rx_hw_rdptr: the bus advances the host rx read pointer itself; when
+ *	false the driver publishes it with RXBUF_RPTR_SET after each read
+ * @fw_tx_page_credit: TX page credits come from the firmware tx_page_counter
+ *	delta; when false the core returns credits per completed host MPDU
+ * @reg_read: read one bus register
+ * @reg_write: write one bus register
+ * @mem_read: read @len bytes from the firmware sram at @addr
+ * @mem_write: write @len bytes to the firmware sram at @addr
+ * @mpdu_pages: firmware pages an MPDU of @mpdu_len occupies
+ * @scat_len: wire length of the page image for an MPDU of @mpdu_len
+ *	(page headers included on USB, raw page length on SDIO)
+ * @send_frame: send one scatter request
+ * @rx_read: pull one RX frame into @buf
+ * @irq_enable: enable or disable the bus interrupt gate
+ * @irq_pending: report whether an interrupt is pending and provide its
+ *	status word
+ * @irq_ack: clear the latched status before dispatch
+ * @irq_rearm: re-open the bus interrupt gate, returns true when more
+ *	status arrived while it was closed
+ * @fw_rx_ptr: firmware rx write pointer in 4 byte units
+ * @fw_download: download one firmware image section: SDIO writes through
+ *	the SRAM window, USB uses the dedicated CMD_DOWNLOAD_WIFI bulk command
+ * @fw_start: release the wifi cpu after the sections and HW_CONFIG are in place
+ * @fw_post_start: optional bus specific init once the fw irq is claimed
+ * @suspend: suspend the bus, @wowlan selects the wowlan variant
+ * @resume: resume the bus
+ */
+struct aml_wifi_hif_ops {
+	bool can_wowlan;
+	bool rx_skb_queue;
+	bool rx_hw_rdptr;
+	bool fw_tx_page_credit;
+
+	u32 (*reg_read)(struct aml_wifi_hif *hif, u32 addr);
+	void (*reg_write)(struct aml_wifi_hif *hif, u32 addr, u32 val);
+	int (*mem_read)(struct aml_wifi_hif *hif, void *buf, u32 addr, u32 len);
+	int (*mem_write)(struct aml_wifi_hif *hif, const void *buf, u32 addr,
+			 u32 len);
+
+	u32 (*mpdu_pages)(struct aml_wifi_hif *hif, u32 mpdu_len);
+	u32 (*scat_len)(struct aml_wifi_hif *hif, u32 mpdu_len);
+	int (*send_frame)(struct aml_wifi_hif *hif,
+			  struct aml_wifi_hif_scat_req *req);
+	int (*rx_read)(struct aml_wifi_hif *hif, void *buf, u32 addr, u32 len);
+
+	void (*irq_enable)(struct aml_wifi_hif *hif, bool enable);
+	bool (*irq_pending)(struct aml_wifi_hif *hif, u32 *irq_status);
+	void (*irq_ack)(struct aml_wifi_hif *hif, u32 irq_status);
+	bool (*irq_rearm)(struct aml_wifi_hif *hif);
+	u32 (*fw_rx_ptr)(struct aml_wifi_hif *hif);
+
+	int (*fw_download)(struct aml_wifi_hif *hif, const void *buf, u32 addr,
+			   u32 len);
+
+	int (*fw_start)(struct aml_wifi_hif *hif);
+	int (*fw_post_start)(struct aml_wifi_hif *hif);
+
+	int (*suspend)(struct aml_wifi_hif *hif, bool wowlan);
+	int (*resume)(struct aml_wifi_hif *hif);
+};
+
+/* convenience register helpers shared by all bus implementations */
+static inline u32 aml_hif_reg_read(struct aml_wifi_hif *hif, u32 addr)
+{
+	WARN_ON_ONCE(addr >= AML_FW_CMD_REG_BASE &&
+		     addr < AML_FW_CMD_REG_END);
+
+	return hif->ops->reg_read(hif, addr);
+}
+
+static inline void aml_hif_reg_write(struct aml_wifi_hif *hif, u32 addr,
+				     u32 val)
+{
+	WARN_ON_ONCE(addr >= AML_FW_CMD_REG_BASE &&
+		     addr < AML_FW_CMD_REG_END);
+
+	hif->ops->reg_write(hif, addr, val);
+}
+
+static inline int aml_hif_mem_read(struct aml_wifi_hif *hif, void *buf,
+				   u32 addr, u32 len)
+{
+	return hif->ops->mem_read(hif, buf, addr, len);
+}
+
+static inline int aml_hif_mem_write(struct aml_wifi_hif *hif,
+				    const void *buf, u32 addr, u32 len)
+{
+	return hif->ops->mem_write(hif, buf, addr, len);
+}
+
+static inline int aml_hif_mem_read32(struct aml_wifi_hif *hif, u32 addr,
+				     u32 *val)
+{
+	u32 tmp = 0;
+	int ret;
+
+	ret = aml_hif_mem_read(hif, &tmp, addr, sizeof(tmp));
+	if (ret)
+		return ret;
+	*val = tmp;
+	return 0;
+}
+
+static inline int aml_hif_mem_write32(struct aml_wifi_hif *hif, u32 addr,
+				      u32 val)
+{
+	return aml_hif_mem_write(hif, &val, addr, sizeof(val));
+}
+
+static inline u32 aml_hif_mpdu_pages(struct aml_wifi_hif *hif, u32 mpdu_len)
+{
+	return hif->ops->mpdu_pages(hif, mpdu_len);
+}
+
+static inline u32 aml_hif_scat_len(struct aml_wifi_hif *hif, u32 mpdu_len)
+{
+	return hif->ops->scat_len(hif, mpdu_len);
+}
+
+static inline int aml_hif_fw_download(struct aml_wifi_hif *hif,
+				      const void *buf, u32 addr, u32 len)
+{
+	return hif->ops->fw_download(hif, buf, addr, len);
+}
+
+static inline int aml_hif_fw_start(struct aml_wifi_hif *hif)
+{
+	return hif->ops->fw_start(hif);
+}
+
+static inline int aml_hif_fw_post_start(struct aml_wifi_hif *hif)
+{
+	if (!hif->ops->fw_post_start)
+		return 0;
+
+	return hif->ops->fw_post_start(hif);
+}
+
+static inline int aml_hif_send_frame(struct aml_wifi_hif *hif,
+				     struct aml_wifi_hif_scat_req *req)
+{
+	return hif->ops->send_frame(hif, req);
+}
+
+static inline int aml_hif_rx_read(struct aml_wifi_hif *hif, void *buf,
+				  u32 addr, u32 len)
+{
+	return hif->ops->rx_read(hif, buf, addr, len);
+}
+
+static inline u32 aml_hif_fw_rx_ptr(struct aml_wifi_hif *hif)
+{
+	return hif->ops->fw_rx_ptr(hif);
+}
+
+/* irq gate control and pending status probe */
+static inline void aml_hif_irq_enable(struct aml_wifi_hif *hif, bool enable)
+{
+	hif->ops->irq_enable(hif, enable);
+}
+
+static inline bool aml_hif_irq_pending(struct aml_wifi_hif *hif,
+				       u32 *irq_status)
+{
+	return hif->ops->irq_pending(hif, irq_status);
+}
+
+static inline void aml_hif_irq_ack(struct aml_wifi_hif *hif, u32 irq_status)
+{
+	if (hif->ops->irq_ack)
+		hif->ops->irq_ack(hif, irq_status);
+}
+
+static inline bool aml_hif_irq_rearm(struct aml_wifi_hif *hif)
+{
+	if (hif->ops->irq_rearm)
+		return hif->ops->irq_rearm(hif);
+	return false;
+}
+
+static inline bool aml_hif_can_wowlan(struct aml_wifi_hif *hif)
+{
+	return hif->ops->can_wowlan;
+}
+
+static inline bool aml_hif_rx_skb_queue(struct aml_wifi_hif *hif)
+{
+	return hif->ops->rx_skb_queue;
+}
+
+static inline bool aml_hif_rx_hw_rdptr(struct aml_wifi_hif *hif)
+{
+	return hif->ops->rx_hw_rdptr;
+}
+
+static inline bool aml_hif_fw_tx_page_credit(struct aml_wifi_hif *hif)
+{
+	return hif->ops->fw_tx_page_credit;
+}
+
+/* power */
+static inline int aml_hif_suspend(struct aml_wifi_hif *hif, bool wowlan)
+{
+	return hif->ops->suspend(hif, wowlan);
+}
+
+static inline int aml_hif_resume(struct aml_wifi_hif *hif)
+{
+	return hif->ops->resume(hif);
+}
+
+#endif /* _AML_WIFI_HIF_H_ */
diff --git a/drivers/net/wireless/amlogic/w165x1/init.c b/drivers/net/wireless/amlogic/w165x1/init.c
new file mode 100644
index 000000000000..5ff7efeb09a7
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/init.c
@@ -0,0 +1,630 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ */
+
+#include <linux/clk.h>
+#include <linux/device.h>
+#include <linux/etherdevice.h>
+#include <linux/init.h>
+#include <linux/kernel.h>
+#include <linux/module.h>
+#include <linux/netdevice.h>
+#include <linux/of.h>
+#include <linux/skbuff.h>
+#include <linux/slab.h>
+#include <linux/workqueue.h>
+
+#include "aml.h"
+#include "cmdevt.h"
+#include "fw.h"
+#include "hif.h"
+#include "mac.h"
+#include "rx.h"
+#include "sdio.h"
+#include "tx.h"
+#include "usb.h"
+
+static const struct ieee80211_rate aml_rates[] = {
+	{ .bitrate = 10, .hw_value = AML_WIFI_HW_RATE_1M,
+	  .flags = IEEE80211_RATE_SHORT_PREAMBLE },
+	{ .bitrate = 20, .hw_value = AML_WIFI_HW_RATE_2M,
+	  .flags = IEEE80211_RATE_SHORT_PREAMBLE },
+	{ .bitrate = 55, .hw_value = AML_WIFI_HW_RATE_5M,
+	  .flags = IEEE80211_RATE_SHORT_PREAMBLE },
+	{ .bitrate = 110, .hw_value = AML_WIFI_HW_RATE_11M,
+	  .flags = IEEE80211_RATE_SHORT_PREAMBLE },
+	{ .bitrate = 60,  .hw_value = AML_WIFI_HW_RATE_6M },
+	{ .bitrate = 90,  .hw_value = AML_WIFI_HW_RATE_9M },
+	{ .bitrate = 120, .hw_value = AML_WIFI_HW_RATE_12M },
+	{ .bitrate = 180, .hw_value = AML_WIFI_HW_RATE_18M },
+	{ .bitrate = 240, .hw_value = AML_WIFI_HW_RATE_24M },
+	{ .bitrate = 360, .hw_value = AML_WIFI_HW_RATE_36M },
+	{ .bitrate = 480, .hw_value = AML_WIFI_HW_RATE_48M },
+	{ .bitrate = 540, .hw_value = AML_WIFI_HW_RATE_54M },
+};
+
+static const struct ieee80211_channel aml_2ghz_chans[] = {
+	{ .center_freq = 2412, .hw_value = 1 },
+	{ .center_freq = 2417, .hw_value = 2 },
+	{ .center_freq = 2422, .hw_value = 3 },
+	{ .center_freq = 2427, .hw_value = 4 },
+	{ .center_freq = 2432, .hw_value = 5 },
+	{ .center_freq = 2437, .hw_value = 6 },
+	{ .center_freq = 2442, .hw_value = 7 },
+	{ .center_freq = 2447, .hw_value = 8 },
+	{ .center_freq = 2452, .hw_value = 9 },
+	{ .center_freq = 2457, .hw_value = 10 },
+	{ .center_freq = 2462, .hw_value = 11 },
+	{ .center_freq = 2467, .hw_value = 12 },
+	{ .center_freq = 2472, .hw_value = 13 },
+	{ .center_freq = 2484, .hw_value = 14 },
+};
+
+static const struct ieee80211_channel aml_5ghz_chans[] = {
+	{ .center_freq = 5180, .hw_value = 36 },
+	{ .center_freq = 5200, .hw_value = 40 },
+	{ .center_freq = 5220, .hw_value = 44 },
+	{ .center_freq = 5240, .hw_value = 48 },
+	{ .center_freq = 5260, .hw_value = 52 },
+	{ .center_freq = 5280, .hw_value = 56 },
+	{ .center_freq = 5300, .hw_value = 60 },
+	{ .center_freq = 5320, .hw_value = 64 },
+	{ .center_freq = 5500, .hw_value = 100 },
+	{ .center_freq = 5520, .hw_value = 104 },
+	{ .center_freq = 5540, .hw_value = 108 },
+	{ .center_freq = 5560, .hw_value = 112 },
+	{ .center_freq = 5580, .hw_value = 116 },
+	{ .center_freq = 5600, .hw_value = 120 },
+	{ .center_freq = 5620, .hw_value = 124 },
+	{ .center_freq = 5640, .hw_value = 128 },
+	{ .center_freq = 5660, .hw_value = 132 },
+	{ .center_freq = 5680, .hw_value = 136 },
+	{ .center_freq = 5700, .hw_value = 140 },
+	{ .center_freq = 5720, .hw_value = 144 },
+	{ .center_freq = 5745, .hw_value = 149 },
+	{ .center_freq = 5765, .hw_value = 153 },
+	{ .center_freq = 5785, .hw_value = 157 },
+	{ .center_freq = 5805, .hw_value = 161 },
+	{ .center_freq = 5825, .hw_value = 165 },
+};
+
+static const u8 aml_he_ppe_thres[] = { 0x1c, 0xc7 };
+
+static __le16 aml_mcs_map(unsigned int nss, u16 mcs)
+{
+	int stream;
+	u16 map = 0;
+
+	for (stream = 0; stream < NL80211_HE_NSS_MAX; stream++) {
+		u16 field = stream < nss ? mcs :
+			    IEEE80211_HE_MCS_NOT_SUPPORTED;
+
+		map |= field << (2 * stream);
+	}
+
+	return cpu_to_le16(map);
+}
+
+#define AML_HE_IFTYPE_NUM	2
+
+static int aml_he_cap_init(struct ieee80211_supported_band *sband)
+{
+	struct ieee80211_sband_iftype_data *caps;
+	struct ieee80211_sta_he_cap *he_cap;
+	__le16 mcs;
+	u8 width;
+	int i;
+
+	caps = kcalloc(AML_HE_IFTYPE_NUM, sizeof(*caps), GFP_KERNEL);
+	if (!caps)
+		return -ENOMEM;
+
+	width = sband->band == NL80211_BAND_2GHZ ?
+		IEEE80211_HE_PHY_CAP0_CHANNEL_WIDTH_SET_40MHZ_IN_2G :
+		IEEE80211_HE_PHY_CAP0_CHANNEL_WIDTH_SET_40MHZ_80MHZ_IN_5G;
+
+	caps[0].types_mask = BIT(NL80211_IFTYPE_STATION);
+	caps[1].types_mask = BIT(NL80211_IFTYPE_AP);
+
+	for (i = 0; i < AML_HE_IFTYPE_NUM; i++) {
+		he_cap = &caps[i].he_cap;
+		he_cap->has_he = true;
+		he_cap->he_cap_elem.mac_cap_info[0] =
+			IEEE80211_HE_MAC_CAP0_HTC_HE;
+		he_cap->he_cap_elem.mac_cap_info[3] =
+			IEEE80211_HE_MAC_CAP3_OMI_CONTROL |
+			IEEE80211_HE_MAC_CAP3_MAX_AMPDU_LEN_EXP_EXT_3;
+		he_cap->he_cap_elem.mac_cap_info[4] =
+			IEEE80211_HE_MAC_CAP4_AMSDU_IN_AMPDU;
+		he_cap->he_cap_elem.phy_cap_info[0] = width;
+		he_cap->he_cap_elem.phy_cap_info[1] =
+			IEEE80211_HE_PHY_CAP1_LDPC_CODING_IN_PAYLOAD |
+			IEEE80211_HE_PHY_CAP1_HE_LTF_AND_GI_FOR_HE_PPDUS_0_8US;
+		he_cap->he_cap_elem.phy_cap_info[2] =
+			IEEE80211_HE_PHY_CAP2_STBC_RX_UNDER_80MHZ;
+		he_cap->he_cap_elem.phy_cap_info[6] =
+			IEEE80211_HE_PHY_CAP6_PPE_THRESHOLD_PRESENT;
+		if (caps[i].types_mask & BIT(NL80211_IFTYPE_STATION)) {
+			he_cap->he_cap_elem.phy_cap_info[4] =
+				IEEE80211_HE_PHY_CAP4_SU_BEAMFORMEE;
+			he_cap->he_cap_elem.phy_cap_info[5] =
+				IEEE80211_HE_PHY_CAP5_NG16_SU_FEEDBACK;
+			he_cap->he_cap_elem.phy_cap_info[6] |=
+				IEEE80211_HE_PHY_CAP6_CODEBOOK_SIZE_42_SU;
+		}
+		mcs = aml_mcs_map(AML_MAX_NSS, IEEE80211_HE_MCS_SUPPORT_0_11);
+		he_cap->he_mcs_nss_supp.rx_mcs_80 = mcs;
+		he_cap->he_mcs_nss_supp.tx_mcs_80 = mcs;
+		mcs = aml_mcs_map(0, IEEE80211_HE_MCS_SUPPORT_0_11);
+		he_cap->he_mcs_nss_supp.rx_mcs_160 = mcs;
+		he_cap->he_mcs_nss_supp.tx_mcs_160 = mcs;
+		he_cap->he_mcs_nss_supp.rx_mcs_80p80 = mcs;
+		he_cap->he_mcs_nss_supp.tx_mcs_80p80 = mcs;
+		he_cap->ppe_thres[0] =
+			FIELD_PREP(IEEE80211_PPE_THRES_NSS_MASK, AML_MAX_NSS - 1) |
+			FIELD_PREP(IEEE80211_PPE_THRES_RU_INDEX_BITMASK_MASK, GENMASK(2, 0));
+		memcpy(&he_cap->ppe_thres[1], aml_he_ppe_thres, sizeof(aml_he_ppe_thres));
+	}
+
+	_ieee80211_set_sband_iftype_data(sband, caps, AML_HE_IFTYPE_NUM);
+
+	return 0;
+}
+
+static int aml_band_init(struct ieee80211_supported_band *sband,
+			 enum nl80211_band band,
+			 const struct ieee80211_channel *chans, int n_channels,
+			 const struct ieee80211_rate *rates, int n_rates)
+{
+	int ret;
+
+	sband->channels = kmemdup(chans, n_channels * sizeof(*chans),
+				  GFP_KERNEL);
+	sband->bitrates = kmemdup(rates, n_rates * sizeof(*rates), GFP_KERNEL);
+	if (!sband->channels || !sband->bitrates) {
+		kfree(sband->channels);
+		kfree(sband->bitrates);
+		sband->channels = NULL;
+		sband->bitrates = NULL;
+		return -ENOMEM;
+	}
+
+	sband->band = band;
+	sband->n_channels = n_channels;
+	sband->n_bitrates = n_rates;
+
+	sband->ht_cap.ht_supported = true;
+	sband->ht_cap.cap = IEEE80211_HT_CAP_SUP_WIDTH_20_40 |
+			    IEEE80211_HT_CAP_SGI_20 |
+			    IEEE80211_HT_CAP_SGI_40 |
+			    IEEE80211_HT_CAP_DSSSCCK40 |
+			    IEEE80211_HT_CAP_MAX_AMSDU;
+	sband->ht_cap.ampdu_factor = IEEE80211_HT_MAX_AMPDU_16K;
+	sband->ht_cap.ampdu_density = IEEE80211_HT_MPDU_DENSITY_NONE;
+	sband->ht_cap.mcs.rx_mask[0] = AML_HT_MCS_RX_SINGLE_STREAM;
+	sband->ht_cap.mcs.rx_mask[4] = AML_HT_MCS_RX_MCS32;
+	sband->ht_cap.mcs.tx_params = IEEE80211_HT_MCS_TX_DEFINED;
+
+	sband->vht_cap.vht_supported = true;
+	sband->vht_cap.cap = IEEE80211_VHT_CAP_MAX_MPDU_LENGTH_3895 |
+			     IEEE80211_VHT_CAP_MAX_MPDU_LENGTH_7991 |
+			     IEEE80211_VHT_CAP_MAX_MPDU_LENGTH_11454 |
+			     IEEE80211_VHT_CAP_RXLDPC |
+			     IEEE80211_VHT_CAP_SHORT_GI_80 |
+			     IEEE80211_VHT_CAP_RXSTBC_1 |
+			     IEEE80211_VHT_CAP_SU_BEAMFORMEE_CAPABLE |
+			     IEEE80211_VHT_CAP_BEAMFORMEE_STS_MASK |
+			     IEEE80211_VHT_CAP_MAX_A_MPDU_LENGTH_EXPONENT_MASK;
+	sband->vht_cap.vht_mcs.rx_mcs_map =
+		aml_mcs_map(AML_MAX_NSS, IEEE80211_VHT_MCS_SUPPORT_0_9);
+	sband->vht_cap.vht_mcs.tx_mcs_map =
+		aml_mcs_map(AML_MAX_NSS, IEEE80211_VHT_MCS_SUPPORT_0_9);
+	sband->vht_cap.vht_mcs.rx_highest =
+		cpu_to_le16(AML_VHT_MCS_HIGHEST_RATE);
+	sband->vht_cap.vht_mcs.tx_highest =
+		cpu_to_le16(AML_VHT_MCS_HIGHEST_RATE);
+
+	ret = aml_he_cap_init(sband);
+	if (ret) {
+		kfree(sband->channels);
+		kfree(sband->bitrates);
+		sband->channels = NULL;
+		sband->bitrates = NULL;
+		return ret;
+	}
+
+	return 0;
+}
+
+static void aml_wiphy_bands_cleanup(struct aml_wifi *aml)
+{
+	struct wiphy *wiphy = aml->hw->wiphy;
+	int band;
+
+	for (band = 0; band < NUM_NL80211_BANDS; band++) {
+		kfree(aml->bands[band].channels);
+		kfree(aml->bands[band].bitrates);
+		aml->bands[band].channels = NULL;
+		aml->bands[band].bitrates = NULL;
+		kfree((__force void *)aml->bands[band].iftype_data);
+		aml->bands[band].iftype_data = NULL;
+		aml->bands[band].n_iftype_data = 0;
+		wiphy->bands[band] = NULL;
+	}
+}
+
+static int aml_wiphy_bands_init(struct aml_wifi *aml)
+{
+	struct wiphy *wiphy = aml->hw->wiphy;
+	int ret;
+
+	ret = aml_band_init(&aml->bands[NL80211_BAND_2GHZ],
+			    NL80211_BAND_2GHZ, aml_2ghz_chans,
+			    ARRAY_SIZE(aml_2ghz_chans), aml_rates,
+			    ARRAY_SIZE(aml_rates));
+	if (ret)
+		goto err;
+
+	ret = aml_band_init(&aml->bands[NL80211_BAND_5GHZ],
+			    NL80211_BAND_5GHZ, aml_5ghz_chans,
+			    ARRAY_SIZE(aml_5ghz_chans),
+			    aml_rates + AML_WIFI_HW_RATE_6M,
+			    ARRAY_SIZE(aml_rates) - AML_WIFI_HW_RATE_6M);
+	if (ret)
+		goto err;
+
+	wiphy->bands[NL80211_BAND_2GHZ] = &aml->bands[NL80211_BAND_2GHZ];
+	wiphy->bands[NL80211_BAND_5GHZ] = &aml->bands[NL80211_BAND_5GHZ];
+
+	return 0;
+
+err:
+	aml_wiphy_bands_cleanup(aml);
+	return ret;
+}
+
+static const u32 aml_cipher_suites[] = {
+	WLAN_CIPHER_SUITE_WEP40,
+	WLAN_CIPHER_SUITE_WEP104,
+	WLAN_CIPHER_SUITE_TKIP,
+	WLAN_CIPHER_SUITE_CCMP,
+	WLAN_CIPHER_SUITE_CCMP_256,
+	WLAN_CIPHER_SUITE_GCMP,
+	WLAN_CIPHER_SUITE_GCMP_256,
+	WLAN_CIPHER_SUITE_AES_CMAC,
+	WLAN_CIPHER_SUITE_BIP_GMAC_256,
+	WLAN_CIPHER_SUITE_BIP_GMAC_128,
+	WLAN_CIPHER_SUITE_BIP_CMAC_256,
+};
+
+static const struct ieee80211_iface_limit aml_if_limits[] = {
+	{ .max = 1, .types = BIT(NL80211_IFTYPE_STATION) },
+	{ .max = 1, .types = BIT(NL80211_IFTYPE_AP) },
+};
+
+static const struct ieee80211_iface_combination aml_if_comb = {
+	.limits = aml_if_limits,
+	.n_limits = ARRAY_SIZE(aml_if_limits),
+	.max_interfaces = 2,
+	.num_different_channels = 1,
+	.beacon_int_min_gcd = 100,
+};
+
+static int aml_napi_init(struct aml_wifi *aml)
+{
+	aml->napi_dev = alloc_netdev_dummy(0);
+	if (!aml->napi_dev)
+		return -ENOMEM;
+
+	snprintf(aml->napi_dev->name, sizeof(aml->napi_dev->name), "%s",
+		 wiphy_name(aml->hw->wiphy));
+	netif_napi_add(aml->napi_dev, &aml->napi, aml_rx_poll);
+	napi_enable(&aml->napi);
+
+	return 0;
+}
+
+static void aml_napi_exit(struct aml_wifi *aml)
+{
+	if (!aml->napi_dev)
+		return;
+
+	napi_disable(&aml->napi);
+	netif_napi_del(&aml->napi);
+	free_netdev(aml->napi_dev);
+	aml->napi_dev = NULL;
+}
+
+static void aml_rx_skb_purge(struct aml_wifi *aml)
+{
+	struct sk_buff *skb;
+
+	while ((skb = skb_dequeue(&aml->rx_skb_q)))
+		dev_kfree_skb_any(skb);
+}
+
+static const struct wiphy_wowlan_support aml_wowlan_support = {
+	.flags = WIPHY_WOWLAN_ANY | WIPHY_WOWLAN_MAGIC_PKT |
+		 WIPHY_WOWLAN_DISCONNECT |
+		 WIPHY_WOWLAN_EAP_IDENTITY_REQ | WIPHY_WOWLAN_4WAY_HANDSHAKE,
+	.n_patterns = 4,
+	.pattern_max_len = 52,
+	.pattern_min_len = 1,
+	.max_pkt_offset = 0,
+};
+
+int aml_wifi_probe(struct aml_wifi_hif *hif)
+{
+	struct ieee80211_hw *hw;
+	struct aml_wifi *aml;
+	bool irq_enabled = false;
+	int ret;
+
+	init_waitqueue_head(&hif->waitq);
+
+	ret = aml_tx_scat_req_init(hif);
+	if (ret)
+		return ret;
+
+	hw = ieee80211_alloc_hw(sizeof(struct aml_wifi), &aml_mac_ops);
+	if (!hw) {
+		aml_tx_scat_req_cleanup(hif);
+		return -ENOMEM;
+	}
+
+	aml = aml_wifi_hw_from_mac80211(hw);
+	aml->hif = hif;
+	aml->hw = hw;
+	hif->ahw = aml;
+
+	SET_IEEE80211_DEV(hw, hif->dev);
+
+	mutex_init(&aml->cmd_mutex);
+	mutex_init(&aml->txc_mutex);
+	mutex_init(&aml->chsw_mutex);
+	spin_lock_init(&aml->txc_lock);
+	spin_lock_init(&aml->rx_lock);
+	skb_queue_head_init(&aml->rx_skb_q);
+	INIT_LIST_HEAD(&aml->tx_queue);
+	spin_lock_init(&aml->tx_queue_lock);
+	init_waitqueue_head(&aml->tx_wait);
+	INIT_WORK(&aml->tx_work, aml_tx_work);
+	INIT_DELAYED_WORK(&aml->tx_retry_work, aml_tx_retry_work);
+	INIT_WORK(&aml->irq_work, aml_wifi_irq_work);
+	init_completion(&aml->chsw_done);
+	init_completion(&aml->suspend_ack);
+	init_completion(&aml->resume_ack);
+	init_completion(&aml->wowlan_event);
+
+	aml->txc = kzalloc_obj(*aml->txc);
+	aml->wq = alloc_ordered_workqueue(KBUILD_MODNAME "_tx", WQ_HIGHPRI);
+	ret = (!aml->txc || !aml->wq) ? -ENOMEM : 0;
+	if (ret)
+		goto err_free_hw;
+
+	aml->irq_wq = alloc_ordered_workqueue(KBUILD_MODNAME "_irq", WQ_HIGHPRI);
+	if (!aml->irq_wq) {
+		ret = -ENOMEM;
+		goto err_free_hw;
+	}
+
+	hw->queues = IEEE80211_NUM_ACS;
+	hw->max_rates = IEEE80211_TX_MAX_RATES;
+	hw->max_rate_tries = AML_TX_MAX_RATE_TRIES;
+	hw->max_rx_aggregation_subframes = IEEE80211_MAX_AMPDU_BUF_HT;
+	hw->max_tx_aggregation_subframes = IEEE80211_MAX_AMPDU_BUF_HT;
+	hw->extra_tx_headroom = AML_TX_HEADROOM;
+	hw->sta_data_size = sizeof(struct aml_wifi_sta);
+	hw->vif_data_size = sizeof(struct aml_wifi_vif);
+	hw->wiphy->interface_modes = BIT(NL80211_IFTYPE_STATION) |
+				     BIT(NL80211_IFTYPE_AP);
+	hw->wiphy->iface_combinations = &aml_if_comb;
+	hw->wiphy->n_iface_combinations = 1;
+	hw->wiphy->reg_notifier = aml_reg_notifier;
+
+	hw->wiphy->cipher_suites = aml_cipher_suites;
+	hw->wiphy->n_cipher_suites = ARRAY_SIZE(aml_cipher_suites);
+
+	ret = aml_wiphy_bands_init(aml);
+	if (ret)
+		goto err_free_hw;
+
+	ret = aml_fw_download(aml);
+	if (ret)
+		goto err_free_hw;
+
+	aml->rx_batch_len = aml->hw_config.rx_page1_num * hif->page_len;
+	aml->rx_batch = kzalloc(aml->rx_batch_len, GFP_KERNEL);
+	if (!aml->rx_batch) {
+		ret = -ENOMEM;
+		goto err_free_hw;
+	}
+
+	ret = aml_napi_init(aml);
+	if (ret)
+		goto err_free_hw;
+
+	aml_hif_irq_enable(hif, true);
+	irq_enabled = true;
+
+	ret = aml_hif_fw_post_start(hif);
+	if (ret)
+		goto err_free_hw;
+
+	if (aml_fw_get_mac(aml, hw->wiphy->perm_addr)) {
+		dev_info(hif->dev, "Use random MAC address\n");
+		eth_random_addr(hw->wiphy->perm_addr);
+	}
+	atomic_set(&aml->tx_page_free, aml->hw_config.tx_page_num);
+
+	aml_cmd_mcc_init(aml);
+
+	aml_fw_cfg_cali_param(aml);
+	aml_fw_cfg_regdom_param(aml, 0);
+
+	ret = aml_cmd_get_fw_capa(aml);
+	if (ret)
+		goto err_free_hw;
+
+	ieee80211_hw_set(hw, MFP_CAPABLE);
+	ieee80211_hw_set(hw, SIGNAL_DBM);
+	ieee80211_hw_set(hw, REPORTS_TX_ACK_STATUS);
+	ieee80211_hw_set(hw, AMPDU_AGGREGATION);
+	ieee80211_hw_set(hw, TX_AMSDU);
+	ieee80211_hw_set(hw, SUPPORTS_AMSDU_IN_AMPDU);
+	ieee80211_hw_set(hw, SUPPORT_FAST_XMIT);
+
+	if (aml_fw_capa_supported(aml, AML_WIFI_SUPPORTS_PS))
+		ieee80211_hw_set(hw, SUPPORTS_PS);
+	if (aml_fw_capa_supported(aml, AML_WIFI_PS_NULLFUNC_STACK))
+		ieee80211_hw_set(hw, PS_NULLFUNC_STACK);
+	if (aml_fw_capa_supported(aml, AML_WIFI_SUPPORTS_DYNAMIC_PS))
+		ieee80211_hw_set(hw, SUPPORTS_DYNAMIC_PS);
+	if (aml_fw_capa_supported(aml, AML_WIFI_CONNECTION_MONITOR))
+		ieee80211_hw_set(hw, CONNECTION_MONITOR);
+	if (aml_fw_capa_supported(aml, AML_WIFI_TIMING_BEACON_ONLY))
+		ieee80211_hw_set(hw, TIMING_BEACON_ONLY);
+	if (aml_fw_capa_supported(aml, AML_WIFI_SUPPORTS_TX_FRAG))
+		ieee80211_hw_set(hw, SUPPORTS_TX_FRAG);
+
+	if (aml_hif_can_wowlan(hif))
+		hw->wiphy->wowlan = &aml_wowlan_support;
+
+	ret = ieee80211_register_hw(hw);
+	if (ret)
+		goto err_free_hw;
+
+	aml->registered = true;
+
+	return 0;
+
+err_free_hw:
+	aml->removed = true;
+	if (irq_enabled)
+		aml_hif_irq_enable(hif, false);
+	if (aml->irq_wq) {
+		cancel_work_sync(&aml->irq_work);
+		destroy_workqueue(aml->irq_wq);
+		aml->irq_wq = NULL;
+	}
+	aml_napi_exit(aml);
+	aml_rx_skb_purge(aml);
+	if (aml->wq) {
+		destroy_workqueue(aml->wq);
+		aml->wq = NULL;
+	}
+	kfree(aml->rx_batch);
+	aml->rx_batch = NULL;
+	kfree(aml->fw_sects.blob);
+	aml->fw_sects.blob = NULL;
+	kfree(aml->txc);
+	aml_wiphy_bands_cleanup(aml);
+	ieee80211_free_hw(hw);
+	hif->ahw = NULL;
+	aml_tx_scat_req_cleanup(hif);
+	return ret;
+}
+
+void aml_wifi_remove(struct aml_wifi_hif *hif)
+{
+	struct aml_wifi *aml = hif->ahw;
+	struct ieee80211_hw *hw = aml ? aml->hw : NULL;
+
+	if (!aml)
+		return;
+	if (aml->registered) {
+		aml->registered = false;
+		ieee80211_unregister_hw(hw);
+	}
+
+	aml->removed = true;
+	complete(&aml->suspend_ack);
+	complete(&aml->resume_ack);
+
+	aml_hif_irq_enable(hif, false);
+
+	cancel_work_sync(&aml->irq_work);
+	aml_napi_exit(aml);
+	aml_rx_skb_purge(aml);
+
+	if (aml->irq_wq) {
+		destroy_workqueue(aml->irq_wq);
+		aml->irq_wq = NULL;
+	}
+
+	if (aml->wq) {
+		cancel_delayed_work_sync(&aml->tx_retry_work);
+		cancel_work_sync(&aml->tx_work);
+		destroy_workqueue(aml->wq);
+		aml->wq = NULL;
+	}
+
+	aml_tx_free(aml);
+	aml_tx_queue_purge(aml);
+	kfree(aml->rx_batch);
+	aml->rx_batch = NULL;
+	kfree(aml->fw_sects.blob);
+	aml->fw_sects.blob = NULL;
+	kfree(aml->txc);
+	aml_wiphy_bands_cleanup(aml);
+	ieee80211_free_hw(hw);
+	hif->ahw = NULL;
+	aml_tx_scat_req_cleanup(hif);
+}
+
+int aml_of_probe(struct aml_wifi_hif *hif)
+{
+	struct device_node *np = hif->dev->of_node;
+	const char *prop;
+	struct clk *clk;
+	int err;
+
+	if (!np)
+		return -ENODEV;
+
+	clk = devm_clk_get_optional_enabled_with_rate(hif->dev, "lpo", 32768);
+	if (IS_ERR(clk))
+		return PTR_ERR(clk);
+
+	err = of_property_read_string(np, "firmware-name", &hif->firmware_name);
+	if (err)
+		return err;
+	err = of_property_read_string(np, "board-type", &prop);
+	if (!err)
+		hif->board = prop;
+	else
+		hif->board = NULL;
+	return 0;
+}
+
+static int __init aml_wifi_init(void)
+{
+	int ret;
+
+	ret = aml_sdio_register();
+	if (ret)
+		return ret;
+
+	ret = aml_usb_register();
+	if (ret)
+		aml_sdio_unregister();
+
+	return ret;
+}
+
+static void __exit aml_wifi_exit(void)
+{
+	aml_usb_unregister();
+	aml_sdio_unregister();
+}
+
+module_init(aml_wifi_init);
+module_exit(aml_wifi_exit);
+
+MODULE_AUTHOR("Yuanjiang Li <yuanjiang.li@amlogic.com>");
+MODULE_AUTHOR("Keguang Zhang <kelvin.zhang@amlogic.com>");
+MODULE_AUTHOR("Shan Li <shan.li@amlogic.com>");
+MODULE_AUTHOR("Xiaoyu Xu <xiaoyu.xu@amlogic.com>");
+MODULE_DESCRIPTION("Amlogic mac80211 Wi-Fi driver");
+MODULE_LICENSE("GPL");
diff --git a/drivers/net/wireless/amlogic/w165x1/irq.c b/drivers/net/wireless/amlogic/w165x1/irq.c
new file mode 100644
index 000000000000..4e9b36f37e74
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/irq.c
@@ -0,0 +1,82 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ */
+#include <linux/kernel.h>
+#include <linux/workqueue.h>
+
+#include "aml.h"
+#include "cmdevt.h"
+#include "hif.h"
+#include "rx.h"
+#include "tx.h"
+
+static void aml_wifi_irq_handler(struct aml_wifi *aml, u32 irq_status)
+{
+	struct aml_wifi_hif *hif = aml->hif;
+
+	if (hif->bus != AML_BUS_USB && (irq_status & AML_IRQ_RX_OK))
+		aml_rx_process(aml, aml_hif_fw_rx_ptr(hif));
+
+	if (irq_status & AML_IRQ_TX_DONE)
+		aml_tx_done(aml);
+
+	if (irq_status & AML_IRQ_FW_EVENT)
+		aml_event_handler(aml);
+
+	if (irq_status & AML_IRQ_CHAN_SWITCH_COMPLETE)
+		complete(&aml->chsw_done);
+
+	if (irq_status & AML_IRQ_CMD_RSP) {
+		WRITE_ONCE(hif->cmd_rsp, true);
+		wake_up(&hif->waitq);
+	}
+
+	if (irq_status & AML_IRQ_SUSPEND_ACK)
+		complete(&aml->suspend_ack);
+	if (irq_status & AML_IRQ_RESUME_ACK)
+		complete(&aml->resume_ack);
+
+	if (irq_status & (AML_IRQ_TX_ERROR | AML_IRQ_RX_ERROR))
+		dev_err_ratelimited(hif->dev, "FW IRQ error 0x%08x\n",
+				    irq_status);
+}
+
+void aml_wifi_irq_work(struct work_struct *work)
+{
+	struct aml_wifi *aml = container_of(work, struct aml_wifi, irq_work);
+	struct aml_wifi_hif *hif = aml->hif;
+	u32 status;
+	int rounds;
+
+	if (aml->removed)
+		return;
+
+	for (rounds = 0; rounds < 32; rounds++) {
+		status = 0;
+		if (!aml_hif_irq_pending(hif, &status) || !status)
+			break;
+
+		aml_hif_irq_ack(hif, status);
+		if (aml->removed)
+			break;
+
+		aml_wifi_irq_handler(aml, status);
+	}
+
+	if (!aml->removed && aml_hif_irq_rearm(hif))
+		queue_work(aml->irq_wq, &aml->irq_work);
+}
+
+void aml_wifi_irq(struct aml_wifi_hif *hif)
+{
+	struct aml_wifi *aml;
+
+	if (!hif)
+		return;
+	aml = hif->ahw;
+	if (!aml || aml->removed || !aml->irq_wq)
+		return;
+
+	queue_work(aml->irq_wq, &aml->irq_work);
+}
diff --git a/drivers/net/wireless/amlogic/w165x1/mac.c b/drivers/net/wireless/amlogic/w165x1/mac.c
new file mode 100644
index 000000000000..8a53a200ff71
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/mac.c
@@ -0,0 +1,471 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * mac.c - mac80211 operations.
+ */
+#include <linux/etherdevice.h>
+#include <linux/kernel.h>
+#include <net/mac80211.h>
+
+#include "aml.h"
+#include "cmdevt.h"
+#include "mac.h"
+#include "msg.h"
+#include "tx.h"
+
+#define AML_MAC_FILTER_CTRL			0xf7f878e4
+#define AML_FILTER_OTHER_BSSID_EN		BIT(16)	/* reg_other_bssid_filter_en */
+
+static int aml_rx_filter_scan(struct aml_wifi *aml, bool in)
+{
+	u32 val;
+	int ret;
+
+	ret = aml_cmd_reg_read32(aml, AML_MAC_FILTER_CTRL, &val);
+	if (ret)
+		return ret;
+	if (in)
+		val |= AML_FILTER_OTHER_BSSID_EN;
+	else
+		val &= ~AML_FILTER_OTHER_BSSID_EN;
+	return aml_cmd_reg_write32(aml, AML_MAC_FILTER_CTRL, val);
+}
+
+static int aml_scan_cmd(struct aml_wifi *aml, bool start)
+{
+	u8 req[AML_WIFI_CMD_BUF_LEN];
+	u8 resp[AML_WIFI_CMD_BUF_LEN];
+	int ret;
+
+	ret = aml_msg_init(req, sizeof(req), AML_WIFI_CMD_SET_MAC_SCAN);
+	if (!ret)
+		return -EINVAL;
+
+	aml_msg_put_u8(req, sizeof(req), AML_WIFI_ATTR_SCAN_START,
+		       start ? 1 : 0);
+	return aml_msg_xfer(aml, req, resp);
+}
+
+static int aml_mac_start(struct ieee80211_hw *hw)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+
+	WRITE_ONCE(aml->started, true);
+	return 0;
+}
+
+static void aml_mac_stop(struct ieee80211_hw *hw, bool suspend)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+
+	WRITE_ONCE(aml->started, false);
+}
+
+static int aml_mac_config(struct ieee80211_hw *hw, int radio_idx, u32 changed)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+
+	if (changed & IEEE80211_CONF_CHANGE_CHANNEL)
+		return aml_cmd_chan_switch(aml, AML_VID_STA, &hw->conf.chandef, false);
+
+	return 0;
+}
+
+static void aml_mac_bss_info_changed(struct ieee80211_hw *hw,
+				     struct ieee80211_vif *vif,
+				    struct ieee80211_bss_conf *info,
+				    u64 changed)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+	struct aml_wifi_vif *avif = aml_wifi_vif_from_mac80211(vif);
+
+	if (changed & BSS_CHANGED_ASSOC) {
+		aml_cmd_set_ps(aml, avif->vid, vif->cfg.assoc && vif->cfg.ps);
+
+		if (vif->cfg.assoc) {
+			aml_cmd_chan_update(aml, avif->vid, AML_WIFI_MCC_STA_CHAN_IDX,
+					    aml->chandef.chan ?
+					    aml->chandef.chan->hw_value : 0);
+			aml_cmd_update_vmac_chan_info(aml, avif->vid, true);
+			aml_cmd_set_mvif_leave_time(aml, avif->vid,
+						    AML_WIFI_MCC_STA_LEAVE_TIME);
+			aml_cmd_update_connect_status(aml, avif->vid,
+						      AML_WIFI_CONNECT_CONNECTED);
+		} else {
+			aml_cmd_chan_update(aml, avif->vid,
+					    AML_WIFI_MCC_INVALID_CHAN_IDX, 0);
+			aml_cmd_update_vmac_chan_info(aml, avif->vid, false);
+			aml_cmd_set_mvif_leave_time(aml, avif->vid, 0);
+			aml_cmd_update_connect_status(aml, avif->vid,
+						      AML_WIFI_CONNECT_DISCONNECTING);
+		}
+	}
+
+	if (changed & BSS_CHANGED_BSSID) {
+		bool is_sta = avif->vif->type == NL80211_IFTYPE_STATION;
+		bool had_bssid = !is_zero_ether_addr(avif->bssid);
+
+		memcpy(avif->bssid, info->bssid, ETH_ALEN);
+		aml_cmd_set_bssid(aml, avif->vid, info->bssid);
+
+		if (is_sta) {
+			if (!is_zero_ether_addr(info->bssid)) {
+				aml_cmd_update_connect_status(aml, avif->vid,
+							      AML_WIFI_CONNECT_CONNECTING);
+				aml_cmd_chan_update(aml, avif->vid,
+						    AML_WIFI_MCC_STA_CHAN_IDX,
+						    aml->chandef.chan ?
+						    aml->chandef.chan->hw_value : 0);
+				aml_cmd_update_vmac_chan_info(aml, avif->vid,
+							      true);
+				aml_cmd_set_mvif_leave_time(aml, avif->vid, 0);
+			} else if (had_bssid &&
+				   !(changed & BSS_CHANGED_ASSOC)) {
+				aml_cmd_chan_update(aml, avif->vid,
+						    AML_WIFI_MCC_INVALID_CHAN_IDX, 0);
+				aml_cmd_update_vmac_chan_info(aml, avif->vid,
+							      false);
+				aml_cmd_set_mvif_leave_time(aml, avif->vid, 0);
+				aml_cmd_update_connect_status(aml, avif->vid,
+							      AML_WIFI_CONNECT_DISCONNECTING);
+			}
+		}
+	}
+
+	if (changed & (BSS_CHANGED_BEACON | BSS_CHANGED_BEACON_ENABLED)) {
+		if (info->enable_beacon) {
+			aml_cmd_beacon_upload(aml, avif);
+			if (info->beacon_int)
+				aml_cmd_set_beacon_int(aml, avif->vid,
+						       info->beacon_int);
+			aml_cmd_beacon_enable(aml, avif, true);
+		} else if (changed & BSS_CHANGED_BEACON_ENABLED) {
+			aml_cmd_beacon_enable(aml, avif, false);
+		}
+	}
+
+	if (changed & BSS_CHANGED_BEACON_INT)
+		aml_cmd_set_beacon_int(aml, avif->vid, info->beacon_int);
+}
+
+static int aml_mac_start_ap(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
+			    struct ieee80211_bss_conf *link_conf)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+	struct aml_wifi_vif *avif = aml_wifi_vif_from_mac80211(vif);
+	int ret;
+
+	if (aml->chandef.chan) {
+		ret = aml_cmd_chan_update(aml, avif->vid, AML_WIFI_MCC_STA_CHAN_IDX,
+					  aml->chandef.chan->hw_value);
+		if (ret)
+			return ret;
+		ret = aml_cmd_update_vmac_chan_info(aml, avif->vid, true);
+		if (ret)
+			return ret;
+		ret = aml_cmd_chan_switch(aml, avif->vid, &aml->chandef, true);
+		if (ret)
+			return ret;
+	}
+
+	aml_cmd_set_ps(aml, avif->vid, false);
+	aml_cmd_ap_filter(aml, true);
+
+	return 0;
+}
+
+static void aml_mac_stop_ap(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
+			    struct ieee80211_bss_conf *link_conf)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+	struct aml_wifi_vif *avif = aml_wifi_vif_from_mac80211(vif);
+
+	aml_cmd_chan_update(aml, avif->vid, AML_WIFI_MCC_INVALID_CHAN_IDX, 0);
+	aml_cmd_ap_filter(aml, false);
+	aml_cmd_set_ps(aml, avif->vid, true);
+}
+
+static int aml_mac_add_interface(struct ieee80211_hw *hw,
+				 struct ieee80211_vif *vif)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+	struct aml_wifi_vif *avif = aml_wifi_vif_from_mac80211(vif);
+	int mode, ret;
+
+	switch (vif->type) {
+	case NL80211_IFTYPE_STATION:
+		mode = AML_WIFI_MODE_STA;
+		break;
+	case NL80211_IFTYPE_AP:
+		mode = AML_WIFI_MODE_AP;
+		break;
+	default:
+		return -EOPNOTSUPP;
+	}
+
+	avif->vif = vif;
+	avif->aml = aml;
+	avif->vid = (mode == AML_WIFI_MODE_AP) ? AML_VID_P2P : AML_VID_STA;
+	avif->txpn = 1;
+	INIT_WORK(&avif->bcn_work, aml_cmd_beacon_update_work);
+
+	ret = aml_cmd_vif_add(aml, avif, mode, vif->addr);
+	if (ret)
+		return ret;
+
+	return 0;
+}
+
+static void aml_mac_remove_interface(struct ieee80211_hw *hw,
+				     struct ieee80211_vif *vif)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+	struct aml_wifi_vif *avif = aml_wifi_vif_from_mac80211(vif);
+
+	cancel_work_sync(&avif->bcn_work);
+	aml_cmd_vif_remove(aml, avif);
+	avif->vif = NULL;
+}
+
+static int aml_mac_sta_add(struct ieee80211_hw *hw,
+			   struct ieee80211_vif *vif,
+			  struct ieee80211_sta *sta)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+	struct aml_wifi_vif *avif = aml_wifi_vif_from_mac80211(vif);
+
+	return aml_cmd_sta_alloc(aml, avif, sta, sta->addr);
+}
+
+static int aml_mac_sta_remove(struct ieee80211_hw *hw,
+			      struct ieee80211_vif *vif,
+			     struct ieee80211_sta *sta)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+	struct aml_wifi_sta *asta = aml_wifi_sta_from_mac80211(sta);
+	struct aml_wifi_vif *avif = aml_wifi_vif_from_mac80211(vif);
+
+	aml_cmd_sta_free(aml, avif, asta);
+	return 0;
+}
+
+static void aml_mac_tx(struct ieee80211_hw *hw,
+		       struct ieee80211_tx_control *control,
+		      struct sk_buff *skb)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+
+	if (!aml->wq) {
+		dev_kfree_skb(skb);
+		return;
+	}
+
+	aml_tx_queue(aml, skb, control->sta, false);
+	queue_work(aml->wq, &aml->tx_work);
+}
+
+static void aml_mac_wake_tx_queue(struct ieee80211_hw *hw,
+				  struct ieee80211_txq *txq)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+
+	if (!aml->fw_dl_done || !aml->wq)
+		return;
+
+	queue_work(aml->wq, &aml->tx_work);
+}
+
+static void aml_mac_sw_scan_start(struct ieee80211_hw *hw,
+				  struct ieee80211_vif *vif,
+				 const u8 *mac_addr)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+	int ret;
+
+	aml->scanning = true;
+	aml->scan_gate = true;
+
+	ret = aml_scan_cmd(aml, true);
+	if (ret)
+		goto err_scan;
+
+	ret = aml_rx_filter_scan(aml, true);
+	if (ret) {
+		aml_scan_cmd(aml, false);
+		goto err_scan;
+	}
+	return;
+
+err_scan:
+	aml->scanning = false;
+	aml->scan_gate = false;
+}
+
+static void aml_mac_sw_scan_complete(struct ieee80211_hw *hw,
+				     struct ieee80211_vif *vif)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+
+	if (!aml->scanning)
+		return;
+
+	aml_rx_filter_scan(aml, false);
+	aml_scan_cmd(aml, false);
+
+	aml->scanning = false;
+
+	complete(&aml->chsw_done);
+
+	aml_cmd_chan_switch(aml, AML_VID_STA, &aml->chandef, true);
+
+	aml->scan_gate = false;
+	queue_work(aml->wq, &aml->tx_work);
+}
+
+static int aml_mac_set_key(struct ieee80211_hw *hw, enum set_key_cmd cmd,
+			   struct ieee80211_vif *vif,
+			  struct ieee80211_sta *sta,
+			  struct ieee80211_key_conf *key)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+
+	return aml_cmd_key_set(aml, cmd, vif, sta, key);
+}
+
+static void aml_mac_flush(struct ieee80211_hw *hw,
+			  struct ieee80211_vif *vif, u32 queues, bool drop)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+
+	aml_tx_flush(aml, drop);
+}
+
+static void aml_mac_configure_filter(struct ieee80211_hw *hw,
+				     unsigned int changed_flags,
+				    unsigned int *total_flags, u64 multicast)
+{
+	*total_flags &= FIF_ALLMULTI | FIF_BCN_PRBRESP_PROMISC |
+			FIF_OTHER_BSS;
+}
+
+static int aml_mac_ampdu_action(struct ieee80211_hw *hw,
+				struct ieee80211_vif *vif,
+			       struct ieee80211_ampdu_params *params)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+	struct aml_wifi_sta *asta = aml_wifi_sta_from_mac80211(params->sta);
+	struct aml_wifi_vif *avif = aml_wifi_vif_from_mac80211(vif);
+	int ret = 0;
+
+	switch (params->action) {
+	case IEEE80211_AMPDU_TX_START:
+		asta->tx_ba[params->tid].ssn = params->ssn;
+		ieee80211_start_tx_ba_cb_irqsafe(vif,
+						 params->sta->addr,
+						 params->tid);
+		break;
+	case IEEE80211_AMPDU_TX_STOP_CONT:
+	case IEEE80211_AMPDU_TX_STOP_FLUSH:
+	case IEEE80211_AMPDU_TX_STOP_FLUSH_CONT:
+		asta->tx_ba[params->tid].active = false;
+		asta->tx_ba[params->tid].buf_size = 0;
+		aml_cmd_ampdu_en(aml, avif->vid, asta->sta_id,
+				 params->tid, 0, 0, false);
+		if (params->action == IEEE80211_AMPDU_TX_STOP_CONT)
+			ieee80211_stop_tx_ba_cb_irqsafe(vif,
+							params->sta->addr,
+							params->tid);
+		break;
+	case IEEE80211_AMPDU_TX_OPERATIONAL:
+		ret = aml_cmd_ampdu_en(aml, avif->vid, asta->sta_id,
+				       params->tid, params->buf_size,
+				       asta->tx_ba[params->tid].ssn, true);
+		if (ret)
+			return ret;
+		asta->tx_ba[params->tid].buf_size = params->buf_size;
+		asta->tx_ba[params->tid].active = true;
+		break;
+	case IEEE80211_AMPDU_RX_START:
+		ret = aml_cmd_ampdu_rx_en(aml, avif->vid, asta->sta_id,
+					  params->tid, params->buf_size,
+					  params->ssn, true);
+		break;
+	case IEEE80211_AMPDU_RX_STOP:
+		ret = aml_cmd_ampdu_rx_en(aml, avif->vid, asta->sta_id,
+					  params->tid, 0, 0, false);
+		break;
+	default:
+		ret = -EOPNOTSUPP;
+	}
+	return ret;
+}
+
+static int aml_mac_conf_tx(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
+			   unsigned int link_id, u16 ac,
+			  const struct ieee80211_tx_queue_params *params)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+	struct aml_wifi_vif *avif = aml_wifi_vif_from_mac80211(vif);
+
+	return aml_cmd_conf_tx(aml, avif, ac, params);
+}
+
+static int aml_mac_set_tim(struct ieee80211_hw *hw, struct ieee80211_sta *sta,
+			   bool set)
+{
+	struct aml_wifi_sta *asta = aml_wifi_sta_from_mac80211(sta);
+
+	if (asta->avif)
+		queue_work(asta->aml->wq, &asta->avif->bcn_work);
+	return 0;
+}
+
+static int aml_set_frag_threshold(struct ieee80211_hw *hw, int idx, u32 val)
+{
+	return 0;
+}
+
+static int aml_mac_suspend(struct ieee80211_hw *hw,
+			   struct cfg80211_wowlan *wowlan)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+
+	return aml_cmd_suspend(aml, wowlan);
+}
+
+static int aml_mac_resume(struct ieee80211_hw *hw)
+{
+	struct aml_wifi *aml = aml_wifi_hw_from_mac80211(hw);
+
+	return aml_cmd_resume(aml);
+}
+
+const struct ieee80211_ops aml_mac_ops = {
+	.tx			= aml_mac_tx,
+	.start			= aml_mac_start,
+	.stop			= aml_mac_stop,
+	.add_interface		= aml_mac_add_interface,
+	.remove_interface	= aml_mac_remove_interface,
+	.config			= aml_mac_config,
+	.bss_info_changed	= aml_mac_bss_info_changed,
+	.start_ap		= aml_mac_start_ap,
+	.stop_ap		= aml_mac_stop_ap,
+	.conf_tx		= aml_mac_conf_tx,
+	.sta_add		= aml_mac_sta_add,
+	.sta_remove		= aml_mac_sta_remove,
+	.set_tim		= aml_mac_set_tim,
+	.sw_scan_start		= aml_mac_sw_scan_start,
+	.sw_scan_complete	= aml_mac_sw_scan_complete,
+	.set_key		= aml_mac_set_key,
+	.flush			= aml_mac_flush,
+	.configure_filter	= aml_mac_configure_filter,
+	.add_chanctx		= ieee80211_emulate_add_chanctx,
+	.remove_chanctx		= ieee80211_emulate_remove_chanctx,
+	.change_chanctx		= ieee80211_emulate_change_chanctx,
+	.wake_tx_queue		= aml_mac_wake_tx_queue,
+	.ampdu_action		= aml_mac_ampdu_action,
+	.set_frag_threshold	= aml_set_frag_threshold,
+	.suspend		= aml_mac_suspend,
+	.resume			= aml_mac_resume,
+};
diff --git a/drivers/net/wireless/amlogic/w165x1/mac.h b/drivers/net/wireless/amlogic/w165x1/mac.h
new file mode 100644
index 000000000000..d0f8b5e11672
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/mac.h
@@ -0,0 +1,139 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR MIT) */
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * mac.h - interfaces between the mac80211 operations and the MPDU
+ * assembly / A-MPDU aggregation code.
+ */
+#ifndef _AML_WIFI_MAC_H_
+#define _AML_WIFI_MAC_H_
+
+#include <linux/list.h>
+#include <linux/skbuff.h>
+
+#include <net/mac80211.h>
+
+#include "fw.h"
+#include "hif.h"
+#include "tx.h"
+
+struct aml_wifi;
+struct aml_wifi_sta;
+
+extern const struct ieee80211_ops aml_mac_ops;
+
+/**
+ * struct aml_tx_mpdu - one MPDU being assembled for TX
+ * @skb: 802.11 frame
+ * @desc: page image inside @skb
+ * @ti: TX metadata of the MPDU
+ * @pages: firmware pages occupied by the MPDU
+ * @air_len: frame + cipher expansion + FCS
+ * @delimiter: extra 4 byte MPDU delimiters
+ */
+struct aml_tx_mpdu {
+	struct sk_buff *skb;
+	struct aml_wifi_tx_desc *desc;
+	struct aml_wifi_tx_info ti;
+	u32 pages;
+	u32 air_len;
+	u8 delimiter;
+};
+
+/**
+ * struct aml_wifi_tx_frame - one MPDU handed to the firmware.
+ * @skb:	802.11 frame, freed on TX completion
+ * @tx_page:	page image inside @skb (descriptor + data)
+ * @page_num:	firmware page count of the MPDU
+ * @ppdu_nmpdu:	number of MPDUs of the A-MPDU when this slot is its head
+ *		(0 for the sub-MPDUs and for standalone MPDUs)
+ * @ampdu:	frame was really pushed as part of an A-MPDU
+ * @in_fw:	frame reached the firmware, waiting for TXC
+ * @busy:	bus request carrying this frame is still in flight; a TXC
+ *		that arrives now is parked in @txc/@done_pending instead of
+ *		freed, the page image is still owned by the DMA
+ * @done_pending: TXC arrived while @busy, consumed by
+ *		aml_tx_send_pending() after the request returned
+ * @txc:	the parked TXC entry (valid when @done_pending)
+ * @id:		host_callback_id of the frame, debug/recovery only
+ * @sent_at:	jiffies the frame was pushed over the bus, the stale slot
+ *		recovery in aml_tx_commit() measures the TXC latency on it
+ * @bssid_update: this frame needs the firmware BSSID match registers
+ *		programmed before the bus write
+ * @bssid_vid:	vif id whose BSSID registers are updated
+ * @bssid:	BSSID value to program
+ */
+struct aml_wifi_tx_frame {
+	struct sk_buff *skb;
+	u8 *tx_page;
+	u32 page_num;
+	u8 ppdu_nmpdu;
+	bool ampdu;
+	bool in_fw;
+	bool busy;
+	bool done_pending;
+	struct aml_wifi_txc_status txc;
+	u8 id;
+	unsigned long sent_at;
+	bool bssid_update;
+	u8 bssid_vid;
+	u8 bssid[ETH_ALEN];
+};
+
+#define AML_TX_AGGR_MAX_SUB	AML_HIF_SCAT_ITEMS_MAX
+#define AML_TX_AGGR_MAX_PAGES	192
+#define AML_TX_AGGR_MAX_LEN	(64 * 1024)
+/* single stream radio: one spatial stream with VHT MCS0-9 */
+#define AML_MAX_NSS		1
+/* VHT MCS9, 80 MHz, no short GI (390 Mbps) */
+#define AML_VHT_MCS_HIGHEST_RATE	390
+/* single stream HT MCS map: MCS0-7 in rx_mask[0], MCS32 in rx_mask[4] */
+#define AML_HT_MCS_RX_SINGLE_STREAM	0xff
+#define AML_HT_MCS_RX_MCS32		0x01
+#define AML_TX_TRY_STEP0	2
+#define AML_TX_TRY_STEP1	2
+#define AML_TX_TRY_STEP2	2
+#define AML_TX_TRY_STEP3	1
+#define AML_TX_MAX_RATE_TRIES	(1 + AML_TX_TRY_STEP0 + AML_TX_TRY_STEP1 + \
+				 AML_TX_TRY_STEP2 + AML_TX_TRY_STEP3)
+#define AML_TX_HEADROOM_SLACK	32
+#define AML_TX_HEADROOM		(AML_WIFI_HI_TXDESC_DATAOFFSET + \
+				 AML_TX_HEADROOM_SLACK)
+#define AML_TX_SLOT_WINDOW_MAX	(AML_WIFI_MAX_TXFRAME - 16)
+#define AML_TX_SLOT_TIMEOUT_MS	100
+#define AML_TX_SLOT_POLL_MS	10
+#define AML_TX_FLUSH_TIMEOUT_MS	500
+
+/**
+ * struct aml_wifi_tx_item - one frame parked in the direct TX queue.
+ * @list:	queue linkage
+ * @skb:	the 802.11 frame
+ * @sta:	mac80211 station the frame is addressed to, NULL for
+ *		broadcast/multicast/unknown-peer frames
+ */
+struct aml_wifi_tx_item {
+	struct list_head list;
+	struct sk_buff *skb;
+	struct ieee80211_sta *sta;
+};
+
+/**
+ * struct aml_wifi_tx_ba - TX block-ack session state of one TID.
+ * @active:	the ADDBA exchange finished (mac80211 AMPDU_TX_OPERATIONAL)
+ *		and the firmware BA session was enabled; only then may the
+ *		TX path aggregate MPDUs of this TID into an A-MPDU
+ * @buf_size:	BA window size negotiated by mac80211
+ * @ssn:	BA window start sequence number from the ADDBA exchange
+ */
+struct aml_wifi_tx_ba {
+	bool active;
+	u8 buf_size;
+	u16 ssn;
+};
+
+bool aml_tx_is_agg(struct aml_wifi_sta *asta, struct sk_buff *skb);
+int aml_tx_ampdu(struct aml_wifi *aml, struct ieee80211_txq *txq,
+		 struct sk_buff *skb, struct sk_buff **carry,
+		 bool *blocked);
+
+#endif /* _AML_WIFI_MAC_H_ */
diff --git a/drivers/net/wireless/amlogic/w165x1/msg.c b/drivers/net/wireless/amlogic/w165x1/msg.c
new file mode 100644
index 000000000000..35b5ae1336df
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/msg.c
@@ -0,0 +1,157 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * msg.c - host/firmware command transport and the fixed header plus
+ * attribute chain message format.
+ */
+#include <linux/jiffies.h>
+#include <linux/string.h>
+#include <linux/wait.h>
+
+#include "aml.h"
+#include "hif.h"
+#include "msg.h"
+
+#define AML_CMD_RSP_TIMEOUT_MS	1000
+
+u32 aml_msg_init(void *buf, u32 buf_size, u8 cmd)
+{
+	struct aml_wifi_msg_hdr *hdr = buf;
+
+	if (!buf || buf_size < sizeof(*hdr))
+		return 0;
+
+	memset(buf, 0, buf_size);
+	hdr->magic = AML_WIFI_MSG_MAGIC;
+	hdr->cmd = cmd;
+	hdr->len = cpu_to_le16(sizeof(*hdr));
+
+	return sizeof(*hdr);
+}
+
+int aml_msg_put_attr(void *buf, u32 buf_size, u16 type, const void *value,
+		     u16 len)
+{
+	struct aml_wifi_msg_hdr *hdr = buf;
+	struct aml_wifi_attr *attr;
+	u32 off, need;
+
+	if (!buf || (len && !value)) {
+		if (buf)
+			hdr->magic = 0;
+		return -EINVAL;
+	}
+
+	off = le16_to_cpu(hdr->len);
+	need = AML_WIFI_ATTR_ALIGN(sizeof(*attr) + len);
+	if (off < sizeof(*hdr) || off + need > buf_size) {
+		hdr->magic = 0;
+		return -EMSGSIZE;
+	}
+
+	attr = (void *)((u8 *)buf + off);
+	memset(attr, 0, need);
+	attr->type = cpu_to_le16(type);
+	attr->len = cpu_to_le16(len);
+	if (len)
+		memcpy(attr->value, value, len);
+	hdr->len = cpu_to_le16(off + need);
+
+	return 0;
+}
+
+int aml_msg_parse(struct aml_wifi_attr **attrs, int max, const void *msg,
+		  u32 msg_size)
+{
+	const struct aml_wifi_msg_hdr *hdr = msg;
+	u32 off, msg_len;
+
+	if (!msg || !attrs || max < 0)
+		return -EINVAL;
+
+	if (msg_size < sizeof(*hdr))
+		return -EMSGSIZE;
+
+	msg_len = le16_to_cpu(hdr->len);
+	if (msg_len < sizeof(*hdr) || msg_len > msg_size)
+		return -EPROTO;
+
+	memset(attrs, 0, sizeof(*attrs) * (max + 1));
+
+	off = sizeof(*hdr);
+	while (off < msg_len) {
+		const struct aml_wifi_attr *attr;
+		u32 len, total;
+		u16 type;
+
+		if (off + sizeof(*attr) > msg_len)
+			return -EPROTO;
+
+		attr = (const void *)((const u8 *)msg + off);
+		len = le16_to_cpu(attr->len);
+		total = AML_WIFI_ATTR_ALIGN(sizeof(*attr) + len);
+		if (off + total > msg_len)
+			return -EPROTO;
+
+		type = le16_to_cpu(attr->type);
+		if (type <= max)
+			attrs[type] = (struct aml_wifi_attr *)attr;
+
+		off += total;
+	}
+
+	return 0;
+}
+
+int aml_msg_xfer(struct aml_wifi *aml, const void *req, void *resp)
+{
+	struct aml_wifi_hif *hif = aml->hif;
+	u32 req_len = aml_msg_len(req);
+	u32 resp_len = AML_WIFI_CMD_BUF_LEN;
+	int ret;
+
+	if (!aml->fw_dl_done || req_len > AML_WIFI_CMD_BUF_LEN ||
+	    aml_msg_magic(req) != AML_WIFI_MSG_MAGIC) {
+		dev_err_ratelimited(hif->dev,
+				    "invalid req cmd=%u magic=0x%02x len=%u\n",
+				    aml_msg_cmd(req), aml_msg_magic(req), req_len);
+		return -EIO;
+	}
+
+	guard(mutex)(&aml->cmd_mutex);
+	print_hex_dump_debug("cmd req ", DUMP_PREFIX_OFFSET,
+			     16, 1, req, req_len, false);
+
+	WRITE_ONCE(hif->cmd_rsp, false);
+	ret = aml_hif_mem_write(hif, req, AML_WIFI_CMD_BASE_ADDR, req_len);
+	if (ret) {
+		dev_err_ratelimited(hif->dev, "cmd=%u failed to write req: %d\n",
+				    aml_msg_cmd(req), ret);
+		return ret;
+	}
+	ret = aml_hif_mem_write32(hif, AML_WIFI_CMD_DOWN_IRQ_ADDR,
+				  ++hif->cmd_seq);
+	if (ret) {
+		dev_err_ratelimited(hif->dev, "cmd=%u failed to write irq: %d\n",
+				    aml_msg_cmd(req), ret);
+		return ret;
+	}
+
+	ret = wait_event_timeout(hif->waitq, READ_ONCE(hif->cmd_rsp),
+				 msecs_to_jiffies(AML_CMD_RSP_TIMEOUT_MS));
+	if (!ret) {
+		dev_err_ratelimited(hif->dev, "cmd=%u no response\n", aml_msg_cmd(req));
+		return -EIO;
+	}
+	ret = aml_hif_mem_read(hif, resp, AML_WIFI_CMD_BASE_ADDR, resp_len);
+	if (ret) {
+		dev_err_ratelimited(hif->dev, "cmd=%u failed to read resp: %d\n",
+				    aml_msg_cmd(req), ret);
+		return ret;
+	}
+
+	print_hex_dump_debug("cmd resp ", DUMP_PREFIX_OFFSET,
+			     16, 1, resp, resp_len, false);
+	return 0;
+}
diff --git a/drivers/net/wireless/amlogic/w165x1/msg.h b/drivers/net/wireless/amlogic/w165x1/msg.h
new file mode 100644
index 000000000000..6aa173feb814
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/msg.h
@@ -0,0 +1,122 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR MIT) */
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ */
+#ifndef _AML_WIFI_MSG_H_
+#define _AML_WIFI_MSG_H_
+
+#include <linux/align.h>
+#include <linux/byteorder/generic.h>
+#include <linux/types.h>
+
+#include "cmdevt.h"
+
+struct aml_wifi;
+
+/**
+ * struct aml_wifi_msg_hdr - the fixed message header
+ * @magic: magic byte, always 0xff
+ * @cmd: command id (enum aml_wifi_cmd), the firmware dispatches on it
+ * @len: total message length, header included
+ */
+struct aml_wifi_msg_hdr {
+	u8 magic;
+	u8 cmd;
+	__le16 len;
+};
+
+/**
+ * struct aml_wifi_attr - one attribute record, a chain follows the header
+ * @type: attribute id, command specific
+ * @len: value length, header excluded
+ * @value: value, padded to 4 bytes
+ */
+struct aml_wifi_attr {
+	__le16 type;
+	__le16 len;
+	u8 value[];
+};
+
+#define AML_WIFI_ATTR_ALIGNTO	4
+#define AML_WIFI_ATTR_ALIGN(x)	ALIGN(x, AML_WIFI_ATTR_ALIGNTO)
+
+/* first byte of every message, commands and firmware events alike */
+#define AML_WIFI_MSG_MAGIC	0xff
+
+u32 aml_msg_init(void *buf, u32 buf_size, u8 cmd);
+int aml_msg_put_attr(void *buf, u32 buf_size, u16 type, const void *value,
+		     u16 len);
+int aml_msg_parse(struct aml_wifi_attr **attrs, int max, const void *msg,
+		  u32 msg_size);
+
+static inline int aml_msg_put_u8(void *buf, u32 buf_size, u16 type, u8 value)
+{
+	return aml_msg_put_attr(buf, buf_size, type, &value, sizeof(value));
+}
+
+static inline int aml_msg_put_u16(void *buf, u32 buf_size, u16 type,
+				  u16 value)
+{
+	__le16 v = cpu_to_le16(value);
+
+	return aml_msg_put_attr(buf, buf_size, type, &v, sizeof(v));
+}
+
+static inline int aml_msg_put_u32(void *buf, u32 buf_size, u16 type,
+				  u32 value)
+{
+	__le32 v = cpu_to_le32(value);
+
+	return aml_msg_put_attr(buf, buf_size, type, &v, sizeof(v));
+}
+
+static inline u16 aml_msg_attr_len(const struct aml_wifi_attr *attr)
+{
+	return le16_to_cpu(attr->len);
+}
+
+static inline const u8 *aml_msg_attr_data(const struct aml_wifi_attr *attr)
+{
+	return attr->value;
+}
+
+static inline u8 aml_msg_attr_u8(const struct aml_wifi_attr *attr)
+{
+	return attr->value[0];
+}
+
+static inline u16 aml_msg_attr_u16(const struct aml_wifi_attr *attr)
+{
+	return le16_to_cpu(*(const __le16 *)attr->value);
+}
+
+static inline u32 aml_msg_attr_u32(const struct aml_wifi_attr *attr)
+{
+	return le32_to_cpu(*(const __le32 *)attr->value);
+}
+
+static inline u8 aml_msg_magic(const void *msg)
+{
+	const struct aml_wifi_msg_hdr *hdr = msg;
+
+	return hdr ? hdr->magic : 0;
+}
+
+static inline u8 aml_msg_cmd(const void *msg)
+{
+	const struct aml_wifi_msg_hdr *hdr = msg;
+
+	return hdr ? hdr->cmd : AML_WIFI_CMD_UNSPEC;
+}
+
+static inline u32 aml_msg_len(const void *msg)
+{
+	const struct aml_wifi_msg_hdr *hdr = msg;
+
+	return hdr ? le16_to_cpu(hdr->len) : 0;
+}
+
+#define aml_msg_event(msg) aml_msg_cmd(msg)
+int aml_msg_xfer(struct aml_wifi *aml, const void *req, void *resp);
+
+#endif /* _AML_WIFI_MSG_H_ */
diff --git a/drivers/net/wireless/amlogic/w165x1/rx.c b/drivers/net/wireless/amlogic/w165x1/rx.c
new file mode 100644
index 000000000000..b4abc6ac81d9
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/rx.c
@@ -0,0 +1,357 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * rx.c - RX descriptor parsing and the RX data path.
+ */
+#include <linux/ieee80211.h>
+#include <linux/kernel.h>
+#include <linux/string.h>
+#include <net/mac80211.h>
+
+#include "aml.h"
+#include "hif.h"
+#include "rx.h"
+
+#define AML_RX_READ_MAX_ONCE	(32U << 10)
+
+#define AML_RXBUF_RPTR_SET			0xf7f85084
+
+static void aml_rx_desc_parse(struct aml_wifi_rx_info *ri, const struct aml_wifi_rx_desc *desc)
+{
+	memset(ri, 0, sizeof(*ri));
+
+	ri->signal = (int)desc->rx_rssi_ant0 - 256;
+	ri->decrypt_type = desc->rx_decrypt_type;
+	ri->key_id = desc->key_id;
+	ri->pn = (u64)desc->pn_3_0 | (u64)desc->pn_7_4 << 32;
+}
+
+static u32 aml_rx_restore_cipher_hdr(struct sk_buff *skb,
+				     const struct aml_wifi_rx_info *ri)
+{
+	struct ieee80211_hdr *hdr = (struct ieee80211_hdr *)skb->data;
+	u8 hdrlen = ieee80211_hdrlen(hdr->frame_control);
+	u8 *pos;
+
+	switch (ri->decrypt_type) {
+	case AML_WIFI_RX_PHY_TKIP: {
+		u16 iv16 = (u16)(ri->pn & 0xffff);
+		u32 iv32 = (u32)((ri->pn >> 16) & 0xffffffff);
+
+		pos = skb_push(skb, IEEE80211_TKIP_IV_LEN);
+		memmove(pos, pos + IEEE80211_TKIP_IV_LEN, hdrlen);
+		pos += hdrlen;
+
+		pos[0] = iv16 >> 8;
+		pos[1] = ((iv16 >> 8) | 0x20) & 0x7f;
+		pos[2] = iv16 & 0xff;
+		pos[3] = (ri->key_id << 6) | (1 << 5);
+		pos[4] = iv32;
+		pos[5] = iv32 >> 8;
+		pos[6] = iv32 >> 16;
+		pos[7] = iv32 >> 24;
+		return RX_FLAG_ICV_STRIPPED | RX_FLAG_MMIC_STRIPPED;
+	}
+	case AML_WIFI_RX_PHY_CCMP:
+	case AML_WIFI_RX_PHY_GCMP128:
+	case AML_WIFI_RX_PHY_GCMP256: {
+		pos = skb_push(skb, IEEE80211_CCMP_HDR_LEN);
+		memmove(pos, pos + IEEE80211_CCMP_HDR_LEN, hdrlen);
+		pos += hdrlen;
+
+		pos[0] = ri->pn;
+		pos[1] = ri->pn >> 8;
+		pos[2] = 0;
+		pos[3] = 0x20 | (ri->key_id << 6);
+		pos[4] = ri->pn >> 16;
+		pos[5] = ri->pn >> 24;
+		pos[6] = ri->pn >> 32;
+		pos[7] = ri->pn >> 40;
+		return RX_FLAG_MIC_STRIPPED;
+	}
+	default:
+		return RX_FLAG_IV_STRIPPED | RX_FLAG_ICV_STRIPPED |
+		       RX_FLAG_MIC_STRIPPED;
+	}
+}
+
+static u32 aml_rx_decrypt_flags(struct sk_buff *skb,
+				const struct aml_wifi_rx_info *ri,
+				const struct aml_wifi_rx_desc *desc)
+{
+	if (ri->decrypt_type == AML_WIFI_RX_PHY_NO_CIPHER || !desc->rx_frm_success)
+		return 0;
+
+	if (desc->has_cipher_header_tail)
+		return RX_FLAG_DECRYPTED;
+
+	return RX_FLAG_DECRYPTED | aml_rx_restore_cipher_hdr(skb, ri);
+}
+
+static void aml_rx_frame(struct aml_wifi *aml, u8 *frame, u32 mpdu_len,
+			 struct aml_wifi_rx_desc *desc)
+{
+	struct ieee80211_rx_status *status;
+	struct sk_buff *skb;
+	struct aml_wifi_rx_info ri = { 0 };
+	struct ieee80211_hdr *hdr = (struct ieee80211_hdr *)frame;
+	u8 vif_id;
+
+	if (!READ_ONCE(aml->started))
+		return;
+
+	vif_id = is_multicast_ether_addr(hdr->addr1) ?
+		 (desc->bssid_match ? desc->bssid_match_id : AML_VID_MAX) :
+		 (desc->a1_match ? desc->a1_match_id : AML_VID_MAX);
+
+	if (vif_id >= AML_VID_MAX &&
+	    !ieee80211_is_data(hdr->frame_control))
+		vif_id = AML_VID_STA;
+
+	if (vif_id >= AML_VID_MAX)
+		return;
+
+	skb = napi_alloc_skb(&aml->napi, mpdu_len);
+	if (!skb)
+		return;
+
+	skb_put_data(skb, frame, mpdu_len);
+
+	aml_rx_desc_parse(&ri, desc);
+
+	status = IEEE80211_SKB_RXCB(skb);
+	memset(status, 0, sizeof(*status));
+	status->signal = ri.signal;
+	if (aml->cur_chandef.chan) {
+		status->band = aml->cur_chandef.chan->band;
+		status->freq = aml->cur_chandef.chan->center_freq;
+	} else if (aml->chandef.chan) {
+		status->band = aml->chandef.chan->band;
+		status->freq = aml->chandef.chan->center_freq;
+	} else {
+		status->band = NL80211_BAND_2GHZ;
+		status->freq = ieee80211_channel_to_frequency(1,
+							      NL80211_BAND_2GHZ);
+	}
+
+	status->flag |= aml_rx_decrypt_flags(skb, &ri, desc);
+
+	status->bw = desc->bw == AML_WIFI_BW_80 ? RATE_INFO_BW_80 :
+		     desc->bw == AML_WIFI_BW_40 ? RATE_INFO_BW_40 : RATE_INFO_BW_20;
+	switch (desc->format) {
+	case AML_WIFI_FORMAT_NON_HT: {
+		u8 idx = desc->mcs_idx & 0xf;
+
+		if (status->band == NL80211_BAND_5GHZ)
+			idx = idx < AML_WIFI_HW_RATE_6M ? 0 : idx - AML_WIFI_HW_RATE_6M;
+		status->rate_idx = idx;
+		break;
+	}
+	case AML_WIFI_FORMAT_HT_MF:
+	case AML_WIFI_FORMAT_HT_GF:
+		status->encoding = RX_ENC_HT;
+		status->rate_idx = desc->mcs_idx & 0x7;
+		if (desc->gi_preamble)
+			status->enc_flags |= RX_ENC_FLAG_SHORT_GI;
+		break;
+	case AML_WIFI_FORMAT_VHT:
+		status->encoding = RX_ENC_VHT;
+		status->rate_idx = desc->mcs_idx & 0xf;
+		status->nss = ((desc->mcs_idx >> 4) & 0x7) + 1;
+		if (desc->gi_preamble)
+			status->enc_flags |= RX_ENC_FLAG_SHORT_GI;
+		break;
+	default:
+		status->encoding = RX_ENC_HE;
+		status->rate_idx = desc->mcs_idx & 0xf;
+		status->nss = ((desc->mcs_idx >> 4) & 0x7) + 1;
+		break;
+	}
+	if (desc->format != AML_WIFI_FORMAT_NON_HT && desc->fec_coding)
+		status->enc_flags |= RX_ENC_FLAG_LDPC;
+
+	if (desc->is_ampdu) {
+		if (desc->is_first_in_ampdu)
+			aml->rx_ampdu_ref++;
+		status->flag |= RX_FLAG_AMPDU_DETAILS;
+		status->ampdu_reference = aml->rx_ampdu_ref;
+	}
+
+	ieee80211_rx_napi(aml->hw, NULL, skb, &aml->napi);
+}
+
+static int aml_rx_ring_read(struct aml_wifi *aml, u32 rx_fw_ptr)
+{
+	struct aml_wifi_hif *hif = aml->hif;
+	u32 rxmax = aml->hw_config.rx_page1_num * aml->hif->page_len;
+	u32 rx_wr_off = rx_fw_ptr * 4;
+	u32 rx_total, roff, dst, remain;
+	u8 *buf;
+	int ret;
+
+	if (!aml->fw_dl_done || rx_wr_off == aml->rx_host_offset)
+		return 0;
+
+	rx_total = (rx_wr_off + rxmax - aml->rx_host_offset) % rxmax;
+	buf = aml->rx_batch;
+	if (!buf || rx_total > aml->rx_batch_len) {
+		dev_warn_ratelimited(aml->hif->dev, "rx ring overflow %u/%u\n",
+				     rx_total, aml->rx_batch_len);
+		return -ENOBUFS;
+	}
+
+	roff = aml->rx_host_offset;
+	dst = 0;
+	remain = rx_total;
+	while (remain) {
+		u32 len = min(remain, AML_RX_READ_MAX_ONCE);
+
+		if (len >= rxmax - roff)
+			len = rxmax - roff;
+		if (len > AML_HIF_BLOCK_SIZE)
+			len = round_down(len, AML_HIF_BLOCK_SIZE);
+
+		ret = aml_hif_rx_read(hif, buf + dst,
+				      aml->hw_config.rx_frame_address + roff,
+				      len);
+		if (ret) {
+			dev_err_ratelimited(hif->dev,
+					    "failed to read rx ring: %d\n", ret);
+			return ret;
+		}
+
+		dst += len;
+		roff = (roff + len) % rxmax;
+		remain -= len;
+	}
+
+	aml->rx_host_offset = roff;
+	if (!aml_hif_rx_hw_rdptr(hif))
+		aml_hif_reg_write(hif, AML_RXBUF_RPTR_SET,
+				  BIT(31) | (aml->rx_host_offset >> 2));
+
+	aml->rx_batch_used = rx_total;
+	aml->rx_batch_off = 0;
+
+	return rx_total;
+}
+
+static int aml_rx_drain_buf(struct aml_wifi *aml, u8 *buf, u32 total,
+			    u32 *off, int budget)
+{
+	u16 gap = aml->hw_config.rx_page1_gapsize * 4;
+	int done = 0;
+
+	/* host/firmware RX descriptor layout, fw.h */
+	BUILD_BUG_ON(sizeof(struct aml_wifi_rx_desc) != 64);
+	BUILD_BUG_ON(offsetof(struct aml_wifi_rx_desc, data) != 64);
+
+	while (done < budget && *off + AML_WIFI_RX_HWDESC_LEN <= total) {
+		struct aml_wifi_rx_desc *desc = (struct aml_wifi_rx_desc *)(buf + *off);
+		u8 *frame = (u8 *)(desc + 1) + gap;
+		u32 framelen;
+
+		if (desc->rx_uniq_pattern != AML_WIFI_RX_UNIQUE_PATTERN) {
+			dev_warn_ratelimited(aml->hif->dev,
+					     "rxring pattern break offset %u total %u host 0x%x\n",
+					    *off, total, aml->rx_host_offset);
+			break;
+		}
+
+		if (!desc->rx_mpdu_length) {
+			dev_warn_ratelimited(aml->hif->dev,
+					     "rxring zero-len desc offset %u total %u\n",
+					    *off, total);
+			break;
+		}
+
+		framelen = AML_WIFI_RX_HWDESC_LEN + gap + desc->rx_mpdu_length;
+
+		if (desc->upload2host_flag && *off + framelen <= total) {
+			aml_rx_frame(aml, frame, desc->rx_mpdu_length, desc);
+		} else if (desc->upload2host_flag) {
+			dev_warn_ratelimited(aml->hif->dev,
+					     "rxring truncated upload offset %u framelen %u total %u\n",
+					    *off, framelen, total);
+		}
+
+		*off += ALIGN(framelen, 4);
+		done++;
+	}
+
+	return done;
+}
+
+void aml_rx_process(struct aml_wifi *aml, u32 rx_fw_ptr)
+{
+	bool claimed = false;
+
+	scoped_guard(spinlock_irqsave, &aml->rx_lock) {
+		if (!aml->rx_batch_busy) {
+			aml->rx_batch_busy = true;
+			claimed = true;
+		} else {
+			aml->rx_refill = true;
+		}
+	}
+
+	if (!claimed)
+		return;
+
+	if (aml_rx_ring_read(aml, rx_fw_ptr) <= 0) {
+		scoped_guard(spinlock_irqsave, &aml->rx_lock) {
+			aml->rx_batch_busy = false;
+		}
+		return;
+	}
+
+	napi_schedule(&aml->napi);
+}
+
+int aml_rx_poll(struct napi_struct *napi, int budget)
+{
+	struct aml_wifi *aml = container_of(napi, struct aml_wifi, napi);
+	bool refill = false;
+	int done = 0;
+
+	if (aml_hif_rx_skb_queue(aml->hif)) {
+		struct sk_buff *skb;
+
+		while (done < budget && (skb = skb_dequeue(&aml->rx_skb_q))) {
+			u32 off = 0;
+
+			done += aml_rx_drain_buf(aml, skb->data, skb->len,
+						 &off, budget - done);
+			if (done >= budget && off < skb->len) {
+				skb_pull(skb, off);
+				skb_queue_head(&aml->rx_skb_q, skb);
+				break;
+			}
+			dev_kfree_skb_any(skb);
+		}
+
+		if (!skb_queue_empty(&aml->rx_skb_q))
+			return budget;
+	}
+
+	if (aml->rx_batch_busy) {
+		done = aml_rx_drain_buf(aml, aml->rx_batch, aml->rx_batch_used,
+					&aml->rx_batch_off, budget);
+
+		if (done >= budget && aml->rx_batch_off < aml->rx_batch_used)
+			return done;
+		scoped_guard(spinlock_irqsave, &aml->rx_lock) {
+			aml->rx_batch_busy = false;
+			aml->rx_batch_used = 0;
+			aml->rx_batch_off = 0;
+			refill = aml->rx_refill;
+			aml->rx_refill = false;
+		}
+	}
+
+	if (napi_complete_done(napi, done) && refill)
+		queue_work(aml->irq_wq, &aml->irq_work);
+
+	return done;
+}
diff --git a/drivers/net/wireless/amlogic/w165x1/rx.h b/drivers/net/wireless/amlogic/w165x1/rx.h
new file mode 100644
index 000000000000..6d8ec47464d3
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/rx.h
@@ -0,0 +1,32 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR MIT) */
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * rx.h - RX descriptor and data path interfaces.
+ */
+#ifndef _AML_WIFI_RX_H_
+#define _AML_WIFI_RX_H_
+
+#include <linux/types.h>
+
+struct aml_wifi;
+struct napi_struct;
+
+/**
+ * struct aml_wifi_rx_info - per-frame receive status
+ * @signal: signal strength in dBm
+ * @decrypt_type: receive decryption type
+ * @key_id: key table slot the firmware used
+ * @pn: WORD9..12 packet number, replay check
+ */
+struct aml_wifi_rx_info {
+	int signal;
+	u8 decrypt_type;
+	u8 key_id;
+	u64 pn;
+};
+
+void aml_rx_process(struct aml_wifi *aml, u32 rx_fw_ptr);
+int aml_rx_poll(struct napi_struct *napi, int budget);
+
+#endif /* _AML_WIFI_RX_H_ */
diff --git a/drivers/net/wireless/amlogic/w165x1/sdio.c b/drivers/net/wireless/amlogic/w165x1/sdio.c
new file mode 100644
index 000000000000..faed3a3dd30d
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/sdio.c
@@ -0,0 +1,1030 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * sdio.c - SDIO HIF driver for the W165S1 Wi-Fi chip.
+ */
+#include <linux/delay.h>
+#include <linux/kernel.h>
+#include <linux/mmc/card.h>
+#include <linux/mmc/core.h>
+#include <linux/mmc/host.h>
+#include <linux/mmc/sdio.h>
+#include <linux/mmc/sdio_func.h>
+#include <linux/module.h>
+#include <linux/slab.h>
+
+#include "aml.h"
+#include "hif.h"
+#include "sdio.h"
+
+#define AML_SDIO_MAX_BLK_CNT	511
+#define AML_SDIO_ADDR_MASK	(AML_SDIO_READ_MAX - 1)
+#define AML_SDIO_BASE_MASK	0xfffe0000
+
+#define AML_SDIO_IRQ_GATE_RETRY	5
+
+#define AML_RG_SCFG_FUNC2_BADDR_A	0x8040
+#define AML_RG_SCFG_SRAM_FUNC6		0x8160
+#define AML_RG_SCFG_FUNC7_BADDR_A	0x8170
+
+#define AML_SDIO_RG_AON_A30		0xf6f80078
+#define AML_SDIO_RG_AON_A105		0xf6f801a4
+
+#define AML_ICCM_START			0xf7800000
+#define AML_ICCM_END			(AML_ICCM_START + 320 * 1024)
+#define AML_MEM_START			0xf7be8000
+#define AML_MEM_END			(AML_MEM_START + 592 * 1024)
+#define AML_AON_START			0xf6f80000
+#define AML_AON_END			0xf6f88000
+#define AML_REG_START			0xf7f80000
+#define AML_REG_END			0xf7f91000
+#define AML_USB_REG_START		0xf7fa0000
+#define AML_USB_REG_END			0xf7fa4000
+
+#define SDIO_VENDOR_ID_AMLOGIC		0x1b8e
+#define SDIO_DEVICE_ID_AMLOGIC_W165S1	0x0c88
+
+#define AML_RG_CPU_ROM_ADDR		0xf7f850c4
+#define AML_RG_PMU_A12			0xf6f82030
+#define AML_BIT_PMU_A12_START_CPU_SW	GENMASK(13, 12)
+
+#define AML_W165S1_FW_NAME		"w165s1_wifi"
+
+/**
+ * struct aml_wifi_sdio - SDIO bus private data
+ * @func:	SDIO function 7
+ * @func2_base:	128KB window currently programmed for func2
+ * @func7_base:	128KB window currently programmed for func7
+ * @func6_base:	128KB window currently programmed for func6
+ * @access_lock: serialises slave window programming across functions
+ */
+struct aml_wifi_sdio {
+	struct sdio_func *func;
+	u32 func2_base;
+	u32 func7_base;
+	u32 func6_base;
+	struct mutex access_lock;	/* serialises window programming */
+};
+
+static inline struct aml_wifi_sdio *to_sdio_hif(struct aml_wifi_hif *hif)
+{
+	return hif->bus_priv;
+}
+
+static void aml_sdio_irq_handler(struct sdio_func *func);
+
+static void sdio_set_window(struct aml_wifi_hif *hif, u32 *cur_base, u32 win_reg, u32 addr)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC1 - 1];
+	u32 base = addr & AML_SDIO_BASE_MASK;
+
+	if (*cur_base != base) {
+		if (!func)
+			return;
+		sdio_claim_host(func);
+		sdio_writel(func, base, win_reg, NULL);
+		sdio_release_host(func);
+		*cur_base = base;
+	}
+}
+
+static bool addr_in(u32 addr, u32 start, u32 end)
+{
+	return addr >= start && addr < end;
+}
+
+static bool sram_addr_ok(u32 addr)
+{
+	return addr_in(addr, AML_ICCM_START, AML_ICCM_END) ||
+	       addr_in(addr, AML_MEM_START, AML_MEM_END);
+}
+
+static bool reg_addr_ok(u32 addr)
+{
+	return addr_in(addr, AML_AON_START, AML_AON_END) ||
+	       addr_in(addr, AML_REG_START, AML_REG_END) ||
+	       addr_in(addr, AML_USB_REG_START, AML_USB_REG_END);
+}
+
+static u32 aml_sdio_reg_read(struct aml_wifi_hif *hif, u32 addr)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC7 - 1];
+	int ret;
+	u32 val;
+
+	if (!func)
+		return 0;
+
+	if (!reg_addr_ok(addr)) {
+		dev_err_ratelimited(hif->dev, "func7 read out of range 0x%x\n",
+				    addr);
+		return 0;
+	}
+
+	guard(mutex)(&sdio->access_lock);
+	sdio_claim_host(func);
+	sdio_set_window(hif, &sdio->func7_base, AML_RG_SCFG_FUNC7_BADDR_A, addr);
+	val = sdio_readl(func, addr & AML_SDIO_ADDR_MASK, &ret);
+	if (ret)
+		dev_err_ratelimited(hif->dev, "failed to read func7 0x%08x: %d\n",
+				    addr, ret);
+	sdio_release_host(func);
+
+	return val;
+}
+
+static void aml_sdio_reg_write(struct aml_wifi_hif *hif, u32 addr, u32 val)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC7 - 1];
+	int ret;
+
+	if (!func)
+		return;
+
+	if (!reg_addr_ok(addr)) {
+		dev_err_ratelimited(hif->dev, "func7 write out of range 0x%x\n",
+				    addr);
+		return;
+	}
+
+	guard(mutex)(&sdio->access_lock);
+	sdio_claim_host(func);
+	sdio_set_window(hif, &sdio->func7_base, AML_RG_SCFG_FUNC7_BADDR_A, addr);
+	sdio_writel(func, val, addr & AML_SDIO_ADDR_MASK, &ret);
+	if (ret)
+		dev_err_ratelimited(hif->dev, "failed to write func7 0x%08x: %d\n",
+				    addr, ret);
+	sdio_release_host(func);
+}
+
+static u32 sdio_rw_shape(u32 chunk)
+{
+	if (chunk >= AML_HIF_BLOCK_SIZE)	/* sdio_max_byte_size() */
+		return round_down(chunk, AML_HIF_BLOCK_SIZE);
+	return round_down(chunk, 4);
+}
+
+static int aml_sdio_mem_read(struct aml_wifi_hif *hif, void *buf, u32 addr, u32 len)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC2 - 1];
+	bool fixed_addr = len <= 8;
+	void *base;
+	void *p;
+	int ret = 0;
+
+	guard(mutex)(&sdio->access_lock);
+	base = kzalloc(len, GFP_KERNEL);
+	if (!base)
+		return -ENOMEM;
+
+	p = base;
+	while (len) {
+		u32 chunk = min_t(u32, len,
+				  AML_SDIO_READ_MAX -
+				  (addr & AML_SDIO_ADDR_MASK));
+		u32 off = addr & AML_SDIO_ADDR_MASK;
+
+		if (!sram_addr_ok(addr)) {
+			dev_err_ratelimited(hif->dev,
+					    "sram read out of range 0x%x\n", addr);
+			ret = -EINVAL;
+			break;
+		}
+		sdio_set_window(hif, &sdio->func2_base, AML_RG_SCFG_FUNC2_BADDR_A,
+				addr);
+		sdio_claim_host(func);
+		if (fixed_addr) {
+			ret = sdio_readsb(func, p, off, chunk);
+		} else {
+			chunk = sdio_rw_shape(chunk);
+			if (!chunk) {
+				ret = sdio_readsb(func, p, off, len);
+				sdio_release_host(func);
+				break;
+			}
+			ret = sdio_memcpy_fromio(func, p, off,
+						 sdio_align_size(func, chunk));
+		}
+		sdio_release_host(func);
+		if (ret)
+			break;
+		p += chunk;
+		addr += chunk;
+		len -= chunk;
+	}
+	memcpy(buf, base, p - base);
+	kfree(base);
+
+	return ret;
+}
+
+static int aml_sdio_mem_write(struct aml_wifi_hif *hif, const void *buf, u32 addr,
+			      u32 len)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC2 - 1];
+	bool fixed_addr = len <= 8;
+	void *base;
+	u8 *p;
+	int ret = 0;
+
+	guard(mutex)(&sdio->access_lock);
+	base = kzalloc(len, GFP_KERNEL);
+	if (!base)
+		return -ENOMEM;
+	memcpy(base, buf, len);
+
+	p = base;
+	while (len) {
+		u32 chunk = min_t(u32, len,
+				  AML_SDIO_READ_MAX -
+				  (addr & AML_SDIO_ADDR_MASK));
+		u32 off = addr & AML_SDIO_ADDR_MASK;
+
+		if (!sram_addr_ok(addr)) {
+			dev_err_ratelimited(hif->dev,
+					    "sram write out of range 0x%x\n", addr);
+			ret = -EINVAL;
+			break;
+		}
+		sdio_set_window(hif, &sdio->func2_base, AML_RG_SCFG_FUNC2_BADDR_A,
+				addr);
+		sdio_claim_host(func);
+		if (fixed_addr) {
+			ret = sdio_writesb(func, off, p, chunk);
+		} else {
+			chunk = sdio_rw_shape(chunk);
+			if (!chunk) {
+				ret = sdio_writesb(func, off, p, len);
+				sdio_release_host(func);
+				break;
+			}
+			ret = sdio_memcpy_toio(func, off, p,
+					       sdio_align_size(func, chunk));
+		}
+		sdio_release_host(func);
+		if (ret)
+			break;
+		p += chunk;
+		addr += chunk;
+		len -= chunk;
+	}
+	kfree(base);
+	return ret;
+}
+
+static int aml_sdio_fw_download(struct aml_wifi_hif *hif, const void *buf,
+				u32 addr, u32 len)
+{
+	return aml_sdio_mem_write(hif, buf, addr, len);
+}
+
+static int aml_sdio_rx_read(struct aml_wifi_hif *hif, void *buf, u32 addr, u32 len)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC6 - 1];
+	u8 *p = buf;
+	int ret = 0;
+
+	guard(mutex)(&sdio->access_lock);
+	while (len) {
+		u32 chunk = min_t(u32, len,
+				  AML_SDIO_READ_MAX -
+				  (addr & AML_SDIO_ADDR_MASK));
+		u32 off = addr & AML_SDIO_ADDR_MASK;
+
+		sdio_set_window(hif, &sdio->func6_base, AML_RG_SCFG_SRAM_FUNC6, addr);
+		sdio_claim_host(func);
+		ret = sdio_memcpy_fromio(func, p, off,
+					 sdio_align_size(func, chunk));
+		sdio_release_host(func);
+		if (ret)
+			break;
+		p += chunk;
+		addr += chunk;
+		len -= chunk;
+	}
+
+	return ret;
+}
+
+static void aml_tx_page_rptr_advance(struct aml_wifi *aml, u32 page_num)
+{
+	struct aml_wifi_hif *hif = aml->hif;
+	u32 read_ptr;
+	int retry = 0;
+
+	aml->tx_page_offset = (aml->tx_page_offset + page_num) %
+			      AML_WIFI_TX_ADDRESSTABLE_NUM;
+
+	do {
+		aml_sdio_reg_write(hif, AML_TXPAGE_TABLE_RPTR,
+				   aml->tx_page_offset);
+		read_ptr = aml_sdio_reg_read(hif, AML_TXPAGE_TABLE_RPTR) &
+			   ~BIT(31);
+		retry++;
+		if (aml->tx_page_offset != read_ptr)
+			usleep_range(20, 40);
+	} while (aml->tx_page_offset != read_ptr && retry <= 10);
+
+	if (aml->tx_page_offset != read_ptr)
+		dev_err(hif->dev, "failed to update tx page rptr\n");
+}
+
+static int aml_sdio_send_frame(struct aml_wifi_hif *hif,
+			       struct aml_wifi_hif_scat_req *req)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct aml_wifi *aml = hif->ahw;
+	struct sdio_func *func;
+	struct mmc_host *host;
+	struct mmc_request mrq = { };
+	struct mmc_command cmd = { };
+	struct mmc_data dat = { };
+	struct scatterlist *sg;
+	unsigned int blk_size, blk_num, max_blk_count, max_req_size;
+	int sg_count, sgitem_count, ttl_len, ttl_page_num, pkt_offset = 0;
+	int result = 0;
+
+	if (!req || req->scat_count <= 0 ||
+	    req->scat_count > AML_HIF_SCAT_ITEMS_MAX)
+		return -EINVAL;
+
+	func = sdio->func->card->sdio_func[SDIO_FUNC4 - 1];
+	if (!func)
+		return -ENODEV;
+
+	host = func->card->host;
+	blk_size = func->cur_blksize;
+	max_blk_count = min_t(unsigned int, host->max_blk_count,
+			      AML_SDIO_MAX_BLK_CNT);
+	max_req_size = min_t(unsigned int, max_blk_count * blk_size,
+			     host->max_req_size);
+	max_req_size &= ~(hif->page_len - 1);
+
+	sg = req->sg;
+	sgitem_count = 0;
+
+	while (sgitem_count < req->scat_count) {
+		ttl_len = 0;
+		sg_count = 0;
+		ttl_page_num = 0;
+		sg_init_table(sg, AML_HIF_SCAT_ITEMS_MAX);
+		memset(&cmd, 0, sizeof(cmd));
+		memset(&dat, 0, sizeof(dat));
+
+		while (sgitem_count < req->scat_count &&
+		       ttl_len < max_req_size) {
+			int packet_len, sg_data_size, room;
+			bool whole_item;
+			u8 *pdata;
+
+			if (sg_count >= AML_HIF_SCAT_ITEMS_MAX)
+				break;
+
+			packet_len = req->scat_list[sgitem_count].len;
+			pdata = req->scat_list[sgitem_count].packet;
+			pdata += pkt_offset;
+
+			room = max_req_size - ttl_len;
+			sg_data_size = ALIGN(packet_len - pkt_offset,
+					     hif->page_len);
+			whole_item = sg_data_size <= room;
+			if (!whole_item) {
+				if (ttl_len || room < blk_size)
+					break;
+				sg_data_size = room;
+			}
+
+			sg_set_buf(&sg[sg_count++], pdata, sg_data_size);
+			ttl_len += sg_data_size;
+
+			if (whole_item) {
+				ttl_page_num +=
+					req->scat_list[sgitem_count].page_num;
+				sgitem_count++;
+				pkt_offset = 0;
+			} else {
+				pkt_offset += sg_data_size;
+			}
+		}
+
+		if (!ttl_len)
+			break;
+
+		blk_num = ttl_len / blk_size;
+		dat.flags = MMC_DATA_WRITE;
+		dat.sg = sg;
+		dat.sg_len = sg_count;
+		dat.blksz = blk_size;
+		dat.blocks = blk_num;
+
+		cmd.opcode = SD_IO_RW_EXTENDED;
+		cmd.arg = 1 << 31;		/* write */
+		cmd.arg |= (SDIO_FUNC4 & 0x7) << 28;
+		cmd.arg |= 1 << 27;		/* block mode */
+		cmd.arg |= dat.blocks & 0x1ff;
+		cmd.flags = MMC_RSP_SPI_R5 | MMC_RSP_R5 | MMC_CMD_ADTC;
+
+		mrq.cmd = &cmd;
+		mrq.data = &dat;
+
+		sdio_claim_host(func);
+		mmc_set_data_timeout(&dat, func->card);
+		mmc_wait_for_req(host, &mrq);
+		sdio_release_host(func);
+
+		if (cmd.error || dat.error) {
+			dev_err(hif->dev,
+				"failed to write func4 cmd53: cmd=%d data=%d\n",
+				cmd.error, dat.error);
+			result = cmd.error ? cmd.error : dat.error;
+			break;
+		}
+
+		aml_tx_page_rptr_advance(aml, ttl_page_num);
+	}
+
+	return result;
+}
+
+static void aml_sdio_irq_enable(struct aml_wifi_hif *hif, bool enable)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC1 - 1];
+	int ret;
+
+	if (!func)
+		return;
+
+	sdio_claim_host(func);
+	ret = 0;
+	if (enable) {
+		ret = sdio_claim_irq(func, aml_sdio_irq_handler);
+		if (!ret)
+			sdio_f0_writeb(func, 0x3, SDIO_CCCR_IENx, &ret);
+	} else {
+		sdio_release_irq(func);
+	}
+	sdio_release_host(func);
+}
+
+static bool aml_sdio_irq_pending(struct aml_wifi_hif *hif, u32 *irq_status)
+{
+	*irq_status = aml_sdio_reg_read(hif, AML_FW_HOST_IRQ_STS) &
+		      ~AML_SDIO_FW2HOST_EN;
+	return *irq_status != 0;
+}
+
+static void aml_sdio_irq_ack(struct aml_wifi_hif *hif, u32 irq_status)
+{
+	aml_sdio_reg_write(hif, AML_FW_HOST_IRQ_CLEAR,
+			   irq_status & ~AML_SDIO_FW2HOST_EN);
+}
+
+static bool aml_sdio_irq_rearm(struct aml_wifi_hif *hif)
+{
+	int retry;
+
+	for (retry = 0; retry < AML_SDIO_IRQ_GATE_RETRY; retry++) {
+		aml_sdio_reg_write(hif, AML_FW_HOST_IRQ_CLEAR,
+				   AML_SDIO_FW2HOST_EN);
+		if (aml_sdio_reg_read(hif, AML_FW_HOST_IRQ_CLEAR) &
+		    AML_SDIO_FW2HOST_EN)
+			break;
+		usleep_range(20, 40);
+	}
+	if (retry == AML_SDIO_IRQ_GATE_RETRY)
+		dev_err_ratelimited(hif->dev, "failed to reopen fw irq gate\n");
+
+	return (aml_sdio_reg_read(hif, AML_FW_HOST_IRQ_STS) &
+		~AML_SDIO_FW2HOST_EN) != 0;
+}
+
+static u32 aml_sdio_fw_rx_ptr(struct aml_wifi_hif *hif)
+{
+	return aml_sdio_reg_read(hif, AML_FW_HOST_RX_RPTR) &
+	       AML_FW_RX_PTR_MASK;
+}
+
+static int aml_sdio_fw_start(struct aml_wifi_hif *hif)
+{
+	u32 val;
+
+	aml_sdio_reg_write(hif, AML_RG_CPU_ROM_ADDR,
+			   AML_WIFI_MAC_ICCM_ROM_AHB_BASE);
+
+	val = aml_sdio_reg_read(hif, AML_RG_PMU_A12);
+	val |= AML_BIT_PMU_A12_START_CPU_SW;
+	aml_sdio_reg_write(hif, AML_RG_PMU_A12, val);
+
+	usleep_range(100, 150);
+	return 0;
+}
+
+static int aml_sdio_power_on(struct aml_wifi_hif *hif)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC1 - 1];
+	int ret, i;
+	u8 val;
+
+	if (!func)
+		return -ENODEV;
+
+	guard(mutex)(&sdio->access_lock);
+	sdio_claim_host(func);
+	val = sdio_readb(func, AML_REG_SDIO_PMU_CFG1, &ret);
+	if (ret)
+		goto out;
+	val |= AML_BIT_SDIO_WL_EN_VAL;
+	val |= AML_BIT_SDIO_WL_EN_MANUAL;
+	sdio_writeb(func, val, AML_REG_SDIO_PMU_CFG1, &ret);
+	if (ret)
+		goto out;
+
+	for (i = 0; i < AML_SDIO_PMU_ACT_POLL_MAX; i++) {
+		val = sdio_readb(func, AML_REG_SDIO_PMU_STATUS0, &ret);
+		val &= AML_SDIO_WL_PMU_STATE_MASK;
+		if (ret)
+			goto out;
+		if (val == AML_SDIO_PMU_ACT_MODE)
+			break;
+		usleep_range(500, 700);
+	}
+
+	if (i == AML_SDIO_PMU_ACT_POLL_MAX) {
+		ret = -ETIMEDOUT;
+		goto out;
+	}
+
+	val = sdio_readb(func, AML_RG_SCFG_SELECT_RST, &ret);
+	if (ret)
+		goto out;
+	val |= AML_BIT_SDIO_SCFG_SELECT_RST;
+	sdio_writeb(func, val, AML_RG_SCFG_SELECT_RST, &ret);
+
+out:
+	if (ret)
+		dev_err(hif->dev, "failed to power on the wifi: %d\n", ret);
+	sdio_release_host(func);
+	return ret;
+}
+
+static void aml_sdio_power_off(struct aml_wifi_hif *hif)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC1 - 1];
+	int ret;
+	u8 val;
+
+	if (!func)
+		return;
+
+	guard(mutex)(&sdio->access_lock);
+	sdio_claim_host(func);
+	val = sdio_readb(func, AML_RG_SCFG_SELECT_RST, &ret);
+	if (ret)
+		goto out;
+	val |= AML_BIT_SDIO_SCFG_SELECT_RST;
+	sdio_writeb(func, val, AML_RG_SCFG_SELECT_RST, &ret);
+	if (ret)
+		goto out;
+
+	msleep(AML_SDIO_RST_SETTLE_MS);
+
+	val = sdio_readb(func, AML_REG_SDIO_PMU_CFG1, &ret);
+	if (ret)
+		goto out;
+	val &= (~AML_BIT_SDIO_WL_EN_VAL);
+	val |= AML_BIT_SDIO_WL_EN_MANUAL;
+	sdio_writeb(func, val, AML_REG_SDIO_PMU_CFG1, &ret);
+
+out:
+	if (ret)
+		dev_err(hif->dev, "failed to power off the wifi: %d\n", ret);
+	sdio_release_host(func);
+}
+
+static int aml_sdio_allow_fw_sleep(struct aml_wifi_hif *hif)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC1 - 1];
+	int ret, i;
+	u8 val;
+
+	if (!func)
+		return -ENODEV;
+
+	guard(mutex)(&sdio->access_lock);
+	sdio_claim_host(func);
+	for (i = 0; i < AML_SDIO_CMD52_WRITE_RETRY; i++) {
+		val = sdio_readb(func, AML_REG_SDIO_PMU_CFG1, &ret);
+		if (ret)
+			break;
+		val &= ~(AML_BIT_SDIO_WL_PMU_SLEEP_BAN | AML_BIT_SDIO_WL_SLP_BAN);
+		sdio_writeb(func, val, AML_REG_SDIO_PMU_CFG1, &ret);
+		if (!ret)
+			break;
+		usleep_range(100, 150);
+	}
+	sdio_release_host(func);
+
+	if (ret)
+		dev_err(hif->dev, "failed to allow fw sleep: %d\n", ret);
+	return ret;
+}
+
+static void aml_sdio_wait_fw_ready(struct aml_wifi_hif *hif)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC1 - 1];
+	int ret = -ENODEV, i;
+	u8 val = 0;
+
+	if (func) {
+		guard(mutex)(&sdio->access_lock);
+		sdio_claim_host(func);
+		for (i = 0; i < AML_SDIO_FW_READY_POLL_MAX; i++) {
+			val = sdio_readb(func, AML_REG_SDIO_PMU_STATUS0, &ret);
+			if (ret || (val & AML_BIT_SDIO_WL_FW_READY))
+				break;
+			usleep_range(600, 800);
+		}
+		sdio_release_host(func);
+		if (!ret && (val & AML_BIT_SDIO_WL_FW_READY))
+			return;
+	}
+
+	if (aml_sdio_reg_read(hif, AML_SDIO_RG_AON_A30) & BIT(0))
+		return;
+
+	dev_err(hif->dev, "failed to wait for fw ready, status0 0x%x\n", val);
+}
+
+static int aml_sdio_wake_fw(struct aml_wifi_hif *hif)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC1 - 1];
+	bool slp_ban_int = false;
+	bool act = false;
+	int ret = 0, i;
+	u8 cfg0, val;
+
+	if (!func)
+		return -ENODEV;
+
+	scoped_guard(mutex, &sdio->access_lock) {
+		sdio_claim_host(func);
+		for (i = 0; i < AML_SDIO_CMD52_WRITE_RETRY; i++) {
+			val = sdio_readb(func, AML_REG_SDIO_PMU_CFG1, &ret);
+			if (ret)
+				break;
+			val |= AML_BIT_SDIO_WL_PMU_SLEEP_BAN | AML_BIT_SDIO_WL_SLP_BAN;
+			sdio_writeb(func, val, AML_REG_SDIO_PMU_CFG1, &ret);
+			if (!ret)
+				break;
+			usleep_range(100, 150);
+		}
+		if (ret)
+			goto out;
+		usleep_range(100, 150);
+
+		val = sdio_readb(func, AML_REG_SDIO_PMU_STATUS0, &ret);
+		if (ret)
+			goto out;
+		if ((val & AML_SDIO_WL_PMU_STATE_MASK) == AML_SDIO_PMU_ACT_MODE) {
+			slp_ban_int = true;
+			act = true;
+			goto out;
+		}
+
+		cfg0 = sdio_readb(func, AML_REG_SDIO_PMU_CFG0, &ret);
+		if (ret)
+			goto out;
+		cfg0 |= AML_BIT_SDIO_WL_CMD52_WAKE;
+		for (i = 0; i < AML_SDIO_CMD52_WRITE_RETRY; i++) {
+			sdio_writeb(func, cfg0, AML_REG_SDIO_PMU_CFG0, &ret);
+			if (!ret)
+				break;
+			usleep_range(100, 150);
+		}
+		if (ret)
+			goto out;
+
+		for (i = 0; i < AML_SDIO_PMU_WAKE_POLL_MAX; i++) {
+			val = sdio_readb(func, AML_REG_SDIO_PMU_STATUS0, &ret);
+			if (!ret && (val & AML_SDIO_WL_PMU_STATE_MASK) ==
+					AML_SDIO_PMU_ACT_MODE) {
+				act = true;
+				break;
+			}
+			usleep_range(500, 700);
+		}
+
+		cfg0 &= ~AML_BIT_SDIO_WL_CMD52_WAKE;
+		sdio_writeb(func, cfg0, AML_REG_SDIO_PMU_CFG0, &ret);
+		if (!act && !ret)
+			ret = -ETIMEDOUT;
+out:
+		sdio_release_host(func);
+	}
+
+	if (ret)
+		return ret;
+
+	if (slp_ban_int) {
+		val = aml_sdio_reg_read(hif, AML_HOST_FW_IRQ_SET);
+		aml_sdio_reg_write(hif, AML_HOST_FW_IRQ_SET,
+				   val | AML_BIT_SDIO_SLP_BAN_INT);
+	}
+
+	aml_sdio_reg_write(hif, AML_SDIO_RG_AON_A105, 0);
+
+	aml_sdio_wait_fw_ready(hif);
+	return 0;
+}
+
+static int aml_sdio_suspend(struct aml_wifi_hif *hif, bool wowlan)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC1 - 1];
+	mmc_pm_flag_t flags;
+	int ret = 0, i;
+
+	if (!func)
+		return 0;
+
+	if (hif->ahw && hif->ahw->fw_dl_done)
+		aml_sdio_allow_fw_sleep(hif);
+
+	for (i = 0; i < ARRAY_SIZE(sdio->func->card->sdio_func); i++) {
+		struct sdio_func *f = sdio->func->card->sdio_func[i];
+
+		if (!f)
+			continue;
+		flags = sdio_get_host_pm_caps(f);
+		if (flags & MMC_PM_KEEP_POWER)
+			ret = sdio_set_host_pm_flags(f, MMC_PM_KEEP_POWER);
+		if (ret)
+			return ret;
+		if (wowlan && (flags & MMC_PM_WAKE_SDIO_IRQ))
+			ret = sdio_set_host_pm_flags(f, MMC_PM_WAKE_SDIO_IRQ);
+		if (ret)
+			return ret;
+	}
+	return ret;
+}
+
+static int aml_sdio_resume(struct aml_wifi_hif *hif)
+{
+	if (hif->ahw && hif->ahw->fw_dl_done)
+		return aml_sdio_wake_fw(hif);
+
+	return 0;
+}
+
+static u32 aml_sdio_mpdu_pages(struct aml_wifi_hif *hif, u32 mpdu_len)
+{
+	u32 page_len = hif->page_len;
+
+	return (mpdu_len + AML_WIFI_FW_TXDESC_DATAOFFSET - 12 + page_len - 13) /
+	       (page_len - 12);
+}
+
+static u32 aml_sdio_scat_len(struct aml_wifi_hif *hif, u32 mpdu_len)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC4 - 1];
+	int blk_sz = func ? func->cur_blksize : 512;
+
+	return ALIGN(mpdu_len + AML_WIFI_HI_TXDESC_DATAOFFSET, blk_sz);
+}
+
+static int aml_sdio_fw_post_start(struct aml_wifi_hif *hif)
+{
+	struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+	struct sdio_func *func = sdio->func->card->sdio_func[SDIO_FUNC1 - 1];
+	u32 val;
+	int err;
+
+	if (!func)
+		return -ENODEV;
+
+	val = aml_sdio_reg_read(hif, AML_RG_SDIO_IF_MISC_CTRL);
+	aml_sdio_reg_write(hif, AML_RG_SDIO_IF_MISC_CTRL,
+			   val | BIT(8) | BIT(9) | BIT(23) | BIT(24));
+
+	val = aml_sdio_reg_read(hif, AML_RG_SDIO_IF_MISC_CTRL2);
+	aml_sdio_reg_write(hif, AML_RG_SDIO_IF_MISC_CTRL2, val | BIT(6));
+
+	val = aml_sdio_reg_read(hif, AML_RG_SDIO_A6);
+	val |= BIT(0);
+	val &= ~(0x3f << 8);
+	aml_sdio_reg_write(hif, AML_RG_SDIO_A6, val);
+
+	val = aml_sdio_reg_read(hif, AML_FW_HOST_IRQ_CFG);
+	aml_sdio_reg_write(hif, AML_FW_HOST_IRQ_CFG,
+			   val | AML_FW_IRQ_CFG_NO_READ_CLR);
+	aml_sdio_reg_write(hif, AML_FW_HOST_IRQ_ENABLE, 0xffffffff);
+	val = aml_sdio_reg_read(hif, AML_FW_HOST_IRQ_CLEAR);
+	aml_sdio_reg_write(hif, AML_FW_HOST_IRQ_CLEAR,
+			   (val | AML_SDIO_FW2HOST_EN) &
+			   ~AML_SDIO_FW2HOST_GPIO_EN);
+
+	sdio_claim_host(func);
+	val = sdio_readl(func, AML_RG_SCFG_FUNC1_AUTO_TX, &err);
+	if (!err)
+		sdio_writel(func, val | BIT(4), AML_RG_SCFG_FUNC1_AUTO_TX,
+			    &err);
+	sdio_release_host(func);
+	if (err)
+		dev_warn(hif->dev, "failed to update func1 AUTO_TX: %d\n", err);
+
+	val = aml_sdio_reg_read(hif, AML_RG_SDIO_IF_MISC_CTRL);
+	aml_sdio_reg_write(hif, AML_RG_SDIO_IF_MISC_CTRL, val & ~BIT(2));
+
+	val = aml_sdio_reg_read(hif, AML_TXPAGE_CONFIG_INFO2);
+	val &= ~(BIT(16) | BIT(17));
+	val |= BIT(19) | 0x9;
+	aml_sdio_reg_write(hif, AML_TXPAGE_CONFIG_INFO2, val);
+	return 0;
+}
+
+static const struct aml_wifi_hif_ops aml_sdio_hif_ops = {
+	.can_wowlan	= true,
+	.rx_hw_rdptr	= true,
+	.fw_tx_page_credit	= true,
+	.reg_read	= aml_sdio_reg_read,
+	.reg_write	= aml_sdio_reg_write,
+	.mem_read	= aml_sdio_mem_read,
+	.mem_write	= aml_sdio_mem_write,
+	.fw_download	= aml_sdio_fw_download,
+	.mpdu_pages	= aml_sdio_mpdu_pages,
+	.scat_len	= aml_sdio_scat_len,
+	.send_frame	= aml_sdio_send_frame,
+	.rx_read	= aml_sdio_rx_read,
+	.irq_enable	= aml_sdio_irq_enable,
+	.irq_pending	= aml_sdio_irq_pending,
+	.irq_ack	= aml_sdio_irq_ack,
+	.irq_rearm	= aml_sdio_irq_rearm,
+	.fw_rx_ptr	= aml_sdio_fw_rx_ptr,
+	.fw_start	= aml_sdio_fw_start,
+	.fw_post_start	= aml_sdio_fw_post_start,
+	.suspend	= aml_sdio_suspend,
+	.resume		= aml_sdio_resume,
+};
+
+static int aml_sdio_pm_suspend(struct device *dev)
+{
+	struct sdio_func *func = dev_to_sdio_func(dev);
+	struct aml_wifi_hif *hif = sdio_get_drvdata(func);
+
+	if (!hif)
+		return 0;
+	return aml_sdio_suspend(hif, false);
+}
+
+static int aml_sdio_pm_resume(struct device *dev)
+{
+	return 0;
+}
+
+static void aml_sdio_irq_handler(struct sdio_func *func)
+{
+	struct sdio_func *func7 = func->card->sdio_func[SDIO_FUNC7 - 1];
+	struct aml_wifi_hif *hif;
+
+	if (!func7)
+		return;
+	hif = sdio_get_drvdata(func7);
+	if (hif)
+		aml_wifi_irq(hif);
+}
+
+static int aml_sdio_probe(struct sdio_func *func,
+			  const struct sdio_device_id *id)
+{
+	struct aml_wifi_hif *hif;
+	struct aml_wifi_sdio *sdio;
+	int ret;
+
+	sdio_claim_host(func);
+	ret = sdio_enable_func(func);
+	if (ret) {
+		sdio_release_host(func);
+		return ret;
+	}
+	sdio_set_block_size(func, AML_HIF_BLOCK_SIZE);
+	sdio_release_host(func);
+
+	if (func->num != SDIO_FUNC7)
+		return 0;
+
+	hif = kzalloc_obj(*hif);
+	if (!hif) {
+		ret = -ENOMEM;
+		goto err;
+	}
+	sdio = kzalloc(sizeof(*sdio), GFP_KERNEL);
+	if (!sdio) {
+		kfree(hif);
+		hif = NULL;
+		ret = -ENOMEM;
+		goto err;
+	}
+	hif->bus_priv = sdio;
+	sdio->func = func;
+	mutex_init(&sdio->access_lock);
+
+	hif->bus = AML_BUS_SDIO;
+	hif->dev = &func->dev;
+	hif->ops = &aml_sdio_hif_ops;
+	hif->page_len = AML_WIFI_PAGE_LEN;
+	hif->rom_verify = true;
+
+	ret = aml_of_probe(hif);
+	if (ret == -ENODEV)
+		hif->firmware_name = (const char *)id->driver_data;
+	else if (ret)
+		goto err_free;
+
+	sdio_set_drvdata(func, hif);
+	ret = aml_sdio_power_on(hif);
+	if (ret)
+		goto err_free;
+
+	ret = aml_wifi_probe(hif);
+	if (ret)
+		goto err_power;
+
+	return 0;
+
+err_power:
+	aml_sdio_power_off(hif);
+err_free:
+	sdio_set_drvdata(func, NULL);
+	mutex_destroy(&sdio->access_lock);
+	kfree(sdio);
+	kfree(hif);
+err:
+	sdio_claim_host(func);
+	sdio_disable_func(func);
+	sdio_release_host(func);
+	return ret;
+}
+
+static void aml_sdio_remove(struct sdio_func *func)
+{
+	struct aml_wifi_hif *hif = sdio_get_drvdata(func);
+
+	if (func->num == SDIO_FUNC7 && hif) {
+		struct aml_wifi_sdio *sdio = to_sdio_hif(hif);
+
+		aml_wifi_remove(hif);
+		aml_sdio_power_off(hif);
+		sdio_set_drvdata(func, NULL);
+		mutex_destroy(&sdio->access_lock);
+		kfree(sdio);
+		kfree(hif);
+	}
+
+	sdio_claim_host(func);
+	sdio_disable_func(func);
+	sdio_release_host(func);
+}
+
+static const struct sdio_device_id aml_sdio_ids[] = {
+	{ SDIO_DEVICE(SDIO_VENDOR_ID_AMLOGIC, SDIO_DEVICE_ID_AMLOGIC_W165S1),
+		.driver_data = (kernel_ulong_t)AML_W165S1_FW_NAME },
+	{ }
+};
+MODULE_DEVICE_TABLE(sdio, aml_sdio_ids);
+
+static const struct dev_pm_ops aml_sdio_pm_ops = {
+	.suspend	= aml_sdio_pm_suspend,
+	.resume		= aml_sdio_pm_resume,
+};
+
+static struct sdio_driver aml_sdio_driver = {
+	.name		= "aml_w165s1",
+	.id_table	= aml_sdio_ids,
+	.probe		= aml_sdio_probe,
+	.remove		= aml_sdio_remove,
+	.drv.pm		= &aml_sdio_pm_ops,
+};
+
+int aml_sdio_register(void)
+{
+	return sdio_register_driver(&aml_sdio_driver);
+}
+
+void aml_sdio_unregister(void)
+{
+	sdio_unregister_driver(&aml_sdio_driver);
+}
diff --git a/drivers/net/wireless/amlogic/w165x1/sdio.h b/drivers/net/wireless/amlogic/w165x1/sdio.h
new file mode 100644
index 000000000000..c17a6d34d181
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/sdio.h
@@ -0,0 +1,81 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR MIT) */
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * sdio.h - SDIO HIF driver internal definitions.
+ */
+#ifndef _AML_WIFI_HIF_SDIO_H_
+#define _AML_WIFI_HIF_SDIO_H_
+
+#include <linux/bits.h>
+
+#define AML_SDIO_READ_MAX	(128U << 10)
+
+#define AML_SDIO_PMU_ACT_MODE		0x6
+#define AML_SDIO_PMU_ACT_POLL_MAX	50
+#define AML_SDIO_RST_SETTLE_MS		50
+
+#define AML_REG_SDIO_PMU_CFG0		0x220
+#define AML_BIT_SDIO_WL_CMD52_WAKE	BIT(0)  /* rising edge wakes the pmu */
+
+#define AML_REG_SDIO_PMU_STATUS0	0x23c
+#define AML_SDIO_WL_PMU_STATE_MASK	GENMASK(3, 0)
+#define AML_BIT_SDIO_WL_FW_READY	BIT(4)  /* STATUS0[7:4] = AON_A30[3:0] */
+
+/* host to fw "forbid fw sleep" notification (HOST_FW_IRQ_SET bit30) */
+#define AML_BIT_SDIO_SLP_BAN_INT	BIT(30)
+
+#define AML_SDIO_PMU_WAKE_POLL_MAX	10
+#define AML_SDIO_FW_READY_POLL_MAX	500
+#define AML_SDIO_CMD52_WRITE_RETRY	5
+
+/* bit0: reset the sdio slave, keeps it in the selected state */
+#define AML_RG_SCFG_SELECT_RST		0x9000
+#define AML_BIT_SDIO_SCFG_SELECT_RST	BIT(0)
+
+#define AML_REG_SDIO_PMU_CFG1		0x221
+#define AML_BIT_SDIO_WL_PMU_SLP_MANUAL	BIT(0)  /* 1: bit1 manual sleep takes effect */
+#define AML_BIT_SDIO_WL_PMU_SLP_VAL	BIT(1)  /* 1: force pmu sleep, 0: exit sleep */
+#define AML_BIT_SDIO_WL_EN_MANUAL	BIT(2)  /* 1: bit3 WL_EN level takes effect */
+#define AML_BIT_SDIO_WL_EN_VAL		BIT(3)  /* 1: pull WL_EN high, 0: pull it low */
+#define AML_BIT_SDIO_WL_PMU_SLEEP_BAN	BIT(4)  /* 1: keep pmu fsm out of SLEEP */
+#define AML_BIT_SDIO_WL_SLP_BAN		BIT(5)  /* sleep_ban info, PMU_A23 bit0 */
+
+#define AML_RG_SDIO_IF_MISC_CTRL		0xf7f82080
+#define AML_RG_SDIO_IF_MISC_CTRL2		0xf7f82084
+#define AML_RG_SDIO_A6				0xf7f82018
+#define AML_TXPAGE_CONFIG_INFO2			0xf7f850a8
+#define AML_RG_SCFG_FUNC1_AUTO_TX		0x8181
+
+#define AML_FW_RX_PTR_MASK		GENMASK(17, 0)
+
+#define AML_SDIO_FW2HOST_GPIO_EN		BIT(20)
+
+#define AML_SDIO_FW2HOST_EN			BIT(31)
+
+enum sdio_std_funnum {
+	SDIO_FUNC0 = 0,
+	SDIO_FUNC1,
+	SDIO_FUNC2,
+	SDIO_FUNC3,
+	SDIO_FUNC4,
+	SDIO_FUNC5,
+	SDIO_FUNC6,
+	SDIO_FUNC7,
+};
+
+#if IS_ENABLED(CONFIG_AMLOGIC_W165X1_SDIO)
+int aml_sdio_register(void);
+void aml_sdio_unregister(void);
+#else
+static inline int aml_sdio_register(void)
+{
+	return 0;
+}
+
+static inline void aml_sdio_unregister(void)
+{
+}
+#endif
+
+#endif /* _AML_WIFI_HIF_SDIO_H_ */
diff --git a/drivers/net/wireless/amlogic/w165x1/tx.c b/drivers/net/wireless/amlogic/w165x1/tx.c
new file mode 100644
index 000000000000..366f3e861c28
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/tx.c
@@ -0,0 +1,1154 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * tx.c - TX descriptor helpers, the TX data path and scatter request
+ * lifecycle.
+ */
+#include <linux/delay.h>
+#include <linux/etherdevice.h>
+#include <linux/ieee80211.h>
+#include <linux/kernel.h>
+#include <linux/slab.h>
+#include <linux/string.h>
+#include <net/mac80211.h>
+
+#include "aml.h"
+#include "cmdevt.h"
+#include "hif.h"
+#include "mac.h"
+#include "tx.h"
+
+#define AML_WIFI_WAPI_EXP_LEN	34
+#define AML_PPDU_MAX_TIME_US	4000
+
+static const u16 aml_ht_bits_per_symbol[AML_WIFI_11N_RATE_NUM][AML_WIFI_BW20_40_NUM] = {
+	/* 20MHz 40MHz */
+	{ 26, 54 },		/* MCS0: BPSK 1/2 */
+	{ 52, 108 },		/* MCS1: QPSK 1/2 */
+	{ 78, 162 },		/* MCS2: QPSK 3/4 */
+	{ 104, 216 },		/* MCS3: 16-QAM 1/2 */
+	{ 156, 324 },		/* MCS4: 16-QAM 3/4 */
+	{ 208, 432 },		/* MCS5: 64-QAM 2/3 */
+	{ 234, 486 },		/* MCS6: 64-QAM 3/4 */
+	{ 260, 540 },		/* MCS7: 64-QAM 5/6 */
+};
+
+static const u16 aml_vht_bits_per_symbol[AML_WIFI_11AC_RATE_NUM][AML_WIFI_BW20_40_80_NUM] = {
+	/* 20MHz 40MHz 80MHz */
+	{ 26, 54, 117 },	/* MCS0 */
+	{ 52, 108, 234 },	/* MCS1 */
+	{ 78, 162, 351 },	/* MCS2 */
+	{ 104, 216, 468 },	/* MCS3 */
+	{ 156, 324, 702 },	/* MCS4 */
+	{ 208, 432, 936 },	/* MCS5 */
+	{ 234, 486, 1053 },	/* MCS6 */
+	{ 260, 540, 1170 },	/* MCS7 */
+	{ 312, 648, 1404 },	/* MCS8 */
+	{ 0, 720, 1560 },	/* MCS9: 256-QAM 5/6 (not at 20MHz) */
+};
+
+static const u16 aml_he_bits_per_symbol[AML_WIFI_11AX_RATE_NUM][AML_WIFI_BW20_40_80_NUM] = {
+	/* 20MHz 40MHz 80MHz */
+	{ 117, 234, 490 },	/* MCS0 */
+	{ 234, 468, 980 },	/* MCS1 */
+	{ 351, 702, 1470 },	/* MCS2 */
+	{ 468, 936, 1960 },	/* MCS3 */
+	{ 702, 1404, 2940 },	/* MCS4 */
+	{ 936, 1872, 3920 },	/* MCS5 */
+	{ 1053, 2106, 4410 },	/* MCS6 */
+	{ 1170, 2340, 4900 },	/* MCS7 */
+	{ 1404, 2808, 5880 },	/* MCS8 */
+	{ 1560, 3120, 6533 },	/* MCS9 */
+	{ 1755, 3510, 7350 },	/* MCS10 */
+	{ 1950, 3900, 8166 },	/* MCS11 */
+};
+
+static u8 aml_tx_mac_rate_to_hw_rate(u8 rate_idx)
+{
+	if (rate_idx >= AML_WIFI_11B_RATE_NUM + AML_WIFI_11G_RATE_NUM)
+		return AML_WIFI_HW_RATE_1M;
+	return rate_idx;
+}
+
+static u32 aml_tx_rate_legacy(u8 hw_rate, bool short_preamble)
+{
+	u32 gi = (short_preamble && hw_rate <= AML_WIFI_HW_RATE_11M) ? 1 : 0;
+
+	return AML_WIFI_RATE_CODE(AML_WIFI_FORMAT_NON_HT, hw_rate & 0x0f,
+				  AML_WIFI_BW_20, gi, 0, 0, 0, 0);
+}
+
+static u32 aml_tx_rate_ht(u8 mcs, u8 bw, bool sgi)
+{
+	return AML_WIFI_RATE_CODE(AML_WIFI_FORMAT_HT_MF, mcs & 0x7f, bw, sgi ? 1 : 0, 0, 0, 0, 0);
+}
+
+static u32 aml_tx_rate_vht(u8 mcs, u8 bw, bool sgi)
+{
+	return AML_WIFI_RATE_CODE(AML_WIFI_FORMAT_VHT, mcs & 0x7f, bw, sgi ? 1 : 0, 0, 0, 0, 0);
+}
+
+u32 aml_tx_rate_he(u8 mcs, u8 bw, u8 gi)
+{
+	u8 ltf = (mcs >= 11) ? 2 : 1;
+
+	return AML_WIFI_RATE_CODE(AML_WIFI_FORMAT_HE_SU, mcs & 0x7f, bw, gi & 0x3, ltf, 0, 0, 2);
+}
+
+u16 aml_tx_sec_exp_len(u8 encrypt_type)
+{
+	switch (encrypt_type) {
+	case AML_WIFI_WEP64:
+	case AML_WIFI_WEP128:
+		return IEEE80211_WEP_IV_LEN + IEEE80211_WEP_ICV_LEN;
+	case AML_WIFI_TKIP:
+		return IEEE80211_TKIP_IV_LEN + MICHAEL_MIC_LEN +
+		       IEEE80211_TKIP_ICV_LEN;
+	case AML_WIFI_WPI:
+		return AML_WIFI_WAPI_EXP_LEN;
+	case AML_WIFI_AES:
+		return IEEE80211_CCMP_HDR_LEN + IEEE80211_CCMP_MIC_LEN;
+	case AML_WIFI_GCMP128:
+	case AML_WIFI_GCMP256:
+		return IEEE80211_GCMP_HDR_LEN + IEEE80211_GCMP_MIC_LEN;
+	default:
+		return 0;
+	}
+}
+
+u32 aml_tx_ampdu_max_len(u32 rate_code)
+{
+	u8 fmt = FIELD_GET(AML_WIFI_RATE_FMT, rate_code);
+	u8 mcs = FIELD_GET(AML_WIFI_RATE_MCS, rate_code);
+	u8 bw = min_t(u8, FIELD_GET(AML_WIFI_RATE_BW, rate_code),
+		      AML_WIFI_BW_80);
+	u8 gi = FIELD_GET(AML_WIFI_RATE_GI, rate_code);
+	u32 preamble_us, symbols, bits;
+	u32 sym_us_x10;
+
+	switch (fmt) {
+	case AML_WIFI_FORMAT_HT_MF:
+	case AML_WIFI_FORMAT_HT_GF:
+		preamble_us = 36;
+		if (mcs > 7)
+			return 0;
+		bits = aml_ht_bits_per_symbol[mcs][min_t(u8, bw, AML_WIFI_BW_40)];
+		sym_us_x10 = gi ? 36 : 40;
+		break;
+	case AML_WIFI_FORMAT_VHT:
+		preamble_us = 40;
+		if (mcs > 9)
+			return 0;
+		bits = aml_vht_bits_per_symbol[mcs][bw];
+		sym_us_x10 = 40;
+		break;
+	case AML_WIFI_FORMAT_HE_SU:
+		preamble_us = 50;
+		if (mcs > 11)
+			return 0;
+		bits = aml_he_bits_per_symbol[mcs][bw];
+		sym_us_x10 = gi == 1 ? 144 : gi == 2 ? 160 : 136;
+		break;
+	default:
+		return 0;
+	}
+
+	if (!bits)
+		return 0;
+
+	symbols = (AML_PPDU_MAX_TIME_US - preamble_us) * 10 / sym_us_x10;
+	return symbols * bits / 8;
+}
+
+void aml_tx_txdesc_fill(struct aml_wifi_tx_desc *desc, const struct aml_wifi_tx_info *ti)
+{
+	struct aml_wifi_tx_vector_bits *tv = &desc->tx_vector;
+	struct aml_wifi_fw_txpriv *priv = &desc->tx_priv;
+	struct aml_wifi_tx_option *opt = &desc->tx_option;
+	u32 fmt = FIELD_GET(AML_WIFI_RATE_FMT, ti->rate_code);
+	u32 flag;
+	bool ampdu = ti->aggr_num != 0;
+	u32 tv_len;
+
+	memset(desc, 0, AML_WIFI_HI_TXDESC_DATAOFFSET);
+
+	opt->key_idx = ti->key_idx;
+	opt->reserved = 0;
+	opt->pn[0] = ti->pn;
+	opt->pn[1] = ti->pn >> 8;
+	opt->pn[2] = ti->pn >> 16;
+	opt->pn[3] = ti->pn >> 24;
+	opt->pn[4] = ti->pn >> 32;
+	opt->pn[5] = ti->pn >> 40;
+
+	if (ampdu) {
+		tv_len = ti->ppdu_len;
+	} else {
+		tv_len = ti->mpdu_len +
+			 aml_tx_sec_exp_len(ti->encrypt_type) + FCS_LEN;
+		if (fmt == AML_WIFI_FORMAT_VHT || fmt == AML_WIFI_FORMAT_HE_SU)
+			tv_len += AML_WIFI_MPDU_DELIM_LEN;
+	}
+
+	tv->tv_ctrl = cpu_to_le32(FIELD_PREP(AML_WIFI_TV_TXCSUM_ENABLE,
+					     ti->hw_cksum) |
+				  FIELD_PREP(AML_WIFI_TV_ENCRYPTED_DISABLE,
+					     ti->encrypt_type == AML_WIFI_NO_CIPHER) |
+				  FIELD_PREP(AML_WIFI_TV_SQ_VALID, ti->is_beacon) |
+				  FIELD_PREP(AML_WIFI_TV_FC_VALID, 1) |
+				  FIELD_PREP(AML_WIFI_TV_BEACON_FLAG, ti->is_beacon) |
+				  FIELD_PREP(AML_WIFI_TV_TKIP_MIC_ENABLE, 1) |
+				  FIELD_PREP(AML_WIFI_TV_AMPDU_FLAG, ampdu) |
+				  FIELD_PREP(AML_WIFI_TV_BCMC, ti->is_mcast) |
+				  FIELD_PREP(AML_WIFI_TV_ACK_POLICY,
+					     ampdu ? AML_WIFI_ACK_POLICY_BLOCK_ACK :
+					     (ti->no_ack ? 1 : ti->ack_policy)));
+	tv->tv_len_vif = cpu_to_le32(FIELD_PREP(AML_WIFI_TV_LENGTH, tv_len) |
+				     FIELD_PREP(AML_WIFI_TV_WNET_VIF_ID, ti->vid) |
+				     FIELD_PREP(AML_WIFI_TV_TID_NUM, ti->tid));
+	tv->tv_fc_seq = cpu_to_le32(FIELD_PREP(AML_WIFI_TV_FRAME_CONTROL,
+					       ti->frame_ctrl) |
+				    FIELD_PREP(AML_WIFI_TV_SEQUENCE_NUM, ti->seq_ctrl));
+	tv->tv_retry_limits = cpu_to_le32(FIELD_PREP(AML_WIFI_TV_SHORT_RETRY_LIMIT,
+						     ti->short_retry_limit) |
+					  FIELD_PREP(AML_WIFI_TV_LONG_RETRY_LIMIT,
+						     ti->long_retry_limit) |
+					  FIELD_PREP(AML_WIFI_TV_RETRY_LIMIT0,
+						     ti->try_num[0]) |
+					  FIELD_PREP(AML_WIFI_TV_RETRY_LIMIT1,
+						     ti->try_num[1]) |
+					  FIELD_PREP(AML_WIFI_TV_RETRY_LIMIT2,
+						     ti->try_num[2]) |
+					  FIELD_PREP(AML_WIFI_TV_RETRY_LIMIT3,
+						     ti->try_num[3]));
+
+	tv->rate_info0 = cpu_to_le32(ti->rate_code);
+	tv->rate_info1 = cpu_to_le32(ti->rate_code_try[0]);
+	tv->rate_info2 = cpu_to_le32(ti->rate_code_try[1]);
+	tv->rate_info3 = cpu_to_le32(ti->rate_code_try[2]);
+
+	tv->tv_optlen0 = cpu_to_le32(FIELD_PREP(AML_WIFI_TV_OPTLEN0, tv_len) |
+				     FIELD_PREP(AML_WIFI_TV_DESC_ID, ti->sta_id));
+	tv->tv_optlen1 = cpu_to_le32(FIELD_PREP(AML_WIFI_TV_OPTLEN1, tv_len));
+
+	if (ampdu)
+		tv->tv_tsf_bar_ssn = cpu_to_le32(FIELD_PREP(AML_WIFI_TV_BAR_SSN,
+							    (ti->seq_ctrl >> 4) & 0xfff));
+
+	flag = ti->tx_flags | AML_WIFI_TX_CTRL_HOST_BUILD_FRAME;
+	if (ampdu)
+		flag |= AML_WIFI_TX_CTRL_IS_AGGR | AML_WIFI_TX_CTRL_IS_BLOCKACK;
+
+	priv->flag = cpu_to_le32(flag);
+	priv->module_id =
+		cpu_to_le32(FIELD_PREP(AML_WIFI_TXPRIV_MODULE_ID,
+				       AML_WIFI_TXC_HOST_TX_HAL_HANDLE_WITH_TXQ_MODULE_ID));
+	priv->sn = cpu_to_le32(FIELD_PREP(AML_WIFI_TXPRIV_SN,
+					  (ti->seq_ctrl >> 4) & 0xfff) |
+			       FIELD_PREP(AML_WIFI_TXPRIV_AGGR_NUM, ampdu ? ti->aggr_num : 1));
+	priv->tid_sta = cpu_to_le32(FIELD_PREP(AML_WIFI_TXPRIV_TID, ti->tid) |
+				    FIELD_PREP(AML_WIFI_TXPRIV_STA_ID, ti->sta_id));
+	priv->page_num = cpu_to_le32(FIELD_PREP(AML_WIFI_TXPRIV_TX_STATUS,
+						AML_WIFI_TX_DESCRIPTOR_STATUS_NEW) |
+				     FIELD_PREP(AML_WIFI_TXPRIV_VID, ti->vid));
+	priv->tx_current_rate = cpu_to_le32(ti->rate_code);
+	priv->tx_rate[0] = cpu_to_le32(ti->rate_code);
+	priv->tx_rate[1] = cpu_to_le32(ti->rate_code_try[0]);
+	priv->tx_rate[2] = cpu_to_le32(ti->rate_code_try[1]);
+	priv->tx_rate[3] = cpu_to_le32(ti->rate_code_try[2]);
+	priv->bc_encrypt = cpu_to_le32(FIELD_PREP(AML_WIFI_TXPRIV_IS_BC, ti->is_mcast) |
+				       FIELD_PREP(AML_WIFI_TXPRIV_ENCRYPT_TYPE,
+						  ti->encrypt_type) |
+				       FIELD_PREP(AML_WIFI_TXPRIV_AGGR_PAGE_NUM,
+						  ti->aggr_pages));
+	priv->aggr_len = cpu_to_le32(tv_len);
+	priv->tx_retry[0] = ti->try_num[0];
+	priv->tx_retry[1] = ti->try_num[1];
+	priv->tx_retry[2] = ti->try_num[2];
+	priv->tx_retry[3] = ti->try_num[3];
+
+	desc->mpdu_buf_flag = AML_WIFI_HW_FIRST_MPDUBUF_FLAG |
+			      AML_WIFI_HW_LAST_MPDUBUF_FLAG |
+			      AML_WIFI_HW_MPDU_LEN_SET(ti->mpdu_len) |
+			      AML_WIFI_HW_MPDU_DELIM_NUM_SET(ti->delimiter_num);
+	if (!ampdu) {
+		desc->mpdu_buf_flag |= AML_WIFI_HW_FIRST_AGG_FLAG |
+				       AML_WIFI_HW_LAST_AGG_FLAG;
+	} else {
+		if (ti->aggr_first)
+			desc->mpdu_buf_flag |= AML_WIFI_HW_FIRST_AGG_FLAG;
+		if (ti->aggr_last)
+			desc->mpdu_buf_flag |= AML_WIFI_HW_LAST_AGG_FLAG;
+	}
+}
+
+int aml_tx_scat_req_init(struct aml_wifi_hif *hif)
+{
+	hif->scat_req = kzalloc_obj(*hif->scat_req);
+	if (!hif->scat_req)
+		return -ENOMEM;
+
+	hif->scat_req->free = true;
+	return 0;
+}
+
+void aml_tx_scat_req_cleanup(struct aml_wifi_hif *hif)
+{
+	kfree(hif->scat_req);
+	hif->scat_req = NULL;
+}
+
+static struct aml_wifi_hif_scat_req *aml_tx_scat_req_get(struct aml_wifi_hif *hif)
+{
+	struct aml_wifi_hif_scat_req *req = hif->scat_req;
+
+	if (req->free) {
+		req->free = false;
+		return req;
+	}
+	return NULL;
+}
+
+static void aml_tx_scat_req_complete(struct aml_wifi_hif_scat_req *req)
+{
+	req->free = true;
+	req->scat_count = 0;
+}
+
+static void aml_tx_report_skb(struct aml_wifi *aml, struct sk_buff *skb,
+			      const struct aml_wifi_txc_status *st,
+			      const struct aml_wifi_tx_frame *frame,
+			      const struct aml_wifi_tx_desc *desc)
+{
+	struct ieee80211_tx_info *info = IEEE80211_SKB_CB(skb);
+	bool acked = st->tx_status == AML_WIFI_TX_DESCRIPTOR_STATUS_SUCCESS;
+
+	ieee80211_tx_info_clear_status(info);
+	info->status.rates[0].count = max_t(u8, st->tx_retry_num, 1);
+	if (acked) {
+		info->flags |= IEEE80211_TX_STAT_ACK;
+		if (st->ack_rssi) {
+			info->status.ack_signal = -(s8)st->ack_rssi;
+			info->status.flags |=
+				IEEE80211_TX_STATUS_ACK_SIGNAL_VALID;
+		}
+	}
+	if (frame->ampdu) {
+		info->flags |= IEEE80211_TX_CTL_AMPDU;
+		info->flags &= ~IEEE80211_TX_STAT_AMPDU;
+		if (desc->hw_first_agg_flag) {
+			aml->aggr_nmpdu = frame->ppdu_nmpdu;
+			aml->aggr_nmpdu_acked = 0;
+		}
+		aml->aggr_nmpdu_acked += acked ? 1 : 0;
+
+		if (desc->hw_last_agg_flag) {
+			info->flags |= IEEE80211_TX_STAT_AMPDU;
+			info->status.ampdu_len = max_t(u16, aml->aggr_nmpdu, aml->aggr_nmpdu_acked);
+			info->status.ampdu_ack_len = aml->aggr_nmpdu_acked;
+			aml->aggr_nmpdu = 0;
+		}
+	} else {
+		info->flags &= ~IEEE80211_TX_CTL_AMPDU;
+	}
+
+	ieee80211_tx_status_skb(aml->hw, skb);
+}
+
+static void aml_tx_page_put(struct aml_wifi *aml, u32 pages)
+{
+	int free;
+
+	if (!pages)
+		return;
+	free = atomic_add_return(pages, &aml->tx_page_free);
+	if (free > aml->hw_config.tx_page_num)
+		atomic_sub(free - aml->hw_config.tx_page_num,
+			   &aml->tx_page_free);
+}
+
+void aml_tx_done(struct aml_wifi *aml)
+{
+	struct aml_wifi_txc_info *txc = aml->txc;
+	struct aml_wifi_txc_status *st;
+	struct aml_wifi_tx_frame *frame;
+	u32 txc_addr = aml->hw_config.tx_complete_address;
+	u32 credits = 0;
+	bool fw_pages = aml_hif_fw_tx_page_credit(aml->hif);
+	int ret;
+
+	/* host/firmware TX completion ring layout, fw.h */
+	BUILD_BUG_ON(sizeof(struct aml_wifi_txc_status) != 12);
+	BUILD_BUG_ON(offsetof(struct aml_wifi_txc_status,
+			      txc_extend) != 8);
+	BUILD_BUG_ON(sizeof(struct aml_wifi_txc_info) != 1544);
+
+	guard(mutex)(&aml->txc_mutex);
+
+	ret = aml_hif_mem_read(aml->hif, txc, txc_addr,
+			       sizeof(struct aml_wifi_txc_info));
+	if (ret) {
+		dev_err_ratelimited(aml->hif->dev,
+				    "failed to read txc ring: %d\n", ret);
+		return;
+	}
+
+	if ((u8)(txc->tx_done_frame_counter - aml->tx_frame_done) >
+	    AML_WIFI_MAX_TXFRAME) {
+		dev_warn_ratelimited(aml->hif->dev,
+				     "txc overflow %u/%u\n",
+				     txc->tx_done_frame_counter,
+				     aml->tx_frame_done);
+		aml->tx_frame_done = txc->tx_done_frame_counter;
+	}
+
+	if (fw_pages) {
+		u8 pages = txc->tx_page_counter - aml->tx_page_done;
+
+		aml->tx_page_done = txc->tx_page_counter;
+		credits += pages;
+	}
+
+	while (txc->tx_done_frame_counter != aml->tx_frame_done) {
+		struct sk_buff *skb = NULL;
+		u8 *desc = NULL;
+		bool skip = false;
+
+		st = &txc->txc_status[aml->tx_frame_done % AML_WIFI_MAX_TXFRAME];
+		aml->tx_frame_done++;
+
+		frame = &aml->tx_frames[st->callback_id % AML_WIFI_MAX_TXFRAME];
+
+		scoped_guard(spinlock, &aml->txc_lock) {
+			if (!frame->skb ||
+			    (!frame->in_fw && !frame->busy && !frame->done_pending)) {
+				skip = true;
+			} else if (frame->busy) {
+				frame->txc = *st;
+				frame->done_pending = true;
+				frame->in_fw = false;
+				skip = true;
+			} else {
+				frame->in_fw = false;
+				skb = frame->skb;
+				frame->skb = NULL;
+				desc = frame->tx_page;
+				frame->tx_page = NULL;
+				if (!fw_pages)
+					credits += frame->page_num;
+				frame->page_num = 0;
+			}
+		}
+
+		if (skip)
+			continue;
+
+		aml_tx_report_skb(aml, skb, st, frame,
+				  (struct aml_wifi_tx_desc *)desc);
+	}
+
+	if (credits) {
+		aml_tx_page_put(aml, credits);
+		queue_work(aml->wq, &aml->tx_work);
+	}
+
+	wake_up(&aml->tx_wait);
+}
+
+static bool aml_tx_band_is_5g(struct aml_wifi *aml)
+{
+	struct ieee80211_channel *chan = aml->cur_chandef.chan ?
+					 aml->cur_chandef.chan :
+					 aml->chandef.chan;
+
+	return chan && chan->band == NL80211_BAND_5GHZ;
+}
+
+static u32 aml_tx_frame_rate(struct aml_wifi *aml,
+			     const struct ieee80211_tx_rate *rate)
+{
+	u8 bw = AML_WIFI_BW_20;
+	bool sgi;
+
+	if (rate->idx < 0 || !rate->count)
+		return 0;
+
+	if (rate->flags & IEEE80211_TX_RC_40_MHZ_WIDTH)
+		bw = AML_WIFI_BW_40;
+	else if (rate->flags & IEEE80211_TX_RC_80_MHZ_WIDTH)
+		bw = AML_WIFI_BW_80;
+	sgi = !!(rate->flags & IEEE80211_TX_RC_SHORT_GI);
+
+	if (rate->flags & IEEE80211_TX_RC_MCS)
+		return aml_tx_rate_ht(rate->idx, bw, sgi);
+
+	if (rate->flags & IEEE80211_TX_RC_VHT_MCS)
+		return aml_tx_rate_vht(rate->idx & 0xf, bw, sgi);
+
+	if (aml_tx_band_is_5g(aml))
+		return aml_tx_rate_legacy(AML_WIFI_HW_RATE_6M + min_t(u8, rate->idx, 7),
+					   false);
+
+	return aml_tx_rate_legacy(aml_tx_mac_rate_to_hw_rate(rate->idx),
+				   !!(rate->flags &
+				      IEEE80211_TX_RC_USE_SHORT_PREAMBLE));
+}
+
+static u32 aml_tx_rate_last(u32 code)
+{
+	if (FIELD_GET(AML_WIFI_RATE_FMT, code) == AML_WIFI_FORMAT_NON_HT)
+		return code;
+
+	return code & ~AML_WIFI_RATE_MCS;
+}
+
+void aml_tx_build_info(struct aml_wifi *aml, struct aml_wifi_sta *asta,
+		       struct sk_buff *skb,
+		       const struct aml_wifi_tx_info *head,
+		       struct aml_wifi_tx_info *ti)
+{
+	struct ieee80211_tx_info *info = IEEE80211_SKB_CB(skb);
+	struct ieee80211_tx_rate *rate = &info->control.rates[0];
+	struct ieee80211_hdr *hdr = (struct ieee80211_hdr *)skb->data;
+	struct aml_wifi_vif *avif;
+
+	avif = info->control.vif ?
+	       aml_wifi_vif_from_mac80211(info->control.vif) : NULL;
+
+	ti->frame_ctrl = le16_to_cpu(hdr->frame_control);
+	ti->seq_ctrl = le16_to_cpu(hdr->seq_ctrl);
+	ti->vid = avif ? avif->vid : 0;
+	ti->sta_id = (asta && asta->uploaded) ?
+		     asta->sta_id : AML_WIFI_INVALID_STA_ID;
+	ti->tid = ieee80211_is_mgmt(hdr->frame_control) ?
+		  AML_WIFI_TID_MGMT : skb->priority & 0x7;
+	ti->key_idx = info->control.hw_key ? info->control.hw_key->hw_key_idx : 0;
+	ti->encrypt_type = info->control.hw_key ?
+			   to_aml_cipher(info->control.hw_key->cipher) :
+			   AML_WIFI_NO_CIPHER;
+	ti->short_retry_limit = 7;
+	ti->long_retry_limit = 4;
+	ti->is_mcast = is_multicast_ether_addr(hdr->addr1);
+	if (ti->encrypt_type != AML_WIFI_NO_CIPHER) {
+		if (ti->is_mcast && avif)
+			ti->pn = avif->txpn++;
+		else if (!ti->is_mcast && asta)
+			ti->pn = asta->txpn++;
+	}
+	ti->no_ack = !!(info->flags & IEEE80211_TX_CTL_NO_ACK);
+	ti->ack_policy = (info->flags & IEEE80211_TX_CTL_NO_ACK) ? 1 : 0;
+	ti->mpdu_len = skb->len;
+
+	if (head) {
+		ti->rate_code = head->rate_code;
+		memcpy(ti->rate_code_try, head->rate_code_try,
+		       sizeof(ti->rate_code_try));
+	} else if (ieee80211_is_mgmt(hdr->frame_control) ||
+		   !ieee80211_is_data(hdr->frame_control)) {
+		if (aml_tx_band_is_5g(aml))
+			ti->rate_code = aml_tx_rate_legacy(AML_WIFI_HW_RATE_6M, false);
+		else
+			ti->rate_code = aml_tx_rate_legacy(AML_WIFI_HW_RATE_1M, false);
+		ti->rate_code_try[0] = ti->rate_code;
+		ti->rate_code_try[1] = ti->rate_code;
+		ti->rate_code_try[2] = ti->rate_code;
+	} else {
+		u32 chain[4];
+		int i;
+
+		chain[0] = aml_tx_frame_rate(aml, rate);
+		if (!chain[0]) {
+			chain[0] = aml_tx_rate_legacy(aml_tx_band_is_5g(aml) ?
+						      AML_WIFI_HW_RATE_6M :
+						      AML_WIFI_HW_RATE_1M,
+						      false);
+		}
+		for (i = 1; i < 4; i++) {
+			chain[i] = aml_tx_frame_rate(aml,
+						     &info->control.rates[i]);
+			if (!chain[i])
+				chain[i] = chain[i - 1];
+		}
+		chain[3] = aml_tx_rate_last(chain[2]);
+
+		ti->rate_code = chain[0];
+		ti->rate_code_try[0] = chain[1];
+		ti->rate_code_try[1] = chain[2];
+		ti->rate_code_try[2] = chain[3];
+	}
+
+	ti->try_num[0] = AML_TX_TRY_STEP0;
+	ti->try_num[1] = AML_TX_TRY_STEP1;
+	ti->try_num[2] = AML_TX_TRY_STEP2;
+	ti->try_num[3] = AML_TX_TRY_STEP3;
+}
+
+static void aml_tx_free_stale(struct aml_wifi *aml, struct sk_buff **skbs,
+			      int nstale)
+{
+	int i;
+
+	for (i = 0; i < nstale; i++) {
+		if (skbs[i])
+			ieee80211_free_txskb(aml->hw, skbs[i]);
+	}
+}
+
+int aml_tx_commit(struct aml_wifi *aml, struct aml_tx_mpdu *mpdus,
+		  int mpdu_cnt)
+{
+	struct aml_wifi_tx_frame *frame;
+	struct sk_buff *stale_skb[AML_TX_AGGR_MAX_SUB];
+	int nstale = 0;
+	u32 pages = 0, ppdu_len = 0, stale_pages = 0;
+	u32 val;
+	u8 first_id, outstanding;
+	int i;
+
+	for (i = 0; i < mpdu_cnt; i++) {
+		pages += mpdus[i].pages;
+		ppdu_len += aml_tx_mpdu_ppdu_len(&mpdus[i], i == mpdu_cnt - 1);
+	}
+
+	if (!aml->fw_dl_done ||
+	    atomic_read(&aml->tx_page_free) < pages)
+		return -EAGAIN;
+
+	scoped_guard(spinlock_irq, &aml->txc_lock) {
+		outstanding = aml->tx_frame_id - aml->tx_send_id;
+		if (outstanding + mpdu_cnt > AML_TX_SLOT_WINDOW_MAX)
+			return -EAGAIN;
+
+		first_id = aml->tx_frame_id % AML_WIFI_MAX_TXFRAME;
+		for (i = 0; i < mpdu_cnt; i++) {
+			frame = &aml->tx_frames[(first_id + i) % AML_WIFI_MAX_TXFRAME];
+
+			if (!frame->skb && !frame->in_fw)
+				continue;
+
+			if (frame->in_fw && !frame->busy &&
+			    time_after(jiffies, frame->sent_at +
+				       msecs_to_jiffies(AML_TX_SLOT_TIMEOUT_MS))) {
+				dev_dbg(aml->hif->dev,
+					"reclaim stale tx slot %u id %u (done %u send %u pages %d)\n",
+					(unsigned int)(frame - aml->tx_frames),
+					frame->id, aml->tx_frame_done,
+					aml->tx_send_id,
+					atomic_read(&aml->tx_page_free));
+				stale_skb[nstale] = frame->skb;
+				nstale++;
+				if (!aml_hif_fw_tx_page_credit(aml->hif))
+					stale_pages += frame->page_num;
+				frame->skb = NULL;
+				frame->tx_page = NULL;
+				frame->in_fw = false;
+				frame->page_num = 0;
+				continue;
+			}
+
+			goto busy;
+		}
+
+		for (i = 0; i < mpdu_cnt; i++) {
+			frame = &aml->tx_frames[(first_id + i) % AML_WIFI_MAX_TXFRAME];
+
+			if (mpdu_cnt > 1)
+				aml_tx_mpdu_encode(&mpdus[i], mpdu_cnt, pages, ppdu_len,
+						   i == 0, i == mpdu_cnt - 1);
+			else
+				aml_tx_mpdu_encode(&mpdus[i], 0, mpdus[i].pages, 0, true, true);
+
+			val = le32_to_cpu(mpdus[i].desc->tx_priv.sn);
+			val &= ~AML_WIFI_TXPRIV_HOST_CALLBACK_ID;
+			val |= FIELD_PREP(AML_WIFI_TXPRIV_HOST_CALLBACK_ID,
+					  (first_id + i) % AML_WIFI_MAX_TXFRAME);
+			mpdus[i].desc->tx_priv.sn = cpu_to_le32(val);
+			frame->skb = mpdus[i].skb;
+			frame->tx_page = (u8 *)mpdus[i].desc;
+			frame->page_num = mpdus[i].pages;
+			frame->ppdu_nmpdu = i == 0 ? mpdu_cnt : 1;
+			frame->ampdu = mpdu_cnt > 1;
+			frame->in_fw = false;
+			frame->busy = false;
+			frame->done_pending = false;
+			frame->bssid_update = false;
+			frame->id = aml->tx_frame_id + i;
+		}
+		aml->tx_frame_id += mpdu_cnt;
+	}
+
+	atomic_sub(pages, &aml->tx_page_free);
+	aml_tx_page_put(aml, stale_pages);
+
+	aml_tx_free_stale(aml, stale_skb, nstale);
+	return 0;
+
+busy:
+	aml_tx_page_put(aml, stale_pages);
+	aml_tx_free_stale(aml, stale_skb, nstale);
+	return -EBUSY;
+}
+
+int aml_tx_queue(struct aml_wifi *aml, struct sk_buff *skb,
+		 struct ieee80211_sta *sta, bool head)
+{
+	struct aml_wifi_tx_item *item;
+
+	item = kmalloc_obj(*item, GFP_ATOMIC);
+	if (!item) {
+		ieee80211_free_txskb(aml->hw, skb);
+		return -ENOMEM;
+	}
+	item->skb = skb;
+	item->sta = sta;
+
+	guard(spinlock_irqsave)(&aml->tx_queue_lock);
+	if (head)
+		list_add(&item->list, &aml->tx_queue);
+	else
+		list_add_tail(&item->list, &aml->tx_queue);
+
+	return 0;
+}
+
+static struct aml_wifi_tx_item *aml_tx_queue_dequeue(struct aml_wifi *aml)
+{
+	struct aml_wifi_tx_item *item;
+
+	guard(spinlock_irqsave)(&aml->tx_queue_lock);
+	item = list_first_entry_or_null(&aml->tx_queue,
+					struct aml_wifi_tx_item, list);
+	if (item)
+		list_del(&item->list);
+
+	return item;
+}
+
+static struct aml_wifi_tx_item *aml_tx_queue_dequeue_mgmt(struct aml_wifi *aml)
+{
+	struct aml_wifi_tx_item *item, *found = NULL;
+
+	guard(spinlock_irqsave)(&aml->tx_queue_lock);
+	list_for_each_entry(item, &aml->tx_queue, list) {
+		struct ieee80211_hdr *hdr = (struct ieee80211_hdr *)item->skb->data;
+
+		if (ieee80211_is_mgmt(hdr->frame_control)) {
+			list_del(&item->list);
+			found = item;
+			break;
+		}
+	}
+
+	return found;
+}
+
+static bool aml_tx_parked(struct aml_wifi *aml)
+{
+	bool parked;
+
+	guard(spinlock_irqsave)(&aml->tx_queue_lock);
+	parked = !list_empty(&aml->tx_queue);
+
+	return parked;
+}
+
+void aml_tx_queue_purge(struct aml_wifi *aml)
+{
+	struct aml_wifi_tx_item *item;
+
+	while (!list_empty(&aml->tx_queue)) {
+		scoped_guard(spinlock_irqsave, &aml->tx_queue_lock) {
+			if (list_empty(&aml->tx_queue))
+				break;
+			item = list_first_entry(&aml->tx_queue,	struct aml_wifi_tx_item, list);
+			list_del(&item->list);
+		}
+		ieee80211_free_txskb(aml->hw, item->skb);
+		kfree(item);
+	}
+}
+
+static bool aml_tx_parked_for_flush(struct aml_wifi *aml)
+{
+	struct aml_wifi_tx_item *item;
+	bool parked = false;
+
+	guard(spinlock_irqsave)(&aml->tx_queue_lock);
+	if (!READ_ONCE(aml->scan_gate)) {
+		parked = !list_empty(&aml->tx_queue);
+	} else {
+		list_for_each_entry(item, &aml->tx_queue, list) {
+			struct ieee80211_hdr *hdr =
+				(struct ieee80211_hdr *)item->skb->data;
+
+			if (ieee80211_is_mgmt(hdr->frame_control)) {
+				parked = true;
+				break;
+			}
+		}
+	}
+
+	return parked;
+}
+
+static bool aml_tx_idle(struct aml_wifi *aml)
+{
+	bool idle;
+	int i;
+
+	if (aml_tx_parked_for_flush(aml))
+		return false;
+
+	guard(spinlock_irqsave)(&aml->txc_lock);
+	idle = READ_ONCE(aml->tx_frame_id) == READ_ONCE(aml->tx_send_id) &&
+	       READ_ONCE(aml->tx_send_id) == READ_ONCE(aml->tx_frame_done);
+	for (i = 0; idle && i < AML_WIFI_MAX_TXFRAME; i++) {
+		if (aml->tx_frames[i].busy || aml->tx_frames[i].in_fw ||
+		    aml->tx_frames[i].done_pending)
+			idle = false;
+	}
+
+	return idle;
+}
+
+void aml_tx_flush(struct aml_wifi *aml, bool drop)
+{
+	long left;
+
+	if (!aml->fw_dl_done || !aml->wq)
+		return;
+
+	if (drop)
+		aml_tx_queue_purge(aml);
+
+	queue_work(aml->wq, &aml->tx_work);
+
+	left = wait_event_timeout(aml->tx_wait, aml_tx_idle(aml),
+				  msecs_to_jiffies(AML_TX_FLUSH_TIMEOUT_MS));
+	if (left)
+		return;
+
+	aml_tx_done(aml);
+	if (!aml_tx_idle(aml))
+		dev_warn_ratelimited(aml->hif->dev,
+				     "tx flush timeout id %u send %u done %u parked %d\n",
+				     READ_ONCE(aml->tx_frame_id),
+				     READ_ONCE(aml->tx_send_id),
+				     READ_ONCE(aml->tx_frame_done),
+				     aml_tx_parked_for_flush(aml));
+}
+
+static int aml_tx_frame(struct aml_wifi *aml, struct sk_buff *skb,
+			struct ieee80211_sta *sta)
+{
+	struct ieee80211_tx_info *info = IEEE80211_SKB_CB(skb);
+	struct aml_wifi_vif *avif;
+	struct aml_wifi_sta *asta;
+	struct ieee80211_hdr *hdr;
+	struct aml_tx_mpdu mpdu;
+	u8 update_bssid[ETH_ALEN];
+	u8 frame_id;
+	bool bssid_update = false;
+	int ret;
+
+	avif = info->control.vif ?
+	       aml_wifi_vif_from_mac80211(info->control.vif) : NULL;
+	asta = sta ? aml_wifi_sta_from_mac80211(sta) : NULL;
+
+	hdr = (struct ieee80211_hdr *)skb->data;
+	if (avif && ieee80211_is_mgmt(hdr->frame_control) &&
+	    avif->vif->type == NL80211_IFTYPE_STATION &&
+	    is_unicast_ether_addr(hdr->addr1) &&
+	    !ether_addr_equal(avif->bssid, hdr->addr1)) {
+		memcpy(update_bssid, hdr->addr1, ETH_ALEN);
+		bssid_update = true;
+	}
+
+	ret = aml_tx_mpdu_build(aml, skb, asta, NULL, &mpdu);
+	if (ret) {
+		ieee80211_free_txskb(aml->hw, skb);
+		return 0;
+	}
+
+	frame_id = aml->tx_frame_id % AML_WIFI_MAX_TXFRAME;
+	ret = aml_tx_commit(aml, &mpdu, 1);
+	if (ret) {
+		if (ret == -EBUSY)
+			aml->tx_busy_seen = true;
+		aml_tx_queue(aml, skb, sta, true);
+		return -EAGAIN;
+	}
+
+	if (bssid_update) {
+		struct aml_wifi_tx_frame *frame = &aml->tx_frames[frame_id];
+
+		memcpy(avif->bssid, update_bssid, ETH_ALEN);
+		memcpy(frame->bssid, update_bssid, ETH_ALEN);
+		frame->bssid_vid = avif->vid;
+		frame->bssid_update = true;
+	}
+
+	return 0;
+}
+
+static void aml_tx_send_pending(struct aml_wifi *aml)
+{
+	struct aml_wifi_hif *hif = aml->hif;
+	struct aml_wifi_hif_scat_req *req;
+	struct aml_wifi_hif_scat_item *item;
+	struct aml_wifi_tx_frame *frame;
+	struct aml_wifi_tx_desc *desc;
+	struct sk_buff *skb;
+	u8 ids[AML_HIF_SCAT_ITEMS_MAX];
+	u32 pages;
+	int i, scat_cnt, ret;
+	u8 ppdu_left = 0;
+
+	if (!aml->fw_dl_done)
+		return;
+
+	while (aml->tx_send_id != aml->tx_frame_id) {
+		req = aml_tx_scat_req_get(hif);
+		if (!req) {
+			queue_work(aml->wq, &aml->tx_work);
+			return;
+		}
+
+		req->scat_count = 0;
+
+		pages = 0;
+		scat_cnt = 0;
+		ppdu_left = 0;
+		while (aml->tx_send_id != aml->tx_frame_id) {
+			frame = &aml->tx_frames
+				[aml->tx_send_id % AML_WIFI_MAX_TXFRAME];
+
+			if (!frame->skb || frame->in_fw) {
+				aml->tx_send_id++;
+				continue;
+			}
+
+			if (scat_cnt && !ppdu_left)
+				break;
+
+			if (scat_cnt && (scat_cnt >= AML_HIF_SCAT_ITEMS_MAX ||
+					 pages + frame->page_num >
+					 AML_TX_AGGR_MAX_PAGES))
+				break;
+
+			if (frame->bssid_update) {
+				aml_cmd_set_bssid(aml, frame->bssid_vid,
+						  frame->bssid);
+				frame->bssid_update = false;
+			}
+
+			skb = frame->skb;
+			desc = (struct aml_wifi_tx_desc *)frame->tx_page;
+			item = &req->scat_list[scat_cnt];
+			item->packet = desc;
+			item->page_num = frame->page_num;
+			item->len = aml_hif_scat_len(hif, skb->len);
+			pages += frame->page_num;
+			if (!scat_cnt)
+				ppdu_left = frame->ppdu_nmpdu ?
+					    frame->ppdu_nmpdu : 1;
+			ppdu_left--;
+			ids[scat_cnt++] = aml->tx_send_id % AML_WIFI_MAX_TXFRAME;
+			aml->tx_send_id++;
+		}
+
+		if (!scat_cnt)
+			break;
+
+		req->scat_count = scat_cnt;
+
+		scoped_guard(spinlock_irq, &aml->txc_lock) {
+			for (i = 0; i < scat_cnt; i++) {
+				frame = &aml->tx_frames[ids[i]];
+				frame->busy = true;
+				frame->in_fw = true;
+				frame->done_pending = false;
+				frame->sent_at = jiffies;
+			}
+		}
+
+		ret = aml_hif_send_frame(hif, req);
+		aml_tx_scat_req_complete(req);
+
+		for (i = 0; i < scat_cnt; i++) {
+			struct aml_wifi_txc_status txc;
+			bool failed = false, completed = false;
+			u32 page_num;
+
+			frame = &aml->tx_frames[ids[i]];
+
+			scoped_guard(spinlock_irq, &aml->txc_lock) {
+				frame->busy = false;
+				page_num = frame->page_num;
+				if (ret) {
+					failed = true;
+				} else if (frame->done_pending) {
+					txc = frame->txc;
+					frame->done_pending = false;
+					completed = true;
+				}
+				if (failed || completed) {
+					frame->in_fw = false;
+					skb = frame->skb;
+					frame->skb = NULL;
+					desc = (struct aml_wifi_tx_desc *)frame->tx_page;
+					frame->tx_page = NULL;
+					frame->page_num = 0;
+				}
+			}
+
+			if (failed ||
+			    (completed && !aml_hif_fw_tx_page_credit(aml->hif)))
+				aml_tx_page_put(aml, page_num);
+			if (failed)
+				ieee80211_free_txskb(aml->hw, skb);
+			else if (completed)
+				aml_tx_report_skb(aml, skb, &txc, frame, desc);
+		}
+	}
+}
+
+static int aml_tx_txq_push(struct aml_wifi *aml, struct ieee80211_txq *txq,
+			   bool *blocked)
+{
+	struct aml_wifi_sta *asta = txq->sta ?
+				   aml_wifi_sta_from_mac80211(txq->sta) : NULL;
+	struct sk_buff *skb, *carry;
+	int sent = 0, ret;
+
+	rcu_read_lock();
+	skb = ieee80211_tx_dequeue_ni(aml->hw, txq);
+	while (skb) {
+		if (!aml_tx_is_agg(asta, skb)) {
+			ret = aml_tx_frame(aml, skb, txq->sta);
+			if (ret == -EAGAIN) {
+				*blocked = true;
+				break;
+			}
+			sent++;
+			skb = ieee80211_tx_dequeue_ni(aml->hw, txq);
+			continue;
+		}
+
+		ret = aml_tx_ampdu(aml, txq, skb, &carry, blocked);
+		if (ret < 0)
+			break;
+		sent += ret;
+		skb = carry;
+	}
+	rcu_read_unlock();
+
+	return sent;
+}
+
+static void aml_tx_txq_schedule(struct aml_wifi *aml, u8 ac)
+{
+	struct ieee80211_hw *hw = aml->hw;
+	struct ieee80211_txq *txq;
+	bool blocked = false;
+	int sent;
+
+	do {
+		sent = 0;
+
+		ieee80211_txq_schedule_start(hw, ac);
+		while ((txq = ieee80211_next_txq(hw, ac))) {
+			blocked = false;
+			sent += aml_tx_txq_push(aml, txq, &blocked);
+			ieee80211_return_txq(hw, txq, blocked);
+		}
+		ieee80211_txq_schedule_end(hw, ac);
+	} while (sent && !blocked);
+}
+
+void aml_tx_work(struct work_struct *work)
+{
+	struct aml_wifi *aml = container_of(work, struct aml_wifi, tx_work);
+	struct aml_wifi_tx_item *item;
+	int ret;
+	u8 ac;
+
+	if (!aml->fw_dl_done)
+		return;
+
+	if (aml->scan_gate) {
+		while ((item = aml_tx_queue_dequeue_mgmt(aml))) {
+			rcu_read_lock();
+			ret = aml_tx_frame(aml, item->skb, item->sta);
+			rcu_read_unlock();
+			kfree(item);
+			if (ret == -EAGAIN)
+				break;
+		}
+		aml_tx_send_pending(aml);
+		wake_up(&aml->tx_wait);
+		return;
+	}
+
+	aml_tx_send_pending(aml);
+
+	while ((item = aml_tx_queue_dequeue(aml))) {
+		rcu_read_lock();
+		ret = aml_tx_frame(aml, item->skb, item->sta);
+		rcu_read_unlock();
+		kfree(item);
+		if (ret == -EAGAIN)
+			goto out;
+	}
+
+	for (ac = 0; ac < IEEE80211_NUM_ACS; ac++) {
+		aml_tx_txq_schedule(aml, ac);
+		if (aml_tx_parked(aml))
+			break;
+	}
+
+out:
+	aml_tx_send_pending(aml);
+
+	if (aml->tx_busy_seen) {
+		u8 done = aml->tx_frame_done;
+
+		aml->tx_busy_seen = false;
+		aml_tx_done(aml);
+		if (aml->tx_frame_done != done) {
+			if (aml_tx_parked(aml))
+				queue_work(aml->wq, &aml->tx_work);
+		} else if (aml_tx_parked(aml)) {
+			queue_delayed_work(aml->wq, &aml->tx_retry_work,
+					   msecs_to_jiffies(AML_TX_SLOT_POLL_MS));
+		}
+	}
+
+	wake_up(&aml->tx_wait);
+}
+
+void aml_tx_retry_work(struct work_struct *work)
+{
+	struct aml_wifi *aml = container_of(work, struct aml_wifi,
+					      tx_retry_work.work);
+
+	queue_work(aml->wq, &aml->tx_work);
+}
+
+void aml_tx_free(struct aml_wifi *aml)
+{
+	int i;
+
+	for (i = 0; i < AML_WIFI_MAX_TXFRAME; i++) {
+		if (aml->tx_frames[i].skb)
+			ieee80211_free_txskb(aml->hw, aml->tx_frames[i].skb);
+		aml->tx_frames[i].skb = NULL;
+		aml->tx_frames[i].tx_page = NULL;
+		aml->tx_frames[i].ppdu_nmpdu = 0;
+		aml->tx_frames[i].ampdu = false;
+		aml->tx_frames[i].in_fw = false;
+		aml->tx_frames[i].busy = false;
+		aml->tx_frames[i].done_pending = false;
+	}
+}
diff --git a/drivers/net/wireless/amlogic/w165x1/tx.h b/drivers/net/wireless/amlogic/w165x1/tx.h
new file mode 100644
index 000000000000..d33aadbdd23b
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/tx.h
@@ -0,0 +1,117 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR MIT) */
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * tx.h - TX descriptor and data path interfaces.
+ */
+#ifndef _AML_WIFI_TX_H_
+#define _AML_WIFI_TX_H_
+
+#include <linux/skbuff.h>
+#include <linux/workqueue.h>
+
+#include "fw.h"
+
+struct aml_wifi_hif;
+struct aml_wifi_hif_scat_req;
+struct aml_wifi;
+struct aml_wifi_sta;
+struct aml_tx_mpdu;
+struct ieee80211_sta;
+
+/**
+ * struct aml_wifi_tx_info - TX metadata for one MPDU
+ * @frame_ctrl: 802.11 frame control field
+ * @seq_ctrl: 802.11 sequence control field
+ * @vid: firmware virtual interface id
+ * @sta_id: firmware station id
+ * @tid: traffic id
+ * @key_idx: key slot index
+ * @encrypt_type: cipher type (AML_WIFI_* encrypt ids, fw.h)
+ * @short_retry_limit: tx_vector.tv_short_retry_limit
+ * @long_retry_limit: tx_vector.tv_long_retry_limit
+ * @ack_policy: ack policy (AML_WIFI_ACK_POLICY_*)
+ * @rate_code: primary rate code
+ * @rate_code_try: fallback rate codes
+ * @try_num: retry counts per rate
+ * @tx_flags: TX_CTRL_* flags, fw.h
+ * @mpdu_len: MPDU length in bytes
+ * @pn: current TX packet number (tx_option.pn)
+ * @is_beacon: frame is a beacon
+ * @is_mcast: frame is broadcast/multicast
+ * @no_ack: no ACK expected for this frame
+ * @hw_cksum: hardware checksum enabled
+ * @aggr_num: MPDUs in the A-MPDU (tx_priv.aggr_num)
+ * @aggr_pages: total pages of the A-MPDU
+ * @delimiter_num: extra 4 byte MPDUs delimiters after it
+ * @aggr_first: first MPDU of the A-MPDU
+ * @aggr_last: last MPDU of the A-MPDU
+ * @ppdu_len: air length of the whole A-MPDU
+ */
+struct aml_wifi_tx_info {
+	u16 frame_ctrl;
+	u16 seq_ctrl;
+	u8 vid;
+	u8 sta_id;
+	u8 tid;
+	u8 key_idx;
+	u8 encrypt_type;
+	u8 short_retry_limit;
+	u8 long_retry_limit;
+	u8 ack_policy;
+	u32 rate_code;
+	u32 rate_code_try[3];
+	u8 try_num[4];
+	u32 tx_flags;
+	u16 mpdu_len;
+	u64 pn;
+	bool is_beacon;
+	bool is_mcast;
+	bool no_ack;
+	bool hw_cksum;
+	u8 aggr_num;
+	u8 aggr_pages;
+	u8 delimiter_num;
+	bool aggr_first;
+	bool aggr_last;
+	u32 ppdu_len;
+};
+
+u32 aml_tx_rate_he(u8 mcs, u8 bw, u8 gi);
+
+u16 aml_tx_sec_exp_len(u8 encrypt_type);
+
+u32 aml_tx_ampdu_max_len(u32 rate_code);
+
+void aml_tx_txdesc_fill(struct aml_wifi_tx_desc *desc,
+			const struct aml_wifi_tx_info *ti);
+
+int aml_tx_scat_req_init(struct aml_wifi_hif *hif);
+void aml_tx_scat_req_cleanup(struct aml_wifi_hif *hif);
+
+void aml_tx_build_info(struct aml_wifi *aml, struct aml_wifi_sta *asta,
+		       struct sk_buff *skb,
+		       const struct aml_wifi_tx_info *head,
+		       struct aml_wifi_tx_info *ti);
+int aml_tx_mpdu_build(struct aml_wifi *aml, struct sk_buff *skb,
+		      struct aml_wifi_sta *asta,
+		      const struct aml_wifi_tx_info *head,
+		      struct aml_tx_mpdu *mpdu);
+void aml_tx_mpdu_encode(struct aml_tx_mpdu *mpdu, u8 aggr_num,
+			u32 aggr_pages, u32 ppdu_len,
+			bool first, bool last);
+u32 aml_tx_mpdu_ppdu_len(const struct aml_tx_mpdu *mpdu, bool last);
+
+int aml_tx_commit(struct aml_wifi *aml, struct aml_tx_mpdu *mpdus,
+		  int mpdu_cnt);
+
+void aml_tx_done(struct aml_wifi *aml);
+void aml_tx_work(struct work_struct *work);
+void aml_tx_retry_work(struct work_struct *work);
+void aml_tx_free(struct aml_wifi *aml);
+int aml_tx_queue(struct aml_wifi *aml, struct sk_buff *skb,
+		 struct ieee80211_sta *sta, bool head);
+void aml_tx_queue_purge(struct aml_wifi *aml);
+void aml_tx_flush(struct aml_wifi *aml, bool drop);
+
+#endif /* _AML_WIFI_TX_H_ */
diff --git a/drivers/net/wireless/amlogic/w165x1/tx_mpdu.c b/drivers/net/wireless/amlogic/w165x1/tx_mpdu.c
new file mode 100644
index 000000000000..4262239419a5
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/tx_mpdu.c
@@ -0,0 +1,233 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * tx_mpdu.c - MPDU page image and A-MPDU assembly for the firmware TX
+ * page ring.
+ */
+#include <linux/etherdevice.h>
+#include <linux/kernel.h>
+#include <net/mac80211.h>
+
+#include "aml.h"
+#include "hif.h"
+#include "mac.h"
+#include "tx.h"
+
+#define AML_PADBYTES(_len)	((4 - ((_len) % 4)) % 4)
+#define AML_AGGR_MINPLEN	256
+
+static u8 aml_tx_delimiter_num(u32 air_len)
+{
+	if (air_len + AML_WIFI_MPDU_DELIM_LEN >= AML_AGGR_MINPLEN)
+		return 0;
+
+	return (AML_AGGR_MINPLEN - air_len - AML_WIFI_MPDU_DELIM_LEN) / 4;
+}
+
+int aml_tx_mpdu_build(struct aml_wifi *aml, struct sk_buff *skb,
+		      struct aml_wifi_sta *asta,
+		      const struct aml_wifi_tx_info *head,
+		      struct aml_tx_mpdu *mpdu)
+{
+	u32 mpdu_len = skb->len;
+	u32 pages, image_len, tail_pad, need_head, need_tail, align_shift;
+	struct aml_wifi_tx_desc *desc;
+
+	/* host/firmware TX descriptor layout, fw.h */
+	BUILD_BUG_ON(sizeof(struct aml_wifi_tx_vector_back_info) != 20);
+	BUILD_BUG_ON(sizeof(struct aml_wifi_tx_vector_bits) != 72);
+	BUILD_BUG_ON(offsetof(struct aml_wifi_tx_vector_bits,
+			      hw_back_info) != 52);
+	BUILD_BUG_ON(sizeof(struct aml_wifi_fw_txpriv) != 100);
+	BUILD_BUG_ON(sizeof(struct aml_wifi_tx_option) != 8);
+	BUILD_BUG_ON(sizeof(struct aml_wifi_tx_buffer_info) != 12);
+	BUILD_BUG_ON(sizeof(struct aml_wifi_tx_desc) != 184);
+	BUILD_BUG_ON(offsetof(struct aml_wifi_tx_desc_page, txdata) != 192);
+
+	memset(mpdu, 0, sizeof(*mpdu));
+
+	if (unlikely(skb_shared(skb)))
+		return -ENOMEM;
+
+	pages = aml_hif_mpdu_pages(aml->hif, mpdu_len);
+	image_len = aml_hif_scat_len(aml->hif, mpdu_len);
+	tail_pad = image_len - AML_WIFI_HI_TXDESC_DATAOFFSET - mpdu_len;
+	need_head = skb_headroom(skb) < AML_WIFI_HI_TXDESC_DATAOFFSET ?
+		    AML_WIFI_HI_TXDESC_DATAOFFSET - skb_headroom(skb) : 0;
+	align_shift = (8 - (((uintptr_t)skb->data + need_head) & 7)) & 7;
+	need_head += align_shift;
+	need_tail = skb_tailroom(skb) < tail_pad ?
+		    tail_pad - skb_tailroom(skb) : 0;
+
+	if (need_head || need_tail || skb_cloned(skb)) {
+		if (pskb_expand_head(skb, need_head, need_tail, GFP_ATOMIC))
+			return -ENOMEM;
+	}
+
+	desc = (struct aml_wifi_tx_desc *)
+	       (skb->data - AML_WIFI_HI_TXDESC_DATAOFFSET);
+	if (tail_pad)
+		memset(skb->data + mpdu_len, 0, tail_pad);
+
+	aml_tx_build_info(aml, asta, skb, head, &mpdu->ti);
+	mpdu->skb = skb;
+	mpdu->desc = desc;
+	mpdu->pages = pages;
+	mpdu->air_len = mpdu_len + aml_tx_sec_exp_len(mpdu->ti.encrypt_type) +
+			FCS_LEN;
+	mpdu->delimiter = aml_tx_delimiter_num(mpdu->air_len);
+	return 0;
+}
+
+void aml_tx_mpdu_encode(struct aml_tx_mpdu *mpdu, u8 aggr_num,
+			u32 aggr_pages, u32 ppdu_len,
+			bool first, bool last)
+{
+	u32 val;
+
+	mpdu->ti.aggr_num = aggr_num;
+	mpdu->ti.aggr_pages = aggr_pages;
+	mpdu->ti.ppdu_len = ppdu_len;
+	mpdu->ti.aggr_first = first;
+	mpdu->ti.aggr_last = last;
+	mpdu->ti.delimiter_num = aggr_num ? mpdu->delimiter : 0;
+
+	aml_tx_txdesc_fill(mpdu->desc, &mpdu->ti);
+
+	val = le32_to_cpu(mpdu->desc->tx_priv.page_num);
+	val &= ~AML_WIFI_TXPRIV_PAGE_NUM;
+	val |= FIELD_PREP(AML_WIFI_TXPRIV_PAGE_NUM, mpdu->pages);
+	mpdu->desc->tx_priv.page_num = cpu_to_le32(val);
+	val = le32_to_cpu(mpdu->desc->tx_priv.band);
+	val &= ~AML_WIFI_TXPRIV_BAND;
+	mpdu->desc->tx_priv.band = cpu_to_le32(val);
+}
+
+u32 aml_tx_mpdu_ppdu_len(const struct aml_tx_mpdu *mpdu, bool last)
+{
+	u32 len = mpdu->air_len + AML_WIFI_MPDU_DELIM_LEN;
+
+	if (!last)
+		len += AML_PADBYTES(mpdu->air_len) +
+		       mpdu->delimiter * AML_WIFI_MPDU_DELIM_LEN;
+
+	return len;
+}
+
+static u8 aml_tx_tid(struct sk_buff *skb)
+{
+	return skb->priority & 0xf;
+}
+
+bool aml_tx_is_agg(struct aml_wifi_sta *asta, struct sk_buff *skb)
+{
+	struct ieee80211_tx_info *info = IEEE80211_SKB_CB(skb);
+	struct ieee80211_hdr *hdr = (struct ieee80211_hdr *)skb->data;
+
+	if (!asta)
+		return false;
+	if (!asta->uploaded)
+		return false;
+	if (!(info->flags & IEEE80211_TX_CTL_AMPDU))
+		return false;
+	if (!ieee80211_is_data_qos(hdr->frame_control))
+		return false;
+	if (is_multicast_ether_addr(hdr->addr1))
+		return false;
+	if (info->flags & IEEE80211_TX_CTL_NO_ACK)
+		return false;
+	if (!(info->control.rates[0].flags &
+	      (IEEE80211_TX_RC_MCS | IEEE80211_TX_RC_VHT_MCS)))
+		return false;
+
+	if (!asta->tx_ba[aml_tx_tid(skb)].active)
+		return false;
+
+	return true;
+}
+
+int aml_tx_ampdu(struct aml_wifi *aml, struct ieee80211_txq *txq,
+		 struct sk_buff *skb, struct sk_buff **carry,
+		 bool *blocked)
+{
+	struct aml_wifi_sta *asta = aml_wifi_sta_from_mac80211(txq->sta);
+	struct aml_tx_mpdu *mpdus;
+	u32 pages = 0, pages_limit = 0, ppdu_len = 0, limit = 0;
+	int i, mpdu_cnt = 0, ret;
+
+	*carry = NULL;
+
+	if (aml->scan_gate) {
+		aml_tx_queue(aml, skb, txq->sta, true);
+		*blocked = true;
+		return -EAGAIN;
+	}
+
+	mpdus = aml->tx_mpdus;
+
+	while (skb) {
+		struct aml_tx_mpdu *mpdu = &mpdus[mpdu_cnt];
+		u32 add;
+
+		if (mpdu_cnt && !aml_tx_is_agg(asta, skb)) {
+			*carry = skb;
+			break;
+		}
+
+		ret = aml_tx_mpdu_build(aml, skb, asta,
+					mpdu_cnt ? &mpdus[0].ti : NULL, mpdu);
+		if (ret) {
+			ieee80211_free_txskb(aml->hw, skb);
+			skb = NULL;
+			break;
+		}
+
+		if (!mpdu_cnt) {
+			limit = aml_tx_ampdu_max_len(mpdu->ti.rate_code);
+			if (!limit) {
+				mpdu_cnt = 1;
+				break;
+			}
+		}
+
+		add = aml_tx_mpdu_ppdu_len(mpdu, false);
+		pages_limit = min_t(u32, AML_TX_AGGR_MAX_PAGES,
+				    atomic_read(&aml->tx_page_free));
+		if (mpdu_cnt && (pages + mpdu->pages > pages_limit ||
+				 ppdu_len + add > limit ||
+				 ppdu_len + add > AML_TX_AGGR_MAX_LEN)) {
+			*carry = skb;
+			break;
+		}
+
+		pages += mpdu->pages;
+		ppdu_len += add;
+		mpdu_cnt++;
+		skb = NULL;
+
+		if (mpdu_cnt >= AML_TX_AGGR_MAX_SUB)
+			break;
+
+		skb = ieee80211_tx_dequeue_ni(aml->hw, txq);
+	}
+
+	if (!mpdu_cnt)
+		return 0;
+
+	ret = aml_tx_commit(aml, mpdus, mpdu_cnt);
+	if (ret) {
+		if (ret == -EBUSY)
+			aml->tx_busy_seen = true;
+		for (i = mpdu_cnt - 1; i >= 0; i--)
+			aml_tx_queue(aml, mpdus[i].skb, txq->sta, true);
+		if (*carry) {
+			aml_tx_queue(aml, *carry, txq->sta, false);
+			*carry = NULL;
+		}
+		*blocked = true;
+		return -EAGAIN;
+	}
+
+	return mpdu_cnt;
+}
diff --git a/drivers/net/wireless/amlogic/w165x1/usb.c b/drivers/net/wireless/amlogic/w165x1/usb.c
new file mode 100644
index 000000000000..2ef8145a267f
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/usb.c
@@ -0,0 +1,970 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR MIT)
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * usb.c - USB HIF driver for the W165U1 WiFi chip.
+ */
+#include <linux/atomic.h>
+#include <linux/completion.h>
+#include <linux/kernel.h>
+#include <linux/module.h>
+#include <linux/scatterlist.h>
+#include <linux/skbuff.h>
+#include <linux/slab.h>
+#include <linux/spinlock.h>
+#include <linux/usb.h>
+
+#include "aml.h"
+#include "hif.h"
+#include "usb.h"
+
+#define AML_HOST_FW_IRQ_CFG			0xf7f8505c
+#define AML_HOST_FW_IRQ_CFG_SW_RPTR		BIT(31)
+#define AML_W165U1_FW_NAME			"w165u1_wifi"
+
+/**
+ * struct aml_wifi_usb - USB bus private data
+ * @udev:	usb device
+ * @intf:	claiming interface
+ * @cbw:	DMA capable command stage buffer (512B)
+ * @stage:	DMA capable data stage buffer; all sram transfers bounce
+ *		through it so stack/cmd buffers never reach the DMA
+ * @cbw_lock:	serialises CBW command/data stages
+ * @tag:	incremented per transfer, identifies stale completions
+ * @irq_urb:	EP5 IN interrupt URB, one report per completion
+ * @irq_buf:	completed interrupt payload (status, rx upld cnt, feed cnt)
+ * @irq_interval: EP5 IN bInterval from the endpoint descriptor
+ * @irq_enabled: true while the bus endpoint URBs are armed
+ * @irq_lock:	protects the irq report state
+ * @irq_status:	accumulated interrupt status reported by the firmware
+ * @irq_rx_upld_cnt: latest rx upload counter (new USB DP word1)
+ * @irq_feed_cnt: latest firmware feed counter for diagnostics
+ * @irq_valid:	set by the URB completion, consumed by the core
+ * @irq_reported: first report has been logged
+ * @pad_buf:	zeroed page tail used to fill short TX pages
+ * @rx_urbs:	EP2 IN RX URB/buffer pool
+ * @txc_urb:	EP6 IN URB for one TX completion ring read
+ * @txc_buf:	DMA buffer for the EP6 IN transfer
+ * @txc_cache:	last completed TX completion ring
+ * @txc_lock:	protects @txc_pending and @txc_cache
+ * @txc_done:	wakes a reader waiting for the EP6 IN completion
+ * @txc_pending: EP6 IN transfer has been submitted
+ * @txc_valid:	@txc_cache holds a completed ring
+ * @bufferinfo: page header scratch for one data stage batch
+ */
+struct aml_wifi_usb {
+	struct usb_device *udev;
+	struct usb_interface *intf;
+	struct aml_wifi_usb_cbw *cbw;
+	u8 *stage;
+	u8 *pad_buf;
+	struct mutex cbw_lock;		/* serialises CBW command/data stages */
+	atomic_t tag;
+	struct aml_wifi_tx_buffer_info bufferinfo[AML_SG_SIZE_MAX];
+
+	struct urb *irq_urb;
+	u8 *irq_buf;
+	u8 irq_interval;
+	bool irq_enabled;
+	spinlock_t irq_lock;		/* protects the irq report state */
+	u32 irq_status;
+	u32 irq_rx_upld_cnt;
+	u32 irq_feed_cnt;
+	bool irq_valid;
+	bool irq_reported;
+
+	struct {
+		struct urb *urb;
+		u8 *buf;
+	} rx_urbs[AML_USB_RX_URB_NUM];
+
+	struct urb *txc_urb;
+	u8 *txc_buf;
+	struct aml_wifi_txc_info txc_cache;
+	spinlock_t txc_lock;		/* protects @txc_pending/@txc_cache */
+	struct completion txc_done;
+	bool txc_pending;
+	bool txc_valid;
+};
+
+static int aml_usb_probe(struct usb_interface *intf,
+			 const struct usb_device_id *id);
+static void aml_usb_disconnect(struct usb_interface *intf);
+static void aml_usb_irq_complete(struct urb *urb);
+
+static inline struct aml_wifi_usb *to_usb_hif(struct aml_wifi_hif *hif)
+{
+	return hif->bus_priv;
+}
+
+static void aml_usb_build_cbw(struct aml_wifi_usb_cbw *cbw, u8 dir, u32 len,
+			      u8 cdb1, u32 cdb2, u32 cdb3, u32 cdb4, u32 tag)
+{
+	memset(cbw, 0, sizeof(*cbw));
+	cbw->sig = cpu_to_le32(AML_SIG_CBW);
+	cbw->tag = cpu_to_le32(tag);
+	cbw->data_len = cpu_to_le32(len);
+	cbw->flag = dir;
+	cbw->len = 16;
+	cbw->lun = 0;
+
+	cbw->cdb[0] = cdb1;
+	cbw->cdb[1] = cpu_to_le32(cdb2);	/* read or write addr */
+	cbw->cdb[2] = cpu_to_le32(cdb3);
+	cbw->cdb[3] = cpu_to_le32(cdb4);	/* read or write data length */
+}
+
+static int aml_usb_cbw_rw(struct aml_wifi_hif *hif, u8 dir, void *data, u32 len,
+			  u8 cdb1, u32 cdb2, u32 cdb3, u32 cdb4)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	unsigned int pipe_out = usb_sndbulkpipe(usb->udev, AML_USB_CBW_EP);
+	unsigned int pipe_in = usb_rcvbulkpipe(usb->udev, AML_USB_CBW_EP);
+	int actual = 0, ret;
+
+	guard(mutex)(&usb->cbw_lock);
+
+	aml_usb_build_cbw(usb->cbw, dir, len, cdb1, cdb2, cdb3, cdb4,
+			  atomic_inc_return(&usb->tag));
+
+	ret = usb_bulk_msg(usb->udev, pipe_out, usb->cbw, AML_USB_CBW_SIZE,
+			   &actual, AML_USB_CTRL_TIMEOUT);
+	if (ret)
+		goto out;
+
+	while (len && data) {
+		u32 chunk = min_t(u32, len, AML_USB_STAGE_SIZE);
+
+		if (dir == AML_XFER_TO_HOST) {
+			ret = usb_bulk_msg(usb->udev, pipe_in, usb->stage,
+					   chunk, &actual,
+					   AML_USB_CTRL_TIMEOUT);
+			if (!ret && actual)
+				memcpy(data, usb->stage, actual);
+			if (actual < chunk)
+				break;	/* device ended the transfer early */
+		} else {
+			memcpy(usb->stage, data, chunk);
+			ret = usb_bulk_msg(usb->udev, pipe_out, usb->stage,
+					   chunk, &actual,
+					   AML_USB_CTRL_TIMEOUT);
+		}
+		if (ret)
+			break;
+		data += actual;
+		len -= actual;
+	}
+out:
+	return ret;
+}
+
+static int aml_usb_reg_read_checked(struct aml_wifi_hif *hif, u32 addr,
+				    u32 *val)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	int ret;
+
+	guard(mutex)(&usb->cbw_lock);
+	aml_usb_build_cbw(usb->cbw, AML_XFER_TO_HOST, 4, AML_CMD_READ_REG,
+			  addr, 0, 4, atomic_inc_return(&usb->tag));
+
+	ret = usb_bulk_msg(usb->udev,
+			   usb_sndbulkpipe(usb->udev, AML_USB_CBW_EP),
+			   usb->cbw, AML_USB_CBW_SIZE, NULL,
+			   AML_USB_CTRL_TIMEOUT);
+	if (!ret)
+		ret = usb_bulk_msg(usb->udev,
+				   usb_rcvbulkpipe(usb->udev, AML_USB_CBW_EP),
+				   usb->cbw->buf, 4, NULL,
+				   AML_USB_CTRL_TIMEOUT);
+	if (ret) {
+		dev_err_ratelimited(hif->dev, "failed to read reg 0x%08x: %d\n",
+				    addr, ret);
+		return ret;
+	}
+	memcpy(val, usb->cbw->buf, 4);
+	return 0;
+}
+
+static u32 aml_usb_reg_read(struct aml_wifi_hif *hif, u32 addr)
+{
+	u32 val = 0;
+
+	aml_usb_reg_read_checked(hif, addr, &val);
+	return val;
+}
+
+static int aml_usb_reg_write_checked(struct aml_wifi_hif *hif, u32 addr,
+				     u32 val)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	int ret;
+
+	guard(mutex)(&usb->cbw_lock);
+	aml_usb_build_cbw(usb->cbw, AML_XFER_TO_DEVICE, 0, AML_CMD_WRITE_REG,
+			  addr, val, 4, atomic_inc_return(&usb->tag));
+
+	ret = usb_bulk_msg(usb->udev,
+			   usb_sndbulkpipe(usb->udev, AML_USB_CBW_EP),
+			   usb->cbw, AML_USB_CBW_SIZE, NULL,
+			   AML_USB_CTRL_TIMEOUT);
+
+	if (ret) {
+		dev_err_ratelimited(hif->dev, "failed to write reg 0x%08x: %d\n",
+				    addr, ret);
+		return ret;
+	}
+	return 0;
+}
+
+static void aml_usb_reg_write(struct aml_wifi_hif *hif, u32 addr, u32 val)
+{
+	aml_usb_reg_write_checked(hif, addr, val);
+}
+
+static int aml_usb_txc_read(struct aml_wifi_hif *hif, void *buf, u32 len)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	bool pending;
+
+	scoped_guard(spinlock_irqsave, &usb->txc_lock) {
+		pending = usb->txc_pending;
+	}
+
+	if (pending &&
+	    !wait_for_completion_timeout(&usb->txc_done,
+					 msecs_to_jiffies(AML_USB_TXC_TIMEOUT_MS)))
+		return -ETIMEDOUT;
+
+	guard(spinlock_irqsave)(&usb->txc_lock);
+	if (!usb->txc_valid || len != sizeof(usb->txc_cache))
+		return -EINVAL;
+	memcpy(buf, &usb->txc_cache, len);
+	return 0;
+}
+
+static int aml_usb_mem_read(struct aml_wifi_hif *hif, void *buf, u32 addr, u32 len)
+{
+	struct aml_wifi *aml = hif->ahw;
+
+	if (addr && aml && addr == aml->hw_config.tx_complete_address &&
+	    len == sizeof(struct aml_wifi_txc_info))
+		return aml_usb_txc_read(hif, buf, len);
+
+	return aml_usb_cbw_rw(hif, AML_XFER_TO_HOST, buf, len,
+			      AML_CMD_READ_SRAM, addr, 0, len);
+}
+
+static int aml_usb_mem_write(struct aml_wifi_hif *hif, const void *buf, u32 addr,
+			     u32 len)
+{
+	return aml_usb_cbw_rw(hif, AML_XFER_TO_DEVICE, (void *)buf, len,
+			      AML_CMD_WRITE_SRAM, addr, 0, len);
+}
+
+static int aml_usb_tx_flush(struct aml_wifi_hif *hif,
+			    struct usb_sg_request *sgr,
+			    struct scatterlist *sg, int sg_count,
+			    unsigned int pipe)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	int ret;
+
+	memset(sgr, 0, sizeof(*sgr));
+	ret = usb_sg_init(sgr, usb->udev, pipe, 0, sg, sg_count, 0,
+			  GFP_NOIO);
+	if (ret) {
+		dev_err_ratelimited(hif->dev, "failed to init usb_sg: %d\n", ret);
+		return ret;
+	}
+
+	usb_sg_wait(sgr);
+	if (sgr->status) {
+		dev_err_ratelimited(hif->dev, "failed to wait for usb_sg: %d\n",
+				    sgr->status);
+		return sgr->status;
+	}
+
+	return 0;
+}
+
+static int aml_usb_send_frame(struct aml_wifi_hif *hif,
+			      struct aml_wifi_hif_scat_req *req)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	struct usb_sg_request sgr;
+	struct scatterlist *sg;
+	struct aml_wifi_tx_buffer_info *bi;
+	struct aml_wifi_tx_desc *desc;
+	unsigned int pipe = usb_sndbulkpipe(usb->udev, AML_USB_DATA_EP);
+	u32 page_len = hif->page_len;
+	u32 pages_per_xfer = hif->ahw->hw_config.tx_page_num /
+			     AML_USB_TX_SLOTS_PER_XFER;
+	u32 batch_len, batch_bytes = 0;
+	u32 descflag, agg, mpdu_len, delim, last_size, pkt_offset;
+	u32 first_data_len = page_len - AML_WIFI_FW_TXDESC_DATAOFFSET;
+	u32 mid_data_len = page_len - sizeof(struct aml_wifi_tx_buffer_info);
+	int i, p, sg_count = 0, ret = 0;
+
+	if (!req || req->scat_count <= 0 ||
+	    req->scat_count > AML_HIF_SCAT_ITEMS_MAX)
+		return -EINVAL;
+
+	if (WARN_ON_ONCE(page_len <= AML_WIFI_FW_TXDESC_DATAOFFSET ||
+			 page_len <= sizeof(struct aml_wifi_tx_buffer_info) ||
+			 first_data_len > 0xfff || mid_data_len > 0xfff))
+		return -EINVAL;
+
+	for (i = 0; i < req->scat_count; i++) {
+		if (WARN_ON_ONCE(req->scat_list[i].len > U16_MAX ||
+				 !req->scat_list[i].packet ||
+				 req->scat_list[i].page_num <= 0 ||
+				 req->scat_list[i].page_num >
+				 AML_SG_SIZE_MAX / 3))
+			return -EINVAL;
+
+		last_size = req->scat_list[i].len -
+			    (req->scat_list[i].page_num - 1) * page_len;
+		if (last_size <= sizeof(struct aml_wifi_tx_buffer_info) ||
+		    last_size > page_len)
+			return -EINVAL;
+	}
+
+	if (!pages_per_xfer) {
+		dev_err_ratelimited(hif->dev, "invalid tx_page_num %u\n",
+				    hif->ahw->hw_config.tx_page_num);
+		return -EINVAL;
+	}
+	if (pages_per_xfer > AML_SG_SIZE_MAX / 3)
+		pages_per_xfer = AML_SG_SIZE_MAX / 3;
+	batch_len = pages_per_xfer * page_len;
+
+	usb->udev->bus->sg_tablesize = AML_SG_SIZE_MAX;
+
+	guard(mutex)(&usb->cbw_lock);
+
+	sg = req->sg;
+	sg_init_table(sg, ARRAY_SIZE(req->sg));
+
+	for (i = 0; i < req->scat_count; i++) {
+		int packet_len = req->scat_list[i].len;
+		int page_num = req->scat_list[i].page_num;
+		u8 *pdata = req->scat_list[i].packet;
+
+		desc = (struct aml_wifi_tx_desc *)pdata;
+		descflag = desc->mpdu_buf_flag;
+		mpdu_len = AML_WIFI_HW_MPDU_LEN_GET(descflag);
+		last_size = packet_len - (page_num - 1) * page_len;
+
+		pkt_offset = 0;
+		delim = AML_WIFI_HW_MPDU_DELIM_NUM_GET(descflag);
+		agg = descflag & (AML_WIFI_HW_FIRST_AGG_FLAG | AML_WIFI_HW_LAST_AGG_FLAG);
+
+		for (p = 0; p < page_num; p++) {
+			u32 data_len;
+
+			bi = &usb->bufferinfo[sg_count];
+			bi->mpdu_buf_next = 0;
+			bi->mpdu_buf_addr = 0;
+
+			if (page_num == 1) {
+				bi->mpdu_buf_flag = descflag | AML_WIFI_HW_USED_FLAG;
+				sg_set_buf(&sg[sg_count++], bi, sizeof(*bi));
+				sg_set_buf(&sg[sg_count++], pdata + 4,
+					   packet_len - sizeof(*bi));
+				data_len = packet_len;
+			} else if (p == 0) {
+				bi->mpdu_buf_flag = agg |
+					AML_WIFI_HW_FIRST_MPDUBUF_FLAG |
+					AML_WIFI_HW_MPDU_LEN_SET(mpdu_len) |
+					AML_WIFI_HW_BUFFER_LEN_SET(first_data_len) |
+					AML_WIFI_HW_USED_FLAG;
+				sg_set_buf(&sg[sg_count++], bi, sizeof(*bi));
+				sg_set_buf(&sg[sg_count++], pdata + 4,
+					   page_len - sizeof(*bi));
+				pkt_offset = page_len - 8;
+				data_len = page_len;
+			} else if (p == page_num - 1) {
+				bi->mpdu_buf_flag = agg |
+					AML_WIFI_HW_MPDU_LEN_SET(mpdu_len) |
+					AML_WIFI_HW_LAST_MPDUBUF_FLAG |
+					AML_WIFI_HW_MPDU_DELIM_NUM_SET(delim) |
+					AML_WIFI_HW_USED_FLAG;
+				sg_set_buf(&sg[sg_count++], bi, sizeof(*bi));
+				sg_set_buf(&sg[sg_count++], pdata + pkt_offset,
+					   last_size - sizeof(*bi));
+				data_len = last_size;
+			} else {
+				bi->mpdu_buf_flag = agg |
+					AML_WIFI_HW_MPDU_LEN_SET(mpdu_len) |
+					AML_WIFI_HW_BUFFER_LEN_SET(mid_data_len) |
+					AML_WIFI_HW_USED_FLAG;
+				sg_set_buf(&sg[sg_count++], bi, sizeof(*bi));
+				sg_set_buf(&sg[sg_count++], pdata + pkt_offset,
+					   page_len - sizeof(*bi));
+				pkt_offset += mid_data_len;
+				data_len = page_len;
+			}
+
+			if (data_len < page_len)
+				sg_set_buf(&sg[sg_count++], usb->pad_buf,
+					   page_len - data_len);
+			batch_bytes += page_len;
+
+			if (batch_bytes >= batch_len) {
+				ret = aml_usb_tx_flush(hif, &sgr, sg, sg_count,
+						       pipe);
+				if (ret)
+					goto out;
+				sg_init_table(sg, ARRAY_SIZE(req->sg));
+				sg_count = 0;
+				batch_bytes = 0;
+			}
+		}
+	}
+
+	if (sg_count)
+		ret = aml_usb_tx_flush(hif, &sgr, sg, sg_count, pipe);
+
+out:
+	return ret;
+}
+
+static int aml_usb_rx_read(struct aml_wifi_hif *hif, void *buf, u32 addr, u32 len)
+{
+	return aml_usb_mem_read(hif, buf, addr, len);
+}
+
+static void aml_usb_txc_complete(struct urb *urb)
+{
+	struct aml_wifi_hif *hif = urb->context;
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	bool ok = false;
+
+	if (!urb->status &&
+	    urb->actual_length == sizeof(struct aml_wifi_txc_info)) {
+		ok = true;
+	} else if (!urb->status) {
+		dev_warn_ratelimited(hif->dev, "short txc read %u/%zu\n",
+				     urb->actual_length,
+				     sizeof(struct aml_wifi_txc_info));
+	} else if (urb->status != -ENOENT && urb->status != -ESHUTDOWN &&
+		   urb->status != -ECONNRESET) {
+		dev_err_ratelimited(hif->dev, "failed to complete txc urb: %d\n",
+				    urb->status);
+	}
+
+	guard(spinlock_irqsave)(&usb->txc_lock);
+	if (ok) {
+		memcpy(&usb->txc_cache, usb->txc_buf, sizeof(usb->txc_cache));
+		usb->txc_valid = true;
+	}
+	usb->txc_pending = false;
+	complete(&usb->txc_done);
+}
+
+static void aml_usb_txc_submit(struct aml_wifi_hif *hif)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	int ret;
+
+	scoped_guard(spinlock_irqsave, &usb->txc_lock) {
+		if (usb->txc_pending)
+			return;
+		usb->txc_pending = true;
+		reinit_completion(&usb->txc_done);
+	}
+
+	usb_fill_bulk_urb(usb->txc_urb, usb->udev,
+			  usb_rcvbulkpipe(usb->udev, AML_USB_TXC_EP),
+			  usb->txc_buf, sizeof(struct aml_wifi_txc_info),
+			  aml_usb_txc_complete, hif);
+	ret = usb_submit_urb(usb->txc_urb, GFP_ATOMIC);
+	if (ret) {
+		guard(spinlock_irqsave)(&usb->txc_lock);
+		usb->txc_pending = false;
+		complete(&usb->txc_done);
+		dev_err_ratelimited(hif->dev, "failed to submit txc urb: %d\n",
+				    ret);
+	}
+}
+
+static void aml_usb_rx_complete(struct urb *urb)
+{
+	struct aml_wifi_hif *hif = urb->context;
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	struct aml_wifi *aml = hif->ahw;
+	struct sk_buff *skb;
+	int ret;
+
+	if (urb->status) {
+		if (urb->status == -ENOENT || urb->status == -ESHUTDOWN ||
+		    urb->status == -ECONNRESET)
+			return;
+		dev_err_ratelimited(hif->dev, "failed to complete rx urb: %d\n",
+				    urb->status);
+		goto resubmit;
+	}
+
+	if (urb->actual_length && aml && !READ_ONCE(aml->removed)) {
+		if (skb_queue_len(&aml->rx_skb_q) >= AML_USB_RX_SKB_MAX) {
+			dev_warn_ratelimited(hif->dev,
+					     "rx skb queue full, drop %u bytes\n",
+					     urb->actual_length);
+		} else {
+			skb = __dev_alloc_skb(urb->actual_length, GFP_ATOMIC);
+			if (skb) {
+				skb_put_data(skb, urb->transfer_buffer,
+					     urb->actual_length);
+				skb_queue_tail(&aml->rx_skb_q, skb);
+				napi_schedule(&aml->napi);
+			} else {
+				dev_warn_ratelimited(hif->dev,
+						     "failed to alloc rx skb, len %u\n",
+						     urb->actual_length);
+			}
+		}
+	}
+
+resubmit:
+	if (READ_ONCE(usb->irq_enabled)) {
+		ret = usb_submit_urb(urb, GFP_ATOMIC);
+		if (ret)
+			dev_err_ratelimited(hif->dev,
+					    "failed to re-submit rx urb: %d\n",
+					    ret);
+	}
+}
+
+static int aml_usb_rx_submit_one(struct aml_wifi_hif *hif, int i)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+
+	usb_fill_bulk_urb(usb->rx_urbs[i].urb, usb->udev,
+			  usb_rcvbulkpipe(usb->udev, AML_USB_RX_EP),
+			  usb->rx_urbs[i].buf, AML_USB_RX_BUF_SIZE,
+			  aml_usb_rx_complete, hif);
+	return usb_submit_urb(usb->rx_urbs[i].urb, GFP_KERNEL);
+}
+
+static void aml_usb_irq_complete(struct urb *urb)
+{
+	struct aml_wifi_hif *hif = urb->context;
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	u32 status, upld_cnt, feed_cnt;
+	bool first;
+	int ret;
+
+	if (urb->status) {
+		if (urb->status == -ENOENT || urb->status == -ESHUTDOWN ||
+		    urb->status == -ECONNRESET)
+			return;
+		dev_err_ratelimited(hif->dev, "failed to complete irq urb: %d\n",
+				    urb->status);
+		goto resubmit;
+	}
+
+	if (urb->actual_length < AML_USB_IRQ_REPORT_LEN) {
+		dev_warn_ratelimited(hif->dev, "short irq report %u\n",
+				     urb->actual_length);
+		goto resubmit;
+	}
+
+	status = le32_to_cpup((__le32 *)(usb->irq_buf));
+	upld_cnt = le32_to_cpup((__le32 *)(usb->irq_buf + 4));
+	feed_cnt = le32_to_cpup((__le32 *)(usb->irq_buf + 8));
+
+	scoped_guard(spinlock_irqsave, &usb->irq_lock) {
+		first = !usb->irq_reported;
+		usb->irq_reported = true;
+		usb->irq_status |= status;
+		usb->irq_rx_upld_cnt = upld_cnt;
+		usb->irq_feed_cnt = feed_cnt;
+		usb->irq_valid = true;
+	}
+
+	if (first)
+		dev_dbg(hif->dev,
+			"irq report status=0x%08x rx_upld=%u feed=%u\n",
+			status, upld_cnt, feed_cnt);
+
+	if (status & AML_IRQ_TX_DONE)
+		aml_usb_txc_submit(hif);
+
+	aml_wifi_irq(hif);
+
+resubmit:
+	if (READ_ONCE(usb->irq_enabled)) {
+		ret = usb_submit_urb(usb->irq_urb, GFP_ATOMIC);
+		if (ret)
+			dev_err_ratelimited(hif->dev,
+					    "failed to re-submit irq urb: %d\n",
+					    ret);
+	}
+}
+
+static void aml_usb_irq_enable(struct aml_wifi_hif *hif, bool enable)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	int i, ret;
+
+	if (enable) {
+		WRITE_ONCE(usb->irq_enabled, true);
+
+		for (i = 0; i < AML_USB_RX_URB_NUM; i++) {
+			ret = aml_usb_rx_submit_one(hif, i);
+			if (ret)
+				dev_err_ratelimited(hif->dev,
+						    "failed to submit rx urb[%d]: %d\n",
+						    i, ret);
+		}
+
+		usb_fill_int_urb(usb->irq_urb, usb->udev,
+				 usb_rcvintpipe(usb->udev, AML_USB_IRQ_EP),
+				 usb->irq_buf, AML_USB_IRQ_REPORT_LEN,
+				 aml_usb_irq_complete, hif, usb->irq_interval);
+		ret = usb_submit_urb(usb->irq_urb, GFP_KERNEL);
+		if (ret)
+			dev_err(hif->dev, "failed to submit irq urb: %d\n", ret);
+		return;
+	}
+
+	WRITE_ONCE(usb->irq_enabled, false);
+	usb_kill_urb(usb->irq_urb);
+	usb_kill_urb(usb->txc_urb);
+	for (i = 0; i < AML_USB_RX_URB_NUM; i++)
+		usb_kill_urb(usb->rx_urbs[i].urb);
+}
+
+static bool aml_usb_irq_pending(struct aml_wifi_hif *hif, u32 *irq_status)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	bool valid;
+
+	guard(spinlock_irqsave)(&usb->irq_lock);
+	valid = usb->irq_valid;
+	if (valid) {
+		usb->irq_valid = false;
+		*irq_status = usb->irq_status;
+		usb->irq_status = 0;
+	}
+
+	return valid;
+}
+
+static u32 aml_usb_fw_rx_ptr(struct aml_wifi_hif *hif)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+
+	return READ_ONCE(usb->irq_rx_upld_cnt);
+}
+
+static int aml_usb_fw_download(struct aml_wifi_hif *hif, const void *buf,
+			       u32 addr, u32 len)
+{
+	struct aml_wifi_usb *usb = to_usb_hif(hif);
+	unsigned int pipe = usb_sndbulkpipe(usb->udev, AML_USB_CBW_EP);
+	u32 offset = 0, chunk;
+	int actual = 0, ret;
+
+	if (!len)
+		return 0;
+
+	guard(mutex)(&usb->cbw_lock);
+
+	aml_usb_build_cbw(usb->cbw, AML_XFER_TO_DEVICE, len,
+			  AML_CMD_DOWNLOAD_WIFI, addr, 0, len,
+			  AML_CBW_TAG);
+
+	ret = usb_bulk_msg(usb->udev, pipe, usb->cbw, AML_USB_CBW_SIZE,
+			   &actual, AML_USB_CTRL_TIMEOUT);
+	if (ret)
+		goto out;
+
+	while (offset < len) {
+		chunk = min_t(u32, len - offset, AML_USB_STAGE_SIZE);
+		memcpy(usb->stage, buf + offset, chunk);
+
+		ret = usb_bulk_msg(usb->udev, pipe, usb->stage, chunk,
+				   &actual, AML_USB_CTRL_TIMEOUT);
+		if (ret)
+			break;
+		offset += actual;
+	}
+
+out:
+	return ret;
+}
+
+static int aml_usb_fw_start(struct aml_wifi_hif *hif)
+{
+	return aml_usb_cbw_rw(hif, AML_XFER_TO_DEVICE, NULL, 0,
+			      AML_CMD_START_WIFI, 0, 0, 0);
+}
+
+static int aml_usb_fw_post_start(struct aml_wifi_hif *hif)
+{
+	u32 val, new_val;
+	int ret;
+
+	ret = aml_usb_reg_read_checked(hif, AML_FW_HOST_IRQ_CFG, &val);
+	if (ret)
+		return ret;
+	ret = aml_usb_reg_write_checked(hif, AML_FW_HOST_IRQ_CFG,
+					val | AML_FW_IRQ_CFG_NO_READ_CLR);
+	if (ret)
+		return ret;
+
+	ret = aml_usb_reg_read_checked(hif, AML_HOST_FW_IRQ_CFG, &val);
+	if (ret)
+		return ret;
+	ret = aml_usb_reg_write_checked(hif, AML_HOST_FW_IRQ_CFG,
+					val | AML_HOST_FW_IRQ_CFG_SW_RPTR);
+	if (ret)
+		return ret;
+	ret = aml_usb_reg_read_checked(hif, AML_HOST_FW_IRQ_CFG, &new_val);
+	if (ret)
+		return ret;
+
+	return aml_usb_reg_write_checked(hif, AML_FW_HOST_IRQ_ENABLE,
+					 0xffffffff);
+}
+
+static int aml_usb_suspend(struct aml_wifi_hif *hif, bool wowlan)
+{
+	return 0;
+}
+
+static int aml_usb_resume(struct aml_wifi_hif *hif)
+{
+	return 0;
+}
+
+static u32 aml_usb_mpdu_pages(struct aml_wifi_hif *hif, u32 mpdu_len)
+{
+	u32 page_len = hif->page_len;
+	u32 data_len = mpdu_len + AML_WIFI_HI_TXDESC_DATAOFFSET - 4;
+
+	return (data_len + page_len - 13) / (page_len - 12);
+}
+
+static u32 aml_usb_scat_len(struct aml_wifi_hif *hif, u32 mpdu_len)
+{
+	u32 pages = aml_usb_mpdu_pages(hif, mpdu_len);
+	u32 len = mpdu_len + AML_WIFI_HI_TXDESC_DATAOFFSET - 4 +
+		  pages * sizeof(struct aml_wifi_tx_buffer_info);
+
+	return ALIGN(len, 4);
+}
+
+static const struct aml_wifi_hif_ops aml_usb_hif_ops = {
+	.rx_skb_queue	= true,
+	.reg_read	= aml_usb_reg_read,
+	.reg_write	= aml_usb_reg_write,
+	.mem_read	= aml_usb_mem_read,
+	.mem_write	= aml_usb_mem_write,
+	.fw_download	= aml_usb_fw_download,
+	.mpdu_pages	= aml_usb_mpdu_pages,
+	.scat_len	= aml_usb_scat_len,
+	.send_frame	= aml_usb_send_frame,
+	.rx_read	= aml_usb_rx_read,
+	.irq_enable	= aml_usb_irq_enable,
+	.irq_pending	= aml_usb_irq_pending,
+	.fw_rx_ptr	= aml_usb_fw_rx_ptr,
+	.fw_start	= aml_usb_fw_start,
+	.fw_post_start	= aml_usb_fw_post_start,
+	.suspend	= aml_usb_suspend,
+	.resume		= aml_usb_resume,
+};
+
+static int aml_usb_find_irq_ep(struct usb_interface *intf, u8 *interval)
+{
+	struct usb_host_interface *alt = intf->cur_altsetting;
+	int i;
+
+	for (i = 0; i < alt->desc.bNumEndpoints; i++) {
+		struct usb_endpoint_descriptor *ep = &alt->endpoint[i].desc;
+
+		if (usb_endpoint_num(ep) == AML_USB_IRQ_EP &&
+		    usb_endpoint_dir_in(ep) &&
+		    usb_endpoint_xfer_int(ep)) {
+			*interval = ep->bInterval;
+			return 0;
+		}
+	}
+
+	dev_err(&intf->dev, "EP%d IN interrupt endpoint not found\n",
+		AML_USB_IRQ_EP);
+	return -ENODEV;
+}
+
+static int aml_usb_alloc_urbs(struct aml_wifi_usb *usb)
+{
+	int i;
+
+	for (i = 0; i < AML_USB_RX_URB_NUM; i++) {
+		usb->rx_urbs[i].buf = kmalloc(AML_USB_RX_BUF_SIZE, GFP_KERNEL);
+		usb->rx_urbs[i].urb = usb_alloc_urb(0, GFP_KERNEL);
+		if (!usb->rx_urbs[i].buf || !usb->rx_urbs[i].urb)
+			return -ENOMEM;
+	}
+
+	usb->txc_buf = kmalloc_obj(*usb->txc_buf);
+	usb->txc_urb = usb_alloc_urb(0, GFP_KERNEL);
+	usb->pad_buf = kzalloc(AML_WIFI_PAGE_LEN_USB, GFP_KERNEL);
+	if (!usb->txc_buf || !usb->txc_urb || !usb->pad_buf)
+		return -ENOMEM;
+
+	return 0;
+}
+
+static void aml_usb_free_urbs(struct aml_wifi_usb *usb)
+{
+	int i;
+
+	usb_kill_urb(usb->irq_urb);
+	usb_free_urb(usb->irq_urb);
+	usb->irq_urb = NULL;
+	usb_kill_urb(usb->txc_urb);
+	usb_free_urb(usb->txc_urb);
+	usb->txc_urb = NULL;
+	kfree(usb->txc_buf);
+	usb->txc_buf = NULL;
+	kfree(usb->pad_buf);
+	usb->pad_buf = NULL;
+	kfree(usb->irq_buf);
+	usb->irq_buf = NULL;
+
+	for (i = 0; i < AML_USB_RX_URB_NUM; i++) {
+		usb_free_urb(usb->rx_urbs[i].urb);
+		usb->rx_urbs[i].urb = NULL;
+		kfree(usb->rx_urbs[i].buf);
+		usb->rx_urbs[i].buf = NULL;
+	}
+}
+
+static int aml_usb_probe(struct usb_interface *intf,
+			 const struct usb_device_id *id)
+{
+	struct usb_device *udev = interface_to_usbdev(intf);
+	struct aml_wifi_usb *usb;
+	struct aml_wifi_hif *hif;
+	int ret;
+
+	usb = kzalloc_obj(*usb);
+	if (!usb)
+		return -ENOMEM;
+
+	usb->cbw = kzalloc_obj(*usb->cbw, GFP_DMA | GFP_KERNEL);
+	usb->stage = kzalloc(AML_USB_STAGE_SIZE, GFP_DMA | GFP_KERNEL);
+	usb->irq_buf = kzalloc_objs(*usb->irq_buf, AML_USB_IRQ_BUF_NUM,
+				    GFP_DMA | GFP_KERNEL);
+	usb->irq_urb = usb_alloc_urb(0, GFP_KERNEL);
+	if (!usb->cbw || !usb->stage || !usb->irq_buf ||
+	    !usb->irq_urb) {
+		ret = -ENOMEM;
+		goto err_free;
+	}
+
+	spin_lock_init(&usb->irq_lock);
+	spin_lock_init(&usb->txc_lock);
+	init_completion(&usb->txc_done);
+
+	ret = aml_usb_find_irq_ep(intf, &usb->irq_interval);
+	if (ret)
+		goto err_free;
+
+	ret = aml_usb_alloc_urbs(usb);
+	if (ret)
+		goto err_free;
+
+	hif = kzalloc_obj(*hif);
+	if (!hif) {
+		ret = -ENOMEM;
+		goto err_free;
+	}
+
+	mutex_init(&usb->cbw_lock);
+	atomic_set(&usb->tag, 0);
+	usb->udev = usb_get_dev(udev);
+	usb->intf = intf;
+
+	hif->bus = AML_BUS_USB;
+	hif->dev = &intf->dev;
+	hif->ops = &aml_usb_hif_ops;
+	hif->bus_priv = usb;
+	hif->page_len = AML_WIFI_PAGE_LEN_USB;
+	hif->rom_verify = false;
+	hif->dccm_rsvd = 6 * 1024 + AML_USB_ROM_DATA_SIZE + 4;
+	hif->sram_rsvd = AML_USB_SRAM_DATA_LEN;
+
+	usb_set_intfdata(intf, hif);
+
+	ret = aml_of_probe(hif);
+	if (ret == -ENODEV)
+		hif->firmware_name = (const char *)id->driver_info;
+	else if (ret)
+		goto err_free;
+
+	ret = aml_wifi_probe(hif);
+	if (ret)
+		goto err_core;
+
+	return 0;
+
+err_core:
+	usb_set_intfdata(intf, NULL);
+	usb_put_dev(usb->udev);
+	kfree(hif);
+err_free:
+	aml_usb_free_urbs(usb);
+	kfree(usb->stage);
+	kfree(usb->cbw);
+	kfree(usb);
+	return ret;
+}
+
+static void aml_usb_disconnect(struct usb_interface *intf)
+{
+	struct aml_wifi_hif *hif = usb_get_intfdata(intf);
+	struct aml_wifi_usb *usb;
+
+	if (!hif)
+		return;
+	usb = to_usb_hif(hif);
+
+	aml_wifi_remove(hif);
+
+	aml_usb_free_urbs(usb);
+	usb_set_intfdata(intf, NULL);
+	usb_put_dev(usb->udev);
+
+	kfree(usb->stage);
+	kfree(usb->cbw);
+	kfree(usb);
+	kfree(hif);
+}
+
+static const struct usb_device_id aml_usb_ids[] = {
+	{ USB_DEVICE(AML_USB_VENDOR_ID, AML_USBD_PRODUCT_ID),
+		.driver_info = (kernel_ulong_t)AML_W165U1_FW_NAME },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(usb, aml_usb_ids);
+
+static struct usb_driver aml_usb_driver = {
+	.name		= "aml_w165u1",
+	.id_table	= aml_usb_ids,
+	.probe		= aml_usb_probe,
+	.disconnect	= aml_usb_disconnect,
+};
+
+int aml_usb_register(void)
+{
+	return usb_register(&aml_usb_driver);
+}
+
+void aml_usb_unregister(void)
+{
+	usb_deregister(&aml_usb_driver);
+}
diff --git a/drivers/net/wireless/amlogic/w165x1/usb.h b/drivers/net/wireless/amlogic/w165x1/usb.h
new file mode 100644
index 000000000000..13e2cd1118d0
--- /dev/null
+++ b/drivers/net/wireless/amlogic/w165x1/usb.h
@@ -0,0 +1,77 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR MIT) */
+/*
+ * Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+ *
+ * usb.h - USB HIF driver internal definitions.
+ */
+#ifndef _AML_WIFI_HIF_USB_H_
+#define _AML_WIFI_HIF_USB_H_
+
+#include <linux/types.h>
+
+#define AML_USB_VENDOR_ID		0x1b8e
+#define AML_USBD_PRODUCT_ID		0x0c89
+#define AML_USB_CBW_EP			0x01	/* == USB_EP1, g_cbw_ep */
+#define AML_USB_DATA_EP			0x02	/* == USB_EP2 */
+#define AML_USB_RX_EP			0x02	/* EP2 IN bulk: firmware RX upload */
+#define AML_USB_IRQ_EP			0x05	/* EP5 IN interrupt: fw irq report */
+#define AML_USB_TXC_EP			0x06	/* EP6 IN bulk: tx completion ring */
+
+#define AML_CMD_DOWNLOAD_WIFI	0xc1
+#define AML_CMD_START_WIFI	0xc2
+#define AML_CMD_STOP_WIFI	0xc3
+#define AML_CMD_READ_REG	0xc4
+#define AML_CMD_WRITE_REG	0xc5
+#define AML_CMD_WRITE_SRAM	0xc8
+#define AML_CMD_READ_SRAM	0xc9
+#define AML_CMD_WRITE_PACKET	0xc7
+#define AML_CMD_USB_IRQ		0xcc
+
+#define AML_SIG_CBW		0x43425355	/* 'USBC' */
+#define AML_CBW_TAG		0x5da729a0
+
+#define AML_USB_CTRL_TIMEOUT	500
+#define AML_USB_IRQ_BUF_NUM	3	/* status / rx upld cnt / feed counter */
+#define AML_USB_IRQ_REPORT_LEN	(AML_USB_IRQ_BUF_NUM * sizeof(u32))
+#define AML_USB_CBW_SIZE	512
+#define AML_USB_RX_URB_NUM	16
+#define AML_USB_RX_BUF_SIZE	(25 << 10)
+#define AML_USB_RX_SKB_MAX	128
+#define AML_USB_TXC_TIMEOUT_MS	100
+/* firmware posts tx_page_num / 6 page slots on EP2 OUT */
+#define AML_USB_TX_SLOTS_PER_XFER	6
+#define AML_USB_ROM_DATA_SIZE	(4 * 1024)
+#define AML_USB_SRAM_DATA_LEN	(18 * 1024)
+/* DMA staging buffer size, the max single data stage */
+#define AML_USB_STAGE_SIZE	(16 * 1024)
+
+#define AML_XFER_TO_DEVICE	0
+#define AML_XFER_TO_HOST	0x80
+
+struct aml_wifi_usb_cbw {
+	__le32 sig;
+	__le32 tag;
+	__le32 data_len;
+	u8 flag;
+	u8 lun;
+	u8 len;
+	__le32 cdb[4];
+	u8 reserved;
+	u8 buf[480];
+} __packed;
+
+#if IS_ENABLED(CONFIG_AMLOGIC_W165X1_USB)
+int aml_usb_register(void);
+void aml_usb_unregister(void);
+#else
+static inline int aml_usb_register(void)
+{
+	return 0;
+}
+
+static inline void aml_usb_unregister(void)
+{
+}
+#endif
+
+#endif /* _AML_WIFI_HIF_USB_H_ */

-- 
2.50.1

