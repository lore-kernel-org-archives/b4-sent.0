From: =?utf-8?q?Petr_Krac=C3=ADk?= <petrkr@petrkr.net>
Date: Wed, 02 Dec 2026 00:18:58 +0100
Subject: [PATCH] usb: cdc-acm: Restore CAP_BRK functionality to CH9102
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261202-fix-ch9102-break-v1-1-ff254915e57d@petrkr.net>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM2w5AMBBEf0X2WZNWqMuviAetxZIgLSKR/rvFy
 2ROMnNu8OgIPVTRDQ5P8rQuDCqOwI7tMqCgjhkSmWjFIXq6hB1LxdU4bGeRG5sanRWpzDTwbXP
 Im09ZNz/7w0xo99cDITzEb9wFdAAAAA==
X-Change-ID: 20261202-fix-ch9102-break-7bc4b6584056
To: Oliver Neukum <oneukum@suse.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Marc Zyngier <maz@kernel.org>, linux-usb@vger.kernel.org, 
 stable@kernel.org, =?utf-8?q?Petr_Krac=C3=ADk?= <petrkr@petrkr.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1301; i=petrkr@petrkr.net;
 h=from:subject:message-id; bh=dgHrQOjtFoiiud4Nzrhdxhe0yKj1Xj4Q6lul7VA+Dsw=;
 b=owGbwMvMwCGcmL3AsYG1kZfxtFoSQzZ/6FMWjhkNU1u6nI2mp7PXFHx+yLbXkSk+8PmzF+f84
 n71eS7oKGVhEOZgkBVTZNm2Q3Pari7n+bOv1xjBzGFlAhnCwMUpABM585Dhf9mjuFt297Y4fdKc
 WLyq6aThnNOLo5fcu7/d2ezrCfaPwg0M/7M1NthYPY75eO9PRdLhQ2qn7wkKc3ivvrH9tYP+Uaf
 2xB0A
X-Developer-Key: i=petrkr@petrkr.net; a=openpgp;
 fpr=B6B82996BA8A439F9BD77C32616BA0418005810D
X-Endpoint-Received: by B4 Relay for petrkr@petrkr.net/default with auth_id=1672
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Like the CH343, the CH9102 (1a86:55d4) does not advertise
CAP_BRK. Apply the existing MISSING_CAP_BRK quirk to restore
communication with DS2480B 1-Wire adapters.

Tested successfully with DigiTemp and OWServer on Linux 6.12.117.

Fixes: 66aad7d8d3ec5 ("usb: cdc-acm: return correct error code on unsupported break")
Cc: stable@kernel.org

Signed-off-by: Petr Kracík <petrkr@petrkr.net>
---
 drivers/usb/class/cdc-acm.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/usb/class/cdc-acm.c b/drivers/usb/class/cdc-acm.c
index 4a0c7806fc0b..bae3b737dd59 100644
--- a/drivers/usb/class/cdc-acm.c
+++ b/drivers/usb/class/cdc-acm.c
@@ -2072,8 +2072,9 @@ static const struct usb_device_id acm_ids[] = {
 	.driver_info = IGNORE_DEVICE,
 	},
 
-	/* CH343 supports CAP_BRK, but doesn't advertise it */
+	/* CH343 and CH9102 support CAP_BRK, but don't advertise it */
 	{ USB_DEVICE(0x1a86, 0x55d3), .driver_info = MISSING_CAP_BRK, },
+	{ USB_DEVICE(0x1a86, 0x55d4), .driver_info = MISSING_CAP_BRK, },
 
 	/*
 	 * Lenovo Yoga Book 9 14IAH10 (83KJ) — INGENIC 17EF:6161 touchscreen

---
base-commit: 693c2e04e3f1d4c59af236e1211b7b8cb165a790
change-id: 20261202-fix-ch9102-break-7bc4b6584056

Best regards,
--  
Petr Kracík <petrkr@petrkr.net>

