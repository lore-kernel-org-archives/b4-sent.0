From: Weidong Wang <weidongw@illinois.edu>
Date: Thu, 17 Dec 2026 15:29:47 -0600
Subject: [PATCH wireless] wifi: rt2x00usb: Do not free the skb when TX
 padding fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-kbug-l2884-v1-1-b5cfd44e850d@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAEpUJGsC/yWMQQ6CMBQFr0Le2iZtNVC9imEB9RW/EjT9oiaEu
 1t1OZnMLFBmoeJQLch8isptKuA2FeK5mwYaORWGt7523jXm2s+DGX0IO1OnfbJNFxi3FiW4ZyZ
 5/2ZHvCRzpCrav9G5vzA+vi+s6wclwHXneAAAAA==
X-Change-ID: 20261217-kbug-l2884-6f9f07a8ec30
To: Stanislaw Gruszka <stf_xl@wp.pl>
Cc: linux-wireless@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797542986; l=2019;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=eqTDh9AG0CG3gMoFNJvAwvNd9vi6YN+5OaFte4LusZs=;
 b=x9iaeQKktzneKCeCEKDo5uSqp2Qs9Vu/BHTDgWhIR8nepmu7YShiEozcXua55z7dmkhOEpUvI
 cUaIB0X2LzdBW3/cKdMcnP94q8SQEwM0vBlNa+XsMG9qMpjkbc739l0
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rt2x00usb_kick_tx_entry() pads the skb with skb_padto(), which frees
the skb when the allocation fails. The entry is then completed with
ENTRY_DATA_IO_FAILED while entry->skb still points to it, so the TX
done worker uses and frees the skb a second time.

Pad with __skb_pad() without freeing on error, so the TX done path
remains the only place that frees the skb.

Found by a static analysis tool.

Fixes: d823a50e55fa ("rt2x00usb: Zero USB padding before sending URB")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/wireless/ralink/rt2x00/rt2x00usb.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/wireless/ralink/rt2x00/rt2x00usb.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/ralink/rt2x00/rt2x00usb.c b/drivers/net/wireless/ralink/rt2x00/rt2x00usb.c
index c9fbc3710fd8..3e8c6867c34f 100644
--- a/drivers/net/wireless/ralink/rt2x00/rt2x00usb.c
+++ b/drivers/net/wireless/ralink/rt2x00/rt2x00usb.c
@@ -312,7 +312,13 @@ static bool rt2x00usb_kick_tx_entry(struct queue_entry *entry, void *data)
 	 */
 	length = rt2x00dev->ops->lib->get_tx_data_len(entry);
 
-	status = skb_padto(entry->skb, length);
+	/*
+	 * Do not let the padding free the skb on failure, the TX done
+	 * path still uses and frees entry->skb.
+	 */
+	status = 0;
+	if (entry->skb->len < length)
+		status = __skb_pad(entry->skb, length - entry->skb->len, false);
 	if (unlikely(status)) {
 		/* TODO: report something more appropriate than IO_FAILED. */
 		rt2x00_warn(rt2x00dev, "TX SKB padding error, out of memory\n");

---
base-commit: db76e4b3b62c3466ba829ce49da26324be6ae1f2
change-id: 20261217-kbug-l2884-6f9f07a8ec30

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

