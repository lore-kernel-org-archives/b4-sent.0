From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:56:23 +0400
Subject: [PATCH wireless-next] wifi: brcmfmac: pcie: Do not leak Apple
 board type strings
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-d63-v1-1-9d6aa775e58d@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQ6CMBAFf4Xs2U1ojWD5FeMB2weuMYV0UUkI/
 26B42Qms5AiCZSaYqGEr6gMMYM5FeSfbezBEjKTLW1ljHWsduRQndmjbK/hUru6c5TrMaGTeT/
 d6CcJb6hyxDzR/dD6ebzgp+1G6/oHEM1bh3oAAAA=
X-Change-ID: 20261129-s2p-d63-ce0a8d5797f9
To: Arend van Spriel <arend.vanspriel@broadcom.com>, 
 Hector Martin <marcan@marcan.st>, 
 =?utf-8?q?Alvin_=C5=A0ipraga?= <alvin.sipraga@analog.com>, 
 "Russell King (Oracle)" <rmk+kernel@armlinux.org.uk>, 
 Kalle Valo <kvalo@kernel.org>, Linus Walleij <linusw@kernel.org>
Cc: linux-wireless@vger.kernel.org, brcm80211@lists.linux.dev, 
 brcm80211-dev-list.pdl@broadcom.com, stable@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079385; l=5855;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=a61mBRDVbuZUzO0EwZmRkYJXKkVUSFttXifrgUxoJ6Y=;
 b=9ukGLRciNcbcexLdSq0MkxXNug0GrJ1jR5+N54D+Wb+vjxT+YMCe88X8KfMC6JHlPBy8qNTWg
 l3VvBLqaOfSBKxGZqJrfnNeq+tW1zjXj/x+zvc+tAdZRHOLeYxrSXie
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

brcmf_pcie_prepare_fw_request() builds the Apple board type strings with
devm_kasprintf() on the PCI device. The function runs at probe, on every
bus reset (firmware crash recovery or a write to the debugfs "reset"
file) and on every resume that has to re-probe the chip.
Each call adds up to five more strings to the devres list of the PCI
device, and they are only freed when the driver is unbound.

The strings only depend on the board settings, which come from DT,
ACPI or DMI, and on the OTP data, so build them once with kasprintf(),
keep them in brcmf_pciedev_info, and free them together with it.

Fixes: 6bad3eeab6d3 ("wifi: brcmfmac: pcie: Perform firmware selection for Apple platforms")
Cc: stable@vger.kernel.org
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 .../wireless/broadcom/brcm80211/brcmfmac/pcie.c    | 92 ++++++++++++++--------
 1 file changed, 60 insertions(+), 32 deletions(-)

diff --git a/drivers/net/wireless/broadcom/brcm80211/brcmfmac/pcie.c b/drivers/net/wireless/broadcom/brcm80211/brcmfmac/pcie.c
index 00ecb9c9925c..faeecdc7c72f 100644
--- a/drivers/net/wireless/broadcom/brcm80211/brcmfmac/pcie.c
+++ b/drivers/net/wireless/broadcom/brcm80211/brcmfmac/pcie.c
@@ -373,6 +373,8 @@ struct brcmf_pciedev_info {
 			  u16 value);
 	struct brcmf_mp_device *settings;
 	struct brcmf_otp_params otp;
+	char *board_types[5];
+	unsigned int n_board_types;
 	bool fwseed;
 	char sig_name[BRCMF_FW_NAME_LEN];
 	u32 fw_size;
@@ -2627,6 +2629,53 @@ fail:
 	device_release_driver(dev);
 }
 
