From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:11 -0800
Subject: [PATCH RFC 10/21] selftests/mm: add basic unreserved allocation
 and free HugeTLB test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-10-643564f4f9c6@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=5806;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=Ceaw2UhaRZdFI5uMNdzeJod7pETrdYaWgtxWArXJz9k=;
 b=FEQ20G2IjH0zIUu6a8/eMBwjSLFL60n1Bn0AbJwgLKu/hrJpoiPZw4QGwm27SHqWbZMEFUyM/
 kkJCmG66dFxBgadSBxFxUj9Rp6cYTw6C1kaGte0erXDwYeQi7H6T8p6
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add unreserved allocation support to the reference model and kernel
helpers and verify basic within-floor unreserved allocation and full
free across all five subpool variants.

Unreserved allocations must consume subpool minimum-size reserves before
drawing from global availability and restore the subpool reserve floor
cleanly when the allocated page is freed.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 .../selftests/mm/hugetlb_accounting_kernel.c       | 20 +++++++++++
 .../selftests/mm/hugetlb_accounting_kernel.h       |  2 ++
 .../selftests/mm/hugetlb_accounting_model.h        | 41 ++++++++++++++++++++++
 .../testing/selftests/mm/hugetlb_accounting_test.c | 35 ++++++++++++++++++
 4 files changed, 98 insertions(+)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_kernel.c b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
index 16b53c6150369..92faf5e8d3cbb 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
@@ -287,6 +287,26 @@ int kernel_allocate_reserved_pages(struct kernel_system_state *ksys,
 	return 0;
 }
 
+int kernel_allocate_unreserved_pages(struct kernel_system_state *ksys,
+				     long nr_pages)
+{
+	struct kernel_resv_map *rm = ksys->rm;
+	size_t len;
+
+	if (!ksys->h || !rm || rm->fd < 0 || nr_pages < 0)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	len = (size_t)nr_pages * ksys->h->hpage_size;
+	if (fallocate(rm->fd, 0, (off_t)rm->file_size, (off_t)len) < 0)
+		return -errno;
+
+	rm->allocated_pages += nr_pages;
+	rm->file_size += len;
+	return 0;
+}
+
 int kernel_free_pages(struct kernel_system_state *ksys, long nr_pages)
 {
 	struct kernel_resv_map *rm = ksys->rm;
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_kernel.h b/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
index 9e1eba31c35d8..a6ba479b06ae0 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
+++ b/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
@@ -49,6 +49,8 @@ int kernel_reserve_pages(struct kernel_system_state *ksys, long nr_pages);
 int kernel_unreserve_pages(struct kernel_system_state *ksys, long nr_pages);
 int kernel_allocate_reserved_pages(struct kernel_system_state *ksys,
 				   long nr_pages);
+int kernel_allocate_unreserved_pages(struct kernel_system_state *ksys,
+				     long nr_pages);
 int kernel_free_pages(struct kernel_system_state *ksys, long nr_pages);
 
 #endif /* _HUGETLB_ACCOUNTING_KERNEL_H */
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_model.h b/tools/testing/selftests/mm/hugetlb_accounting_model.h
index dfa2ad8423307..a7c7449de17a2 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_model.h
+++ b/tools/testing/selftests/mm/hugetlb_accounting_model.h
@@ -406,4 +406,45 @@ static inline int action_free_pages(struct model_system_state *sys,
 	return 0;
 }
 
+/*
+ * Mirrors MAP_NORESERVE faults or unreserved fallocate(): claims availability
+ * directly and allocates physical folios.
+ */
+static inline int action_allocate_unreserved_pages(struct model_system_state *sys,
+						   long nr_pages)
+{
+	struct model_subpool *spool = sys->spool;
+	struct model_resv_map *rm = sys->rm;
+	long from_spool = 0;
+	long from_system;
+	int err;
+
+	if (!rm || nr_pages < 0)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	if (spool && spool->max_hpages != -1 &&
+	    nr_pages > spool->max_hpages - spool->used)
+		return -ENOSPC;
+
+	if (spool)
+		from_spool = min(nr_pages, spool->available);
+	from_system = nr_pages - from_spool;
+
+	err = hstate_take_availability(sys->h, from_system);
+	if (err)
+		return -ENOSPC;
+
+	if (spool) {
+		spool->available -= from_spool;
+		spool->used += nr_pages;
+		spool->allocated += nr_pages;
+	}
+	rm->allocated += nr_pages;
+	sys->h->allocated += nr_pages;
+
+	return 0;
+}
+
 #endif /* _HUGETLB_ACCOUNTING_MODEL_H */
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index 8902fa74b1725..dda0f9104d750 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -501,4 +501,39 @@ TEST_F(accounting, partial_truncate_with_allocated)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+/*
+ * Test basic unreserved allocation within the subpool minimum-size floor
+ * (when min_hpages == 2) and full free across all subpool variants.
+ */
+TEST_F(accounting, unreserved_alloc_and_free)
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
+	/* Allocate 1 page unreserved (within floor when min_hpages == 2). */
+	ASSERT_EQ(kernel_allocate_unreserved_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_allocate_unreserved_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Free the allocated page: subpool floor is restored cleanly. */
+	ASSERT_EQ(kernel_free_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_free_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_destroy_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_destroy_resv_map(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_umount_subpool(&self->ksys), 0);
+	ASSERT_EQ(action_remove_subpool(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+}
+
 TEST_HARNESS_MAIN

-- 
2.56.1.987.g2ec0ab4260-goog

