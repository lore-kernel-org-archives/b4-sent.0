From: Joe <joe@sudmix.de>
Date: Sat, 12 Dec 2026 14:08:17 +0100
Subject: [PATCH 1/3] sae: treat Challenge Failure on Confirm as -ENOKEY
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-sae-ask-again-v2-v1-1-01ca4caf2610@sudmix.de>
References: <20261212-sae-ask-again-v2-v1-0-01ca4caf2610@sudmix.de>
In-Reply-To: <20261212-sae-ask-again-v2-v1-0-01ca4caf2610@sudmix.de>
To: iwd@lists.linux.dev
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797080913; l=1154;
 i=joe@sudmix.de; s=default; h=from:subject:message-id;
 bh=sXGxQpc2CL5loKV1/f+slJxEa6Ft3VQmOZd/Nscrt4c=;
 b=eSr8pAvvq276lSmaMuB0E0Iw5d4o/p6brgs7/b+67GJRVFnilBGI5m/Yd0o+7otAnzeehG1eo
 Jslf1Z6YxShBBJ0tBtEFduJfIra2bN0ht09A225vyeXt1nkPiHmr5nS
X-Developer-Key: i=joe@sudmix.de; a=ed25519;
 pk=vaX11uVm57me/1N8otNmzMMnsE+f0U3/Hi9TCPbnvZM=
X-Endpoint-Received: by B4 Relay for joe@sudmix.de/default with auth_id=1151
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hostapd rejects a Confirm that does not verify with status 15
(Challenge Failure), and with status 1 (Unspecified Failure) only when
it has more than one password to try. Both mean that the passwords do
not match, but only the latter was mapped to -ENOKEY.
---
 src/sae.c | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/src/sae.c b/src/sae.c
index 9ffdf64..c2c0a7e 100644
--- a/src/sae.c
+++ b/src/sae.c
@@ -1236,8 +1236,13 @@ static int sae_verify_confirmed(struct sae_sm *sm, uint16_t trans,
 				l_ecc_curve_get_scalar_bytes(sm->curve));
 		size_t hash_len = l_checksum_digest_length(hash);
 
-		/* Most likely the password is wrong */
-		if (status == MMPDU_STATUS_CODE_UNSPECIFIED && len == 0)
+		/*
+		 * Most likely the password is wrong.  hostapd rejects a
+		 * Confirm that does not verify with Challenge Failure, or
+		 * with Unspecified Failure when it has more passwords to try.
+		 */
+		if ((status == MMPDU_STATUS_CODE_UNSPECIFIED && len == 0) ||
+				status == MMPDU_STATUS_CODE_CHALLENGE_FAILURE)
 			return -ENOKEY;
 
 		if (status != MMPDU_STATUS_CODE_SUCCESS)

-- 
2.53.0

