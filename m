From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Thu, 03 Dec 2026 04:15:09 -0500
Subject: [PATCH net v3 7/7] net/smc: skip the urgent byte when it is the
 next unread byte
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-b4-disp-ba1ad55e-v3-7-6834ff90c5d0@proton.me>
References: <20261203-b4-disp-ba1ad55e-v3-0-6834ff90c5d0@proton.me>
In-Reply-To: <20261203-b4-disp-ba1ad55e-v3-0-6834ff90c5d0@proton.me>
To: Eric Dumazet <edumazet@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 "David S. Miller" <davem@davemloft.net>, Jakub Kicinski <kuba@kernel.org>, 
 Mahanta Jambigi <mjambigi@linux.ibm.com>, 
 Sidraya Jayagond <sidraya@linux.ibm.com>, 
 "D. Wythe" <alibuda@linux.alibaba.com>, 
 Willem de Bruijn <willemb@google.com>, Dust Li <dust.li@linux.alibaba.com>
Cc: Wen Gu <guwen@linux.alibaba.com>, 
 Guangguan Wang <guangguan.wang@linux.alibaba.com>, 
 Tony Lu <tonylu@linux.alibaba.com>, Ursula Braun <ubraun@linux.ibm.com>, 
 linux-rdma@vger.kernel.org, linux-s390@vger.kernel.org, 
 Hidayath Khan <hidayath@linux.ibm.com>, Simon Horman <horms@kernel.org>, 
 Wenjia Zhang <wenjia@linux.ibm.com>, linux-kernel@vger.kernel.org, 
 Stefan Raspl <raspl@linux.ibm.com>, netdev@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796289302; l=2679;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=Ig6S9hD/OxH7CBPfPSVhol4mmZdvB2DPfR8traa6on8=;
 b=e/WdW4WKmaV8NBX/jCispwaD9yNybYgKsTbt2r9CjGJO6R/gJJN8Qc4JDO8Z2739P1Zu4twzx
 rSnMVVksY9aCCPlMIcrrkFACT8x8lZfwMbYt2AzdOUewzXzVhIqPZ34
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

recv(MSG_OOB) returns the urgent byte and relies on
smc_rx_update_consumer() to skip the byte's place in the RMB.
recv(MSG_OOB) asks for that skip by setting urg_rx_skip_pend, but only
when there is unread data in front of the byte. When the urgent byte is
the next unread byte, e.g. after a one-byte send(MSG_OOB) to a reader
that has read everything else, no skip is pending and urg_state is
SMC_URG_READ: the byte is never skipped, and the sender, which waits
for its urgent data to be consumed, stalls on its next send(). A
zero-length recv(MSG_OOB) consumes the byte as well, but neither sets
urg_rx_skip_pend nor calls smc_rx_update_consumer().

Set urg_rx_skip_pend whenever the reader has not passed the urgent
byte, and call smc_rx_update_consumer() for any length.

Fixes: de8474eb9d50 ("net/smc: urgent data support")
Suggested-by: Sidraya Jayagond <sidraya@linux.ibm.com>
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
 net/smc/smc_rx.c | 24 +++++++++++++-----------
 1 file changed, 13 insertions(+), 11 deletions(-)

diff --git a/net/smc/smc_rx.c b/net/smc/smc_rx.c
index 2680b91e882b..579ee008900c 100644
--- a/net/smc/smc_rx.c
+++ b/net/smc/smc_rx.c
@@ -342,12 +342,14 @@ static int smc_rx_recv_urg(struct smc_sock *smc, struct msghdr *msg, int len,
 	valid = conn->urg_state == SMC_URG_VALID;
 	if (valid) {
 		byte = conn->urg_rx_byte;
-		if (len > 0) {
-			smc_curs_copy(&cons, &conn->local_tx_ctrl.cons, conn);
-			if (smc_curs_sdiff(conn->rmb_desc->len, &cons,
-					   &conn->urg_curs) > 1)
-				conn->urg_rx_skip_pend = true;
-		}
+		/* The reader has not passed the urgent byte: have
+		 * smc_rx_update_consumer() skip it once it is the next
+		 * unread byte.
+		 */
+		smc_curs_copy(&cons, &conn->local_tx_ctrl.cons, conn);
+		if (smc_curs_sdiff(conn->rmb_desc->len, &cons,
+				   &conn->urg_curs) > 0)
+			conn->urg_rx_skip_pend = true;
 		if (!(flags & MSG_PEEK))
 			conn->urg_state = SMC_URG_READ;
 	}
@@ -362,14 +364,14 @@ static int smc_rx_recv_urg(struct smc_sock *smc, struct msghdr *msg, int len,
 		if (!(flags & MSG_TRUNC))
 			rc = memcpy_to_msg(msg, &byte, 1);
 		len = 1;
-		/* Urgent Byte was already accounted for, but trigger
-		 * skipping the urgent byte in non-inline case
-		 */
-		if (!(flags & MSG_PEEK))
-			smc_rx_update_consumer(smc, cons, 0);
 	} else {
 		msg->msg_flags |= MSG_TRUNC;
 	}
+	/* Urgent Byte was already accounted for, but trigger
+	 * skipping the urgent byte in non-inline case
+	 */
+	if (!(flags & MSG_PEEK))
+		smc_rx_update_consumer(smc, cons, 0);
 
 	return rc ? -EFAULT : len;
 }

-- 
2.56.1

