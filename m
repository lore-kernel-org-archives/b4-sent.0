From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Sat, 12 Dec 2026 11:18:58 +0700
Subject: [PATCH net] net: pktgen: fix overflow of pps and IMIX bps in
 show_results()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-kbug-l1941-v1-1-95ef3442ce5e@gmail.com>
X-B4-Tracking: v=1; b=H4sIADHLHGsC/yWMwQqDMBAFf0Xe2UB3iRb7K+Kh6sZulVQSLYL47
 8b2OAMzO6IElYhHtiPIV6N+fALKM3Svpx/EaJ8YfOOSmNiM7TqYiSpL5m5dYXtyXHGJFMxBnG6
 /WQ0vC5q/jGv7lm65NjiOE6L+SdBzAAAA
X-Change-ID: 20261212-kbug-l1941-74f54d1f2926
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Stephen Hemminger <stephen@networkplumber.org>, 
 Nick Richardson <richardsonnick@google.com>, netdev@vger.kernel.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797049137; l=3350;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=YveqjRBlNa3FswEh80VjRnskflhIEsTOJxWIAc8J114=;
 b=/Ud1+2C6Hp/wFOHLI8T99nXKCi5xAuidedgU2EX1XHg02Ope+WJrSCNVlHHxF7zahI2TUDE2T
 SEuciFvXr+xBLdEYSzw5CKusjWI9A9CN71Xb4REsgoS4SjOnMzGw5jO
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=qep3A1lIz9kbrRbJzMKJBUqwrN9O7QoQUSno6aVko3g=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261210 with auth_id=1820
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

show_results() multiplies by NSEC_PER_SEC in 64 bits before dividing by
the elapsed time. The IMIX bps product wraps after about 2.3 GB, so
nearly every IMIX run prints a wrong Mb/sec and bps. The pps product
wraps after about 1.8e10 packets.

Use mul_u64_u64_div_u64() for both. Also clear the IMIX packet counts
with the other counters at start. They were never cleared, so the IMIX
bps included bytes from earlier runs. On x86-64, mul_u64_u64_div_u64()
raises a divide error when the quotient does not fit in 64 bits. Counts
left from earlier runs divided by a short elapsed time could hit that.
With the counts cleared, the quotient is bounded by the real rate of
the run.

Confirmed and tested in an x86_64 KVM guest with pktgen on a dummy
device, by comparing the printed rates with the packet count,
imix_size_counts and elapsed time that pktgen prints. Before the
patch, an IMIX run of 20000000 packets, 6986297640 bytes in 12.97 s,
printed 42Mb/sec instead of about 4309. A count 0 run stopped after
20018514599 packets in 2040.6 s printed 770261pps instead of
about 9810275. With the patch, the same runs print matching rates and
imix_size_counts resets to zero at each start.

Found by a static analysis tool.

Fixes: fd29cf726210 ("pktgen: convert to use ktime_t")
Fixes: 769afb3fda06 ("pktgen: Add output for imix results")
Cc: Stephen Hemminger <stephen@networkplumber.org>
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): net/core/pktgen.o; no
  new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 net/core/pktgen.c | 11 ++++++++---
 1 file changed, 8 insertions(+), 3 deletions(-)

diff --git a/net/core/pktgen.c b/net/core/pktgen.c
index d63eeadddfcc..58ed2b149045 100644
--- a/net/core/pktgen.c
+++ b/net/core/pktgen.c
@@ -3194,11 +3194,15 @@ static struct sk_buff *fill_packet(struct net_device *odev,
 
 static void pktgen_clear_counters(struct pktgen_dev *pkt_dev)
 {
+	int i;
+
 	pkt_dev->seq_num = 1;
 	pkt_dev->idle_acc = 0;
 	pkt_dev->sofar = 0;
 	pkt_dev->tx_bytes = 0;
 	pkt_dev->errors = 0;
+	for (i = 0; i < MAX_IMIX_ENTRIES; i++)
+		pkt_dev->imix_entries[i].count_so_far = 0;
 }
 
 /* Set up structure for sending pkts, clear counters */
@@ -3354,8 +3358,8 @@ static void show_results(struct pktgen_dev *pkt_dev, int nr_frags)
 		     (unsigned long long)pkt_dev->sofar,
 		     pkt_dev->cur_pkt_size, nr_frags);
 
-	pps = div64_u64(pkt_dev->sofar * NSEC_PER_SEC,
-			ktime_to_ns(elapsed));
+	pps = mul_u64_u64_div_u64(pkt_dev->sofar, NSEC_PER_SEC,
+				  ktime_to_ns(elapsed));
 
 	if (pkt_dev->n_imix_entries > 0) {
 		int i;
@@ -3366,7 +3370,8 @@ static void show_results(struct pktgen_dev *pkt_dev, int nr_frags)
 			entry = &pkt_dev->imix_entries[i];
 			bps += entry->size * entry->count_so_far;
 		}
-		bps = div64_u64(bps * 8 * NSEC_PER_SEC, ktime_to_ns(elapsed));
+		bps = mul_u64_u64_div_u64(bps * 8, NSEC_PER_SEC,
+					  ktime_to_ns(elapsed));
 	} else {
 		bps = pps * 8 * pkt_dev->cur_pkt_size;
 	}

---
base-commit: 035e8551018552be3eb2fd78c886a0f09d24363e
change-id: 20261212-kbug-l1941-74f54d1f2926

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

