From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 07 Dec 2026 17:25:28 +0800
Subject: [PATCH wireless 4/4] wifi: nxpwifi: check the vendor TLV length in
 the BSS start event
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-nxpwifi-fw-lengths-v1-4-9204d8bafbe5@gmail.com>
References: <20261207-nxpwifi-fw-lengths-v1-0-9204d8bafbe5@gmail.com>
In-Reply-To: <20261207-nxpwifi-fw-lengths-v1-0-9204d8bafbe5@gmail.com>
To: Jeff Chen <jeff.chen_1@nxp.com>
Cc: linux-wireless@vger.kernel.org, 
 Francesco Dolcini <francesco@dolcini.it>, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796635524; l=1471;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=wByrfbtVjGb5XySpf7HpO7RVRW/NU1q0MpMC3cxM57U=;
 b=ZM54T4ohg1Vnb7HxVjKO6O2YsOS2WpyM0PuCyfjUGnnQjp0oMih5XshgTW2HOFMh9QNcCvDKF
 gWVBczGDwRQBSIjr2d4EiIUZV3DsuhQqvFLpqvqRDe8wUDqTBEBgo3s
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nxpwifi_check_uap_capabilities() reads every vendor specific TLV of
the BSS start event as a WMM parameter element without checking
tlv_len. For a TLV shorter than 24 bytes,
nxpwifi_wmm_setup_queue_priorities() reads the AC records from the
bytes that follow the TLV, up to 24 bytes past the end of the event.
The TX queue priorities then come from these bytes.

Skip vendor specific TLVs shorter than the 24-byte WMM parameter
element.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 73b01e57ed3e ("wifi: nxp: add nxpwifi driver for IW61x")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/nxp/nxpwifi/uap_event.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/net/wireless/nxp/nxpwifi/uap_event.c b/drivers/net/wireless/nxp/nxpwifi/uap_event.c
index 20b7b53db236..97dfd21dac11 100644
--- a/drivers/net/wireless/nxp/nxpwifi/uap_event.c
+++ b/drivers/net/wireless/nxp/nxpwifi/uap_event.c
@@ -203,6 +203,9 @@ nxpwifi_check_uap_capabilities(struct nxpwifi_private *priv,
 			break;
 
 		case WLAN_EID_VENDOR_SPECIFIC:
+			if (tlv_len + 2 < sizeof(struct ieee80211_wmm_param_ie))
+				break;
+
 			/*
 			 * Point the regular IEEE element 2 bytes into the NXP element
 			 * and setup the IEEE element type and length byte fields

-- 
2.34.1

