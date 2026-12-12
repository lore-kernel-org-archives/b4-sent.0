From: Joe <joe@sudmix.de>
Date: Sat, 12 Dec 2026 14:08:18 +0100
Subject: [PATCH 2/3] netdev: handle SAE -ENOKEY as a handshake failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-sae-ask-again-v2-v1-2-01ca4caf2610@sudmix.de>
References: <20261212-sae-ask-again-v2-v1-0-01ca4caf2610@sudmix.de>
In-Reply-To: <20261212-sae-ask-again-v2-v1-0-01ca4caf2610@sudmix.de>
To: iwd@lists.linux.dev
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797080913; l=1428;
 i=joe@sudmix.de; s=default; h=from:subject:message-id;
 bh=jmPhgC3m/zKJ+R1UTLF+AGaMDKNnO0UviF3m4SslyDQ=;
 b=h0BxieH8/GYTo0M6tHZDivv/bOzgoNDdHhIzPjSrwe18XwmmnuWPvSBp1RQF23BJdAjimuX6r
 +jdtY2XvgZ9BptbDFjJJMTaxSOGVU6agP30B50L55Fz0AePTVZGFFTt
X-Developer-Key: i=joe@sudmix.de; a=ed25519;
 pk=vaX11uVm57me/1N8otNmzMMnsE+f0U3/Hi9TCPbnvZM=
X-Endpoint-Received: by B4 Relay for joe@sudmix.de/default with auth_id=1151
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the password of a known network has changed on the AP, the AP
rejects our SAE Confirm. This was reported as an authentication
failure, so station did not set ask_passphrase and every later
Connect() used the saved passphrase again without asking the agent.
The user could not enter the new password without forgetting the
network first.

Report it like a failed 4-Way handshake instead, so that the next
Connect() asks the agent, as it does for WPA2-PSK. Autoconnect does
not set ask_passphrase and is unchanged. Rejections for other reasons,
such as an AP without room for another station, happen before the
Confirm and are not affected.
---
 src/netdev.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/src/netdev.c b/src/netdev.c
index e639a1f..7d831db 100644
--- a/src/netdev.c
+++ b/src/netdev.c
@@ -3189,6 +3189,19 @@ static void netdev_authenticate_event(struct l_genl_msg *msg,
 					MMPDU_STATUS_CODE_UNSPECIFIED);
 			return;
 		}
+
+		/*
+		 * The AP rejected our SAE Confirm: the password is most likely
+		 * wrong.  Fail as a wrong PSK fails the 4-Way handshake, so
+		 * that the passphrase is asked for again instead of the saved
+		 * one being retried.
+		 */
+		if (ret == -ENOKEY) {
+			netdev_connect_failed(netdev,
+					NETDEV_RESULT_HANDSHAKE_FAILED,
+					MMPDU_REASON_CODE_UNSPECIFIED);
+			return;
+		}
 	}
 
 auth_error:

-- 
2.53.0

