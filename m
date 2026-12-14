From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:19 -0800
Subject: [PATCH RFC 18/21] selftests/mm: add unallocate-to-reserve HugeTLB
 test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-18-643564f4f9c6@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=11105;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=CkatTWVeaWLQkojLxazLVzSg6zU1TvRkaXvcO6+8Rb8=;
 b=4GEjTYNMW8yLeTss9wB78yEhpBpsmdpKYlb4ZaZeUL2cO4nzx6vDR/udJGj53+eycqWbjIqTP
 P7UbCzk8P//BQkP+tpn4ibvTRDR7Vu/mL2JFq+E/+znifxhrW6eP3t+
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Distinguish shared and private mappings in the reference model and
kernel helpers, and support unallocating private pages back into
mapping reservations.

Add a test across all five subpool variants verifying that
unallocating an unpinned private folio restores its reservation back
into the mapping, allows re-faulting from that restored reservation,
and releases the restored reservation cleanly on mapping teardown.

Suggested-by: David Hildenbrand (Arm) <david@kernel.org>
Signed-off-by: Ackerley Tng <ackerleytng@google.com>
Link: https://lore.kernel.org/all/20261116-fixes_hugetlb-v2-14-4dd9e94ea9ac@kernel.org/
---
 .../selftests/mm/hugetlb_accounting_kernel.c       | 71 ++++++++++++++++++----
 .../selftests/mm/hugetlb_accounting_kernel.h       |  4 ++
 .../selftests/mm/hugetlb_accounting_model.h        | 46 +++++++++++++-
 .../testing/selftests/mm/hugetlb_accounting_test.c | 50 ++++++++++++++-
 4 files changed, 156 insertions(+), 15 deletions(-)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_kernel.c b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
index ec57a9fae0733..4c31e35e8d4ad 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
@@ -198,26 +198,31 @@ int kernel_umount_subpool(struct kernel_system_state *ksys)
 	return 0;
 }
 
