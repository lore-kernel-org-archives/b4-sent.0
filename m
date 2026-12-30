From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 30 Dec 2026 12:15:15 +0900
Subject: [PATCH v2] mm: zswap: don't add more entries than were written
 back at the limit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-zswap-max-recheck-v2-1-de8b4ce86f06@samsung.com>
X-B4-Tracking: v=1; b=H4sIAEJ3NGsC/32NTQ6CMBBGr0Jm7Zj+ICSuvAdhUesAjaElHa0o6
 d2tHMDle8n3vg2YoiOGc7VBpOTYBV9AHSqwk/EjobsVBiVUI5XS+OGXWXA2K0ayE9k7tkMtr1I
 qrRsLZbdEGty6N7u+8OT4EeJ7v0jyZ//VkkSBtRaaqBa6PTUXNjM//Xi0YYY+5/wF5JZ10bQAA
 AA=
To: Johannes Weiner <hannes@cmpxchg.org>, Yosry Ahmed <yosry@kernel.org>, 
 Nhat Pham <nphamcs@gmail.com>, Andrew Morton <akpm@linux-foundation.org>
Cc: linux-mm@kvack.org, cgroups@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Shakeel Butt <shakeel.butt@linux.dev>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 =?utf-8?q?Tom=C3=A1s_Senart?= <ts@perfloop.ai>, 
 Hao Jia <jiahao.kernel@gmail.com>, 
 "Kanchana P. Sridhar" <kanchanapsridhar2026@gmail.com>, 
 Cai Xinchen <caixinchen1@huawei.com>, pdaejun@gmail.com, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798600514; l=5184;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=77c/krHBZmkylKzBxIAlhnQXFy/vIVvp/YmQDW1d2Bk=;
 b=tQquB6zWu1MRSAu0H9TRa17uQzARZIUE0nBewSfQMaCKoV8MHdufY5ImaTK/JFP4vEwX5yDh2
 nDmwSAq/7kDBopEGNbCQQH4pT1SljpgJclM91kPcpMPmFLz4ueLNYGI
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a cgroup is at memory.zswap.max, zswap_store() stores the folio if
shrink_memcg() wrote back at least one entry. A large folio adds one
entry per page, so the number of entries can keep growing. With a limit
of 16M, reclaiming 2G of 2M folios took usage to 260M.

Store the folio only if at least one entry per page was written back. A
negative value from shrink_memcg() means that nothing can be written
back.

One call writes back up to 32 entries per node, even if the folio is then
rejected. With one node, folios of more than 32 pages now skip zswap
until usage is below the limit.

The check ignores the size of the entries. Usage can still grow when
later pages compress worse than the ones they replace.

Fixes: b7c0ccdfbafd ("mm: zswap: support large folios in zswap_store()")
Suggested-by: Yosry Ahmed <yosry@kernel.org>
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Changes in v2:

- Compare the number of entries written back with the folio size instead
  of checking the limit again (Yosry). Single pages are checked as
  before this patch.
- Drop the selftest, which Yosry found a bit arbitrary. Nhat, I can send
  a new version separately if you want one.

Limit 16M, one node, lzo, zswap shrinker off, 2G reclaimed, half of each
page is random. Usage is the highest value read after every 64M:

                                                    base   patched
  2M folios, usage                                  260M     17.1M
  256K folios, usage                                262M     16.1M
  128K folios, usage                                186M     16.1M
  2M folios stored in zswap                          25%        4%
  256K folios stored in zswap                        46%       21%
  128K folios stored in zswap                        62%       51%

Usage can still exceed the limit in three cases, as before:

- A store that starts below the limit can exceed it by one folio, for
  each concurrent reclaimer. That is the 17.1M above.
- Later pages compress worse. When the first 1G has 128 random bytes per
  page and the second 1G is all random, 128K folios reach 379M and stay
  there. 64K folios reach 189M and return to the limit.
- The limit is lowered. After going from 256M to 64M, usage with 128K
  folios is still 256M when another 1G has been reclaimed. One call
  writes back at most 32 entries, which is what a 128K folio adds.
  With 2M folios it is still 256M after another 480M, because the calls
  first only clear referenced bits.

The check for a negative value is for "[PATCH v9 03/10] mm: zswap: Store
large folios in batches", which makes nr_pages unsigned. Without it,
-ENOENT passes and the folio is stored: with patches 1-3 of that series
on top, test_zswap_writeback_disabled then fails.

No Cc: stable. v7.3 and later could take this patch, but I have seen the
problem only in synthetic tests. Before commit 6f34b4126b8b ("mm/zswap:
support batch writeback in shrink_memcg()") in v7.3, one call wrote back
a single entry per node, so with one node this would reject every large
folio at the limit there.
---
 mm/zswap.c | 20 ++++++++++++--------
 1 file changed, 12 insertions(+), 8 deletions(-)

diff --git a/mm/zswap.c b/mm/zswap.c
index cbaf928f869a..0518441b1eb1 100644
--- a/mm/zswap.c
+++ b/mm/zswap.c
@@ -1403,8 +1403,7 @@ static struct shrinker *zswap_alloc_shrinker(void)
  * Scan up to SWAP_CLUSTER_MAX pages on each per-node zswap LRU of @memcg
  * and write back the reclaimable ones.
  *
- * Return: 0 if at least one entry was written back, -EAGAIN if entries
- * were scanned but none could be written back, or -ENOENT if @memcg has
+ * Return: the number of entries written back, or -ENOENT if @memcg has
  * writeback disabled, is a zombie cgroup, or has empty zswap LRUs.
  */
 static int shrink_memcg(struct mem_cgroup *memcg)
@@ -1439,7 +1438,7 @@ static int shrink_memcg(struct mem_cgroup *memcg)
 	if (!scanned)
 		return -ENOENT;
 
-	return shrunk ? 0 : -EAGAIN;
+	return shrunk;
 }
 
 static void shrink_worker(struct work_struct *w)
@@ -1522,7 +1521,7 @@ static void shrink_worker(struct work_struct *w)
 			goto resched;
 		++attempts;
 
-		if (ret && ++failures == MAX_RECLAIM_RETRIES)
+		if (!ret && ++failures == MAX_RECLAIM_RETRIES)
 			break;
 resched:
 		cond_resched();
@@ -1635,12 +1634,17 @@ bool zswap_store(struct folio *folio)
 
 	objcg = get_obj_cgroup_from_folio(folio);
 	if (objcg && !obj_cgroup_may_zswap(objcg)) {
+		int nr_written;
+
 		memcg = get_mem_cgroup_from_objcg(objcg);
-		if (shrink_memcg(memcg)) {
-			mem_cgroup_put(memcg);
-			goto put_objcg;
-		}
+		nr_written = shrink_memcg(memcg);
 		mem_cgroup_put(memcg);
+		/*
+		 * Each page adds an entry. Store the folio only if at least
+		 * as many were written back, or the number can keep growing.
+		 */
+		if (nr_written < 0 || nr_written < nr_pages)
+			goto put_objcg;
 	}
 
 	if (zswap_check_limits())

---
base-commit: 204d9a62039b78714199e4e77b03d07618af1f3e
change-id: 20261223-zswap-max-recheck-7f41b112336c

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

