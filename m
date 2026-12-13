From: Joe <joe@sudmix.de>
Date: Sun, 13 Dec 2026 15:50:55 +0100
Subject: [PATCH v2 4/6] unit: check SAE results for a wrong password
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-sae-ask-again-v2-v2-4-0867ff984377@sudmix.de>
References: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
In-Reply-To: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
To: iwd@lists.linux.dev
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797173485; l=2913;
 i=joe@sudmix.de; s=default; h=from:subject:message-id;
 bh=T/XzNI/srdIhwZ0YU4SinzhyDZzScqt8kdp6/rwcPw4=;
 b=EMvNYDGx1n8lYCZsSHhmAUNxpncQ1WJDvpCk9vjZFcEi+TmZy5bNC9H64cJk5JO4QVjqogpjp
 vD3DczLqqlmB+ozvkIAWL0BHzb9yjSusrk0CS9I13od2QarDeV9nwu0
X-Developer-Key: i=joe@sudmix.de; a=ed25519;
 pk=vaX11uVm57me/1N8otNmzMMnsE+f0U3/Hi9TCPbnvZM=
X-Endpoint-Received: by B4 Relay for joe@sudmix.de/default with auth_id=1151
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

test_bad_confirm ignored what the station returned for a Confirm that
does not verify; it is -ENOKEY now. Its check of td2->status was
always true (the status is never written) and is replaced by checking
that no association followed. Add a test for a Confirm the AP rejects
with Challenge Failure or Unspecified Failure.
---
 unit/test-sae.c | 44 +++++++++++++++++++++++++++++++++++++++++---
 1 file changed, 41 insertions(+), 3 deletions(-)

diff --git a/unit/test-sae.c b/unit/test-sae.c
index 00ac5b3..fe525dd 100644
--- a/unit/test-sae.c
+++ b/unit/test-sae.c
@@ -456,10 +456,13 @@ static void test_bad_confirm(const void *arg)
 	td1->tx_packet[10] = ~td1->tx_packet[10];
 	frame_len = setup_auth_frame(frame, spa, 2, 0, td1->tx_packet + 4,
 					td1->tx_packet_len - 4);
-	ap2->rx_authenticate(ap2, (uint8_t *)frame, frame_len);
+
+	/* a station takes a Confirm that does not verify as a wrong key */
+	assert(ap2->rx_authenticate(ap2, (uint8_t *)frame, frame_len) ==
+					-ENOKEY);
 
 	assert(td1->tx_assoc_called);
-	assert(td2->status != 0);
+	assert(!td2->tx_assoc_called);
 
 	handshake_state_unref(hs1);
 	handshake_state_unref(hs2);
@@ -467,11 +470,45 @@ static void test_bad_confirm(const void *arg)
 	ap1->free(ap1);
 	ap2->free(ap2);
 
-	/* sm2 gets freed by sae since it failed */
 	l_free(td1);
 	l_free(td2);
 }
 
+static void test_confirm_rejected(const void *arg)
+{
+	static const uint16_t statuses[] = {
+		MMPDU_STATUS_CODE_CHALLENGE_FAILURE,
+		MMPDU_STATUS_CODE_UNSPECIFIED,
+	};
+	struct authenticate_frame *frame = alloca(
+					sizeof(struct authenticate_frame) +
+					sizeof(aa_commit));
+	unsigned int i;
+
+	for (i = 0; i < L_ARRAY_SIZE(statuses); i++) {
+		struct test_data *td = l_new(struct test_data, 1);
+		struct auth_proto *ap = test_initialize(td);
+		size_t len;
+
+		len = setup_auth_frame(frame, aa, 1, 0, aa_commit,
+					sizeof(aa_commit));
+
+		assert(auth_proto_rx_authenticate(ap, (uint8_t *)frame,
+							len) == 0);
+		assert(td->confirm_success);
+
+		/* the AP rejects our Confirm: most likely a wrong password */
+		len = setup_auth_frame(frame, aa, 2, statuses[i], NULL, 0);
+
+		assert(auth_proto_rx_authenticate(ap, (uint8_t *)frame,
+							len) == -ENOKEY);
+		assert(!td->tx_assoc_called);
+
+		test_destruct(td);
+		auth_proto_free(ap);
+	}
+}
+
 static void test_confirm_after_accept(const void *arg)
 {
 	struct auth_proto *ap1;
@@ -892,6 +929,7 @@ int main(int argc, char *argv[])
 	add_test("SAE malformed confirm", test_malformed_confirm);
 	add_test("SAE bad group", test_bad_group);
 	add_test("SAE bad confirm", test_bad_confirm);
+	add_test("SAE confirm rejected", test_confirm_rejected);
 	add_test("SAE confirm after accept", test_confirm_after_accept);
 	add_test("SAE end-to-end", test_end_to_end);
 	add_test("SAE pt-pwe", test_pt_pwe);

-- 
2.53.0

