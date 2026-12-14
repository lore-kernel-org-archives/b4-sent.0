From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:18 -0800
Subject: [PATCH RFC 17/21] selftests/mm: add page pinning outliving unmount
 HugeTLB test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-17-643564f4f9c6@google.com>
References: <20261213-hugetlb-accounting-v1-0-643564f4f9c6@google.com>
In-Reply-To: <20261213-hugetlb-accounting-v1-0-643564f4f9c6@google.com>
To: Andrew Morton <akpm@linux-foundation.org>, 
 David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Shuah Khan <shuah@kernel.org>, Muchun Song <muchun.song@linux.dev>, 
 Oscar Salvador <osalvador@suse.de>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Aveline Noir <jm5905938@gmail.com>, 
 Chris Mason <mason@kernel.org>, David Carlier <devnexen@gmail.com>, 
 Gregory Price <gourry@gourry.net>, Hanxiang Xu <xuhx@hust.edu.cn>, 
 Hongfu Li <lihongfu@kylinos.cn>, Jianyue Wu <wujianyue000@gmail.com>, 
 Jinmeng Zhou <zhoujinmeng@bytedance.com>, 
 "Jose A. Perez de Azpillaga" <azpijr@gmail.com>, 
 Josef Bacik <josef@toxicpanda.com>, Joshua Hahn <joshua.hahnjy@gmail.com>, 
 Kaitao Cheng <kaitao.cheng@linux.dev>, 
 Karl Mehltretter <kmehltretter@gmail.com>, 
 Lance Yang <lance.yang@linux.dev>, Lisa Wang <wyihan@google.com>, 
 Usama Arif <usama.arif@linux.dev>, Wupeng Ma <mawupeng1@huawei.com>, 
 Zhao Li <enderaoelyther@gmail.com>, Ackerley Tng <ackerleytng@google.com>
X-Mailer: b4 0.17-dev
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=8035;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=LbN0UuvKyG4+llktI5sqELB6OtBPD90xScn3RUsJNSs=;
 b=Ct239gzQmO3iUH4V5aDT2Sz8i7qo42cjE4nofIuIzTe8qO4UJ0jkLB1RLalZJ6tbTfFdTNBWC
 slnjQalcMMjCxg1QygeflXBJRieGGj88JUEtgT91BHtc9LYktGz2eFs
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Track subpool mount lifetimes in the reference model and kernel helpers
so an unmounted subpool retains its minimum reserves and defers both
reserve release and teardown until its final detached pinned folio is
freed.

Add a test across all five subpool variants that pins a faulted page,
tears down the mapping and unmounts the filesystem while the folio
remains pinned, and finally releases the detached pin.

Suggested-by: Aveline Noir <jm5905938@gmail.com>
Suggested-by: Hanxiang Xu <xuhx@hust.edu.cn>
Signed-off-by: Ackerley Tng <ackerleytng@google.com>
Cc: Joshua Hahn <joshua.hahnjy@gmail.com>
Cc: Karl Mehltretter <kmehltretter@gmail.com>
Link: https://lore.kernel.org/all/20261125-hugetlb-subpool-release-v1-1-7398c24d09b0@gmail.com/
Link: https://lore.kernel.org/all/566ddeb4.2ad04.1a202302fe1.Coremail.xuhx@hust.edu.cn/
---
 .../selftests/mm/hugetlb_accounting_kernel.c       | 20 ++++++++--
 .../selftests/mm/hugetlb_accounting_model.h        | 40 ++++++++++++++-----
 .../testing/selftests/mm/hugetlb_accounting_test.c | 46 ++++++++++++++++++++++
 3 files changed, 93 insertions(+), 13 deletions(-)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_kernel.c b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
index 96fc8685925d8..ec57a9fae0733 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
@@ -101,6 +101,17 @@ static void close_pin_pipes(int pipes[MAX_PIN_PAGES][2], long *count,
 	*count -= nr_pages;
 }
 
+static void maybe_free_kernel_subpool(struct kernel_system_state *ksys,
+				      struct kernel_subpool *spool)
+{
+	if (!spool || spool->mounted || spool->detached_pinned > 0)
+		return;
+
+	if (ksys->spool == spool)
+		ksys->spool = NULL;
+	free(spool);
+}
+
 void kernel_cleanup_system_state(struct kernel_system_state *ksys)
 {
 	if (ksys->rm) {
@@ -109,12 +120,13 @@ void kernel_cleanup_system_state(struct kernel_system_state *ksys)
 		kernel_destroy_resv_map(ksys);
 	}
 	if (ksys->spool) {
-		if (ksys->spool->detached_pinned > 0) {
+		if (ksys->spool->mounted)
+			kernel_umount_subpool(ksys);
+		if (ksys->spool && ksys->spool->detached_pinned > 0) {
 			long nr = ksys->spool->detached_pinned;
 
 			kernel_unpin_detached_pages(ksys, nr);
 		}
-		kernel_umount_subpool(ksys);
 	}
 	if (ksys->h && ksys->h->detached_pinned > 0)
 		kernel_unpin_detached_pages(ksys, ksys->h->detached_pinned);
@@ -182,8 +194,7 @@ int kernel_umount_subpool(struct kernel_system_state *ksys)
 		spool->mounted = false;
 	}
 
-	ksys->spool = NULL;
-	free(spool);
+	maybe_free_kernel_subpool(ksys, spool);
 	return 0;
 }
 