+static void brcmf_pcie_free_board_types(struct brcmf_pciedev_info *devinfo)
+{
+	int i;
+
+	for (i = 0; i < ARRAY_SIZE(devinfo->board_types); i++) {
+		kfree(devinfo->board_types[i]);
+		devinfo->board_types[i] = NULL;
+	}
+	devinfo->n_board_types = 0;
+}
+
+static int brcmf_pcie_alloc_board_types(struct brcmf_pciedev_info *devinfo)
+{
+	const struct brcmf_otp_params *otp = &devinfo->otp;
+	const char *board_type = devinfo->settings->board_type;
+	const char *antenna_sku = devinfo->settings->antenna_sku;
+	char **bt = devinfo->board_types;
+	int i, n = 0;
+
+	/* Example: apple,shikoku-RASP-m-6.11-X3 */
+	if (antenna_sku)
+		bt[n++] = kasprintf(GFP_KERNEL, "%s-%s-%s-%s-%s", board_type,
+				    otp->module, otp->vendor, otp->version,
+				    antenna_sku);
+	else
+		brcmf_dbg(PCIE, "Antenna SKU not found\n");
+	bt[n++] = kasprintf(GFP_KERNEL, "%s-%s-%s-%s", board_type,
+			    otp->module, otp->vendor, otp->version);
+	bt[n++] = kasprintf(GFP_KERNEL, "%s-%s-%s", board_type,
+			    otp->module, otp->vendor);
+	bt[n++] = kasprintf(GFP_KERNEL, "%s-%s", board_type, otp->module);
+	if (antenna_sku)
+		bt[n++] = kasprintf(GFP_KERNEL, "%s-%s", board_type,
+				    antenna_sku);
+
+	for (i = 0; i < n; i++) {
+		if (!bt[i]) {
+			brcmf_pcie_free_board_types(devinfo);
+			return -ENOMEM;
+		}
+	}
+
+	devinfo->n_board_types = n;
+
+	return 0;
+}
+
 static struct brcmf_fw_request *
 brcmf_pcie_prepare_fw_request(struct brcmf_pciedev_info *devinfo)
 {
@@ -2677,44 +2726,21 @@ brcmf_pcie_prepare_fw_request(struct brcmf_pciedev_info *devinfo)
 	     (devinfo->ci->chip == BRCM_CC_4364_CHIP_ID &&
 	      devinfo->ci->chiprev == 3)) &&
 	    devinfo->otp.valid) {
-		const struct brcmf_otp_params *otp = &devinfo->otp;
-		struct device *dev = &devinfo->pdev->dev;
 		const char **bt = fwreq->board_types;
-		int i = 0;
-		int j;
+		int i;
 
 		brcmf_dbg(PCIE, "Apple board: %s\n",
 			  devinfo->settings->board_type);
 
-		/* Example: apple,shikoku-RASP-m-6.11-X3 */
-		if (devinfo->settings->antenna_sku)
-			bt[i++] = devm_kasprintf(dev, GFP_KERNEL, "%s-%s-%s-%s-%s",
-						 devinfo->settings->board_type,
-						 otp->module, otp->vendor, otp->version,
-						 devinfo->settings->antenna_sku);
-		else
-			brcmf_dbg(PCIE, "Antenna SKU not found\n");
-		bt[i++] = devm_kasprintf(dev, GFP_KERNEL, "%s-%s-%s-%s",
-					 devinfo->settings->board_type,
-					 otp->module, otp->vendor, otp->version);
-		bt[i++] = devm_kasprintf(dev, GFP_KERNEL, "%s-%s-%s",
-					 devinfo->settings->board_type,
-					 otp->module, otp->vendor);
-		bt[i++] = devm_kasprintf(dev, GFP_KERNEL, "%s-%s",
-					 devinfo->settings->board_type,
-					 otp->module);
-		if (devinfo->settings->antenna_sku)
-			bt[i++] = devm_kasprintf(dev, GFP_KERNEL, "%s-%s",
-						 devinfo->settings->board_type,
-						 devinfo->settings->antenna_sku);
-		bt[i++] = devinfo->settings->board_type;
-
-		for (j = 0; j < i - 1; j++) {
-			if (!bt[j]) {
-				kfree(fwreq);
-				return NULL;
-			}
+		if (!devinfo->n_board_types &&
+		    brcmf_pcie_alloc_board_types(devinfo)) {
+			kfree(fwreq);
+			return NULL;
 		}
+
+		for (i = 0; i < devinfo->n_board_types; i++)
+			bt[i] = devinfo->board_types[i];
+		bt[i] = devinfo->settings->board_type;
 	} else {
 		brcmf_dbg(PCIE, "Board: %s\n", devinfo->settings->board_type);
 		fwreq->board_types[0] = devinfo->settings->board_type;
@@ -2991,6 +3017,7 @@ fail:
 		brcmf_chip_detach(devinfo->ci);
 	if (devinfo->settings)
 		brcmf_release_module_param(devinfo->settings);
+	brcmf_pcie_free_board_types(devinfo);
 	kfree(pcie_bus_dev);
 	kfree(devinfo);
 	return ret;
@@ -3043,6 +3070,7 @@ brcmf_pcie_remove(struct pci_dev *pdev)
 	if (devinfo->settings)
 		brcmf_release_module_param(devinfo->settings);
 
+	brcmf_pcie_free_board_types(devinfo);
 	kfree(devinfo);
 	dev_set_drvdata(&pdev->dev, NULL);
 }

---
base-commit: 18d0bedbb5f0538396cb7f763ed9cd1dd69c5b23
change-id: 20261129-s2p-d63-ce0a8d5797f9

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

