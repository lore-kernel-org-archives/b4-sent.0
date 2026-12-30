From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Wed, 30 Dec 2026 12:37:50 -0600
Subject: [PATCH net v2 1/4] net: ipa: Reset the right slots of the filter
 tables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-ipa-four-fixes-v2-1-b62d77b7ea6a@gmail.com>
References: <20261230-ipa-four-fixes-v2-0-b62d77b7ea6a@gmail.com>
In-Reply-To: <20261230-ipa-four-fixes-v2-0-b62d77b7ea6a@gmail.com>
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Manivannan Sadhasivam <mani@kernel.org>, Philipp Weber <kernel@phwe.de>, 
 Amit Bashan <bsnmyt594@gmail.com>, netdev@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798655869; l=2301;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=g79Rzp8Kk+83bAGBA7gvHFOU+lBvd9dTGgu1Qa4/Oo0=;
 b=DybWc1eKKOcmr5yE+x5Yn0zlIAc1kHg8KfQjK6+8JIU5rvBY2j1iMjaulDRlj4ktKAU9xH592
 7m/hEeT6r3QAmWTnzrmwkXlBCB0CS4dIOBP0DqZ9XwnfqyMMw53IB08
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A filter table starts with a bitmap of the endpoints that support
filtering, followed by one slot for each bit set in it, in the order of
the endpoint IDs. ipa_filter_reset_table() passes the endpoint ID to
ipa_table_reset_add() where the index of the slot is needed. The two
differ unless the filtering endpoints are numbered from 0 without a gap,
which is not so for any supported version.

The function runs after the modem has crashed. The slots of the modem's
endpoints then keep pointing to rules in memory that the modem used to
manage, and unused entries are written instead. For IPA v5.0 and v5.5 the
write for endpoint 15 is past the end of the table: it replaces the
endpoint bitmap at the start of the next table, or the first entry of the
hashed IPv4 routing table, with the address of the zero rule.

Count the slots while walking the bitmap.

Found by reading the code.

Fixes: 2b9feef2b6c2 ("soc: qcom: ipa: filter and routing tables")
Cc: stable@vger.kernel.org
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/ipa/ipa_table.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/net/ipa/ipa_table.c b/drivers/net/ipa/ipa_table.c
index 4e4a3f8aa..1d83c65e9 100644
--- a/drivers/net/ipa/ipa_table.c
+++ b/drivers/net/ipa/ipa_table.c
@@ -236,6 +236,7 @@ ipa_filter_reset_table(struct ipa *ipa, bool hashed, bool ipv6, bool modem)
 	u64 ep_mask = ipa->filtered;
 	struct gsi_trans *trans;
 	enum gsi_ee_id ee_id;
+	u16 slot = 0;
 
 	trans = ipa_cmd_trans_alloc(ipa, hweight64(ep_mask));
 	if (!trans) {
@@ -245,7 +246,8 @@ ipa_filter_reset_table(struct ipa *ipa, bool hashed, bool ipv6, bool modem)
 	}
 
 	ee_id = modem ? GSI_EE_MODEM : GSI_EE_AP;
-	while (ep_mask) {
+	/* The table has one slot for each bit set in the endpoint bitmap */
+	for (; ep_mask; slot++) {
 		u32 endpoint_id = __ffs(ep_mask);
 		struct ipa_endpoint *endpoint;
 
@@ -255,7 +257,7 @@ ipa_filter_reset_table(struct ipa *ipa, bool hashed, bool ipv6, bool modem)
 		if (endpoint->ee_id != ee_id)
 			continue;
 
-		ipa_table_reset_add(trans, true, hashed, ipv6, endpoint_id, 1);
+		ipa_table_reset_add(trans, true, hashed, ipv6, slot, 1);
 	}
 
 	gsi_trans_commit_wait(trans);

-- 
2.43.0