-int kernel_create_resv_map(struct kernel_system_state *ksys)
+static int __kernel_create_resv_map(struct kernel_system_state *ksys,
+				    bool shared)
 {
 	struct kernel_resv_map *rm;
 
-	if (!ksys->spool || !ksys->spool->mounted || ksys->rm)
+	if (ksys->rm || (shared && (!ksys->spool || !ksys->spool->mounted)))
 		return -EINVAL;
 
 	rm = calloc(1, sizeof(*rm));
 	if (!rm)
 		return -ENOMEM;
 	init_pin_pipes(rm->pin_pipes);
+	rm->shared = shared;
+	rm->fd = -1;
+
+	if (ksys->spool && ksys->spool->mounted) {
+		snprintf(rm->file_path, sizeof(rm->file_path), "%s/testfile",
+			 ksys->spool->mount_dir);
+		rm->fd = open(rm->file_path, O_CREAT | O_RDWR, 0600);
+		if (rm->fd < 0) {
+			int err = -errno;
 
-	snprintf(rm->file_path, sizeof(rm->file_path), "%s/testfile",
-		 ksys->spool->mount_dir);
-	rm->fd = open(rm->file_path, O_CREAT | O_RDWR, 0600);
-	if (rm->fd < 0) {
-		int err = -errno;
-
-		free(rm);
-		return err;
+			free(rm);
+			return err;
+		}
 	}
 
 	rm->mapped_addr = MAP_FAILED;
@@ -225,6 +230,16 @@ int kernel_create_resv_map(struct kernel_system_state *ksys)
 	return 0;
 }
 
+int kernel_create_resv_map(struct kernel_system_state *ksys)
+{
+	return __kernel_create_resv_map(ksys, true);
+}
+
+int kernel_create_resv_map_private(struct kernel_system_state *ksys)
+{
+	return __kernel_create_resv_map(ksys, false);
+}
+
 int kernel_destroy_resv_map(struct kernel_system_state *ksys)
 {
 	struct kernel_resv_map *rm = ksys->rm;
@@ -276,15 +291,19 @@ int kernel_reserve_pages(struct kernel_system_state *ksys, long nr_pages)
 	struct kernel_resv_map *rm = ksys->rm;
 	size_t new_size;
 	void *addr;
+	int flags;
 
-	if (!ksys->h || !rm || rm->fd < 0 || nr_pages < 0)
+	if (!ksys->h || !rm || (rm->shared && rm->fd < 0) || nr_pages < 0)
 		return -EINVAL;
 	if (nr_pages == 0)
 		return 0;
 
+	flags = rm->shared ? MAP_SHARED : MAP_PRIVATE;
+	if (rm->fd < 0)
+		flags |= MAP_ANONYMOUS | MAP_HUGETLB;
+
 	new_size = rm->file_size + (size_t)nr_pages * ksys->h->hpage_size;
-	addr = mmap(NULL, new_size, PROT_READ | PROT_WRITE, MAP_SHARED,
-		    rm->fd, 0);
+	addr = mmap(NULL, new_size, PROT_READ | PROT_WRITE, flags, rm->fd, 0);
 	if (addr == MAP_FAILED)
 		return -errno;
 
@@ -492,3 +511,29 @@ int kernel_unpin_detached_pages(struct kernel_system_state *ksys, long nr_pages)
 
 	return 0;
 }
+
+int kernel_unallocate_to_reserve(struct kernel_system_state *ksys,
+				 long nr_pages)
+{
+	struct kernel_resv_map *rm = ksys->rm;
+	long unpinned;
+	long release;
+	size_t len;
+	size_t off;
+
+	if (!ksys->h || !rm || rm->shared || rm->mapped_addr == MAP_FAILED ||
+	    nr_pages < 0 || nr_pages > rm->allocated_pages)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	off = (size_t)(rm->allocated_pages - nr_pages) * ksys->h->hpage_size;
+	len = (size_t)nr_pages * ksys->h->hpage_size;
+	if (madvise((char *)rm->mapped_addr + off, len, MADV_DONTNEED) < 0)
+		return -errno;
+
+	unpinned = rm->allocated_pages - rm->pinned_pages;
+	release = nr_pages < unpinned ? nr_pages : unpinned;
+	rm->allocated_pages -= release;
+	return 0;
+}
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_kernel.h b/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
index 111fbed82e5a7..31021d689d71b 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
+++ b/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
@@ -22,6 +22,7 @@ struct kernel_resv_map {
 	size_t mapped_size;
 	size_t file_size;
 	void *mapped_addr;
+	bool shared;
 	int fd;
 };
 
@@ -51,6 +52,7 @@ int kernel_mount_subpool(struct kernel_system_state *ksys,
 int kernel_umount_subpool(struct kernel_system_state *ksys);
 
 int kernel_create_resv_map(struct kernel_system_state *ksys);
+int kernel_create_resv_map_private(struct kernel_system_state *ksys);
 int kernel_destroy_resv_map(struct kernel_system_state *ksys);
 
 int kernel_reserve_pages(struct kernel_system_state *ksys, long nr_pages);
@@ -64,5 +66,7 @@ int kernel_pin_pages(struct kernel_system_state *ksys, long nr_pages);
 int kernel_unpin_pages(struct kernel_system_state *ksys, long nr_pages);
 int kernel_unpin_detached_pages(struct kernel_system_state *ksys,
 				long nr_pages);
+int kernel_unallocate_to_reserve(struct kernel_system_state *ksys,
+				 long nr_pages);
 
 #endif /* _HUGETLB_ACCOUNTING_KERNEL_H */
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_model.h b/tools/testing/selftests/mm/hugetlb_accounting_model.h
index 58bbdea76d014..f0ee9e00038da 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_model.h
+++ b/tools/testing/selftests/mm/hugetlb_accounting_model.h
@@ -54,6 +54,8 @@ struct model_resv_map {
 	long allocated;
 	/* Subset of allocated folios pinned via get_user_pages / vmsplice. */
 	long pinned;
+	/* True for MAP_SHARED / file mappings, false for MAP_PRIVATE. */
+	bool shared;
 };
 
 struct model_hstate {
@@ -295,7 +297,8 @@ static inline int action_remove_subpool(struct model_system_state *sys)
 }
 
 /* Mirrors opening a hugetlbfs file or creating a resv_map in VMA. */
-static inline int action_create_resv_map(struct model_system_state *sys)
+static inline int __action_create_resv_map(struct model_system_state *sys,
+					   bool shared)
 {
 	struct model_resv_map *rm;
 
@@ -306,10 +309,21 @@ static inline int action_create_resv_map(struct model_system_state *sys)
 	if (!rm)
 		return -ENOMEM;
 
+	rm->shared = shared;
 	sys->rm = rm;
 	return 0;
 }
 
+static inline int action_create_resv_map(struct model_system_state *sys)
+{
+	return __action_create_resv_map(sys, true);
+}
+
+static inline int action_create_resv_map_private(struct model_system_state *sys)
+{
+	return __action_create_resv_map(sys, false);
+}
+
 /*
  * Mirrors evict_inode() or hugetlb_vm_op_close(): frees allocated folios and
  * releases unconsumed reservations upward.
@@ -546,4 +560,34 @@ static inline int action_unpin_detached_pages(struct model_system_state *sys,
 	return 0;
 }
 
+/*
+ * Unallocates folios from a MAP_PRIVATE mapping back into @sys->rm (mirroring
+ * MADV_DONTNEED): unpinned folios are freed and restore their reservation back
+ * into @sys->rm; pinned folios are detached without restoring reservations.
+ */
+static inline int action_unallocate_to_reserve(struct model_system_state *sys,
+					       long nr_pages)
+{
+	struct model_resv_map *rm = sys->rm;
+	long unpinned;
+	long release;
+
+	if (!rm || rm->shared || nr_pages < 0 || nr_pages > rm->allocated)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	unpinned = rm->allocated - rm->pinned;
+	release = min(nr_pages, unpinned);
+	if (release > 0) {
+		rm->allocated -= release;
+		sys->h->allocated -= release;
+		if (sys->spool)
+			sys->spool->allocated -= release;
+		rm->available += release;
+	}
+
+	return 0;
+}
+
 #endif /* _HUGETLB_ACCOUNTING_MODEL_H */
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index 5e5cf51ac4d75..c32bdef856419 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -116,7 +116,7 @@ static void assert_kernel_matches_model(struct __test_metadata *_metadata,
 		}
 	}
 
-	if (ksys->rm && ksys->rm->fd >= 0 && sys->rm) {
+	if (ksys->rm && ksys->rm->fd >= 0 && sys->rm && sys->rm->shared) {
 		struct stat st;
 
 		ASSERT_EQ(fstat(ksys->rm->fd, &st), 0);
@@ -858,4 +858,52 @@ TEST_F(accounting, shared_pin_outlives_umount)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+/*
+ * Test unallocating an unpinned private folio back into its mapping
+ * reservation, verifying that the restored reservation can be re-faulted
+ * and that mapping teardown releases a restored reservation cleanly.
+ */
+TEST_F(accounting, unallocate_to_reserve)
+{
+	ASSERT_EQ(kernel_mount_subpool(&self->ksys, variant->min_hpages,
+				       variant->max_hpages), 0);
+	ASSERT_EQ(action_create_subpool(&self->sys, variant->min_hpages,
+					variant->max_hpages), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_create_resv_map_private(&self->ksys), 0);
+	ASSERT_EQ(action_create_resv_map_private(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_reserve_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_reserve_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+	ASSERT_EQ(kernel_allocate_reserved_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_allocate_reserved_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Unpinned unallocate-to-reserve restores reservation to resv_map. */
+	ASSERT_EQ(kernel_unallocate_to_reserve(&self->ksys, 1), 0);
+	ASSERT_EQ(action_unallocate_to_reserve(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/*
+	 * Re-fault from the restored reservation and unallocate again so
+	 * teardown directly tests releasing a restored reservation.
+	 */
+	ASSERT_EQ(kernel_allocate_reserved_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_allocate_reserved_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+	ASSERT_EQ(kernel_unallocate_to_reserve(&self->ksys, 1), 0);
+	ASSERT_EQ(action_unallocate_to_reserve(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_destroy_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_destroy_resv_map(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+	ASSERT_EQ(kernel_umount_subpool(&self->ksys), 0);
+	ASSERT_EQ(action_remove_subpool(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+}
+
 TEST_HARNESS_MAIN

-- 
2.56.1.987.g2ec0ab4260-goog

