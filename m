From: optopia <c729985301@gmail.com>
Date: Tue, 22 Dec 2026 02:50:43 +0800
Subject: [PATCH] wifi: brcmfmac: select China revision 6 on Apple BCM43602
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-apple-43602-cn-v1-1-1ffbf7708c5c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAJ1KWsC/yXMQQqDMBBA0avIrDuQjBqKV5EuYjLaKSWGREtBv
 LtRl2/x/waZk3CGrtog8U+yzKFAPypwbxsmRvHFQIqMJiK0MX4Zm9ooQhfQDnr0ynP7NC2UKCY
 e5X8N+9ftvA4fdst5gX0/AJdTn1ByAAAA
X-Change-ID: 20261222-apple-43602-cn-ab1fd0de5865
To: linux-wireless@vger.kernel.org
Cc: arend.vanspriel@broadcom.com, brcm80211@lists.linux.dev, 
 brcm80211-dev-list.pdl@broadcom.com, optopia <c729985301@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797879042; l=3376;
 i=c729985301@gmail.com; s=optopia-wifi; h=from:subject:message-id;
 bh=dW6cbZmuDSaG6H0ZbB+/Cq8JH1eXftuGV92FSZf/3go=;
 b=K6amLDr5WBHNT8dJD5CKczOh7yusezT+jA1Y8vEoSWfyy+5nfi2Kvzw2J/dfMP2ifig/a9y5a
 cFc60S5iSvvCMzjrgg9Y7ncrzz7kN5dgqZIxOwhkmnL5MKlQvSCWUE5
X-Developer-Key: i=c729985301@gmail.com; a=ed25519;
 pk=Dxkk8pijzhgN9MB2aO2ry+hFNX6AAwpw6GzZ5GgwVT0=
X-Endpoint-Received: by B4 Relay for c729985301@gmail.com/optopia-wifi with auth_id=1952
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On a MacBookPro12,1 with a BCM43602 (106b:0133), a passive scan
misses a channel 36 AP when the regulatory domain is CN. Without a
platform country table, the ISO 3166 fallback requests revision 0.
The same-country check also skips updates when the firmware already
reports CN, regardless of the revision.

Request CN revision 6 on this subsystem when no platform country
table is available. Check the revision before the same-country
return so the driver can update CN/0 while leaving CN/6 alone.

On 7.3.6-17-omarchy with firmware 7.35.177.61 (r598657), two cold
boots used stock NVRAM and the same CN AP on channel 36 at 20 MHz.
The packaged driver missed the AP and failed to associate. With the
change, the station associated, acquired IPv4 and received all three
gateway ping replies. The firmware revision was not read back on
these boots. A separate comparison with a board-specific NVRAM
override showed CN/0 before the change and CN/6 afterwards.

OpenAI Codex assisted with the patch and submission.

Link: https://github.com/omacom/omarchy/issues/20802#issuecomment-7633191550
Signed-off-by: optopia <c729985301@gmail.com>
---
 .../broadcom/brcm80211/brcmfmac/cfg80211.c         | 29 ++++++++++++++++++++++
 1 file changed, 29 insertions(+)

diff --git a/drivers/net/wireless/broadcom/brcm80211/brcmfmac/cfg80211.c b/drivers/net/wireless/broadcom/brcm80211/brcmfmac/cfg80211.c
index 46714d8..16d2650 100644
--- a/drivers/net/wireless/broadcom/brcm80211/brcmfmac/cfg80211.c
+++ b/drivers/net/wireless/broadcom/brcm80211/brcmfmac/cfg80211.c
@@ -8,6 +8,7 @@
 #include <linux/kernel.h>
 #include <linux/etherdevice.h>
 #include <linux/module.h>
+#include <linux/pci.h>
 #include <linux/unaligned.h>
 #include <linux/vmalloc.h>
 #include <net/cfg80211.h>
@@ -8177,6 +8178,19 @@ static bool brmcf_use_iso3166_ccode_fallback(struct brcmf_pub *drvr)
 	}
 }
 
+static bool brcmf_apple_43602_china_revision(struct brcmf_pub *drvr)
+{
+	struct device *dev = drvr->bus_if->dev;
+	struct pci_dev *pdev;
+
+	if (drvr->bus_if->chip != BRCM_CC_43602_CHIP_ID || !dev_is_pci(dev))
+		return false;
+
+	pdev = to_pci_dev(dev);
+	return pdev->subsystem_vendor == PCI_VENDOR_ID_APPLE &&
+	       pdev->subsystem_device == 0x0133;
+}
+
 static s32 brcmf_translate_country_code(struct brcmf_pub *drvr, char alpha2[2],
 					struct brcmf_fil_country_le *ccreq)
 {
@@ -8185,6 +8199,21 @@ static s32 brcmf_translate_country_code(struct brcmf_pub *drvr, char alpha2[2],
 	s32 found_index;
 	int i;
 
+	/* Use CN/6 for channel 36 on this Apple board. */
+	if (!drvr->settings->country_codes && alpha2[0] == 'C' &&
+	    alpha2[1] == 'N' && brcmf_apple_43602_china_revision(drvr)) {
+		if (!memcmp(ccreq->country_abbrev, "CN", 2) &&
+		    !memcmp(ccreq->ccode, "CN", 2) &&
+		    le32_to_cpu(ccreq->rev) == 6)
+			return -EAGAIN;
+
+		memset(ccreq, 0, sizeof(*ccreq));
+		memcpy(ccreq->country_abbrev, "CN", 2);
+		memcpy(ccreq->ccode, "CN", 2);
+		ccreq->rev = cpu_to_le32(6);
+		return 0;
+	}
+
 	if ((alpha2[0] == ccreq->country_abbrev[0]) &&
 	    (alpha2[1] == ccreq->country_abbrev[1])) {
 		brcmf_dbg(TRACE, "Country code already set\n");

---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261222-apple-43602-cn-ab1fd0de5865

Best regards,
--  
optopia <c729985301@gmail.com>

