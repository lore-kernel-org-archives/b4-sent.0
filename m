From: Oli Z <damnms@trustserv.de>
Date: Sun, 20 Dec 2026 14:15:08 +0100
Subject: [PATCH] gsupplicant: Allow WPA-EAP-SHA256 for IEEE 802.1X networks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-wpa-eap-sha256-v1-1-394b2dd6abf0@trustserv.de>
X-B4-Tracking: v=1; b=H4sIANvUJ2sC/x3MMQqAMAxA0atIZgNttB28ijhEjTZLLS2oIN7d4
 viG/x8oklUKDM0DWU4tesQK2zawBI67oK7VQIa8JTJ4JUbhhCUwOY/z4t3cWxbqBGqUsmx6/8N
 xet8P/u+aNGAAAAA=
X-Change-ID: 20261220-wpa-eap-sha256-bc65b41ae23e
To: connman@lists.linux.dev
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797772507; l=1455;
 i=damnms@trustserv.de; s=20261220; h=from:subject:message-id;
 bh=EYx2M/023R02QRQUNa3cDVYPQLD1fFZbUHYHY4BuVBo=;
 b=VfV2pqYukJYl92HyYFueMyQ7EJp+BvWQBIl85wALfbmJGjsaGGwejk8xOo45P8iWM2Bi8EhaS
 4CYBjoZ9dpxDszpXpBFCvyMpKM9fX/M1XNEsDRTYOXuPfsqNB3Y/Brv
X-Developer-Key: i=damnms@trustserv.de; a=ed25519;
 pk=5UoqXiBghNecDy0DFzDT2wLRa13Vzb1JkCBqMr58Hk0=
X-Endpoint-Received: by B4 Relay for damnms@trustserv.de/20261220 with auth_id=1937
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The scan code already maps an AP that offers only WPA-EAP-SHA256 to
IEEE 802.1X security, but the network is then handed to wpa_supplicant
with key_mgmt "WPA-EAP". wpa_supplicant finds no matching BSS, so
WPA3-Enterprise only APs can not be used.

Offer WPA-EAP-SHA256 in addition to WPA-EAP and set management frame
protection to optional, as already done for PSK and SAE networks.

---
Tested with ConnMan 2.0 and PEAP/MSCHAPv2 on RTL8852BE and RTL8852BS,
with APs offering WPA-EAP only, both, and WPA-EAP-SHA256 only.
---
 gsupplicant/supplicant.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/gsupplicant/supplicant.c b/gsupplicant/supplicant.c
index 5e2899536d76501836c295d69fbb20fab073f29b..b0f84086b0bc46d8b547450d9e45d6aa85fb190d 100644
--- a/gsupplicant/supplicant.c
+++ b/gsupplicant/supplicant.c
@@ -4963,7 +4963,9 @@ static void add_network_security(DBusMessageIter *dict, GSupplicantSSID *ssid)
 		add_network_security_proto(dict, ssid);
 		break;
 	case G_SUPPLICANT_SECURITY_IEEE8021X:
-		key_mgmt = "WPA-EAP";
+		key_mgmt = "WPA-EAP WPA-EAP-SHA256";
+		ieee80211w = G_SUPPLICANT_MFP_OPTIONAL;
+		add_network_ieee80211w(dict, ssid, ieee80211w);
 		add_network_security_eap(dict, ssid);
 		add_network_security_ciphers(dict, ssid);
 		add_network_security_proto(dict, ssid);

---
base-commit: 9e46e4a021cd8566b942d1a72b41b14a0a58f506
change-id: 20261220-wpa-eap-sha256-bc65b41ae23e

