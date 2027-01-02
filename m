From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 00:24:36 -0600
Subject: [PATCH] futex: co-locate hash and ref in struct futex_mm_phash
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-futex-phash-colocate-v1-1-86f12ff0855c@gmail.com>
X-B4-Tracking: v=1; b=H4sIACOYOGsC/x2MQQqAIBAAvxJ7bsEkzPpKdDBbcyEytCKQ/p50H
 IaZDIkiU4KhyhDp5sRhL9DUFVhv9pWQl8IghexEIyS666QHD2+SRxu2YM1J2GulVbFdO2so6RH
 J8fNvx+l9P0xNxSdmAAAA
To: peterz@infradead.org, mingo@redhat.com, 
 Thomas Gleixner <tglx@kernel.org>
Cc: dvhart@infradead.org, dave@stgolabs.net, andrealmeid@igalia.com, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798871075; l=2028;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=s/1MUy1PDuhBypgqsNfOIxaJ6573QNC/BEpQM+4pWgw=;
 b=3hPWpSEcKAiNtWbE9JGuHdH20JzxtjARUeH2GAsTS45C8er0CayZbaw/7oSKkmn9eHkw9PKka
 5Cbwe0GdybqAIzT9qoVieZ6Fl1xfK2sk5jEcFnBT4y1u7exu7xvjz4A
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Every private futex lookup under CONFIG_FUTEX_PRIVATE_HASH reads both
mm->futex.phash.hash and mm->futex.phash.ref. Currently these two
hot-path pointers are separated by 40 bytes of cold resize metadata
(hash_new, batches, rcu, atomic), placing them on two separate
cachelines.

Move hash and ref to the top of struct futex_mm_phash so both reside
together in the first 16 bytes with zero struct size change.

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
futex: co-locate hash and ref in struct futex_mm_phash
---
 include/linux/futex_types.h | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/include/linux/futex_types.h b/include/linux/futex_types.h
index 34b16f282..9db859dcf 100644
--- a/include/linux/futex_types.h
+++ b/include/linux/futex_types.h
@@ -34,22 +34,22 @@ struct futex_sched_data {
 #ifdef CONFIG_FUTEX_PRIVATE_HASH
 /**
  * struct futex_mm_phash - Futex private hash related per MM data
- * @lock:	Mutex to protect the private hash operations
  * @hash:	RCU managed pointer to the private hash
+ * @ref:	Per CPU reference counter for a private hash
+ * @lock:	Mutex to protect the private hash operations
  * @hash_new:	Pointer to a newly allocated private hash
  * @batches:	Batch state for RCU synchronization
  * @rcu:	RCU head for call_rcu()
  * @atomic:	Aggregate value for @hash_ref
- * @ref:	Per CPU reference counter for a private hash
  */
 struct futex_mm_phash {
-	struct mutex			lock;
 	struct futex_private_hash	__rcu *hash;
+	unsigned int			__percpu *ref;
+	struct mutex			lock; /* protects private hash resize */
 	struct futex_private_hash	*hash_new;
 	unsigned long			batches;
 	struct rcu_head			rcu;
 	atomic_long_t			atomic;
-	unsigned int			__percpu *ref;
 };
 #else  /* CONFIG_FUTEX_ROBUST_UNLOCK */
 struct futex_mm_phash { };

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-futex-phash-colocate-9868610274b8

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

