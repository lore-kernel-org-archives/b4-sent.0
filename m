From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 23 Dec 2026 23:36:54 +0900
Subject: [PATCH 1/2] mm: zswap: check memory.zswap.max again after
 writeback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-zswap-max-recheck-v1-1-4303ee403756@samsung.com>
References: <20261223-zswap-max-recheck-v1-0-4303ee403756@samsung.com>
In-Reply-To: <20261223-zswap-max-recheck-v1-0-4303ee403756@samsung.com>
To: Johannes Weiner <hannes@cmpxchg.org>, Yosry Ahmed <yosry@kernel.org>, 
 Nhat Pham <nphamcs@gmail.com>, Andrew Morton <akpm@linux-foundation.org>, 
 Tejun Heo <tj@kernel.org>, 
 =?utf-8?q?Michal_Koutn=C3=BD?= <mkoutny@suse.com>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-mm@kvack.org, cgroups@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Shakeel Butt <shakeel.butt@linux.dev>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 =?utf-8?q?Tom=C3=A1s_Senart?= <ts@perfloop.ai>, 
 Hao Jia <jiahao.kernel@gmail.com>, 
 "Kanchana P. Sridhar" <kanchanapsridhar2026@gmail.com>, pdaejun@gmail.com, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798036613; l=3821;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=gqKAN3FXtZFC+BpVqGL5uvRvaiueTmNEDPFfp/hwohQ=;
 b=j3HJ74FJLi++7hiVqJXZ5o+a/sUiSuDUpLGi6C1Fvhwlr7a51J4Hi16PjrZ7eoi/P0pV0ryty
 4cE88sADTGLAEt11SJpcmdVDdef+JEGm1gQ2cSdNH3c4y3Lq45YhLqQ
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

memory.zswap.max is documented as a hard limit. But when a cgroup is at
the limit, zswap_store() stores the folio if shrink_memcg() wrote back
at least one entry. With single pages the number of entries then does
not grow. A large folio adds one entry per page, so usage can keep
growing: with a limit of 16M, reclaiming 2G of 2M folios took it to
260M.

Check the limit again after the writeback. Do it for all sizes, because
single pages can exceed the limit too, when they compress worse than the
entries they replace. That case is older than large folio support.

More folios now skip zswap at the limit: 96% of those 2M folios instead
of 75%, and single pages while a 2M folio keeps usage above the limit.

Fixes: b7c0ccdfbafd ("mm: zswap: support large folios in zswap_store()")
Suggested-by: Yosry Ahmed <yosry@kernel.org>
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Limit 16M, one node, lzo, zswap shrinker off. In all rows but the third,
half of each page is random and 2G are reclaimed.

                                                    base   patched
  2M folios, peak usage                             260M     17.1M
  128K folios, peak usage                           186M     16.1M
  4K pages, later ones compress worse, peak          34M     16.0M
  2M folios stored in zswap                          25%        4%
  256K folios stored in zswap                        46%       26%
  4K pages stored, 32 next to each 2M folio          66%       34%
  4K pages stored, 8 next to each 2M folio           40%        8%

In the thread about a zero limit, Nhat expected the excess to be bounded
and self-correcting, because the number of entries does not grow. That
does not hold for large folios. It does for 4K pages: in the third row
the base is back at the limit within the next 64M of swapout. There this
patch is stricter than what Nhat described. Checking only large folios
again would leave that peak as it is and give 66% and 52% in the last
two rows. I can send that instead.

Yosry named this second check as the simple way in that thread, but was
not sure it is worth fixing there.
https://lore.kernel.org/CAO9r8zOeR-t6PC2DutwuciVn5S4DYppEEo4Vquqt8gR4SaJ=xg@mail.gmail.com

At the limit, the second check flushes the stats again for 3 to 7% of
the 4K stores and for about half of the 128K, 256K and 2M stores. With
one reclaimer, swapping out 1.5G of 4K pages took no longer (5 runs per
kernel). I have not measured many CPUs. For the flush that is already
there, Joanne saw 0.6 ms of CPU time per store with 20 processes on 80
CPUs.

Scanning one entry per page of the folio instead of 32 would keep half
of the 2M folios in zswap. But with a limit of 64M, swapping out 1.5G of
them then takes 504 ms instead of 121 ms. That can be a separate patch.

Not changed: each concurrent store can still exceed the limit by one
folio. And after lowering the limit from 256M to 64M, usage was still
256M when another 484M of 2M folios had been swapped out.

No Cc: stable. Before commit 6f34b4126b8b ("mm/zswap: support batch
writeback in shrink_memcg()") in v7.3, one call wrote back a single
entry per node, so this check would reject most large folios at the
limit there.
---
 mm/zswap.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/mm/zswap.c b/mm/zswap.c
index cbaf928f869a..033f72840879 100644
--- a/mm/zswap.c
+++ b/mm/zswap.c
@@ -1636,7 +1636,7 @@ bool zswap_store(struct folio *folio)
 	objcg = get_obj_cgroup_from_folio(folio);
 	if (objcg && !obj_cgroup_may_zswap(objcg)) {
 		memcg = get_mem_cgroup_from_objcg(objcg);
-		if (shrink_memcg(memcg)) {
+		if (shrink_memcg(memcg) || !obj_cgroup_may_zswap(objcg)) {
 			mem_cgroup_put(memcg);
 			goto put_objcg;
 		}

-- 
2.43.0

