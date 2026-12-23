From: Arijit Desai <arijit.desai@crusoe.ai>
Date: Wed, 23 Dec 2026 19:33:57 +0000
Subject: [PATCH] mm/damon/paddr: keep the workingset classification on
 pageout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-damon-paddr-ws-v1-1-fd46b02824e1@crusoe.ai>
X-B4-Tracking: v=1; b=H4sIACQiLGsC/yXMQQqDQAxA0atI1g1oRKW9SulinGQ0hY4ysbUg3
 r1jXb7F/xuYJBWDW7FBko+aTjGjuhTgRxcHQeVsoJLaiqhGdq8p4uyYE66GjQvB9x2R8BVyNCc
 J+v0P74/T9u6f4pfjAvv+Az0m4hRyAAAA
X-Change-ID: 20261223-damon-paddr-ws-5affcb722ed9
To: SJ Park <sj@kernel.org>, Andrew Morton <akpm@linux-foundation.org>
Cc: Aveline Noir <jm5905938@gmail.com>, Kairui Song <kasong@tencent.com>, 
 damon@lists.linux.dev, linux-mm@kvack.org, linux-kernel@vger.kernel.org, 
 Arijit Desai <arijit.desai@crusoe.ai>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798054441; l=2192;
 i=arijit.desai@crusoe.ai; s=20261130; h=from:subject:message-id;
 bh=y/mI84G2u1DxHVhMgqhDeNtO9Lw3eZdlyV5RAc47KR4=;
 b=0rxQIxU3nLzh+45fVR8g64h10W9okgpYSEpx920TJhx2UWI8/4+zeWapNq53ITJckHDEozfNa
 pYHqR/1ImXfDLwDQxob307FNugAWrb86f5JC8jIqT56rlnUmCEoPljZ
X-Developer-Key: i=arijit.desai@crusoe.ai; a=ed25519;
 pk=fhZ7RksdC2CoJKc9JE6T3wo7VKQBq4PybPWqWa0K248=
X-Endpoint-Received: by B4 Relay for arijit.desai@crusoe.ai/20261130 with auth_id=1704
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Under MGLRU, damon_pa_pageout() clears the workingset classification of
a folio before paging it out, so memory PSI does not count its next
swap-in.  Keep it, as MADV_PAGEOUT does: clear the young bit, then cap
the refs at LRU_REFS_WORKINGSET.  The classic LRU is unchanged.

Tested with a 256 MiB anon slice made workingset, paged out by DAMOS
paddr, then read back.  Before, no swap-in was counted in PSI.  After,
every swap-in was counted, as with MADV_PAGEOUT.

Fixes: 65e4e46b5c31 ("mm/damon: convert to LRU refs based operations for MGLRU")
Link: https://patch.msgid.link/20261209-mglru-fg-v9-12-9a20fce0c70d@tencent.com
Signed-off-by: Arijit Desai <arijit.desai@crusoe.ai>
---
Changes from RFC:
- Sent on its own, as SJ suggested.
- Open-coded in paddr.c instead of a shared helper, which fixes the
  CONFIG_LRU_GEN=n build.
- Added the Fixes tag.
- RFC: https://patch.msgid.link/20261219-psi6-2p-v1-0-4b87777e7d23@crusoe.ai
---
 mm/damon/paddr.c | 17 +++++++++++++++--
 1 file changed, 15 insertions(+), 2 deletions(-)

diff --git a/mm/damon/paddr.c b/mm/damon/paddr.c
index 76eb45267283..1f89144b54be 100644
--- a/mm/damon/paddr.c
+++ b/mm/damon/paddr.c
@@ -296,10 +296,23 @@ static unsigned long damon_pa_pageout(struct damon_region *r,
 		else
 			*sz_filter_passed += folio_size(folio) / addr_unit;
 
-		/* The region is cold, better drop the hotness info. */
-		folio_clear_lru_refs(folio);
+		/*
+		 * The region is cold, better drop the hotness info, but keep
+		 * the workingset classification like MADV_PAGEOUT does.
+		 */
+		if (lru_gen_enabled())
+			folio_test_clear_young(folio);
+		else
+			folio_clear_lru_refs(folio);
 		if (!folio_isolate_lru(folio))
 			goto put_folio;
+		if (lru_gen_enabled()) {
+			unsigned int refs = folio_lru_refs(folio);
+
+			__folio_set_lru_refs(folio,
+					     refs >= LRU_REFS_WORKINGSET ?
+					     LRU_REFS_WORKINGSET : 0);
+		}
 		if (folio_test_unevictable(folio))
 			folio_putback_lru(folio);
 		else

---
base-commit: 0e0e2f5d12322892964a2717c1b63ab239d6ec71
change-id: 20261223-damon-paddr-ws-5affcb722ed9

Best regards,
--  
Arijit Desai <arijit.desai@crusoe.ai>

