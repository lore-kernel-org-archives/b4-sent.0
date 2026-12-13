From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:07 +0530
Subject: [PATCH 5/7] usb: gadget: udc: Add usb_udc_vbus_handler_sync()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-usb-v1-5-6760cea7bdb0@yahoo.com>
References: <20261213-aries-usb-v1-0-6760cea7bdb0@yahoo.com>
In-Reply-To: <20261213-aries-usb-v1-0-6760cea7bdb0@yahoo.com>
To: Chunfeng Yun <chunfeng.yun@mediatek.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Vinod Koul <vkoul@kernel.org>, Neil Armstrong <neil.armstrong@linaro.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Neill Kapron <nkapron@google.com>
Cc: linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-phy@lists.infradead.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150842; l=2320;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=SHCj5rttXJICJ2g0EHiVqU8VGJWlBk6+QzYqR4BUnMI=;
 b=gGi1Zk+4lsFQGVDdetOX5LpHAe66p3PWzr34UHD5YHsxYmHATykhjSiAtc0L8iPF8Q3llljwd
 Rn2t+0aMZj+CcbjeP3/FBZPI37WzU3lXP6eMr1vhrWnQ4/LTlh3+GfA
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

usb_udc_vbus_handler() defers the connection control to a work item, as
it may be called from atomic context. A UDC driver that is about to
stop its controller when VBUS goes away can't use it: the gadget
disconnect may then run after the controller lost access to its
endpoint registers.

Add a variant for sleepable context, which updates the VBUS state and
connects or disconnects the gadget before returning.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/usb/gadget/udc/core.c | 22 ++++++++++++++++++++++
 include/linux/usb/gadget.h    |  1 +
 2 files changed, 23 insertions(+)

diff --git a/drivers/usb/gadget/udc/core.c b/drivers/usb/gadget/udc/core.c
index bc48d0479ff7..6bbcfa3263bc 100644
--- a/drivers/usb/gadget/udc/core.c
+++ b/drivers/usb/gadget/udc/core.c
@@ -1193,6 +1193,28 @@ void usb_udc_vbus_handler(struct usb_gadget *gadget, bool status)
 }
 EXPORT_SYMBOL_GPL(usb_udc_vbus_handler);
 
+/**
+ * usb_udc_vbus_handler_sync - process a VBUS change before returning
+ * @gadget: gadget whose VBUS status changed
+ * @status: new VBUS status
+ *
+ * Use from sleepable context when the UDC must complete the gadget's
+ * disconnect callback before losing access to its endpoint registers.
+ */
+void usb_udc_vbus_handler_sync(struct usb_gadget *gadget, bool status)
+{
+	struct usb_udc *udc = gadget->udc;
+
+	if (!udc)
+		return;
+
+	mutex_lock(&udc->connect_lock);
+	udc->vbus = status;
+	usb_udc_connect_control_locked(udc);
+	mutex_unlock(&udc->connect_lock);
+}
+EXPORT_SYMBOL_GPL(usb_udc_vbus_handler_sync);
+
 /**
  * usb_gadget_udc_reset - notifies the udc core that bus reset occurs
  * @gadget: The gadget which bus reset occurs
diff --git a/include/linux/usb/gadget.h b/include/linux/usb/gadget.h
index 8285b19a25e0..74ccce505ac6 100644
--- a/include/linux/usb/gadget.h
+++ b/include/linux/usb/gadget.h
@@ -980,6 +980,7 @@ extern int usb_gadget_ep_match_desc(struct usb_gadget *gadget,
 
 /* utility to update vbus status for udc core, it may be scheduled */
 extern void usb_udc_vbus_handler(struct usb_gadget *gadget, bool status);
+void usb_udc_vbus_handler_sync(struct usb_gadget *gadget, bool status);
 
 /*-------------------------------------------------------------------------*/
 

-- 
2.56.1

