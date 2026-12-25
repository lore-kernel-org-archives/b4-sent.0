From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 25 Dec 2026 17:34:57 +0000
Subject: [PATCH rdma-next v2 2/4] RDMA/siw: Check mpa_len before switching
 the receive context
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-siw-reject-hdr-v2-2-f1aee2357498@jamessawyer.co.uk>
References: <20261225-siw-reject-hdr-v2-0-f1aee2357498@jamessawyer.co.uk>
In-Reply-To: <20261225-siw-reject-hdr-v2-0-f1aee2357498@jamessawyer.co.uk>
To: Bernard Metzler <bernard.metzler@linux.dev>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: Michael Bommarito <michael.bommarito@gmail.com>, 
 linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798220098; l=3089;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=KcyQoUADkHREuMxZHv6WskfmhxHPYFWIAVip8+rvS6U=;
 b=epDLeip8AfFG1kBb3/prmP79ghv+r5b86ZIKaBQA586U4u+SZwOOLCXo0Ig3sBIqobVHhv38r
 UG7DAZ2cGOaCkHAWJLGf9cnaSbmNhWwOWU1j/6xkMUGXJwuRBGBUox5
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

siw_get_hdr() rejects a too short mpa_len after set_rx_fpdu_context()
but before the check for intersecting messages. An unfinished message
of the same type is then completed with the opcode of the rejected
header.

A peer can complete one RDMA READ, send two WRITE segments without the
LAST flag to the sink of another READ, then a READ RESPONSE header with
a short mpa_len. siw_rdmap_complete() handles the WRITE as a READ and
completes the stale SQE of the first READ again. With nvmet-rdma this
is a use-after-free and a double free under KASAN, also with the
previous patch applied.

Do the check with the other header checks, before the receive context
changes. The opcode and mpa_len are already present at that point.

This issue was found and the fix written with AI assistance (Claude).

Fixes: 0ce1bc9e46ec ("RDMA/siw: Reject MPA FPDU length underflow before signed receive math")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 drivers/infiniband/sw/siw/siw_qp_rx.c | 29 ++++++++++++++---------------
 1 file changed, 14 insertions(+), 15 deletions(-)

diff --git a/drivers/infiniband/sw/siw/siw_qp_rx.c b/drivers/infiniband/sw/siw/siw_qp_rx.c
index d4a680322471..2aba075d70d1 100644
--- a/drivers/infiniband/sw/siw/siw_qp_rx.c
+++ b/drivers/infiniband/sw/siw/siw_qp_rx.c
@@ -1072,6 +1072,20 @@ static int siw_get_hdr(struct siw_rx_stream *srx)
 					   RDMAP_ECODE_OPCODE, 0);
 			return -EINVAL;
 		}
+		/*
+		 * Peer-controlled mpa_len must not underflow srx->fpdu_part_rem
+		 * in siw_tcp_rx_data(); a negative value flows as a signed copy
+		 * length into siw_check_mem() and skb_copy_bits().
+		 */
+		if (unlikely(be16_to_cpu(c_hdr->mpa_len) + MPA_HDR_SIZE <
+			     iwarp_pktinfo[opcode].hdr_len)) {
+			pr_warn_ratelimited("siw: short mpa_len %u for opcode %u (hdr_len %u)\n",
+					    be16_to_cpu(c_hdr->mpa_len), opcode,
+					    iwarp_pktinfo[opcode].hdr_len);
+			siw_init_terminate(rx_qp(srx), TERM_ERROR_LAYER_LLP,
+					   LLP_ETYPE_MPA, LLP_ECODE_FPDU_START, 0);
+			return -EINVAL;
+		}
 		siw_dbg_qp(rx_qp(srx), "new header, opcode %u\n", opcode);
 	} else {
 		opcode = __rdmap_get_opcode(c_hdr);
@@ -1099,21 +1113,6 @@ static int siw_get_hdr(struct siw_rx_stream *srx)
 			return -EAGAIN;
 	}
 
-	/*
-	 * Peer-controlled mpa_len must not underflow srx->fpdu_part_rem
-	 * in siw_tcp_rx_data(); a negative value flows as a signed copy
-	 * length into siw_check_mem() and skb_copy_bits().
-	 */
-	if (unlikely(be16_to_cpu(c_hdr->mpa_len) + MPA_HDR_SIZE <
-		     iwarp_pktinfo[opcode].hdr_len)) {
-		pr_warn_ratelimited("siw: short mpa_len %u for opcode %u (hdr_len %u)\n",
-				    be16_to_cpu(c_hdr->mpa_len), opcode,
-				    iwarp_pktinfo[opcode].hdr_len);
-		siw_init_terminate(rx_qp(srx), TERM_ERROR_LAYER_LLP,
-				   LLP_ETYPE_MPA, LLP_ECODE_FPDU_START, 0);
-		return -EINVAL;
-	}
-
 	/*
 	 * DDP/RDMAP header receive completed. Check if the current
 	 * DDP segment starts a new RDMAP message or continues a previously

-- 
2.98.0

