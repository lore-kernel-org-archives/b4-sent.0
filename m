From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 00:25:02 -0600
Subject: [PATCH RFC bpf-next] bpf: ringbuf: advance pending_pos lazily in
 __bpf_ringbuf_reserve()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20270102-bpf-ringbuf-lazy-pending-v1-1-610c058c12d7@gmail.com>
X-B4-Tracking: v=1; b=H4sIAD2YOGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDI3MDQwMj3aSCNN2izLz0pNI03ZzEqkrdgtS8FCBf19zUzDw5zcLEJC3RQAm
 ovaAoNS2zAmx0tFKQmzNIDKQ5L7WiRCm2thYA8jUSgXsAAAA=
To: andrii@kernel.org, ast@kernel.org, daniel@iogearbox.net
Cc: bpf@vger.kernel.org, martin.lau@linux.dev, eddyz87@gmail.com, 
 yonghong.song@linux.dev, linux-kernel@vger.kernel.org, song@kernel.org
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798871101; l=5941;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=WbfEg84VK7RDuKvJshUs9GPhZP9E3j/wuW+CdLuxQyA=;
 b=V3WVhGqDoVtCgE3/GtEkqSeFwnse7oBwooF+Tpwm7QSounmWgClsOi7u6imLqc/jcgxjkWEyI
 Fpx+kxOdZGzBCuFE+7m3uO/sapMVCMTE3Dicd6GLbk9d7x2ZIt1flav
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

To defend against forged userspace consumer_pos values overwriting
uncommitted BUSY records (CVE-2024-41009), __bpf_ringbuf_reserve()
currently walks every record between pending_pos and producer_pos inside
the IRQ-disabled global rb->spinlock on every single reservation:

1. In multi-producer workloads, pending_pos points to a record committed
   recently by another CPU, causing a remote cacheline miss on hdr->len
   while holding rb->spinlock with IRQs disabled.
2. If one producer stalls between reserve and submit while other CPUs
   fill the ring buffer, pending_pos freezes behind it; once that
   producer commits, the next reserver must scan up to ringbuf_size / 16
   headers inside the IRQ-disabled spinlock (O(N) latency cliff).
3. Full non-overwrite ring buffers scan pending_pos before rejecting on
   new_prod_pos - cons_pos > rb->mask.

Tighten the record length check to len > rb->mask (since len == mask + 1
can never satisfy new_prod_pos - pos <= rb->mask), fast-reject full
non-overwrite ring buffers on consumer_pos first, and advance
pending_pos lazily only when unlikely(new_prod_pos - pend_pos >
rb->mask).

Invariants preserved:
- CVE-2024-41009 safety: no reservation succeeds while
  new_prod_pos - pend_pos > rb->mask, so a forged consumer_pos can never
  overwrite any uncommitted BUSY record.
- Header validity: since len <= rb->mask, (prod_pos - pend_pos) + len >
  rb->mask strictly implies pend_pos < prod_pos, so pend_pos always
  points to an initialized, unoverwritten record header and the loop
  terminates no later than pend_pos == prod_pos.
- Overwrite mode: the existing overwrite_pos loop is kept intact because
  a failed large reservation can advance pending_pos past overwrite_pos
  before a subsequent smaller reservation succeeds.

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
Sending as RFC during the merge window; will resend non-RFC once
bpf-next reopens after v7.5-rc1.
---
 kernel/bpf/ringbuf.c | 68 ++++++++++++++++++++++------------------------------
 1 file changed, 29 insertions(+), 39 deletions(-)

diff --git a/kernel/bpf/ringbuf.c b/kernel/bpf/ringbuf.c
index f3c16a464..eed86584e 100644
--- a/kernel/bpf/ringbuf.c
+++ b/kernel/bpf/ringbuf.c
@@ -429,32 +429,6 @@ bpf_ringbuf_restore_from_rec(struct bpf_ringbuf_hdr *hdr)
 	return (void*)((addr & PAGE_MASK) - off);
 }
 
