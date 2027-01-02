From: Fedor Truntsev <ftruncev@gmail.com>
Date: Fri, 01 Jan 2027 22:42:03 -0600
Subject: [PATCH bpf v2] bpf, rhash: drop broken rhtab_hashfn_long() causing
 -EBUSY and HashDoS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-bpf-rhash-fix-v2-1-95137450dc56@gmail.com>
X-B4-Tracking: v=1; b=H4sIABqAOGsC/x2MwQqAIBBEfyX23IJaVPQr0UFrzb2YKEQg/ntLl
 4E3vJkKhTJTgbWrkOnhwncUMH0HR7DxIuRTGIwys9JKo0sec7AloOcXl3GYnNNaUoFsUiap/78
 NRIW9tQ/TUMN4ZAAAAA==
To: daniel@iogearbox.net, andrii@kernel.org, martin.lau@linux.dev, 
 ast@kernel.org
Cc: song@kernel.org, yatsenko@meta.com, linux-kernel@vger.kernel.org, 
 yonghong.song@linux.dev, eddyz87@gmail.com, bpf@vger.kernel.org
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864922; l=4466;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=YuIBtdDxrFHMx8z8R0oqVO7+VAu1LIFXpKW1VUG4iuE=;
 b=BWDglwjAh5sR7w27J7cmjeZoDsrGURO0W65AHCeT2drfPoLRNxfPFk3TmZigh6CPZ78gdo1pG
 gEHzeLVquEQA5v/6uJb1B7hjD25kuGuP4Tza73cB0IcLm2tyccCBSMW
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

BPF_MAP_TYPE_RHASH specializes key_size == sizeof(long) using
rhtab_hashfn_long():

    return (u32)(k ^ (k >> 32)) ^ seed;

Because rhashtable indexes buckets directly via (hash & (size - 1)) with
no post-mixing, and enforces RHT_ELASTICITY (16) by rehashing with a new
random seed, XORing seed after folding breaks both hash distribution and
rehash recovery:

1. Single-threaded bpf_get_current_pid_tgid() keys ((u64)tgid << 32 | pid)
   have pid == tgid, so (k ^ (k >> 32)) == 0 for every single-threaded
   process. 100% of these keys hash to the exact same bucket regardless
   of table size or seed.
2. Aligned kernel pointers (e.g. 64B-4KB aligned addresses within the
   same 4 GiB range) share (k >> 32) and have zeroed low bits, similarly
   collapsing into a single bucket.
3. Because seed is only XORed after folding, changing tbl->hash_rnd
   during an elasticity rehash is a bijection on bucket indices that
   preserves every collision identically across all 2^32 seeds. Once a
   bucket reaches 16 entries, rhashtable triggers repeated futile
   elasticity rehashes and concurrent bpf_map_update_elem() calls fail
   with -EBUSY (as well as enabling trivial unkeyed HashDoS).

Remove rhtab_hashfn_long() and leave .hashfn unset in rhtab_params_long
(and rhtab_map_alloc()), keeping .key_len = sizeof(long) and
.obj_cmpfn = rhtab_key_cmp_long. With key_len a compile-time multiple of
4 and .hashfn == NULL, rht_key_get_hash() still avoids indirect calls by
constant-folding directly to inlined jhash2(key, sizeof(long) / 4,
tbl->hash_rnd), matching rhashtable_init()'s slow-path rhashtable_jhash2.

Tested on Linux 7.4.0 x86_64 KVM (AMD Ryzen 9 7950X, 4 vCPU, LOCKDEP=y)
creating a BPF_MAP_TYPE_RHASH (key_size=8, value_size=8,
BPF_F_NO_PREALLOC) and inserting 2,000 keys followed by 2,000 lookups:

  Before:
    pid_tgid (pid == tgid): ok=361,  ebusy=1639 (first fail #66),
                            insert=33.16 ms, lookup=5.71 ms (found=361)
    4KB-aligned kptrs:      ok=406,  ebusy=1594 (first fail #68),
                            insert=35.81 ms, lookup=5.21 ms (found=406)

  After:
    pid_tgid (pid == tgid): ok=2000, ebusy=0,
                            insert=11.98 ms, lookup=5.27 ms (found=2000)
    4KB-aligned kptrs:      ok=2000, ebusy=0,
                            insert=8.55 ms,  lookup=5.05 ms (found=2000)

Fixes: 9dcbb5045fe5 ("bpf: Optimize word-sized keys for resizable hashtable")
Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
Changes since v1:
- Resend via b4 to prevent Gmail line-wrapping of diff hunk headers.
---
 kernel/bpf/hashtab.c | 14 ++------------
 1 file changed, 2 insertions(+), 12 deletions(-)

diff --git a/kernel/bpf/hashtab.c b/kernel/bpf/hashtab.c
index 5b86366b3..fddd12a85 100644
--- a/kernel/bpf/hashtab.c
+++ b/kernel/bpf/hashtab.c
@@ -3026,7 +3026,7 @@ static inline void *rhtab_elem_value(struct rhtab_elem *l, u32 key_size)
 	return l->data + round_up(key_size, 8);
 }
 
-/* Specialize hash function and objcmp for long sized key */
+/* Specialize key_len and obj_cmpfn for long sized key */
 static __always_inline int rhtab_key_cmp_long(struct rhashtable_compare_arg *arg,
 					      const void *ptr)
 {
@@ -3036,18 +3036,10 @@ static __always_inline int rhtab_key_cmp_long(struct rhashtable_compare_arg *arg
 	return key1 != *(const unsigned long *)key2->data;
 }
 
-static __always_inline u32 rhtab_hashfn_long(const void *data, u32 len, u32 seed)
-{
-	u64 k = *(const unsigned long *)data;
-
-	return (u32)(k ^ (k >> 32)) ^ seed;
-}
-
 static const struct rhashtable_params rhtab_params_long = {
 	.head_offset = offsetof(struct rhtab_elem, node),
 	.key_offset  = offsetof(struct rhtab_elem, data),
 	.key_len     = sizeof(long),
-	.hashfn      = rhtab_hashfn_long,
 	.obj_cmpfn   = rhtab_key_cmp_long,
 };
 
@@ -3076,10 +3068,8 @@ static struct bpf_map *rhtab_map_alloc(union bpf_attr *attr)
 	params.nelem_hint = (u32)attr->map_extra;
 	params.automatic_shrinking = true;
 
-	if (rhtab->map.key_size == sizeof(long)) {
-		params.hashfn = rhtab_hashfn_long;
+	if (rhtab->map.key_size == sizeof(long))
 		params.obj_cmpfn = rhtab_key_cmp_long;
-	}
 
 	err = rhashtable_init(&rhtab->ht, &params);
 	if (err)

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270101-bpf-rhash-fix-8436bb1136b0

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

