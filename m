From: Joe <joe@sudmix.de>
Date: Sun, 13 Dec 2026 15:50:52 +0100
Subject: [PATCH v2 1/6] sae: treat Challenge Failure on Confirm as -ENOKEY
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-sae-ask-again-v2-v2-1-0867ff984377@sudmix.de>
References: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
In-Reply-To: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
To: iwd@lists.linux.dev
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797173485; l=1352;
 i=joe@sudmix.de; s=default; h=from:subject:message-id;
 bh=xaHmgqmyDHNiuQpZrmQwWqxF+myFg0VbL2sdv64MwHM=;
 b=WCA5GfLZZqSwRmHsKaDcI2P8khhD2GaqETEfHSQhEttIH/v32awWUUuHpZDxZErj5pGJmzeDg
 ZzlsfClMxBeB/B1Fo31y70VBsxsMom5HDSnHlg21GKKXLES8f8t35KD
X-Developer-Key: i=joe@sudmix.de; a=ed25519;
 pk=vaX11uVm57me/1N8otNmzMMnsE+f0U3/Hi9TCPbnvZM=
X-Endpoint-Received: by B4 Relay for joe@sudmix.de/default with auth_id=1151
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hostapd rejects a Confirm that does not verify with status 15
(Challenge Failure), and with status 1 (Unspecified Failure) only when
sae_track_password is set and the station's password is tracked
(sae_password_track_fail() in src/ap/ieee802_11.c). Both mean that the
passwords do not match, but only the latter was mapped to -ENOKEY.

On its own this changes nothing yet: netdev handles -ENOKEY like
-EPROTO for now.
---
 src/sae.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/src/sae.c b/src/sae.c
index 9ffdf64..9afe80c 100644
--- a/src/sae.c
+++ b/src/sae.c
@@ -1236,8 +1236,14 @@ static int sae_verify_confirmed(struct sae_sm *sm, uint16_t trans,
 				l_ecc_curve_get_scalar_bytes(sm->curve));
 		size_t hash_len = l_checksum_digest_length(hash);
 
-		/* Most likely the password is wrong */
-		if (status == MMPDU_STATUS_CODE_UNSPECIFIED && len == 0)
+		/*
+		 * Most likely the password is wrong.  hostapd rejects a
+		 * Confirm that does not verify with Challenge Failure, or
+		 * with Unspecified Failure when it tracks passwords per
+		 * station (sae_track_password).
+		 */
+		if ((status == MMPDU_STATUS_CODE_UNSPECIFIED && len == 0) ||
+				status == MMPDU_STATUS_CODE_CHALLENGE_FAILURE)
 			return -ENOKEY;
 
 		if (status != MMPDU_STATUS_CODE_SUCCESS)

-- 
2.53.0

