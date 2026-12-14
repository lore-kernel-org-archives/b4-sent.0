From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:13 -0800
Subject: [PATCH RFC 12/21] selftests/mm: add partial free of unreserved
 HugeTLB allocation test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-12-643564f4f9c6@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=2951;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=VNLObEhAvSwWnHd+qglVJ5Lb0ACzgREnOs515C5m68g=;
 b=aTbWRko/ZCEwY3nUv/X8qhKSCxJcq2Qq9TM0nxN2SEduZbv/CD4N2Q02s8IK5fQvWw4STDu2G
 PUQQa5sUL96BEofLSh8cT9hAM+LJsUIry6OOfwPIArzYYrRIFh3cfri
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Verify partial freeing of unreservedly allocated folios while another
folio still satisfies part of the subpool minimum-size floor.

When pages are freed while another folio remains allocated, the subpool
reserve refill must be capped to the remaining deficit below the minimum
size so over-refill leaks in single-folio free paths are caught.

Suggested-by: Jinmeng Zhou <zhoujinmeng@bytedance.com>
Signed-off-by: Ackerley Tng <ackerleytng@google.com>
Cc: Joshua Hahn <joshua.hahnjy@gmail.com>
Cc: Karl Mehltretter <kmehltretter@gmail.com>
Link: https://lore.kernel.org/all/20260907132055.26696-1-zhoujinmeng@bytedance.com/
Link: https://lore.kernel.org/all/20260916-hugetlb-subpool-always-track-used-v3-0-38aae9b5ccdd@google.com/
---
 .../testing/selftests/mm/hugetlb_accounting_test.c | 41 ++++++++++++++++++++++
 1 file changed, 41 insertions(+)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index fd9b29389ed79..eeb4dac428d77 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -576,4 +576,45 @@ TEST_F(accounting, unreserved_alloc_above_floor_and_free)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+/*
+ * Test partial freeing of unreservedly allocated folios while another folio
+ * still satisfies part of the minimum-size floor. Subpool floor refill must
+ * be capped to the remaining deficit below min_size.
+ */
+TEST_F(accounting, unreserved_partial_free)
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
+	/* Allocate 3 pages unreserved (draws above min_hpages == 2 floor). */
+	ASSERT_EQ(kernel_allocate_unreserved_pages(&self->ksys, 3), 0);
+	ASSERT_EQ(action_allocate_unreserved_pages(&self->sys, 3), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Free 2 pages while 1 remains allocated: floor refill is capped. */
+	ASSERT_EQ(kernel_free_pages(&self->ksys, 2), 0);
+	ASSERT_EQ(action_free_pages(&self->sys, 2), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Free the remaining 1 page: restores the full subpool floor. */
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

