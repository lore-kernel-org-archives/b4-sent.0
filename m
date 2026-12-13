From: Joe <joe@sudmix.de>
Date: Sun, 13 Dec 2026 15:50:53 +0100
Subject: [PATCH v2 2/6] sae: treat an unverified AP Confirm as -ENOKEY
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-sae-ask-again-v2-v2-2-0867ff984377@sudmix.de>
References: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
In-Reply-To: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
To: iwd@lists.linux.dev
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797173485; l=1894;
 i=joe@sudmix.de; s=default; h=from:subject:message-id;
 bh=CXIFetrSBg/iYfqfVSLF4tgOlzl9DI0nPSDjtoJQBx0=;
 b=+gEYkc8N9iDQE2qaFaeXO3DeDm4ryCurExYJSF4xG3Oy6n3Bn7ITHDGVizyAFZeUIfVaFbcY8
 SZJrZrpQRJQAzJhLavEwfpnaghVMalVCCUO64yrBzki1xHDOJ9u4Svu
X-Developer-Key: i=joe@sudmix.de; a=ed25519;
 pk=vaX11uVm57me/1N8otNmzMMnsE+f0U3/Hi9TCPbnvZM=
X-Endpoint-Received: by B4 Relay for joe@sudmix.de/default with auth_id=1151
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An AP may send its Confirm without waiting for ours (hostapd with
sae_confirm_immediate=1). With a changed password its Confirm does not
verify on our side. The AP does reject our Confirm as well, but
mac80211 never passes that frame on: having the peer's Confirm, it
marks the authentication done when ours goes out
(ieee80211_mark_sta_auth() from ieee80211_mgd_auth()), and
ieee80211_rx_mgmt_auth() then drops further authentication frames.
sae_process_confirm() returned -EPROTO from sae_reject() for a
station, which says nothing about the password.

Return -ENOKEY in that case, as for a Confirm the AP rejected. An AP
(authenticator) still rejects the frame as before.

802.11 wants an unverified Confirm silently discarded in the Confirmed
state; as before, iwd bails out early here instead. Waiting would not
help on mac80211, which delivers no further authentication frames, so
the attempt would only end with the kernel's timeout.

On its own this changes nothing yet: netdev handles -ENOKEY like
-EPROTO for now.
---
 src/sae.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/src/sae.c b/src/sae.c
index 9afe80c..ee68712 100644
--- a/src/sae.c
+++ b/src/sae.c
@@ -878,6 +878,17 @@ static int sae_process_confirm(struct sae_sm *sm, const uint8_t *from,
 	 */
 	if (!sae_verify_confirm(sm, ptr)) {
 		l_error("SAE: Confirm could not be verified");
+
+		/*
+		 * As a station, the AP's Confirm does not verify when the AP
+		 * derived another key: most likely our password is wrong.
+		 * The AP's rejection of our own Confirm may never reach us,
+		 * because the kernel considers the authentication done once
+		 * both Confirms have been exchanged.
+		 */
+		if (!sm->handshake->authenticator)
+			return -ENOKEY;
+
 		return sae_reject(sm, SAE_STATE_CONFIRMED,
 					MMPDU_STATUS_CODE_UNSPECIFIED);
 	}

-- 
2.53.0