-static bool bpf_ringbuf_has_space(const struct bpf_ringbuf *rb,
-				  unsigned long new_prod_pos,
-				  unsigned long cons_pos,
-				  unsigned long pend_pos)
-{
-	/*
-	 * No space if oldest not yet committed record until the newest
-	 * record span more than (ringbuf_size - 1).
-	 */
-	if (new_prod_pos - pend_pos > rb->mask)
-		return false;
-
-	/* Ok, we have space in overwrite mode */
-	if (unlikely(rb->overwrite_mode))
-		return true;
-
-	/*
-	 * No space if producer position advances more than (ringbuf_size - 1)
-	 * ahead of consumer position when not in overwrite mode.
-	 */
-	if (new_prod_pos - cons_pos > rb->mask)
-		return false;
-
-	return true;
-}
-
 static u32 bpf_ringbuf_round_up_hdr_len(u32 hdr_len)
 {
 	hdr_len &= ~BPF_RINGBUF_DISCARD_BIT;
@@ -471,7 +445,7 @@ static void *__bpf_ringbuf_reserve(struct bpf_ringbuf *rb, u64 size)
 		return NULL;
 
 	len = round_up(size + BPF_RINGBUF_HDR_SZ, 8);
-	if (len > ringbuf_total_data_sz(rb))
+	if (len > rb->mask)
 		return NULL;
 
 	cons_pos = smp_load_acquire(&rb->consumer_pos);
@@ -479,24 +453,40 @@ static void *__bpf_ringbuf_reserve(struct bpf_ringbuf *rb, u64 size)
 	if (raw_res_spin_lock_irqsave(&rb->spinlock, flags))
 		return NULL;
 
-	pend_pos = rb->pending_pos;
 	prod_pos = rb->producer_pos;
 	new_prod_pos = prod_pos + len;
 
-	while (prod_pos - pend_pos > 0) {
-		hdr = (void *)rb->data + (pend_pos & rb->mask);
-		hdr_len = READ_ONCE(hdr->len);
-		if (hdr_len & BPF_RINGBUF_BUSY_BIT)
-			break;
-		pend_pos += bpf_ringbuf_round_up_hdr_len(hdr_len);
-	}
-	rb->pending_pos = pend_pos;
-
-	if (!bpf_ringbuf_has_space(rb, new_prod_pos, cons_pos, pend_pos)) {
+	/*
+	 * No space if producer position advances more than (ringbuf_size - 1)
+	 * ahead of consumer position when not in overwrite mode.
+	 */
+	if (!rb->overwrite_mode && new_prod_pos - cons_pos > rb->mask) {
 		raw_res_spin_unlock_irqrestore(&rb->spinlock, flags);
 		return NULL;
 	}
 
+	/*
+	 * Lazily advance pending_pos only when the new reservation would wrap
+	 * past the oldest potentially uncommitted record. Because len <= rb->mask,
+	 * new_prod_pos - pend_pos > rb->mask implies pend_pos < prod_pos, so
+	 * pend_pos always addresses an existing record header.
+	 */
+	pend_pos = rb->pending_pos;
+	if (unlikely(new_prod_pos - pend_pos > rb->mask)) {
+		do {
+			hdr = (void *)rb->data + (pend_pos & rb->mask);
+			hdr_len = READ_ONCE(hdr->len);
+			if (hdr_len & BPF_RINGBUF_BUSY_BIT) {
+				rb->pending_pos = pend_pos;
+				raw_res_spin_unlock_irqrestore(&rb->spinlock,
+							       flags);
+				return NULL;
+			}
+			pend_pos += bpf_ringbuf_round_up_hdr_len(hdr_len);
+		} while (new_prod_pos - pend_pos > rb->mask);
+		rb->pending_pos = pend_pos;
+	}
+
 	/*
 	 * In overwrite mode, advance overwrite_pos when the ring buffer is full.
 	 * The key points are to stay on record boundaries and consume enough records
@@ -508,7 +498,7 @@ static void *__bpf_ringbuf_reserve(struct bpf_ringbuf *rb, u64 size)
 			hdr = (void *)rb->data + (over_pos & rb->mask);
 			hdr_len = READ_ONCE(hdr->len);
 			/*
-			 * The bpf_ringbuf_has_space() check above ensures we won’t
+			 * The pending_pos check above ensures we won't
 			 * step over a record currently being worked on by another
 			 * producer.
 			 */

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-bpf-ringbuf-lazy-pending-7567cf844fa0

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

