From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:59 +0200
Subject: [PATCH v2 27/35] usb: typec: add the Active Cable VDO 2 field
 accessors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-27-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=886;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=atWAF5xA3ih3/2R94Y1UJ3wiazoNr7YFVruwOCugIKc=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SgROttRn4oKpHzWiWcdyOm7HVLd1AVEsM95
 SzDse7cx4GJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EoAAKCRCLPIo+Aiko
 1eucCACTb486mAFkL2RJVLbLR2wmFpSMzOhI32OMYjzKQVxnGtvroTkgLHyz5jllb0zm5m60TEA
 YmiOHscKRMZ4bPwW/OpFrmuXk9a/PNLqbnFZWv7fyoltHcGeEAgpDPMjFxarN6NoCSnjw+WbVNk
 nO/1iMeL5RFnl7S3HFUIe9jCBIIlX3LXB0TvbI7/ADyt4ty7nYrxDTJYz0qh01G7D5C05cS5xgq
 6Wmw4gZGJBjUvpocvb+Jk7nxWl4X88O7aot2h4UkavUPL5UFnO2NvMUBfuWOFgttL4/FOHaJC+u
 ByVzBf94saxWVSYH53/GlSvl5DUq3VH+uC92UCxNMUkundcX
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

There are macros to build the Active Cable VDO 2, but none to read its
fields back, so a port manager describing the cable from its identity
has to open-code the bit positions.

Add accessors for the physical connection and the active element fields.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 include/linux/usb/pd_vdo.h | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/include/linux/usb/pd_vdo.h b/include/linux/usb/pd_vdo.h
index 5c48e8a81403..b0c2f65407ff 100644
--- a/include/linux/usb/pd_vdo.h
+++ b/include/linux/usb/pd_vdo.h
@@ -440,6 +440,9 @@
 	 | ((hops) & 0x3) << 6 | (u2) << 5 | (u32) << 4 | (lane) << 3		\
 	 | (iso) << 2 | (gen))
 
+#define VDO_ACABLE2_PHY(vdo)		FIELD_GET(BIT(10), vdo)
+#define VDO_ACABLE2_ACTIVE_ELEMENT(vdo)	FIELD_GET(BIT(9), vdo)
+
 /*
  * AMA VDO (PD Rev2.0)
  * ---------

-- 
2.47.3

