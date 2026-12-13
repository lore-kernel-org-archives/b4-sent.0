From: Joe <joe@sudmix.de>
Date: Sun, 13 Dec 2026 15:50:54 +0100
Subject: [PATCH v2 3/6] netdev: handle SAE -ENOKEY as a handshake failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-sae-ask-again-v2-v2-3-0867ff984377@sudmix.de>
References: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
In-Reply-To: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
To: iwd@lists.linux.dev
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797173485; l=2474;
 i=joe@sudmix.de; s=default; h=from:subject:message-id;
 bh=9OQEP2RvYsHukVMTVr+1VvUl599f3Tp0AN6TdlwLZ48=;
 b=OmnJtZwR+Sz9D/JR6gFXdBihGNBZd89yKla/TTQKHJLMYfbzehQHlWK/kHgPhe+UGSfkFaAKD
 PODBR3eVdQGCr4VMGJbRVYvzB7jFc4YMUZCQKl3Bcqw7M+zGoECriR1
X-Developer-Key: i=joe@sudmix.de; a=ed25519;
 pk=vaX11uVm57me/1N8otNmzMMnsE+f0U3/Hi9TCPbnvZM=
X-Endpoint-Received: by B4 Relay for joe@sudmix.de/default with auth_id=1151
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the password of a known WPA3 network has changed on the AP, SAE
now returns -ENOKEY: the AP rejected our Confirm, or its own Confirm
did not verify. This was reported as an authentication or association
failure, so station did not set ask_passphrase and every later
Connect() used the saved passphrase again without asking the agent.
The user could not enter the new password without forgetting the
network first.

Report it like a failed 4-Way handshake instead, so that the next
Connect() asks the agent, as it does for WPA2-PSK. Autoconnect does
not set ask_passphrase and is unchanged. Rejections for other reasons,
such as an AP without room for another station, happen before the
Confirm and are not affected. This covers SAE done by iwd through
CMD_AUTHENTICATE; with external auth or SAE offload the firmware's
connect failure is reported as before.

A forged rejection or Confirm can now make the next Connect() ask for
the passphrase, where before it only failed the connection. The same
is already possible with a forged Deauthenticate with reason 4-Way
Handshake Timeout during the handshake, and SAE does not reveal the
password to the peer. An AP that derives the key wrongly because of a
bug would also lead to a prompt instead of a plain failure.
---
 src/netdev.c | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)

diff --git a/src/netdev.c b/src/netdev.c
index e639a1f..6e3dbb9 100644
--- a/src/netdev.c
+++ b/src/netdev.c
@@ -3179,6 +3179,26 @@ static void netdev_authenticate_event(struct l_genl_msg *msg,
 		if (ret > 0)
 			status_code = (uint16_t)ret;
 
+		/*
+		 * The password is most likely wrong: the AP rejected our SAE
+		 * Confirm, or its own Confirm did not verify.  Fail as a wrong
+		 * PSK fails the 4-Way handshake, so that the passphrase is
+		 * asked for again instead of the saved one being retried.
+		 * After the AP's Confirm (status 0) the kernel considers the
+		 * authentication done: deauthenticate to drop that state.
+		 */
+		if (ret == -ENOKEY) {
+			if (retry)
+				netdev_deauth_and_fail_connection(netdev,
+						NETDEV_RESULT_HANDSHAKE_FAILED,
+						MMPDU_REASON_CODE_UNSPECIFIED);
+			else
+				netdev_connect_failed(netdev,
+						NETDEV_RESULT_HANDSHAKE_FAILED,
+						MMPDU_REASON_CODE_UNSPECIFIED);
+			return;
+		}
+
 		/*
 		 * We have encountered a fatal error, if the kernel wants
 		 * to keep retrying, tell it to stop

-- 
2.53.0