@@ -469,6 +480,7 @@ int kernel_unpin_detached_pages(struct kernel_system_state *ksys, long nr_pages)
 			return -EINVAL;
 		close_pin_pipes(ksys->spool->detached_pin_pipes,
 				&ksys->spool->detached_pinned, nr_pages);
+		maybe_free_kernel_subpool(ksys, ksys->spool);
 	} else if (ksys->h) {
 		if (nr_pages > ksys->h->detached_pinned)
 			return -EINVAL;
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_model.h b/tools/testing/selftests/mm/hugetlb_accounting_model.h
index ce0be310af920..58bbdea76d014 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_model.h
+++ b/tools/testing/selftests/mm/hugetlb_accounting_model.h
@@ -43,6 +43,8 @@ struct model_subpool {
 	long allocated;
 	/* Pinned folios detached from closed/unlinked files on this subpool. */
 	long detached_pinned;
+	/* True while the hugetlbfs superblock is mounted. */
+	bool mounted;
 };
 
 struct model_resv_map {
@@ -248,28 +250,46 @@ static inline int action_create_subpool(struct model_system_state *sys,
 		.min_hpages = min_hpages,
 		.max_hpages = max_hpages,
 		.available = floor,
+		.mounted = true,
 	};
 	sys->spool = spool;
 
 	return 0;
 }
 
-/* Mirrors unmounting. */
+static inline void maybe_free_subpool(struct model_system_state *sys,
+				      struct model_subpool *spool)
+{
+	long release;
+
+	if (!spool || spool->mounted)
+		return;
+	if (spool->used > 0 || spool->detached_pinned > 0)
+		return;
+
+	release = spool->available;
+	spool->available = 0;
+	hstate_return_availability(sys->h, release);
+
+	if (sys->spool == spool)
+		sys->spool = NULL;
+	free(spool);
+}
+
+/* Mirrors unmounting (hugetlbfs_put_super -> hugepage_put_subpool). */
 static inline int action_remove_subpool(struct model_system_state *sys)
 {
 	struct model_subpool *spool = sys->spool;
-	long release;
 
 	if (!spool)
 		return 0;
-
-	if (spool->used > 0)
+	if (!spool->mounted)
+		return -EINVAL;
+	if (sys->rm)
 		return -EBUSY;
 
-	sys->spool = NULL;
-	release = spool->available;
-	free(spool);
-	hstate_return_availability(sys->h, release);
+	spool->mounted = false;
+	maybe_free_subpool(sys, spool);
 
 	return 0;
 }
@@ -319,6 +339,7 @@ static inline int action_destroy_resv_map(struct model_system_state *sys)
 
 	subpool_return_availability(sys->h, spool,
 				    unconsumed_resv + unpinned_alloc);
+	maybe_free_subpool(sys, spool);
 
 	return 0;
 }
@@ -495,7 +516,7 @@ static inline int action_unpin_pages(struct model_system_state *sys,
 	return 0;
 }
 
-/* Mirrors unpinning detached folios after close/unlink. */
+/* Mirrors unpinning detached folios after close/unlink (and possibly umount). */
 static inline int action_unpin_detached_pages(struct model_system_state *sys,
 					      long nr_pages)
 {
@@ -520,6 +541,7 @@ static inline int action_unpin_detached_pages(struct model_system_state *sys,
 	sys->h->allocated -= nr_pages;
 
 	subpool_return_availability(sys->h, spool, nr_pages);
+	maybe_free_subpool(sys, spool);
 
 	return 0;
 }
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index aa05d2073ab19..5e5cf51ac4d75 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -812,4 +812,50 @@ TEST_F(accounting, shared_pin_outlives_file)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+/*
+ * Test pinned shared folio outliving close, unlink, and umount. Unmounting
+ * immediately releases remaining subpool minimum reserves while the subpool
+ * object stays alive until the final pinned folio is released.
+ */
+TEST_F(accounting, shared_pin_outlives_umount)
+{
+	ASSERT_EQ(kernel_mount_subpool(&self->ksys, variant->min_hpages,
+				       variant->max_hpages), 0);
+	ASSERT_EQ(action_create_subpool(&self->sys, variant->min_hpages,
+					variant->max_hpages), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_create_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_create_resv_map(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Reserve, fault, and pin 1 page. */
+	ASSERT_EQ(kernel_reserve_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_reserve_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_allocate_reserved_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_allocate_reserved_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_pin_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_pin_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Close + unlink: page 0 survives as detached pin in pipe. */
+	ASSERT_EQ(kernel_destroy_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_destroy_resv_map(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Unmount defers releasing subpool reserves while a pin remains. */
+	ASSERT_EQ(kernel_umount_subpool(&self->ksys), 0);
+	ASSERT_EQ(action_remove_subpool(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Unpin releases the folio, subpool reserves, and final subpool ref. */
+	ASSERT_EQ(kernel_unpin_detached_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_unpin_detached_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+}
+
 TEST_HARNESS_MAIN

-- 
2.56.1.987.g2ec0ab4260-goog

